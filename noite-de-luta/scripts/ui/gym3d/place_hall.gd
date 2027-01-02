extends "res://scripts/ui/gym3d/place_gym.gd"
## O ginásio da competição amadora, em três portes: a quadra da prefeitura, o ginásio da federação e a arena do Mundial.
## O mesmo caminho nos três: balança e mesa na entrada, chave na parede, tatame de aquecer, jaula no meio, maca, gelo e
## comida do outro lado, arquibancada na frente e o pódio no fundo.
const Crowd := preload("res://scripts/ui/fightweek/week_crowd.gd")
const PINE := Color("#B07F49")
const FENCE := preload("res://scripts/ui/gym3d/place_fence.gdshader")
## Altura do tablado da jaula, e quanto ele sobra para fora da grade.
const DECK := 0.34
const APRON := 0.58

var cage_at := Vector2(1.4, -0.9)
var cage_r := 3.5
var crowd: Crowd
## Onde a arquibancada começa (z) e a altura de cada degrau.
var front := 4.6
## Lugares do pódio: 1º, 2º, 3º e o outro 3º.
var steps: Array[Vector3] = []


func build(place: Place, data: Dictionary) -> void:
	s = place
	info = data
	tier = clampi(int(data.get("tier", 0)), 0, 2)
	c1 = data.get("c1", c1)
	c2 = data.get("c2", c2)
	rng.seed = hash([data.get("seed", 1), "ginasio"])
	match tier:
		0:
			_municipal()
		1:
			_federation()
		_:
			_world()
	place.flush()
	crowd = Crowd.new()
	crowd.rng.seed = hash([data.get("seed", 1), "torcida"])
	place.add_child(crowd)
	_people()
	crowd.flush()


# --- Peças do ginásio ------------------------------------------------------------------------

func _stands(x0: float, x1: float, z0: float, rows: int, rise: float, deep: float, tint: Color, rail := true) -> void:
	var mid := (x0 + x1) * 0.5
	var wide := x1 - x0
	for i in rows:
		var y := rise * (i + 1)
		s.box(Vector3(mid, y * 0.5, z0 + deep * (i + 0.5)), Vector3(wide, y, deep - 0.02), tint if i % 2 == 0 else tint.darkened(0.08), Place.CONCRETE)
		s.box(Vector3(mid, y + 0.02, z0 + deep * i + 0.09), Vector3(wide, 0.045, 0.16), _house(0.1) if tier > 0 else Color("#C9A63A"), Place.PAINT)
	s.shade(Vector3(mid, 0.5, z0 + deep * rows * 0.5), Vector3(wide, 1.0, deep * rows))
	s.wall(Vector2(mid, z0 + deep * rows * 0.5), Vector2(wide * 0.5, deep * rows * 0.5))
	if rail:
		for k in 3:
			s.tube(Vector3(x0, 0.45 + 0.28 * k, z0 - 0.28), Vector3(x1, 0.45 + 0.28 * k, z0 - 0.28), 0.02, CHROME)
		for i in ceili(wide / 2.2) + 1:
			var x := minf(x1, x0 + 2.2 * i)
			s.tube(Vector3(x, 0, z0 - 0.28), Vector3(x, 1.03, z0 - 0.28), 0.025, CHROME)
		s.wall(Vector2(mid, z0 - 0.28), Vector2(wide * 0.5, 0.05), 0.0, 1.0)


func _lines(w: float, d: float, tone: Color, c := Vector2.ZERO) -> void:
	for k: float in [-0.5, 0.5]:
		s.box(Vector3(c.x + w * k, 0.003, c.y), Vector3(0.06, 0.006, d), tone, Place.PAINT)
		s.box(Vector3(c.x, 0.003, c.y + d * k), Vector3(w, 0.006, 0.06), tone, Place.PAINT)


## Tabela de basquete recolhida: toda quadra de prefeitura tem uma.
func _hoop(at: Vector3, turn: float) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at, Vector3(1.8, 1.05, 0.05), Color("#E4E6E8"), Place.PAINT, turn)
	for k: float in [-1.0, 1.0]:
		s.box(at + out * 0.03 + Vector3(0, 0.51 * k, 0), Vector3(1.8, 0.04, 0.02), Color("#B3262E"), Place.PAINT, turn)
	s.box(at + out * 0.03 - Vector3(0, 0.14, 0), Vector3(0.60, 0.44, 0.02), Color("#B3262E"), Place.PAINT, turn)
	s.box(at + out * 0.035 - Vector3(0, 0.14, 0), Vector3(0.52, 0.36, 0.02), Color("#E4E6E8"), Place.PAINT, turn)
	var c := at + out * 0.36 - Vector3(0, 0.40, 0)
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		s.tube(c + Vector3(cos(a), 0, sin(a)) * 0.225, c + Vector3(cos(b), 0, sin(b)) * 0.225, 0.012, Color("#D0501E"))
	s.tube(at - out * 0.02, at - out * 0.9 + Vector3(0, 0.3, 0), 0.05, STEEL)


