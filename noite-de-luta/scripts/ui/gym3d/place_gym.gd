extends RefCounted
## A academia por dentro, em três portes: a sala de bairro, a academia de cidade e o centro de alto rendimento.
## As cores e o logo são da casa; aparelhos, paredes e luz mudam com o porte. Tudo em metros.
const Place := preload("res://scripts/ui/gym3d/place_set.gd")
const Bag := preload("res://scripts/ui/gym3d/heavy_bag.gd")
const Pear := preload("res://scripts/ui/gym3d/speed_bag.gd")
const Ball := preload("res://scripts/ui/gym3d/cord_ball.gd")
const STEEL := Color("#4A4F57")
const BLACK := Color("#16171A")
const CHROME := Color("#8D949C")
const WHITE := Color("#DAD8D2")

var s: Place
var c1 := Color("#B3262E")
var c2 := Color("#F1F0EC")
var tier := 1
var info := {}
var rng := RandomNumberGenerator.new()
## Sacos de pancada do lugar, na ordem em que foram pendurados.
var bags: Array = []
var pears: Array = []
var balls: Array = []


func build(place: Place, data: Dictionary) -> void:
	s = place
	info = data
	tier = clampi(int(data.get("tier", 1)), 0, 2)
	c1 = data.get("c1", c1)
	c2 = data.get("c2", c2)
	rng.seed = hash([data.get("seed", 1), "sala"])
	match tier:
		0:
			_local()
		1:
			_city()
		_:
			_elite()
	place.flush()


## Cor da casa que aguenta parede e acolchoado sem virar néon.
func _house(k := 0.0) -> Color:
	var c := c1 if c1.get_luminance() < 0.72 else c2
	c = Color.from_hsv(c.h, minf(c.s, 0.78), clampf(c.v, 0.20, 0.62))
	return c.lerp(BLACK, k)


func _accent() -> Color:
	return c2 if absf(c2.get_luminance() - _house().get_luminance()) > 0.25 else WHITE


# --- Salão -----------------------------------------------------------------------------------

func _shell(wall: Color, wall_mat: int, second: Color, floor_tint: Color, floor_mat: int, floor_second: Color, roof: Color) -> void:
	var x := s.size.x * 0.5
	var z := s.size.z * 0.5
	var h := s.size.y
	s.plane(Vector3(-x, 0, -z), Vector3(s.size.x, 0, 0), Vector3(0, 0, s.size.z), floor_tint, floor_mat, floor_second, 0.28)
	s.plane(Vector3(-x, h, z), Vector3(s.size.x, 0, 0), Vector3(0, 0, -s.size.z), roof, Place.SHEET_ROOF if tier > 0 else Place.CONCRETE, roof, 0.9)
	s.plane(Vector3(-x, h, -z), Vector3(s.size.x, 0, 0), Vector3(0, -h, 0), wall, wall_mat, second, 0.42)
	s.plane(Vector3(x, h, z), Vector3(-s.size.x, 0, 0), Vector3(0, -h, 0), wall, wall_mat, second, 0.42)
	s.plane(Vector3(-x, h, z), Vector3(0, 0, -s.size.z), Vector3(0, -h, 0), wall, wall_mat, second, 0.42)
	s.plane(Vector3(x, h, -z), Vector3(0, 0, s.size.z), Vector3(0, -h, 0), wall, wall_mat, second, 0.42)


## Faixa pintada na cor da casa, em volta do salão.
func _band(y: float, tall: float, tint: Color) -> void:
	var x := s.size.x * 0.5 - 0.012
	var z := s.size.z * 0.5 - 0.012
	s.box(Vector3(0, y, -z), Vector3(s.size.x, tall, 0.02), tint, Place.WALL)
	s.box(Vector3(0, y, z), Vector3(s.size.x, tall, 0.02), tint, Place.WALL)
	s.box(Vector3(-x, y, 0), Vector3(0.02, tall, s.size.z), tint, Place.WALL)
	s.box(Vector3(x, y, 0), Vector3(0.02, tall, s.size.z), tint, Place.WALL)


## Luminária de tubo: o corpo, o tubo aceso e a luz dela no salão.
func _strip(at: Vector3, long: float, along_x: bool, c := Color(1.0, 0.96, 0.90), e := 0.9, r := 5.4) -> void:
	var body := Vector3(long, 0.07, 0.16) if along_x else Vector3(0.16, 0.07, long)
	s.box(at, body, Color("#C9CBCD"), Place.METAL)
	s.box(at - Vector3(0, 0.045, 0), body * Vector3(0.97, 0.3, 0.6), c * 1.0, Place.GLOW)
	if at.y < s.size.y - 0.1:
		for k: float in [-0.4, 0.4]:
			var off := Vector3(long * k, 0, 0) if along_x else Vector3(0, 0, long * k)
			s.tube(at + off, Vector3(at.x + off.x, s.size.y, at.z + off.z), 0.006, BLACK)
	s.lamp(at - Vector3(0, 0.1, 0), c, e, r)


## Pendente industrial.
func _pendant(at: Vector3, c := Color(1.0, 0.86, 0.66), e := 1.0, r := 4.6) -> void:
	s.tube(at + Vector3(0, 0.16, 0), Vector3(at.x, s.size.y, at.z), 0.008, BLACK)
	s.tube(at + Vector3(0, 0.16, 0), at + Vector3(0, 0.04, 0), 0.07, BLACK)
	s.tube(at + Vector3(0, 0.05, 0), at - Vector3(0, 0.05, 0), 0.21, Color("#1E2228"), Place.METAL)
	s.tube(at - Vector3(0, 0.046, 0), at - Vector3(0, 0.058, 0), 0.185, c, Place.GLOW)
	s.halo(at - Vector3(0, 0.10, 0), Vector2(1.7, 1.1), Color(c, 0.34))
	s.lamp(at, c, e, r)


## Janelão com caixilho. `turn`: 0 na parede do fundo, PI/2 na da esquerda.
func _window(at: Vector3, span: Vector2, turn: float, sky: Color, rows := 3, cols := 4) -> void:
	var side := Vector3(cos(turn), 0, -sin(turn))
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at, Vector3(span.x, span.y, 0.03), sky, Place.GLOW, turn)
	for k in rows - 1:
		s.box(at + Vector3(0, span.y * (float(k + 1) / rows - 0.5), 0) + out * 0.03, Vector3(span.x, 0.045, 0.06), Color("#23262B"), Place.METAL, turn)
	for k in cols + 1:
		s.box(at + side * (span.x * (float(k) / cols - 0.5)) + out * 0.03, Vector3(0.05, span.y + 0.06, 0.08), Color("#23262B"), Place.METAL, turn)
	for k: float in [-0.5, 0.5]:
		s.box(at + Vector3(0, span.y * k, 0) + out * 0.04, Vector3(span.x + 0.1, 0.08, 0.14), Color("#2B2F35"), Place.METAL, turn)
	s.halo(at + out * 0.12, Vector2(span.x * 1.7, span.y * 2.1), Color(sky, 0.20), turn)
	s.lamp(at + out * 0.9, sky, 1.15, maxf(span.x, 3.0) * 1.35)


