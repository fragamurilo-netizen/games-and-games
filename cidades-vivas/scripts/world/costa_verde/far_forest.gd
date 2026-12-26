class_name FarForest
extends Node3D
## Mata, campo e cidade vistos de longe: além das células montadas, cada moita de árvores é um
## plano virado para a câmera com o desenho das próprias árvores do jogo (natureza/longe.png, feito
## por tools/bake_longe.gd). O bioma de cada ponto escolhe o quadro. Os ladrilhos são montados fora
## da thread principal; o sombreador esconde o que já tem árvore de verdade.

const SIDE := 500.0
const PITCH := 13.0
const MAX_TASKS := 2
const FLOATS := 16
const MATA_SERRA := 820.0    ## altitude em que a mata vira mata de serra (como em WorldCell)

## Quadros do desenho: largura (e altura) em metros, na ordem de tools/bake_longe.gd.
const FRAMES := [21.0, 21.0, 21.0, 21.0, 14.0, 11.0, 9.0, 11.0]
## bioma -> [chance de ter moita em cada ponto da grade, quadros sorteados]
const GROWS := {
	WorldData.MATA: [0.97, [0, 0, 1]], WorldData.AMAZONIA: [0.97, [0, 0, 0, 1]], WorldData.EUCALIPTO: [0.95, [3]],
	WorldData.MANGUE: [0.92, [4]], WorldData.PASTO: [0.06, [5]], WorldData.CERRADO: [0.62, [6]],
	WorldData.CAMPO_ALTO: [0.05, [5, 6]], WorldData.RESTINGA: [0.32, [6, 6, 6, 7]], WorldData.PARQUE: [0.45, [5]],
	WorldData.URBANO: [0.10, [5, 5, 7]], WorldData.AREIA: [0.05, [7]], WorldData.TERRA: [0.05, [6]],
}

var costa: CostaVerde
var reach := 0.0
var tiles: Dictionary = {}   ## Vector2i -> MultiMeshInstance3D (null = ladrilho sem árvore)
var material: ShaderMaterial
var _quad: ArrayMesh
var _tasks: Dictionary = {}
var _done: Array = []
var _mutex := Mutex.new()
var _center := Vector2i(1 << 20, 0)
var _open := true


static func attach(owner_map: CostaVerde) -> FarForest:
	var f := FarForest.new()
	f.name = "mata_distante"
	f.costa = owner_map
	f.material = ShaderMaterial.new()
	f.material.shader = load("res://assets/shaders/mata_longe.gdshader")
	f.material.set_shader_parameter("trees", load("res://assets/textures/natureza/longe.png"))
	f.material.set_shader_parameter("hole_b", owner_map.m_far.get_shader_parameter("hole_b"))
	f._quad = _quad_mesh()
	owner_map.add_child(f)
	return f


static func _quad_mesh() -> ArrayMesh:
	## Canto em x e y; o sombreador vira o plano para a câmera.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(_delta: float) -> void:
	_collect()
	var cam := get_viewport().get_camera_3d()
	if cam:
		update_view(cam)


func update_view(cam: Camera3D) -> void:
	# de cima, na isométrica, o plano em pé não engana ninguém: fica só o tapete de copas do chão
	var limit := 0.0
	if cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		limit = float(Atmosphere.current.q("mata_distante", 0.0) if Atmosphere.current else costa._initial_quality.get("mata_distante", 0.0))
	visible = limit > 0.0
	if not visible:
		return
	material.set_shader_parameter("hole_a", costa.m_far.get_shader_parameter("hole_a"))
	material.set_shader_parameter("reach", limit)
	var at := Vector2(cam.global_position.x, cam.global_position.z)
	var mid := Vector2i((at / SIDE).floor())
	if mid == _center and limit == reach and not _open:
		return
	_center = mid
	reach = limit
	if _tasks.size() >= MAX_TASKS:
		return
	for key: Vector2i in tiles.keys():
		if _distance(key, at) > limit + SIDE:
			var old: MultiMeshInstance3D = tiles[key]
			tiles.erase(key)
			if old:
				old.queue_free()
	var wanted: Array = []
	var span := ceili(limit / SIDE)
	for z in range(mid.y - span, mid.y + span + 1):
		for x in range(mid.x - span, mid.x + span + 1):
			var key := Vector2i(x, z)
			var d := _distance(key, at)
			if d <= limit and not tiles.has(key) and not _tasks.has(key):
				wanted.append([d, key])
	_open = not wanted.is_empty()
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for w: Array in wanted:
		if _tasks.size() >= MAX_TASKS:
			break
		_tasks[w[1]] = WorkerThreadPool.add_task(_task.bind(w[1]), false, "mata distante")


