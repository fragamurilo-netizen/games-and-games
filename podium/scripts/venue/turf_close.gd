extends MultiMeshInstance3D
## Lâminas curvas para o plano rasante. A câmera só escolhe os ladrilhos
## ativos. Raiz, curva e cor continuam no mesmo lugar quando muda de célula.
const TILE := 0.64
const ROWS := 20
const LEAVES := 4
const PRESS := 8
const LIMIT := 112
static var _patch: ArrayMesh
var _material: ShaderMaterial
var _layers: ShaderMaterial
var _width := 0
var _slots := PackedVector2Array()
var _half := Vector2.ZERO
var _pressure := PackedVector4Array()
var _trails := {}
var _previous := {}
var _cuts: Array[PackedVector2Array] = []
var _index := 0
var _bits: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _pos := PackedVector3Array()
var _speed := PackedVector3Array()
var _scale := PackedVector3Array()
var _count := 0


## Quatro folhas por tufo. A largura está em UV e a curvatura em UV2.
## A lâmina se afina em dois segmentos até a ponta, sem mapa de opacidade.
static func patch() -> ArrayMesh:
	if _patch != null:
		return _patch
	var rng := RandomNumberGenerator.new()
	rng.seed = 57391
	var vertices := PackedVector3Array()
	var widths := PackedVector2Array()
	var bends := PackedVector2Array()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	for i in ROWS * ROWS:
		var spot := (Vector2(i % ROWS, i / ROWS) + Vector2(rng.randf(), rng.randf())) * TILE / ROWS
		var phase := rng.randf() * TAU
		for j in LEAVES:
			var dir := Vector2.from_angle(phase + j * 2.40 + rng.randf_range(-0.5, 0.5))
			var root := spot + dir * rng.randf_range(0.002, 0.014)
			var wing := dir.orthogonal() * rng.randf_range(0.0017, 0.0035)
			var bend := dir * rng.randf_range(0.21, 0.78)
			var start := vertices.size()
			for k in 5:
				var height := 1.0 if k == 4 else (0.56 if k >= 2 else 0.0)
				vertices.append(Vector3(root.x, height, root.y))
				normals.append(Vector3.UP)
				widths.append(wing * (1.0 - height * height) * (-1.0 if k % 2 == 0 else 1.0))
				bends.append(bend)
			for idx: int in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
				indices.append(start + idx)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = widths
	arrays[Mesh.ARRAY_TEX_UV2] = bends
	arrays[Mesh.ARRAY_INDEX] = indices
	_patch = ArrayMesh.new()
	_patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _patch


func setup(size: Vector2, layers: ShaderMaterial, keys: Array) -> void:
	name = "Relva"
	_layers = layers
	_half = size * 0.5
	_material = ShaderMaterial.new()
	_material.shader = load("res://assets/shaders/turf_close.gdshader")
	for key: String in keys:
		var value: Variant = layers.get_shader_parameter(key)
		if value != null:
			_material.set_shader_parameter(key, value)
	_width = int(Gfx.pick([0, 0, 9, 11, 13]))
	_layers.set_shader_parameter("geometry_radius", TILE * (_width / 2))
	_material.set_shader_parameter("tiles", _width)
	_material.set_shader_parameter("span", TILE)
	_material.set_shader_parameter("border", _half)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-_half.x, -0.01, -_half.y), Vector3(size.x, 0.18, size.y))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = patch()
	multimesh.instance_count = _width * _width
	multimesh.visible_instance_count = 0
	_slots.resize(multimesh.instance_count)
	_slots.fill(Vector2.INF)
	process_priority = 50
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	_pressure.resize(PRESS)
	_rng.seed = 41352


func mask(area: Vector4, tex: Texture2D, cuts: Array = []) -> void:
	_cuts.clear()
	for item: Dictionary in cuts:
		_cuts.append(item["poly"])
	_material.set_shader_parameter("masc_r", area)
	_material.set_shader_parameter("mascara", tex)


## A pista, o passeio e os recortes da areia também bloqueiam
## a saída de terra, sem precisar ler de volta a textura da GPU.
func _covered(p: Vector2) -> bool:
	var hole: Variant = _material.get_shader_parameter("furo")
	if hole is Vector4 and p.x > hole.x and p.y > hole.y and p.x < hole.z and p.y < hole.w:
		return true
	for poly in _cuts:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


func _process(_dt: float) -> void:
	# Plano de transmissão e tomadas aéreas usam só o piso e as cascas.
	var cam := get_viewport().get_camera_3d()
	var radius := TILE * (_width / 2)
	var n := 0
	if cam != null and absf(cam.global_position.y - global_position.y) < radius:
		# A esfera de cada ladrilho inclui as pontas que o vento leva
		# além da borda. Cortar o que ficou atrás da lente antes de
		# mandar milhares de vértices por ladrilho à placa de vídeo.
		var eye := to_local(cam.global_position)
		var start := Vector2(floorf(eye.x / TILE), floorf(eye.z / TILE)) - Vector2.ONE * (_width / 2)
		var planes := cam.get_frustum()
		var reach := TILE * 0.71 + 0.09
		for i in multimesh.instance_count:
			var tile := start + Vector2(i % _width, i / _width)
			var center := Vector3(tile.x + 0.5, 0.0, tile.y + 0.5) * TILE
			if eye.distance_squared_to(center) > (radius + reach) * (radius + reach):
				continue
			var world := to_global(center)
			var active := true
			for plane: Plane in planes:
				if plane.distance_to(world) > reach:
					active = false
					break
			if not active:
				continue
			if _slots[n] != tile:
				_slots[n] = tile
				multimesh.set_instance_custom_data(n, Color(tile.x, tile.y, 0.0, 0.0))
			n += 1
	if multimesh.visible_instance_count != n:
		multimesh.visible_instance_count = n