# --- Trocação --------------------------------------------------------------------------------

## Fileira de sacos numa viga. O primeiro é o do jogador.
func _bags(from: Vector3, step: Vector3, count: int, tall := 1.35) -> void:
	var last := from + step * (count - 1)
	var beam := 0.35 * step.normalized()
	s.box((from + last) * 0.5 + Vector3(0, 0.06, 0), Vector3(absf(last.x - from.x) + 0.9 if absf(step.x) > 0.1 else 0.12, 0.14, absf(last.z - from.z) + 0.9 if absf(step.z) > 0.1 else 0.12), Color("#2C3138"), Place.METAL)
	for k: Vector3 in [from - beam, last + beam]:
		s.tube(k + Vector3(0, 0.1, 0), Vector3(k.x, s.size.y, k.z), 0.03, Color("#2C3138"))
	for i in count:
		var at := from + step * i
		var bag := Bag.new()
		var tints := [_house(0.55), BLACK, _house(0.1), Color("#3A2A20")]
		bag.hang(s, at * Place.M, tall * Place.M, tints[i % tints.size()], _accent(), String(info.get("short", "")))
		bags.append(bag)
		s.post(Vector2(at.x, at.z), 0.20)
		s.shades.append([Vector3(at.x, 0.2, at.z), Vector3(0.16, 0.2, 0.16)])
	var face := Vector2(from.x, from.z + 1.0)
	s.spot("saco", "Saco de pancada", face, Vector2(from.x, from.z), 1.5)


## Peras na parede: `from` no piso, encostado nela; `out` para dentro da sala.
func _pears(from: Vector2, step: Vector2, count: int, out: Vector2) -> void:
	for i in count:
		var at := from + step * i
		var pear := Pear.new()
		pear.mount(s, Vector3(at.x, 0, at.y) * Place.M, Vector3(out.x, 0, out.y), [Color("#7A1F1B"), BLACK][i % 2])
		pears.append(pear)
	s.spot("pera", "Pera", from + out * 1.12, from + out * 0.46, 1.0)


## Bola de teto-solo; `face` é de onde o atleta bate.
func _cord(at: Vector2, face: Vector2) -> void:
	var ball := Ball.new()
	ball.hang(s, Vector3(at.x, 0, at.y), s.size.y - 0.06, _house(0.15), _accent())
	balls.append(ball)
	s.post(at, 0.16)
	s.shades.append([Vector3(at.x, 0.02, at.y), Vector3(0.12, 0.04, 0.12)])
	s.spot("teto", "Teto-solo", at + face * 0.85, at, 1.0)


## Grade de treino em oito lados, no piso ou no praticável.
func _cage(c: Vector2, r: float, rise := 0.0, gate := 2) -> void:
	var wire := ShaderMaterial.new()
	wire.shader = preload("res://scripts/ui/fight2d/cage_focus.gdshader")
	wire.set_shader_parameter("chain", FightView3D._chain_texture())
	wire.set_shader_parameter("cinema", false)
	wire.set_shader_parameter("focus", Vector3(c.x, 1.2, c.y) * Place.M)
	var tall := 1.78
	s.fences.append(Vector3(c.x, c.y, r))
	var corners: Array[Vector2] = []
	for i in 8:
		corners.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	var side := corners[0].distance_to(corners[1])
	wire.set_shader_parameter("repeats", Vector2(roundf(side / 0.075), roundf(tall / 0.075)))
	var pad := _house(0.15)
	for i in 8:
		var a := corners[i]
		var b := corners[(i + 1) % 8]
		var mid := (a + b) * 0.5
		var turn := -(b - a).angle()
		s.tube(Vector3(a.x, rise, a.y), Vector3(a.x, rise + tall + 0.06, a.y), 0.075, pad, Place.LEATHER)
		s.post(a, 0.10)
		if i == gate:
			continue
		s.tube(Vector3(a.x, rise + tall, a.y), Vector3(b.x, rise + tall, b.y), 0.055, pad, Place.LEATHER)
		s.tube(Vector3(a.x, rise + 0.07, a.y), Vector3(b.x, rise + 0.07, b.y), 0.06, pad, Place.LEATHER)
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(side, tall) * Place.M
		panel.mesh = quad
		panel.material_override = wire
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.position = Vector3(mid.x, rise + tall * 0.5, mid.y) * Place.M
		panel.rotation.y = turn
		s.add_child(panel)
		s.wall(mid, Vector2(side * 0.5, 0.05), turn)
	# Lona dentro da grade.
	var fan := CylinderMesh.new()
	fan.radial_segments = 8
	fan.rings = 0
	fan.top_radius = (r - 0.04) * Place.M
	fan.bottom_radius = fan.top_radius
	fan.height = 0.05 * Place.M
	var canvas := MeshInstance3D.new()
	canvas.mesh = fan
	canvas.rotation.y = TAU / 16.0
	canvas.position = Vector3(c.x, rise + 0.005, c.y) * Place.M
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("#8D8B84") if tier > 0 else Color("#77756E")
	coat.roughness = 0.9
	coat.emission_enabled = true
	coat.emission = Color("#55534E")
	canvas.material_override = coat
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(canvas)
	if info.get("logo") is Texture2D:
		var mark := s.picture(Vector3(c.x, rise + 0.036, c.y), Vector2(r * 0.72, r * 0.72), info.logo, 0.0, Color(0.74, 0.74, 0.74), true)
		mark.rotation = Vector3(-PI * 0.5, 0, 0)
	s.spot("sparring", "Octógono", c + Vector2.from_angle(TAU * (gate + 1.0) / 8.0) * (r + 0.7), c, 1.5)


