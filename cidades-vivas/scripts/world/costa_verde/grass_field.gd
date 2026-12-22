class_name GrassField
extends Node3D
## Capim denso só em volta da câmera, para a vista em 1ª e 3ª pessoa e para o zoom de perto da
## isométrica. O chão é dividido em ladrilhos; cada um vira um MultiMesh de touceiras montado fora
## da thread principal e some ao ficar longe. Quem decide o que nasce é o mesmo mapa de biomas
## (com o mesmo ruído de borda) que pinta o chão em terrain_world.gdshader, então o capim termina
## onde a grama desenhada termina. Tipos, alturas e cores: data/world/vegetacao.json, "relva".

const GRID := 5              ## amostras de bioma por lado do ladrilho
## Níveis da touceira: [até quantos metros da câmera, folhas, dobras de cada folha].
const LEVELS := [[5.0, 26, 2], [13.0, 11, 1], [INF, 5, 1]]
const MAX_TASKS := 3
const ORTHO_MAX := 36.0      ## zoom da isométrica em que a folha ainda ocupa um pixel
const FLOATS := 16           ## por instância: 12 da transformação, 3 do tom e 1 sorteio

## Biomas de WorldData (e o chão urbano por bairro, 100 + tipo) que têm capim.
const KIND := {
	2: "pasto", 13: "parque", 9: "quintal", 102: "gramado", 4: "cerrado", 14: "altitude",
	12: "restinga", 3: "mata", 11: "mata", 16: "mata", 17: "mata", 101: "favela",
}


class Tile:
	var node: MultiMeshInstance3D
	var level := 2


var costa: CostaVerde
var terrain: Terrain                 ## morros da fatia feita à mão
var lawns: Array = []                ## [{rect, y, holes: [Rect2]}] gramados das praças e dos canteiros da cidade
var tiles: Dictionary = {}           ## Vector2i -> Tile (null = ladrilho sem capim)
var reach := 0.0
var _side := 6.25
var _per_m2 := 14.0
var _kinds: Dictionary = {}
var _district: PackedByteArray = []
var _tasks: Dictionary = {}          ## Vector2i -> id da tarefa
var _done: Array = []                ## [Vector2i, PackedFloat32Array]
var _mutex := Mutex.new()
var _meshes: Array[ArrayMesh] = []
var _mat: ShaderMaterial
var _last := Vector3.INF
var _open := true                    ## ainda há ladrilho por montar


static func attach(owner_map: CostaVerde, city: CityBuilder.Result) -> GrassField:
	var f := GrassField.new()
	f.name = "relva"
	f.costa = owner_map
	f._load_defs()
	if city:
		f.terrain = city.terrain
		for q: Dictionary in city.quadras:
			var def: Dictionary = q["def"]
			if not def.get("praca", false) or not str(def.get("miolo", "")).begins_with("grama"):
				continue
			f.lawns.append(_lawn(q["rect"], def))
		for median: Rect2 in city.medians:
			f.lawns.append({"rect": median.grow(-0.06), "y": CityBuilder.MEDIAN_H - 0.004, "holes": []})
	owner_map.add_child(f)
	return f


static func _lawn(rect: Rect2, def: Dictionary) -> Dictionary:
	var walk: Dictionary = def.get("calcada", {})
	var inner := rect.grow_individual(-float(walk.get("W", 0)), -float(walk.get("N", 0)), -float(walk.get("E", 0)), -float(walk.get("S", 0))).grow(-0.12)
	var holes: Array = []
	for path: Array in def.get("caminhos", []):
		holes.append(Rect2(path[0], path[1], path[2] - path[0], path[3] - path[1]).grow(0.06))
	for court: Dictionary in def.get("quadras_esporte", []):
		var r: Array = court["ret"]
		holes.append(Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]).grow(1.06))
	return {"rect": inner, "y": CityBuilder.CURB_H - 0.004, "holes": holes}


