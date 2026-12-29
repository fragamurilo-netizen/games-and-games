extends Duel
## Boxe e taekwondo.
## Boxe: quatro golpes à cabeça ou ao corpo ({down} junto do botão), guarda alta ou baixa que cansa, esquiva com
## direção (recuo, pêndulo, mergulho), combinações, cordas que encurralam, cinco juízes e instrução do corner.
## O que só o boxe tem (queixo, corpo, abalo, clinche, alcance, canhotos e estilos) está em `Boxe`; o que só o taekwondo tem, em `Dojang`.
## Taekwondo: melhor de três rounds, giro no colete (4) ou na cabeça (5), contra-ataque no recuo, gam-jeom por
## sair da área ou cair, diferença de 12 pontos e desempate por critério.

const BOX := {
	"a": {"n": "Jab", "c": "jab_e", "l": "mao_e", "reach": 1.16, "dmg": 4.0, "sta": 5.0, "sp": 1.6, "end": 0.60, "kind": "reto"},
	"b": {"n": "Direto", "c": "direto_d", "l": "mao_d", "reach": 1.20, "dmg": 7.5, "sta": 9.0, "sp": 1.4, "end": 0.70, "kind": "reto"},
	"x": {"n": "Gancho", "c": "gancho_e", "l": "mao_e", "reach": 1.02, "dmg": 9.5, "sta": 12.0, "sp": 1.3, "end": 0.75, "kind": "gancho"},
	"y": {"n": "Uper", "c": "uper_e", "l": "mao_e", "reach": 0.98, "dmg": 10.5, "sta": 13.0, "sp": 1.3, "end": 0.78, "kind": "uper"},
}
const TKD := {
	"a": {"n": "Chute no colete", "c": "chute_frontal_d", "l": "pe_d", "reach": 1.55, "dmg": 2.0, "sta": 9.0, "sp": 1.7, "end": 1.15, "high": false, "pts": 2, "kind": "reto"},
	"b": {"n": "Chute na cabeça", "c": "chute_alto_d", "l": "pe_d", "reach": 1.50, "dmg": 3.0, "sta": 15.0, "sp": 1.75, "end": 1.55, "high": true, "pts": 3, "kind": "reto"},
	"x": {"n": "Giro", "c": "chute_giro", "l": "pe_d", "reach": 1.55, "dmg": 4.0, "sta": 20.0, "sp": 1.25, "end": 1.25, "high": false, "pts": 4, "kind": "giro"},
	"y": {"n": "Soco", "c": "jab_e", "l": "mao_e", "reach": 1.10, "dmg": 1.0, "sta": 5.0, "sp": 1.5, "end": 0.62, "high": false, "pts": 1, "kind": "reto"},
}
const PLANS := {
	"recuperar": ["RECUPERAR", "Volta com mais fôlego e vida"],
	"pressionar": ["PRESSIONAR", "Golpes mais fortes, cansa mais"],
	"contra": ["CONTRA-ATACAR", "Esquiva mais longa, contragolpe em dobro"],
}
const RED := Color("#d8303a")
const BLUE := Color("#2a5ad0")

const RingRopes := preload("res://scripts/venue/ring_ropes.gd")
const Reader := preload("res://scripts/sports/rival.gd")
var reader := Reader.new()
var pending := Ctl.Command.new()
var combo_epoch := -1
var ropes: RingRopes
var tkd := false
var bx: Boxe = null               # só no boxe
var dj: Dojang = null             # só no taekwondo
var AT: Dictionary = BOX
var F: Array = []
var rnd := 0
var clock := 40.0
var RL := 40.0
var st := "espera"
var st_t := 0.0
var cards := [0, 0]                # boxe: juízes a favor de cada um até aqui
var judges: Array = []             # boxe: soma de cada um dos cinco juízes [[a, b], ...]
var last_cards: Array = []         # cartões do round que acabou
var round_pts := [0.0, 0.0]
var soma := bool(Regulamento.r("taekwondo", "soma", false))      # até Tóquio 2020 os pontos dos três rounds somavam
var rw := [0, 0]                   # taekwondo: rounds vencidos
var gj := [0, 0]                   # taekwondo: gam-jeom no round
var tech := [[0, 0, 0, 0], [0, 0, 0, 0]]   # taekwondo: pontos de giro, cabeça, colete e acertos (desempate)
var count := 0.0
var rise := 0.0
var ax := Vector3(1, 0, 0)
var fx: GPUParticles3D
var lim := 2.7
var FY := 0.915
var ref_st := {}
var ref_p := {}
var boards: Array = []
var faces: Array = []
var board_t := 0.0
var stools: Array = []
var combo_show := 0.0
var combo_n := 0
var cam_side := 1.0               # de que lado do par a câmera fica (troca para não sair do ringue)


func _extra() -> Array:
	if ref_p.is_empty():
		ref_p = PropsLutas.ref_person(int(rng.seed % 89), "paleta" if str(ev["p"]["tipo"]) == "tkd" else "boxe")
	return [[ref_p, "arbitro"]]


func _setup() -> void:
	tkd = str(ev["p"]["tipo"]) == "tkd"
	AT = TKD if tkd else BOX
	RL = 34.0 if tkd else 40.0
	hype_base = 0.3
	intro_len = 5.0
	_split()
	Stage.sky(self, "interno", 60)
	if tkd:
		lim = 4.0
		FY = 0.606
		var hw := 14.0
		var hd := 12.0
		Stage.arena(self, hw, hd, 15, {"seat": Color("#17c3b2"), "seat2": Color("#2457c8")})
		Stage.ground(self, "concreto", Vector2(hw * 2 + 2, hd * 2 + 2), Vector3.ZERO, {"col": Color("#2b3150"), "col2": Color("#262c48")})
		# plataforma de 12 x 12 m: área octogonal de 8 m entre lados (azul) e área de segurança (vermelha)
		var ph := 6.0
		PropsLutas.platform(self, ph, ph, 0.6, {"col": Color("#1a2248"), "edge": Color("#d8dbe2"), "steps": [[Vector3(-ph, 0, 2.2), -90.0], [Vector3(ph, 0, 2.2), 90.0], [Vector3(0, 0, -ph), 180.0, 2.4]]})
		Stage.ground(self, "tatame", Vector2(ph * 2, ph * 2), Vector3(0, 0.602, 0), {"col": Color("#d8463c"), "col2": Color("#cf4034")})
		var o := PackedVector2Array()
		for i in 8:
			o.append(Vector2.from_angle(TAU * (i + 0.5) / 8) * 4.33)
		Stage.patch(self, "tatame", o, 0.606, {"col": Color("#2c4fa8"), "col2": Color("#294a9e")})
		var L: Array = []
		for k in range(-5, 6):
			L.append(["l", float(k), -ph, float(k), ph])
			L.append(["l", -ph, float(k), ph, float(k)])
		Stage.lines(self, L, 0.010, Color(0, 0, 0, 0.10), 0.609)
		# marcas dos atletas (a 1 m do centro) e do árbitro
		Stage.lines(self, [["f", -1.05, -0.2, -0.95, 0.2]], 0.05, RED, 0.611)
		Stage.lines(self, [["f", 0.95, -0.2, 1.05, 0.2]], 0.05, BLUE, 0.611)
		Stage.lines(self, [["f", -0.2, -1.55, 0.2, -1.45]], 0.05, Color("#f4f4f4"), 0.611)
		# três juízes de canto, mesa de revisão de vídeo, técnicos e placares
		var sr := PropsLutas.surround(self, ph, ph, {"title": "TAEKWONDO · %s" % str(ev["prova"]).to_upper(), "ca": RED, "cb": BLUE, "mesa_txt": "REVISÃO DE VÍDEO",
			"juizes": [Vector3(-ph - 1.0, 0, -ph - 0.6), Vector3(ph + 1.0, 0, -ph - 0.6), Vector3(0.0, 0, ph + 1.3)]})
		boards = sr["boards"]
		faces = Props.arena_kit(self, hw, hd, {"rows": 15})
	else:
		lim = 2.7
		FY = 0.915
		Stage.arena(self, 13, 11, 16, {"seat": Color("#c8342c"), "seat2": Color("#2a2f55")})
		Stage.ground(self, "concreto", Vector2(28, 24), Vector3.ZERO, {"col": Color("#2a3154"), "col2": Color("#262c4c")})
		_ring()
		_ringside()
		faces = Props.arena_kit(self, 13, 11, {"rows": 16})
	fx = Fx.burst(self, "suor", 24)
	_gear()
	_reset()
	ref_st = PropsLutas.ref_new(ath[-1], Vector3(0, FY, -1.8))
	_board()


func _ring() -> void:
	var b := Build.new()
	# plataforma com saia de lona e faixa
	b.color(Stage.NAVY, 0.8)
	b.box(Vector3(0, 0.45, 0), Vector3(7.6, 0.9, 7.6))
	b.color(Color("#101a44"), 0.85)
	b.box(Vector3(0, 0.05, 0), Vector3(7.66, 0.10, 7.66))
	b.color(Color("#f4f4f4"), 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.84, s * 3.806), Vector3(7.62, 0.05, 0.012))
		b.box(Vector3(s * 3.806, 0.84, 0), Vector3(0.012, 0.05, 7.62))
	b.color(Color("#5fb0e8"), 0.95)
	b.box(Vector3(0, 0.905, 0), Vector3(7.5, 0.02, 7.5))
	var cs := [RED, Color("#f4f4f4"), BLUE, Color("#f4f4f4")]
	var P4 := [Vector3(-3.15, 0, 3.15), Vector3(3.15, 0, 3.15), Vector3(3.15, 0, -3.15), Vector3(-3.15, 0, -3.15)]
	for i in 4:
		b.color(cs[i], 0.6)
		b.cyl(P4[i] + Vector3(0, 0.9, 0), P4[i] + Vector3(0, 2.35, 0), 0.06, 10)
		b.box(P4[i] * 0.96 + Vector3(0, 1.75, 0), Vector3(0.22, 1.05, 0.22), Basis(Vector3.UP, PI / 4))
		var q: Vector3 = P4[(i + 1) % 4]
		var d: Vector3 = (q - (P4[i] as Vector3)).normalized()
		for k in 4:
			var y := RingRopes.Y0 + k * RingRopes.STEP
			var a0: Vector3 = (P4[i] as Vector3) * 0.95 + Vector3(0, y, 0)
			var a1: Vector3 = q * 0.95 + Vector3(0, y, 0)
			# tensores: esticador de metal e gancho no poste
			b.color(Color("#b9bec9"), 0.3)
			b.cyl(a0, a0 + d * RingRopes.SCREW, 0.012, 6)
			b.cyl(a1 - d * RingRopes.SCREW, a1, 0.012, 6)
			b.cyl(a0 + d * 0.12, a0 + d * 0.26, 0.026, 8)
			b.cyl(a1 - d * 0.26, a1 - d * 0.12, 0.026, 8)
	ropes = RingRopes.new()
	ropes.setup(P4, cs)
	add_child(ropes)
	# degraus nos cantos vermelho e azul e no canto neutro de trás
	Props.steps(b, Props.xf(Vector3(-3.8, 0, 2.7), -90.0), 1.1, 0.9, 5, RED.darkened(0.45))
	Props.steps(b, Props.xf(Vector3(3.8, 0, -2.7), 90.0), 1.1, 0.9, 5, BLUE.darkened(0.45))
	Props.steps(b, Props.xf(Vector3(-2.7, 0, -3.8), 180.0), 1.1, 0.9, 5)
	add_child(b.node())
	Stage.label(self, "PODIUM 2028", Vector3(0, 0.922, 0), 1.0, Color(1, 1, 1, 0.55), Vector3(-90, 0, 0))
	for s: float in [-1.0, 1.0]:
		Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(0, 0.45, s * 3.812), 0.36, Color(1, 1, 1, 0.9), Vector3(0, 0.0 if s > 0 else 180.0, 0))
		Stage.label(self, "BOXE", Vector3(s * 3.812, 0.45, 0), 0.4, Color(1, 1, 1, 0.9), Vector3(0, 90.0 * s, 0))
	# banquinhos do intervalo (só aparecem entre os rounds)
	for i in 2:
		var sb := Build.new()
		Props.stool(sb, Props.xf(Vector3.ZERO), RED if i == 0 else BLUE)
		var n := sb.node()
		n.position = _corner(i)
		n.visible = false
		add_child(n)
		stools.append(n)


