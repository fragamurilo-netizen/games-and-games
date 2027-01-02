extends RefCounted
## Água no ar: cada pancada em pele molhada acende uma vaga, e a placa de vídeo calcula a névoa, as gotas e os fios dela
## a partir da semente e da idade do lance (sweat_burst.gdshader). Aqui só se decide de onde sai, para onde e quanto.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const CODE := preload("res://scripts/ui/fight2d/sweat_burst.gdshader")
const SLOTS := 7
## Gotas, fios e véus por nível. O computador não tem teto de tamanho nem de placa de celular.
const PHONE := [Vector3i(220, 5, 0), Vector3i(520, 9, 4), Vector3i(900, 15, 8), Vector3i(1400, 22, 11)]
const DESK := [Vector3i(520, 9, 3), Vector3i(1400, 20, 9), Vector3i(2800, 32, 15), Vector3i(4800, 48, 22)]
const THREAD_STEPS := 14
const HEAD := Vector3(0.38, 0.50, 0.42)

static var _meshes := {}

var _slots: Array[MeshInstance3D] = []
var _count := Vector3i.ZERO


## Um quadradinho por gota, uma fita por fio. VERTEX.x é o número da gota, y o lugar ao longo dela e z o lado.
static func _mesh(n: Vector3i) -> ArrayMesh:
	if _meshes.has(n):
		return _meshes[n]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for kind: int in [2, 1, 0]:
		for i: int in [n.x, n.y, n.z][kind]:
			var first := v.size()
			var rows := THREAD_STEPS if kind == 1 else 1
			for j in rows + 1:
				var along := float(j) / rows if kind == 1 else float(j) * 2.0 - 1.0
				for side: float in [-1.0, 1.0]:
					v.append(Vector3(i, along, side))
					uv.append(Vector2(kind, 0.0))
			for j in rows:
				var k := first + j * 2
				idx.append_array([k, k + 1, k + 2, k + 2, k + 1, k + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[n] = m
	return m


func setup(parent: Node, level: int) -> void:
	for i in SLOTS:
		var m := ShaderMaterial.new()
		m.shader = CODE
		var inst := MeshInstance3D.new()
		inst.material_override = m
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.visible = false
		parent.add_child(inst)
		_slots.append(inst)
	resize(level)


func resize(level: int) -> void:
	_count = (DESK if PcAssets.on() else PHONE)[clampi(level, 0, 3)]
	for inst in _slots:
		inst.mesh = _mesh(_count)
		var m := inst.material_override as ShaderMaterial
		m.set_shader_parameter(&"burst_drops", float(_count.x))
		m.set_shader_parameter(&"burst_threads", float(_count.y))


## `dt` é o tempo de luta deste quadro: na reprise lenta a exposição encolhe junto e a gota aparece redonda, parada no ar.
func frame(events: Array, dt: float) -> void:
	var live: Array[Dictionary] = []
	if not AppSettings.reduce_motion:
		for e: Dictionary in events:
			if e.kind == "sweat" or (e.kind == "blood" and AppSettings.injuries == 0 and float(e.t) < 0.55):
				live.append(e)
	# Com mais pancada do que vaga, ficam as mais novas.
	var skip := maxi(0, live.size() - SLOTS)
	for i in SLOTS:
		var on := i + skip < live.size()
		_slots[i].visible = on
		if on:
			_fill(_slots[i], live[i + skip], clampf(absf(dt) * 0.24, 0.0005, 0.0050))


func _fill(inst: MeshInstance3D, e: Dictionary, shutter: float) -> void:
	var m := inst.material_override as ShaderMaterial
	var red: bool = e.kind == "blood"
	var touch := Vector3(float(e.x), float(e.y), -float(e.get("depth", 0.0)))
	var angle := float(e.get("angle", 0.0))
	var away := Vector3(float(e.v) * cos(angle), -sin(angle), 0.0)
	var core: Vector3 = e.get("core", touch + away * 0.42)
	var way := away
	if e.has("core") and touch.distance_squared_to(core) > 0.0004:
		# O ponto na pele e o centro da cabeça dizem de que lado a mão veio, inclusive no gancho que entra de fora.
		way = (touch.direction_to(core) * 0.9 + away * 0.5).normalized()
	var zone := String(e.get("z", "head"))
	var head := zone == "head" and not bool(e.get("block", false))
	var mat := bool(e.get("mat", false))
	var heft := float(e.get("heft", 0.0))
	var pw := float(e.get("speed_k", e.pw)) if red else float(e.pw)
	var water := clampf(float(e.pw) * 0.9, 0.0, 1.0) if red else clampf(float(e.water), 0.0, 1.0)
	if red:
		# O sangue sai da ferida, não da cabeça inteira.
		head = false
	m.set_shader_parameter(&"burst_core", core if head else touch + way * 0.10)
	m.set_shader_parameter(&"burst_touch", touch)
	m.set_shader_parameter(&"burst_way", way)
	m.set_shader_parameter(&"burst_spin", Vector3(0.0, float(e.get("twist", 0.0)) * 9.0 * signf(float(e.v)), 0.0) if head else Vector3.ZERO)
	m.set_shader_parameter(&"burst_body", HEAD if head else (Vector3.ONE * 0.13 if red else Vector3(0.24, 0.30, 0.24)))
	m.set_shader_parameter(&"burst_wind", Vector3(float(e.get("drift", 0.0)), 0.35, 0.0) + way * (0.9 + 1.6 * heft))
	m.set_shader_parameter(&"burst_time", float(e.t))
	m.set_shader_parameter(&"burst_shutter", shutter)
	m.set_shader_parameter(&"burst_luck", fposmod(float(int(e.seed)) * 0.0137, 1.0) + (0.41 if red else 0.0))
	m.set_shader_parameter(&"burst_speed", (11.0 + 13.0 * clampf(pw, 0.0, 1.35)) * (1.0 + 0.55 * heft) * (0.30 if mat else 1.0))
	var power := clampf(pw, 0.0, 1.0)
	var share := smoothstep(0.02, 0.85, water) * (0.16 + 0.84 * power) * (0.72 + 0.28 * heft)
	if e.get("spit", false):
		share *= 0.22
	elif not head:
		share *= 0.5
	m.set_shader_parameter(&"burst_share", clampf(share * (0.55 if red else 1.0), 0.02, 1.0))
	m.set_shader_parameter(&"burst_heft", heft)
	m.set_shader_parameter(&"burst_hair", float(e.get("mane", 0.0)))
	m.set_shader_parameter(&"burst_guard", 0.0 if head else (0.22 if red else 1.0))
	m.set_shader_parameter(&"burst_flat", 1.0 if mat else 0.0)
	m.set_shader_parameter(&"burst_red", 0.94 if red else clampf(float(e.get("red", 0.0)), 0.0, 1.0))
	inst.custom_aabb = AABB(touch - Vector3(9, 9, 9), Vector3(18, 18, 18))