func _load_defs() -> void:
	var cfg: Dictionary = costa.veg.turf
	_side = float(cfg.get("passo", 6.25))
	_per_m2 = float(cfg.get("tufos", 14.0))
	_kinds = cfg.get("tipos", {})
	_district.resize(256)
	for i in mini(costa.data.districts.size(), 255):
		var style := String((costa.data.districts[i] as Dictionary).get("estilo", ""))
		_district[i + 1] = int(CostaVerde.GROUND_BY_STYLE.get(style, 0))
	for level: Array in LEVELS:
		_meshes.append(tuft_mesh(level[1], level[2]))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/relva.gdshader")


## Touceira de folhas finas, com 1 m de altura e 1 m de raio (a instância dá o tamanho). O vértice
## guarda só o fio da folha; a largura é aberta no shader, que não a deixa sumir entre pixels.
## Cor: r tom da folha, g lado (0 ou 1), b direção do lado, a altura ao longo da folha.
static func tuft_mesh(blades: int, joints: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4107
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for b in blades:
		var ang := (b + rng.randf_range(-0.35, 0.35)) / blades * TAU
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var root := out * sqrt(rng.randf()) * 0.85
		var tall := rng.randf_range(0.55, 1.0)
		var lean := out.rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * rng.randf_range(0.35, 1.15)
		var turn := fposmod(ang + PI * 0.5 + rng.randf_range(-0.6, 0.6), TAU) / TAU
		var tone := rng.randf()
		var base := v.size()
		for j in joints + 1:
			var t := float(j) / (joints + 1)
			var p := root + lean * t * t + Vector3.UP * tall * (t - 0.12 * t * t)
			var normal := (Vector3.UP + lean * 0.55).normalized()
			for side in 2:
				v.append(p)
				n.append(normal)
				c.append(Color(tone, side, turn, t))
			if j > 0:
				var k := base + j * 2
				idx.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
		v.append(root + lean + Vector3.UP * tall * 0.88)
		n.append((Vector3.UP + lean * 0.55).normalized())
		c.append(Color(tone, 0.5, turn, 1.0))
		var tip := v.size() - 1
		idx.append_array([tip - 2, tip - 1, tip])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ------------------------------------------------------------------ em volta da câmera

func _process(_delta: float) -> void:
	_collect()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	update_view(cam, costa.focus)


## Escolhe o centro e o alcance pela lente: em perspectiva é a própria câmera; na isométrica, o
## ponto que ela olha, e só com o zoom perto o bastante para se ver a folha.
func update_view(cam: Camera3D, focus: Vector3) -> void:
	var limit := float(Atmosphere.current.q("relva_raio", 0.0) if Atmosphere.current else costa._initial_quality.get("relva_raio", 0.0))
	var center := focus
	if limit > 0.0:
		if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
			limit = minf(limit, cam.size * 1.1) if cam.size <= ORTHO_MAX else 0.0
		else:
			center = cam.global_position
			var above := maxf(0.0, center.y - costa.bed_height(center.x, center.z))
			limit = sqrt(maxf(0.0, limit * limit - above * above))
	if limit < 3.0:
		if reach > 0.0:
			reach = 0.0
			_open = true
			clear()
		return
	_mat.set_shader_parameter("view_center", center)
	_mat.set_shader_parameter("reach", limit)
	reach = limit
	if _tasks.size() >= MAX_TASKS or (not _open and _last.distance_squared_to(center) < 0.25):
		return
	_last = center
	var at := Vector2(center.x, center.z)
	var mid := Vector2i((at / _side).floor())
	var span := ceili(limit / _side)
	for key: Vector2i in tiles.keys():
		if _distance(key, at) > limit + _side:
			_drop(key)
	var wanted: Array = []
	for z in range(mid.y - span, mid.y + span + 1):
		for x in range(mid.x - span, mid.x + span + 1):
			var key := Vector2i(x, z)
			var d := _distance(key, at)
			if d > limit:
				continue
			if tiles.has(key):
				var tile: Tile = tiles[key]
				var level := _level(d)
				if tile and tile.level != level:
					tile.level = level
					tile.node.multimesh.mesh = _meshes[level]
			elif not _tasks.has(key):
				wanted.append([d, key])
	wanted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_open = not wanted.is_empty()
	for w: Array in wanted:
		if _tasks.size() >= MAX_TASKS:
			break
		var key: Vector2i = w[1]
		var src := _source(key)
		if src.is_empty():
			continue
		_tasks[key] = WorkerThreadPool.add_task(_task.bind(key, src), false, "relva")


static func _level(d: float) -> int:
	return 0 if d < LEVELS[0][0] else (1 if d < LEVELS[1][0] else 2)


func _distance(key: Vector2i, at: Vector2) -> float:
	var a := Vector2(key) * _side
	return at.distance_to(at.clamp(a, a + Vector2(_side, _side)))


## O que a tarefa lê: cópias (por referência, nunca alteradas) dos dados da célula já montada.
func _source(key: Vector2i) -> Dictionary:
	var corner := Vector2(key) * _side
	var middle := corner + Vector2(_side, _side) * 0.5
	if costa.data.pa_rect.has_point(middle):
		return {"city": true}
	var cell: CostaVerde.Cell = costa.cells.get(CostaVerde.cell_of(Vector3(middle.x, 0.0, middle.y)))
	if cell == null or cell.occupied.is_empty():
		return {}
	return {"heights": cell.heights, "side": cell.side, "step": cell.step, "occ": cell.occupied, "gardens": cell.gardens, "origin": Vector2(cell.key) * WorldCell.CELL}


func _task(key: Vector2i, src: Dictionary) -> void:
	var buffer := _city_tile(key) if src.has("city") else _map_tile(key, src)
	_mutex.lock()
	_done.append([key, buffer])
	_mutex.unlock()


func _collect() -> void:
	_mutex.lock()
	var item: Array = _done.pop_front() if not _done.is_empty() else []
	_mutex.unlock()
	if item.is_empty():
		return
	var key: Vector2i = item[0]
	WorkerThreadPool.wait_for_task_completion(_tasks[key])
	_tasks.erase(key)
	if reach > 0.0:
		_place(key, item[1])


func _place(key: Vector2i, buffer: PackedFloat32Array) -> void:
	if buffer.is_empty():
		tiles[key] = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var tile := Tile.new()
	tile.level = _level(_distance(key, Vector2(_last.x, _last.z)))
	mm.mesh = _meshes[tile.level]
	mm.instance_count = buffer.size() / FLOATS
	mm.buffer = buffer
	tile.node = MultiMeshInstance3D.new()
	tile.node.multimesh = mm
	tile.node.material_override = _mat
	tile.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile.node)
	tiles[key] = tile