func replay_surface() -> PackedVector3Array:
	return ropes.snapshot() if ropes != null and not tkd else PackedVector3Array()


func display_surface(samples: PackedVector3Array) -> void:
	if ropes != null and not tkd:
		ropes.display(samples)


func _corner(i: int) -> Vector3:
	return Vector3(-2.35 if i == 0 else 2.35, 0.915, 2.35 if i == 0 else -2.35)


## Em volta do ringue: equipe de canto com balde e banquinho, mesas dos cinco juízes, cronometrista com gongo,
## médico, fotógrafos e placares.
func _ringside() -> void:
	var b := Build.new()
	var seats: Array = []
	var crew: Array = []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var c := Vector3(4.6 * s, 0, -4.6 * s)
		var col := RED if i == 0 else BLUE
		Props.stool(b, Props.xf(c + Vector3(s * 0.5, 0, 0.3 * s)), col)
		Props.bucket(b, Props.xf(c + Vector3(-s * 0.1, 0, -0.6 * s)))
		Props.bag(b, Props.xf(c + Vector3(s * 1.0, 0, -0.9 * s), 30.0), col)
		Props.cooler(b, Props.xf(c + Vector3(s * 1.5, 0, 0.6 * s), 90.0 * s))
		for k in 3:
			var p := c + Vector3(-s * 0.55 * (k - 1), 0, -s * 0.55 * (k - 1)) - Vector3(s, 0, -s) * 0.15
			crew.append(Props.facing(p, Vector3.ZERO))
	# cinco juízes: dois de cada lado e um atrás, cada um na sua mesinha
	var jp := [Vector3(-5.0, 0, -1.6), Vector3(-5.0, 0, 0.6), Vector3(5.0, 0, 1.6), Vector3(5.0, 0, -0.6), Vector3(1.9, 0, -5.0)]
	for p: Vector3 in jp:
		var t := Props.facing(p, Vector3(0, 0, p.z) if absf(p.x) > 4.0 else Vector3(p.x, 0, 0))
		seats.append_array(Props.table(b, t, 1.3, {"mon": 0, "txt": "JUIZ"}))
	# cronometrista com o gongo
	var tt := Props.xf(Vector3(-1.2, 0, -5.0))
	seats.append_array(Props.table(b, tt, 2.4, {"mon": 1, "txt": "CRONOMETRISTA"}))
	b.color(Color("#3a3f52"), 0.5)
	b.box(Vector3(-2.1, 0.80, -4.9), Vector3(0.3, 0.06, 0.3))
	b.cyl(Vector3(-2.1, 0.80, -4.9), Vector3(-2.1, 0.90, -4.9), 0.02, 6)
	b.color(Color("#d9a441"), 0.25)
	b.lathe(Vector3(-2.1, 0.90, -4.9), [Vector2(0.14, 0.0), Vector2(0.13, 0.04), Vector2(0.08, 0.075), Vector2(0.02, 0.085)], 16)
	# médico
	seats.append(Props.chair(b, Props.xf(Vector3(3.9, 0, -5.0)), Color("#f4f4f4")))
	var ph: Array = Props.photo_row(b, Vector3(-3.4, 0, 4.6), Vector3(-0.6, 0, 4.6), 3, Vector3(0, 1, 0))
	ph.append_array(Props.photo_row(b, Vector3(4.7, 0, 3.4), Vector3(4.7, 0, 2.2), 2, Vector3(0, 1, 0)))
	# entrada dos lutadores
	for s: float in [-1.0, 1.0]:
		Props.rope_posts(b, [Vector3(s * 6.2, 0, -6.2), Vector3(s * 7.6, 0, -7.4), Vector3(s * 9.0, 0, -8.6)], RED if s < 0 else BLUE)
		Props.rope_posts(b, [Vector3(s * 5.2, 0, -7.2), Vector3(s * 6.6, 0, -8.4), Vector3(s * 8.0, 0, -9.6)], RED if s < 0 else BLUE)
	add_child(b.node())
	Props.people(self, seats, true, 17)
	Props.people(self, crew, false, 41)
	Props.people(self, ph, true, 5)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 7.4, 0, -6.6)
		boards.append(Props.scoreboard(self, Props.facing(p, Vector3(0, 0, 2.0)), 3.2, 1.6, 1.6, "BOXE · %s" % str(ev["prova"]).to_upper()))


func _glove(a: Athlete, col: Color) -> void:
	Gear.boxing_pair(a, col)


func _gear() -> void:
	for i in 2:
		_gear_one(home[0] if i == 0 else away[0], i)


func _gear_one(a: Athlete, i: int) -> void:
	var col := RED if i == 0 else BLUE
	if tkd:
		Protecao.taekwondo(a, col)
	else:
		_glove(a, col)


func _swapped() -> void:
	_gear_one(away[0], 1)
	_reset()


func _reset() -> void:
	F = []
	for i in 2:
		var a := home[0] if i == 0 else away[0]
		F.append({"a": a, "pos": _marca(i), "st": "livre", "t": 0.0, "k": "", "hit": false, "hp": 100.0, "sta": 100.0, "kd": 0, "kdr": 0, "vel": Vector3.ZERO, "esq": 0.0, "contra": 0.0,
			"think": 0.4, "mv": Vector2.ZERO, "gd": false, "gl": false, "gdt": 0.0, "low": false, "up": false, "buf": "", "buf_low": false, "combo": 0, "dk": "recuo", "plan": "", "rope": 0, "landed": 0, "corpo": 0.0, "abal": 0.0,
			"sul": not tkd and posmod(hash("base%d" % int(a.info.get("semente", 1))), 6) == 0})
		a.play("guarda", {"blend": 0.1, "from": i * 0.2, "mirror": F[i]["sul"]})
	_place()


func _place() -> void:
	for i in 2:
		var f: Dictionary = F[i]
		var o: Dictionary = F[1 - i]
		var a: Athlete = f["a"]
		a.position = f["pos"]
		if f["st"] in ["queda", "canto", "festa", "caido", "retorno"]:
			continue
		var d: Vector3 = (o["pos"] as Vector3) - (f["pos"] as Vector3)
		a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 0.35)
		if draw_anim:
			_pernas(i, a, f)


## Base de lutador: mão e pé esquerdos na frente, pé de trás aberto e com o calcanhar solto. Vale para tudo menos o chute.
func _pernas(i: int, a: Athlete, f: Dictionary) -> void:
	if not f.has("pernas"):
		f["pernas"] = Pernas.new(7 + i * 31)
		f["pw"] = 0.0
	var L: Pernas = f["pernas"]
	var chute: bool = f["st"] == "golpe" and str(AT[f["k"]]["l"]).begins_with("pe")
	var quer := 0.0 if chute or not st in ["luta", "kalyeo", "espera"] or a.clip == "parado" or not f["st"] in ["livre", "golpe", "esquiva", "dor"] else 1.0
	f["pw"] = move_toward(float(f["pw"]), quer, 5.5 / 60.0)
	if quer <= 0.0 and float(f["pw"]) <= 0.0:
		L.solta()
		return
	if quer > 0.0 and not L.ligado():
		L.comeca(a)
	var u := a.hip_h / 0.94
	var cansa := 1.0 - float(f["sta"]) / 100.0
	var solto: bool = f["st"] == "livre" and not f["gd"]
	L.salto = ((0.034 if tkd else 0.015) * (1.0 if solto else 0.35)) * lerpf(1.0, 0.45, cansa)
	L.hz = (2.35 if tkd else 1.75) * lerpf(1.0, 0.8, cansa) * (1.0 + 0.05 * i)
	var soco: bool = f["st"] == "golpe"
	# no direto o calcanhar de trás gira para fora e empurra
	var gira := 0.0
	if soco and str(AT[f["k"]]["l"]) == "mao_d":
		gira = sin(clampf(float(f["t"]) / 0.5, 0.0, 1.0) * PI)
	var onde := a.global_transform if a.is_inside_tree() else a.transform      # na montagem o atleta ainda não entrou na cena
	var andar := (f["vel"] as Vector3) if f["st"] == "livre" else Vector3.ZERO
	if f.get("sul", false):
		L.passo(1.0 / 60.0, onde, andar, Vector3(0.17, 0.118 + 0.03 * gira, -0.25) * u, Vector3(-0.15, 0.092, 0.25) * u,
			Vector3(0.72 - 0.62 * gira, -0.30 - 0.25 * gira, 0.85), Vector3(0.28, 0.0, 1.0))
	else:
		L.passo(1.0 / 60.0, onde, andar,
			Vector3(0.15, 0.092, 0.25) * u, Vector3(-0.17, 0.118 + 0.03 * gira, -0.25) * u,
			Vector3(-0.28, 0.0, 1.0), Vector3(-0.72 + 0.62 * gira, -0.30 - 0.25 * gira, 0.85))
	var inv := onde.affine_inverse()
	var w := smoothstep(0.0, 1.0, float(f["pw"]))
	var ik := a.ik.duplicate()
	# no chute a perna que bate sai na frente; o pé de apoio larga o chão por último
	ik["pe_e"] = L.alvo(0, inv, 1.0 if quer > 0.0 else w)
	ik["pe_d"] = L.alvo(1, inv, 1.0 if quer > 0.0 else w * w)
	a.ik = ik
	if f["st"] == "livre":
		a.hip_offset = (L.quadril + Vector3(0, -0.055 * u, 0.0)) * w
	elif f["st"] in ["golpe", "dor"]:
		a.hip_offset = Vector3(L.quadril.x, minf(a.hip_offset.y, -0.055 * u * w), L.quadril.z)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(-2.4 + u, FY + 1.5, 4.6 - u), Vector3(0, FY + 1.1, 0), 42, 3.0)
	if not ref_st.is_empty():
		_ref(1.0 / 60.0)


func _match() -> void:
	reader = Reader.new(foe_p(), lv(), rng.seed)
	if tkd:
		dj = Dojang.new(self)
	else:
		bx = Boxe.new(self)
		bx.nova_luta()
	rnd = 0
	cards = [0, 0]
	judges = [[0, 0], [0, 0], [0, 0], [0, 0], [0, 0]]
	last_cards = []
	rw = [0, 0]
	pts = [0, 0]
	_reset()
	_round()


func _round() -> void:
	pending.key = ""
	if rnd > 0:
		reader.forget(0.72)
	rnd += 1
	clock = RL
	round_pts = [0.0, 0.0]
	gj = [0, 0]
	tech = [[0, 0, 0, 0], [0, 0, 0, 0]]
	if tkd and not (soma and rnd > 1):
		pts = [0, 0]
	st = "luta"
	st_t = 0.0
	for n: Node3D in stools:
		n.visible = false
	if bx != null:
		bx.novo_round()
	for i in 2:
		var f: Dictionary = F[i]
		f["st"] = "livre"
		f["vel"] = Vector3.ZERO
		f["rope"] = 0
		f["kdr"] = 0
		f["combo"] = 0
		f["parry"] = 0.0
		f["parry_cd"] = 0.0
		f["buf"] = ""
		var plan := str(f["plan"])
		if rnd > 1:
			f["sta"] = minf(100.0, float(f["sta"]) + (45.0 if not tkd else 60.0) + (22.0 if plan == "recuperar" else 0.0))
			f["hp"] = minf(100.0, float(f["hp"]) + 12.0 + (12.0 if plan == "recuperar" else 0.0))
		_toca(f, "guarda", 0.2)
	hud.pop("ROUND %d" % rnd, Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.35), 1.8)
	Sfx.play("sino" if not tkd else "apito", 0.7)
	PropsLutas.ref_sign(ref_st, "frente", 0.9)
	_board()


