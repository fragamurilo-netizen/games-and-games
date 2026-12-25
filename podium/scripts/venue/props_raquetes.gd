class_name PropsRaquetes
extends RefCounted
## Cenário das provas de raquete: quadra de tênis ao ar livre (cadeira do árbitro, juízes de linha, bancos com
## guarda-sol, lonas de fundo, placar e velocímetro do saque), área de tênis de mesa (separadores, piso vermelho,
## mesa do árbitro com placar de virar, toalheiros), quadra de badminton (cadeira do árbitro, juiz de serviço,
## juízes de linha, caixa de petecas) e quadra de squash de vidro (quatro paredes, porta, lata, linhas vermelhas,
## estrutura de aço, teto de luz e plateia atrás do vidro).
## Cada função devolve um dicionário com os placares físicos ("board", "speed", "flip") para o esporte escrever.

const RED := Color("#d8232a")
const WHITE := Color("#f4f4f2")
const STEEL := Color("#8b93ad")


static func glass(a := 0.10) -> StandardMaterial3D:
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.72, 0.86, 1.0, a)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.05
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return gm


## Caixa de toalhas (toalheiro) com a toalha dobrada na borda.
static func towel_box(b: Build, t: Transform3D, col := Color("#2457c8")) -> void:
	var old := b.xf
	b.at(t)
	b.color(col, 0.6).mat("plastico")
	b.box(Vector3(0, 0.03, 0), Vector3(0.46, 0.04, 0.34))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.23 * s, 0.24, 0), Vector3(0.025, 0.42, 0.34))
		b.box(Vector3(0, 0.24, 0.17 * s), Vector3(0.46, 0.42, 0.025))
	b.color(WHITE, 0.9).mat("tecido")
	b.rbox(Vector3(0.02, 0.44, 0.1), Vector3(0.34, 0.05, 0.22), 0.022, Basis(Vector3.RIGHT, 0.5))
	b.rbox(Vector3(0.02, 0.33, 0.185), Vector3(0.34, 0.2, 0.03), 0.014)
	b.at(old)


## Cadeira baixa de juiz de linha, com o lugar de quem senta.
static func judge_chair(b: Build, p: Vector3, look: Vector3) -> Transform3D:
	return Props.chair(b, Props.facing(p, look), Color("#1d2a55"))


# ------------------------------------------------------------------ tênis