func _drop(key: Vector2i) -> void:
	var tile: Tile = tiles[key]
	tiles.erase(key)
	if tile:
		tile.node.queue_free()


func clear() -> void:
	for key: Vector2i in tiles.keys():
		_drop(key)


## Monta na hora tudo o que a câmera vê (fotos e testes).
func fill(cam: Camera3D, focus: Vector3) -> void:
	for i in 400:
		update_view(cam, focus)
		if _tasks.is_empty():
			break
		for key: Vector2i in _tasks.keys():
			WorkerThreadPool.wait_for_task_completion(_tasks[key])
			_tasks[key] = -1
		for item: Array in _done:
			_place(item[0], item[1])
		_done.clear()
		_tasks.clear()


func _exit_tree() -> void:
	for key: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[key])
	_tasks.clear()
	_done.clear()


# ------------------------------------------------------------------ o que nasce no ladrilho

func _map_tile(key: Vector2i, src: Dictionary) -> PackedFloat32Array:
	var data := costa.data
	var corner := Vector2(key) * _side
	var origin: Vector2 = src.origin
	var occ: PackedByteArray = src.occ
	var heights: PackedFloat32Array = src.heights
	var side: int = src.side
	var step: float = src.step
	var gap := _side / GRID
	var m := GRID + 1
	var spots: Array = []
	spots.resize(m * m)
	for j in m:
		for i in m:
			var p := corner + Vector2(i, j) * gap
			# a mesma borda ondulada que o shader do chão dá aos biomas
			var bend := (Vector2(fbm(p * 0.035 + Vector2(5.0, 5.0)), fbm(p * 0.035 - Vector2(9.0, 9.0))) - Vector2(0.5, 0.5)) * data.res * 1.4
			var q := p + bend - Vector2(data.res, data.res) * 0.5
			var biome := data.biome_at(q.x, q.y)
			if biome == WorldData.URBANO:
				var paved := _district[data.district_at(q.x, q.y)]
				if paved > 0:
					biome = 100 + paved
			var kind: String = KIND.get(biome, "")
			if kind != "":
				spots[j * m + i] = _spot(kind, p)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out := PackedFloat32Array()
	var count := roundi(_side * _side * _per_m2)
	out.resize(count * FLOATS)
	var used := 0
	for k in count:
		var gx := rng.randf() * GRID
		var gz := rng.randf() * GRID
		var spot: Variant = spots[int(gz + rng.randf()) * m + int(gx + rng.randf())]
		if spot == null or rng.randf() > spot.cover:
			continue
		var x := corner.x + gx * gap
		var z := corner.y + gz * gap
		var lx := x - origin.x
		var lz := z - origin.y
		var taken := occ[mini(int(lz / WorldCell.OCC_RES), WorldCell.OCC_N - 1) * WorldCell.OCC_N + mini(int(lx / WorldCell.OCC_RES), WorldCell.OCC_N - 1)]
		if taken == 1 or (taken == 2 and not _on_lawn(src.gardens, x, z)):
			continue
		var fx := lx / step
		var fz := lz / step
		var y := WorldCell.sample_grid(heights, side, fx, fz)
		var dx := (WorldCell.sample_grid(heights, side, fx + 0.5, fz) - y) / (step * 0.5)
		var dz := (WorldCell.sample_grid(heights, side, fx, fz + 0.5) - y) / (step * 0.5)
		# a encosta íngreme vira pedra no shader do chão; embaixo d'água e na areia molhada, nada
		if dx * dx + dz * dz > 0.85 or y < data.sea_level + 0.5:
			continue
		_put(out, used, Vector3(x, y, z), dx, dz, spot, rng)
		used += 1
	out.resize(used * FLOATS)
	return out