func _tick(dt: float) -> void:
	st_t += dt
	combo_show = maxf(0.0, combo_show - dt)
	match st:
		"luta":
			clock -= dt
			for fighter: Dictionary in F:
				fighter["parry"] = maxf(float(fighter.get("parry", 0.0)) - dt, 0.0)
				fighter["parry_cd"] = maxf(float(fighter.get("parry_cd", 0.0)) - dt, 0.0)
			_player()
			_ai(dt)
			for i in 2:
				_step_f(i, dt)
				# quem sai da troca recupera a cabeça aos poucos
				if not tkd and F[i]["st"] == "livre" and float(F[i]["hp"]) < 72.0:
					F[i]["hp"] = minf(72.0, float(F[i]["hp"]) + dt * 1.5)
			if bx != null and st == "luta":
				bx.passa(dt)
			if dj != null and st == "luta":
				dj.passa(dt)
			if st != "clinche":
				_sep()
			if st == "luta" and clock <= 0.0:
				_end_round()
		"clinche":
			clock = maxf(0.05, clock - dt)
			bx.passo_clinche(dt)
		"contagem":
			_counting(dt)
		"kalyeo":
			# Deixa o golpe ou a queda terminar antes da volta às marcas.
			if st_t < 0.5:
				for i in 2:
					_step_f(i, dt)
			elif _retorno(dt, false) and st_t >= 1.3:
				for f: Dictionary in F:
					f["st"] = "livre"
					f["rope"] = 0
					_toca(f, "guarda", 0.3)
				st = "luta"
				Sfx.play("apito", 0.3)
				if clock <= 0.0:
					_end_round()
		"pausa":
			if st_t >= 0.26 and _retorno(dt, not tkd) and st_t >= (2.6 if tkd else 1.6):
				if tkd:
					_round()
				else:
					_go_corner()
		"volta":
			if st_t >= 0.42 and _retorno(dt, false):
				_round()
		"canto":
			_interval()
		_:
			for i in 2:
				_step_f(i, dt)
	_place()
	if ropes != null and draw_anim:
		for f: Dictionary in F:
			ropes.follow(f["a"])
		ropes.advance(dt)
	_ref(dt)
	_cams()
	board_t -= dt
	if board_t <= 0.0:
		_board()


## Clipe do corpo inteiro na base de cada um: o canhoto faz tudo espelhado.
func _toca(f: Dictionary, clipe: String, blend: float) -> void:
	(f["a"] as Athlete).play(clipe, {"blend": blend, "mirror": f.get("sul", false)})


## Finta: arma o golpe e recolhe antes de esticar. Quem lê o ombro cai nela.
func _finta(i: int) -> bool:
	var f: Dictionary = F[i]
	if f["st"] != "golpe" or f["hit"] or f.has("cai") or int(f["combo"]) > 0:
		return false
	var m: Dictionary = AT[f["k"]]
	var ct := float(f["t"]) * float(f.get("sp", 1.0))
	if ct > Clips.peak(m["c"], m["l"]) * 0.62:
		return false
	f["st"] = "livre"
	f["buf"] = ""
	f["sta"] = minf(100.0, float(f["sta"]) + float(m["sta"]) * 0.7)
	(f["a"] as Athlete).layers = {}
	(f["a"] as Athlete).hip_offset = Vector3.ZERO
	_toca(f, "guarda", 0.12)
	var o: Dictionary = F[1 - i]
	# quem reagiu ao que não veio fica fora do tempo
	if o["st"] == "esquiva" or o["gd"]:
		f["contra"] = maxf(float(f["contra"]), 0.34)
		hud.pop("CAIU NA FINTA!" if i == 0 else "FINTA!", Hud.GOLD if i == 0 else Hud.CORAL, Vector2(hud.W * (0.62 if i == 0 else 0.38), hud.H * 0.36), 0.8)
	note("finta %d" % i)
	return true


## Começa um golpe. low: ao corpo (boxe). up: giro na cabeça (taekwondo). combo: emendado no anterior.
func _start(i: int, k: String, low := false, up := false, combo := 0) -> bool:
	var f: Dictionary = F[i]
	if (f["st"] != "livre" and combo == 0) or float(f["sta"]) < 4.0:
		return false
	var m: Dictionary = AT[k]
	f["st"] = "golpe"
	# A passada já iniciada pesa na entrada. Trocar de lado depois que o
	# golpe saiu cria um ângulo que o atacante não corrige por inteiro.
	var delta: Vector3 = F[1 - i]["pos"] - f["pos"]
	delta.y = 0.0
	var axis := delta.normalized()
	f["axis"] = axis
	f["entry"] = clampf((f["vel"] as Vector3).dot(axis), -1.2, 1.5)
	f["reach"] = float(m["reach"]) * float((f["a"] as Athlete).fitness()["reach"])
	f["k"] = k
	f.erase("jab_target")
	f["t"] = 0.0
	f["hit"] = false
	f["gd"] = false
	f["gdt"] = 0.0
	f["low"] = low and not tkd
	f["up"] = up and tkd and k == "x"
	f["buf"] = ""
	f["combo"] = combo
	if i == 0:
		# O braço já precisa estar saindo. Cada elo da combinação
		# ganha sua própria janela, sem consultar o próximo botão.
		f.erase("visto")
		_read_round()
		f["visible_at"] = reader.react(0.108 if combo == 0 else 0.092)
	var cost := float(m["sta"]) * (1.05 if not tkd else 1.5) * (0.7 if combo > 0 else 1.0) * (1.12 if str(f["plan"]) == "pressionar" else 1.0)
	var pressure := side_plan(i)
	cost *= 1.0 + 0.22 * pressure
	# taekwondo: girar sem fôlego derruba (gam-jeom)
	if tkd and k == "x" and float(f["sta"]) < cost * 0.6:
		f["cai"] = true
	f["sta"] = maxf(0.0, float(f["sta"]) - cost)
	var a: Athlete = f["a"]
	var sp := float(m["sp"]) * lerpf(0.8, 1.0, float(f["sta"]) / 100.0) * (1.15 if combo > 0 else 1.0) * (1.2 if tkd and float(f["contra"]) > 0.0 else 1.0)
	sp *= 1.0 + 0.10 * pressure
	report.tally("Golpes tentados", i)
	f["sp"] = sp
	a.play(m["c"], {"blend": 0.07, "loop": false, "speed": sp, "mirror": f.get("sul", false)})
	a.clip_loop = false
	Sfx.play("vento_passa", 0.25, 1.5)
	return true


func _player() -> void:
	var f: Dictionary = F[0]
	f["mv"] = Vector2(Ctl.dir.x, Ctl.dir.y)
	if Ctl.hit("l") and _finta(0):
		return
	if bx != null and Ctl.held("l") and Ctl.hit("r") and bx.pode_clinche(0):
		bx.clinche(0)
		return
	var low := Ctl.dir.y < -0.5
	if combo_epoch != Ctl.input_epoch or Ctl.hit("l"):
		f["buf"] = ""
		pending.key = ""
		combo_epoch = Ctl.input_epoch
	var want_gd: bool = Ctl.held("l") and f["st"] == "livre" and float(f["sta"]) > 6.0
	if want_gd and Ctl.hit("l") and float(f.get("parry_cd",0.0)) <= 0.0:
		f["parry"] = byd(0.21, 0.155, 0.12)
		f["parry_cd"] = 0.53
	f["gd"] = want_gd
	f["gl"] = want_gd and low and not tkd
	if want_gd and not tkd:
		# com a guarda levantada o direcional vertical escolhe a altura, não anda de lado
		f["mv"] = Vector2(Ctl.dir.x, 0.0)
	if not Ctl.flick.is_zero_approx():
		var slip := "recuo" if tkd or Ctl.flick.x < -0.55 else ("mergulho" if Ctl.flick.y < -0.5 else "pendulo")
		pending.put(slip, Ctl.flick, t)
	elif Ctl.hit("r"):
		var side := Ctl.intent_direction()
		pending.put("recuo" if tkd else ("mergulho" if side.y < -0.5 else ("pendulo" if side.y > 0.5 else "recuo")), side, t)
	else:
		for k: String in ["a", "b", "x", "y"]:
			if Ctl.hit(k):
				pending.put(k, Ctl.intent_direction(), t)
				break
	if not pending.active(t):
		return
	var action := pending.key
	var down := pending.direction.y < -0.5
	if not AT.has(action):
		f["buf"] = ""
		if f["st"] == "livre":
			_dodge(0, action)
			pending.key = ""
	elif f["st"] == "livre":
		_start(0, action, down, pending.direction.y > 0.5)
		pending.key = ""
	elif f["st"] == "golpe" and not tkd and int(f["combo"]) < 2 and (f["hit"] or float(f["t"]) * float(f["sp"]) > 0.13):
		f["buf"] = action
		f["buf_low"] = down
		pending.key = ""


## Esquiva. Boxe: recuo (sai de tudo, menos nas cordas), pêndulo (sai dos golpes retos), mergulho (sai dos golpes
## altos, menos do uper). Taekwondo: só o recuo.
func _dodge(i: int, kind := "recuo") -> void:
	var f: Dictionary = F[i]
	if f["st"] == "livre" and float(f["sta"]) > 6.0 and float(f.get("abal", 0.0)) <= 0.0:
		if i == 0:
			reader.saw(kind, "dodge")
		f["st"] = "esquiva"
		f["gd"] = false
		f["parry"] = 0.0
		f["t"] = 0.0
		f["esq"] = 0.36 * (1.3 if str(f["plan"]) == "contra" else 1.0)
		f["dk"] = kind
		f["sta"] = float(f["sta"]) - 5.0


static func _evades(dk: String, kind: String, low: bool, rope: int) -> bool:
	match dk:
		"recuo": return rope == 0
		"pendulo": return kind == "reto"
		"mergulho": return not low and kind != "uper"
	return false


## Luta tem ondas: os dois se estudam, um entra e troca, os dois saem e respiram. Sem isso era troca de golpes sem parar.
func _fase(i: int) -> String:
	var f: Dictionary = F[i]
	var ate := float(f.get("fase_t", 0.0))
	if t >= ate:
		var agora := str(f.get("fase", "sai"))
		var L := lv() if i == 1 else 0.6
		var cansado := 1.0 - float(f["sta"]) / 100.0
		var nova := "estuda" if agora == "sai" else ("troca" if agora == "estuda" else "sai")
		var dur := {"estuda": rng.randf_range(1.0, 2.6), "troca": rng.randf_range(1.0, 2.4), "sai": rng.randf_range(0.5, 1.2)}
		# quem pressiona estuda menos; no fim do round todo mundo aperta
		if str(f["plan"]) == "pressionar" or clock < 7.0:
			dur["estuda"] *= 0.55
			dur["troca"] *= 1.35
		f["fase"] = nova
		f["fase_t"] = t + float(dur[nova]) * lerpf(1.15, 0.85, L) * (1.0 + (0.7 * cansado if nova != "troca" else -0.35 * cansado))
	return str(f.get("fase", "estuda"))


func _read_round() -> void:
	var margin := float(pts[1] - pts[0]) / 3.0 if tkd else float(round_pts[1] - round_pts[0]) / 9.0
	reader.situation(margin, clock / RL, rnd == 3)


func _body_chance() -> float:
	return clampf(0.26 + 0.42 * reader.bias("high", "low", "guard"), 0.09, 0.70)