## Faixa de pano com o nome da competição.
func _banner(at: Vector3, span: Vector2, turn: float, title: String, small := "") -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at, Vector3(span.x, span.y, 0.03), _house(), Place.CLOTH, turn)
	var tone := _accent()
	var font := UfcTv.heavy()
	var tall := span.y * (0.52 if small != "" else 0.62)
	var wide := font.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0
	tall = minf(tall, (span.x - 0.5) / maxf(0.5, wide))
	s.words(at + out * 0.03 + Vector3(0, span.y * (0.10 if small != "" else 0.0), 0), title.to_upper(), tall, tone, turn)
	if small != "":
		s.words(at + out * 0.03 - Vector3(0, span.y * 0.34, 0), small, span.y * 0.16, Color(tone, 0.9), turn)


## O quadro da chave: a tela desenha o papel de verdade por cima (`props.chave`).
func _draw_board(at: Vector3, turn: float, span := Vector2(3.0, 2.0)) -> void:
	var out := Vector3(sin(turn), 0, cos(turn))
	s.box(at, Vector3(span.x + 0.14, span.y + 0.14, 0.05), Color("#2A2D32"), Place.METAL, turn)
	s.box(at + out * 0.022, Vector3(span.x, span.y, 0.02), Color("#DCD6C8"), Place.PAINT, turn)
	s.lamp(at + out * 1.3 + Vector3(0, 0.9, 0), Color(1.0, 0.95, 0.86), 0.55, 2.6)
	s.props["chave"] = {"at": at + out * 0.036, "turn": turn, "span": span}


func _table(c: Vector2, long: float, tone: Color, turn := 0.0) -> void:
	s.block(Vector3(c.x, 0.37, c.y), Vector3(long, 0.72, 0.72), tone, Place.CLOTH, turn)
	s.box(Vector3(c.x, 0.745, c.y), Vector3(long + 0.06, 0.03, 0.78), tone.lightened(0.12), Place.CLOTH, turn)


## Mesa de comida: arroz, banana, soro. Nada de bufê.
func _food(c: Vector2, turn := 0.0) -> void:
	_table(c, 2.2, Color("#D8D3C6"), turn)
	var at := func(x: float, y: float, z: float) -> Vector3:
		var p := Vector2(x, z).rotated(-turn)
		return Vector3(c.x + p.x, y, c.y + p.y)
	for i in 3:
		s.box(at.call(-0.75 + 0.36 * i, 0.80, -0.12), Vector3(0.28, 0.09, 0.20), Color("#F0EEE6"), Place.PAINT, turn)
		s.ball(at.call(-0.75 + 0.36 * i, 0.85, -0.12), Vector3(0.24, 0.07, 0.17), Color("#EDE6D0"), Place.CLOTH)
	for i in 5:
		s.ball(at.call(0.38 + 0.05 * i, 0.80 + 0.012 * (i % 2), 0.02 + 0.02 * i), Vector3(0.05, 0.06, 0.21), Color("#E8C23A"), Place.PAINT)
	for i in 4:
		s.tube(at.call(0.72 + 0.10 * (i % 2), 0.76, -0.20 + 0.14 * (i >> 1)), at.call(0.72 + 0.10 * (i % 2), 0.97, -0.20 + 0.14 * (i >> 1)), 0.035, [Color("#57A6D8"), Color("#E07B2C")][i % 2], Place.PAINT)


## Banco encostado na parede e o balde de gelo na frente dele: senta e enfia a canela.
func _ice(wall: Vector2, out: Vector2) -> void:
	var turn := atan2(out.x, out.y)
	var seat := wall + out * 0.42
	_seat(seat, 1.5, turn)
	# O balde fica onde o pé direito de quem senta encosta: a canela entra no gelo.
	var pail := seat + out * 0.50 + out.orthogonal() * 0.17
	s.tube(Vector3(pail.x, 0.0, pail.y), Vector3(pail.x, 0.36, pail.y), 0.27, Color("#2C6EA8"), Place.PAINT)
	s.tube(Vector3(pail.x, 0.345, pail.y), Vector3(pail.x, 0.365, pail.y), 0.245, Color("#CFE2EC"), Place.PAINT)
	for i in 8:
		var a := TAU * i / 8.0
		s.box(Vector3(pail.x + cos(a) * 0.17, 0.375, pail.y + sin(a) * 0.17), Vector3(0.08, 0.05, 0.07), Color("#EEF6FA"), Place.PAINT, a)
	s.shade(Vector3(pail.x, 0.18, pail.y), Vector3(0.54, 0.36, 0.54))
	s.post(pail, 0.28)
	# Caixa térmica com mais gelo.
	var box := seat + out.orthogonal() * 1.25
	s.block(Vector3(box.x, 0.24, box.y), Vector3(0.72, 0.46, 0.44), Color("#B3262E"), Place.PAINT, turn)
	s.box(Vector3(box.x, 0.49, box.y), Vector3(0.74, 0.07, 0.46), WHITE, Place.PAINT, turn)
	s.spot("gelo", "Gelo", pail + out * 0.66, pail, 1.1)
	s.props["gelo"] = {"at": seat + out * 0.06, "face": out.angle(), "seat": 0.44, "pail": pail}


