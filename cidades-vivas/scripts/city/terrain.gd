class_name Terrain
extends RefCounted
## Relevo da cidade a partir de data/cities/<id>.json ("relevo"): morros (gaussianas), praia que
## desce até o mar e áreas planas (ruas e quarteirões) onde o terreno fica escondido logo abaixo
## do chão urbano. Gera a malha com cores por vértice (areia/rocha/terra), a colisão (HeightMap) e
## espalha a mata dos morros. Tudo é função de height(x, z), então NPCs e câmera consultam o mesmo.

const STEP := 2.5
const FLAT_Y := -0.05

var limits := Rect2(-260, -260, 520, 460)
var sea_level := -0.6
var sand_z := 47.0
var water_z := 96.0
var sea_floor := -7.0
var hills: Array = []          # [{c: Vector2, r, h, rock}]
var flats: Array = []          # Array[Rect2] (ruas e quarteirões, já com folga)
var _nx := 0
var _nz := 0
var _heights := PackedFloat32Array()
var _surf := PackedByteArray()    # tipo de chão por ponto da grade (SURFACES)
var _m_cache := PackedFloat32Array()
var _h_cache := PackedFloat32Array()
var _last_m := 0.0
var _last_hl := 0.0

## Tipos de chão (índice na grade). A física de cada um mora em data/config.json, "chao".
const SURFACES := ["pavimento", "terra", "rocha", "areia", "areia_molhada", "lama"]
static var current: Terrain       # o relevo da cidade carregada (para quem pisa e quem dirige)
var region: CostaVerde            # mapa gerado fora da área feita à mão


func setup(relevo: Dictionary, flat_rects: Array) -> void:
	var lim: Array = relevo.get("limites", [-260, -260, 260, 200])
	limits = Rect2(lim[0], lim[1], lim[2] - lim[0], lim[3] - lim[1])
	sea_level = float(relevo.get("nivel_mar", -0.6))
	var praia: Dictionary = relevo.get("praia", {})
	sand_z = float(praia.get("z_areia", 47.0))
	water_z = float(praia.get("z_agua", 96.0))
	sea_floor = float(praia.get("fundo", -7.0))
	for m in relevo.get("morros", []):
		hills.append({"c": Vector2(m["c"][0], m["c"][1]), "r": float(m["r"]), "h": float(m["h"]), "rock": m.get("rocha", false)})
	flats = flat_rects
	_nx = int(ceil(limits.size.x / STEP)) + 1
	_nz = int(ceil(limits.size.y / STEP)) + 1
	_heights.resize(_nx * _nz)
	_m_cache.resize(_nx * _nz)
	_h_cache.resize(_nx * _nz)
	for iz in _nz:
		for ix in _nx:
			_heights[iz * _nx + ix] = _raw_height(limits.position.x + ix * STEP, limits.position.y + iz * STEP)
			_m_cache[iz * _nx + ix] = _last_m
			_h_cache[iz * _nx + ix] = _last_hl
	_build_surfaces()
	_m_cache = PackedFloat32Array()
	_h_cache = PackedFloat32Array()
	current = self


## Classifica o chão de cada ponto da grade: cidade (pavimento), praia (areia seca, molhada perto
## da água), morro (terra ou rocha) e baixadas de terra perto do mangue e dos rios (lama).
func _build_surfaces() -> void:
	_surf.resize(_nx * _nz)
	for iz in _nz:
		for ix in _nx:
			var x := limits.position.x + ix * STEP
			var z := limits.position.y + iz * STEP
			var h := _heights[iz * _nx + ix]
			var s := 0
			var flat := _m_cache[iz * _nx + ix]
			var hl := _h_cache[iz * _nx + ix]
			if flat >= 0.98 and z <= sand_z:
				s = 0
			elif z > sand_z - 1.0 and hl < 2.0:
				s = 4 if z > water_z - 14.0 else 3
			else:
				var rock := false
				for m in hills:
					if m["rock"] and Vector2(x, z).distance_to(m["c"]) < float(m["r"]) * 1.1 and h > float(m["h"]) * 0.35:
						rock = true
				if rock:
					s = 2
				elif h < 1.2 and _noise(x * 0.04 + 7.0, z * 0.04) > 0.62:
					s = 5
				else:
					s = 1
			_surf[iz * _nx + ix] = s


## Tipo de chão no ponto (o mais perto na grade).
func surface_at(x: float, z: float) -> String:
	if _surf.is_empty():
		return "pavimento"
	var ix := clampi(int(round((x - limits.position.x) / STEP)), 0, _nx - 1)
	var iz := clampi(int(round((z - limits.position.y) / STEP)), 0, _nz - 1)
	return SURFACES[_surf[iz * _nx + ix]]