func _ring(c: Vector2, half: float) -> void:
	var rise := 0.55
	s.block(Vector3(c.x, rise * 0.5, c.y), Vector3(half * 2.0 + 0.9, rise, half * 2.0 + 0.9), _house(0.35), Place.CLOTH)
	s.box(Vector3(c.x, rise + 0.02, c.y), Vector3(half * 2.0 + 0.9, 0.05, half * 2.0 + 0.9), Color("#7D8790"), Place.CLOTH)
	var ropes := [_house(), WHITE, _house(), Color("#2C4B7E")]
	for i in 4:
		var a := c + Vector2(half if i in [0, 1] else -half, half if i in [0, 3] else -half)
		var b := c + Vector2(half if i == 0 or i == 3 else -half, half if i in [0, 3] else -half)
		b = c + [Vector2(half, -half), Vector2(-half, -half), Vector2(-half, half), Vector2(half, half)][i]
		s.tube(Vector3(a.x, rise, a.y), Vector3(a.x, rise + 1.42, a.y), 0.05, STEEL)
		s.box(Vector3(a.x, rise + 0.85, a.y), Vector3(0.24, 1.1, 0.24), [_house(), WHITE, Color("#2C4B7E"), WHITE][i], Place.LEATHER, PI * 0.25)
		for k in 4:
			var y := rise + 0.42 + 0.30 * k
			s.tube(Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), 0.022, ropes[k], Place.LEATHER)


## Tatame e acolchoado de parede.
func _mats(c: Vector2, span: Vector2, tint: Color) -> void:
	s.plane(Vector3(c.x - span.x * 0.5, 0.034, c.y - span.y * 0.5), Vector3(span.x, 0, 0), Vector3(0, 0, span.y), tint, Place.MAT, tint, 0.3)
	for k: float in [-0.5, 0.5]:
		s.box(Vector3(c.x + span.x * k, 0.015, c.y), Vector3(0.05, 0.036, span.y), tint.darkened(0.4), Place.LEATHER)
		s.box(Vector3(c.x, 0.015, c.y + span.y * k), Vector3(span.x, 0.036, 0.05), tint.darkened(0.4), Place.LEATHER)


func _wall_pads(from: Vector3, step: Vector3, count: int, tint: Color, other: Color) -> void:
	var turn := atan2(-step.z, step.x)
	for i in count:
		s.box(from + step * i + Vector3(0, 0.95, 0), Vector3(step.length() - 0.03, 1.82, 0.09), tint if i % 2 == 0 else other, Place.LEATHER, turn)


# --- Força -----------------------------------------------------------------------------------

func _plate(at: Vector3, r: float, tint: Color, along := Vector3.BACK) -> void:
	s.tube(at - along * 0.022, at + along * 0.022, r, tint, Place.LEATHER)
	s.tube(at - along * 0.026, at + along * 0.026, r * 0.28, CHROME)


## Gaiola de agachamento, de frente para +X (o atleta fica no meio, olhando para a parede).
func _rack(c: Vector2, turn := 0.0) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	var frame := _house(0.1) if tier > 0 else STEEL
	for x: float in [0.10, 0.95]:
		for z: float in [-0.58, 0.58]:
			s.box(at.call(x, 1.15, z), Vector3(0.075, 2.3, 0.075), frame, Place.METAL, turn)
	for z: float in [-0.58, 0.58]:
		s.box(at.call(0.52, 2.27, z), Vector3(0.9, 0.07, 0.07), frame, Place.METAL, turn)
		s.box(at.call(0.52, 0.05, z), Vector3(1.0, 0.08, 0.08), frame, Place.METAL, turn)
		s.box(at.call(0.05, 1.42, z), Vector3(0.10, 0.05, 0.06), CHROME, Place.METAL, turn)
	s.box(at.call(0.95, 2.27, 0.0), Vector3(0.07, 0.07, 1.16), frame, Place.METAL, turn)
	for z: float in [-0.74, 0.74]:
		for k in 3:
			_plate(at.call(0.95, 0.42 + 0.48 * k, z), [0.22, 0.20, 0.16][k], [BLACK, _house(0.2), BLACK][k], Vector3(0, 0, 1).rotated(Vector3.UP, turn))
	s.box(at.call(0.0, 0.012, 0.0), Vector3(2.2, 0.03, 2.3), Color("#1C1D20"), Place.RUBBER, turn)
	s.shade(at.call(0.6, 0.5, 0.0), Vector3(0.9, 1.0, 1.3), turn)
	s.wall(Vector2(at.call(0.62, 0, 0).x, at.call(0.62, 0, 0).z), Vector2(0.45, 0.72), turn)
	s.props["rack"] = {"at": at.call(-0.35, 0, 0), "turn": turn}
	s.spot("forca", "Barra", Vector2(at.call(-1.05, 0, 0).x, at.call(-1.05, 0, 0).z), c, 1.2)


func _bench(c: Vector2, turn := 0.0) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	s.box(at.call(0, 0.43, 0), Vector3(1.22, 0.09, 0.30), BLACK, Place.LEATHER, turn)
	for x: float in [-0.45, 0.45]:
		s.box(at.call(x, 0.20, 0), Vector3(0.06, 0.40, 0.26), STEEL, Place.METAL, turn)
	for z: float in [-0.52, 0.52]:
		s.box(at.call(-0.62, 0.55, z), Vector3(0.06, 1.1, 0.06), STEEL, Place.METAL, turn)
	s.tube(at.call(-0.56, 1.06, -1.05), at.call(-0.56, 1.06, 1.05), 0.014, CHROME)
	for z: float in [-0.86, 0.86]:
		_plate(at.call(-0.56, 1.06, z), 0.22, BLACK, Vector3(0, 0, 1).rotated(Vector3.UP, turn))
	s.shade(at.call(0, 0.25, 0), Vector3(1.3, 0.5, 0.5), turn)
	s.wall(c, Vector2(0.68, 0.34), turn, 1.1)


func _dumbbells(from: Vector3, step: Vector3, count: int) -> void:
	var turn := atan2(-step.z, step.x)
	var out := Vector3(sin(turn), 0, cos(turn))
	var mid := from + step * (count - 1) * 0.5
	var long := step.length() * count + 0.1
	for k in 2:
		s.box(mid + Vector3(0, 0.38 + 0.42 * k, 0) + out * (0.10 - 0.12 * k), Vector3(long, 0.04, 0.34), STEEL, Place.METAL, turn)
	for x: float in [-0.5, 0.5]:
		s.box(mid + step.normalized() * long * x * 0.94 + Vector3(0, 0.45, 0), Vector3(0.06, 0.9, 0.42), BLACK, Place.METAL, turn)
	for k in 2:
		for i in count:
			var at := from + step * i + Vector3(0, 0.47 + 0.42 * k, 0) + out * (0.10 - 0.12 * k)
			var r := 0.052 + 0.0045 * i + 0.012 * (1 - k)
			s.tube(at - out * 0.14, at - out * 0.055, r, BLACK, Place.LEATHER)
			s.tube(at + out * 0.055, at + out * 0.14, r, BLACK, Place.LEATHER)
			s.tube(at - out * 0.06, at + out * 0.06, 0.015, CHROME)
	s.shade(mid + Vector3(0, 0.45, 0), Vector3(long, 0.9, 0.42), turn)
	s.wall(Vector2(mid.x, mid.z), Vector2(long * 0.5, 0.24), turn, 1.0)