## Entorno da quadra de tênis. A quadra vai de z = -11,885 (rival) a +11,885 (jogador); a câmera fica em +Z.
static func tennis(parent: Node3D, title: String) -> Dictionary:
	var b := Build.new()
	var sit: Array = []
	var stand: Array = []
	# palitos de simples e faixa central da rede
	b.color(Color("#d8dce6"), 0.4).mat("metal_pintado")
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(5.03 * s, 0, 0), Vector3(5.03 * s, 1.07, 0), 0.02, 8)
		b.cyl(Vector3(6.4 * s, 0, 0), Vector3(6.4 * s, 1.07, 0), 0.05, 10)
		b.box(Vector3(6.4 * s, 1.09, 0), Vector3(0.14, 0.04, 0.14))
	b.color(WHITE, 0.8).mat("lona")
	b.box(Vector3(0, 0.46, 0), Vector3(0.05, 0.92, 0.012))
	# marca central das linhas de fundo
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.013, (11.885 - 0.06) * s), Vector3(0.06, 0.004, 0.12))
	# cadeira alta do árbitro, do lado esquerdo, na linha da rede
	sit.append(PropsRaias.high_chair(b, Props.xf(Vector3(-7.5, 0, 0), 90.0), 1.9))
	b.color(Color("#1d2a55"), 0.7).mat("lona")
	b.box(Vector3(-7.5, 2.9, 0), Vector3(0.9, 0.04, 0.9))
	# bancos dos jogadores com guarda-sol, toalhas e bolsas
	for s: float in [-1.0, 1.0]:
		PropsCampo.athletes_area(b, Props.xf(Vector3(-8.7, 0, 3.4 * s), 90.0), 1.7)
		towel_box(b, Props.xf(Vector3(-8.2, 0, 5.0 * s), 90.0))
	# juízes de linha: fundo do rival (três), laterais (quatro) e dois no fundo do jogador, fora do caminho
	for x: float in [-4.115, 0.0, 4.115]:
		stand.append(Props.facing(Vector3(x, 0, -17.2), Vector3(x, 0, 0)))
	for z: float in [-11.885, -6.4, 6.4]:
		stand.append(Props.facing(Vector3(8.9, 0, z), Vector3(0, 0, z)))
	stand.append(Props.facing(Vector3(-8.9, 0, -11.885), Vector3(0, 0, -11.885)))
	# pegadores de bola parados nos cantos do fundo do rival
	for s: float in [-1.0, 1.0]:
		stand.append(Props.facing(Vector3(7.6 * s, 0, -17.4), Vector3(0, 0, 0)))
		towel_box(b, Props.xf(Vector3(6.3 * s, 0, -17.6), 0.0), Color("#17c3b2"))
	# lonas de fundo e laterais (onde a bola fica fácil de ver)
	b.color(Color("#12305a"), 0.95).mat("lona")
	b.box(Vector3(0, 1.3, -18.55), Vector3(21.6, 2.6, 0.08))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(10.75 * s, 0.9, -15.0), Vector3(0.08, 1.8, 7.0))
		b.box(Vector3(10.75 * s, 0.9, 15.0), Vector3(0.08, 1.8, 7.0))
	b.color(STEEL, 0.5).mat("galvanizado")
	for i in 10:
		b.cyl(Vector3(-10.8 + i * 2.4, 0, -18.62), Vector3(-10.8 + i * 2.4, 2.7, -18.62), 0.035, 6)
	# torres de luz nos quatro cantos
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(11.6 * sx, 0, 19.8 * sz)
			b.color(STEEL, 0.5).mat("galvanizado")
			b.cyl(p, p + Vector3.UP * 17.0, 0.16, 8)
			b.color(Color("#15192c"), 0.5).mat("metal_pintado")
			b.box(p + Vector3(0, 17.4, 0), Vector3(3.0, 1.6, 0.4), Basis(Vector3.UP, atan2(-sx, -sz)))
			b.color(Color(1, 0.98, 0.9), 0.3)
			b.glow = 2.4
			b.box(p + Vector3(-sx * 0.15, 17.4, -sz * 0.15), Vector3(2.7, 1.3, 0.2), Basis(Vector3.UP, atan2(-sx, -sz)))
			b.glow = 0.0
	# fotógrafos no chão do lado direito e câmeras de TV
	var ph := Props.photo_row(b, Vector3(9.6, 0, -4.5), Vector3(9.6, 0, -0.6), 5, Vector3(0, 0, 0))
	stand.append(Props.tv_cam(b, Props.facing(Vector3(-2.2, 0, -17.6), Vector3(0, 0, 0)), 1.2))
	stand.append(Props.tv_cam(b, Props.facing(Vector3(9.4, 0, 2.2), Vector3(0, 0, 0))))
	stand.append(Props.cam_tower(b, Props.facing(Vector3(-9.6, 0, -15.5), Vector3(0, 0, 0)), 2.4, 1.8))
	parent.add_child(b.node())
	Props.people(parent, sit, true, 41)
	Props.people(parent, stand, false, 43)
	Props.people(parent, ph, true, 44)
	for x: float in [-6.5, 6.5]:
		Stage.label(parent, "JOGOS MUNDIAIS 2028", Vector3(x, 1.5, -18.5), 0.55, Color(1, 1, 1, 0.8))
	# placar físico (sets, games e pontos) e velocímetro do saque, no fundo
	var board := Props.scoreboard(parent, Props.facing(Vector3(-7.3, 0, -18.0), Vector3(0, 2, 12)), 4.4, 1.9, 2.75, title)
	var speed := Props.scoreboard(parent, Props.facing(Vector3(7.6, 0, -18.0), Vector3(0, 2, 12)), 2.4, 1.25, 2.75, "SAQUE")
	Props.board_text(speed, "v", "--- km/h", Vector2(0, -0.1), 0.42, Color("#ffd23d"))
	return {"board": board, "speed": speed}


# ------------------------------------------------------------------ tênis de mesa