func _ai(dt: float) -> void:
	var f: Dictionary = F[1]
	var o: Dictionary = F[0]
	var L := lv()
	f["think"] = float(f["think"]) - dt
	f["gdt"] = maxf(0.0, float(f["gdt"]) - dt)
	var d := (f["pos"] as Vector3).distance_to(o["pos"])
	# reação ao golpe do jogador: guarda na altura certa ou esquiva do tipo certo, conforme o nível
	if o["st"] == "golpe" and not o["hit"] and not o.has("visto") and float(o["t"]) >= float(o.get("visible_at", 0.12)):
		if f["st"] == "livre":
			o["visto"] = 1
		if f["st"] == "livre" and float(f.get("abal", 0.0)) <= 0.6 and rng.randf() < (0.12 + 0.85 * L if not tkd else 0.20 + 0.90 * L):
			var m: Dictionary = AT[o["k"]]
			var known := reader.expects(str(m["kind"]), "attack")
			var reads := rng.randf() < lerpf(0.35 + 0.6 * L, reader.read(0.56 + 0.44 * known), 0.55)
			if bx != null and bx.quer_clinche():
				bx.clinche(1)
				return
			var retreat := (0.40 if bx == null else float(bx.E["sai"])) + 0.16 * (reader.trait_of("paciencia") - 0.5) - 0.13 * reader.urgency
			if tkd and (rng.randf() < retreat * (0.5 + 0.9 * float(dj.E["espera"])) and Vector2((f["pos"] as Vector3).x, (f["pos"] as Vector3).z).length() < lim - 1.0 if dj != null else false):
				# o chute demora a chegar: recua no instante do contato, não quando vê o ombro
				f["foge"] = maxf(0.0, Clips.peak(m["c"], m["l"]) / maxf(float(o.get("sp", 1.0)), 0.1) - float(o["t"]) - 0.16 + rng.randfn(0.0, lerpf(0.13, 0.03, L)))
			elif not tkd and rng.randf() < retreat:
				var dk := "recuo"
				if not tkd:
					if reads:
						dk = "pendulo" if str(m["kind"]) == "reto" else ("recuo" if str(m["kind"]) == "uper" or o["low"] else "mergulho")
						if dk == "recuo" and int(f["rope"]) > 0:
							dk = "pendulo"
					else:
						dk = ["recuo", "pendulo", "mergulho"][rng.randi() % 3]
				_dodge(1, dk)
			elif float(f["sta"]) > 10.0:
				f["gdt"] = 0.55 if not tkd else 1.0
				f["gl"] = not tkd and (bool(o["low"]) if reads else reader.rng.randf() < _low_guard())
	if f.has("foge"):
		f["foge"] = float(f["foge"]) - dt
		if float(f["foge"]) <= 0.0:
			f.erase("foge")
			_dodge(1, "recuo")
	if o["st"] != "golpe":
		o.erase("visto")
	f["gd"] = float(f["gdt"]) > 0.0 and f["st"] == "livre" and float(f["sta"]) > 6.0
	# combinação: emenda outro golpe depois de acertar
	if not tkd and f["st"] == "golpe" and f["hit"] and str(f["buf"]) == "" and int(f["combo"]) < 2 and int(f["landed"]) >= 0 and not f.has("pensou"):
		f["pensou"] = 1
		var e := bx.emenda()
		if not e.is_empty():
			f["buf"] = e[0]
			f["buf_low"] = e[1]
	if f["st"] != "golpe" or not f["hit"]:
		f.erase("pensou")
	# finta: recolhe o golpe se você já mordeu
	if f["st"] == "golpe" and f.has("finta") and float(f["t"]) > 0.07:
		f.erase("finta")
		_finta(1)
	# você errou no vazio: a abertura é agora
	if o["st"] == "golpe" and o["hit"] and (tkd or int(o["landed"]) < 0) and not o.has("puniu"):
		o["puniu"] = 1
		if rng.randf() < 0.05 + 0.85 * L:
			f["think"] = minf(float(f["think"]), reader.react(0.10))
	elif o["st"] != "golpe":
		o.erase("puniu")
	if float(f["think"]) > 0.0 or f["st"] != "livre":
		return
	_read_round()
	f["think"] = rng.randf_range(0.16, 0.52) * lerpf(2.0, 0.60, L) / (float(bx.E["ritmo"]) if bx != null else 1.2)
	if bx != null and bx.quer_clinche():
		bx.clinche(1)
		return
	if dj != null and dj.pensa(L):
		return
	var fase := _fase(1)
	if float(f["gdt"]) <= 0.0 and rng.randf() < (0.14 if not tkd else 0.30) and float(f["sta"]) > 30.0:
		f["gdt"] = 0.5 if not tkd else 0.8
		f["gl"] = not tkd and reader.rng.randf() < _low_guard()
	var want := 1.28 if tkd else 0.98
	want += 0.12 * (0.5 - reader.trait_of("agressivo")) - 0.11 * reader.urgency
	if tkd:
		# Fecha a distância do giro ou sai do alcance de quem insiste no soco.
		want -= 0.14 * reader.bias("x", "y", "move")
	if bx != null:
		want += float(bx.E["dist"])
	if str(f["plan"]) == "contra":
		want += 0.12
	if fase == "estuda":
		want += 0.34 if not tkd else 0.26
	elif fase == "sai":
		want += 0.62 if not tkd else 0.45
	var fp: Vector3 = f["pos"]
	if int(f["rope"]) > 0 or (tkd and Vector2(fp.x, fp.z).length() > lim - 0.9):
		# encurralado: gira para sair
		f["mv"] = Vector2(0.3 if not tkd else 0.9, (1.0 if int(t * 0.5) % 2 == 0 else -1.0) * (1.0 if not tkd else 0.5))
	elif d > want + 0.1:
		f["mv"] = Vector2(1, rng.randf_range(-0.4, 0.4))
	elif d < want - 0.22:
		f["mv"] = Vector2(-1, rng.randf_range(-0.6, 0.6))
	else:
		f["mv"] = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-1, 1))
		if bx != null and rng.randf() < float(bx.E["roda"]):
			f["mv"] = Vector2(0.0, 1.0 if int(t * 0.23) % 2 == 0 else -1.0)      # gira em volta, sempre um tempo para o mesmo lado
	# cansado: afasta e respira
	if float(f["sta"]) < 16.0 or float(f.get("abal", 0.0)) > 0.0:
		f["mv"] = Vector2(-1, rng.randf_range(-0.8, 0.8))
		return
	var eager := (0.28 + 0.85 * L) * (0.36 if tkd else 1.0) * (1.2 if str(f["plan"]) == "pressionar" else 1.0)
	if int(o["rope"]) > 0:
		eager *= 1.3
	if fase == "estuda":
		eager *= 0.24          # mede a distância com um jab solto
	elif fase == "sai":
		eager = 0.0
	else:
		eager *= 1.15
	if bx != null and fase == "troca" and float(f["contra"]) <= 0.0:
		eager *= 1.0 - 0.45 * float(bx.E["contra"]) * (0.0 if o["st"] == "golpe" and o["hit"] else 1.0)
	if float(f["contra"]) > 0.0 or bx != null and (float(o["abal"]) > 0.0 or o.has("puniu")):
		eager = 1.0
	if bx != null:
		if float(f["sta"]) > 18.0 and rng.randf() < eager:
			var e := bx.escolhe(d, fase == "estuda")
			if not e.is_empty() and _start(1, e[0], e[1]) and rng.randf() < float(bx.E["finta"]) * (0.4 + 0.6 * L) and float(f["contra"]) <= 0.0:
				f["finta"] = 1
		return
	if d < want + 0.22 and float(f["sta"]) > 18.0 and rng.randf() < eager:
		var r := rng.randf()
		var k := "a" if r < (0.42 if fase != "estuda" else 0.86) else ("b" if r < 0.72 else ("x" if r < 0.88 else "y"))
		_start(1, k, false, rng.randf() < 0.35 + 0.2 * L)


func _low_guard() -> float:
	return clampf(0.30 + 0.55 * reader.bias("low", "high", "target"), 0.08, 0.86)


func _step_f(i: int, dt: float) -> void:
	var f: Dictionary = F[i]
	var o: Dictionary = F[1 - i]
	var a: Athlete = f["a"]
	f["t"] = float(f["t"]) + dt
	f["contra"] = maxf(0.0, float(f["contra"]) - dt)
	var d3: Vector3 = (o["pos"] as Vector3) - (f["pos"] as Vector3)
	d3.y = 0
	var dist := d3.length()
	var u := d3.normalized()
	var side := Vector3(-u.z, 0, u.x)
	var pos: Vector3 = f["pos"]
	if f["st"] != "livre":
		f["vel"] = (f["vel"] as Vector3) * exp(-dt * 11.0)
	if f.has("empurrao"):
		# A reação começa no contato. O deslocamento do chute se distribui
		# pelos passos seguintes, perdendo velocidade em vez de saltar 30 cm.
		var recuo: Vector3 = f["empurrao"]
		var passo := recuo * (1.0 - exp(-dt * 16.0))
		pos += passo
		f["empurrao"] = recuo - passo
		if recuo.length_squared() < 1e-6:
			f.erase("empurrao")
	a.ik = {}
	match f["st"]:
		"livre":
			# a guarda cansa: não dá para viver atrás dela
			f["sta"] = clampf(float(f["sta"]) + dt * (-6.0 if f["gd"] else (10.0 if bx == null else 10.5 - 0.045 * float(f["corpo"]))), 0.0, 100.0)
			var mv: Vector2 = f["mv"]
			var sp := (1.35 if not tkd else 1.6) * (0.55 if f["gd"] else 1.0) * lerpf(0.75, 1.0, float(f["sta"]) / 100.0) * (bx.pernas(i) if bx != null else (dj.pernas(i) if dj != null else 1.0))
			f["vel"] = (f["vel"] as Vector3).lerp((u * mv.x * (1.0 if mv.x > 0 else 0.85) + side * mv.y * 0.7) * sp, 1.0 - exp(-dt * 9.0))
			pos += (f["vel"] as Vector3) * dt
			a.speed = 1.0 + (f["vel"] as Vector3).length() * 0.7
			if f["gd"]:
				if f["gl"]:
					var ch := a.to_local(a.bone_pos(2))
					a.ik = {"mao_e": {"pos": ch + Vector3(0.12, -0.06, 0.20), "w": 0.9}, "mao_d": {"pos": ch + Vector3(-0.12, -0.06, 0.20), "w": 0.9}}
				else:
					var hd := a.to_local(a.bone_pos(4))
					a.ik = {"mao_e": {"pos": hd + Vector3(0.09, 0.02, 0.17), "w": 0.9}, "mao_d": {"pos": hd + Vector3(-0.09, 0.02, 0.17), "w": 0.9}}
			a.layers = {}
			if bx != null and float(f["abal"]) > 0.0:
				bx.balanca(a, f)
		"esquiva":
			f["esq"] = float(f["esq"]) - dt
			var w := sin(clampf(float(f["t"]) / 0.40, 0, 1) * PI)
			match str(f["dk"]):
				"pendulo":
					a.layers = {1: Vector3(6.0 * w, 0, 30.0 * w), 2: Vector3(4.0 * w, 0, 16.0 * w)}
					pos += side * dt * 0.9
				"mergulho":
					a.layers = {1: Vector3(34.0 * w, 0, 0), 2: Vector3(22.0 * w, 0, 0)}
					a.hip_offset = Vector3(0, -0.22 * w, 0)
				_:
					a.layers = {1: Vector3(-20.0 * w, 0, 14.0 * w), 2: Vector3(-12.0 * w, 0, 8.0 * w)}
					pos -= u * dt * (0.8 if int(f["rope"]) == 0 else 0.1) * (1.6 if tkd else 1.0)
			if float(f["t"]) > 0.40:
				f["st"] = "livre"
				a.layers = {}
				a.hip_offset = Vector3.ZERO
		"golpe":
			var m: Dictionary = AT[f["k"]]
			var pk := Clips.peak(m["c"], m["l"])
			# tempo do clipe contado aqui: nos testes sem tela a animação não anda
			var ct := float(f["t"]) * float(f.get("sp", 1.0))
			var w := clampf(1.0 - absf(ct - pk) / 0.16, 0, 1)
			var op: Athlete = o["a"]
			var high := _high(f, m)
			var tgt := op.bone_pos(4) + Vector3(0, 0.08, 0) if high else op.bone_pos(2)
			tgt -= u * (0.13 if str(m["l"]).begins_with("mao") else 0.18)
			if tkd and dist < float(f.get("reach", m["reach"])) + 0.25 and str(m["l"]).begins_with("mao"):
				a.ik = {m["l"]: {"pos": a.to_local(tgt), "w": smoothstep(0, 1, w)}}
			# o soco sai do quadril: o tronco gira para o lado do braço que bate e volta (só a pose)
			var tw := 0.0
			if str(m["l"]).begins_with("mao"):
				tw = {"reto": 22.0 if str(m["l"]) == "mao_d" else -10.0, "gancho": -28.0, "uper": -12.0}.get(str(m.get("kind", "reto")), 0.0) * smoothstep(0.0, 1.0, w) * (-1.0 if f.get("sul", false) else 1.0)
			a.layers = {1: Vector3(0, tw * 0.45, 0), 2: Vector3(0, tw * 0.55, 0), 4: Vector3(0, -tw * 0.4, 0)}
			if f["low"]:
				a.layers[1] = Vector3(14.0 * w, tw * 0.45, 0)
				a.hip_offset = Vector3(0, -0.10 * w, 0)
			if ct < pk and dist > 0.85:
				var axis: Vector3 = f.get("axis", u)
				var step := (0.90 + 0.20 * float(f.get("entry", 0.0))) * dt
				pos += axis.lerp(u, 0.30) * minf(step, dist - 0.85)
			if not f["hit"] and ct >= pk - 0.03:
				f["hit"] = true
				f["landed"] = 0
				f["pos"] = pos
				_impact(i, m, pos.distance_to(o["pos"]))
			if f["st"] == "golpe":
				# combinação: o próximo golpe sai antes de o braço voltar
				if str(f["buf"]) != "" and f["hit"] and ct >= float(m["end"]) * 0.80 and float(f["sta"]) > 8.0:
					a.layers = {}
					a.hip_offset = Vector3.ZERO
					var nk := str(f["buf"])
					var nl: bool = f["buf_low"]
					_start(i, nk, nl, false, int(f["combo"]) + 1)
					if i == 0:
						combo_n = int(f["combo"])
						combo_show = 0.9
				elif ct >= float(m["end"]):
					f["st"] = "livre"
					f["combo"] = 0
					a.layers = {}
					a.hip_offset = Vector3.ZERO
					_toca(f, "guarda", 0.16)
					if f.has("cai"):
						f.erase("cai")
						_fall(i)
		"dor":
			pos -= u * dt * 0.7 * maxf(0.0, 1.0 - float(f["t"]) * 3.0)
			var dl := 0.30 if not tkd else 0.42
			# reação ao golpe: estalo rápido (60 ms) e volta mais devagar; no rosto a cabeça vira e vai para trás,
			# no corpo o tronco dobra e o quadril cede
			var rt := float(f["t"])
			var rw := smoothstep(0.0, 0.06, rt) * (1.0 - smoothstep(0.10, dl, rt)) * float(f.get("dor_k", 1.0))
			var sd := float(f.get("dor_sd", 0.35))
			if bool(f.get("dor_hi", true)):
				a.layers = {1: Vector3(-8.0 * rw, 6.0 * sd * rw, 4.0 * sd * rw), 2: Vector3(-10.0 * rw, 8.0 * sd * rw, 0), 3: Vector3(-14.0 * rw, 16.0 * sd * rw, 6.0 * sd * rw), 4: Vector3(-16.0 * rw, 20.0 * sd * rw, 0)}
				a.hip_offset = Vector3(0, -0.02 * rw, 0)
			else:
				a.layers = {1: Vector3(20.0 * rw, 0, 6.0 * sd * rw), 2: Vector3(16.0 * rw, 0, 0), 4: Vector3(-10.0 * rw, 0, 0)}
				a.hip_offset = Vector3(0, -0.07 * rw, 0)
			if float(f["t"]) > dl:
				f["st"] = "livre"
				a.layers = {}
				a.hip_offset = Vector3.ZERO
				_toca(f, "guarda", 0.15)
		"caido":
			if float(f["t"]) > 1.0 and st == "luta":
				f["st"] = "livre"
				_toca(f, "guarda", 0.3)
	if f["st"] == "canto":
		return
	if tkd:
		var p2 := Vector2(pos.x, pos.z)
		if p2.length() > lim and st == "luta" and f["st"] != "caido":
			f["pos"] = pos
			_gam_jeom(i, "Saiu da área")
			return
		p2 = p2.limit_length(lim + 0.3)
		pos.x = p2.x
		pos.z = p2.y
		f["rope"] = 1 if p2.length() > lim - 0.6 else 0
	else:
		pos.x = clampf(pos.x, -lim, lim)
		pos.z = clampf(pos.z, -lim, lim)
		# nas cordas ou no canto, com o rival na frente
		var rp := (1 if absf(pos.x) > lim - 0.3 else 0) + (1 if absf(pos.z) > lim - 0.3 else 0)
		var was := int(f["rope"])
		f["rope"] = rp if dist < 1.6 and u.dot(Vector3(pos.x, 0, pos.z).normalized()) < -0.2 else 0
		if int(f["rope"]) > 0 and was == 0 and st == "luta":
			hud.pop("NAS CORDAS!" if int(f["rope"]) == 1 else "NO CANTO!", Hud.CORAL if i == 0 else Hud.GOLD, Vector2(hud.W * (0.3 if i == 0 else 0.7), hud.H * 0.42), 1.0)
			note("cordas %d" % i)
	f["pos"] = pos