## Esteira virada para `turn` (0 olha para +X).
func _treadmill(c: Vector2, turn: float, mine := false) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	s.box(at.call(0, 0.09, 0), Vector3(1.75, 0.14, 0.78), Color("#202226"), Place.METAL, turn)
	s.box(at.call(-0.08, 0.165, 0), Vector3(1.45, 0.02, 0.52), Color("#0E0F11"), Place.RUBBER, turn)
	for z: float in [-0.35, 0.35]:
		s.tube(at.call(0.72, 0.15, z), at.call(0.88, 1.22, z), 0.028, STEEL)
		s.tube(at.call(0.86, 1.08, z), at.call(0.38, 1.02, z), 0.02, BLACK, Place.LEATHER)
	s.box(at.call(0.92, 1.28, 0), Vector3(0.07, 0.30, 0.72), BLACK, Place.METAL, turn)
	s.box(at.call(0.882, 1.31, 0), Vector3(0.012, 0.17, 0.42), Color("#3E7FB0") if mine else Color("#24506E"), Place.GLOW, turn)
	s.shade(at.call(0, 0.12, 0), Vector3(1.75, 0.24, 0.78), turn)
	if mine:
		s.props["esteira"] = {"at": at.call(-0.02, 0.175, 0), "turn": turn}
		s.wall(Vector2(at.call(0.3, 0, 0).x, at.call(0.3, 0, 0).z), Vector2(0.62, 0.40), turn, 1.3)
		s.spot("corrida", "Esteira", Vector2(at.call(-1.25, 0, 0).x, at.call(-1.25, 0, 0).z), c, 1.2)
	else:
		s.wall(c, Vector2(0.9, 0.40), turn, 1.3)


func _kettles(from: Vector3, step: Vector3, count: int) -> void:
	for i in count:
		var at := from + step * i
		var r := 0.085 + 0.008 * i
		s.ball(at + Vector3(0, r, 0), Vector3.ONE * r * 2.0, [BLACK, _house(0.2), Color("#3D3F42")][i % 3], Place.PAINT)
		s.tube(at + Vector3(-r * 0.62, r * 1.6, 0), at + Vector3(-r * 0.5, r * 2.5, 0), 0.013, BLACK)
		s.tube(at + Vector3(r * 0.62, r * 1.6, 0), at + Vector3(r * 0.5, r * 2.5, 0), 0.013, BLACK)
		s.tube(at + Vector3(-r * 0.55, r * 2.5, 0), at + Vector3(r * 0.55, r * 2.5, 0), 0.014, BLACK)


# --- Vida da casa ----------------------------------------------------------------------------

func _lockers(from: Vector3, step: Vector3, count: int) -> void:
	var turn := atan2(-step.z, step.x)
	var out := Vector3(sin(turn), 0, cos(turn))
	for i in count:
		var at := from + step * i
		var tint := _house(0.25) if i % 4 == 1 else Color("#3B424C")
		s.box(at + Vector3(0, 0.98, 0), Vector3(step.length() - 0.015, 1.9, 0.46), tint, Place.METAL, turn)
		for k in 3:
			s.box(at + Vector3(0, 1.72 - 0.05 * k, 0) + out * 0.235, Vector3(step.length() * 0.5, 0.014, 0.01), BLACK, Place.PAINT, turn)
		s.box(at + step.normalized() * step.length() * 0.3 + Vector3(0, 1.05, 0) + out * 0.24, Vector3(0.022, 0.12, 0.03), CHROME, Place.METAL, turn)
	var mid := from + step * (count - 1) * 0.5
	s.shade(mid + Vector3(0, 0.9, 0), Vector3(step.length() * count, 1.8, 0.46), turn)
	s.wall(Vector2(mid.x, mid.z), Vector2(step.length() * count * 0.5, 0.26), turn)


func _seat(c: Vector2, long: float, turn := 0.0) -> void:
	s.block(Vector3(c.x, 0.44, c.y), Vector3(long, 0.05, 0.36), Color("#7B5433"), Place.WOOD, turn)
	for k: float in [-0.4, 0.4]:
		var p := Vector2(long * k, 0).rotated(-turn)
		s.box(Vector3(c.x + p.x, 0.21, c.y + p.y), Vector3(0.06, 0.42, 0.30), BLACK, Place.METAL, turn)


## Mesa do treinador: notebook, prancheta e as fotos da casa atrás.
func _desk(c: Vector2, turn := 0.0) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	s.block(at.call(0, 0.74, 0), Vector3(1.5, 0.05, 0.68), Color("#5C4330"), Place.WOOD, turn)
	s.box(at.call(0, 0.40, 0.28), Vector3(1.42, 0.62, 0.03), Color("#24272C"), Place.PAINT, turn)
	for x: float in [-0.68, 0.68]:
		s.box(at.call(x, 0.37, 0), Vector3(0.05, 0.72, 0.62), BLACK, Place.METAL, turn)
	s.box(at.call(0.12, 0.775, 0.02), Vector3(0.34, 0.016, 0.24), Color("#2E3238"), Place.METAL, turn)
	s.box(at.call(0.12, 0.89, 0.15), Vector3(0.34, 0.22, 0.014), Color("#2E3238"), Place.METAL, turn)
	s.box(at.call(-0.42, 0.775, -0.04), Vector3(0.22, 0.012, 0.31), WHITE, Place.PAINT, turn + 0.2)
	s.tube(at.call(0.55, 0.765, -0.14), at.call(0.55, 0.875, -0.14), 0.04, _house(), Place.PAINT)


func _scale(c: Vector2) -> void:
	s.box(Vector3(c.x, 0.05, c.y), Vector3(0.52, 0.08, 0.56), Color("#2A2D32"), Place.METAL)
	s.box(Vector3(c.x, 0.096, c.y), Vector3(0.46, 0.012, 0.50), CHROME, Place.METAL)
	s.tube(Vector3(c.x, 0.05, c.y - 0.27), Vector3(c.x, 1.18, c.y - 0.27), 0.025, CHROME)
	s.box(Vector3(c.x, 1.24, c.y - 0.26), Vector3(0.26, 0.16, 0.05), BLACK, Place.METAL)
	s.box(Vector3(c.x, 1.245, c.y - 0.232), Vector3(0.19, 0.085, 0.01), Color("#B5301F"), Place.GLOW)
	s.shade(Vector3(c.x, 0.1, c.y), Vector3(0.5, 0.2, 0.55))
	s.wall(c - Vector2(0, 0.27), Vector2(0.14, 0.08), 0.0, 1.2)
	s.props["balanca"] = {"at": Vector3(c.x, 0.10, c.y)}
	s.spot("balanca", "Balança", c + Vector2(0, 0.75), c, 1.0)