## Área de jogo de 7 x 14 m com separadores, piso vermelho, mesa do árbitro com placar de virar, árbitro auxiliar,
## toalheiros, cadeiras dos técnicos e placares.
static func table_tennis(parent: Node3D, title: String) -> Dictionary:
	Stage.ground(parent, "lona", Vector2(7.0, 14.0), Vector3(0, 0.004, 0), {"col": Color("#b5303a"), "col2": Color("#ad2c36")})
	var b := Build.new()
	var sit: Array = []
	# separadores: módulos de 2,33 m por 0,75 m com faixa clara
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -7.0 + (i + 0.5) * 14.0 / 6.0
			_sep(b, Vector3(3.5 * s, 0, z), 14.0 / 6.0 - 0.06, true)
		for i in 3:
			var x := -3.5 + (i + 0.5) * 7.0 / 3.0
			_sep(b, Vector3(x, 0, 7.0 * s), 7.0 / 3.0 - 0.06, false)
	# mesa do árbitro à esquerda, na linha da rede
	b.color(Color("#d9dbe2"), 0.5).mat("plastico")
	b.box(Vector3(-2.75, 0.72, 0), Vector3(0.6, 0.04, 1.1))
	b.color(Color("#1d2a55"), 0.8).mat("tecido")
	b.box(Vector3(-2.47, 0.36, 0), Vector3(0.03, 0.72, 1.1))
	for z: float in [-0.53, 0.53]:
		b.box(Vector3(-2.75, 0.36, z), Vector3(0.6, 0.72, 0.03))
	sit.append(Props.chair(b, Props.xf(Vector3(-3.15, 0, 0), 90.0)))
	# placar de virar em cima da mesa
	b.color(Color("#15192c"), 0.5).mat("plastico")
	b.box(Vector3(-2.62, 0.93, 0), Vector3(0.06, 0.38, 0.86))
	b.color(WHITE, 0.6).mat("plastico")
	for z: float in [-0.24, 0.24]:
		b.box(Vector3(-2.585, 0.94, z), Vector3(0.012, 0.30, 0.30))
	for z: float in [-0.05, 0.05]:
		b.box(Vector3(-2.585, 1.02, z), Vector3(0.012, 0.12, 0.08))
	# árbitro auxiliar do outro lado
	sit.append(Props.chair(b, Props.xf(Vector3(3.05, 0, 0), -90.0)))
	b.color(Color("#d9dbe2"), 0.5).mat("plastico")
	b.box(Vector3(2.7, 0.5, 0), Vector3(0.4, 0.04, 0.5))
	b.color(Color("#1d2a55"), 0.8).mat("metal_pintado")
	b.box(Vector3(2.7, 0.25, 0), Vector3(0.06, 0.5, 0.06))
	# toalheiros perto do árbitro, um de cada jogador
	for s: float in [-1.0, 1.0]:
		towel_box(b, Props.xf(Vector3(-2.9, 0, 1.3 * s), 90.0), Color("#2457c8") if s > 0 else Color("#17c3b2"))
	# técnicos atrás dos separadores, bolsas e garrafas
	for s: float in [-1.0, 1.0]:
		sit.append(Props.chair(b, Props.facing(Vector3(4.3, 0, 5.2 * s), Vector3(0, 0, 0)), Props.CORAL if s > 0 else Props.TEAL))
		Props.bag(b, Props.xf(Vector3(4.9, 0, 5.9 * s), 30.0 * s), Props.CORAL if s > 0 else Props.TEAL)
		Props.cooler(b, Props.xf(Vector3(-4.6, 0, 5.4 * s), 90.0))
	# mesa dos oficiais no fundo e fotógrafos
	var ph := Props.photo_row(b, Vector3(4.1, 0, -3.4), Vector3(4.1, 0, -0.9), 4, Vector3(0, 0, 0))
	parent.add_child(b.node())
	Props.people(parent, sit, true, 51)
	Props.people(parent, ph, true, 52)
	Props.officials(parent, Props.xf(Vector3(0, 0, -8.4)), 3.6, {"mon": 2, "txt": "ARBITRAGEM"})
	# números do placar de virar (pontos grandes, games pequenos)
	var flip := {"no": parent, "face": Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.575, 0.94, 0)), "w": 0.86, "h": 0.38, "lbl": {}}
	var boards: Array = []
	for s: float in [-1.0, 1.0]:
		boards.append(Props.scoreboard(parent, Props.facing(Vector3(6.2 * s, 0, -8.3), Vector3(0, 1, 6)), 3.2, 1.6, 1.5, title))
	return {"flip": flip, "boards": boards}


