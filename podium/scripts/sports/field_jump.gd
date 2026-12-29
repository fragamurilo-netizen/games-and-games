extends FieldEvent
## Salto em distância, triplo, em altura e com vara.
## Distância e triplo: marca de corrida ajustável, pé na tábua de verdade (a passada cai onde cair), vento,
## ângulo de cada fase e queda. Final de 3 tentativas + 3 para os 4 melhores, com os rivais saltando em cena.
## Altura e vara: competição por alturas, com altura de entrada, passar ou saltar, três falhas seguidas eliminam
## e o desempate é por falhas. Na vara ainda se escolhem a vara e a posição dos postes.

const TrackCycle := preload("res://scripts/sports/race_track.gd")
const Z := 29.5                    # corredor no gramado, paralelo à reta
const BOARD := 16.0                # x da tábua ou do ponto de impulso
const HOLD_W := 0.3                # segundos de botão segurado que abrem o ângulo
const TRIPLO_M := 1.222             # rendimento do impulso no triplo masculino
const POLES := [
	{"n": "MOLE", "d": "Dobra com qualquer corrida, mas devolve menos: teto mais baixo.", "bonus": -0.14, "need": 0.0, "deep": 0.12},
	{"n": "MÉDIA", "d": "Equilíbrio entre facilidade e altura.", "bonus": 0.0, "need": 0.5, "deep": 0.0},
	{"n": "DURA", "d": "Joga mais alto, mas só dobra com corrida forte e encaixe certo.", "bonus": 0.15, "need": 0.74, "deep": -0.12}]
const POSTS := [0.4, 0.6, 0.8]

var kind := "distancia"
var fem := false
var hz := true                     # salto horizontal (distância ou triplo)
var st := ""                       # prepara, escolhe, corre, voa, areia, colchao, espera, rival
var st_t := 0.0
var s := 0.0                       # distância até a tábua (negativa antes)
var v := 0.0
var q := 0.7
var rh: Rhythm
var fly := 0.0
var fly_len := 1.0
var v0 := Vector3.ZERO
var p0 := Vector3.ZERO
var ang := 0.0
var hold := 0.0
var hopping := 0
var hop_q := 1.0
var bar_h := 2.05
var bar: Node3D
var pegs: Node3D
var posts_n: Node3D
var bar_vel := Vector3.ZERO
var bar_fall := false
var bar_shake := 0.0
var pole: MeshInstance3D
var _holder: Athlete
var _pole_path: Array = []
var _pole_weight := 0.0
var _plant := 0.0
var _plant_input := INF
var _push_time := 0.0
var run_len := 32.0
var phase_q := 0.0
var step2 := false
var land_x := 0.0
var pit: Sand
var px := 0.0                      # começo da caixa de areia
# distância e triplo
var mark_off := 0.0                # ajuste da marca de corrida (m; positivo = mais perto da tábua)
var base_off := 0.0                # acerto de fábrica para o pé cair perto da tábua
var armed := false
var toe := 0.0                     # onde o pé de impulso caiu em relação à borda da tábua
var _board_side := 0               # lado do apoio, só para a pose
var last_toe := 8.5                # da tentativa anterior (8.5 = ainda não saltou, 9 = passou direto)
var fault := ""
var _ventadas := {}               # marcas do jogador feitas com vento acima de 2,0
var wind_v := 0.0                  # vento na corrida (m/s; positivo = a favor)
var wind_now := 0.0
var wind_ph := 0.0
var wind_base := 0.0
var ef := 1.0                      # rendimento do impulso (acerto das marcas)
var land_q := -2.0                 # -2 sem toque, -1 cedo demais, 0..1 qualidade
var phases: Array = []             # comprimento de cada fase do triplo
var ph_x := 0.0
var cursor: Node3D
var ump: Athlete
var ump_t := 0.0
var ump_side := 0
var home: Array = []
var rj: Dictionary = {}            # rival saltando em cena
var bot_e := 0.0
var bot_fixed := false
# altura e vara
var hs: Array = []                 # por atleta: {out, best, fh, ft, fb, now, done, entry, alc}
var vq: Array = []                 # fila da rodada de tentativas
var vorder: Array = []
var v_round := 0
var reach_now := 0.0
var depth := 0.6                   # vara: onde fica o ponto mais alto, depois da caixa
var pole_i := 1
var post_i := 1
var last_dx := 0.0                 # vara: ponto alto menos postes no último salto
var last_e := 0.0                  # vara: energia do último salto
var touched := false
var passed_now := false
var judged := false
var box := Vector3.ZERO
var dz := {}                       # salto de desempate: {l: quem disputa, fila, k: rodada, ok: quem passou}


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	fem = ev["sexo"] == "f"
	hz = kind in ["distancia", "triplo"]
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	span = ev["p"]["faixa"]
	box = Vector3(BOARD + 0.55, 0.0, Z)
	var tart := 1.24
	if kind == "altura":
		Stage.patch(self, "tartan", PackedVector2Array([Vector2(-12, 4), Vector2(18, 4), Vector2(18, 33), Vector2(-12, 33)]), 0.02)
	else:
		Stage.ground(self, "tartan", Vector2(62, tart), Vector3(BOARD - 31, 0.02, Z))
		Stage.lines(self, [["r", BOARD - 62, Z - tart * 0.5, BOARD, Z + tart * 0.5]], 0.05, Color.WHITE, 0.024)
	if hz:
		final_fmt = true
		wait_len = 2.4
		px = BOARD + (2.0 if kind == "distancia" else 13.0 if not fem else 11.0)
		if kind == "triplo":
			Stage.ground(self, "tartan", Vector2(px - BOARD, 1.24), Vector3((px + BOARD) * 0.5, 0.02, Z))
		pit = Sand.make(self, Rect2(px, Z - 1.45, 9.5, 2.9), 0.04, 0.0, 26, {"res": 0.022, "ondula": 0.012})
		Stage.hole(self, Rect2(px, Z - 1.45, 9.5, 2.9))
		var b := Build.new()
		b.color(Color("#f2f2f2"), 0.7)
		for sg: float in [-1.0, 1.0]:
			b.box(Vector3(px + 4.75, 0.04, Z + sg * 1.5), Vector3(9.6, 0.1, 0.1))
		b.box(Vector3(px + 9.5, 0.04, Z), Vector3(0.1, 0.1, 3.1))
		# tábua de 20 cm e, depois dela, a plasticina que denuncia o pé
		b.box(Vector3(BOARD - 0.1, 0.022, Z), Vector3(0.2, 0.03, 1.22))
		b.color(Color("#c9643a"), 0.9)
		b.box(Vector3(BOARD + 0.05, 0.03, Z), Vector3(0.1, 0.03, 1.22), Basis(Vector3.FORWARD, 0.25))
		add_child(b.node())
		for m in range(4, 19):
			var x := BOARD + m
			if x > px + 0.4 and x < px + 9.4:
				Stage.label(self, str(m), Vector3(x, 0.32, Z - 2.25), 0.34, Color.WHITE, Vector3.ZERO, "numero")
				Stage.lines(self, [["l", x, Z - 1.6, x, Z - 1.45]], 0.05, Color.WHITE, 0.05)
		ef = ({"distancia": 1.035, "triplo": 1.24 if fem else TRIPLO_M}[kind] as float) * float(ev["p"].get("vel", 1.0))
		wind_base = rng.randf_range(-0.9, 1.5)
		wind_ph = rng.randf() * TAU
	else:
		_build_bar()
	_furniture()
	for i in people.size():
		home.append(_bench_base() + Vector3(-1.5 + (i % 4) * 0.9, 0, 1.4 + (i / 4) * 0.9))
		_send_home(i)
	if hz:
		base_off = _calib_run()
	intro_len = 6.0


func _bench_base() -> Vector3:
	if kind == "altura":
		return Vector3(BOARD - 3.0, 0, Z - 13.5)
	return Vector3(BOARD - 17.0, 0, Z - 6.8)


func _send_home(i: int) -> void:
	var a := ath[i]
	var yaw := 0.5 - 0.3 * (i % 3)
	if phase != "intro":
		# Sai pela lateral da caixa, fora da corrida do próximo saltador.
		var side := Vector3(a.position.x, 0, Z - 3.8) if a.position.x > BOARD - 1.0 else Vector3.INF
		leave_mark(i, home[i], yaw, side)
		return
	a.ik = {}
	a.layers = {}
	a.hip_offset = Vector3.ZERO
	a.hip_turn = Quaternion.IDENTITY
	a.position = home[i]
	a.rotation.y = yaw
	a.play(["parado", "parado", "falando"][i % 3], {"blend": 0.0})


func _bar_x() -> float:
	return BOARD + 1.0 if kind == "altura" else box.x + float(POSTS[post_i])


func _build_bar() -> void:
	var b := Build.new()
	var w := 2.0 if kind == "altura" else 2.2
	var H := 2.7 if kind == "altura" else 6.6
	if kind == "altura":
		PropsCampo.mat(b, Vector3(BOARD + 1.0 + 0.3 + 2.0, 0, Z), 4.0, 6.0, 0.7)
		PropsCampo.standards(b, Vector3(BOARD + 1.0, 0, Z), w + 0.06, H)
	else:
		PropsCampo.mat(b, Vector3(box.x + 0.12 + 3.0, 0, Z), 6.0, 6.6, 0.8, true)
		PropsCampo.plant_box(self, box)
	add_child(b.node())
	if kind == "vara":
		# os postes andam sobre trilhos: ficam num nó próprio
		var pb := Build.new()
		PropsCampo.standards(pb, Vector3.ZERO, w + 0.06, H, true)
		posts_n = pb.node()
		add_child(posts_n)
	var c := Build.new()
	for i in 10:
		c.color(Hud.CORAL if i % 2 else Color.WHITE, 0.5)
		c.cyl(Vector3(0, 0, lerpf(-w - 0.05, w + 0.05, i / 10.0)), Vector3(0, 0, lerpf(-w - 0.05, w + 0.05, (i + 1) / 10.0)), 0.017, 8)
	bar = c.node()
	add_child(bar)
	pegs = PropsCampo.bar_pegs(w + 0.06)
	add_child(pegs)
	if kind == "vara":
		pole = MeshInstance3D.new()
		pole.material_override = Build.material()
		add_child(pole)


func _reset_bar() -> void:
	if bar == null:
		return
	bar_fall = false
	bar_shake = 0.0
	bar.position = Vector3(_bar_x(), bar_h, Z)
	bar.rotation = Vector3.ZERO
	pegs.position = Vector3(_bar_x(), bar_h, Z)
	if posts_n != null:
		posts_n.position = Vector3(_bar_x(), 0, Z)