func _trophies(c: Vector2, turn: float, wins: int) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	s.box(at.call(0, 1.05, 0), Vector3(2.1, 2.1, 0.06), Color("#1D1F23"), Place.WOOD, turn)
	for k in 4:
		s.box(at.call(0, 0.32 + 0.52 * k, 0.16), Vector3(2.1, 0.03, 0.32), Color("#3A2C21"), Place.WOOD, turn)
		if tier > 0:
			s.box(at.call(0, 0.80 + 0.52 * k if k < 3 else 2.06, 0.06), Vector3(1.9, 0.012, 0.02), Color("#FFD9A0"), Place.GLOW, turn)
	s.lamp(at.call(0, 1.4, 0.7), Color(1.0, 0.82, 0.55), 0.5, 1.6)
	var gold := Color("#C8932E")
	var cups := clampi(3 + tier * 4 + wins, 3, 14)
	for i in cups:
		var row := i % 3
		var x := -0.85 + 0.40 * floorf(i / 3.0) + rng.randf_range(-0.05, 0.05)
		var y := 0.35 + 0.52 * row
		var k := rng.randf_range(0.75, 1.25)
		s.box(at.call(x, y + 0.03, 0.17), Vector3(0.10, 0.06, 0.10), BLACK, Place.WOOD, turn)
		s.tube(at.call(x, y + 0.05, 0.17), at.call(x, y + 0.15 * k, 0.17), 0.013, gold)
		s.ball(at.call(x, y + 0.21 * k, 0.17), Vector3(0.11, 0.14, 0.11) * k, gold, Place.METAL)
	s.wall(Vector2(at.call(0, 0, 0.12).x, at.call(0, 0, 0.12).z), Vector2(1.08, 0.26), turn)
	s.spot("quadro", "Parede da casa", Vector2(at.call(0, 0, 1.2).x, at.call(0, 0, 1.2).z), Vector2(at.call(0, 0, 0.1).x, at.call(0, 0, 0.1).z), 1.1)


func _physio(c: Vector2, turn := 0.0) -> void:
	s.block(Vector3(c.x, 0.70, c.y), Vector3(1.9, 0.10, 0.66), Color("#2D5A66"), Place.LEATHER, turn)
	for k: float in [-0.75, 0.75]:
		var p := Vector2(k, 0).rotated(-turn)
		s.box(Vector3(c.x + p.x, 0.33, c.y + p.y), Vector3(0.06, 0.66, 0.54), CHROME, Place.METAL, turn)
	var h := Vector2(-0.72, 0).rotated(-turn)
	s.ball(Vector3(c.x + h.x, 0.80, c.y + h.y), Vector3(0.34, 0.12, 0.52), WHITE, Place.CLOTH)
	var side := Vector2(0, 1.0).rotated(-turn)
	s.spot("fisio", "Maca do fisioterapeuta", c + side, c, 1.1)


func _tv(at: Vector3, span: Vector2, turn: float, seat: Vector2) -> void:
	s.box(at, Vector3(span.x, span.y, 0.05), BLACK, Place.METAL, turn)
	var out := Vector3(sin(turn), 0, cos(turn))
	s.slice(at + out * 0.030, span - Vector2(0.06, 0.06), load(ART[0]), Rect2(0.02, 0.0, 0.96, 1.0), turn, Color(1, 1, 1))
	s.lamp(at + out * 0.5, Color("#6FA6D8"), 0.35, 2.0)
	s.props["tv"] = {"at": at + out * 0.034, "turn": turn, "span": span - Vector2(0.07, 0.07)}
	s.spot("video", "Sala de vídeo", seat, Vector2(at.x, at.z), 1.1)


func _cooler(c: Vector2) -> void:
	s.box(Vector3(c.x, 0.48, c.y), Vector3(0.32, 0.96, 0.32), WHITE, Place.PAINT)
	s.tube(Vector3(c.x, 0.97, c.y), Vector3(c.x, 1.34, c.y), 0.135, Color("#4E8FB8"), Place.METAL)
	s.shade(Vector3(c.x, 0.5, c.y), Vector3(0.32, 1.0, 0.32))
	s.wall(c, Vector2(0.18, 0.18))


func _door(at: Vector3, turn: float, title: String) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at + Vector3(0, 1.08, 0), Vector3(1.75, 2.24, 0.10), BLACK, Place.METAL, turn)
	for k: float in [-0.42, 0.42]:
		var side := Vector3(cos(turn), 0, -sin(turn)) * k
		s.box(at + side + Vector3(0, 1.06, 0) + out * 0.03, Vector3(0.78, 2.08, 0.08), Color("#1B2C39"), Place.METAL, turn)
		s.box(at + side + Vector3(0, 1.28, 0) + out * 0.072, Vector3(0.60, 1.42, 0.01), Color("#B9D2E4") * 0.85, Place.GLOW, turn)
	s.box(at + Vector3(0, 2.42, 0) + out * 0.05, Vector3(0.62, 0.20, 0.05), Color("#1E7A3C"), Place.GLOW, turn)
	s.words(at + Vector3(0, 2.42, 0) + out * 0.085, title, 0.13, Color.WHITE, turn, true)
	s.lamp(at + Vector3(0, 1.4, 0) + out * 0.8, Color("#C7DCEB"), 0.5, 2.6)


func _logo_wall(at: Vector3, tall: float, turn: float, title: String) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	var side := Vector3(cos(turn), 0, -sin(turn))
	var wide := tall * 0.62 * maxf(3.0, title.length() * 0.52)
	if info.get("logo") is Texture2D:
		s.picture(at - side * (wide * 0.5 + tall * 0.25) + out * 0.02, Vector2(tall * 1.5, tall * 1.5), info.logo, turn, Color(0.95, 0.95, 0.95), true)
		at += side * tall * 0.55
	s.words(at + out * 0.03, title.to_upper(), tall, WHITE, turn)


# --- Parede com história ---------------------------------------------------------------------

const FLAGS := preload("res://scripts/ui/components/nation_flag.gd")
const ART := ["res://assets/ui/cenarios/octogono.webp", "res://assets/ui/cenarios/passarela.webp", "res://assets/ui/cenarios/arena.webp"]


## Bandeiras de quem treina na casa.
func _flags(from: Vector3, step: Vector3, turn: float, tall := 0.62) -> void:
	var codes: Array = info.get("flags", ["BRA", "USA", "MEX"])
	var atlas := Vector2(FLAGS.FLAGS.get_size())
	for i in mini(codes.size(), 8):
		var index := FLAGS._codes.find(String(codes[i]))
		if index < 0:
			continue
		var part := Rect2(Vector2(104 * (index % 16) + 4, 72 * (index >> 4) + 4) / atlas, Vector2(96, 64) / atlas)
		s.slice(from + step * i, Vector2(tall * 1.5, tall), FLAGS.FLAGS, part, turn, Color(0.80, 0.80, 0.80))


