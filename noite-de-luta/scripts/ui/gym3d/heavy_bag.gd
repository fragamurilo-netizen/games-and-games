extends Node3D
## Saco de pancada: couro com costura, cintas e corrente. Balança como pêndulo e cede onde a mão entra.
const M := ArenaBowl.METER
const SEGMENTS := 22
## Atrito da corrente e do ar, por segundo.
const DRAG := 0.75
## O saco volta um pouco antes do pêndulo real: dois segundos de espera matam o ritmo.
const SNAP := 1.75

static var _shapes := {}
var length := 5.5
var radius := 0.165 * M
var swing := Vector2.ZERO
var pace := Vector2.ZERO
var dent := 0.0
var _body: MeshInstance3D
var _skin: StandardMaterial3D
var _twist := 0.0
var _spin := 0.0
var _chain := 1.0
## Alguém segura o saco por trás: 0 solto, 1 preso.
var held := 0.0
var _dust: CPUParticles3D


func hang(parent: Node3D, at: Vector3, tall: float, tint: Color, band: Color, text: String) -> void:
	parent.add_child(self)
	position = at
	length = tall
	# A corrente leva o pé do saco até a altura da canela.
	_chain = maxf(0.25 * M, at.y - tall - 0.42 * M)
	_skin = StandardMaterial3D.new()
	_skin.albedo_color = tint
	_skin.roughness = 0.46
	_skin.metallic_specular = 0.55
	_skin.rim_enabled = true
	_skin.rim = 0.25
	_body = MeshInstance3D.new()
	_body.mesh = _shape(tall)
	_body.material_override = _skin
	_body.position.y = -_chain - tall * 0.5
	add_child(_body)
	var strap := StandardMaterial3D.new()
	strap.albedo_color = band if band.get_luminance() > 0.2 else Color("#C9C6BE")
	strap.roughness = 0.6
	for k: float in [0.36, -0.40]:
		var ring := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = radius * 1.012
		c.bottom_radius = radius * 1.012
		c.height = tall * 0.055
		c.radial_segments = SEGMENTS
		c.rings = 0
		c.cap_top = false
		c.cap_bottom = false
		ring.mesh = c
		ring.material_override = strap
		ring.position.y = tall * k
		_body.add_child(ring)
	if text != "":
		var label := Label3D.new()
		label.font = UfcTv.heavy()
		label.font_size = 96
		label.pixel_size = radius * 1.05 / 96.0
		label.outline_size = 0
		label.modulate = Color(strap.albedo_color, 0.9)
		label.text = text
		label.rotation = Vector3(0, 0, PI * 0.5)
		label.position = Vector3(0, -tall * 0.02, radius * 1.03)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_body.add_child(label)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#5B6169")
	steel.metallic = 0.7
	steel.roughness = 0.35
	var link := CylinderMesh.new()
	link.top_radius = 0.008 * M
	link.bottom_radius = 0.008 * M
	link.height = 1.0
	link.radial_segments = 6
	link.rings = 0
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var chain := MeshInstance3D.new()
		chain.mesh = link
		chain.material_override = steel
		add_child(chain)
		chain.transform = ArenaSet.aim_beam(Vector3(0, -_chain * 0.55, 0), Vector3(cos(a) * radius * 0.82, -_chain - tall * 0.01, sin(a) * radius * 0.82))
	var rope := MeshInstance3D.new()
	rope.mesh = link
	rope.material_override = steel
	add_child(rope)
	rope.transform = ArenaSet.aim_beam(Vector3.ZERO, Vector3(0, -_chain * 0.55, 0))


static func _shape(tall: float) -> ArrayMesh:
	var key := snappedf(tall, 0.01)
	if _shapes.has(key):
		return _shapes[key]
	var r := 0.165 * M
	var rows: Array[Vector2] = []
	# Perfil torneado: fundo arredondado, gomos leves do enchimento e a boca costurada em cima.
	rows.append(Vector2(0.0, -tall * 0.5))
	for i in 5:
		var a := PI * 0.5 * (i + 1) / 5.0
		rows.append(Vector2(r * sin(a), -tall * 0.5 + r * 0.42 * (1.0 - cos(a))))
	for i in range(1, 16):
		var t := i / 16.0
		var y := lerpf(-tall * 0.5 + r * 0.42, tall * 0.5 - r * 0.16, t)
		rows.append(Vector2(r * (1.0 + 0.016 * (1.0 - t) + 0.007 * sin(t * 34.0)), y))
	rows.append(Vector2(r, tall * 0.5 - r * 0.16))
	rows.append(Vector2(r * 0.95, tall * 0.5))
	rows.append(Vector2(0.0, tall * 0.5))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in rows:
		for k in SEGMENTS + 1:
			var a := TAU * k / SEGMENTS
			st.set_smooth_group(0)
			st.set_uv(Vector2(float(k) / SEGMENTS, p.y / tall))
			st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	for y in rows.size() - 1:
		for k in SEGMENTS:
			var i := y * (SEGMENTS + 1) + k
			for n: int in [i, i + 1, i + SEGMENTS + 1, i + 1, i + SEGMENTS + 2, i + SEGMENTS + 1]:
				st.add_index(n)
	st.generate_normals()
	var mesh := st.commit()
	_shapes[key] = mesh
	return mesh