## Mobília: juízes com bandeiras, placar de campo, banco dos atletas, medidores, câmeras e equipamento da prova.
func _furniture() -> void:
	var b := Build.new()
	var bb := _bench_base()
	Props.people(self, PropsCampo.athletes_area(b, Props.facing(bb, bb + Vector3(0.3, 0, 1)), 4.4).slice(1, 3), true, 33)
	var up := Vector3(BOARD + 0.9, 0, Z - 2.3)
	var sbp := Vector3(BOARD + 7.0, 0, Z - 6.0)
	if hz:
		Props.people(self, [PropsCampo.judge_seat(b, Props.facing(Vector3(BOARD - 0.1, 0, Z - 1.7), Vector3(BOARD - 0.1, 0, Z)))], true, 14)
		PropsCampo.wind_gauge(b, Props.xf(Vector3(BOARD - 9.0, 0, Z - 1.9)))
		cursor = PropsCampo.jump_scale(self, px, px + 9.5, Z - 1.85)
		PropsCampo.rake(b, Props.xf(Vector3(px + 10.4, 0, Z - 0.6), 70))
		Props.people(self, [Props.facing(Vector3(px + 10.6, 0, Z + 1.3), Vector3(px, 0, Z)), Props.facing(Vector3(px + 11.0, 0, Z - 1.5), Vector3(px, 0, Z))], false, 21)
		Props.people(self, [Props.tv_cam(b, Props.facing(Vector3(px + 12.5, 0, Z + 0.2), Vector3(BOARD, 0, Z)), 0.75)], false, 5)
		Props.people(self, Props.table(b, Props.facing(Vector3(BOARD + 2.5, 0, Z - 5.4), Vector3(BOARD + 2.5, 0, Z)), 2.6, {"mon": 1}), true, 18)
		# marcas pessoais dos atletas ao lado do corredor
		var cols := [Color("#ff5a4e"), Color("#ffc83d"), Color("#17c3b2"), Color("#58a6ff"), Color.WHITE]
		for k in 9:
			b.color(cols[k % 5], 0.7)
			b.box(Vector3(BOARD - 30.0 - (k % 4) * 0.9 + k * 0.23, 0.03, Z + (0.72 if k % 2 == 0 else -0.72)), Vector3(0.05, 0.02, 0.14))
		sbp = Vector3(px + 4.5, 0, Z - 5.6)
		PropsCampo.windsock(self, Vector3(BOARD - 4.0, 0, Z - 7.0), 4.0).rotation.y = 0.0 if wind_base >= 0.0 else PI
		if ev.has("rm"):
			var rx := BOARD + float(ev["rm"])
			if rx < px + 9.4:
				PropsCampo.record_tape(self, Vector3(rx, 0, Z - 1.5), Vector3(rx, 0, Z + 1.5), "RM " + Sport.num(float(ev["rm"])))
	elif kind == "altura":
		up = Vector3(BOARD + 0.2, 0, Z - 4.2)
		sbp = Vector3(BOARD + 8.5, 0, Z - 6.5)
		Props.people(self, [PropsCampo.judge_seat(b, Props.facing(Vector3(BOARD + 1.0, 0, Z - 3.6), Vector3(BOARD + 1.0, 0, Z)))], true, 14)
		Props.people(self, Props.table(b, Props.facing(Vector3(BOARD + 4.5, 0, Z - 9.0), Vector3(BOARD + 1.0, 0, Z)), 2.6, {"mon": 1}), true, 18)
		Props.people(self, [Props.tv_cam(b, Props.facing(Vector3(BOARD + 6.5, 0, Z + 5.5), Vector3(BOARD + 1.0, 1.5, Z)))], false, 5)
		for k in 3:
			PropsCampo.cone(b, _curve_pos(-16.0) + Vector3(-0.8 - k * 0.5, 0, -0.6 + k * 0.5))
		# sarrafos de reserva deitados ao lado do colchão
		b.color(Color.WHITE, 0.5)
		b.cyl(Vector3(BOARD + 1.6, 0.03, Z - 3.25), Vector3(BOARD + 5.6, 0.03, Z - 3.3), 0.017, 6)
		b.color(Hud.CORAL, 0.5)
		b.cyl(Vector3(BOARD + 1.7, 0.03, Z - 3.4), Vector3(BOARD + 5.7, 0.03, Z - 3.42), 0.017, 6)
	else:
		up = Vector3(BOARD - 0.6, 0, Z - 4.2)
		sbp = Vector3(BOARD + 3.2, 0, Z - 6.6)
		Props.people(self, [PropsCampo.judge_seat(b, Props.facing(Vector3(BOARD + 0.4, 0, Z - 4.0), Vector3(BOARD + 0.6, 0, Z)))], true, 14)
		# Dois cavaletes ao lado do banco, atrás da passagem nos dois sentidos.
		for lane: float in [-7.35, -8.85]:
			PropsCampo.rack(b, Props.xf(Vector3(BOARD - 11.25, 0, Z + lane)), "vara")
		PropsCampo.chalk(b, Props.xf(Vector3(BOARD - 14.3, 0, Z - 6.3)))
		PropsCampo.wind_gauge(b, Props.xf(Vector3(BOARD - 6.0, 0, Z - 1.9)))
		Props.people(self, Props.table(b, Props.facing(Vector3(BOARD - 3.5, 0, Z - 6.2), Vector3(BOARD - 3.5, 0, Z)), 2.6, {"mon": 1}), true, 18)
		Props.people(self, [Props.cam_tower(b, Props.facing(Vector3(BOARD + 8.5, 0, Z - 7.5), Vector3(BOARD + 1.0, 4.0, Z)), 2.6)], false, 5)
		PropsCampo.windsock(self, Vector3(BOARD - 2.0, 0, Z - 8.0), 4.2)
	add_child(b.node())
	telas = PainelLed.placar_campo(self, Props.facing(sbp, Vector3(BOARD - 3.0, 0, Z + 8.0)))
	_field_board(-1, "")
	var rr := RandomNumberGenerator.new()
	rr.seed = 92
	var fiscal := Person.create("USA", "f" if fem else "m", "tecnico", rr)
	fiscal["juiz"] = "campo"
	ump = Cast.make(fiscal, "arbitro")
	add_child(ump)
	ump.position = up
	ump.rotation.y = atan2(BOARD - 4.0 - up.x, Z + 7.0 - up.z)
	ump.hold(0, PropsCampo.flag(PropsCampo.WHITE))
	ump.hold(1, PropsCampo.flag(PropsCampo.RED))
	ump.grip = [1.0, 1.0]
	ump.set_process(false)
	_ump_pose(0)
	_reset_bar()


func _ump_pose(side: int) -> void:
	ump_side = side
	ump_t = 0.0
	var rig := {"al": Vector3(8, 10, 0), "el": 12.0, "ar": Vector3(8, 10, 0), "er": 12.0}
	if side > 0:
		rig["al"] = Vector3(172, 12, 0)
		rig["el"] = 4.0
	elif side < 0:
		rig["ar"] = Vector3(172, 12, 0)
		rig["er"] = 4.0
	ump.set_rig(rig, 0.3)


func _field_board(i: int, mark: String, good := true) -> void:
	if hz:
		mostra_campo(i, mark, good, {"vento": "VENTO %s" % _wind_txt(wind_v)} if mark != "" and i >= 0 else {})
		return
	if i < 0 or i >= hs.size():
		mostra_campo(-1, "")
		return
	# salto com barra: a altura no lugar da marca e as três tentativas nela
	var ja := str(hs[i]["now"])
	var casas: Array = []
	var boas: Array = []
	for c in ja:
		casas.append({"x": "X", "o": "O"}.get(c, "–"))
		boas.append(c != "x")
	mostra_campo(i, "", true, {"marca": Sport.num(bar_h), "boa": good, "pos": 0, "total": 3, "marcas": casas, "boas": boas, "tent": mini(ja.count("x"), 2),
		"recorde": false, "vento": "MELHOR %s" % Sport.num(float(hs[i]["best"])) if float(hs[i]["best"]) > 0.0 else "BARRA A %s M" % Sport.num(bar_h)})


func _intro_cam(u: float) -> void:
	var a := A()
	cam.to(a.position + Vector3(4.6, 1.5, lerpf(2.2, 0.8, u)), a.position + Vector3(0, 1.15, 0), 36, 3.0)


func _play() -> void:
	if hz:
		super._play()
		return
	for i in people.size():
		marks.append([])
		vorder.append(i)
		var alc := lerpf(float(span[0]), float(span[1]), clampf((power(i) - 0.35) / 0.65 + rng.randfn(-0.05, 0.1), 0, 1.1))
		hs.append({"out": false, "best": 0.0, "fh": 0, "ft": 0, "fb": 0, "now": "", "done": false, "alc": alc,
			"entry": maxf(float(ev["p"]["inicio"]), snappedf(alc - float(ev["p"]["passo"]) * rng.randi_range(2, 4), 0.01))})
	for i in range(vorder.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = vorder[i]
		vorder[i] = vorder[j]
		vorder[j] = tmp
	bar_h = float(ev["p"]["inicio"])
	tries = 99
	# altura de entrada: quem entra mais alto salta menos, mas chega sem nenhuma marca garantida
	var opts: Array = []
	var h := bar_h
	for k in 4:
		opts.append(Sport.num(h))
		h = _next_h(h)
	st = "escolhe"
	_send_home(me)
	menu_open([{"t": "ALTURA DE ENTRADA", "o": opts, "s": 0, "d": ["Entra na primeira altura: mais saltos, marca garantida cedo.", "Poupa um salto.", "Poupa dois saltos. Falhar aqui três vezes é ficar sem marca.", "Entrada alta: só para quem confia. Sem marca se falhar três vezes."]}], _entry_chosen, "ESCOLHA ONDE COMEÇAR")


func _entry_chosen(sel: Array) -> void:
	var e := float(ev["p"]["inicio"])
	for k in int(sel[0]):
		e = _next_h(e)
	hs[me]["entry"] = e
	st = "espera"
	_v_height_start()


func _next_h(h: float) -> float:
	return snappedf(h + float(ev["p"]["passo"]) * (1.0 if h < float(ev["p"].get("afina", span[1])) - 0.001 else 0.5), 0.01)


# ------------------------------------------------------------------ tentativa do jogador

func _begin(_n: int) -> void:
	st = "entrada"
	run_len = 34.0 if kind != "altura" else 16.0
	var start := -run_len + (base_off + mark_off if hz else 0.0)
	var mark := _curve_pos(start)
	var heading := _curve_pos(start + 0.2) - mark
	entra(me, mark, atan2(heading.x, heading.z), _ready_run)


func _ready_run() -> void:
	if pit != null:
		pit.rake()
	s = -run_len
	v = 0.0
	q = 0.7
	hold = 0.0
	fly = 0.0
	hopping = 0
	step2 = false
	armed = false
	_plant_input = INF
	fault = ""
	land_q = -2.0
	phases = []
	touched = false
	judged = false
	passed_now = false
	bot_fixed = false
	slow = 1.0
	st_t = 0.0
	rj = {}
	var a := A()
	a.hip_offset = Vector3.ZERO
	a.hip_turn = Quaternion.IDENTITY
	a.layers = {}
	a.ik = {}
	a.play("parado", {"blend": 0.18})
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}, _judge, 2.6)
	rh.single_allowed = true
	_reset_bar()
	_ump_pose(0)
	hype = 0.35
	if hz:
		st = "prepara"
		s = -run_len + base_off + mark_off
		_field_board(me, "")
	else:
		st = "corre"
		Sfx.play("palmas_ritmo", 0.5)
		_field_board(me, "DESEMPATE" if not dz.is_empty() else "%dª TENTATIVA" % (str(hs[me]["now"]).count("x") + 1))
	_place_run()
	bot_e = rng.randfn(0.0, 1.0)


func _judge(_n: Dictionary, qq: float, g: String) -> void:
	q = lerpf(q, qq * qq if hz else qq, 0.16)
	if g in ["ruim", "perdeu"]:
		q = maxf(0.15, q - 0.02)
	else:
		# apertar adiantado encurta a passada, atrasado alonga: é assim que se acerta a tábua
		rh.pos += clampf(rh.last_err * rh.freq, -0.3, 0.3) * (-0.25 if hz else -0.2)
	Sfx.play("passo", 0.5)


## No salto com vara a referência de tempo é o último apoio, antes da caixa.
## O comprimento da empunhadura determina a distância horizontal que falta.
func _plant_mark() -> float:
	return box.x - (3.55 if fem else 3.99)


func _curve_pos(x: float) -> Vector3:
	if kind == "vara":
		return Vector3(_plant_mark() + x + 0.3, 0, Z)
	# corrida em curva do salto em altura
	if kind != "altura" or x > 0.0:
		return Vector3(BOARD + x, 0, Z)
	var u := clampf(-x / 16.0, 0, 1)
	return Vector3(BOARD + x * 0.86, 0, Z - 7.5 * u * u)


func _place_run() -> void:
	var a := A()
	var p := _curve_pos(s)
	a.position = p
	var n := _curve_pos(s + 0.2) - p
	a.rotation.y = atan2(n.x, n.z)


## Quanto a corrida feminina rende perto da masculina (a distância pede mais velocidade que o triplo).
func _fk() -> float:
	return 1.0 if not fem else (0.905 if kind == "distancia" else 0.87)


## Só o ritmo bem executado sustenta uma passada mais longa.
func _stride_factor() -> float:
	return 1.0 + game_plan * (0.032 - 0.12 * (1.0 - q))


## Na vertical, só parte da diferença de energia da corrida vira elevação.
## Na horizontal, a própria trajetória já leva em conta a velocidade.
func _extra_energy() -> float:
	var ratio := _stride_factor()
	return clampf(ratio * ratio - 1.0, -0.1, 0.1)


func top_speed() -> float:
	var m := {"distancia": 10.9, "triplo": 10.6, "altura": 7.9, "vara": 9.9}[kind] as float
	return m * _stride_factor() * _fk() * (0.66 + 0.34 * q) * _perna() * (1.0 + 0.004 * wind_v)


## O que os atributos dão à corrida: velocidade de base e mecânica da corrida de aproximação.
func _perna() -> float:
	return 0.985 + 0.015 * (dom(me, "vel_max") + dom(me, "corrida_salto"))