## Cartaz de uma noite em que alguém da casa lutou: {"a","b","when"}.
func _poster(at: Vector3, turn: float, tall: float, card: Dictionary, pick: int) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	if card.get("tex") is Texture2D:
		# O cartaz que ele mesmo fez no estúdio, do jeito que saiu.
		s.box(at, Vector3(tall * 0.667 + 0.05, tall + 0.05, 0.02), BLACK, Place.PAINT, turn)
		s.picture(at + out * 0.014, Vector2(tall * 0.667, tall), card.tex, turn, Color(0.86, 0.86, 0.86))
		return
	var wide := tall * 0.70
	s.box(at, Vector3(wide + 0.05, tall + 0.05, 0.02), BLACK, Place.PAINT, turn)
	var art: Texture2D = load(ART[pick % ART.size()])
	s.slice(at + out * 0.014, Vector2(wide, tall), art, Rect2(0.16 + 0.09 * (pick % 4), 0.02, 0.3885, 0.9866), turn, [Color(0.95, 0.62, 0.58), Color(0.66, 0.78, 0.98), Color(0.98, 0.86, 0.62)][pick % 3])
	var names := [String(card.get("a", "")), String(card.get("b", ""))]
	for k in 2:
		var text: String = names[k].to_upper()
		var size := minf(tall * 0.125, wide * 1.72 / maxf(5.0, text.length()))
		s.words(at + out * 0.018 + Vector3(0, tall * (-0.14 - 0.145 * k), 0), text, size, Color.WHITE, turn, true)
	s.words(at + out * 0.018 + Vector3(0, -tall * 0.41, 0), String(card.get("when", "")), tall * 0.055, Color(1, 1, 1, 0.78), turn, true, UfcTv.heavy())
	s.box(at + out * 0.016 + Vector3(0, -tall * 0.215, 0), Vector3(wide * 0.30, tall * 0.006, 0.004), _house(), Place.GLOW, turn)


func _posters(places: Array, turn: float, tall: float, skip := 0) -> void:
	var cards: Array = info.get("posters", [])
	for i in places.size():
		if skip + i < cards.size():
			_poster(places[i], turn, tall, cards[skip + i], skip + i)


func _clock(at: Vector3, turn: float) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at, Vector3(0.78, 0.30, 0.07), BLACK, Place.METAL, turn)
	s.props["relogio"] = s.words(at + out * 0.042, String(info.get("clock", "08:00")), 0.21, Color("#FF4A36"), turn, true)


## Coisas que ficam pelo chão e penduradas: garrafa, toalha, luva, bola medicinal.
func _clutter(c: Vector2, seat_y: float) -> void:
	var tint := _house(0.1)
	s.tube(Vector3(c.x, seat_y, c.y), Vector3(c.x, seat_y + 0.20, c.y), 0.035, Color("#8FC3E0"), Place.PAINT)
	s.tube(Vector3(c.x, seat_y + 0.20, c.y), Vector3(c.x, seat_y + 0.235, c.y), 0.02, WHITE, Place.PAINT)
	s.box(Vector3(c.x + 0.02, seat_y + 0.015, c.y + 0.36), Vector3(0.30, 0.03, 0.24), WHITE, Place.CLOTH, 0.3)
	for k: float in [0.0, 0.19]:
		s.ball(Vector3(c.x + 0.03, seat_y + 0.07, c.y - 0.42 - k), Vector3(0.17, 0.14, 0.15), tint, Place.LEATHER)


func _medicine(from: Vector3, step: Vector3, count: int) -> void:
	for i in count:
		var r := 0.15 - 0.008 * i
		s.ball(from + step * i + Vector3(0, r, 0), Vector3.ONE * r * 2.0, [_house(0.2), BLACK, Color("#3E4B58")][i % 3], Place.LEATHER)


## Lugares onde os colegas treinam enquanto o jogador anda. Ver `gym_life.gd`.
func _posts(rows: Array) -> void:
	s.props["postos"] = rows


# --- Os três portes --------------------------------------------------------------------------

## Academia de bairro: garagem comprida, tijolo, pé-direito baixo e pouca coisa, toda usada.
func _local() -> void:
	s.size = Vector3(11.0, 3.5, 9.0)
	s.ambience = Color(0.23, 0.23, 0.25)
	for k: float in [-3.0, 0.9]:
		_strip(Vector3(k, 3.28, -1.9), 1.5, true, Color(0.96, 0.98, 1.0), 0.80, 3.8)
		_strip(Vector3(k + 0.6, 3.28, 2.0), 1.5, true, Color(0.96, 0.98, 1.0), 0.74, 3.8)
	_pendant(Vector3(4.1, 2.55, -1.9), Color(1.0, 0.80, 0.55), 0.95, 3.2)
	_window(Vector3(-5.46, 2.35, -0.4), Vector2(2.3, 0.85), PI * 0.5, Color("#F4C58E"), 2, 3)
	s.shaft(Vector3(-5.4, 2.5, -0.4), Vector3(-1.9, 0.1, 0.9), Color("#FFC98A"), 0.5, 1.1, 0.30)
	_shell(Color("#8C5540"), Place.BRICK, Color("#8D8377"), Color("#5E5D5A"), Place.CONCRETE, Color("#4A4A48"), Color("#55534F"))
	_mats(Vector2(-2.9, -1.6), Vector2(4.6, 5.0), _house(0.30))
	_wall_pads(Vector3(-4.7, 0.05, -4.44), Vector3(1.15, 0, 0), 4, _house(0.2), BLACK)
	_bags(Vector3(1.2, 2.95, -3.1), Vector3(1.35, 0, 0), 2, 1.2)
	_pears(Vector2(0.0, -4.46), Vector2.ZERO, 1, Vector2(0, 1))
	_cord(Vector2(1.9, -0.75), Vector2(0, 1))
	_rack(Vector2(4.0, 1.2), 0.0)
	_bench(Vector2(2.5, 3.3), PI * 0.5)
	_kettles(Vector3(1.0, 0.0, 4.15), Vector3(0.28, 0, 0), 4)
	_scale(Vector2(-0.9, 3.55))
	_seat(Vector2(-2.6, 4.1), 1.7)
	_trophies(Vector2(-4.9, 3.3), PI * 0.5, int(info.get("wins", 0)))
	_desk(Vector2(4.75, -2.1), PI * 0.5)
	_tv(Vector3(5.46, 1.78, -3.5), Vector2(1.25, 0.72), -PI * 0.5, Vector2(3.9, -3.5))
	_door(Vector3(0.6, 0, 4.47), PI, "SAÍDA")
	_logo_wall(Vector3(-2.6, 2.58, -4.44), 0.42, 0.0, String(info.get("name", "Academia")))
	_cooler(Vector2(5.15, 3.9))
	_posters([Vector3(5.47, 1.95, -1.75), Vector3(5.47, 1.95, -0.95), Vector3(5.47, 1.95, -0.15)], -PI * 0.5, 0.98)
	_posters([Vector3(-5.47, 1.55, 1.75)], PI * 0.5, 0.90, 3)
	_flags(Vector3(-3.9, 2.75, 4.47), Vector3(1.15, 0, 0), PI, 0.52)
	_clock(Vector3(2.6, 2.65, 4.45), PI)
	_clutter(Vector2(-2.9, 4.1), 0.465)
	_medicine(Vector3(5.1, 0, 2.6), Vector3(0, 0, 0.34), 3)
	_posts([{"act": "saco", "bag": 1}, {"act": "sombra", "at": Vector2(-3.9, -2.9), "face": 0.6}, {"act": "corda", "at": Vector2(-0.3, -1.5), "face": 1.2},
		{"act": "senta", "at": Vector2(-3.0, 4.1), "face": -PI * 0.5}, {"act": "rosca", "at": Vector2(1.6, 1.9), "face": PI}])
	s.spot("tatame", "Tatame", Vector2(-2.6, 1.3), Vector2(-2.9, -1.0), 1.6)
	s.spot("saida", "Ir para casa", Vector2(0.6, 3.75), Vector2(0.6, 4.4), 0.9)
	s.spot("treinador", "", Vector2(3.3, -1.3), Vector2(4.1, -1.7), 1.1)