static func _sep(b: Build, c: Vector3, w: float, along_z: bool) -> void:
	var bs := Basis(Vector3.UP, PI * 0.5) if along_z else Basis.IDENTITY
	b.color(Color("#1b3f96"), 0.8).mat("lona")
	b.box(c + Vector3(0, 0.40, 0), Vector3(w, 0.70, 0.04), bs)
	b.color(Color("#e8ecf6"), 0.8).mat("lona")
	b.box(c + Vector3(0, 0.62, 0), Vector3(w, 0.10, 0.046), bs)
	b.color(Color("#15192c"), 0.6).mat("plastico")
	for k: float in [-0.42, 0.42]:
		b.box(c + bs * Vector3(w * k, 0.025, 0), Vector3(0.05, 0.05, 0.36), bs)


# ------------------------------------------------------------------ badminton

## Entorno da quadra de badminton (6,1 x 13,4 m, rede em z = 0).
static func badminton(parent: Node3D, title: String) -> Dictionary:
	var b := Build.new()
	var sit: Array = []
	# cadeira alta do árbitro à esquerda e juiz de serviço à direita, na linha da rede
	sit.append(PropsRaias.high_chair(b, Props.xf(Vector3(-4.0, 0, 0), 90.0), 1.55))
	sit.append(Props.chair(b, Props.xf(Vector3(4.0, 0, 0), -90.0)))
	# caixa de petecas ao lado do juiz de serviço: tubos em pé
	b.color(Color("#2457c8"), 0.6).mat("plastico")
	b.box(Vector3(4.05, 0.14, 0.62), Vector3(0.42, 0.28, 0.30))
	b.color(WHITE, 0.6).mat("plastico")
	for i in 4:
		b.cyl(Vector3(3.92 + i * 0.085, 0.28, 0.62), Vector3(3.92 + i * 0.085, 0.62, 0.62), 0.036, 8)
	b.color(Color("#c8342c"), 0.6).mat("plastico")
	for i in 4:
		b.cyl(Vector3(3.92 + i * 0.085, 0.62, 0.62), Vector3(3.92 + i * 0.085, 0.64, 0.62), 0.038, 8)
	# juízes de linha: laterais (atrás do fundo) e linhas de fundo e de saque (ao lado)
	for sz: float in [-1.0, 1.0]:
		for x: float in [-2.59, 2.59]:
			sit.append(judge_chair(b, Vector3(x, 0, 8.6 * sz), Vector3(x, 0, 0)))
		sit.append(judge_chair(b, Vector3(4.6, 0, 6.7 * sz), Vector3(0, 0, 6.7 * sz)))
		sit.append(judge_chair(b, Vector3(-4.6, 0, 1.98 * sz + 0.9 * sz), Vector3(0, 0, 1.98 * sz)))
	# cestos e bolsas dos jogadores, toalheiros
	for s: float in [-1.0, 1.0]:
		PropsRaias.basket(b, Props.xf(Vector3(-4.4, 0, 3.6 * s), 90.0), Color("#2457c8") if s > 0 else Color("#c8342c"))
		Props.bag(b, Props.xf(Vector3(-4.9, 0, 4.4 * s), 20.0), Props.NAVY, 0.8)
		towel_box(b, Props.xf(Vector3(-4.4, 0, 5.2 * s), 90.0))
		# técnicos: duas cadeiras atrás de cada fundo, no canto
		for k in 2:
			sit.append(Props.chair(b, Props.facing(Vector3(5.6 + k * 0.7, 0, 9.4 * s), Vector3(0, 0, 0)), Props.TEAL if s > 0 else Props.CORAL))
	# esfregão de quadra encostado
	b.color(STEEL, 0.5).mat("metal_escovado")
	b.cyl(Vector3(5.6, 0.02, -2.0), Vector3(5.9, 1.3, -2.3), 0.015, 6)
	b.color(Color("#2a9a5a"), 0.9).mat("carpete")
	b.box(Vector3(5.6, 0.03, -2.0), Vector3(0.9, 0.05, 0.14), Basis(Vector3.UP, 0.6))
	var ph := Props.photo_row(b, Vector3(5.3, 0, 1.0), Vector3(5.3, 0, 4.6), 5, Vector3(0, 0, 0))
	parent.add_child(b.node())
	Props.people(parent, sit, true, 61)
	Props.people(parent, ph, true, 62)
	Props.officials(parent, Props.xf(Vector3(0, 0, -10.6)), 4.0, {"mon": 2, "txt": "ARBITRAGEM"})
	var boards: Array = []
	for s: float in [-1.0, 1.0]:
		boards.append(Props.scoreboard(parent, Props.facing(Vector3(6.6 * s, 0, -10.3), Vector3(0, 1, 6)), 3.2, 1.6, 1.5, title))
	return {"boards": boards}


