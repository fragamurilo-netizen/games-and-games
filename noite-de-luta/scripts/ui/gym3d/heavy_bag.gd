extends Node3D
## Saco de pancada: couro com costura, cintas e corrente. Balança como pêndulo e cede onde a mão entra.
const M := 4.08
const SEGMENTS := 22
## Atrito da corrente e do ar, por segundo.
const DRAG := 0.75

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
	_spin += power * 0.5 * (1.0 if randf() > 0.5 else -1.0)


func _process(delta: float) -> void:
	if swing.length_squared() + pace.length_squared() < 0.0000004 and dent < 0.002 and absf(_spin) < 0.001:
		return
	delta = minf(delta, 0.05)
	var pull := 9.81 * M / (_chain + length * 0.5)
	pace -= swing * pull * delta
	pace *= exp(-DRAG * delta)
	swing = (swing + pace * delta).limit_length(0.62)
	dent *= exp(-11.0 * delta)
	_spin = (_spin - _twist * 2.0 * delta) * exp(-1.6 * delta)
	_twist += _spin * delta
	var lean := swing.length()
	basis = Basis(Vector3(swing.y, 0, -swing.x).normalized(), -lean) if lean > 0.0005 else Basis.IDENTITY
	_body.rotation.y = _twist
	var give := 1.0 - 0.055 * dent
	_body.scale = Vector3(give, 1.0 + 0.02 * dent, give)