## Praça desenhada (PracaPlan): a relva só cresce no gramado, nunca no piso, no canteiro ou na água.
static func _on_lawn(gardens: Array, x: float, z: float) -> bool:
	for plan: PracaPlan in gardens:
		if not plan.lawn(Vector3(x, 0, z)):
			return false
	return true


func _city_tile(key: Vector2i) -> PackedFloat32Array:
	var corner := Vector2(key) * _side
	var tile := Rect2(corner, Vector2(_side, _side))
	var near: Array = lawns.filter(func(l: Dictionary) -> bool: return (l.rect as Rect2).intersects(tile))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var out := PackedFloat32Array()
	var count := roundi(_side * _side * _per_m2)
	out.resize(count * FLOATS)
	var used := 0
	var gap := _side / GRID
	var spots := {}
	for k in count:
		var p := corner + Vector2(rng.randf(), rng.randf()) * _side
		var kind := ""
		var y := 0.0
		for lawn: Dictionary in near:
			if (lawn.rect as Rect2).has_point(p) and not lawn.holes.any(func(h: Rect2) -> bool: return h.has_point(p)):
				kind = "praca"
				y = lawn.y
		if kind == "" and terrain and terrain.surface_at(p.x, p.y) == "terra":
			y = terrain.height(p.x, p.y)
			# o começo do morro ainda é terra e rua: só onde o relevo já saiu do plano
			if y > 0.3:
				kind = "morro"
		if kind == "":
			continue
		var node := Vector2i((p / gap).round())
		var id := [kind, node]
		if not spots.has(id):
			spots[id] = _spot(kind, Vector2(node) * gap)
		var spot: Dictionary = spots[id]
		if rng.randf() > spot.cover:
			continue
		var dx := 0.0
		var dz := 0.0
		if kind == "morro":
			dx = (terrain.height(p.x + 1.0, p.y) - y)
			dz = (terrain.height(p.x, p.y + 1.0) - y)
			if dx * dx + dz * dz > 0.85:
				continue
		_put(out, used, Vector3(p.x, y, p.y), dx, dz, spot, rng)
		used += 1
	out.resize(used * FLOATS)
	return out


