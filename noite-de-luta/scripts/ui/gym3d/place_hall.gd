extends "res://scripts/ui/gym3d/place_gym.gd"
## O ginásio da competição amadora, em três portes: a quadra da prefeitura, o ginásio da federação e a arena do Mundial.
## O mesmo caminho nos três: balança e mesa na entrada, chave na parede, tatame de aquecer, jaula no meio, maca, gelo e
## comida do outro lado, arquibancada na frente e o pódio no fundo.
const Crowd := preload("res://scripts/ui/fightweek/week_crowd.gd")
const PINE := Color("#B58650")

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
	var pail := seat + out * 0.66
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
	s.spot("gelo", "Gelo", pail + out * 0.62, pail, 1.1)
	s.props["gelo"] = {"at": seat + out * 0.06, "face": out.angle(), "seat": 0.44}


## Canto de deitar: colchonete, toalha enrolada e mochila.
func _rest(c: Vector2, turn := 0.0) -> void:
	var tint := Color("#3F5E8C")
	s.box(Vector3(c.x, 0.03, c.y), Vector3(2.0, 0.06, 0.95), tint, Place.MAT, turn)
	var p := Vector2(-0.78, 0).rotated(-turn)
	s.tube(Vector3(c.x + p.x, 0.12, c.y + p.y) - Vector3(sin(turn), 0, cos(turn)) * 0.24, Vector3(c.x + p.x, 0.12, c.y + p.y) + Vector3(sin(turn), 0, cos(turn)) * 0.24, 0.075, WHITE, Place.CLOTH)
	var q := Vector2(1.25, 0.2).rotated(-turn)
	s.ball(Vector3(c.x + q.x, 0.19, c.y + q.y), Vector3(0.62, 0.36, 0.34), _house(0.2), Place.CLOTH)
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
	var tone := Color("#E9E7E0")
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


## O que existe em todo campeonato, na posição que o salão permite.
func _works(hx: float, hz: float) -> void:
	# Jaula no meio, com o acolchoado do evento e tatame em volta.
	_mats(cage_at, Vector2(cage_r * 2.0 + 2.2, cage_r * 2.0 + 2.2), Color("#2B4C7E") if tier < 2 else Color("#22252B"))
	_cage(cage_at, cage_r, 0.0, 3)
	s.spots.pop_back()
	s.spot("jaula", "Jaula", cage_at + Vector2(-cage_r - 0.75, 0), cage_at, 1.5)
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
	_mats(warm, Vector2(5.4, 3.9), _house(0.28))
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
	var tripod := cage_at + Vector2(cage_r + 0.55, -cage_r * 0.72)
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
	s.ambience = Color(0.30, 0.30, 0.31)
	for x: float in [-7.0, -0.6, 5.8]:
		for z: float in [-4.6, 0.6, 5.4]:
			_pendant(Vector3(x, 5.9, z), Color(1.0, 0.95, 0.86), 1.05, 7.4)
	for i in 4:
		_window(Vector3(-7.4 + 4.9 * i, 5.55, -hz + 0.03), Vector2(3.7, 1.15), 0.0, Color("#F3E3C4"), 2, 6)
	s.shaft(Vector3(-2.5, 5.5, -hz + 0.1), Vector3(-0.6, 0.1, -2.6), Color("#FFE2B0"), 0.8, 1.9, 0.20)
	s.shaft(Vector3(2.4, 5.5, -hz + 0.1), Vector3(4.3, 0.1, -2.9), Color("#FFE2B0"), 0.8, 1.9, 0.20)
	_shell(Color("#C8C1AE"), Place.WALL, Color("#C8C1AE"), PINE, Place.WOOD, PINE.darkened(0.35), Color("#5B5F63"))
	_band(0.85, 1.7, Color("#3E6A8F"))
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
	s.ambience = Color(0.24, 0.25, 0.28)
	for x: float in [-9.2, -3.1, 3.0, 9.1]:
		for z: float in [-6.2, -0.4, 5.4]:
			_strip(Vector3(x, 7.6, z), 2.6, true, Color(0.96, 0.98, 1.0), 1.25, 9.0)
	_shell(Color("#5D646D"), Place.WALL, Color("#5D646D"), Color("#474C54"), Place.RUBBER, Color("#8B8F96"), Color("#2C3036"))
	_band(1.0, 2.0, _house(0.35))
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
	s.ambience = Color(0.15, 0.16, 0.20)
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
			s.lamp(Vector3(cage_at.x + x, h - 0.6, cage_at.y + 4.0 * k), Color(1.0, 0.97, 0.92), 1.15, 8.6)
	for x: float in [-13.0, 13.0]:
		for z: float in [-8.6, -2.6, 3.4]:
			_strip(Vector3(x, 5.4, z), 2.2, false, Color(0.92, 0.95, 1.0), 1.05, 6.6)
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