## Academia de cidade: galpão pintado na cor da casa, grade de treino, sacos e musculação.
func _city() -> void:
	s.size = Vector3(17.0, 4.8, 12.5)
	s.ambience = Color(0.27, 0.28, 0.31)
	for x: float in [-5.6, -0.4, 4.9]:
		for z: float in [-3.6, 0.9]:
			_strip(Vector3(x, 4.25, z), 2.2, true, Color(1.0, 0.97, 0.92), 0.92, 4.8)
	for x: float in [-5.0, 0.0, 5.0]:
		_window(Vector3(x, 3.55, -6.2), Vector2(3.1, 1.15), 0.0, Color("#CFE2F2"), 2, 5)
	s.shaft(Vector3(-5.0, 3.6, -6.1), Vector3(-2.6, 0.1, -1.6), Color("#DCEBFA"), 0.7, 1.4, 0.22)
	s.shaft(Vector3(5.0, 3.6, -6.1), Vector3(6.4, 0.1, -1.8), Color("#DCEBFA"), 0.7, 1.4, 0.22)
	_shell(Color("#B7B4AD"), Place.WALL, Color("#B7B4AD"), Color("#3A3C40"), Place.RUBBER, Color("#8B8F96"), Color("#4C4F54"))
	_band(1.30, 0.34, _house())
	_band(1.52, 0.06, _accent())
	for x: float in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		s.box(Vector3(x, 4.62, 0), Vector3(0.18, 0.30, 12.4), Color("#33373D"), Place.METAL)
	s.tube(Vector3(-8.2, 4.35, 2.9), Vector3(8.2, 4.35, 2.9), 0.19, CHROME, Place.METAL)
	_cage(Vector2(-4.9, -2.5), 2.95, 0.0, 1)
	_bags(Vector3(1.5, 3.55, -4.4), Vector3(1.42, 0, 0), 4, 1.4)
	_pears(Vector2(2.2, -6.21), Vector2(1.42, 0), 3, Vector2(0, 1))
	_cord(Vector2(3.6, -1.7), Vector2(0, 1))
	_mats(Vector2(-4.9, 3.6), Vector2(6.6, 4.6), _house(0.15))
	_wall_pads(Vector3(-8.44, 0.05, 5.4), Vector3(0, 0, -1.25), 4, _house(0.1), BLACK)
	_wall_pads(Vector3(-7.6, 0.05, 6.19), Vector3(1.25, 0, 0), 5, _house(0.1), BLACK)
	_rack(Vector2(6.9, 0.4), 0.0)
	_dumbbells(Vector3(8.18, 0, 2.4), Vector3(0, 0, 0.36), 8)
	_bench(Vector2(5.0, 1.9), PI)
	_treadmill(Vector2(5.9, 5.0), 0.0, true)
	_treadmill(Vector2(5.9, 3.75), 0.0)
	_kettles(Vector3(3.3, 0.0, 5.85), Vector3(0.32, 0, 0), 5)
	_scale(Vector2(0.1, 5.35))
	_trophies(Vector2(-0.9, -6.12), 0.0, int(info.get("wins", 0)))
	_desk(Vector2(7.5, -3.2), PI * 0.5)
	_physio(Vector2(7.2, -1.35), 0.0)
	_tv(Vector3(8.42, 2.05, -5.0), Vector2(2.0, 1.13), -PI * 0.5, Vector2(6.6, -5.0))
	_door(Vector3(1.55, 0, 6.2), PI, "SAÍDA")
	_cooler(Vector2(-1.35, 5.95))
	_lockers(Vector3(3.05, 0, 5.98), Vector3(0.45, 0, 0), 4)
	_posters([Vector3(-7.45, 2.35, -6.22), Vector3(-2.65, 2.35, -6.22), Vector3(7.35, 2.35, -6.22)], 0.0, 1.16)
	_posters([Vector3(8.47, 2.35, 4.6), Vector3(8.47, 2.35, 5.5)], -PI * 0.5, 1.10, 3)
	_flags(Vector3(-8.47, 3.35, 4.2), Vector3(0, 0, -1.25), PI * 0.5, 0.74)
	_clock(Vector3(1.55, 3.2, 6.21), PI)
	_clutter(Vector2(-0.4, 1.3), 0.465)
	_medicine(Vector3(8.2, 0, -0.35), Vector3(0, 0, 0.36), 4)
	_seat(Vector2(-0.4, 1.0), 1.9, PI * 0.5)
	_logo_wall(Vector3(-5.2, 2.55, 6.2), 0.62, PI, String(info.get("name", "Academia")))
	_logo_wall(Vector3(8.44, 3.25, 1.6), 0.5, -PI * 0.5, String(info.get("name", "Academia")))
	_posts([{"act": "dupla", "at": Vector2(-5.1, -2.7), "face": 0.3}, {"act": "dupla", "at": Vector2(-5.1, -2.7), "face": 0.3 + PI}, {"act": "saco", "bag": 2}, {"act": "pera", "pear": 2}, {"act": "corda", "at": Vector2(-0.5, -3.9), "face": 0.9},
		{"act": "senta", "at": Vector2(-0.4, 0.45), "face": 0.0}, {"act": "sombra", "at": Vector2(-6.4, 4.5), "face": -0.5}, {"act": "rosca", "at": Vector2(7.2, 3.0), "face": PI}])
	s.spot("tatame", "Tatame", Vector2(-3.4, 1.9), Vector2(-4.9, 3.6), 1.7)
	s.spot("saida", "Ir para casa", Vector2(1.55, 5.4), Vector2(1.55, 6.1), 0.9)
	s.spot("treinador", "", Vector2(0.6, -1.2), Vector2(0.0, -1.9), 1.1)