func _high(f: Dictionary, m: Dictionary) -> bool:
	if tkd:
		return bool(m["high"]) or bool(f["up"])
	return not f["low"]


func _sep() -> void:
	var d: Vector3 = (F[1]["pos"] as Vector3) - (F[0]["pos"] as Vector3)
	var m := 0.72 if not tkd else 0.8
	if d.length() < m:
		var u := d.normalized() if d.length_squared() > 0.000001 else Vector3.RIGHT
		var half_span := u * (0.5 * m)
		var center: Vector3 = F[0]["pos"] + d * 0.5
		# Contra as cordas quem está dentro recua a distância que o
		# encurralado não pode ceder. No taekwondo a saída é uma infração.
		if not tkd:
			center.x = clampf(center.x, -lim + absf(half_span.x), lim - absf(half_span.x))
			center.z = clampf(center.z, -lim + absf(half_span.z), lim - absf(half_span.z))
		F[0]["pos"] = center - half_span
		F[1]["pos"] = center + half_span
		var closing := (F[0]["vel"] as Vector3).dot(u) - (F[1]["vel"] as Vector3).dot(u)
		if closing > 0.0:
			F[0]["vel"] -= u * (0.5 * closing)
			F[1]["vel"] += u * (0.5 * closing)


## Superfície de contato medida no rosto de cada oponente. A esquiva
## bem-sucedida deixa o golpe seguir a trajetória original do clipe.
static func _target(a: Athlete, high: bool, kind: String, block: bool) -> Vector3:
	var marks: Dictionary = a.body["L"]
	var scale := a.height() / 1.75
	var at := a.bone_xf(Athlete.Bn.CABECA if high else Athlete.Bn.PEITO)
	var p := Vector3(0, -0.053, float(marks["chest"])) * scale
	if high:
		p = (marks["mouth"] as Vector3) - (marks["head"] as Vector3)
		p.y += (0.028 if kind == "reto" else -0.018) * scale
		p.z += 0.022 * scale
		if kind == "gancho":
			p.x -= 0.057 * scale
			p.z -= 0.025 * scale
	if block:
		p.z += 0.125 * scale
	return at * p


func _after_pose(_dt: float) -> void:
	if tkd or st != "luta" or F.size() != 2:
		return
	for i in 2:
		var f: Dictionary = F[i]
		if f["st"] != "golpe":
			continue
		var o: Dictionary = F[1 - i]
		var m: Dictionary = AT[f["k"]]
		var dt := float(f["t"]) * float(f.get("sp", 1.0)) - Clips.peak(m["c"], m["l"])
		var weight := 1.0 - smoothstep(0.021, 0.17, absf(dt))
		if weight <= 0.0:
			continue
		var jab: bool = m["c"] == "jab_e"
		var missed: bool = f["hit"] and int(f["landed"]) < 0
		if not f["hit"] and o["st"] == "esquiva" and float(o["esq"]) > 0.0:
			missed = _evades(o["dk"], m["kind"], f["low"], int(o["rope"]))
		var a: Athlete = f["a"]
		var b: Athlete = o["a"]
		var distance := a.position.distance_to(b.position)
		var reach := float(f.get("reach", m["reach"]))
		if jab:
			# A luva começa a se alinhar na aproximação, ainda no ar.
			# Na distância de contato o alinhamento já é integral.
			# A extensão continua limitada pelos ossos em hand_contact.
			weight *= 1.0 - smoothstep(reach + 0.05, reach + 0.19, distance)
			if weight <= 0.0 or (missed and not f.has("jab_target")):
				continue
		elif missed or distance > reach + 0.05:
			continue
		var left := (str(m["l"]) == "mao_e") != bool(f.get("sul", false))
		var forward := (b.position - a.position).normalized()
		var outside := Vector3.UP.cross(forward) * (1.0 if left else -1.0)
		var block: bool = int(f["landed"]) == 0 if f["hit"] else o["gd"] and bool(o["gl"]) == bool(f["low"])
		var target: Vector3
		if missed:
			# Na esquiva a luva segue a linha já iniciada, sem perseguir
			# a cabeça. O clipe retoma a extensão e a volta à guarda.
			target = f["jab_target"]
			var release := smoothstep(0.0, 0.104, dt - float(f["jab_phase"]))
			weight = minf(weight, float(f["jab_weight"]) * (1.0 - release))
		else:
			target = _target(b, not f["low"], m["kind"], block)
			if jab:
				f["jab_target"] = target
				f["jab_phase"] = dt
				f["jab_weight"] = weight
		var elbow := Vector3.DOWN + outside * (1.7 if m["kind"] == "gancho" else 0.52)
		var palm := -outside + Vector3.DOWN * (1.3 if m["kind"] == "reto" else 0.12)
		a.hand_contact(0 if left else 1, target, elbow, palm, weight, true)