# ------------------------------------------------------------------ squash

## Linha de fora da parede lateral na profundidade z (4,57 m na frente caindo para 2,13 m atrás).
static func squash_out(z: float) -> float:
	return lerpf(4.57, 2.13, clampf((z + 9.75) / 9.75, 0.0, 1.0))


## Quadra de squash de vidro: parede da frente em z = -9,75, parede de trás (vidro com porta) em z = 0.
static func squash(parent: Node3D, title: String) -> Dictionary:
	var b := Build.new()
	# parede da frente: painel claro, lata, linha de serviço e linha de fora
	b.color(Color("#e9eef7"), 0.45).mat("pintura")
	b.box(Vector3(0, 2.75, -9.85), Vector3(6.6, 5.5, 0.2))
	b.color(Color("#7d879e"), 0.25).mat("metal_escovado")
	b.box(Vector3(0, 0.235, -9.735), Vector3(6.4, 0.47, 0.03))
	b.color(RED, 0.5).mat("pintura")
	b.box(Vector3(0, 0.455, -9.725), Vector3(6.4, 0.05, 0.04))
	b.box(Vector3(0, 1.78, -9.74), Vector3(6.4, 0.05, 0.02))
	b.box(Vector3(0, 4.57, -9.74), Vector3(6.4, 0.05, 0.02))
	# linhas de fora inclinadas nas laterais e a de trás no topo do vidro
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(3.185 * s, 4.57, -9.75), Vector3(3.185 * s, 2.13, 0), 0.022, 6)
	b.cyl(Vector3(-3.2, 2.13, 0), Vector3(3.2, 2.13, 0), 0.022, 6)
	# estrutura de aço: montantes, travessas e moldura da porta
	b.color(Color("#c8ccd8"), 0.3).mat("metal_escovado")
	for z: float in [-9.75, -6.5, -3.25, 0.0]:
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(3.26 * s, 2.9, z), Vector3(0.07, 5.8, 0.07))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(3.26 * s, 5.8, -4.875), Vector3(0.07, 0.07, 9.82))
		b.box(Vector3(0.48 * s, 1.065, 0.0), Vector3(0.04, 2.13, 0.04))
	b.box(Vector3(0, 5.8, -9.75), Vector3(6.6, 0.07, 0.07))
	b.box(Vector3(0, 5.8, 0), Vector3(6.6, 0.07, 0.07))
	b.color(Color("#15192c"), 0.4).mat("ferro")
	b.box(Vector3(0.4, 1.02, 0.03), Vector3(0.03, 0.14, 0.05))
	# teto de luz sobre a quadra
	b.color(STEEL, 0.45).mat("galvanizado")
	Stage.truss(b, Vector3(-3.3, 6.6, -9.8), Vector3(-3.3, 6.6, 0.1), 0.7, 0.05)
	Stage.truss(b, Vector3(3.3, 6.6, -9.8), Vector3(3.3, 6.6, 0.1), 0.7, 0.05)
	for z: float in [-8.6, -6.1, -3.6, -1.1]:
		Stage.truss(b, Vector3(-3.3, 6.6, z), Vector3(3.3, 6.6, z), 0.5, 0.04)
		b.color(Color(1, 0.98, 0.92), 0.3)
		b.glow = 3.0
		for x: float in [-1.7, 1.7]:
			b.box(Vector3(x, 6.3, z), Vector3(1.6, 0.05, 0.5))
		b.glow = 0.0
		b.color(STEEL, 0.45).mat("galvanizado")
	for sx: float in [-1.0, 1.0]:
		for z: float in [-9.8, 0.1]:
			b.cyl(Vector3(3.3 * sx, 5.8, z), Vector3(3.3 * sx, 6.6, z), 0.05, 6)
	# atrás do vidro: mesa do árbitro e do marcador, cadeiras dos jogadores e duas fileiras de público
	var sit: Array = []
	for s: float in [-1.0, 1.0]:
		sit.append(Props.chair(b, Props.xf(Vector3(2.55 * s, 0, 0.9), 180.0), Props.CORAL if s > 0 else Props.TEAL))
		Props.bag(b, Props.xf(Vector3(2.0 * s, 0, 0.8), 70.0), Props.NAVY, 0.75)
		towel_box(b, Props.xf(Vector3(3.0 * s, 0, 0.5), 180.0))
	b.color(Color("#30364f"), 0.8).mat("carpete")
	b.box(Vector3(0, 0.2, 3.3), Vector3(7.4, 0.4, 1.0))
	sit.append_array(Props.bench(b, Props.xf(Vector3(-2.3, 0, 2.3), 180.0), 2.8, Color("#2457c8")))
	sit.append_array(Props.bench(b, Props.xf(Vector3(2.3, 0, 2.3), 180.0), 2.8, Color("#2457c8")))
	sit.append_array(Props.bench(b, Props.xf(Vector3(0, 0.4, 3.3), 180.0), 7.0, Color("#ffb52e")))
	parent.add_child(b.node())
	Props.people(parent, sit, true, 71)
	Props.officials(parent, Props.xf(Vector3(0, 0, 1.35), 180.0), 1.9, {"mon": 1, "txt": "ÁRBITRO"})
	# vidros: laterais com o topo acima da linha de fora e parede de trás
	# (vidro temperado de 12 mm em painéis, com junta entre eles, aletas de vidro atrás e ferragens de inox)
	var g := Build.new()
	g.color(Color(0.80, 0.90, 1.0), 0.06).mat("vidro")
	for s: float in [-1.0, 1.0]:
		var x := 3.22 * s
		for k in 3:
			var z0 := -9.75 + k * 3.25 + 0.04
			var z1 := -9.75 + (k + 1) * 3.25 - 0.04
			g.box(Vector3(x, 2.9, (z0 + z1) * 0.5), Vector3(0.012, 5.78, z1 - z0))
	var bx := [-3.2, -1.84, -0.48, 0.48, 1.84, 3.2]
	for k in 5:
		var x0: float = bx[k] + 0.004
		var x1: float = bx[k + 1] - 0.004
		g.box(Vector3((x0 + x1) * 0.5, 1.065, 0.01), Vector3(x1 - x0, 2.12, 0.012))
	for x: float in [-1.84, 1.84]:
		g.box(Vector3(x, 1.065, 0.17), Vector3(0.012, 2.12, 0.30))
	g.color(Color("#c8ccd8"), 0.3).mat("metal_escovado")
	for x: float in [-1.84, 1.84]:
		for y: float in [0.25, 1.065, 1.88]:
			g.box(Vector3(x, y, 0.03), Vector3(0.11, 0.07, 0.03))
			for d: float in [-0.035, 0.035]:
				g.bolt(Vector3(x + d, y, 0.045), Vector3(0, 0, 1), 0.008)
	# dobradiças e puxador da porta
	for y: float in [0.3, 1.8]:
		g.box(Vector3(-0.46, y, 0.02), Vector3(0.09, 0.12, 0.035))
	g.tube([Vector3(0.36, 0.9, 0.02), Vector3(0.36, 0.9, 0.07), Vector3(0.36, 1.2, 0.07), Vector3(0.36, 1.2, 0.02)], 0.011, 8)
	var gn := g.node(null, false)
	parent.add_child(gn)
	Stage.label(parent, "JOGOS MUNDIAIS 2028", Vector3(0, 3.2, -9.73), 0.55, Color("#b8c2da"))
	var boards: Array = []
	for s: float in [-1.0, 1.0]:
		boards.append(Props.scoreboard(parent, Props.facing(Vector3(5.6 * s, 0, -10.6), Vector3(0, 1, 2)), 2.8, 1.5, 2.2, title))
	return {"boards": boards}