## Centro de alto rendimento: pé-direito alto, octógono oficial, ringue, pista de força e vidro.
func _elite() -> void:
	s.size = Vector3(23.0, 6.4, 16.0)
	s.ambience = Color(0.25, 0.27, 0.31)
	for x: float in [-8.0, -2.7, 2.7, 8.0]:
		for z: float in [-5.4, -0.6, 4.4]:
			_strip(Vector3(x, 5.5, z), 3.0, z > 0.0, Color(0.97, 0.98, 1.0), 0.86, 5.4)
	for x: float in [-8.3, -4.15, 0.0, 4.15, 8.3]:
		_window(Vector3(x, 4.35, -7.95), Vector2(3.7, 2.1), 0.0, Color("#BFD8EE"), 2, 4)
	for x: float in [-8.3, 0.0, 8.3]:
		s.shaft(Vector3(x, 4.6, -7.8), Vector3(x + 2.4, 0.1, -2.6), Color("#D6E8FA"), 0.9, 1.9, 0.20)
	_shell(Color("#55585E"), Place.WALL, Color("#55585E"), Color("#2C2E32"), Place.RUBBER, Color("#6F7681"), Color("#2E3238"))
	_band(0.62, 1.24, Color("#25282D"))
	_band(1.28, 0.05, _house())
	for x: float in [-9.2, -4.6, 0.0, 4.6, 9.2]:
		s.box(Vector3(x, 6.15, 0), Vector3(0.22, 0.42, 15.9), Color("#24272C"), Place.METAL)
	for z: float in [-3.0, 2.0]:
		s.tube(Vector3(-11.2, 5.9, z), Vector3(11.2, 5.9, z), 0.26, CHROME, Place.METAL)
	_cage(Vector2(-6.4, -3.1), 3.9, 0.0, 1)
	_ring(Vector2(1.7, -4.4), 2.4)
	_bags(Vector3(6.2, 4.4, -5.9), Vector3(1.3, 0, 0), 4, 1.5)
	_pears(Vector2(5.6, -7.96), Vector2(1.3, 0), 3, Vector2(0, 1))
	_cord(Vector2(6.4, -2.7), Vector2(0, 1))
	_cord(Vector2(7.9, -2.7), Vector2(0, 1))
	s.spots.pop_back()
	_mats(Vector2(-6.6, 4.9), Vector2(8.6, 5.4), _house(0.05))
	_wall_pads(Vector3(-11.44, 0.05, 7.1), Vector3(0, 0, -1.3), 5, _house(0.05), Color("#24262A"))
	_wall_pads(Vector3(-10.4, 0.05, 7.94), Vector3(1.3, 0, 0), 6, _house(0.05), Color("#24262A"))
	_rack(Vector2(9.4, 0.2), 0.0)
	_rack(Vector2(9.4, 2.9), 0.0)
	_dumbbells(Vector3(11.16, 0, 4.9), Vector3(0, 0, 0.36), 8)
	_bench(Vector2(6.7, 1.6), PI)
	_treadmill(Vector2(6.1, 6.6), 0.0, true)
	_treadmill(Vector2(6.1, 5.4), 0.0)
	_treadmill(Vector2(8.6, 6.6), 0.0)
	_kettles(Vector3(3.9, 0.0, 7.6), Vector3(0.34, 0, 0), 5)
	_scale(Vector2(-0.6, 6.7))
	_trophies(Vector2(3.2, 7.86), PI, int(info.get("wins", 0)))
	_desk(Vector2(10.3, -2.2), PI * 0.5)
	_physio(Vector2(10.1, -4.2), 0.0)
	_tv(Vector3(11.42, 2.7, -6.0), Vector2(2.4, 1.35), -PI * 0.5, Vector2(9.3, -7.2))
	_door(Vector3(0.9, 0, 7.94), PI, "SAÍDA")
	_cooler(Vector2(-1.8, 7.6))
	_posters([Vector3(11.47, 2.15, 6.9), Vector3(11.47, 2.15, 5.7), Vector3(11.47, 2.15, 4.5)], -PI * 0.5, 1.45)
	_posters([Vector3(-9.9, 2.35, -7.96), Vector3(4.3, 2.35, -7.96)], 0.0, 1.45, 3)
	_flags(Vector3(-11.47, 4.5, 6.3), Vector3(0, 0, -1.75), PI * 0.5, 1.02)
	_clock(Vector3(0.9, 3.6, 7.95), PI)
	_clutter(Vector2(-1.2, 1.6), 0.465)
	_medicine(Vector3(10.9, 0, 1.2), Vector3(0, 0, 0.36), 5)
	_seat(Vector2(-1.2, 1.2), 2.2, PI * 0.5)
	_seat(Vector2(3.4, 1.4), 2.2, 0.0)
	_logo_wall(Vector3(-6.4, 3.4, 7.94), 0.85, PI, String(info.get("name", "Centro")))
	_logo_wall(Vector3(11.44, 4.2, 1.8), 0.7, -PI * 0.5, String(info.get("name", "Centro")))
	_posts([{"act": "dupla", "at": Vector2(-6.5, -3.2), "face": 0.3}, {"act": "dupla", "at": Vector2(-6.5, -3.2), "face": 0.3 + PI}, {"act": "saco", "bag": 2}, {"act": "pera", "pear": 2}, {"act": "sombra", "at": Vector2(1.7, -4.4), "face": 1.2, "y": 0.57},
		{"act": "corda", "at": Vector2(2.6, -0.4), "face": -2.2}, {"act": "senta", "at": Vector2(-1.2, 0.6), "face": 0.0}, {"act": "sombra", "at": Vector2(-8.6, 5.9), "face": -0.5}, {"act": "rosca", "at": Vector2(9.9, 5.6), "face": PI}])
	s.spot("tatame", "Tatame", Vector2(-4.4, 2.9), Vector2(-6.6, 4.9), 1.9)
	s.spot("saida", "Ir para casa", Vector2(0.9, 7.1), Vector2(0.9, 7.8), 0.9)
	s.spot("treinador", "", Vector2(0.2, -0.6), Vector2(-0.6, -1.3), 1.1)