func _impact(i: int, m: Dictionary, dist: float) -> void:
	var f: Dictionary = F[i]
	var o: Dictionary = F[1 - i]
	if bx != null and bool(f.get("sul", false)) != bool(o.get("sul", false)) and str(m["kind"]) == "reto":
		# base trocada: as mãos da frente se atrapalham e o direto passa por dentro
		m = m.duplicate()
		m["dmg"] = float(m["dmg"]) * (0.86 if str(m["c"]) == "jab_e" else 1.10)
	# Só agora a escolha se revelou, mesmo se o golpe passou no vazio.
	if i == 0:
		reader.saw(str(m["kind"]), "attack")
		reader.saw(str(f["k"]), "move")
		reader.saw("high" if _high(f, m) else "low", "target")
	elif tkd:
		if o["st"] != "esquiva":
			reader.saw("fica", "dodge")
	else:
		reader.saw(("low" if o["gl"] else "high") if o["gd"] else "open", "guard")
	f["landed"] = -1
	var axis: Vector3 = (o["pos"] as Vector3) - (f["pos"] as Vector3)
	axis.y = 0.0
	axis = axis.normalized()
	var facing := (f.get("axis", axis) as Vector3).dot(axis)
	var arc := 0.73 if str(m["kind"]) in ["gancho", "giro"] else 0.89
	if dist > float(f.get("reach", m["reach"])) * (bx.alcance(i) if bx != null else 1.0) or facing < arc or o["st"] in ["queda", "caido"]:
		f["buf"] = ""
		return
	var low: bool = f["low"]
	var high := _high(f, m)
	# a força do golpe é do corpo de quem bate: a dificuldade não mexe nela
	var pw := (bx.poder(i) if bx != null else 1.12) * lerpf(0.55, 1.0, float(f["sta"]) / 100.0)
	var closing := float(f.get("entry", 0.0)) - (o["vel"] as Vector3).dot(axis)
	pw *= clampf(1.0 + closing * 0.06, 0.88, 1.12) * lerpf(0.7, 1.0, smoothstep(arc, 1.0, facing))
	pw *= float((f["a"] as Athlete).fitness()["power"])
	if o["st"] == "esquiva" and float(o["esq"]) > 0.0:
		# taekwondo: recuar reto sai do chute frontal, mas o giro alcança quem não abriu distância
		if tkd and (str(m["kind"]) != "giro" or dist > 1.28) or not tkd and _evades(o["dk"], m["kind"], low, int(o["rope"])):
			# o recuo simples sai do golpe mas fica longe demais para o contragolpe do boxe
			o["contra"] = 0.75 if tkd or str(o["dk"]) != "recuo" else 0.0
			o["think"] = minf(float(o["think"]), 0.10)
			if i == 1:
				hud.pop("ESQUIVOU!", Hud.TEAL)
				Ctl.rumble(0.18, 0.0, 0.055)
			f["buf"] = ""
			note("esquiva %d %s" % [1 - i, o["dk"]])
			return
		if i == 1:
			hud.pop("ESQUIVA ERRADA", Hud.CORAL)
		pw *= 1.2
	var oa: Athlete = o["a"]
	var hp := oa.bone_pos(4 if high else 2)
	var counter := float(f["contra"]) > 0.0
	if counter:
		pw *= 2.0 if str(f["plan"]) == "contra" else 1.6
		if i == 0:
			hud.pop("CONTRAGOLPE!" if not tkd else "CONTRA-ATAQUE!", Hud.GOLD)
		f["contra"] = 0.0
	if str(f["plan"]) == "pressionar":
		pw *= 1.15
	pw *= 1.0 + 0.08 * int(f["combo"])
	if int(o["rope"]) > 0 and not tkd:
		pw *= 1.25 if int(o["rope"]) == 1 else 1.4
	# a guarda só defende a altura em que está; o contra-ataque do taekwondo pega o rival aberto
	var blocked: bool = o["gd"] and ((bool(o["gl"]) == low) if not tkd else not counter)
	if blocked and float(o.get("parry",0.0)) > 0.0 and not counter:
		# Bloqueio no instante do contato abre uma janela curta de resposta.
		o["parry"] = 0.0
		o["contra"] = 0.39
		f["buf"] = ""
		f["sta"] = maxf(0.0, float(f["sta"]) - 4.5)
		pw *= 0.04
		hud.pop("DEFESA PRECISA", Hud.TEAL)
		Ctl.rumble(0.28,0.15,0.09)
	elif blocked:
		pw *= 0.2
		o["sta"] = maxf(0.0, float(o["sta"]) - 4.0 - float(m["dmg"]) * 0.5)
	# Distingue a luva que encontra a defesa (0) do golpe no ar (-1).
	if blocked and not tkd:
		f["landed"] = 0
	var full := not blocked
	# taekwondo: o colete eletrônico só marca chute com força; sem fôlego o chute não registra
	if tkd and full and float(f["sta"]) < 12.0 and str(m["l"]).begins_with("pe"):
		full = false
		if i == 0:
			hud.pop("SEM FORÇA: NÃO MARCOU", Hud.CORAL)
	if full:
		report.tally("Golpes efetivos", i)
		if counter:
			report.tally("Contragolpes efetivos", i)
	elif blocked:
		report.tally("Golpes defendidos", 1 - i)
	Sfx.play("soco", 0.9 if full else 0.4, rng.randf_range(0.9, 1.15) * (0.85 if float(m["dmg"]) > 8 else 1.0))
	Fx.at(fx, hp if tkd else _target(oa, high, m["kind"], blocked))
	# Transfere impulso na linha do contato. Guarda e base firme amortecem.
	var drive := clampf(pw, 0.25, 1.4) / float(oa.fitness()["balance"])
	var push := (0.013 + 0.005 * float(m["dmg"])) * drive
	if tkd:
		push = clampf(0.30 * drive, 0.10, 0.39) * (1.0 if str(m["l"]).begins_with("pe") else 0.3)
	o["empurrao"] = (o.get("empurrao", Vector3.ZERO) as Vector3) + axis * push
	if full:
		Ctl.rumble(0.32 if i == 0 else 0.10, (0.16 if i == 0 else 0.38) * drive, 0.085)
	if tkd:
		if full:
			var g := int(m["pts"]) + (1 if f["up"] else 0)
			_tkd_pts(i, g)
			tech[i][0 if str(m["kind"]) == "giro" else (1 if high else 2)] += g
			tech[i][3] += 1
			hud.pop("+%d" % g, RED.lightened(0.3) if i == 0 else Color("#6aa0ff"), Vector2(hud.W * (0.4 if i == 0 else 0.6), hud.H * 0.3), 1.6)
			cheer(0.25 + 0.15 * g)
			PropsLutas.ref_sign(ref_st, "alto_e" if i == 0 else "alto_d", 0.8)
			note("tkd %d +%d%s" % [i, g, " contra" if counter else ""])
	else:
		# luta olímpica se decide nos pontos: a queda vem do golpe limpo em cima de quem já está balançado
		var dm := float(m["dmg"]) * pw * 0.64
		if low:
			# golpe ao corpo: tira fôlego mais do que vida
			o["sta"] = maxf(0.0, float(o["sta"]) - dm * 1.5)
			o["hp"] = float(o["hp"]) - dm * 0.4
		else:
			o["hp"] = float(o["hp"]) - dm
		if full and bx != null and bx.entrou(i, dm, low, counter or str(f["k"]) != "a"):
			o["hp"] = minf(float(o["hp"]), 0.0)
		if full:
			round_pts[i] += 1.0 + float(m["dmg"]) * 0.1
			pts[i] += 1
			f["landed"] = 1
			note("soco %d %s%s%s x%d" % [i, m["n"], " corpo" if low else "", " contra" if counter else "", int(f["combo"])])
		if full and pw > 1.0:
			cheer(clampf(0.3 + dm * 0.04, 0.2, 0.9))
	cam.shake = maxf(cam.shake, 0.12 * pw * (1.0 if full else 0.3))
	if draw_anim:
		# o corpo de quem leva cede na direção do golpe; no gancho e no cruzado a cabeça também gira
		var side := 1.0 if str(m["l"]).ends_with("_e") else -1.0
		var turn := side * (0.9 if str(m.get("kind", "")) in ["gancho", "giro"] else 0.25)
		var direction := oa.global_position - (F[i]["a"] as Athlete).global_position
		var force := clampf(float(m["dmg"]) * pw / 8.0, 0.25, 1.5) * (1.0 if full else 0.35)
		oa.shove(direction, force, 1.0 if high else 0.35, turn)
		if ropes != null:
			ropes.impact(oa, direction.normalized() * force * 3.75, high)
	# no taekwondo quem acerta primeiro corta o chute que o outro ainda não soltou
	if full and o["st"] != "golpe" or full and float(m["dmg"]) * pw > 6.5 or full and tkd and not o["hit"]:
		o["st"] = "dor"
		o["t"] = 0.0
		o["buf"] = ""
		oa.layers = {}
		oa.hip_offset = Vector3.ZERO
		# a guarda não cai: a cabeça e o tronco recuam com o golpe (ver "dor" em _fighter) e voltam
		_toca(o, "guarda", 0.08)
		o["dor_hi"] = high
		o["dor_sd"] = (1.0 if str(m["l"]).ends_with("_e") else -1.0) * (1.0 if str(m.get("kind", "")) in ["gancho", "giro"] else 0.35)
		o["dor_k"] = clampf(float(m["dmg"]) * pw / 8.0, 0.5, 1.4)
	if not tkd and float(o["hp"]) <= 0.0:
		_down(1 - i)
	elif tkd and st == "luta" and absi(pts[0] - pts[1]) >= 12:
		note("diferença de 12")
		_end_round()


func _tkd_pts(i: int, g: int) -> void:
	pts[i] += g
	round_pts[i] += g
	_board()


## Taekwondo: punição. Vale um ponto para o outro; cinco no round perdem o round.
func _gam_jeom(i: int, why: String) -> void:
	if st != "luta":
		return
	gj[i] += 1
	_tkd_pts(1 - i, 1)
	note("gam-jeom %d %s" % [i, why])
	hud.say("GAM-JEOM", "%s · %s" % [why, name_of(P() if i == 0 else foe_p())], Hud.CORAL if i == 0 else Hud.TEAL, 1.3)
	Sfx.play("apito", 0.5)
	PropsLutas.ref_sign(ref_st, "baixo_e" if i == 0 else "baixo_d", 1.2)
	st = "kalyeo"
	st_t = 0.0
	for k in 2:
		F[k]["mv"] = Vector2.ZERO
		F[k]["vel"] = Vector3.ZERO
		F[k]["gd"] = false
	if gj[i] >= 5:
		_end_round(1 - i)
	elif absi(pts[0] - pts[1]) >= 12:
		_end_round()


## Taekwondo: caiu no tapete (girou sem fôlego).
func _fall(i: int) -> void:
	if st != "luta":
		return
	var f: Dictionary = F[i]
	(f["a"] as Athlete).play("queda", {"blend": 0.1, "loop": false, "speed": 1.6, "to": 0.9})
	Sfx.play("queda", 0.7)
	_gam_jeom(i, "Caiu")
	f["st"] = "caido"
	f["t"] = 0.0


func _down(i: int) -> void:
	var o: Dictionary = F[i]
	o["st"] = "queda"
	o["abal"] = 0.0
	o["kd"] = int(o["kd"]) + 1
	o["kdr"] = int(o["kdr"]) + 1
	var a: Athlete = o["a"]
	a.layers = {}
	a.ik = {}
	a.hip_offset = Vector3.ZERO
	a.play("queda", {"blend": 0.1, "loop": false, "speed": 1.25, "awake": 0.25})
	a.clip_loop = false
	Sfx.play("queda", 1.0)
	cheer(1.0)
	st = "contagem"
	st_t = 0.0
	count = 0.0
	rise = 0.0
	slow = 0.45
	round_pts[1 - i] += 8.0
	var w: Dictionary = F[1 - i]
	w["st"] = "livre"
	w["buf"] = ""
	w["combo"] = 0
	(w["a"] as Athlete).ik = {}
	(w["a"] as Athlete).layers = {}
	(w["a"] as Athlete).hip_offset = Vector3.ZERO
	_toca(w, "guarda", 0.2)
	hud.say("QUEDA!", name_of(P() if i == 0 else foe_p()), Hud.CORAL, 1.6)
	note("queda %d" % i)


func _counting(dt: float) -> void:
	if st_t > 0.5:
		slow = 1.0
	var i := 0 if F[0]["st"] == "queda" else 1
	var o: Dictionary = F[i]
	if draw_anim and (o["a"] as Athlete).fallen() and rise > 0.45:
		(o["a"] as Athlete).rise(2.0)        # começa a se levantar quando a contagem vai bem
	if st_t > 1.2:
		var c0 := int(count)
		count += dt * 1.25
		if int(count) != c0:
			Sfx.play("bipe", 0.3)
			PropsLutas.ref_sign(ref_st, "conta", 0.95)
		if i == 0:
			rise = maxf(0.0, rise - dt * 0.12)
			if Ctl.hit("a"):
				rise += 0.085 / (0.7 + 0.45 * float(o["kd"]))
		else:
			rise += dt * lerpf(0.10, 0.24, lv()) / (0.55 + 0.35 * float(o["kd"]))
	# três quedas no mesmo round (ou quatro na luta) encerram
	var out: bool = int(o["kdr"]) >= 3 or int(o["kd"]) >= 4
	if rise >= 1.0 and count < 10.0 and not out:
		o["hp"] = 58.0
		o["sta"] = 70.0
		o["st"] = "livre"
		_toca(o, "guarda", 0.35)
		st = "luta"
		hud.pop("LEVANTOU!", Hud.WHITE)
		PropsLutas.ref_sign(ref_st, "frente", 0.8)
	elif count >= 10.0 or (out and st_t > 1.6):
		st = "fim"
		Sfx.play("sino", 1.0)
		PropsLutas.ref_sign(ref_st, "cruz", 2.0)
		_win_pose(1 - i)
		over(i == 1, ("Nocaute no round %d" if count >= 10.0 else "Árbitro encerra no round %d (RSC)") % rnd)


func _win_pose(i: int) -> void:
	var a: Athlete = F[i]["a"]
	a.ik = {}
	a.layers = {}
	a.hip_offset = Vector3.ZERO
	F[i]["st"] = "festa"
	a.play("parado", {"blend": 0.3})
	a.celebrate(1, 2, 0.8)


## Desempate do round no taekwondo: giros, cabeça, colete, menos gam-jeom, mais acertos, mais fôlego.
func _tkd_round_winner() -> Array:
	if pts[0] != pts[1]:
		return [0 if pts[0] > pts[1] else 1, ""]
	var names := ["mais pontos de giro", "mais pontos na cabeça", "mais pontos no colete"]
	for k in 3:
		if tech[0][k] != tech[1][k]:
			return [0 if tech[0][k] > tech[1][k] else 1, names[k]]
	if gj[0] != gj[1]:
		return [0 if gj[0] < gj[1] else 1, "menos gam-jeom"]
	if tech[0][3] != tech[1][3]:
		return [0 if tech[0][3] > tech[1][3] else 1, "mais acertos registrados"]
	return [0 if float(F[0]["sta"]) > float(F[1]["sta"]) else 1, "decisão dos juízes"]