## Canto de deitar: colchonete, toalha enrolada e mochila.
func _rest(c: Vector2, turn := 0.0) -> void:
	var tint := Color("#3F5E8C")
	s.box(Vector3(c.x, 0.03, c.y), Vector3(2.0, 0.06, 0.95), tint, Place.MAT, turn)
	var p := Vector2(-0.78, 0).rotated(-turn)
	s.tube(Vector3(c.x + p.x, 0.12, c.y + p.y) - Vector3(sin(turn), 0, cos(turn)) * 0.24, Vector3(c.x + p.x, 0.12, c.y + p.y) + Vector3(sin(turn), 0, cos(turn)) * 0.24, 0.075, WHITE, Place.CLOTH)
	# A bolsa dele: o rolo de pano, as pontas pretas e as alças.
	var q := Vector2(1.42, 0.1).rotated(-turn)
	var along := Vector3(sin(turn), 0, cos(turn))
	var bag := Vector3(c.x + q.x, 0.17, c.y + q.y)
	s.tube(bag - along * 0.30, bag + along * 0.30, 0.165, _house(0.25), Place.CLOTH)
	for k: float in [-1.0, 1.0]:
		s.tube(bag + along * 0.30 * k, bag + along * 0.325 * k, 0.168, BLACK, Place.LEATHER)
	for k: float in [-0.12, 0.12]:
		var flat := Vector3(along.z, 0, -along.x) * k * 0.5
		for i in 5:
			var a := PI * i / 5.0
			var b := PI * (i + 1) / 5.0
			s.tube(bag + flat + along * cos(a) * 0.13 + Vector3(0, 0.14 + sin(a) * 0.11, 0), bag + flat + along * cos(b) * 0.13 + Vector3(0, 0.14 + sin(b) * 0.11, 0), 0.012, BLACK, Place.CLOTH)
	s.shade(Vector3(c.x, 0.05, c.y), Vector3(2.0, 0.1, 1.0), turn)
	s.props["colchonete"] = {"at": Vector3(c.x, 0.06, c.y), "turn": turn}


## Câmera no tripé ao lado da grade: é dela que o técnico estuda o próximo.
func _tripod(c: Vector2, look: Vector2) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		s.tube(Vector3(c.x + cos(a) * 0.34, 0, c.y + sin(a) * 0.34), Vector3(c.x, 1.28, c.y), 0.016, BLACK)
	var d := (look - c).normalized()
	s.box(Vector3(c.x, 1.37, c.y), Vector3(0.14, 0.15, 0.26), BLACK, Place.METAL, atan2(d.x, d.y))
	s.tube(Vector3(c.x + d.x * 0.13, 1.38, c.y + d.y * 0.13), Vector3(c.x + d.x * 0.24, 1.38, c.y + d.y * 0.24), 0.045, STEEL)
	s.box(Vector3(c.x - d.x * 0.18, 1.45, c.y - d.y * 0.18), Vector3(0.16, 0.10, 0.02), Color("#3E6E96"), Place.GLOW, atan2(-d.x, -d.y))
	s.post(c, 0.3)


## Pódio de quatro lugares: no MMA amador são dois bronzes.
func _podium(c: Vector2) -> void:
	var tone := Color("#C9C6BD")
	var rows := [[0.0, 0.62, "1"], [-1.12, 0.44, "2"], [1.12, 0.30, "3"], [2.24, 0.30, "3"]]
	steps = []
	for r: Array in rows:
		var x := c.x + float(r[0])
		var tall := float(r[1])
		s.block(Vector3(x, tall * 0.5, c.y), Vector3(1.10, tall, 0.96), tone, Place.PAINT)
		s.box(Vector3(x, tall - 0.03, c.y + 0.485), Vector3(1.10, 0.06, 0.02), _house(), Place.PAINT)
		s.words(Vector3(x, tall * 0.5 - 0.02, c.y + 0.492), String(r[2]), minf(0.34, tall * 0.72), _house(0.1), 0.0)
		steps.append(Vector3(x, tall, c.y))


## Painel de fundo do pódio, com o nome da competição repetido como em toda coletiva.
func _backdrop(c: Vector2, span: Vector2) -> void:
	s.box(Vector3(c.x, 0.25 + span.y * 0.5, c.y), Vector3(span.x, span.y, 0.06), _house(0.18), Place.CLOTH)
	s.wall(c, Vector2(span.x * 0.5, 0.06), 0.0, 3.2)
	var name := String(info.get("name", "")).to_upper()
	var font := UfcTv.heavy()
	var unit := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0
	var tall := minf(0.24, (span.x * 0.46) / maxf(1.0, unit))
	var rows := floori(span.y / (tall * 3.1))
	for r in rows:
		for k: float in [-0.25, 0.25]:
			var x := c.x + span.x * k + (span.x * 0.02 if r % 2 == 1 else -span.x * 0.02)
			s.words(Vector3(x, 0.25 + span.y - tall * 3.1 * (r + 0.55), c.y + 0.045), name, tall, Color(_accent(), 0.92) if (r + int(k > 0.0)) % 2 == 0 else Color(_accent(), 0.42), 0.0)