## Cor, altura e cobertura do capim num ponto. As contas repetem as de g_grass em
## ground.gdshaderinc: manchas claras e escuras, secas e falhas de terra nos mesmos lugares.
func _spot(kind: String, p: Vector2) -> Dictionary:
	var def: Dictionary = _kinds[kind]
	var big := fbm(p * 0.06, 9.7)
	var middle := fbm(p * 0.45 + Vector2(3.0, 3.0), 9.7)
	var cover := float(def["cobertura"])
	cover *= 1.0 - smoothstep(0.62, 0.74, fbm(p * 0.22 + Vector2(4.0, 4.0), 9.7))
	if kind == "quintal":
		cover *= 1.0 - smoothstep(0.50, 0.64, fbm(p * 0.09 + Vector2(3.0, 3.0)))
	elif kind == "favela":
		cover *= smoothstep(0.62, 0.76, fbm(p * 0.21 - Vector2(4.0, 4.0)))
	elif kind == "restinga":
		cover *= smoothstep(0.42, 0.60, fbm(p * 0.35))
	elif kind == "mata":
		cover *= smoothstep(0.38, 0.62, middle) * 2.0
	var a := _rgb(def["a"])
	var b := _rgb(def["b"])
	var tone := a.lerp(b, smoothstep(0.2, 0.8, big * 0.6 + middle * 0.25 + 0.075)) * 0.8
	var dry := clampf(smoothstep(0.58, 0.82, middle) * 0.45 + float(def["seca"]), 0.0, 1.0)
	var glow := b.dot(Vector3(0.30, 0.55, 0.15))
	tone = tone.lerp(Vector3(1.42, 1.12, 0.56) * glow, dry * 0.7)
	var span: Array = def["altura"]
	return {
		"cover": cover, "color": tone, "wide": float(def["abertura"]),
		"tall": lerpf(span[0], span[1], clampf(middle * 1.5 - 0.25, 0.0, 1.0)),
	}


static func _rgb(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Escreve a touceira: girada, com o tamanho sorteado e o pé acompanhando a encosta.
static func _put(out: PackedFloat32Array, i: int, p: Vector3, dx: float, dz: float, spot: Dictionary, rng: RandomNumberGenerator) -> void:
	var ang := rng.randf() * TAU
	var wide: float = spot.wide * rng.randf_range(0.8, 1.25)
	var tall: float = spot.tall * rng.randf_range(0.65, 1.2)
	var c := cos(ang) * wide
	var s := sin(ang) * wide
	var o := i * FLOATS
	out[o] = c
	out[o + 2] = s
	out[o + 3] = p.x
	out[o + 4] = c * dx - s * dz
	out[o + 5] = tall
	out[o + 6] = s * dx + c * dz
	out[o + 7] = p.y - 0.012
	out[o + 8] = -s
	out[o + 10] = c
	out[o + 11] = p.z
	var tone: Vector3 = spot.color * rng.randf_range(0.86, 1.14)
	out[o + 12] = tone.x
	out[o + 13] = tone.y
	out[o + 14] = tone.z
	out[o + 15] = rng.randf()


# ------------------------------------------------------------------ o mesmo ruído dos shaders

static func _hash(x: float, y: float) -> float:
	var a := fposmod(x * 0.1031, 1.0)
	var b := fposmod(y * 0.1031, 1.0)
	var d := a * (b + 33.33) + b * (a + 33.33) + a * (a + 33.33)
	return fposmod((a + b + d * 2.0) * (a + d), 1.0)


static func _value(p: Vector2) -> float:
	var x := floorf(p.x)
	var y := floorf(p.y)
	var u := p.x - x
	var v := p.y - y
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	return lerpf(lerpf(_hash(x, y), _hash(x + 1.0, y), u), lerpf(_hash(x, y + 1.0), _hash(x + 1.0, y + 1.0), u), v)


static func fbm(p: Vector2, shift := 9.3) -> float:
	var sum := 0.0
	var amp := 0.5
	for i in 4:
		sum += amp * _value(p)
		p = p * 2.03 + Vector2(17.1, shift)
		amp *= 0.5
	return sum