## Acompanhar cada sola separadamente para distinguir o apoio de um arranque.
## A primeira amostra, os cortes da câmera e os saltos no tempo não soltam terra.
func step(id: int, foot: Vector3, height: float, dt: float, distance: float) -> void:
	if dt <= 0.0:
		return
	var local := to_local(foot)
	var p := Vector2(local.x, local.z)
	if absf(p.x) > _half.x or absf(p.y) > _half.y:
		return
	var previous: Vector4 = _trails.get(id, _previous.get(id, Vector4(p.x, p.y, height, 0.0)))
	var shift := p - Vector2(previous.x, previous.y)
	var cooldown := maxf(0.0, previous.w - dt)
	var speed := shift.length() / dt
	var lift := (height - previous.z) / dt
	if distance < 32.0 and cooldown <= 0.0 and dt < 0.09 and speed < 15.0 and absf(lift) < 12.0:
		var takeoff := previous.z <= 0.031 and height > 0.031 and lift > 0.38 and speed > 1.65
		var skid := maxf(height, previous.z) < 0.024 and speed > 3.7
		if (takeoff or skid) and not _covered(p):
			kick(p, shift.normalized(), clampf((speed + maxf(lift, 0.0)) / 9.0, 0.3, 1.0))
			cooldown = 0.17
	_trails[id] = Vector4(p.x, p.y, height, cooldown)
	if distance < 7.0 and height < 0.055:
		# Reutiliza a impressão anterior em apoio prolongado. A grama
		# se ergue gradualmente assim que a sola sai.
		var pos := Vector2(foot.x, foot.z)
		var index := -1
		for i in PRESS:
			var mark := _pressure[i]
			if mark.z > 0.0 and pos.distance_squared_to(Vector2(mark.x, mark.y)) < 0.0025:
				index = i
				break
		if index < 0:
			index = _index
			_index = (_index + 1) % PRESS
		_pressure[index] = Vector4(pos.x, pos.y, 1.0 - smoothstep(0.008, 0.055, height), 0.0)


func _make_bits() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.89
	var chip := PrismMesh.new()
	chip.size = Vector3.ONE
	chip.material = mat
	_bits = MultiMeshInstance3D.new()
	_bits.name = "Fragmentos"
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = chip
	mm.instance_count = LIMIT
	mm.visible_instance_count = 0
	_bits.multimesh = mm
	add_child(_bits)
	_pos.resize(LIMIT)
	_speed.resize(LIMIT)
	_scale.resize(LIMIT)


func kick(pos: Vector2, dir: Vector2, power: float) -> void:
	if _bits == null:
		_make_bits()
	for i in range(_count, mini(LIMIT, _count + 2 + roundi(6.0 * power))):
		var turf := _rng.randf() > 0.26
		var ray := Vector2.from_angle(_rng.randf() * TAU)
		var scatter := (ray * _rng.randf_range(0.38, 1.4) + dir * 1.5) * power
		var tint := Color("#466620").lerp(Color("#8baa4d"), _rng.randf()) if turf else Color("#63432a")
		_pos[i] = Vector3(pos.x + ray.x * 0.046, 0.024, pos.y + ray.y * 0.046)
		_speed[i] = Vector3(scatter.x, _rng.randf_range(1.05, 2.65) * sqrt(power), scatter.y)
		_scale[i] = (Vector3(0.007, 0.028, 0.003) if turf else Vector3(0.014, 0.009, 0.011)) * _rng.randf_range(0.7, 1.35)
		_bits.multimesh.set_instance_color(i, tint.srgb_to_linear())
		_count += 1


func advance(dt: float) -> void:
	# Descartar apoios depois de um quadro fora de vista. O retorno à
	# câmera não deve arrastar o pé desde a última posição conhecida.
	var expired := _previous
	_previous = _trails
	_trails = expired
	_trails.clear()
	var live := false
	for i in PRESS:
		var mark := _pressure[i]
		if mark.z > 0.0:
			live = true
			mark.z = maxf(0.0, mark.z - dt * 2.7)
			_pressure[i] = mark
	if live:
		_material.set_shader_parameter("steps", _pressure)
		_layers.set_shader_parameter("steps", _pressure)
	if _count == 0:
		return
	var mm := _bits.multimesh
	var i := 0
	while i < _count:
		var velocity := _speed[i]
		var drag := 2.5 if _scale[i].z < 0.006 else 0.62
		var terminal := Vector3.DOWN * (9.81 / drag)
		var decay := exp(-dt * drag)
		_pos[i] += terminal * dt + (velocity - terminal) * ((1.0 - decay) / drag)
		_speed[i] = terminal + (velocity - terminal) * decay
		if _pos[i].y <= 0.0:
			_count -= 1
			_pos[i] = _pos[_count]
			_speed[i] = _speed[_count]
			_scale[i] = _scale[_count]
			mm.set_instance_color(i, mm.get_instance_color(_count))
			continue
		var spin := Basis.from_euler(_speed[i] * Vector3(2.4, 2.8, 1.9))
		mm.set_instance_transform(i, Transform3D(spin.scaled_local(_scale[i]), _pos[i]))
		i += 1
	mm.visible_instance_count = _count