func _freq(vv: float) -> float:
	return clampf(vv / (Clips.stride("corrida") * A().hip_h * 0.5), 2.2, 4.4)


## Corrida de referência (ritmo bom, sem vento): diz onde a passada mais próxima da tábua cairia.
func _calib_run() -> float:
	var ss := -34.0
	var vv := 0.0
	var qq := 0.7
	var pos := 0.0
	var best := -99.0
	var top := 10.9 if kind == "distancia" else 10.6
	for n in 2400:
		var ts := top * _fk() * (0.66 + 0.34 * qq) * _perna()
		vv = lerpf(vv, ts, 1.0 - exp(-0.95 / 120.0))
		var f := _freq(vv)
		var was := floorf(pos)
		pos += f / 120.0
		ss += vv / 120.0
		if floorf(pos) > was:
			qq = lerpf(qq, 0.9 * 0.9, 0.16)
			if absf(ss) < absf(best):
				best = ss
		if ss > 2.0:
			break
	return -0.22 - best


## Onde cai a próxima passada.
func _next_strike() -> float:
	return s + (floorf(rh.pos) + 1.0 - rh.pos) / rh.freq * v


## A referência da prova é a ponta da sapatilha. O alvo de perna é
## o tornozelo. A distância entre eles vem dos ossos de cada pessoa.
static func board_support(a: Athlete, side: int, remaining: float, speed: float) -> void:
	var ankle := Athlete.Bn.PE_E if side == 0 else Athlete.Bn.PE_D
	var foot: Vector3 = a.gp[ankle]
	var end: Vector3 = a.gp[Athlete.Bn.DEDOS_PE_E + side]
	var reach := end.z - foot.z + 0.033 * a.height() / 1.75
	var seconds := remaining / maxf(speed, 3.0)
	var down := smoothstep(-0.044, -0.002, seconds) * (1.0 - smoothstep(0.015, 0.075, seconds))
	var key := "pe_e" if side == 0 else "pe_d"
	var load_weight := smoothstep(-0.054, 0.022, seconds) * (1.0 - smoothstep(0.045, 0.195, seconds))
	a.hip_offset.y = -0.061 * a.hip_h * load_weight
	if down <= 0.001:
		a.ik.erase(key)
		return
	a.ik[key] = {"pos":Vector3(foot.x,foot.y,remaining - reach), "dedos":Vector3.BACK,
		"polo":Vector3(0.06 if side == 0 else -0.06,0,1), "w":down}


## Onde deve cair a passada de impulso, pelo ritmo de agora.
func _pred_toe() -> float:
	var L := maxf(v / rh.freq, 0.5)
	var nx := _next_strike()
	return nx + maxf(0.0, roundf((-0.08 - nx) / L)) * L


func _tick(dt: float) -> void:
	st_t += dt
	if pit != null:
		pit.track(ath, dt)
	if Sport.draw_anim and ump != null:
		ump_t += dt
		if ump_side != 0 and ump_t > 2.0:
			_ump_pose(0)
		ump.advance(dt)
	if bar != null:
		if bar_fall:
			bar_vel.y -= 9.8 * dt
			bar.position += bar_vel * dt
			bar.rotation.x += dt * 1.6
			if bar.position.y < 0.85:
				bar.position.y = 0.85
				bar_vel = Vector3.ZERO
				bar_fall = false
		elif bar_shake > 0.0:
			bar_shake = maxf(0.0, bar_shake - dt)
			bar.position.y = bar_h + sin(bar_shake * 60.0) * 0.012 * bar_shake
			bar.rotation.x = sin(bar_shake * 47.0) * 0.05 * bar_shake
	if hz:
		wind_now = wind_base + 1.1 * sin(t * 0.8 + wind_ph) + 0.5 * sin(t * 2.1 + wind_ph * 2.0)
	match st:
		"escolhe":
			menu_step(dt)
		"prepara":
			_prepare(dt)
		"corre":
			_run(dt)
		"voa":
			if kind == "vara":
				_vault(dt)
			elif kind == "altura":
				_flop(dt)
			else:
				_jump(dt)
		"rival":
			if hz:
				_rival_h_step(dt)
			else:
				_rival_v_step(dt)
		_:
			fly += dt
	_cams()


## Antes de correr: ajusta a marca, espera o vento e parte.
func _prepare(_dt: float) -> void:
	var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	if Ctl.pad:
		d += int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if d != 0:
		mark_off = clampf(snappedf(mark_off + d * 0.05, 0.01), -0.8, 0.8)
		Sfx.play("bipe_fino", 0.5)
		s = -run_len + base_off + mark_off
		_place_run()
	if ev["p"].has("tent") and best(me) > 0.0 and Ctl.hit("x") and st_t > 0.3:
		st = "espera"
		passa_tentativa()
		return
	if (Ctl.hit("a") and st_t > 0.3) or st_t > 15.0:
		st = "corre"
		wind_v = wind_now
		Sfx.play("palmas_ritmo", 0.5)
		note("corre marca %.2f vento %.1f" % [mark_off, wind_v])


func _run(dt: float) -> void:
	v = lerpf(v, top_speed(), 1.0 - exp(-dt * 0.95))
	var a := A()
	rh.freq = _freq(v)
	if Ctl.hit("a") and not armed:
		if hz:
			# só vale no último passo: o impulso sai na próxima passada
			if _next_strike() > -1.3:
				armed = true
				Sfx.play("bipe_fino", 0.4, 1.4)
		elif kind == "vara" and s > -2.6 and not is_finite(_plant_input):
			# O instante do botão decide a nota. O salto só sai quando a ponta chega à caixa.
			_plant_input = s
		elif kind == "altura" and s > -9.0:
			_takeoff()
			return
	if kind == "vara" and is_finite(_plant_input) and s >= -0.30:
		_takeoff()
		return
	var was := floorf(rh.pos)
	if armed:
		rh.pos += rh.freq * dt
	else:
		rh.step(dt)
	s += v * dt
	if kind == "vara" and is_finite(_plant_input):
		s = minf(s, -0.30)
	if hz and floorf(rh.pos) > was:
		var at := s - (rh.pos - floorf(rh.pos)) / rh.freq * v
		if armed and at < 0.3:
			s = at
			_place_run()
			_takeoff()
			return
	_place_run()
	a.run_at(v)
	TrackCycle.sync_stride(a, rh.pos, dt)
	if hz and armed and _next_strike() < 0.3:
		_board_side = (floori(rh.pos) + 1) % 2
		board_support(a, _board_side, _next_strike() - s, v)
	if kind == "vara":
		_carry(a, s)
	if kind == "altura":
		a.layers[0] = Vector3(0, 0, 0)
		a.hip_turn = Quaternion(Vector3.FORWARD, -0.22 * smoothstep(-9.0, -2.0, s))
	if hz and s > 0.45:
		st = "espera"
		a.run_at(4.0)
		last_toe = 9.0
		_ump_pose(-1)
		_field_board(me, "X", false)
		done(-1.0, "PASSOU DIRETO PELA TÁBUA")
	elif not hz and s > 0.6:
		st = "espera"
		a.play("parado")
		_miss("PASSOU DO PONTO")


func _takeoff() -> void:
	var a := A()
	st = "voa"
	fly = 0.0
	hold = 0.0
	ang = 0.0
	phase_q = clampf(1.0 - absf(s + 0.25) / (1.6 - 0.18 * game_plan), 0.0, 1.0)
	p0 = a.position
	Sfx.play("passo", 1.0, 0.8)
	if hz:
		toe = s
		last_toe = toe
		if toe > 0.0:
			fault = "QUEIMOU POR %d cm" % maxi(1, int(ceilf(toe * 100.0)))
			hud.pop("PÉ NA PLASTICINA", Hud.CORAL)
		else:
			hud.pop("TÁBUA A %d cm" % int(-toe * 100.0), Hud.TEAL if toe > -0.12 else Hud.GOLD)
		_board_side = floori(rh.pos) % 2
		board_support(a, _board_side, 0.0, v)
		a.play_keys(_jump_keys(_board_side, 0 if kind == "triplo" else -1), {"blend": 0.1})
		ph_x = p0.x
		_launch(_ang_of(0.0))
		note("impulso pe %.2f v %.1f q %.2f" % [toe, v, q])
	elif kind == "altura":
		a.hip_turn = Quaternion.IDENTITY
		a.play_keys(FLOP, {"blend": 0.12})
	else:
		a.ik = {}
		phase_q = clampf(1.0 - absf(_plant_input + 0.3) / (1.9 - 0.21 * game_plan), 0.0, 1.0)
		hud.pop("ENCAIXE PERFEITO" if phase_q > 0.75 else ("BOM ENCAIXE" if phase_q > 0.4 else "ENCAIXE RUIM"), Hud.TEAL if phase_q > 0.75 else Hud.GOLD)
		Sfx.play("barra", 0.7)
		var pl: Dictionary = POLES[pole_i]
		last_e = clampf(0.6 * clampf(q, 0, 1) + 0.4 * phase_q + 0.45 * _extra_energy(), 0.0, 1.0)
		depth = clampf(0.6 + 0.45 * (_plant_input + 0.3) + float(pl["deep"]) + (q - 0.8) * 0.5, 0.15, 1.1)


# ------------------------------------------------------------------ distância e triplo

## Ângulo de saída pelo tempo de botão segurado. No triplo cada fase tem a sua faixa.
func _ang_of(hd: float) -> float:
	var u := clampf(hd / HOLD_W, 0.0, 1.0)
	return 13.0 + 17.0 * u if kind == "distancia" else 8.0 + 20.0 * u


func _ideal_ang() -> float:
	return 21.5 if kind == "distancia" else ([16.0, 17.0, 17.0][hopping] as float)


## Quanto da velocidade sobra ao trocar corrida por altura: subir demais custa caro.
func _ang_k(deg: float) -> float:
	if kind == "distancia":
		return 1.0576 - 0.0009 * (deg - 13.0) * (deg - 13.0)
	return 1.0 - 0.0013 * maxf(0.0, deg - 10.0) * maxf(0.0, deg - 10.0)


func _launch(deg: float) -> void:
	var r := deg_to_rad(deg)
	var vv := v * _ang_k(deg) * ef
	ang = deg
	v0 = Vector3(vv * cos(r) * 0.94, vv * sin(r) * 0.93, 0)
	# da altura do quadril em pé até o agachado na areia
	var drop := 0.42 if (kind == "distancia" or hopping == 2) else 0.05
	fly_len = (v0.y + sqrt(v0.y * v0.y + 2.0 * 9.81 * drop)) / 9.81