func _end_round(forced := -1) -> void:
	Sfx.play("sino" if not tkd else "buzina", 0.8)
	for i in 2:
		var f: Dictionary = F[i]
		if f["st"] != "caido":
			f["st"] = "livre"
			(f["a"] as Athlete).play("parado", {"blend": 0.4})
		f["gd"] = false
		f["buf"] = ""
		f["combo"] = 0
		f["mv"] = Vector2.ZERO
		f["vel"] = Vector3.ZERO
		(f["a"] as Athlete).layers = {}
		(f["a"] as Athlete).ik = {}
		(f["a"] as Athlete).hip_offset = Vector3.ZERO
	st = "pausa"
	st_t = 0.0
	if tkd:
		var rwn: Array = _tkd_round_winner()
		var w: int = rwn[0] if forced < 0 else forced
		var why: String = str(rwn[1]) if forced < 0 else "cinco gam-jeom"
		rw[w] += 1
		note("round %d para %d (%d a %d) %s" % [rnd, w, pts[0], pts[1], why])
		var txt := "%d a %d%s" % [pts[0], pts[1], "" if why == "" else " · " + why]
		_board()
		if soma and rnd < 3 and forced < 0:
			hud.say("FIM DO ROUND %d" % rnd, "%d a %d · os pontos seguem para o próximo" % [pts[0], pts[1]], Hud.GOLD if w == 0 else Hud.CORAL, 2.0)
			return
		if rw[w] >= 2 or soma:
			st = "fim"
			_win_pose(w)
			PropsLutas.ref_sign(ref_st, "alto_e" if w == 0 else "alto_d", 2.5)
			over(w == 0, "%d a %d" % [pts[0], pts[1]] if soma else "%d rounds a %d" % [rw[0], rw[1]])
			return
		hud.say("ROUND %d PARA %s" % [rnd, name_of(P() if w == 0 else foe_p()).to_upper()], txt, Hud.GOLD if w == 0 else Hud.CORAL, 2.0)
		PropsLutas.ref_sign(ref_st, "alto_e" if w == 0 else "alto_d", 1.6)
		return
	# boxe: cinco juízes, cada um com o seu cartão
	last_cards = []
	var fav := [0, 0]
	for j in 5:
		var df: float = round_pts[0] - round_pts[1] + rng.randfn(0.0, 3.2)
		var w := 0 if df >= 0.0 else 1
		var lose := 9 if absf(df) < 14.0 else 8
		judges[j][w] += 10
		judges[j][1 - w] += lose
		last_cards.append([10 if w == 0 else lose, 10 if w == 1 else lose])
		fav[w] += 1
	cards = [0, 0]
	for j in 5:
		if judges[j][0] != judges[j][1]:
			cards[0 if judges[j][0] > judges[j][1] else 1] += 1
		else:
			# cartão empatado: o juiz aponta quem venceu o último round no cartão dele
			cards[0 if last_cards[j][0] > last_cards[j][1] else 1] += 1
	note("round %d juízes %d a %d (%.1f x %.1f)" % [rnd, fav[0], fav[1], round_pts[0], round_pts[1]])
	_board()
	if rnd >= 3:
		st = "fim"
		var win: bool = cards[0] > cards[1]
		var top: int = maxi(cards[0], cards[1])
		var kind := "unânime" if top == 5 else ("por maioria" if top == 4 else "dividida")
		_win_pose(0 if win else 1)
		PropsLutas.ref_sign(ref_st, "alto_e" if win else "alto_d", 2.5)
		over(win, "Decisão %s, %d juízes a %d" % [kind, cards[0], cards[1]])
		return
	var rw_i := 0 if fav[0] > fav[1] else 1
	var tens := 0
	for c: Array in last_cards:
		if c[rw_i] == 10 and c[1 - rw_i] == 8:
			tens += 1
	hud.say("FIM DO ROUND %d" % rnd, "%d dos 5 juízes para %s%s" % [fav[rw_i], name_of(P() if rw_i == 0 else foe_p()), " (10 a 8 em %d)" % tens if tens > 0 else ""], Hud.GOLD if rw_i == 0 else Hud.CORAL, 2.2)


func _marca(i: int) -> Vector3:
	return Vector3(-0.9 if i == 0 else 0.9, FY, 0)


## Percurso fora do tempo de luta, sem usar a IA de combate. A defesa
## volta só quando ambos chegam e estão virados para a marca oposta.
func _retorno(dt: float, canto: bool) -> bool:
	var prontos := true
	for i in 2:
		var f: Dictionary = F[i]
		var a: Athlete = f["a"]
		var p: Vector3 = f["pos"]
		if f["st"] == "caido":
			a.ergue(1.0)
			f["st"] = "levanta"
			f["levanta_ate"] = st_t + 1.0
		if f["st"] == "levanta" and st_t < float(f["levanta_ate"]):
			prontos = false
			continue
		if f["st"] != "retorno":
			f["st"] = "retorno"
			f["vel"] = Vector3.ZERO
			f.erase("empurrao")
			a.layers = {}
			a.ik = {}
			a.hip_offset = Vector3.ZERO
			if f.has("pernas"):
				(f["pernas"] as Pernas).solta()
				f["pw"] = 0.0
		var alvo := _corner(i) if canto else _marca(i)
		var d := alvo - p
		var dist := d.length()
		var want := d.normalized() * minf(2.55, minf(5.0 * dist, sqrt(10.0 * dist)))
		# Quem mudou de lado no combate contorna o outro ao voltar.
		var rival := (F[1 - i]["pos"] as Vector3) - p
		if rival.length() < 1.3 and rival.dot(d) > 0.0 and dist > 0.32:
			var lado := Vector3(-rival.z, 0, rival.x).normalized()
			want = (want + lado * (1.3 - rival.length()) * 3.8).limit_length(2.55)
		var v := (f["vel"] as Vector3).move_toward(want, 7.0 * dt)
		var frente := -alvo if dist < 0.42 else d
		var antes := a.rotation.y
		a.rotation.y = rotate_toward(antes, atan2(frente.x, frente.z), 5.6 * dt)
		var giro := wrapf(a.rotation.y - antes, -PI, PI)
		if dist < 0.025 and v.length() < 0.15:
			v = Vector3.ZERO
		else:
			prontos = false
		if absf(giro) > 0.001:
			prontos = false
		f["vel"] = v
		f["pos"] = p + v * dt
		a.drive(v, want, giro / maxf(dt, 0.001))
	_sep()
	return prontos


## Intervalo do boxe: cada um senta no seu canto e o jogador escolhe a instrução do técnico.
func _go_corner() -> void:
	if st != "pausa":
		return
	st = "canto"
	st_t = 0.0
	for i in 2:
		var f: Dictionary = F[i]
		f["st"] = "canto"
		f["plan"] = ""
		var a: Athlete = f["a"]
		a.play("sentado", {"blend": 0.5})
		(stools[i] as Node3D).visible = true
	F[1]["plan"] = _corner_plan(F[1])


func _corner_plan(f: Dictionary) -> String:
	if float(f["hp"]) < 45.0 or float(f["sta"]) < 35.0:
		return "recuperar"
	reader.situation(float(cards[1] - cards[0]) / 3.0, 0.0, rnd >= 2)
	var predictable := absf(reader.bias("high", "low", "target"))
	return reader.choose({
		"recuperar": (1.0 - float(f["sta"]) / 100.0) * (0.85 - 0.25 * reader.trait_of("folego")),
		"pressionar": 0.48 * reader.trait_of("agressivo"),
		"contra": 0.38 * reader.trait_of("paciencia") + 0.40 * predictable,
	}, {"pressionar": 1.0})


func _interval() -> void:
	var f: Dictionary = F[0]
	if str(f["plan"]) == "" and st_t > 0.3:
		if Ctl.dir.x < -0.6:
			f["plan"] = "recuperar"
		elif Ctl.dir.y > 0.6:
			f["plan"] = "pressionar"
		elif Ctl.dir.x > 0.6:
			f["plan"] = "contra"
		if str(f["plan"]) != "":
			Sfx.play("ok", 0.6)
			note("corner " + str(f["plan"]))
			st_t = maxf(st_t, 3.6)
	if st_t > 5.0:
		if str(f["plan"]) == "":
			f["plan"] = "recuperar"
		st = "volta"
		st_t = 0.0
		for f2: Dictionary in F:
			(f2["a"] as Athlete).play("parado", {"blend": 0.52})


# ------------------------------------------------------------------ árbitro, placar, câmera

func _ref(dt: float) -> void:
	if F.is_empty():
		return
	var a: Vector3 = F[0]["pos"]
	var b: Vector3 = F[1]["pos"]
	var c := (a + b) * 0.5
	var n := Vector3(-ax.z, 0, ax.x)
	var goal := c - n * cam_side * (2.0 if not tkd else 2.3) + ax * 0.9 * sin(t * 0.31)
	if st == "contagem":
		var dn: Vector3 = F[0]["pos"] if F[0]["st"] == "queda" else F[1]["pos"]
		goal = dn - n * cam_side * 1.1
		c = dn
	elif st == "canto":
		goal = Vector3(0, FY, 0)
		c = Vector3(0, FY, 4)
	var m := lim - 0.25
	if st == "luta" and maxf(absf(goal.x), absf(goal.z)) > m + 0.5:
		# o par está nas cordas do lado de lá: o árbitro fica ao lado, não em cima da luta
		var g1 := c + ax * 2.1
		var g2 := c - ax * 2.1
		goal = g1 if maxf(absf(g1.x), absf(g1.z)) < maxf(absf(g2.x), absf(g2.z)) else g2
	goal = Vector3(clampf(goal.x, -m, m), FY, clampf(goal.z, -m, m))
	# Na troca de câmera muda o destino do árbitro, nunca a posição.
	# Passa pela lateral do par e mantém a luta no campo de visão.
	var rp := ath[-1].position
	if st == "luta" and (rp - c).dot(n * cam_side) > 0.0:
		var lado := 1.0 if (rp - c).dot(ax) >= 0.0 else -1.0
		var curva := c + ax * lado * (1.1 + a.distance_to(b) * 0.5) - n * cam_side * 0.6
		goal = Vector3(clampf(curva.x, -m, m), FY, clampf(curva.z, -m, m))
	PropsLutas.ref_step(ath[-1], ref_st, dt, goal, c, 2.2)


func _clock_txt() -> String:
	var mm := maxf(0.0, clock) * ((120.0 if tkd else 180.0) / RL)
	return "%d:%02d" % [int(mm) / 60, int(mm) % 60]


func _board() -> void:
	board_t = 0.3
	if boards.is_empty() and faces.is_empty():
		return
	if tkd:
		PropsLutas.score(boards, faces, str(P()["pais"]), str(pts[0]), str(foe_p()["pais"]), str(pts[1]), _clock_txt(), "ROUND %d · %d A %d · GAM-JEOM %d-%d" % [maxi(rnd, 1), rw[0], rw[1], gj[0], gj[1]])
	else:
		PropsLutas.score(boards, faces, str(P()["pais"]), str(cards[0]), str(foe_p()["pais"]), str(cards[1]), _clock_txt(), "ROUND %d DE 3 · JUÍZES A FAVOR" % maxi(rnd, 1))