## Meio do saco no mundo, onde ele está agora.
func middle() -> Vector3:
	return to_global(Vector3(0, -_chain - length * 0.5, 0))


## Ponto da pele do saco virado para `from`, na altura `y` do mundo.
func skin_at(from: Vector3, y: float, side := 0.0) -> Vector3:
	var c := middle()
	var d := Vector2(from.x - c.x, from.z - c.z).normalized().rotated(side)
	return Vector3(c.x + d.x * radius * 0.96, y, c.z + d.y * radius * 0.96)


## Pancada: `dir` no piso do mundo, `power` de 0 a 2, `at` altura do mundo.
func hit(dir: Vector2, power: float, at: float) -> void:
	var arm := clampf((global_position.y - at) / (_chain + length), 0.35, 1.0)
	pace += dir.normalized() * power * 0.62 * arm
	dent = minf(1.0, dent + 0.6 * power)
	_dent_at = Vector3(-dir.normalized().x, 0.0, -dir.normalized().y)
	_spin += power * 0.5 * (1.0 if randf() > 0.5 else -1.0)


## Solto, o saco cuida de si. No treino quem dá o passo é o treino (`set_process(false)`), para os dois andarem juntos.
func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if swing.length_squared() + pace.length_squared() < 0.0000004 and dent < 0.002 and absf(_spin) < 0.001:
		return
	delta = minf(delta, 0.05)
	var pull := 9.81 * M / (_chain + length * 0.5) * (SNAP + 3.0 * held)
	pace -= swing * pull * delta
	pace *= exp(-(DRAG + 9.0 * held) * delta)
	swing = (swing + pace * delta).limit_length(0.62)
	dent *= exp(-11.0 * delta)
	_spin = (_spin - _twist * 2.0 * delta) * exp(-1.6 * delta)
	_twist += _spin * delta
	var lean := swing.length()
	basis = Basis(Vector3(swing.y, 0, -swing.x).normalized(), -lean) if lean > 0.0005 else Basis.IDENTITY
	_body.rotation.y = _twist
	var give := 1.0 - 0.055 * dent
	_body.scale = Vector3(give, 1.0 + 0.02 * dent, give)


var _dent_at := Vector3.ZERO


## Como o saco está em relação a quem bate: [quanto fugiu, com que velocidade foge], em metros e metros por segundo.
## Velocidade negativa é o saco voltando.
func drive(way: Vector2) -> Vector2:
	var arm := (_chain + length * 0.5) / M
	return Vector2(swing.dot(way), pace.dot(way)) * arm


## Pó do couro no golpe seco.
func puff(at: Vector3, away: Vector2, power: float) -> void:
	if _dust == null:
		_dust = CPUParticles3D.new()
		_dust.emitting = false
		_dust.one_shot = true
		_dust.explosiveness = 0.95
		_dust.amount = 14
		_dust.lifetime = 0.7
		_dust.local_coords = false
		_dust.spread = 62.0
		_dust.gravity = Vector3(0, -1.6, 0)
		_dust.damping_min = 5.0
		_dust.damping_max = 9.0
		_dust.scale_amount_min = 0.5
		_dust.scale_amount_max = 1.3
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.35))
		grow.add_point(Vector2(1, 1.0))
		_dust.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
		fade.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		_dust.color_ramp = fade
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.24 * M * 0.5
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		var soft := GradientTexture2D.new()
		soft.width = 32
		soft.height = 32
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		soft.gradient.offsets = PackedFloat32Array([0.0, 1.0])
		mat.albedo_texture = soft
		quad.material = mat
		_dust.mesh = quad
		add_child(_dust)
	_dust.global_position = at
	_dust.direction = Vector3(-away.x, 0.35, -away.y)
	_dust.initial_velocity_min = 2.0 * power
	_dust.initial_velocity_max = 5.5 * power
	_dust.restart()