func _jump_keys(side := 0, step := -1) -> Array:
	var T := 0.86
	var keys := [
		[0.0, {"rot": Vector3(-6, 0, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(150, 20, 0), "el": 30.0, "ar": Vector3(-30, 20, 0), "er": 40.0, "tl": Vector3(-25, 2, 0), "kl": 12.0, "tr": Vector3(82, 2, 0), "kr": 85.0}],
		[T * 0.35, {"rot": Vector3(-12, 0, 0), "spine": Vector3(-16, 0, 0), "al": Vector3(172, 25, 0), "el": 15.0, "ar": Vector3(165, 25, 0), "er": 15.0, "tl": Vector3(-22, 5, 0), "kl": 70.0, "tr": Vector3(-10, 5, 0), "kr": 65.0}],
		[T * 0.72, {"rot": Vector3(8, 0, 0), "spine": Vector3(34, 0, 0), "al": Vector3(120, 12, 0), "el": 10.0, "ar": Vector3(120, 12, 0), "er": 10.0, "tl": Vector3(92, 6, 0), "kl": 40.0, "tr": Vector3(92, 6, 0), "kr": 40.0}],
		[T, {"rot": Vector3(-14, 0, 0), "spine": Vector3(48, 0, 0), "al": Vector3(70, 14, 0), "el": 8.0, "ar": Vector3(70, 14, 0), "er": 8.0, "tl": Vector3(104, 7, 0), "kl": 14.0, "tr": Vector3(104, 7, 0), "kr": 14.0}],
	]
	if step == 0 or step == 1:
		# No triplo o primeiro voo termina sobre o mesmo pé, o
		# segundo sobre o oposto. Só o último apresenta os dois pés.
		var left := step == 0
		keys[2][1].merge({"rot":Vector3(2,0,0),"spine":Vector3(6,0,0),
			"tl":Vector3(59 if left else -7,4,0),"kl":54.0,
			"tr":Vector3(-7 if left else 59,4,0),"kr":54.0},true)
		keys[3][1].merge({"rot":Vector3(2,0,0),"spine":Vector3(5,0,0),
			"tl":Vector3(23 if left else -9,4,0),"kl":22.0 if left else 62.0,
			"tr":Vector3(-9 if left else 23,4,0),"kr":62.0 if left else 22.0,
			"al":Vector3(44 if left else 112,17,0),"ar":Vector3(112 if left else 44,17,0),
			"el":62.0,"er":62.0},true)
	if side == 1:
		for key: Array in keys:
			var pose: Dictionary = key[1]
			for limb: String in ["t","k","a","e"]:
				var old: Variant = pose[limb+"l"]
				pose[limb+"l"] = pose[limb+"r"]
				pose[limb+"r"] = old
	return keys


func _land_keys() -> Array:
	return [[0.0, {"hip": Vector3(0, 0.52, -0.1), "rot": Vector3(-20, 0, 0), "spine": Vector3(50, 0, 0), "al": Vector3(70, 14, 0), "ar": Vector3(70, 14, 0), "tl": Vector3(112, 8, 0), "kl": 60.0, "tr": Vector3(112, 8, 0), "kr": 60.0}],
		[0.3, {"hip": Vector3(0, 0.24, 0.35), "rot": Vector3(5, 0, 0), "spine": Vector3(45, 0, 0), "al": Vector3(80, 20, 0), "ar": Vector3(80, 20, 0), "tl": Vector3(112, 10, 0), "kl": 125.0, "tr": Vector3(112, 10, 0), "kr": 125.0}],
		[1.1, {"hip": Vector3(0, 0.95, 0.75), "rot": Vector3(10, 0, 0), "spine": Vector3(10, 0, 0), "al": Vector3(20, 10, 0), "ar": Vector3(20, 10, 0), "tl": Vector3(20, 3, 0), "kl": 20.0, "tr": Vector3(-5, 3, 0), "kr": 10.0}]]


## Marcas na areia e som da queda.
func _sand_land(a: Athlete, x: float, v_in: Vector3) -> void:
	if pit != null and x >= px:
		pit.landing(a, Vector3(x, pit.position.y, Z), v_in)
		Sfx.play("bracada", 0.9, 0.6)
	if cursor != null:
		cursor.position.x = clampf(x, px, px + 9.5)


func _jump(dt: float) -> void:
	var a := A()
	fly += dt
	var last := kind == "distancia" or hopping == 2
	if fly < HOLD_W:
		# segurar o botão abre o ângulo desta fase
		if Ctl.held("a"):
			hold += dt
		_launch(_ang_of(hold))
	a.key_speed = 0.86 / maxf(fly_len, 0.2)
	if fly > HOLD_W and Ctl.hit("a"):
		if last:
			# queda: jogar os pés à frente na hora certa
			if land_q < -1.5:
				var e := (fly_len - fly) - 0.07
				land_q = -1.0 if e > 0.2 else clampf(1.0 - absf(e) / (0.13 * Sport.ease_k()), 0.0, 1.0)
				hud.pop("PÉS À FRENTE!" if land_q > 0.6 else ("QUEDA BOA" if land_q > 0.0 else ("CEDO DEMAIS: SENTOU" if land_q < 0.0 else "QUEDA TARDIA")), Hud.TEAL if land_q > 0.6 else (Hud.GOLD if land_q >= 0.0 else Hud.CORAL))
		elif fly > fly_len * 0.4:
			var e2 := absf(fly_len - fly)
			hop_q = clampf(1.0 - e2 / (0.2 * Sport.ease_k()), 0.0, 1.0)
			step2 = true
			hud.pop("APOIO PERFEITO" if hop_q > 0.7 else ("BOM APOIO" if hop_q > 0.3 else "CEDO"), Hud.TEAL if hop_q > 0.7 else Hud.GOLD)
	var y := v0.y * fly - 4.905 * fly * fly
	a.position = Vector3(ph_x + v0.x * fly, maxf(y, -0.02), Z)
	if fly <= 0.10 or a.ik.has("pe_e") or a.ik.has("pe_d") or a.hip_offset.y != 0.0:
		board_support(a, _board_side, -v0.x * fly, v0.x)
	if fly >= fly_len:
		if not last:
			# apoio: perde velocidade pela pancada (salto alto cai mais forte) e pelo tempo errado
			var vl := absf(v0.y - 9.81 * fly_len)
			var k := hop_q if step2 else 0.0
			phases.append(a.position.x - ph_x)
			note("fase %d ang %.1f v %.2f queda %.2f apoio %.2f" % [hopping, ang, v, vl, k])
			v *= 1.0 - 0.012 * vl * vl - 0.05 * (1.0 - k)
			hopping += 1
			step2 = false
			hop_q = 0.0
			hold = 0.0
			fly = 0.0
			a.position.y = 0.0
			ph_x = a.position.x
			Sfx.play("passo", 1.0, 0.7)
			if hopping == 2:
				_board_side = 1 - _board_side
			board_support(a, _board_side, 0.0, v)
			a.play_keys(_jump_keys(_board_side, hopping), {"blend": 0.09})
			_launch(_ang_of(0.0))
			return
		a.position.y = 0.0
		land_x = a.position.x
		phases.append(land_x - ph_x)
		st = "areia"
		fly = 0.0
		a.play_keys(_land_keys(), {"blend": 0.06})
		cam.shake = 0.35
		slow = 1.0
		# marca do calcanhar: com os pés bem à frente ganha-se até 22 cm; sentar para trás perde 20
		var heel := 0.2 + (0.22 * land_q if land_q >= 0.0 else (-0.2 if land_q > -1.5 else 0.0))
		_sand_land(a, land_x + heel, Vector3(v0.x, v0.y - 9.81 * fly_len, 0))
		var d := floorf((land_x + heel - BOARD) * 100.0) / 100.0
		if land_x < px:
			fault = "NÃO CHEGOU À AREIA"
		var info := ""
		if kind == "triplo" and phases.size() == 3:
			var tot := float(phases[0]) + float(phases[1]) + float(phases[2])
			info = "%s + %s + %s  (%d%% %d%% %d%%)" % [Sport.num(phases[0]), Sport.num(phases[1]), Sport.num(phases[2]), int(round(float(phases[0]) / tot * 100.0)), int(round(float(phases[1]) / tot * 100.0)), int(round(float(phases[2]) / tot * 100.0))]
		else:
			info = "%d° · tábua a %d cm" % [int(ang), int(absf(toe) * 100.0)]
		info += " · vento %s" % _wind_txt(wind_v)
		if wind_v > 2.0:
			info += " (acima de 2,0: não vale recorde)"
			_ventadas["%.2f" % d] = true
		elif _ventadas.has("%.2f" % d):
			_ventadas.erase("%.2f" % d)
		note("queda %.2f %s %s" % [d, fault, info])
		if fault != "":
			_ump_pose(-1)
			_field_board(me, "X", false)
			after(0.6, func() -> void:
				done(-1.0, fault)
				reacao(me, -1.0))
		else:
			_ump_pose(1)
			_field_board(me, Sport.num(d))
			after(0.6, func() -> void:
				done(d, info)
				reacao(me, d))
	elif fly > fly_len * 0.35 and last:
		slow = 0.55


# ------------------------------------------------------------------ rivais na areia

## Velocidade de saída para um voo de d metros num ângulo, caindo drop metros.
static func _v_for(d: float, deg: float, drop: float) -> float:
	var r := deg_to_rad(deg)
	var lo := 2.0
	var hi := 14.0
	for i in 18:
		var m := (lo + hi) * 0.5
		var vy := m * sin(r)
		if m * cos(r) * (vy + sqrt(vy * vy + 19.62 * drop)) / 9.81 < d:
			lo = m
		else:
			hi = m
	return (lo + hi) * 0.5


func _rival_turn(i: int) -> void:
	if fora_de_cena(i):
		rival_done(i, rival_mark(i), 0.0)
		return
	st = "entrada"
	_send_home(me)
	entra(i, Vector3(BOARD - 8.0, 0, Z), PI / 2, _ready_horizontal.bind(i))


func _ready_horizontal(i: int) -> void:
	if pit != null:
		pit.rake()
	st = "rival"
	var m := rival_mark(i)
	var foul := m < 0.0
	if foul:
		m = lerpf(float(span[0]), float(span[1]), rng.randf_range(0.2, 0.8))
	var t0 := rng.randf_range(0.01, 0.07) if foul else -rng.randf_range(0.01, 0.2)
	var D := m - 0.42 - t0
	var phs: Array = []
	if kind == "distancia":
		phs.append([D, 21.0 + rng.randfn(0.0, 1.5), 0.42])
	else:
		var r1 := 0.36 + rng.randfn(0.0, 0.012)
		var r2 := 0.295 + rng.randfn(0.0, 0.01)
		phs = [[D * r1, 16.0, 0.05], [D * r2, 15.0, 0.05], [D * (1.0 - r1 - r2), 19.0, 0.42]]
	rj = {"i": i, "x": BOARD - 8.0, "ph": -1, "phs": phs, "t": 0.0, "T": 0.0, "x0": 0.0, "vx": 9.0 * (0.87 if fem else 1.0), "vy": 0.0, "toe": t0, "foul": foul}
	wind_v = wind_now
	var a := ath[i]
	a.position = Vector3(BOARD - 8.0, 0, Z)
	a.rotation.y = PI / 2
	a.run_at(9.0)
	_field_board(i, "")
	_ump_pose(0)
	note("rival %s" % people[i]["pais"])


func _rival_h_step(dt: float) -> void:
	if rj.is_empty():
		return
	var k := 2.5 if Ctl.held("a") else 1.0
	var a := ath[int(rj["i"])]
	var ph := int(rj["ph"])
	if ph < 0:
		rj["x"] = float(rj["x"]) + float(rj["vx"]) * dt * k
		a.position.x = float(rj["x"])
		a.run_at(float(rj["vx"]))
		a.speed *= k
		var remaining := BOARD + float(rj["toe"]) - a.position.x
		var stance_gap := clampf(float(rj["vx"]) / (4.25 * a.manner.cadence), 1.5, 2.45)
		TrackCycle.sync_stride(a, 4.0 - remaining / stance_gap, dt)
		if remaining > 0.0:
			board_support(a, 0, remaining, float(rj["vx"]))
		if a.position.x >= BOARD + float(rj["toe"]):
			_rival_phase(a, 0, BOARD + float(rj["toe"]))
		return
	rj["t"] = float(rj["t"]) + dt * k
	var tt := float(rj["t"])
	if tt <= 0.10 or a.ik.has("pe_e") or a.ik.has("pe_d") or a.hip_offset.y != 0.0:
		board_support(a, 1 if ph == 2 else 0, -float(rj["vx"]) * tt, float(rj["vx"]))
	var T := float(rj["T"])
	a.key_speed = 0.86 * k / maxf(T, 0.2)
	a.position = Vector3(float(rj["x0"]) + float(rj["vx"]) * minf(tt, T), maxf(0.0, float(rj["vy"]) * tt - 4.905 * tt * tt), Z)
	if tt < T:
		return
	var phs: Array = rj["phs"]
	if ph + 1 < phs.size():
		Sfx.play("passo", 0.7, 0.7)
		_rival_phase(a, ph + 1, a.position.x)
		return
	# caiu na areia
	var i := int(rj["i"])
	var foul := bool(rj["foul"])
	var lx := a.position.x
	a.position.y = 0.0
	a.play_keys(_land_keys(), {"blend": 0.06, "speed": 1.6})
	_sand_land(a, lx + 0.42, Vector3(float(rj["vx"]), float(rj["vy"]) - 9.81 * T, 0))
	var m := floorf((lx + 0.42 - BOARD) * 100.0) / 100.0
	rj = {}
	_ump_pose(-1 if foul else 1)
	_field_board(i, "X" if foul else Sport.num(m), not foul)
	var was := float(standings()[0]["valor"])
	var nm := "%s %s" % [people[i]["pais"], people[i]["sobrenome"]]
	if not foul and m > was and round_n > 0:
		hud.pop("%s  %s  ·  NOVO LÍDER" % [nm, Sport.num(m)], Hud.GOLD)
		cheer(0.6)
	else:
		hud.pop("%s  %s" % [nm, "X  pé na plasticina" if foul else Sport.num(m)], Hud.CORAL if foul else Hud.WHITE)
	var fast := Ctl.held("a")
	rival_done(i, -1.0 if foul else m, 0.25 if fast else 0.6)
	after(0.2 if fast else 0.55, func() -> void:
		_send_home(i)
		reacao(i, -1.0 if foul else m))


func _rival_phase(a: Athlete, n: int, x: float) -> void:
	var p: Array = rj["phs"][n]
	var vv := _v_for(float(p[0]), float(p[1]), float(p[2]))
	var r := deg_to_rad(float(p[1]))
	rj["ph"] = n
	rj["t"] = 0.0
	rj["x0"] = x
	rj["vx"] = vv * cos(r)
	rj["vy"] = vv * sin(r)
	rj["T"] = (vv * sin(r) + sqrt(pow(vv * sin(r), 2.0) + 19.62 * float(p[2]))) / 9.81
	var side := 1 if n == 2 else 0
	a.position.x = x
	board_support(a, side, 0.0, float(rj["vx"]))
	a.play_keys(_jump_keys(side, n if kind == "triplo" else -1), {"blend": 0.105})
	a.key_speed = 0.86 / maxf(float(rj["T"]), 0.2) * (2.5 if Ctl.held("a") else 1.0)


# ------------------------------------------------------------------ altura

const FLOP := [
	[0.0, {"rot": Vector3(-10, 0, 0), "spine": Vector3(-6, 0, 0), "al": Vector3(160, 15, 0), "ar": Vector3(150, 15, 0), "tl": Vector3(-12, 2, 0), "kl": 6.0, "tr": Vector3(95, 0, 0), "kr": 100.0}],
	[0.25, {"rot": Vector3(-25, 120, 0), "spine": Vector3(-12, 0, 0), "al": Vector3(150, 30, 0), "ar": Vector3(120, 40, 0), "tl": Vector3(10, 4, 0), "kl": 30.0, "tr": Vector3(60, 5, 0), "kr": 80.0}],
	[0.45, {"rot": Vector3(-82, 176, 0), "spine": Vector3(-38, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(20, 25, 0), "ar": Vector3(20, 25, 0), "tl": Vector3(-14, 14, 0), "kl": 80.0, "tr": Vector3(-14, 14, 0), "kr": 80.0}],
	[0.62, {"rot": Vector3(-112, 180, 0), "spine": Vector3(-10, 0, 0), "head": Vector3(25, 0, 0), "al": Vector3(30, 50, 0), "ar": Vector3(30, 50, 0), "tl": Vector3(60, 10, 0), "kl": 30.0, "tr": Vector3(60, 10, 0), "kr": 30.0}],
	[0.95, {"rot": Vector3(-98, 180, 0), "spine": Vector3(25, 0, 0), "head": Vector3(30, 0, 0), "al": Vector3(20, 70, 0), "ar": Vector3(20, 70, 0), "tl": Vector3(92, 12, 0), "kl": 30.0, "tr": Vector3(92, 12, 0), "kr": 30.0}],
]


## Corpo no flop: sobe até reach (altura do quadril no ponto alto), passa e cai no colchão. Devolve true ao cair.
func _flop_body(a: Athlete, tt: float, reach: float, from: Vector3, dx: float) -> bool:
	var base := a.hip_h
	var top := reach + 0.1 - base
	var tup := 0.45
	var u := tt / tup
	var y := top * (1.0 - (1.0 - u) * (1.0 - u))
	if u > 1.0:
		y = top - 4.905 * pow(tt - tup, 2.0)
	var x := lerpf(0.0, dx, u) if u < 1.0 else dx + (tt - tup) * 3.0
	a.position = from + Vector3(x, y, 0)
	a.rotation.y = lerp_angle(a.rotation.y, PI / 2, 0.2)
	if a.position.y + base < 1.0 and u > 1.2:
		a.position.y = 1.0 - base
		return true
	return false


## O sarrafo fica ou cai. Raspando, treme e pode ficar.
func _bar_test(reach: float) -> bool:
	var m := reach - bar_h
	touched = m > -0.015 and m < 0.012
	var okk := m >= 0.012 or (touched and rng.randf() < 0.5)
	if not okk:
		bar_fall = true
		bar_vel = Vector3(1.2, 0.6, 0)
		Sfx.play("barra", 0.8, 1.4)
	elif touched:
		bar_shake = 1.0
		Sfx.play("barra", 0.4, 1.8)
	return okk


func _flop(dt: float) -> void:
	var a := A()
	fly += dt
	if fly < 0.26 and Ctl.held("a"):
		hold += dt
	var hold_q := clampf(1.0 - absf(hold - 0.2) / 0.16, 0.0, 1.0)
	# altura do quadril no ponto mais alto
	var reach := (1.92 if not fem else 1.605) + 0.2 * phase_q + 0.13 * hold_q + 0.2 * (q - 0.5) + 0.025 * (dom(me, "impulsao") + dom(me, "arqueio")) + byd(0.05, 0.0, -0.03) + float(ev["p"].get("sobe", 0.0))
	reach += 0.26 * _extra_energy()
	var u := fly / 0.45
	var down := _flop_body(a, fly, reach, p0, 1.0 - s)
	slow = 0.4 if u > 0.55 and u < 1.5 else 1.0
	if u >= 1.0 and not judged:
		judged = true
		reach_now = reach
		passed_now = _bar_test(reach)
		note("flop alcance %.3f sarrafo %.2f" % [reach, bar_h])
	if down:
		st = "colchao"
		Sfx.play("queda", 0.7)
		slow = 1.0
		_height_result(passed_now)


# ------------------------------------------------------------------ vara

func _carry(a: Athlete, remaining: float) -> void:
	var u := smoothstep(-7.0, -0.3, remaining)
	var hr := Vector3(lerpf(-0.28, -0.02, u), lerpf(0.95, a.hip_h + 1.02, u), lerpf(-0.25, 0.26, u))
	var start := a.transform * hr
	var forward := (a.basis * Vector3(0.20, 0.34, 1)).normalized()
	var dir := forward.slerp(start.direction_to(box), u).normalized()
	var span_m := lerpf(4.05 if fem else 4.30, start.distance_to(box), smoothstep(-1.6, -0.3, remaining))
	var hl := hr + a.basis.inverse() * dir * 0.52
	var w := smoothstep(0.0, 0.26, st_t) if a == A() else smoothstep(-1.0, -0.74, float(rj["t"]))
	a.ik = {"mao_d": {"pos": hr, "w": w}, "mao_e": {"pos": hl, "w": w}}
	a.grip = [1.0, 1.0]
	if draw_anim:
		_holder = a
		_pole_weight = w
		_plant = smoothstep(-1.6, -0.3, remaining)
		_pole_path = [start, start + dir * span_m]


## A mão resolve o último centímetro depois da inércia do tronco. A ponta
## continua presa à caixa na inversão e o apoio de baixo orienta a empunhadura.
func _after_pose(_dt: float) -> void:
	if _holder == null:
		return
	var palm_r := _holder.palm(1)
	var palm_l := _holder.palm(0)
	_holder = null
	if _pole_path.size() == 2:
		var from: Vector3 = _pole_path[0]
		var tip: Vector3 = _pole_path[1]
		var original := from.direction_to(tip)
		var axis := palm_r.direction_to(palm_l)
		var base := from.lerp(palm_r, _pole_weight)
		# Limita o braço de alavanca de pequenos desvios no início da passada.
		var follow := _pole_weight * minf(1.0, 0.21 / maxf(0.001, original.angle_to(axis)))
		var dir := original.lerp(axis, follow).normalized()
		tip = (base + dir * from.distance_to(tip)).lerp(tip, _plant)
		_draw_pole([base + tip.direction_to(base) * 0.30, tip])
		return
	var end := _pole_path.size() - 1
	# Ajusta a tangente de todo o terço superior, em vez de fazer um
	# cotovelo na fibra. A deformação se anula junto à caixa e na soltura.
	var top: Vector3 = _pole_path[end]
	var axis := palm_r.direction_to(palm_l)
	var arc := 0.0
	for j in range(end, 0, -1):
		var pt: Vector3 = _pole_path[j]
		var blend := _pole_weight * (1.0 - smoothstep(0.60, 1.95, arc))
		_pole_path[j] = pt.lerp(palm_r + axis * arc, blend)
		arc += pt.distance_to(_pole_path[j - 1])
	top = _pole_path[end]
	_pole_path.append(top + (top - _pole_path[end - 1]).normalized() * 0.30)
	_draw_pole(_pole_path)


func _draw_pole(pts: Array) -> void:
	var b := Build.new()
	b.color(Color("#ffd23d") if pole_i == 1 else (Color("#58c6ff") if pole_i == 0 else Color("#ff6a4e")), 0.35)
	b.tube(pts, 0.02, 7)
	pole.mesh = b.mesh()


## Corpo e vara no salto: apoio na caixa, vara que entorta e devolve, inversão e queda. Devolve a altura do quadril.
## dp = onde fica o ponto mais alto, medido da caixa.
func _vault_body(a: Athlete, tt_all: float, reach: float, dp: float) -> float:
	var T := 1.45
	var u := tt_all / T
	var L := reach * 0.84
	var hipw: Vector3
	var rig := {}
	var grip_pt := Vector3.ZERO
	var lower := Vector3.ZERO
	if u < 0.82:
		var k := u / 0.82
		var th := lerpf(deg_to_rad(38), deg_to_rad(91), smoothstep(0.0, 1.0, k))
		var bend := sin(PI * clampf(k * 1.05, 0, 1)) * 0.3
		var len := L * (1.0 - bend)
		# O encaixe começa onde terminou a corrida. A vara arqueia à frente
		# do atleta em vez de puxar o quadril vários metros para trás.
		var plant := smoothstep(0.0, 0.50, k)
		var arm_x := p0.x + 0.26 - box.x
		var arm_y := a.hip_h + 1.02
		var carry_x := lerpf(arm_x, -0.12, 1.0 - pow(1.0 - k, 1.65))
		grip_pt = box + Vector3(lerpf(carry_x, maxf(arm_x, -cos(th) * len), plant), lerpf(arm_y + 0.72 * k, sin(th) * len, plant), 0)
		var inv := smoothstep(0.35, 0.95, k)
		var rot := lerpf(5.0, -168.0, inv)
		# quadril pendurado das mãos: vai de baixo para cima
		var ha := lerpf(-1.02, 0.72, smoothstep(0.3, 1.0, k))
		hipw = grip_pt + Vector3(lerpf(-0.26, 0.12, k) - 0.25 * sin(PI * inv), ha, 0)
		var tuck := sin(PI * inv)
		rig = {"rot": Vector3(rot, 0, 0), "spine": Vector3(28 * tuck, 0, 0), "tl": Vector3(lerpf(-10, 30, k) + 85 * tuck, 3, 0), "kl": lerpf(8, 4, k) + 35 * tuck, "tr": Vector3(lerpf(70, 20, k) + 60 * tuck, 3, 0), "kr": lerpf(80, 4, k)}
		var mid := box.lerp(grip_pt, 0.5) + Vector3(-sin(th) * 0.4, -0.2, 0).normalized() * bend * L * 1.15
		var pts: Array = []
		for i in 13:
			var w := i / 12.0
			pts.append(box * (1 - w) * (1 - w) + mid * 2 * w * (1 - w) + grip_pt * w * w)
		# Segunda mão a 52 cm pelo arco, sem usar a corda reta da vara dobrada.
		var left := 0.52
		lower = grip_pt
		for j in range(11, -1, -1):
			var step := lower.distance_to(pts[j])
			if step >= left:
				lower = lower.move_toward(pts[j], left)
				break
			lower = pts[j]
			left -= step
		if draw_anim:
			_holder = a
			_pole_weight = 1.0 - smoothstep(0.71, 0.82, u)
			_pole_path = pts
	else:
		var tt := (u - 0.82) * T
		var top := reach + 0.12
		var start := L + 0.72
		var tup := 0.3
		var y := top - (top - start) * pow(1.0 - minf(tt / tup, 1.0), 2.0)
		if tt > tup:
			y = top - 4.905 * pow(tt - tup, 2.0)
		hipw = box + Vector3(lerpf(0.1, dp, minf(tt / tup, 1)) + maxf(0, tt - tup) * 1.5, y, 0)
		var over := smoothstep(0.0, tup * 1.2, tt)
		var fall := smoothstep(tup * 1.3, tup + 0.75, tt)
		# por cima da barra de barriga para baixo, depois cai de costas
		rig = {"rot": Vector3(lerpf(lerpf(-168, -262, over), -450, fall), 0, 0), "spine": Vector3(lerpf(10, 40, over) - 30 * fall, 0, 0), "tl": Vector3(lerpf(10, 60, over), 4, 0), "kl": 10.0 + 40 * fall, "tr": Vector3(lerpf(10, 60, over), 4, 0), "kr": 10.0 + 40 * fall,
			"al": Vector3(lerpf(120, 60, over), 20 + 40 * fall, 0), "ar": Vector3(lerpf(120, 60, over), 20 + 40 * fall, 0), "el": 20.0, "er": 20.0}
		# a vara cai para trás
		var pa := lerpf(PI / 2, PI * 0.85, clampf(tt * 0.9, 0, 1))
		_draw_pole([box, box + Vector3(cos(pa), sin(pa), 0) * (L + 0.3)])
	a.position = Vector3(hipw.x, hipw.y - a.hip_h, hipw.z)
	a.rotation.y = PI / 2
	if u < 0.82:
		var inv2 := a.transform.affine_inverse()
		var weight := 1.0 - smoothstep(0.70, 0.82, u)
		rig["hr"] = inv2 * grip_pt
		rig["hl"] = inv2 * lower
		a.ik = {"mao_d": {"pos": rig["hr"], "w": weight}, "mao_e": {"pos": rig["hl"], "w": weight}}
	else:
		a.ik = {}
		a.grip = [0.1, 0.1]
	a.set_rig(rig, 0.12)
	return hipw.y


func _vault(dt: float) -> void:
	var a := A()
	fly += dt
	var T := 1.45
	var u := fly / T
	var ring_t := 0.72
	if not step2 and u > 0.3 and Ctl.hit("a"):
		step2 = true
		_push_time = fly
		hop_q = clampf(1.0 - absf(u - ring_t) / (0.2 * Sport.ease_k()), 0.0, 1.0)
		hud.pop("IMPULSÃO PERFEITA" if hop_q > 0.75 else ("BOA IMPULSÃO" if hop_q > 0.35 else "FORA DE HORA"), Hud.TEAL if hop_q > 0.75 else Hud.GOLD)
	var hq := hop_q if step2 else 0.0
	var pl: Dictionary = POLES[pole_i]
	# vara dura sem energia não dobra: devolve o atleta
	var lack := maxf(0.0, float(pl["need"]) - last_e)
	var dx := depth - float(POSTS[post_i])
	var reach := (4.47 if not fem else 3.38) + 0.55 * phase_q + 1.0 * (q - 0.5) + 0.42 * hq + 0.06 * (dom(me, "encaixe") + dom(me, "inversao")) + byd(0.12, 0.0, -0.08) + float(pl["bonus"]) - lack * 2.6 + float(ev["p"].get("sobe", 0.0))
	reach += 0.85 * _extra_energy()
	var eff := reach - 1.6 * dx * dx
	# A nota fica definida ao apertar. O empurrão se distribui pela extensão dos braços.
	var lift := 0.42 * hq * (1.0 - smoothstep(0.0, 0.16, fly - _push_time))
	var hy := _vault_body(a, fly, reach - lift, depth)
	slow = 0.5 if u > 0.7 and u < 1.15 else 1.0
	if (u - 0.82) * T > 0.3 and not judged:
		judged = true
		last_dx = dx
		reach_now = eff
		passed_now = _bar_test(eff)
		note("vara alcance %.2f efetivo %.2f sarrafo %.2f dx %.2f energia %.2f" % [reach, eff, bar_h, dx, last_e])
	if hy < 1.05 and u > 1.0:
		st = "colchao"
		a.position.y = 1.0 - a.hip_h
		slow = 1.0
		Sfx.play("queda", 0.8)
		if not passed_now and lack > 0.02:
			hud.say("A VARA NÃO DOBROU", "Faltou corrida para a vara %s" % str(pl["n"]).to_lower(), Hud.CORAL, 2.0)
		elif not passed_now and absf(dx) > 0.12:
			hud.say("DERRUBOU NA %s" % ("SUBIDA" if dx > 0 else "DESCIDA"), "O ponto alto ficou %s do sarrafo: %s os postes" % ["depois" if dx > 0 else "antes", "afaste" if dx > 0 else "aproxime"], Hud.CORAL, 2.4)
		_height_result(passed_now)


# ------------------------------------------------------------------ altura e vara: regras

func _miss(n: String) -> void:
	hud.say(n, "", Hud.CORAL, 1.6)
	_height_result(false)


## Fim das alturas. Empate no ouro depois de contar as falhas: salto de desempate, uma tentativa por altura, a partir da
## próxima acima da que todos passaram; sobe se mais de um passa, desce se todos caem (2 cm na altura, 5 na vara).
func _fecha_alturas(wait: float) -> void:
	var rows := _height_rows(true)
	if OS.has_environment("EMPATE"):
		# conferência: o jogador empata com o líder
		var lider: Dictionary = hs[index_of(rows[0]["p"])]
		for k: String in ["best", "fb", "ft"]:
			hs[me][k] = lider[k]
		rows = _height_rows(true)
	var top := float(rows[0]["valor"])
	var l: Array = []
	if top > 0.0 and not ev["p"].has("tent") and bool((ev.get("fase", {}) as Dictionary).get("final", true)):
		for x: Dictionary in rows:
			if absf(float(x["valor"]) - top) < 0.0000005:
				l.append(index_of(x["p"]))
	if l.size() < 2:
		finish(rows, wait)
		return
	bar_h = _next_h(float(hs[int(l[0])]["best"]))
	dz = {"l": l, "k": 0, "ok": {}, "fila": l.duplicate()}
	var nomes := " e ".join(l.map(func(i: int) -> String: return "você" if i == me else str(people[i]["sobrenome"])))
	note("desempate entre %s em %.2f" % [nomes, bar_h])
	if not l.has(me):
		# decidido longe do jogador
		while (dz["l"] as Array).size() > 1:
			for i: int in dz["l"]:
				dz["ok"][i] = _clears_bar(i)
			_dz_conta()
		var v: int = dz["l"][0]
		hud.say("OURO NO DESEMPATE", "%s passa %s m e vence %s" % [str(people[v]["sobrenome"]), Sport.num(bar_h), nomes], Hud.GOLD, 3.0)
		finish(_height_rows(true), wait + 1.8)
		return
	st = "espera"
	hud.say("EMPATE NO OURO", "Desempate em %s m: uma tentativa por altura" % Sport.num(bar_h), Hud.GOLD, 2.8)
	cheer(0.8)
	after(2.8, _dz_next)


func _dz_next() -> void:
	if phase != "play":
		return
	var f: Array = dz["fila"]
	if f.is_empty():
		_dz_conta()
		var l: Array = dz["l"]
		if l.size() == 1:
			var v: int = l[0]
			if v == me:
				cheer(1.0)
			hud.say("OURO NO DESEMPATE", "Você vence na altura de decisão!" if v == me else "%s fica com o ouro" % str(people[v]["sobrenome"]), Hud.GOLD, 2.6)
			finish(_height_rows(true), 2.6)
			return
		hud.say("CONTINUA EMPATADO", "Sarrafo em %s m" % Sport.num(bar_h), Hud.WHITE, 1.8)
		_reset_bar()
		after(1.6, _dz_next)
		return
	var i: int = f.pop_front()
	_reset_bar()
	if i == me:
		_v_me()
	else:
		_v_rival(i)


## Fecha uma altura do desempate: quem passou segue, e o sarrafo sobe ou desce.
func _dz_conta() -> void:
	var passou: Array = []
	for i: int in dz["l"]:
		if bool(dz["ok"].get(i, false)):
			passou.append(i)
	dz["k"] = int(dz["k"]) + 1
	var passo := 0.02 if kind == "altura" else 0.05
	if passou.size() > 0:
		for i: int in passou:
			hs[i]["je"] = int(dz["k"])
		dz["l"] = passou
	elif int(dz["k"]) > 9:
		# ninguém passa há muito tempo: fica com quem saltou melhor no dia
		(dz["l"] as Array).sort_custom(func(a: int, b: int) -> bool: return float(hs[a]["alc"]) > float(hs[b]["alc"]))
		hs[dz["l"][0]]["je"] = int(dz["k"])
		dz["l"] = [dz["l"][0]]
	if (dz["l"] as Array).size() > 1:
		bar_h = snappedf(bar_h + (passo if passou.size() > 0 else -passo), 0.01)
	dz["ok"] = {}
	dz["fila"] = (dz["l"] as Array).duplicate()


## Conta o resultado de uma tentativa de alguém na altura atual.
func _score(i: int, okk: bool) -> void:
	if not dz.is_empty():
		dz["ok"][i] = okk
		return
	var h: Dictionary = hs[i]
	if okk:
		h["fb"] = str(h["now"]).count("x")
		h["best"] = bar_h
		h["now"] = str(h["now"]) + "o"
		h["done"] = true
		h["fh"] = 0
	else:
		h["now"] = str(h["now"]) + "x"
		h["fh"] = int(h["fh"]) + 1
		h["ft"] = int(h["ft"]) + 1
		if int(h["fh"]) >= 3:
			h["out"] = true


func _height_result(okk: bool) -> void:
	acting = false
	fly = 0.0
	_score(me, okk)
	_ump_pose(1 if okk else -1)
	if okk:
		hud.say(Sport.num(bar_h) + " m", "TOCOU E FICOU!" if touched else "PASSOU!", Hud.GOLD, 2.0)
		cheer(clampf(inverse_lerp(float(span[0]), float(span[1]), bar_h) + 0.3, 0.3, 1.0))
		Sfx.play("perfeito", 0.6)
		_field_board(me, "PASSOU")
	else:
		if hud._msgs.is_empty():
			hud.say("TOCOU E CAIU" if touched else "DERRUBOU", ("%dª falha seguida%s" % [int(hs[me]["fh"]), " · fim da prova para você" if bool(hs[me]["out"]) else ""]) if dz.is_empty() else "Agora é torcer contra", Hud.CORAL, 2.0)
		Sfx.aww(0.7)
		_field_board(me, "FALHOU", false)
	_deixa_colchao(me, okk)
	after(3.1 if not ev["p"].has("tent") else 2.3, _v_next)


## Quem caiu no colchão se levanta em cima dele e só então reage: ao sarrafo que ficou ou ao que caiu junto.
func _deixa_colchao(i: int, okk: bool) -> void:
	var nota := -0.7
	if okk:
		var alto := clampf(inverse_lerp(float(span[0]), float(span[1]), bar_h), 0.0, 1.0)
		nota = 1.0 if _alive().size() <= 2 else lerpf(0.35, 0.95, alto)
	elif bool(hs[i]["out"]):
		nota = -1.0
	after(0.42, func() -> void:
		var a := ath[i]
		a.ik = {}
		a.layers = {}
		a.muda_base(Vector3(a.position.x, 0.66 if kind == "altura" else 0.75, a.position.z), a.rotation.y)
		a.ergue(1.15))
	after(1.62, func() -> void: Reage.lance(ath[i], nota))


## Começa uma altura: quem ainda não chegou na sua altura de entrada passa.
func _v_height_start() -> void:
	for i in people.size():
		var h: Dictionary = hs[i]
		h["now"] = ""
		h["done"] = bool(h["out"])
		if not bool(h["out"]) and bar_h < float(h["entry"]) - 0.001:
			h["now"] = "-"
			h["done"] = true
	v_round = 0
	_reset_bar()
	note("altura %.2f" % bar_h)
	_v_round_start()


func _v_round_start() -> void:
	vq = []
	for i: int in vorder:
		if not bool(hs[i]["out"]) and not bool(hs[i]["done"]):
			vq.append(i)
	_v_next()


func _v_next() -> void:
	if phase != "play":
		return
	if not dz.is_empty():
		_dz_next()
		return
	if vq.is_empty():
		v_round += 1
		var more := false
		for i in people.size():
			more = more or (not bool(hs[i]["out"]) and not bool(hs[i]["done"]))
		if v_round >= 3 or not more:
			_v_height_end()
		else:
			_v_round_start()
		return
	var i: int = vq.pop_front()
	if i == me:
		_v_me()
	else:
		_v_rival(i)


## Quem ainda está na prova.
func _alive() -> Array:
	var l: Array = []
	for i in people.size():
		if not bool(hs[i]["out"]):
			l.append(i)
	return l


func _v_me() -> void:
	st = "escolhe"
	st_t = 0.0
	_send_home(me)
	_field_board(me, "")
	var alone := _alive().size() == 1
	var first := str(hs[me]["now"]) == ""
	var o1 := ["SALTAR", "PASSAR"]
	var d1 := ["Tenta esta altura.", "Guarda as pernas: vai direto para a próxima altura" + (", levando as %d falhas seguidas." % int(hs[me]["fh"]) if int(hs[me]["fh"]) > 0 else ".")]
	if ev["p"].has("tent"):
		if float(hs[me]["best"]) > 0.0:
			o1.append("ENCERRAR")
			d1.append("Fica com %s m e guarda as pernas para a próxima prova." % Sport.num(float(hs[me]["best"])))
	elif alone and float(hs[me]["best"]) > 0.0:
		o1.append("ENCERRAR")
		d1.append("Você já venceu. Para por aqui com a marca que tem.")
	if not dz.is_empty():
		o1 = ["SALTAR"]
		d1 = ["Uma tentativa só. Quem passar sozinho leva o ouro."]
	var rows: Array = [{"t": "DESEMPATE" if not dz.is_empty() else ("NESTA ALTURA" if first else "DEPOIS DA FALHA"), "o": o1, "s": 0, "d": d1}]
	if kind == "vara":
		var pn: Array = []
		var pd: Array = []
		for p: Dictionary in POLES:
			pn.append(p["n"])
			pd.append(p["d"])
		rows.append({"t": "VARA", "o": pn, "s": pole_i, "d": pd})
		rows.append({"t": "POSTES", "o": ["PERTO · 40 cm", "MEIO · 60 cm", "LONGE · 80 cm"], "s": post_i,
			"d": ["Para quem chega curto: o ponto alto fica logo depois da caixa.", "Posição padrão.", "Para quem entra fundo: encaixe tardio, vara mole ou corrida forte."]})
	menu_open(rows, _v_chosen, "%s m  ·  VALE O OURO" % Sport.num(bar_h) if not dz.is_empty() else "%s m  ·  FALHAS SEGUIDAS %d DE 3" % [Sport.num(bar_h), int(hs[me]["fh"])])


func _v_chosen(sel: Array) -> void:
	if kind == "vara":
		pole_i = int(sel[1])
		post_i = int(sel[2])
	match int(sel[0]):
		1:
			hs[me]["now"] = str(hs[me]["now"]) + "-"
			hs[me]["done"] = true
			hud.pop("PASSOU A VEZ EM %s" % Sport.num(bar_h), Hud.WHITE)
			st = "espera"
			after(0.5, _v_next)
		2:
			hs[me]["out"] = true
			hs[me]["done"] = true
			st = "espera"
			after(0.3, _v_next)
		_:
			acting = true
			attempt += 1
			_begin(attempt)


## A entrada leva à aproximação. Os últimos passos ganham velocidade antes da impulsão.
## A chamada veloz amplia a variação da altura. É menos segura
## nas barras fáceis, mas pode salvar um salto acima da melhor marca.
func _clears_bar(i: int) -> bool:
	var spread := (0.022 if kind == "altura" else 0.06) * (1.0 + 0.23 * athlete_plan(i))
	# terceira tentativa ou desempate: a frieza entra na conta
	decisivo = 1.0 if int(hs[i]["fh"]) >= 2 or not dz.is_empty() else 0.4
	var alc: float = float(hs[i]["alc"]) - (0.02 if kind == "altura" else 0.06) * (1.0 - nervo(i)) * 8.0 - spread * 0.25 * float(dz.get("k", 0))
	return rng.randf() < 1.0 / (1.0 + exp((bar_h - alc) / spread))


func _v_rival(i: int) -> void:
	if ev["p"].has("cena") and not (int(ev["p"]["cena"][0]) == i and str(hs[i]["now"]).count("x") == 2):
		# combinada: só a última chance do rival direto vai ao ar
		_score(i, _clears_bar(i))
		after(0.0, _v_next)
		return
	if dz.is_empty() and v_round == 0 and not ev["p"].has("cena") and bar_h < float(hs[i]["alc"]) - (0.045 if kind == "altura" else 0.14):
		# altura folgada para ele: sai só no placar, como na transmissão
		var foi := _clears_bar(i)
		_score(i, foi)
		hud.pop("%s %s  %s  %s" % [people[i]["pais"], people[i]["sobrenome"], Sport.num(bar_h), "O" if foi else "X"], Hud.WHITE if foi else Hud.CORAL)
		after(0.45, _v_next)
		return
	st = "entrada"
	_send_home(me)
	if pole != null:
		pole.mesh = null
	var okk := _clears_bar(i)
	var reach := bar_h + (rng.randf_range(0.03, 0.14) if okk else -rng.randf_range(0.03, 0.14)) * (1.0 if kind == "altura" else 2.5)
	_reset_bar()
	_ump_pose(0)
	var a := ath[i]
	a.ik = {}
	a.layers = {}
	rj = {"i": i, "t": -1.0, "reach": reach, "ok": okk, "judged": false}
	if kind == "altura":
		rj["from"] = Vector3(BOARD - 0.3, 0, Z + rng.randf_range(-0.5, 0.5))
		rj["lead"] = Vector3(2.75, 0, 2.75)
		entra(i, rj["from"] - rj["lead"], PI * 0.25, _ready_vertical.bind(i))
	else:
		rj["dp"] = float(POSTS[post_i]) + rng.randf_range(-0.1, 0.1)
		rj["from"] = Vector3(_plant_mark(), 0, Z)
		rj["lead"] = Vector3(4.6, 0, 0)
		entra(i, rj["from"] - rj["lead"], PI / 2, _ready_vertical.bind(i))


func _ready_vertical(i: int) -> void:
	st = "rival"
	var okk := bool(rj["ok"])
	_field_board(i, "DESEMPATE" if not dz.is_empty() else "%dª TENTATIVA" % (str(hs[i]["now"]).count("x") + 1))
	note("rival %s %.2f %s" % [people[i]["pais"], bar_h, "o" if okk else "x"])


func _rival_v_step(dt: float) -> void:
	if rj.is_empty():
		return
	var k := 2.5 if Ctl.held("a") else 1.0
	var i := int(rj["i"])
	var a := ath[i]
	rj["t"] = float(rj["t"]) + dt * k
	var tt := float(rj["t"])
	if tt < 0.0:
		var u := 1.0 + tt
		var lead: Vector3 = rj["lead"]
		a.position = rj["from"] - lead * (1.0 - u * u)
		a.run_at(2.0 * u * lead.length())
		a.speed *= k
		if kind == "vara":
			_carry(a, -0.3 - lead.x * (1.0 - u * u))
		return
	if tt - dt * k < 0.0:
		a.ik = {}
		p0 = rj["from"]
		if kind == "altura":
			a.play_keys(FLOP, {"blend": 0.13})
	var down := false
	var top := false
	if kind == "altura":
		a.key_speed = k
		down = _flop_body(a, tt, float(rj["reach"]), rj["from"], 1.3)
		top = tt >= 0.45
	else:
		down = _vault_body(a, tt, float(rj["reach"]), float(rj["dp"])) < 1.05 and tt > 1.45
		top = (tt / 1.45 - 0.82) * 1.45 > 0.3
	if top and not bool(rj["judged"]):
		rj["judged"] = true
		if not bool(rj["ok"]):
			bar_fall = true
			bar_vel = Vector3(1.2, 0.6, 0)
			Sfx.play("barra", 0.5, 1.4)
	if not down:
		return
	var okk := bool(rj["ok"])
	rj = {}
	a.position.y = 1.0 - a.hip_h
	Sfx.play("queda", 0.4)
	_score(i, okk)
	_ump_pose(1 if okk else -1)
	_field_board(i, "PASSOU" if okk else "FALHOU", okk)
	var nm := "%s %s" % [people[i]["pais"], people[i]["sobrenome"]]
	hud.pop("%s  %s  %s" % [nm, Sport.num(bar_h), "O" if okk else ("X · ELIMINADO" if bool(hs[i]["out"]) and dz.is_empty() else "X")], Hud.WHITE if okk else Hud.CORAL)
	var fast := Ctl.held("a")
	if fast:
		after(0.15, func() -> void:
			_send_home(i)
			_v_next())
		return
	_deixa_colchao(i, okk)
	after(2.5, func() -> void:
		var pose := ath[i]
		_send_home(i)
		Reage.lance(pose, 0.8 if okk else -0.6)
		_v_next())


## Alturas que o jogador não vê (depois de sair da prova): os que restam seguem até caírem.
func _sim_rest() -> void:
	var guard := 0
	while _alive().size() > 0 and guard < 40:
		guard += 1
		for i: int in _alive():
			var h: Dictionary = hs[i]
			if bar_h < float(h["entry"]) - 0.001:
				continue
			h["now"] = ""
			for k in 3:
				var okk := _clears_bar(i)
				_score(i, okk)
				if okk or bool(h["out"]):
					break
		bar_h = _next_h(bar_h)


func _v_height_end() -> void:
	var al := _alive()
	if al.is_empty():
		_fecha_alturas(1.2)
		return
	if not al.has(me):
		# o jogador saiu: os outros decidem as medalhas sem ele ver
		bar_h = _next_h(bar_h)
		_sim_rest()
		_fecha_alturas(1.6)
		return
	bar_h = _next_h(bar_h)
	if ev.has("rm") and bar_h > float(ev["rm"]) + float(ev["p"]["passo"]) * 2.0:
		_fecha_alturas(1.2)
		return
	if al.size() == 1 and float(hs[me]["best"]) > 0.0:
		hud.say("SÓ VOCÊ CONTINUA", "Cada altura ainda vale pontos." if ev["p"].has("tent") else "O ouro é seu. Suba o sarrafo enquanto quiser.", Hud.GOLD, 2.2)
	_v_height_start()


## Classificação: maior altura; empate decide por menos falhas na altura da marca e depois no total.
func _height_rows(final := false) -> Array:
	var rows: Array = []
	for i in people.size():
		if i >= hs.size():
			rows.append({"p": people[i], "valor": 0.0, "txt": "–"})
			continue
		var h: Dictionary = hs[i]
		var b := float(h["best"])
		var txt := Sport.num(b) if b > 0.0 else ("sem marca" if final else "–")
		if not final:
			if str(h["now"]) != "":
				txt += "  " + str(h["now"])
			if bool(h["out"]):
				txt += "  fora"
		rows.append({"p": people[i], "valor": b - int(h["fb"]) * 0.0001 - int(h["ft"]) * 0.000001 + int(h.get("je", 0)) * 0.00000001, "txt": txt})
	return Sport.rank(rows)


# ------------------------------------------------------------------ câmera e grafismo

func _cams() -> void:
	var a := A()
	var p := a.position
	if st == "rival" and not rj.is_empty():
		var rp := ath[int(rj["i"])].position
		if hz:
			var x := maxf(rp.x, BOARD - 2.0)
			cam.to(Vector3(x + 2.6, 2.4, Z + 8.5), Vector3(x + 1.2, 0.9, Z), 46, 5.0)
		elif float(rj["t"]) < -0.15:
			cam.to(rp + Vector3(1.8, 2.1, 6.4), rp + Vector3(1.5, 1.1, 0), 48, 5.0)
		elif kind == "altura":
			cam.to(Vector3(BOARD - 3.6, 2.6, Z + 7.0), Vector3(BOARD + 1.0, 1.5, Z), 44, 3.0)
		else:
			cam.to(Vector3(BOARD - 5.5, 3.4, Z + 11.0), Vector3(BOARD + 0.8, 3.4, Z), 46, 3.0)
	elif st == "rival" or st == "escolhe" or (st == "espera" and not hz):
		if hz:
			pass
		elif kind == "altura":
			cam.to(Vector3(BOARD - 5.5, 2.8, Z + 8.0), Vector3(BOARD + 1.0, 1.4, Z - 1.0), 46, 3.0)
		else:
			cam.to(Vector3(BOARD - 6.5, 3.2, Z + 11.5), Vector3(BOARD + 0.8, 3.0, Z - 1.0), 46, 3.0)
	elif st == "prepara":
		cam.to(p + Vector3(-4.6, 2.2, 3.0), p + Vector3(4.0, 1.0, 0), 46, 3.0)
	elif st == "corre":
		var u := smoothstep(-20.0, -2.0, s)
		if kind == "altura":
			cam.to(Vector3(BOARD - 7.5, 2.4, Z + 9.5), Vector3(lerpf(p.x, BOARD, 0.5), 1.3, lerpf(p.z, Z, 0.5)), 44, 3.0)
		else:
			cam.to(p + Vector3(lerpf(-5.2, 3.2, u), lerpf(2.3, 1.9, u), lerpf(3.2, 6.6, u)), p + Vector3(lerpf(4.0, 1.6, u), 1.0, 0), 46, 4.0)
	elif hz:
		var x := maxf(p.x, BOARD)
		if st == "areia" or st == "espera":
			cam.to(Vector3(x + 3.2, 1.5, Z + 4.4), Vector3(x + 0.2, 0.7, Z), 40, 3.0)
		else:
			cam.to(Vector3(x + 1.8, 1.7, Z + 6.6), Vector3(x + 0.8, 1.0, Z), 46, 7.0)
	elif kind == "altura":
		cam.to(Vector3(BOARD - 2.4, 2.3, Z + 5.0), Vector3(BOARD + 0.9, 1.55, Z), 44, 4.0)
	else:
		var y := p.y + a.hip_h
		cam.to(Vector3(BOARD - 4.8, 2.0 + y * 0.4, Z + 8.5), Vector3(BOARD + 0.6, maxf(1.4, y * 0.85), Z), 46, 5.0)


func _wind_txt(w: float) -> String:
	return "%s%s m/s" % ["+" if w >= 0.0 else "", Sport.num(w, 1)]


func _wind_hud(h: Hud, w: float) -> void:
	var cx := h.W * 0.5
	h.slab(Rect2(cx - 190, 44, 380, 50), Color(Hud.NAVY, 0.88), 12)
	h.text(Vector2(cx - 60, 69), "VENTO " + _wind_txt(w), 25, Hud.WHITE, "texto_forte")
	h.text(Vector2(cx + 118, 69), "A FAVOR" if w > 0.3 else ("CONTRA" if w < -0.3 else "NULO"), 21, (Hud.TEAL if w <= 2.0 else Hud.GOLD) if w > 0.3 else (Hud.CORAL if w < -0.3 else Hud.DIM), "texto_forte")


## Desenho da tábua vista de cima, com o lugar do pé de impulso (previsto ou o da última tentativa).
func _board_hud(h: Hud, at: float, live: bool) -> void:
	var w := 420.0
	var x0 := h.W * 0.5 - w * 0.5
	var y := h.H - 232.0
	var m2p := w / 1.2                       # de -0,90 m a +0,30 m
	var bx := x0 + 0.9 * m2p
	h.slab(Rect2(x0 - 14, y - 30, w + 28, 64), Color(Hud.NAVY, 0.85), 10)
	h.draw_rect(Rect2(x0, y - 12, w, 30), Color("#c2452f"))
	h.draw_rect(Rect2(bx - 0.2 * m2p, y - 12, 0.2 * m2p, 30), Color.WHITE)
	h.draw_rect(Rect2(bx, y - 12, 0.1 * m2p, 30), Color("#8a4426"))
	var fx := x0 + clampf(at + 0.9, 0.0, 1.2) * m2p
	var good := at <= 0.0 and at > -0.2
	var colr := Hud.TEAL if good else (Hud.CORAL if at > 0.0 else Hud.GOLD)
	h.draw_rect(Rect2(fx - 26, y - 7, 26, 20), colr)
	h.draw_colored_polygon(PackedVector2Array([Vector2(fx, y - 7), Vector2(fx + 8, y + 3), Vector2(fx, y + 13)]), colr)
	var txt := ("PÉ PREVISTO: " if live else "ÚLTIMO PÉ: ") + ("%d cm depois da tábua" % int(ceilf(at * 100.0)) if at > 0.0 else "%d cm antes da borda" % int(-at * 100.0))
	h.text(Vector2(h.W * 0.5, y - 44), txt, 21, colr, "texto_forte", 0, 5)


func _hud(h: Hud) -> void:
	if phase != "play":
		if phase == "fim":
			h.board(str(ev["prova"]), results)
		return
	if not hz:
		h.board(str(ev["prova"]), _height_rows(), 48.0, 48.0, 8, 430.0)
		h.clock(Sport.num(bar_h) + " m", "DESEMPATE · uma tentativa" if not dz.is_empty() else "Falhas seguidas: %d de 3" % (int(hs[me]["fh"]) if me < hs.size() else 0))
	else:
		draw_board(h)
	if st == "entrada":
		h.hint("Segure {a} para acelerar a entrada", h.H - 50, 22)
	elif st == "escolhe":
		menu_draw(h)
		if kind == "vara" and reach_now > 0.0:
			var where := "em cima" if absf(last_dx) < 0.1 else ("%d cm depois" % int(last_dx * 100) if last_dx > 0 else "%d cm antes" % int(-last_dx * 100))
			h.hint("Último salto: ponto alto %s do sarrafo" % where, 122, 22)
	elif st == "prepara":
		_wind_hud(h, wind_now)
		var mt := "MARCA DE CORRIDA: %s" % ("no lugar de sempre" if absf(mark_off) < 0.005 else ("%d cm mais %s da tábua" % [int(round(absf(mark_off) * 100.0)), "perto" if mark_off > 0 else "longe"]))
		h.slab(Rect2(h.W * 0.5 - 330, h.H - 150, 660, 46), Color(Hud.NAVY, 0.9), 12)
		h.text(Vector2(h.W * 0.5, h.H - 127), mt, 25, Hud.GOLD if absf(mark_off) > 0.005 else Hud.WHITE, "texto_forte")
		if last_toe < 8.0:
			_board_hud(h, last_toe, false)
		elif last_toe > 8.9:
			h.text(Vector2(h.W * 0.5, h.H - 190), "Na última você passou direto: aperte o botão no último passo", 21, Hud.CORAL, "texto_forte", 0, 5)
		h.hint("{left} {right} ajusta a marca  ·  {a} começa a corrida (espere o vento)" + ("  ·  {x} passa a vez" if ev["p"].has("tent") and best(me) > 0.0 else ""), h.H - 50, 24)
		h.bar(Rect2(h.W - 348, 400, 300, 12), 1.0 - st_t / 15.0, Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Tempo para partir")
	elif st == "rival" and not rj.is_empty():
		var i := int(rj["i"])
		if hz:
			_wind_hud(h, wind_v)
			h.name_card(people[i], "", "Tentativa %d · %dº lugar" % [round_n + 1, place_of(i)])
		else:
			h.name_card(people[i], Sport.num(bar_h), "Desempate pelo ouro" if not dz.is_empty() else "%dª tentativa nesta altura" % (str(hs[i]["now"]).count("x") + 1))
		h.hint("Segure {a} para acelerar os rivais", h.H - 50, 22)
	elif st == "corre":
		rh.draw(h, h.H - 128)
		if hz:
			_wind_hud(h, wind_v)
			if s > -14.0:
				_board_hud(h, _pred_toe(), true)
			var nx := _next_strike()
			h.ring(clampf(1.0 - maxf(0.0, -1.3 - nx) / 8.0, 0.0, 1.0), nx > -1.3, "a", "SALTE" if not armed else "VAI!", Vector2(h.W * 0.5 + 330, h.H - 232))
			h.hint(rh.cue() + " (adiantar encurta o passo, atrasar alonga)  ·  {a} no último passo e segure", h.H - 50, 22)
		else:
			var tgt := -0.25 if kind == "altura" else -0.3
			h.ring(1.0 - (-s + tgt) / 8.0, absf(s - tgt) < 0.45, "a", "SALTE" if kind == "altura" else "ENCAIXE")
			h.hint({"altura": rh.cue() + " · {a} no ponto e segure meio segundo", "vara": rh.cue() + " · {a} encaixa a vara, {a} de novo no alto"}[kind], h.H - 50, 24)
		h.bar(Rect2(h.W - 348, 250 if not hz else 400, 300, 14), v / (11.6 if kind != "altura" else 8.4), Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Velocidade %s km/h" % Sport.num(v * 3.6, 1))
	elif st == "voa":
		if hz:
			var last := kind == "distancia" or hopping == 2
			if fly < HOLD_W + 0.1:
				var lo := 13.0 if kind == "distancia" else 8.0
				var sp := 17.0 if kind == "distancia" else 20.0
				var id := (_ideal_ang() - lo) / sp
				var nm := (["1º SALTO", "PASSO", "SALTO FINAL"][hopping] as String) if kind == "triplo" else "ÂNGULO"
				h.bar(Rect2(h.W * 0.5 - 180, h.H - 150, 360, 22), clampf(hold / HOLD_W, 0, 1), Hud.TEAL, Vector2(id - 0.2, id + 0.2), Vector2(id - 0.08, id + 0.08), "%s: segure %s · %d°" % [nm, Ctl.label("a"), int(ang)])
			elif last and land_q < -1.5:
				h.ring(clampf(fly / maxf(fly_len - 0.07, 0.1), 0.0, 1.3), absf(fly_len - 0.07 - fly) < 0.08, "a", "QUEDA")
			elif not last:
				h.ring(fly / fly_len, absf(fly - fly_len) < 0.09, "a", ["PASSO", "SALTO"][hopping])
		elif kind == "altura" and fly < 0.4:
			h.bar(Rect2(h.W * 0.5 - 180, h.H - 150, 360, 22), clampf(hold / 0.3, 0, 1), Hud.TEAL, Vector2(0.4, 0.95), Vector2(0.55, 0.8), "Segure {0}".format([Ctl.label("a")]))
		elif kind == "vara" and not step2:
			h.ring(fly / 1.45 / 0.72, absf(fly / 1.45 - 0.72) < 0.07, "a", "EMPURRE")


func _bot(_dt: float) -> void:
	Ctl.bot_btn["a"] = false
	Ctl.bot_dir = Vector2.ZERO
	match st:
		"escolhe":
			if menu_on() and menu_t > 0.5:
				if str(menu[0]["t"]) == "ALTURA DE ENTRADA":
					menu_pick([1 if not ev["p"].has("tent") else 2])
				elif kind == "vara":
					# acerta os postes pelo último salto e só pega a vara dura quando a corrida deu
					var po := post_i
					if reach_now > 0.0 and absf(last_dx) > 0.1:
						po = clampi(post_i + (1 if last_dx > 0.0 else -1), 0, 2)
					var pl := 1
					if reach_now > 0.0 and last_e > 0.8 and bar_h > lerpf(float(span[0]), float(span[1]), 0.3):
						pl = 2
					menu_pick([0, pl, po])
				else:
					menu_pick([0])
		"prepara":
			# corrige a marca pelo pé da última tentativa e parte com vento que não atrapalhe
			if last_toe < 8.0 and not bot_fixed:
				bot_fixed = true
				if absf(-0.16 - last_toe) > 0.12:
					mark_off = clampf(snappedf(mark_off + clampf(-0.16 - last_toe, -0.4, 0.4), 0.05), -0.8, 0.8)
				s = -run_len + base_off + mark_off
				_place_run()
			Ctl.bot_btn["a"] = st_t > 0.6 and (wind_now > 0.2 or st_t > 4.0)
		"corre":
			if not armed:
				rh.bot(0.72, rng)
			if hz and s > -12.0 and not armed:
				# nos últimos passos, adianta ou atrasa o toque para o pé cair na tábua
				rh._bot_err = -clampf((-0.16 - _pred_toe()) * 0.16, -0.045, 0.045) + bot_e * 0.008
			if hz:
				Ctl.bot_btn["a"] = armed or _next_strike() > -1.3
			elif kind == "altura":
				Ctl.bot_btn["a"] = s > -0.52 + bot_e * 0.12
			else:
				Ctl.bot_btn["a"] = s > -0.55 + bot_e * 0.16
		"voa":
			match kind:
				"distancia", "triplo":
					var tgt := (_ideal_ang() - (13.0 if kind == "distancia" else 8.0)) / (17.0 if kind == "distancia" else 20.0) * HOLD_W - 0.03 + bot_e * 0.02
					var last := kind == "distancia" or hopping == 2
					if fly < HOLD_W:
						Ctl.bot_btn["a"] = hold < tgt
					elif last:
						Ctl.bot_btn["a"] = fly > fly_len - 0.07 + bot_e * 0.035
					else:
						Ctl.bot_btn["a"] = fly > fly_len - 0.065 + bot_e * 0.02
				"altura": Ctl.bot_btn["a"] = hold < 0.19 + bot_e * 0.03
				"vara": Ctl.bot_btn["a"] = fly / 1.45 > 0.7 + bot_e * 0.04 and not step2


## A marca com vento acima de 2,0 m/s vale para a medalha, não para o recorde.
func vale_recorde(i: int) -> bool:
	return i != me or not _ventadas.has("%.2f" % best(me))