func _cams() -> void:
	var a: Vector3 = F[0]["pos"]
	var b: Vector3 = F[1]["pos"]
	if st == "canto":
		var c0 := _corner(0)
		cam.to(c0 + Vector3(2.6, 1.3, -0.4), c0 + Vector3(0, 0.75, 0), 40, 3.0)
		return
	var d := (b - a)
	d.y = 0
	ax = ax.lerp(d.normalized(), 0.03).normalized()
	var c := (a + b) * 0.5
	var n := Vector3(-ax.z, 0, ax.x)
	var R := 3.1 + maxf(0, d.length() - 1.2) * 0.8 if not tkd else 3.9 + maxf(0, d.length() - 1.4) * 0.8
	if st == "contagem":
		R *= 0.9
	if not tkd:
		# a câmera fica do lado de dentro: se o par encosta nas cordas, ela passa para o outro lado
		var p1 := c + n * R * cam_side
		var p2 := c - n * R * cam_side
		var o1 := maxf(absf(p1.x), absf(p1.z))
		var o2 := maxf(absf(p2.x), absf(p2.z))
		if o1 > 3.6 and o2 < o1 - 1.2:
			cam_side = -cam_side
	cam.to(c + n * R * cam_side + Vector3(0, 1.55, 0), c + Vector3(0, 1.0, 0), 36, 4.0)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	if tkd:
		h.score(P(), foe_p(), str(pts[0]), str(pts[1]), _clock_txt(), "%s · ROUND %d" % [NAMES[stage], maxi(rnd, 1)], [["R%d" % rw[0], "R%d" % rw[1]], ["G%d" % gj[0], "G%d" % gj[1]]])
	else:
		h.score(P(), foe_p(), str(cards[0]), str(cards[1]), _clock_txt(), "%s · ROUND %d DE 3 · JUÍZES" % [NAMES[stage], maxi(rnd, 1)])
	for i in 2:
		var x := h.W * 0.5 - 470 if i == 0 else h.W * 0.5 + 110
		var f: Dictionary = F[i]
		if not tkd:
			h.rect(Rect2(x, 126, 360, 16), Color(Hud.NAVY, 0.85), 6)
			var w := 354.0 * clampf(float(f["hp"]) / 100.0, 0, 1)
			h.rect(Rect2(x + 3 + (354 - w if i == 0 else 0.0), 129, w, 10), Hud.CORAL if float(f["hp"]) < 35 else Hud.GOLD, 4)
		h.rect(Rect2(x, 146, 360, 10), Color(Hud.NAVY, 0.85), 5)
		var w2 := 354.0 * clampf(float(f["sta"]) / 100.0, 0, 1)
		h.rect(Rect2(x + 3 + (354 - w2 if i == 0 else 0.0), 148, w2, 6), Hud.TEAL if float(f["sta"]) > 22.0 else Hud.CORAL, 3)
		if bx != null and float(f["corpo"]) > 4.0:
			# o corpo castigado tira o fundo do fôlego
			var fw := 354.0 * (1.0 - bx.teto(i) / 100.0)
			h.rect(Rect2(x + 3 + (0.0 if i == 0 else 354.0 - fw), 148, fw, 6), Color(Hud.CORAL, 0.55), 3)
		# o que cada um está fazendo: guarda alta ou baixa, cordas, plano do corner
		var tag := ""
		var hot: bool = float(f["contra"]) > 0.0 and i == 0 and not f["gd"]
		if float(f.get("abal", 0.0)) > 0.0:
			tag = "ABALADO"
		elif f["gd"]:
			tag = "GUARDA BAIXA" if f["gl"] else ("GUARDA ALTA" if not tkd else "DEFESA")
		elif hot:
			tag = "CONTRAGOLPE: BATA AGORA!" if not tkd else "CONTRA-ATAQUE: CHUTE AGORA!"
		elif int(f["rope"]) > 0 and not tkd:
			tag = "NAS CORDAS" if int(f["rope"]) == 1 else "NO CANTO"
		if tag != "" and st == "luta":
			_chip(h, Vector2(x + 180, 178), tag, 18, Hud.GOLD if hot else Hud.WHITE)
		elif str(f["plan"]) != "" and not tkd and st == "luta":
			_chip(h, Vector2(x + 180, 178), "CORNER: " + str(PLANS[f["plan"]][0]), 15, Hud.DIM)
	if combo_show > 0.0 and combo_n >= 1:
		h.text(Vector2(h.W * 0.5, h.H * 0.26), "COMBINAÇÃO x%d" % (combo_n + 1), 40, Hud.GOLD, "destaque", 0, 8)
	if st == "contagem" and st_t > 1.2:
		h.text(Vector2(h.W * 0.5, h.H * 0.42), str(mini(int(count) + 1, 10)), 150, Hud.WHITE, "destaque", 0, 14)
		if F[0]["st"] == "queda":
			h.bar(Rect2(h.W * 0.5 - 200, h.H - 140, 400, 24), rise, Hud.GOLD, Vector2(-1, -1), Vector2(-1, -1), "")
			h.hint("Aperte {a} sem parar para levantar", h.H - 60, 28)
	elif st == "canto":
		_hud_corner(h)
	elif st == "luta":
		var me: Dictionary = F[0]
		if float(me["contra"]) > 0.0 and me["st"] == "livre":
			h.hint("Responda agora  ·  {a} colete  ·  {b} cabeça  ·  {x} giro" if tkd else "Responda agora  ·  {a} jab  ·  {b} direto  ·  {x} gancho", h.H - 46, 23)
		elif float(me["sta"]) < 10.0:
			h.hint("Recue e solte a guarda para recuperar o fôlego", h.H - 46, 23)
		elif me["gd"]:
			h.hint("{l} defesa  ·  {r} recua  ·  {a} chute  ·  {y} soco" if tkd else "{l} guarda alta  ·  +{down} guarda baixa  ·  {r} recuo  ·  +{up} pêndulo  ·  +{down} mergulho", h.H - 46, 22)
		elif tkd:
			h.hint("{a} colete 2  {b} cabeça 3  {x} giro 4 (+{up}: cabeça 5)  {y} soco 1  {l} defesa  {r} recua e contra-ataca", h.H - 46, 22)
		elif me["st"] == "golpe" and int(me["combo"]) < 2:
			h.hint("Emende  ·  {a} jab  ·  {b} direto  ·  {x} gancho  ·  {y} uper  ·  +{down} corpo  ·  {l} cancela o próximo", h.H - 46, 22)
		else:
			h.hint("{a} jab {b} direto {x} gancho {y} uper · +{down} ao corpo · {l} guarda (+{down} baixa) · {r} recua, +{up} pêndulo, +{down} mergulho · {l} no golpe finta · {l}+{r} agarra", h.H - 46, 19)
			if clock > RL - 5.0 and rnd == 1:
				_chip(h, Vector2(h.W * 0.5, 214), "%s · %s%s" % [bx.E["n"], bx.E["f"], " · canhoto" if F[1]["sul"] and str(foe_p()["sexo"]) == "m" else (" · canhota" if F[1]["sul"] else "")], 20, Hud.GOLD)


func _chip(h: Hud, p: Vector2, txt: String, sz: float, col: Color) -> void:
	var w := h.text_w(txt, sz, "texto_forte") + 20.0
	h.rect(Rect2(p.x - w * 0.5, p.y - sz * 0.75, w, sz * 1.5), Color(Hud.NAVY, 0.88), 6)
	h.text(p, txt, sz, col, "texto_forte")


## Intervalo: cartões dos cinco juízes e as três instruções do corner.
func _hud_corner(h: Hud) -> void:
	var cx := h.W * 0.5
	h.rect(Rect2(cx - 330, 200, 660, 92), Color(Hud.NAVY, 0.92), 8)
	h.text(Vector2(cx, 222), "CARTÕES DO ROUND %d" % rnd, 20, Hud.DIM, "texto_forte")
	for j in last_cards.size():
		var c: Array = last_cards[j]
		var x := cx - 300 + j * 122
		h.rect(Rect2(x, 240, 112, 40), Color(Hud.NAVY2, 0.95), 6)
		h.text(Vector2(x + 56, 260), "%d - %d" % [c[0], c[1]], 26, Hud.GOLD if c[0] > c[1] else Hud.CORAL, "numero")
	var keys := ["left", "up", "right"]
	var ids := ["recuperar", "pressionar", "contra"]
	var plan := str(F[0]["plan"])
	h.text(Vector2(cx, h.H - 330), "INSTRUÇÃO DO CORNER" if plan == "" else "O TÉCNICO PEDIU:", 26, Hud.WHITE, "destaque", 0, 6)
	for k in 3:
		var x := cx - 480 + k * 330
		var on: bool = plan == str(ids[k])
		if plan != "" and not on:
			continue
		h.rect(Rect2(x, h.H - 300, 300, 110), Color(Hud.NAVY, 0.94) if not on else Color(Hud.CORAL, 0.95), 10)
		var kw := h.key_w(keys[k], 40)
		h.key(Vector2(x + 150 - kw * 0.5, h.H - 270), keys[k], 40, on)
		h.text(Vector2(x + 150, h.H - 232), str(PLANS[ids[k]][0]), 26, Hud.GOLD if not on else Hud.WHITE, "destaque")
		h.text(Vector2(x + 150, h.H - 206), str(PLANS[ids[k]][1]), 17, Hud.WHITE, "texto", 0, 0, 284)
	if plan == "":
		h.bar(Rect2(cx - 200, h.H - 170, 400, 10), 1.0 - st_t / 5.0, Hud.GOLD)


## Robô de teste: chega, combina golpes, trabalha o corpo, defende na altura que lê e escolhe o corner pelo estado.
func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "contagem":
		Ctl.bot_btn["a"] = int(t * 16) % 2 == 0
		return
	if st == "canto":
		if st_t > 1.0:
			var f0: Dictionary = F[0]
			if float(f0["hp"]) < 55.0 or float(f0["sta"]) < 40.0:
				Ctl.bot_dir = Vector2(-1, 0)
			elif cards[0] < cards[1]:
				Ctl.bot_dir = Vector2(0, 1)
			else:
				Ctl.bot_dir = Vector2(1, 0)
		return
	if st != "luta":
		return
	var f: Dictionary = F[0]
	var o: Dictionary = F[1]
	var fp: Vector3 = f["pos"]
	var d := fp.distance_to(o["pos"])
	var want := 1.3 if tkd else 0.98
	var z := fposmod(t * 1.618, 1.0)
	Ctl.bot_dir.x = 1.0 if d > want else (-0.6 if d < want - 0.25 else 0.0)
	Ctl.bot_dir.y = sin(t * 0.7) * 0.5
	# perto da borda do tatame (taekwondo) ou nas cordas: sai para o centro
	if tkd and Vector2(fp.x, fp.z).length() > lim - 1.0:
		Ctl.bot_dir = Vector2(1.0, 0.0)
	elif int(f["rope"]) > 0:
		Ctl.bot_dir = Vector2(0.4, 0.45 if int(t) % 2 == 0 else -0.45)
	if float(f["sta"]) < 14.0:
		Ctl.bot_dir = Vector2(-1.0, 0.3)
		return
	# no chute, tem o tempo de reação de uma pessoa
	if o["st"] == "golpe" and not o["hit"] and (not tkd or float(o["t"]) > 0.25):
		# reage a pouco mais da metade dos golpes
		var q := int(t * 7) % 5
		if q == 0 or q == 4 or (q == 3 and z > 0.5):
			return
		if q == 1 and f["st"] == "livre" and fposmod(t * 0.37, 1.0) > 0.45:
			# esquiva: escolhe o tipo certo quase sempre
			Ctl.bot_btn["r"] = true
			if not tkd:
				var kind := str(AT[o["k"]]["kind"])
				if kind == "reto" and z > 0.4:
					Ctl.bot_dir = Vector2(0, 0.9)
				elif kind == "gancho" and not o["low"] and z > 0.5:
					Ctl.bot_dir = Vector2(0, -0.9)
			return
		Ctl.bot_btn["l"] = true
		# lê a altura na maioria das vezes
		if not tkd and o["low"] and z > 0.5:
			Ctl.bot_dir = Vector2(Ctl.bot_dir.x, -0.9)
		return
	if float(f["contra"]) > 0.0 and d < want + 0.4 and f["st"] == "livre":
		Ctl.bot_btn["b"] = true
		return
	if f["st"] == "golpe" and f["hit"] and int(f["landed"]) > 0 and not tkd and float(f["sta"]) > 30.0 and fposmod(t * 0.61, 1.0) > 0.4:
		# emenda a combinação
		Ctl.bot_btn[["b", "x", "a"][int(f["combo"]) % 3]] = int(t * 60) % 2 == 0
		return
	var fase := _fase(0)
	if fase == "sai" and int(f["rope"]) == 0:
		Ctl.bot_dir = Vector2(-0.7 if d < want + 0.7 else 0.0, 0.8 if int(t * 0.8) % 2 == 0 else -0.8)
		return
	if fase == "estuda":
		Ctl.bot_dir.x = 0.6 if d > want + 0.42 else (-0.5 if d < want + 0.2 else 0.0)
		if int(t * 60) % 60 != 0:
			return
	if d < want + (0.15 if fase != "estuda" else 0.5) and int(t * 60) % (19 if not tkd else 34) == 0 and float(f["sta"]) > 20:
		var k: String = ["a", "b", "a", "x", "b", "y"][int(t * 3) % 6]
		Ctl.bot_btn[k] = true
		if not tkd and int(t * 1.3) % 3 == 0:
			Ctl.bot_dir = Vector2(0, -0.9)
		elif tkd and k == "x" and z > 0.5:
			Ctl.bot_dir = Vector2(0, 0.9)