func _distance(key: Vector2i, at: Vector2) -> float:
	var a := Vector2(key) * SIDE
	return at.distance_to(at.clamp(a, a + Vector2(SIDE, SIDE)))


func _task(key: Vector2i) -> void:
	var buffer := grow(key)
	_mutex.lock()
	_done.append([key, buffer])
	_mutex.unlock()


func _collect() -> void:
	_mutex.lock()
	var item: Array = _done.pop_front() if not _done.is_empty() else []
	_mutex.unlock()
	if item.is_empty():
		return
	WorkerThreadPool.wait_for_task_completion(_tasks[item[0]])
	_tasks.erase(item[0])
	_place(item[0], item[1])


## Monta na hora tudo em volta da câmera (fotos e testes).
func fill(cam: Camera3D) -> void:
	for i in 400:
		update_view(cam)
		if _tasks.is_empty():
			break
		for key: Vector2i in _tasks.keys():
			WorkerThreadPool.wait_for_task_completion(_tasks[key])
		for item: Array in _done:
			_place(item[0], item[1])
		_done.clear()
		_tasks.clear()


func _place(key: Vector2i, buffer: PackedFloat32Array) -> void:
	if buffer.is_empty():
		tiles[key] = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = buffer.size() / FLOATS
	mm.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 12.0
	add_child(node)
	tiles[key] = node


## Posições das moitas do ladrilho: 12 números da transformação (x = largura) e 4 do sorteio
## (quadro, tom, espelho, amarelado).
func grow(key: Vector2i) -> PackedFloat32Array:
	var data := costa.data
	var corner := Vector2(key) * SIDE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out := PackedFloat32Array()
	var n := int(SIDE / PITCH)
	var gap := SIDE / n
	for j in n:
		for i in n:
			var x := corner.x + (i + rng.randf()) * gap
			var z := corner.y + (j + rng.randf()) * gap
			var luck := rng.randf()
			var pick := rng.randf()
			var flags := data.biome_flags_at(x, z)
			var rule: Variant = GROWS.get(flags & 31)
			if rule == null or luck > rule[0] or (flags & (WorldData.F_VIA | WorldData.F_AGUA)) != 0:
				continue
			var y := costa.far_height(x, z)
			if y < data.sea_level + (1.6 if rule[1][0] == 7 else 0.2):
				continue
			# no paredão só há pedra
			if absf(costa.far_height(x + 30.0, z) - y) > 29.0 or absf(costa.far_height(x, z + 30.0) - y) > 29.0:
				continue
			var frame: int = rule[1][int(pick * rule[1].size())]
			if frame < 2 and y > MATA_SERRA:
				frame = 2
			var size: float = FRAMES[frame] * rng.randf_range(0.8, 1.2)
			out.append_array([size, 0.0, 0.0, x, 0.0, size, 0.0, y - 0.05 * size, 0.0, 0.0, size, z, float(frame), rng.randf(), rng.randf(), rng.randf()])
	return out


func _exit_tree() -> void:
	for key: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[key])
	_tasks.clear()
	_done.clear()
