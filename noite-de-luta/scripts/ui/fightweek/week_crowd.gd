extends Node3D
## Quem assiste à semana da luta: fileiras de torcida e de imprensa em poucas malhas. A reação é uma só (0 a 1) e cada
## pessoa entra nela no seu tempo.
const M := ArenaBowl.METER
const SHADER := preload("res://scripts/ui/fightweek/week_crowd.gdshader")
const FANS := preload("res://assets/corpo3d/torcida.png")
const PRESS := preload("res://assets/corpo3d/imprensa.png")
## Altura da célula de cada folha, em metros, para a pessoa sair com 1,75 m.
const TALL := [2.36, 2.25]
const WIDE := [112.0 / 152.0, 136.0 / 256.0]

var heat := 0.1 ## para onde a reação vai
var boo := 0.0
var _now := 0.1
var _clock := 0.0
var _mats: Array[ShaderMaterial] = []
var _seats := [[], []]
var rng := RandomNumberGenerator.new()


## Uma pessoa no piso (metros), olhando para `face` (radianos no piso). `kind`: 0 torcida em pé, 1 torcida sentada, 2 imprensa.
func put(at: Vector3, face: float, kind := 0, light := 1.0, col := -1) -> void:
	var sheet := 1 if kind == 2 else 0
	var column := col if col >= 0 else (rng.randi() % 7 if kind == 2 else rng.randi() % 24)
	(_seats[sheet] as Array).append([at, face, (column + 0.5) / (12.0 if sheet == 1 else 24.0), rng.randf(), rng.randf(), 1.0 if kind == 1 else 0.0, light])


## Fileiras viradas para o palco (-Z): `deep` filas a partir de `z`, com a largura `wide` e o piso em `low`.
func block(z: float, wide: float, deep: int, low: float, kind := 0, gap := 0.62, step := 0.78, light := 1.0, aisle := 0.0) -> void:
	for r in deep:
		var n := floori(wide / gap)
		for i in n:
			var x := (i - (n - 1) * 0.5) * gap + rng.randf_range(-0.11, 0.11) + (0.5 * gap if r % 2 == 1 else 0.0)
			if absf(x) < aisle:
				continue
			put(Vector3(x, low + rng.randf_range(-0.07, 0.05), z + r * step + rng.randf_range(-0.10, 0.10)), -PI * 0.5 + atan2(-x, z + r * step + 2.0) * -0.6, kind, light * lerpf(1.0, 0.55, float(r) / maxf(1.0, deep)))


func flush() -> void:
	for sheet in 2:
		var list: Array = _seats[sheet]
		if list.is_empty():
			continue
		var quad := QuadMesh.new()
		var tall: float = TALL[sheet] * M
		quad.size = Vector2(tall * float(WIDE[sheet]), tall)
		quad.center_offset = Vector3(0, tall * 0.5 - 0.04, 0)
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter(&"people", PRESS if sheet == 1 else FANS)
		mat.set_shader_parameter(&"sheet", Vector2(12, 2) if sheet == 1 else Vector2(24, 5))
		mat.set_shader_parameter(&"press", float(sheet))
		mat.set_shader_parameter(&"still", float(AppSettings.reduce_motion))
		_mats.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = list.size()
		for i in list.size():
			var s: Array = list[i]
			# Olhar para `face` no piso (x, z): o +Z da instância aponta para lá.
			var look := Vector3(cos(float(s[1])), 0, sin(float(s[1])))
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(look), Vector3.UP, look).scaled_local(Vector3.ONE * lerpf(0.94, 1.06, float(s[3]))), (s[0] as Vector3) * M))
			mm.set_instance_color(i, Color.WHITE * float(s[6]))
			mm.set_instance_custom_data(i, Color(float(s[2]), float(s[3]), float(s[4]), float(s[5])))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = mat
		n.extra_cull_margin = 3.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_seats = [[], []]


func light(front: Color, back: Color) -> void:
	for m in _mats:
		m.set_shader_parameter(&"front", front)
		m.set_shader_parameter(&"back", back)


## Plano fechado: some quem está entre a lente e o assunto, a `reach` metros dela.
func clear(reach: float) -> void:
	for m in _mats:
		m.set_shader_parameter(&"lens", maxf(5.2, reach * M))


func step(delta: float) -> void:
	_clock += delta
	_now = lerpf(_now, heat, 1.0 - exp(-delta * (7.0 if heat > _now else 1.4)))
	for m in _mats:
		m.set_shader_parameter(&"reaction", Vector2(_clock, _now))
		m.set_shader_parameter(&"boo", boo)