## Física do chão num ponto: {"atrito", "andar", "rolamento", "afunda", "poeira"}.
static func ground_at(p: Vector3, indoors := false) -> Dictionary:
	var kind := "pavimento"
	if indoors:
		return conditions(kind, 0.0)
	if current and current.limits.has_point(Vector2(p.x, p.z)):
		kind = current.surface_at(p.x, p.z)
		# em cima de laje, calçada ou piso de prédio, é pavimento mesmo sobre o morro
		if p.y > current.height(p.x, p.z) + 0.12:
			kind = "pavimento"
	elif current and is_instance_valid(current.region):
		kind = current.region.surface_at(p)
	return conditions(kind, Weather.current.wet if Weather.current else 0.0)


## A umidade fica no piso depois que a chuva para. Areia compacta, terra
## vira barro e o asfalto fica liso. Não altera o dicionário compartilhado.
static func conditions(kind: String, moisture: float) -> Dictionary:
	var all: Dictionary = DB.cfg("chao", {})
	var dry: Dictionary = all.get(kind, all.get("pavimento", {}))
	if dry.is_empty():
		return {"tipo": "pavimento", "atrito": 1.0, "andar": 1.0, "rolamento": 0.0, "afunda": 0.0}
	var d := dry.duplicate()
	var wet := clampf(moisture, 0.0, 1.0)
	if wet > 0.0:
		var saturated: Dictionary = all.get(dry.get("saturado", ""), dry)
		var mu := float(dry.get("atrito_molhado", saturated.atrito))
		d["atrito"] = lerpf(dry.atrito, mu, wet)
		if dry.has("saturado"):
			for key: String in ["rolamento", "afunda", "andar"]:
				d[key] = lerpf(dry[key], saturated[key], wet)
			if wet > 0.72:
				kind = dry.saturado
	d["tipo"] = kind
	return d


func _flat_mask(x: float, z: float) -> float:
	## 1 dentro de rua/quarteirão, cai para 0 em ~18 m.
	var best := 1e9
	for r: Rect2 in flats:
		var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz))
		if best <= 0.0:
			return 1.0
	return 1.0 - smoothstep(1.5, 18.0, best)


func _beach(z: float) -> float:
	if z <= sand_z:
		return FLAT_Y
	if z <= water_z:
		var t := (z - sand_z) / (water_z - sand_z)
		return lerpf(0.02, sea_level - 0.25, pow(t, 1.25))
	return lerpf(sea_level - 0.25, sea_floor, smoothstep(water_z, water_z + 90.0, z))


func _hills(x: float, z: float) -> float:
	var h := 0.0
	for m in hills:
		var d := Vector2(x, z).distance_to(m["c"])
		var r: float = m["r"]
		if d < r * 1.6:
			var t := d / r
			h += float(m["h"]) * exp(-t * t * 2.2)
	if h > 0.0:
		# rugosidade do morro
		h += (_noise(x * 0.05, z * 0.05) - 0.5) * minf(h, 6.0) * 0.6
	return h


func _raw_height(x: float, z: float) -> float:
	var base := _beach(z)
	var hl := _hills(x, z)
	var m := _flat_mask(x, z)
	_last_m = m
	_last_hl = hl
	var h := base + hl * (1.0 - m)
	if m >= 1.0:
		return FLAT_Y if z <= sand_z else base
	return h


static func _noise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var a := _h2(ix, iz)
	var b := _h2(ix + 1, iz)
	var c := _h2(ix, iz + 1)
	var d := _h2(ix + 1, iz + 1)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)


static func _h2(x: float, z: float) -> float:
	var s := sin(x * 127.1 + z * 311.7) * 43758.5453
	return s - floorf(s)