## Folha plana de oito lados com a luz assada por anel: a lona e a beirada do tablado.
func _octo(c: Vector2, r0: float, r1: float, y: float, tint: Color, mat: int) -> void:
	var rings := maxi(1, ceili((r1 - r0) / 0.55))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	const SEG := 32
	for j in rings + 1:
		var r := lerpf(r0, r1, float(j) / rings)
		for i in SEG:
			var a := TAU * (float(i) / SEG) + TAU / 16.0
			# Distância até o lado do octógono nesta direção.
			var part := fposmod(a - TAU / 16.0, TAU / 8.0) - TAU / 16.0
			var d := r * cos(PI / 8.0) / cos(part)
			var p := Vector3(c.x + cos(a) * d, y, c.y + sin(a) * d)
			points.append(p * Place.M)
			normals.append(Vector3.UP)
			var l := s.light_at(p, Vector3.UP) * 0.5
			colors.append(Color(l.r, l.g, l.b, 1.0))
	for j in rings:
		for i in SEG:
			var k := (i + 1) % SEG
			index.append_array([j * SEG + i, (j + 1) * SEG + i, j * SEG + k, j * SEG + k, (j + 1) * SEG + i, (j + 1) * SEG + k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var coat := s.surface_material(true)
	coat.set_shader_parameter("kind", mat)
	coat.set_shader_parameter("tint", tint)
	coat.set_shader_parameter("second", tint)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = coat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(node)


## Letra pintada na lona, lida de quem olha para o fundo do ginásio.
func _painted(at: Vector3, text: String, tall: float, tint: Color, turn := 0.0) -> void:
	var l := s.words(at, text, tall, tint, 0.0, true)
	l.rotation = Vector3(-PI * 0.5, turn, 0.0)
	l.render_priority = 1


## A jaula do campeonato: tablado baixo com saia na cor do evento, lona clara, grade preta inteira e acolchoado. O atleta
## dá a volta por fora e só sobe o degrau quando é chamado.
func _octagon(c: Vector2, r: float, gate: int) -> void:
	var out := r + APRON
	var pad := Color("#17181C")
	var tone := _house()
	s.fences.append(Vector3(c.x, c.y, out))
	var wire := ShaderMaterial.new()
	wire.shader = FENCE
	wire.set_shader_parameter("chain", FightView3D._chain_texture())
	var tall := 1.76
	var top := DECK + tall
	var inner: Array[Vector2] = []
	var outer: Array[Vector2] = []
	for i in 8:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
		inner.append(c + way * r)
		outer.append(c + way * out)
	var side := inner[0].distance_to(inner[1])
	wire.set_shader_parameter("repeats", Vector2(roundf(side / 0.062), roundf(tall / 0.062)))
	wire.set_shader_parameter("light", clampf(s.light_at(Vector3(c.x, 1.4, c.y), Vector3.UP).get_luminance(), 0.35, 1.1))
	# Lona e beirada.
	_octo(c, 0.0, r, DECK, Color("#B9B6AC") if tier < 2 else Color("#C8C6BF"), Place.CLOTH)
	_octo(c, r, out, DECK, Color("#1D1F24"), Place.RUBBER)
	for i in 8:
		var a := inner[i]
		var b := inner[(i + 1) % 8]
		var mid := (a + b) * 0.5
		var turn := -(b - a).angle()
		# Saia do tablado, com a faixa do evento.
		var p := outer[i]
		var q := outer[(i + 1) % 8]
		var low := (p + q) * 0.5
		s.box(Vector3(low.x, DECK * 0.5, low.y), Vector3(p.distance_to(q) + 0.03, DECK, 0.05), tone, Place.CLOTH, turn)
		s.box(Vector3(low.x, DECK - 0.02, low.y), Vector3(p.distance_to(q) + 0.05, 0.05, 0.07), pad, Place.LEATHER, turn)
		if tier == 2:
			s.box(Vector3(low.x, DECK * 0.44, low.y) + Vector3(cos(-turn + PI * 0.5), 0, sin(-turn + PI * 0.5)) * 0.0, Vector3(p.distance_to(q) * 0.96, 0.035, 0.066), _accent(), Place.GLOW, turn)
		# Dois postes têm a cor dos cantos; os outros são pretos.
		var corner: Color = {1: Color("#B3121C"), 5: Color("#1C4FA8")}.get(i, pad)
		s.tube(Vector3(a.x, DECK, a.y), Vector3(a.x, top + 0.09, a.y), 0.088, corner, Place.LEATHER)
		s.tube(Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), 0.066, pad, Place.LEATHER)
		s.tube(Vector3(a.x, top + 0.045, a.y), Vector3(b.x, top + 0.045, b.y), 0.030, tone, Place.LEATHER)
		s.tube(Vector3(a.x, DECK + 0.07, a.y), Vector3(b.x, DECK + 0.07, b.y), 0.062, pad, Place.LEATHER)
		if i == gate:
			# A porta: moldura de metal, ferrolho e o degrau na frente.
			for k: float in [0.24, 0.76]:
				var m := a.lerp(b, k)
				s.tube(Vector3(m.x, DECK + 0.07, m.y), Vector3(m.x, top, m.y), 0.030, CHROME)
			var bolt := a.lerp(b, 0.76)
			s.box(Vector3(bolt.x, DECK + 0.95, bolt.y), Vector3(0.16, 0.10, 0.09), Color("#B7BCC2"), Place.METAL, turn)
			var way := (mid - c).normalized()
			var step := c + way * (out * cos(PI / 8.0) + 0.17)
			s.block(Vector3(step.x, DECK * 0.25, step.y), Vector3(1.0, DECK * 0.5, 0.34), Color("#2A2D33"), Place.RUBBER, turn)
		var panel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(side, tall) * Place.M
		panel.mesh = quad
		panel.material_override = wire
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.position = Vector3(mid.x, DECK + tall * 0.5, mid.y) * Place.M
		panel.rotation.y = turn
		s.add_child(panel)
	s.post(c, out - 0.02)
	s.shade(Vector3(c.x, DECK * 0.5, c.y), Vector3(out * 1.8, DECK, out * 1.8))
	# O nome do campeonato no meio da lona e a faixa de aviso perto da grade.
	_octo(c, 0.0, 1.18, DECK + 0.004, tone, Place.CLOTH)
	_octo(c, r * 0.80, r * 0.80 + 0.07, DECK + 0.004, tone, Place.CLOTH)
	_painted(Vector3(c.x, DECK + 0.010, c.y), String(info.get("short", "MMA")), 0.74, _accent())
	var lit := clampf(s.light_at(Vector3(c.x, DECK, c.y), Vector3.UP).get_luminance(), 0.3, 1.0)
	_painted(Vector3(c.x, DECK + 0.010, c.y + r * 0.60), String(info.get("name", "")).to_upper(), 0.30, Color(tone.r * lit, tone.g * lit, tone.b * lit))
	# Banquinho de cada canto, esperando do lado de fora.
	for i: int in [1, 5]:
		var at := c + (inner[i] - c).normalized() * (r + APRON * 0.52)
		var col := Color("#B3121C") if i == 1 else Color("#1C4FA8")
		s.tube(Vector3(at.x, DECK, at.y), Vector3(at.x, DECK + 0.40, at.y), 0.03, STEEL)
		s.tube(Vector3(at.x, DECK + 0.38, at.y), Vector3(at.x, DECK + 0.44, at.y), 0.17, col, Place.LEATHER)


## Mesa dos jurados e do cronometrista, encostada na jaula.
func _judges(c: Vector2, turn: float) -> void:
	_table(c, 2.1, Color("#1B1D22"), turn)
	var out := Vector2(sin(turn), cos(turn))
	var side := out.orthogonal()
	s.box(Vector3(c.x + out.x * 0.37, 0.42, c.y + out.y * 0.37), Vector3(2.0, 0.30, 0.02), _house(), Place.CLOTH, turn)
	for k: float in [-0.62, 0.0, 0.62]:
		var p := c + side * k + out * 0.10
		s.box(Vector3(p.x, 0.772, p.y), Vector3(0.22, 0.012, 0.30), Color("#ECEAE2"), Place.PAINT, turn + 0.1 * k)
	# O gongo.
	var g := c + side * 0.92
	s.tube(Vector3(g.x, 0.76, g.y), Vector3(g.x, 0.90, g.y), 0.09, Color("#C79A33"))
	var seats: Array = []
	for k: float in [-0.62, 0.0, 0.62]:
		var p := c + side * k - out * 0.66
		s.box(Vector3(p.x, 0.43, p.y), Vector3(0.42, 0.04, 0.42), BLACK, Place.PAINT, turn)
		s.box(Vector3(p.x - out.x * 0.20, 0.72, p.y - out.y * 0.20), Vector3(0.42, 0.34, 0.03), BLACK, Place.PAINT, turn)
		for q: float in [-0.17, 0.17]:
			s.tube(Vector3(p.x + side.x * q, 0.0, p.y + side.y * q), Vector3(p.x + side.x * q, 0.42, p.y + side.y * q), 0.014, CHROME)
		seats.append(p + out * 0.06)
	s.props["jurados"] = [seats, out.angle()]


## O que existe em todo campeonato, na posição que o salão permite.
func _works(hx: float, hz: float) -> void:
	_octagon(cage_at, cage_r, 3)
	s.spot("jaula", "Jaula", cage_at + Vector2(-cage_r - APRON - 0.72, 0), cage_at, 1.4)
	_judges(cage_at + Vector2(cage_r + APRON + 0.95, 0.9), -PI * 0.5)
	# Mesa da organização e balança, perto da entrada.
	var desk := Vector2(-hx + 2.3, front - 2.9)
	_desk(desk, PI)
	_scale(Vector2(desk.x + 1.75, desk.y - 0.1))
	s.props["mesario"] = [desk + Vector2(0.2, -0.75), PI * 0.5]
	# A chave na parede da esquerda.
	_draw_board(Vector3(-hx + 0.06, 1.62, -1.5), PI * 0.5)
	s.spot("chave", "Chave", Vector2(-hx + 1.7, -1.5), Vector2(-hx, -1.5), 1.3)
	# Aquecimento no fundo, à esquerda.
	var warm := Vector2(-hx + 3.5, -hz + 2.6)
	_mats(warm, Vector2(5.4, 3.9), _house(0.40))
	_wall_pads(Vector3(-hx + 1.4, 0.05, -hz + 0.06), Vector3(1.2, 0, 0), 4, _house(0.1), BLACK)
	s.spot("aquece", "Aquecimento", warm + Vector2(0.5, 1.2), warm, 1.5)
	s.props["aquece"] = warm
	_medicine(Vector3(-hx + 0.5, 0, -hz + 1.5), Vector3(0, 0, 0.34), 3)
	# Maca, gelo, comida e colchonete à direita.
	_physio(Vector2(hx - 2.1, -hz + 1.6), 0.0)
	_ice(Vector2(hx - 0.06, -hz + 4.2), Vector2(-1, 0))
	_rest(Vector2(hx - 1.1, -hz + 7.0), PI * 0.5)
	var bed: Dictionary = s.props.colchonete
	s.spot("deita", "Colchonete", Vector2(bed.at.x - 1.15, bed.at.z), Vector2(bed.at.x, bed.at.z), 1.2)
	_food(Vector2(hx - 0.8, 1.8), PI * 0.5)
	s.spot("come", "Comida", Vector2(hx - 1.9, 1.8), Vector2(hx - 0.8, 1.8), 1.2)
	_cooler(Vector2(hx - 0.5, 0.2))
	# Câmera do técnico na beira da grade.
	var tripod := cage_at + Vector2(cage_r + 0.72, -cage_r * 0.84)
	_tripod(tripod, cage_at)
	s.spot("video", "Câmera do técnico", tripod + Vector2(0.75, -0.35), tripod, 1.0)
	# Pódio no fundo, na frente do painel.
	var stand := Vector2(cage_at.x - 0.55, -hz + 1.15)
	_podium(stand)
	_backdrop(Vector2(stand.x + 0.56, -hz + 0.35), Vector2(6.4, 2.75))
	s.props["podio"] = stand
	s.spot("podio", "", stand + Vector2(0.0, 1.6), stand, 1.0)
	# Arquibancada: onde a família grita.
	s.spot("familia", "Arquibancada", Vector2(cage_at.x - 3.2, front - 0.95), Vector2(cage_at.x - 3.2, front), 1.4)
	_door(Vector3(hx - 0.04, 0, front - 0.9), -PI * 0.5, "SAÍDA")
	s.spot("saida", "Ir embora", Vector2(hx - 0.95, front - 0.9), Vector2(hx, front - 0.9), 1.0)
	s.spot("entrada", "", Vector2(hx - 2.0, front - 0.9), Vector2(0, front - 0.9), 0.1)


# --- Os três ginásios ------------------------------------------------------------------------

## Quadra da prefeitura: tábua corrida, linha de futsal, cesta de basquete e sol entrando pelo basculante.
func _municipal() -> void:
	s.size = Vector3(21.0, 7.0, 16.4)
	var hx := 10.5
	var hz := 8.2
	front = 4.7
	cage_r = 3.35
	cage_at = Vector2(1.1, -0.9)
	# A luz da janela muda com a hora: sol baixo de manhã, branco ao meio-dia, laranja no fim da tarde, azul à noite.
	var h := float(info.get("hour", 9.0))
	var day := clampf(minf((h - 5.5) / 2.0, (19.0 - h) / 1.6), 0.0, 1.0)
	var low := maxf(smoothstep(10.5, 7.0, h), smoothstep(14.5, 17.6, h))
	var sky := Color("#26364E").lerp(Color("#EDF0EE").lerp(Color("#FFC57E"), low), day)
	s.ambience = Color(0.13, 0.15, 0.20).lerp(Color(0.25, 0.245, 0.24), day)
	for x: float in [-7.0, -0.6, 5.8]:
		for z: float in [-4.6, 0.6, 5.4]:
			_pendant(Vector3(x, 5.9, z), Color(1.0, 0.93, 0.82), 0.66, 6.6)
	for i in 4:
		var x := -7.4 + 4.9 * i
		_window(Vector3(x, 5.55, -hz + 0.03), Vector2(3.7, 1.15), 0.0, sky, 2, 6)
		s.lamp(Vector3(x, 4.9, -hz + 1.0), sky, 0.85 * day, 3.4)
	if day > 0.3:
		var lean := lerpf(1.9, -1.9, clampf((h - 7.0) / 11.0, 0.0, 1.0))
		for x: float in [-7.4, -2.5, 2.4, 7.3]:
			s.shaft(Vector3(x, 5.5, -hz + 0.1), Vector3(x + lean, 0.1, -2.8), sky, 0.8, 1.9, 0.17 * day)
	_shell(Color("#B9B19C"), Place.WALL, Color("#B9B19C"), PINE, Place.COURT, PINE.darkened(0.35), Color("#4B4F53"))
	_band(0.85, 1.7, Color("#2F587C"))
	_band(1.74, 0.07, Color("#E3DCC8"))
	for x: float in [-7.0, -2.3, 2.4, 7.1]:
		s.box(Vector3(x, 6.55, 0), Vector3(0.16, 0.42, 16.2), Color("#3A3F45"), Place.METAL)
		for z: float in [-5.4, -1.8, 1.8, 5.4]:
			s.tube(Vector3(x, 6.35, z), Vector3(x, 6.75, z + 1.4), 0.03, Color("#3A3F45"))
	_lines(19.4, 11.4, Color("#E9E6DC"), Vector2(0, -1.6))
	_lines(9.0, 11.4, Color("#3C78B8"), Vector2(-1.0, -1.6))
	s.box(Vector3(0, 0.0035, -1.6), Vector3(0.06, 0.006, 11.4), Color("#E9E6DC"), Place.PAINT)
	_hoop(Vector3(hx - 0.95, 3.25, -3.6), -PI * 0.5)
	_hoop(Vector3(-hx + 0.95, 3.35, 2.2), PI * 0.5)
	_stands(-hx + 0.4, hx - 2.6, front, 4, 0.42, 0.86, Color("#8E8C86"))
	_works(hx, hz)
	_banner(Vector3(cage_at.x, 4.05, -hz + 0.10), Vector2(8.4, 1.15), 0.0, String(info.get("name", "")), String(info.get("small", "")))
	_flags(Vector3(-7.9, 3.9, -hz + 0.06), Vector3(1.4, 0, 0), 0.0, 0.72)
	_clock(Vector3(hx - 0.06, 3.3, 1.2), -PI * 0.5)
	s.words(Vector3(-hx + 0.05, 4.9, -1.5), String(info.get("city", "")).to_upper(), 0.62, Color("#3E6A8F"), PI * 0.5)


## Ginásio da federação: piso emborrachado, pano preto no fundo, telão e duas arquibancadas.
func _federation() -> void:
	s.size = Vector3(27.0, 9.0, 20.0)
	var hx := 13.5
	var hz := 10.0
	front = 5.2
	cage_r = 3.75
	cage_at = Vector2(1.4, -1.5)
	s.ambience = Color(0.19, 0.20, 0.23)
	for x: float in [-9.2, -3.1, 3.0, 9.1]:
		for z: float in [-6.2, -0.4, 5.4]:
			_strip(Vector3(x, 7.6, z), 2.6, true, Color(0.95, 0.98, 1.0), 0.40, 8.0)
	# Três refletores sobre a jaula: o resto do ginásio fica um tom abaixo dela.
	for k: float in [-1.0, 0.0, 1.0]:
		s.lamp(Vector3(cage_at.x + 2.2 * k, 6.8, cage_at.y), Color(1.0, 0.97, 0.91), 1.5, 6.4, 0.66)
	_shell(Color("#565C64"), Place.WALL, Color("#565C64"), Color("#3B3F46"), Place.RUBBER, Color("#7C8087"), Color("#24282D"))
	_band(1.0, 2.0, _house(0.42))
	# Pano preto atrás do pódio e o telão com o nome do campeonato.
	s.box(Vector3(cage_at.x, 2.9, -hz + 0.10), Vector3(15.0, 5.8, 0.08), Color("#111216"), Place.CLOTH)
	s.box(Vector3(cage_at.x, 5.0, -hz + 0.20), Vector3(7.6, 2.3, 0.14), BLACK, Place.METAL)
	_screen(Vector3(cage_at.x, 5.0, -hz + 0.29), Vector2(7.4, 2.1))
	for x: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		s.box(Vector3(x, 8.3, 0), Vector3(0.20, 0.5, 19.8), Color("#23272C"), Place.METAL)
	_stands(-hx + 0.4, hx - 3.0, front, 5, 0.44, 0.86, Color("#6A6E75"))
	_works(hx, hz)
	_flags(Vector3(-hx + 0.06, 4.3, 3.4), Vector3(0, 0, -1.7), PI * 0.5, 0.9)
	for k: float in [-1.0, 1.0]:
		_banner(Vector3(cage_at.x + k * 6.0, 4.6, -hz + 0.17), Vector2(1.9, 3.0), 0.0, String(info.get("short", "MMA")))
	_clock(Vector3(hx - 0.06, 3.5, -4.6), -PI * 0.5)
	s.words(Vector3(-hx + 0.05, 5.7, -1.5), String(info.get("city", "")).to_upper(), 0.8, WHITE, PI * 0.5)


## Arena do Continental e do Mundial: escuro em volta, luz na jaula, telão largo e bandeira de todo mundo.
func _world() -> void:
	s.size = Vector3(33.0, 12.0, 24.0)
	var hx := 16.5
	var hz := 12.0
	front = 6.0
	cage_r = 4.1
	cage_at = Vector2(1.6, -1.9)
	s.ambience = Color(0.10, 0.11, 0.15)
	# Treliça quadrada sobre a jaula, com a luz toda nela.
	var h := 7.2
	for k: float in [-1.0, 1.0]:
		for y: float in [h, h + 0.45]:
			s.tube(Vector3(cage_at.x - 5.2, y, cage_at.y + 5.0 * k), Vector3(cage_at.x + 5.2, y, cage_at.y + 5.0 * k), 0.04, Color("#9AA0A8"))
			s.tube(Vector3(cage_at.x + 5.2 * k, y, cage_at.y - 5.0), Vector3(cage_at.x + 5.2 * k, y, cage_at.y + 5.0), 0.04, Color("#9AA0A8"))
		for i in 8:
			var x := cage_at.x - 5.2 + 1.3 * i
			s.tube(Vector3(x, h, cage_at.y + 5.0 * k), Vector3(x + 1.3, h + 0.45, cage_at.y + 5.0 * k), 0.02, Color("#9AA0A8"))
		for x: float in [-3.6, -1.2, 1.2, 3.6]:
			s.box(Vector3(cage_at.x + x, h - 0.16, cage_at.y + 5.0 * k), Vector3(0.34, 0.26, 0.34), BLACK, Place.METAL)
			s.box(Vector3(cage_at.x + x, h - 0.30, cage_at.y + 5.0 * k), Vector3(0.26, 0.03, 0.26), Color(1.0, 0.97, 0.92), Place.GLOW)
			s.lamp(Vector3(cage_at.x + x * 0.7, h - 0.4, cage_at.y + 1.6 * k), Color(1.0, 0.97, 0.92), 1.35, 7.0, 0.62)
	for x: float in [-13.0, 13.0]:
		for z: float in [-8.6, -2.6, 3.4]:
			_strip(Vector3(x, 8.6, z), 2.2, false, Color(0.80, 0.88, 1.0), 0.62, 6.6)
	_shell(Color("#23262C"), Place.WALL, Color("#23262C"), Color("#2A2D33"), Place.VINYL, Color("#3A3D44"), Color("#101216"))
	_band(1.3, 2.6, _house(0.55))
	s.box(Vector3(cage_at.x, 5.4, -hz + 0.20), Vector3(13.2, 3.5, 0.2), BLACK, Place.METAL)
	_screen(Vector3(cage_at.x, 5.4, -hz + 0.32), Vector2(13.0, 3.3))
	_stands(-hx + 0.4, hx - 3.2, front, 7, 0.46, 0.84, Color("#3A3E45"))
	_works(hx, hz)
	_flags(Vector3(-hx + 0.06, 4.9, 4.2), Vector3(0, 0, -1.75), PI * 0.5, 1.0)
	_clock(Vector3(hx - 0.06, 3.7, -5.2), -PI * 0.5)
	s.words(Vector3(-hx + 0.05, 7.1, -1.5), String(info.get("city", "")).to_upper(), 1.0, WHITE, PI * 0.5)


## Telão aceso na cor do evento, com o nome e a cidade.
func _screen(at: Vector3, span: Vector2) -> void:
	var tone := _house()
	s.box(at, Vector3(span.x, span.y, 0.03), Color(tone.r, tone.g, tone.b) * 0.85, Place.GLOW)
	var font := UfcTv.heavy()
	var name := String(info.get("name", "")).to_upper()
	var unit := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0
	s.words(at + Vector3(0, span.y * 0.10, 0.03), name, minf(span.y * 0.40, (span.x - 0.8) / maxf(1.0, unit)), _accent(), 0.0, true)
	s.words(at + Vector3(0, -span.y * 0.30, 0.03), String(info.get("small", "")), span.y * 0.15, Color(_accent(), 0.9), 0.0, true)
	s.lamp(at + Vector3(0, -0.4, 1.6), tone.lightened(0.35), 0.8, span.x * 0.7)


# --- Gente na arquibancada -------------------------------------------------------------------

func _people() -> void:
	var hx := s.size.x * 0.5
	var rows: int = [4, 5, 7][tier]
	var rise: float = [0.42, 0.44, 0.46][tier]
	var deep: float = [0.86, 0.86, 0.84][tier]
	var fill: float = float(info.get("fill", [0.42, 0.66, 0.9][tier]))
	var x0 := -hx + 0.9
	var x1: float = hx - float([3.1, 3.5, 3.7][tier])
	for r in rows:
		var x := x0 + (0.3 if r % 2 == 1 else 0.0)
		while x < x1:
			if crowd.rng.randf() < fill * lerpf(1.1, 0.75, float(r) / rows) and not (r == 0 and absf(x - (cage_at.x - 3.2)) < 1.6):
				crowd.put(Vector3(x + crowd.rng.randf_range(-0.10, 0.10), rise * (r + 1) - 0.02, front + deep * (r + 0.45)), -PI * 0.5 + atan2(-(x - cage_at.x), 9.0) * -0.6, 1 if crowd.rng.randf() < 0.86 else 0, lerpf(1.0, 0.62, float(r) / rows) * float([1.0, 0.92, 0.66][tier]))
			x += 0.64
	var bench: Array = s.props.get("jurados", [[], 0.0])
	for p: Vector2 in bench[0]:
		crowd.put(Vector3(p.x, 0.44, p.y), float(bench[1]), 1, float([0.95, 0.85, 0.7][tier]), 3)
	if tier == 2:
		# Balcão do outro lado, atrás do telão baixo: a arena fecha em volta.
		for r in 3:
			for side: float in [-1.0, 1.0]:
				var x := side * 9.4
				while absf(x) < hx - 0.5:
					if crowd.rng.randf() < 0.8:
						crowd.put(Vector3(x, 3.4 + 0.5 * (2 - r), -s.size.z * 0.5 + 0.6 + 0.8 * r), PI * 0.5, 1, 0.5)
					x += side * 0.66
	crowd.light(Color(1.0, 0.97, 0.92), _house().lightened(0.5))