func height(x: float, z: float) -> float:
	## Altura interpolada da grade (a mesma da malha e da colisão).
	var fx := (x - limits.position.x) / STEP
	var fz := (z - limits.position.y) / STEP
	var ix := clampi(int(floor(fx)), 0, _nx - 2)
	var iz := clampi(int(floor(fz)), 0, _nz - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var h00 := _heights[iz * _nx + ix]
	var h10 := _heights[iz * _nx + ix + 1]
	var h01 := _heights[(iz + 1) * _nx + ix]
	var h11 := _heights[(iz + 1) * _nx + ix + 1]
	# mesma diagonal dos triângulos da malha
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func is_water(x: float, z: float) -> bool:
	return height(x, z) < sea_level - 0.05


func _normal(ix: int, iz: int) -> Vector3:
	var hl := _heights[iz * _nx + maxi(ix - 1, 0)]
	var hr := _heights[iz * _nx + mini(ix + 1, _nx - 1)]
	var hd := _heights[maxi(iz - 1, 0) * _nx + ix]
	var hu := _heights[mini(iz + 1, _nz - 1) * _nx + ix]
	return Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()


func build_mesh(skip: Array, textures: Dictionary = {}) -> ArrayMesh:
	## skip: retângulos (Rect2) totalmente cobertos pelo chão urbano — sem triângulos ali.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(_nx * _nz)
	norms.resize(_nx * _nz)
	cols.resize(_nx * _nz)
	for iz in _nz:
		for ix in _nx:
			var x := limits.position.x + ix * STEP
			var z := limits.position.y + iz * STEP
			var h := _heights[iz * _nx + ix]
			var n := _normal(ix, iz)
			verts[iz * _nx + ix] = Vector3(x, h, z)
			norms[iz * _nx + ix] = n
			var sand := 0.0
			if z > sand_z - 1.0:
				sand = clampf(1.0 - _hills(x, z) * 0.25, 0.0, 1.0)
			var rock := 0.0
			for m in hills:
				if m["rock"] and Vector2(x, z).distance_to(m["c"]) < float(m["r"]) * 1.1:
					rock = maxf(rock, clampf(1.25 - h / float(m["h"]) * 1.4, 0.0, 1.0))
			if z > sand_z and h < sea_level + 0.3 and _hills(x, z) > 1.5:
				rock = maxf(rock, 0.7)
			var dirt := 0.0
			if _flat_mask(x, z) > 0.2 and z < sand_z:
				dirt = 0.35
			cols[iz * _nx + ix] = Color(sand, rock, dirt, 1.0)
	var idx := PackedInt32Array()
	for iz in _nz - 1:
		for ix in _nx - 1:
			var x0 := limits.position.x + ix * STEP
			var z0 := limits.position.y + iz * STEP
			var cell := Rect2(x0, z0, STEP, STEP)
			var covered := false
			for r: Rect2 in skip:
				if r.encloses(cell):
					covered = true
					break
			if covered:
				continue
			var a := iz * _nx + ix
			var b := a + 1
			var c := a + _nx
			var d := c + 1
			# sentido horário visto de cima (frente do Godot)
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/terrain.gdshader")
	bind_sand(mat, textures)
	mat.set_shader_parameter("sea_level", sea_level)
	mesh.surface_set_material(0, mat)
	return mesh


static func sand_maps() -> Dictionary:
	const BEACH := {"loose": "sand_03", "shore": "damp_beach_sand_02"}
	const CHANNELS := {"": "diff", "_n": "nor_gl", "_arm": "arm", "_h": "disp"}
	var maps := {}
	for layer: String in BEACH:
		for suffix: String in CHANNELS:
			maps["sand_" + layer + suffix] = "res://assets/textures/litoral/%s_%s_2k.jpg" % [BEACH[layer], CHANNELS[suffix]]
	return maps


static func bind_sand(mat: ShaderMaterial, loaded: Dictionary = {}) -> void:
	var maps := sand_maps()
	for key: String in maps:
		mat.set_shader_parameter(key, loaded[key] if loaded.has(key) else load(maps[key]))


func build_collision() -> CollisionShape3D:
	var shape := HeightMapShape3D.new()
	shape.map_width = _nx
	shape.map_depth = _nz
	shape.map_data = _heights
	var cs := CollisionShape3D.new()
	cs.shape = shape
	# HeightMapShape3D é centrado e tem 1 m entre amostras
	cs.scale = Vector3(STEP, 1.0, STEP)
	cs.position = Vector3(limits.position.x + (_nx - 1) * STEP * 0.5, 0.0, limits.position.y + (_nz - 1) * STEP * 0.5)
	return cs


func forest_points(seed_i: int, density: float) -> Array:
	## Pontos para árvores nos morros (fora da praia, do mar e das áreas urbanas).
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	var out: Array = []
	var cell := 1.0 / sqrt(density)
	var z := limits.position.y
	while z < limits.end.y:
		var x := limits.position.x
		while x < limits.end.x:
			var px := x + rng.randf() * cell
			var pz := z + rng.randf() * cell
			var h := height(px, pz)
			var m := _flat_mask(px, pz)
			if h > 0.6 and m < 0.05 and pz < sand_z + 25.0:
				var n := _normal(clampi(int((px - limits.position.x) / STEP), 0, _nx - 1), clampi(int((pz - limits.position.y) / STEP), 0, _nz - 1))
				if n.y > 0.72:
					out.append(Vector3(px, h, pz))
			x += cell
		z += cell
	return out
