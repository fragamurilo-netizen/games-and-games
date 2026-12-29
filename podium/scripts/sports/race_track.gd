extends "res://scripts/sports/race_long.gd"
## Corridas na pista: 100 m, 110 m (ou 100 m) com barreiras e 4x100 m, mais a largada, os juízes e a chegada de todas.
## Os 200 m, os 400 m (com e sem barreiras) e o 4x400 m correm pela conta de race_long.gd (`lap`).
##
## Largada de verdade: ajuste dos blocos (agrupado, médio, alongado), "às suas marcas", "prontos" e tiro; tempo de
## reação medido pelo sensor do bloco, e reação abaixo de 0,100 s é queima. Encurtado: a primeira queima de cada
## atleta é advertência (cartão amarelo) e a segunda desclassifica; no real, a primeira já desclassifica.
## Corrida em fases: saída com o tronco baixo, transição ({up} ergue o tronco na faixa certa), velocidade máxima e
## manutenção, com cansaço no fim; o ritmo das passadas ({left} {right}) dá a velocidade e {a} projeta o peito na linha.
## Barreiras: passadas contadas (3 entre barreiras), {up} {down} alongam ou encurtam a passada para a perna de impulso
## cair na faixa, {a} ataca na pisada seguinte (toque rasante, segurado alto e seguro); barreira batida cai, custa
## velocidade, e duas batidas fortes seguidas derrubam o atleta.
## Revezamento: zona de passagem de 30 m em cada raia (escalonada nas curvas), marca de saída escolhida antes, a
## receptora sai quando a companheira pisa a marca, {a} passa por baixo (seguro, alcance curto) e {x} por cima (alcance
## longo, bastão cai mais); bastão fora da zona desclassifica e bastão no chão se apanha com {a}.
## Rivais: tempo de reação e perfil próprios (saída rápida, regular, final forte), podem queimar, bater barreira,
## deixar o bastão cair. Foto-finish com milésimos quando dois tempos empatam no centésimo.
## Teste: QUEIMA=n faz o robô queimar as n primeiras largadas.

const CAD := 4.6                   # passadas por segundo na saída dos blocos
const BLOCKS := ["AGRUPADO", "MÉDIO", "ALONGADO"]
const BLOCK_TIP := ["sai mais rápido, acelera menos", "equilíbrio entre saída e aceleração", "sai mais lento, acelera mais"]
const BLOCK_GAP := [0.45, 0.52, 0.6]
const MARKS := ["CURTA", "MÉDIA", "LONGA"]
const MARK_M := [6.5, 8.0, 9.5]
const MARK_TIP := ["passagem segura, receptora sai mais devagar", "equilíbrio", "receptora mais rápida, risco de estourar a zona"]

var rh: Rhythm
var set_t := 0.0
var vmax := 11.9
var my_q := 0.75
var mark := 1                      # marca de saída do revezamento (jogador)
var starter: Athlete
var starter_st := {}
var starter_pos := Vector3.ZERO
var starter_look := Vector3.ZERO
var nomes: PainelLed               # a faixa com os nomes atrás dos blocos
var dolly: Node3D
var pf_said := false
var recall_who := -1
var bot_t := 0.0
var bot_rt := 0.15
var bot_rise := 25.0
var bot_off := 0.0
var bot_kind := 0
var bot_fs := 0
var bot_pick := -1
var bot_seq := -1
var seq := 0                       # largadas chamadas (para o robô de teste)
var dbg_fs := 0


func _casting() -> Array:
	dist = float(ev["p"]["dist"])
	hurdles = int(ev["p"].get("barreiras", 0))
	relay = bool(ev["p"].get("revezamento", false))
	fem = ev["sexo"] == "f"
	lap = dist >= 200.0 and not (relay and dist < 500.0)
	if lap:
		lap_config()
	elif relay:
		split_step = 25
	var out: Array = []
	if not relay:
		return super._casting()
	leg_people.clear()
	ordem.clear()
	for p: Dictionary in people:
		# misto: dois homens e duas mulheres, correndo homem, mulher, homem, mulher
		var sx: Array = []
		var o: Array = [0, 1, 2, 3]
		if str(ev["sexo"]) == "x":
			sx = ["f", "m", "f"] if str(p["sexo"]) != "f" else ["m", "f", "m"]
			o = [0, 1, 2, 3] if str(p["sexo"]) != "f" else [1, 0, 3, 2]
		ordem.append(o)
		var team := Roster.mates(p, 3, "veloz", sx)
		team.push_front(p)
		leg_people.append(team)
	# quatro corredoras por país (a ordem é a das pernas)
	for i in people.size():
		for k in 4:
			out.append([leg_people[i][k], "atletismo"])
	return out


func lane_of(i: int) -> int:
	# o jogador fica na raia 4; os outros completam
	var order := [3, 4, 5, 2, 6, 1, 7, 0]
	return order[(i - me + 8) % 8]


func runner(i: int, leg := -1) -> Athlete:
	if not relay:
		return ath[i]
	return ath[i * 4 + int(ordem[i][clampi(leg if leg >= 0 else int(run[i]["leg"]), 0, 3)])]


func _setup() -> void:
	Venues.athletics(self, str(ev["p"].get("ceu", "dia")))
	if fem and not lap:
		h_first = 13.0
		h_gap = 8.5
	vmax = 11.95 if not fem else (10.75 if hurdles == 0 else 11.15)
	if ev["p"].has("faixa") and not lap:
		var r0 := _faixa()
		vmax *= (float(r0[0]) + float(r0[1])) / (float(ev["p"]["faixa"][0]) + float(ev["p"]["faixa"][1]))
	dbg_fs = OS.get_environment("QUEIMA").to_int()
	if not relay and not lap:
		# média do vento do dia na reta, à altura do anemômetro, com o abrigo das arquibancadas
		wind = snappedf(clampf(Clima.a_favor(Vector3.RIGHT, Vector3(0, 1.22, 0), 6.0) * 0.8, -3.0, 3.5), 0.1)
	for i in people.size():
		var rm := rng.randf_range(0.128, 0.172)
		run.append({"lane": lane_of(i), "s": 0.0, "v": 0.0, "done": -1.0, "react": rm, "rm": rm, "leg": 0, "h": 0,
			"jump": -1.0, "pow": 0.0, "stumble": 0.0, "pen": 0.0, "card": 0, "dq": false, "mark": MARK_M[rng.randi() % 3],
			"rise": -1.0, "pn": 0.6, "pc": 0, "arm": false, "e": 0.0, "hard": false, "fall": 0.0, "top_k": 1.0,
			"rs": 0.0, "rv": 0.0, "rgo": false, "rt": 0.0, "drop": -1.0, "cool": 0.0, "off": 0.0})
	if lap:
		lap_setup()
	else:
		_plan_rivals()
	_marks_paint()
	if hurdles > 0:
		_build_hurdles()
	_blocks()
	_furniture()
	for i in people.size():
		if relay:
			for k in 4:
				var a := runner(i, k)
				if lap:
					lap_park(i, k)
				else:
					_place(a, i, -0.45 if k == 0 else _zone0(k) + 0.6)
				a.play("parado", {"blend": 0.0, "from": rng.randf() * 3.0})
			var b := Build.new()
			b.color(Color.html(["#ff5a4e", "#ffc83d", "#17c3b2", "#58b6ff", "#ff8ac0", "#ffffff", "#8f6bff", "#9be564"][i]), 0.4).mat("metal_pintado")
			b.cyl(Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), 0.019, 10)
			var bn := b.node()
			batons.append(bn)
			runner(i, 0).hold(1, bn)
			runner(i, 0).grip[1] = 1.0
		else:
			# antes do chamado, cada um espera em pé atrás da linha, do seu jeito
			_place(ath[i], i, -0.45)
			if lap:
				ath[i].position -= ath[i].basis.z * 0.45
			ath[i].play("parado", {"blend": 0.0, "from": rng.randf() * 3.0})
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}, _judge, 3.0)
	rh.single_allowed = true
	intro_len = 5.0
	hype_base = 0.3


# ------------------------------------------------------------------ pista

## Posição a s metros da largada, na raia do corredor i. As provas de reta correm no prolongamento da reta
## (antes, os 100 m e os 110 m largavam dentro da curva); o revezamento corre os 400 m na própria raia.
func _pos(i: int, s: float, off := 0.0) -> Transform3D:
	var L := int(run[i]["lane"])
	if lap:
		return lap_at(i, s, 0.61 + Venues.TR + L * Venues.LANE - lap_rm(L) + off)
	if relay:
		return Venues.track(Venues.track_length(L) - dist + s, L, off)
	if s > dist:
		return Venues.track(s - dist, L, off)
	var z := Venues.TR + (L + 0.5) * Venues.LANE + off
	return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(Venues.TL - dist + s, 0, z))


func _place(a: Athlete, i: int, s: float) -> void:
	if lap:
		a.transform = lap_start(i) if s <= 0.01 else lap_at(i, s, float(run[i]["y"]))
		return
	a.transform = _pos(i, s)


func _zone0(k: int) -> float:
	return k * 400.0 - 10.0 if lap else k * 100.0 - 20.0


func _zone1(k: int) -> float:
	return k * 400.0 + 10.0 if lap else k * 100.0 + 10.0


## Linhas da prova: largada (escalonada no revezamento), marcas das barreiras, zonas de passagem.
func _marks_paint() -> void:
	var it: Array = []
	var yl: Array = []
	var bl: Array = []
	for i in people.size():
		var across := func(s: float) -> Array:
			var a := _pos(i, s, -0.61).origin
			var c := _pos(i, s, 0.61).origin
			return ["l", a.x, a.z, c.x, c.z]
		it.append(across.call(0.0))
		if hurdles > 0:
			for k in hurdles:
				var hs := h_first + h_gap * k
				for e: float in [-0.58, 0.58]:
					var a := _pos(i, hs - 0.05, e).origin
					var c := _pos(i, hs + 0.05, e).origin
					bl.append(["l", a.x, a.z, c.x, c.z])
		if relay:
			for k in range(1, 2 if lap else 4):
				yl.append(across.call(_zone0(k)))
				yl.append(across.call(_zone1(k)))
				# triângulos da zona: duas pontas viradas para dentro da zona
				for e: float in [-0.45, 0.45]:
					var a := _pos(i, _zone0(k), e).origin
					var c := _pos(i, _zone0(k) + 0.6, e * 0.3).origin
					yl.append(["l", a.x, a.z, c.x, c.z])
					a = _pos(i, _zone1(k), e).origin
					c = _pos(i, _zone1(k) - 0.6, e * 0.3).origin
					yl.append(["l", a.x, a.z, c.x, c.z])
	if lap and relay:
		# segunda e terceira passagens: a zona cruza a pista inteira na chegada; e a linha verde de quebra, na reta oposta
		for d: float in [790.0, 810.0]:
			var a := lap_xf(lap_rm(0), d, -0.3).origin
			var c := lap_xf(lap_rm(0), d, 9.4).origin
			yl.append(["l", a.x, a.z, c.x, c.z])
		var q0 := lap_xf(lap_rm(0), quebra, -0.3).origin
		var q1 := lap_xf(lap_rm(0), quebra + 1.0, 9.4).origin
		Stage.lines(self, [["l", q0.x, q0.z, q1.x, q1.z]], 0.05, Color("#2fae5a"), 0.0075)
	Stage.lines(self, it, 0.05, Color.WHITE, 0.006)
	if not yl.is_empty():
		Stage.lines(self, yl, 0.05, Color("#ffd23d"), 0.007)
	if not bl.is_empty():
		Stage.lines(self, bl, 0.05, Color("#2a62d8"), 0.007)


func _blocks() -> void:
	var b := Build.new()
	for i in people.size():
		var t := lap_start(i) if lap else _pos(i, 0.0)
		if i != me:
			PropsPista.start_block(b, t, BLOCK_GAP[1], 0.3, Stage.CORAL)
		# cesto de roupa e cubo de número atrás do bloco
		PropsRaias.basket(b, t * Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.2, 0, -2.6)), Color("#2457c8"))
		PropsPista.lane_cube(self, b, t * Transform3D(Basis.IDENTITY, Vector3(-0.45, 0, -1.7)), int(run[i]["lane"]) + 1)
	add_child(b.node())
	_reblock()


## O bloco do jogador, refeito quando ele muda o ajuste.
func _reblock() -> void:
	for c in get_children():
		if c.has_meta("blocos"):
			c.queue_free()
	var b := Build.new()
	PropsPista.start_block(b, lap_start(me) if lap else _pos(me, 0.0), BLOCK_GAP[blk], 0.3, Color("#2a62d8"))
	var n := b.node()
	n.set_meta("blocos", true)
	add_child(n)


func _build_hurdles() -> void:
	var hh := (0.914 if not fem else 0.762) if lap else (1.067 if not fem else 0.838)
	for i in people.size():
		var row: Array = []
		for k in hurdles:
			var n := PropsPista.hurdle(hh)
			add_child(n)
			n.transform = _pos(i, h_first + h_gap * k)
			row.append(n)
		bars.append(row)


## Entorno da prova: juiz de partida no pedestal, quadro de tempo, câmeras de foto-finish, anemômetro, trilho de
## câmera, juízes da chegada, fiscais de barreira e de zona.
func _furniture() -> void:
	var b := Build.new()
	var outer := Venues.TR + 8 * Venues.LANE
	var fx := Venues.TL
	# chegada: câmeras de foto-finish dos dois lados da linha, quadro de tempo, câmera de TV
	PropsPista.photo_cam(b, Transform3D(Basis(Vector3.UP, PI), Vector3(fx, 0, outer + 2.6)), 3.6)
	PropsPista.photo_cam(b, Transform3D(Basis.IDENTITY, Vector3(fx, 0, Venues.TR - 2.4)), 2.6)
	clock = PropsPista.finish_clock(self, Props.facing(Vector3(fx + 4.5, 0, outer + 1.45), Vector3(fx - 30, 0, outer - 4)))
	_clock()
	if not relay and not lap:
		# atrás dos blocos, de frente para a chegada: raia 8 à esquerda de quem lê
		nomes = PropsPista.start_screen(self, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(Venues.TL - dist - 4.6, 0, Venues.TR + 4 * Venues.LANE)), 8 * Venues.LANE)
		_start_names()
	Props.camera_crew(self, Props.facing(Vector3(fx + 14, 0, Venues.TR - 3.5), Vector3(fx - 10, 0, Venues.TR + 4)), 0.0)
	# juízes da chegada numa arquibancadinha no gramado, alinhada com a linha
	var jt := Props.facing(Vector3(fx + 1.0, 0, Venues.TR - 7.5), Vector3(fx + 1.0, 0, Venues.TR + 10))
	Props.steps(b, jt, 4.2, 1.1, 4, Color("#2d3a63"))
	var seats: Array = []
	for row in 4:
		for k in 5:
			if (row + k) % 3 != 2:
				seats.append(jt * Transform3D(Basis.IDENTITY, Vector3(-1.6 + k * 0.8, 1.1 / 4.0 * (row + 1), (3 - row) * 0.28 + 0.1)))
	Props.people(self, seats, true, 41)
	# anemômetro no meio da reta, ao lado da raia 1
	if not relay and not lap:
		var wp := Vector3(Venues.TL - 50.0, 0, Venues.TR - 1.1)
		PropsCampo.wind_gauge(b, Props.facing(wp, wp + Vector3(0, 0, 1)))
		var l := Stage.label(self, _wind_txt(), wp + Vector3(0, 1.55, 0), 0.32, Color("#ffd23d"), Vector3.ZERO, "numero")
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# trilho de câmera do lado de fora da reta, com o carrinho que acompanha a corrida
	PropsPista.cam_rail(b, Vector3(-72, 0, outer + 3.0), Vector3(fx + 6, 0, outer + 3.0))
	dolly = PropsPista.cam_dolly(self)
	dolly.position = Vector3((Venues.TL - dist - 8.0) if not relay and not lap else 0.0, 0, outer + 3.0)
	# juiz de partida no pedestal (no gramado, à frente da largada, olhando os blocos)
	var st0 := _pos(me, 0.0)
	var sp: Vector3
	var look: Vector3
	if lap:
		var sl := lap_xf(lap_rm(int(run[me]["lane"])), 7.0, 0.0)
		sp = sl.origin + sl.basis.x * (float(int(run[me]["lane"])) * Venues.LANE + 3.2)
		look = st0.origin
	elif relay:
		sp = Venues.track(Venues.track_length(3) - dist + 6.0, -5.0).origin
		look = st0.origin
	else:
		sp = Vector3(st0.origin.x + 7.0, 0, Venues.TR - 3.2)
		look = Vector3(st0.origin.x, 0, Venues.TR + 4 * Venues.LANE)
	starter_pos = PropsPista.starter_stand(b, Props.facing(sp, look), 1.0)
	starter_look = look
	# fiscais de barreira sentados no gramado; fiscais de zona em pé com bandeira
	var fs: Array = []
	if hurdles > 0:
		for k in range(0, hurdles, 2):
			var p := Vector3(Venues.TL - dist + h_first + h_gap * k, 0, Venues.TR - 1.6)
			if lap:
				var jl := lap_xf(lap_rm(0), h_first + h_gap * k, -2.0)
				fs.append(PropsCampo.judge_seat(b, Props.facing(jl.origin, jl.origin - jl.basis.x)))
				continue
			fs.append(PropsCampo.judge_seat(b, Props.facing(p, p + Vector3(0, 0, 1))))
	Props.people(self, fs, true, 43)
	var zs: Array = []
	if relay and not lap:
		for k in range(1, 4):
			for e: float in [_zone0(k), _zone1(k)]:
				var t := Venues.track(Venues.track_length(0) - dist + e, 0, -1.7)
				zs.append(Props.facing(t.origin, t.origin - t.basis.x))
				var fl := PropsCampo.flag(Color("#ffd23d") if e == _zone0(k) else PropsCampo.RED)
				add_child(fl)
				fl.transform = Transform3D(t.basis * Basis(Vector3.FORWARD, 0.3), t.origin + Vector3(0, 0.9, 0) - t.basis.x * 0.35)
		# fitas de marca de saída das receptoras rivais (as do jogador saem depois da escolha)
		for i in people.size():
			if i == me:
				continue
			for k in range(1, 4):
				PropsPista.check_mark(b, _pos(i, _zone0(k) + 0.6 - float(run[i]["mark"])), Color("#f4f4f2"))
	Props.people(self, zs, false, 47)
	add_child(b.node())
	# o juiz de partida é um atleta com uniforme de árbitro (gestos de verdade)
	var rp := PropsLutas.ref_person(int(rng.randi() % 7), "partida")
	starter = Cast.make(rp, "arbitro")
	add_child(starter)
	starter.set_process(false)
	starter_st = PropsLutas.ref_new(starter, starter_pos)
	starter.rotation.y = atan2(look.x - sp.x, look.z - sp.z)
	starter.hold(1, PropsPista.pistol())
	starter.grip[1] = 1.0


func _wind_txt() -> String:
	return "%s%s m/s" % ["+" if wind >= 0.0 else "", Sport.num(wind, 1)]


func _repaint_marks() -> void:
	var b := Build.new()
	for k in range(1, 4):
		PropsPista.check_mark(b, _pos(me, _zone0(k) + 0.6 - MARK_M[mark]), Color("#58e08a"))
	add_child(b.node())


# ------------------------------------------------------------------ rivais: plano

## Tempo de um atleta de força 1 e de um de força 0,35 nas provas de reta e no 4x100 m.
func _faixa() -> Array:
	var best := {100.0: [9.80, 10.66], 110.0: [13.02, 14.1], 400.0: [37.3, 40.2]}
	var bf := {100.0: [10.77, 11.50], 400.0: [41.8, 44.6]}
	return [12.42, 13.5] if fem and hurdles > 0 else (bf if fem else best).get(dist, best[100.0])


## Tempo final de cada rival pela força e o pico de velocidade que leva a ele; o perfil muda a curva.
func _plan_rivals() -> void:
	for i in people.size():
		run[i]["lk"] = [1.0, 1.0, 1.0, 1.0]
		if relay and str(ev["sexo"]) == "x":
			for k in 4:
				run[i]["lk"][k] = 0.915 if str(leg_people[i][int(ordem[i][k])]["sexo"]) == "f" else 1.0
	for i in people.size():
		if i == me:
			continue
		var pw := power(i)
		var r0 := _faixa()
		if relay and str(ev["sexo"]) == "x":
			r0 = [39.3, 41.9]
		if ev["p"].has("faixa"):
			r0 = [float(ev["p"]["faixa"][1]), float(ev["p"]["faixa"][0])]
		var tt := lerpf(r0[1], r0[0], clampf((pw - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 0.07)
		if not relay:
			tt -= wind * 0.05 * dist / 100.0
		var r: Dictionary = run[i]
		r["alvo"] = tt - float(r["rm"])
		var prof := 1 - int(athlete_plan(i))
		r["tau"] = [rng.randf_range(1.0, 1.15), rng.randf_range(1.15, 1.35), rng.randf_range(1.35, 1.55)][prof]
		r["fade"] = [rng.randf_range(0.004, 0.008), rng.randf_range(0.002, 0.005), rng.randf_range(0.0, 0.002)][prof]
		# acha o pico por busca
		var lo := 6.0
		var hi := 14.0
		for _k in 22:
			var m := (lo + hi) * 0.5
			if _time_with(m, r) > float(r["alvo"]):
				lo = m
			else:
				hi = m
		r["pk"] = hi


func _curve(pk: float, r: Dictionary, tt: float, s: float) -> float:
	var v := pk * (1.0 - exp(-tt / float(r["tau"])))
	if not relay:
		v *= 1.0 - float(r["fade"]) * maxf(0.0, tt - 6.0) * 2.0
	else:
		var d := fposmod(s, 100.0)
		if s > 90.0 and d < 12.0:
			v *= 0.94
		v *= float(r["lk"][clampi(int(s / 100.0), 0, 3)])
	return v


func _time_with(pk: float, r: Dictionary) -> float:
	var s := 0.0
	var tt := 0.0
	while s < dist and tt < 80.0:
		s += _curve(pk, r, tt, s) * 0.02
		tt += 0.02
	return tt


## Tempo de reação de cada um nesta largada (quem já levou cartão fica mais cauteloso).
func _draw_reactions() -> void:
	for i in people.size():
		var r: Dictionary = run[i]
		var sd := 0.017 if int(r["card"]) == 0 else 0.012
		r["react"] = clampf(rng.randfn(float(r["rm"]) + 0.012 * int(r["card"]), sd), 0.085, 0.3)
	bot_rt = clampf(rng.randfn(0.112, 0.02), 0.075, 0.2)


# ------------------------------------------------------------------ largada

func _marks(a: Athlete, ready: bool) -> void:
	var h := a.hip_h / 0.95
	var g := 0.0
	if run_index(a) == me:
		g = (BLOCK_GAP[blk] - 0.52) * 0.6
	var base := {"hl": Vector3(0.24, 0.06, 0.12), "hr": Vector3(-0.24, 0.06, 0.12), "hlp": Vector3(0.5, 0, -1), "hrp": Vector3(-0.5, 0, -1), "hlf": Vector3(0.9, -0.4, 0.3), "hrf": Vector3(-0.9, -0.4, 0.3), "hln": Vector3(0, -0.6, -1), "hrn": Vector3(0, -0.6, -1),
		"fl": Vector3(0.12, 0.17, -0.5 - g), "fr": Vector3(-0.12, 0.17, -0.82 - g), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}
	if not ready:
		base.merge({"hip": Vector3(0, 0.56 * h, -0.34 - g), "rot": Vector3(62, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-20, 0, 0)})
		a.set_rig(base, 0.4)
	else:
		base.merge({"hip": Vector3(0, 0.88 * h, -0.2 - g), "rot": Vector3(92, 0, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0)})
		a.set_rig(base, 0.35)


func run_index(a: Athlete) -> int:
	return ath.find(a) / (4 if relay else 1)


func _intro_cam(u: float) -> void:
	var c := lap_start(me) if lap else _pos(me, 0.0)
	var f := c.basis.z
	var r := c.basis.x
	cam.to(c.origin + f * lerpf(9.0, 5.0, u) + r * lerpf(-7, 6, u) + Vector3(0, lerpf(2.6, 1.3, u), 0), c.origin + Vector3(0, 0.7, 0), 38, 3.0)


func _play() -> void:
	state = "ajuste"
	st_t = 0.0
	pick = 1
	cam.tele = 2.4
	if lap and relay:
		hud.say("ORDEM DA EQUIPE", "", Hud.WHITE, 1.4)
		return
	Sfx.crowd(0.1)
	hud.say("MARCA DE SAÍDA" if relay else "BLOCOS", "", Hud.WHITE, 1.4)


## Começa (ou recomeça, depois de uma queima) a sequência de largada.
func _call_marks() -> void:
	state = "marcas"
	st_t = 0.0
	seq += 1
	attempt_splits.clear()
	gun = -1.0
	recall_who = -1
	_draw_reactions()
	set_t = rng.randf_range(1.2, 2.1)
	hud.say("ÀS SUAS MARCAS", "", Hud.WHITE, 1.4)
	for i in people.size():
		var r: Dictionary = run[i]
		r["s"] = 0.0
		r["v"] = 0.0
		r["pow"] = 0.0
		r["rise"] = -1.0
		r["pc"] = 0
		r["pn"] = 0.6
		if bool(r["dq"]):
			continue
		var a := runner(i, 0)
		_place(a, i, 0.0)
		a.hip_offset = Vector3(0, 0, -0.45)
		if lap:
			r["y"] = LAP_Y0
		_marks(a, false)
	PropsLutas.ref_sign(starter_st, "lado_d", 1.2)


func _tick(dt: float) -> void:
	st_t += dt
	_starter(dt)
	match state:
		"ajuste":
			hype = 0.02
			if lap:
				lap_menu()
				_cams(dt)
				return
			if Ctl.hit("up"):
				pick = maxi(0, pick - 1)
				Sfx.play("bipe_fino", 0.4)
			if Ctl.hit("down"):
				pick = mini(2, pick + 1)
				Sfx.play("bipe_fino", 0.4)
			if Ctl.hit("a") and st_t > 0.3:
				if relay:
					mark = pick
					_repaint_marks()
				else:
					blk = pick
					_reblock()
				Sfx.play("ok", 0.5)
				note("ajuste %d" % pick)
				_call_marks()
			_cams(dt)
			return
		"marcas", "prontos":
			hype = 0.02
			for a in ath:
				a.hip_offset = a.hip_offset.move_toward(Vector3.ZERO, dt * 0.9)
			if Ctl.hit("a"):
				_false_start(me)
				return
			if state == "marcas" and st_t > 1.7:
				state = "prontos"
				st_t = 0.0
				hud.say("PRONTOS", "", Hud.WHITE, 1.0)
				PropsLutas.ref_sign(starter_st, "alto_d", 8.0)
				for i in people.size():
					if not bool(run[i]["dq"]):
						_marks(runner(i, 0), true)
			elif state == "prontos" and st_t >= set_t:
				state = "corrida"
				gun = 0.0
				Sfx.play("tiro")
				hud.say("JÁ!", "", Hud.GOLD, 0.6)
				hype = 0.7
				starter_st["gt"] = minf(float(starter_st["gt"]), 0.9)
				note("tiro")
			_cams(dt)
			return
		"volta", "dq":
			_cams(dt)
			return
	gun += dt
	# sensor dos blocos: reação abaixo de 0,100 s é queima (o tiro de volta sai logo em seguida)
	if gun < 0.25:
		var worst := -1
		var wt := 1.0
		for i in people.size():
			var r: Dictionary = run[i]
			if bool(r["dq"]) or (i == me and float(r["pow"]) == 0.0):
				continue
			var rt := react if i == me else float(r["react"])
			if rt < 0.1 and gun > rt + 0.05 and rt < wt:
				worst = i
				wt = rt
		if worst >= 0:
			_false_start(worst)
			return
	hype_base = 0.45 + 0.4 * clampf(float(run[me]["s"]) / dist, 0, 1)
	if lap:
		lap_tick(dt)
	for i in (0 if lap else people.size()):
		if bool(run[i]["dq"]):
			continue
		if i == me:
			var before := float(run[i]["s"])
			_me(dt)
			_split(before, float(run[i]["s"]), dt)
		else:
			_rival(i, dt)
		_animate(i, dt)
	_cams(dt)
	_clock()
	if bool(run[me]["dq"]):
		_end()
		return
	var all := true
	for r: Dictionary in run:
		if float(r["done"]) < 0.0 and not bool(r["dq"]):
			all = false
	if (all or gun > float(run[me]["done"]) + 3.0) and float(run[me]["done"]) > 0.0:
		_end()


## Interpola a passagem entre dois quadros. Inclui o tempo de reação e
## eventuais quedas. O tempo oficial de chegada continua a cargo de _me.
func _split(before: float, now: float, dt: float) -> void:
	var step_m := split_step
	var mark_m := (attempt_splits.size() + 1) * step_m
	while mark_m < dist and before < mark_m and now >= mark_m:
		attempt_splits.append(gun - dt * (now - mark_m) / (now - before))
		mark_m += step_m


func _split_hud(h: Hud) -> void:
	var i := attempt_splits.size() - 1
	if i < 0 or i >= previous_splits.size():
		return
	var delta := snappedf(attempt_splits[i] - previous_splits[i], 0.01)
	var label := "Mesmo tempo que na tentativa anterior"
	if delta != 0.0:
		label = "%s s %s da tentativa anterior" % [Sport.num(absf(delta), 2), "à frente" if delta < 0.0 else "atrás"]
	var text := "%d m  ·  %s" % [(i + 1) * split_step, label]
	var color := Hud.TEAL if delta < 0.0 else (Hud.GOLD if delta > 0.0 else Hud.WHITE)
	var box := Rect2(h.W - 478, 233, 430, 42)
	h.slab(box, Color(Hud.NAVY, 0.90), 14)
	h.text(box.get_center(), text, 23, color, "destaque", 0, 0, box.size.x - 18)


## Queima de largada de i: tiro de volta, cartão amarelo na primeira, vermelho (fora da prova) na segunda.
func _false_start(i: int) -> void:
	state = "volta"
	st_t = 0.0
	gun = -1.0
	recall_who = i
	var r: Dictionary = run[i]
	r["card"] = int(r["card"]) + 1
	Sfx.play("tiro")
	after(0.25, func() -> void: Sfx.play("tiro", 0.9))
	Sfx.aww(0.5)
	var who := "VOCÊ" if i == me else str(people[i]["sobrenome"]).to_upper()
	# "coletiva" (2008): a primeira queima adverte todos. "direta" (2012 em diante): quem queima está fora, valendo na
	# duração regulamentar; nas curtas a primeira segue sendo só um aviso.
	var regra := str(Regulamento.r("velocidade", "queima", "direta"))
	if regra == "coletiva":
		for k in run.size():
			if k != i:
				run[k]["card"] = maxi(1, int(run[k]["card"]))
	var red := int(r["card"]) >= 2 or (regra == "direta" and int(Save.opt("dur")) == 3)
	hud.say("LARGADA QUEIMADA", "%s · %s" % [who, "cartão vermelho: desclassificado" if red else "cartão amarelo: a próxima desclassifica"], Hud.CORAL, 2.4)
	note("queima %s cartão %d" % [people[i]["pais"], int(r["card"])])
	PropsLutas.ref_sign(starter_st, "cruz", 1.6)
	after(2.6, func() -> void:
		if red:
			r["dq"] = true
			for k in (4 if relay else 1):
				runner(i, k).visible = false
		if i == me and red:
			state = "dq"
			_end()
			return
		_call_marks())


func _starter(dt: float) -> void:
	if starter == null:
		return
	PropsLutas.ref_step(starter, starter_st, dt, starter_pos, _pos(me, 0.0).origin)
	if Sport.draw_anim:
		starter.advance(dt)


# ------------------------------------------------------------------ jogador

func _me(dt: float) -> void:
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0:
		r["v"] = maxf(1.5 if float(r["s"]) < dist + 19.0 else 0.0, float(r["v"]) - dt * 3.2)
		r["s"] += float(r["v"]) * dt
		return
	if float(r["pow"]) == 0.0:
		# reação ao tiro: medida no sensor do bloco
		if Ctl.hit("a") or gun > 1.0:
			react = gun
			r["pow"] = 1.0
			if react >= 0.1:
				hud.pop("REAÇÃO %s s" % Sport.num(react, 3), Hud.TEAL if react < 0.16 else (Hud.GOLD if react < 0.25 else Hud.CORAL))
			r["v"] = [1.7, 1.35, 1.0][blk] * (1.0 if react < 0.3 else 0.7)
			rh.pos = 0.0
			Sfx.play("passo")
			note("reação %.3f" % react)
		return
	if float(r["fall"]) > 0.0:
		r["fall"] = float(r["fall"]) - dt
		r["v"] = move_toward(float(r["v"]), 0.0, dt * 14.0)
		r["s"] += float(r["v"]) * dt
		if float(r["fall"]) < 1.15 and runner(me).fallen():
			runner(me).rise(1.15)
		if float(r["fall"]) <= 0.0:
			hud.pop("DE PÉ!", Hud.WHITE)
			runner(me).play("corrida", {"blend": 0.3})
		return
	if relay:
		_my_relay(r, dt)
		if bool(r["dq"]) or float(r["drop"]) >= 0.0:
			return
	var s := float(r["s"])
	var leg_s := s - (int(r["leg"]) * 100.0 if relay else 0.0)
	r["stumble"] = maxf(0.0, float(r["stumble"]) - dt)
	var q := my_q
	var tired := clampf(leg_s / 100.0 - 0.6, 0, 1) * ((1.0 - q) * 0.22 + 0.025)
	var top := vmax * (0.62 + 0.41 * q) * (0.97 + 0.045 * float(P()["forca"])) * (1.0 - tired) * byd(1.03, 1.0, 0.985) * float(r["top_k"])
	if not relay:
		top *= 1.0 + wind * 0.0045
	if hurdles > 0:
		top *= 0.77 if fem else 0.757
	elif relay:
		top *= 0.925 * float(r["lk"][int(r["leg"])])
	else:
		top *= 0.988
	if float(r["stumble"]) > 0.0:
		top *= 0.72
	var acc: float = 1.0 / (1.28 - 0.12 * q) * float([0.93, 1.0, 1.06][blk])
	# A aceleração mais agressiva cobra tempo na segunda parte da reta.
	acc *= 1.0 + 0.13 * game_plan * (1.0 - smoothstep(15.0, 34.0, leg_s))
	top *= 1.0 - 0.036 * game_plan * smoothstep(48.0, 78.0, leg_s)
	# saída com o tronco baixo: até erguer, não chega à velocidade máxima; erguer cedo perde aceleração
	var win := _rise_win()
	if win.x >= 0.0:
		if float(r["rise"]) < 0.0:
			top = minf(top, vmax * (0.9 if hurdles == 0 else 0.8))
			if (Ctl.hit("up") and leg_s > 1.0) or leg_s > win.y + 10.0:
				_rise(r, leg_s, win)
		elif float(r["rise"]) < win.x and leg_s < 30.0:
			acc *= 0.84
		elif float(r["rise"]) <= win.y:
			var u := 1.0 - clampf(absf(float(r["rise"]) - (win.x + win.y) * 0.5) / ((win.y - win.x) * 0.5), 0.0, 1.0)
			top *= 1.0 + 0.015 * u
	r["pen"] = maxf(0.0, float(r["pen"]) - dt * 0.6)
	top *= 1.0 - float(r["pen"])
	var v := float(r["v"])
	r["v"] = lerpf(v, top, 1.0 - exp(-acc * dt)) if v < top else move_toward(v, top, dt * 4.0)
	r["s"] += float(r["v"]) * dt
	var a := runner(me)
	rh.freq = clampf(float(r["v"]) / (Clips.stride("corrida") * a.hip_h * 0.5), 2.3, 4.7)
	# teclas das outras mecânicas não contam como erro de ritmo
	rh.strict = not (Ctl.hit("a") or Ctl.hit("x") or Ctl.hit("up") or Ctl.hit("down") or Ctl.hit("b"))
	rh.step(dt)
	if hurdles > 0:
		_my_hurdles(r)
	var left := dist - float(r["s"])
	if left < 4.0 and left > 0.0 and Ctl.hit("a") and not r.has("dip") and (hurdles == 0 or int(r["h"]) >= hurdles) and (not relay or int(r["leg"]) == 3):
		# mergulho de peito: o ideal é a um metro da linha; cedo demais desequilibra
		var g := 1.0 - absf(left - 1.0) / 2.2
		r["dip"] = 0.045 * clampf(g, 0.0, 1.0) - (0.02 if left > 2.8 else 0.0)
		hud.pop("PEITO!" if g > 0.6 else ("CEDO" if left > 2.0 else "PEITO"), Hud.GOLD if g > 0.6 else Hud.WHITE)
	if float(r["s"]) >= dist:
		var over := (float(r["s"]) - dist) / maxf(float(r["v"]), 1.0)
		r["done"] = gun - over - float(r.get("dip", 0.0))
		_crossed(me)


## Faixa (em metros da perna) em que o tronco deve subir; x < 0 quando não há saída de bloco.
func _rise_win() -> Vector2:
	if relay and int(run[me]["leg"]) > 0:
		return Vector2(-1, -1)
	if hurdles > 0:
		return Vector2(6.0, 10.5)
	return Vector2(20.0, 32.0)


func _rise(r: Dictionary, leg_s: float, win: Vector2) -> void:
	r["rise"] = leg_s
	if leg_s < win.x:
		hud.pop("TRONCO CEDO", Hud.CORAL)
	elif leg_s <= win.y:
		hud.pop("TRANSIÇÃO PERFEITA" if absf(leg_s - (win.x + win.y) * 0.5) < (win.y - win.x) * 0.25 else "TRANSIÇÃO BOA", Hud.TEAL)
		Sfx.play("ok", 0.5)
	else:
		hud.pop("TRONCO TARDE", Hud.CORAL)
	note("tronco %.1f m" % leg_s)


func _judge(_n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.13 if q > 0.0 else 0.09)
	Sfx.play("passo", 0.5, 0.95 if _n["k"] == "left" else 1.05)
	if g == "ruim" or g == "perdeu":
		my_q = maxf(0.2, my_q - 0.02)
	# o corpo se acerta um pouco ao toque do jogador
	if q > 0.0:
		rh.pos += clampf(rh.last_err * rh.freq, -0.3, 0.3) * -0.22


# ------------------------------------------------------------------ barreiras

## Comprimento da passada na velocidade v; adj de -1 (encurta) a 1 (alonga), padrão: o direcional.
## Saindo dos blocos a passada cresce com a velocidade; entre as barreiras ela quase não muda (quem vem mais rápido
## aperta a barreira seguinte, quem vem devagar chega longe dela).
func _stride(v: float, adj := 9.0) -> float:
	var k := 1.0 + 0.07 * clampf(Ctl.dir.y if adj > 2.0 else adj, -1.0, 1.0)
	if hurdles > 0 and int(run[me]["h"]) > 0:
		# o intervalo feminino é 64 cm menor: as mesmas três passadas, mais curtas
		return (1.86 if not fem else 1.75) * pow(clampf(v, 4.0, 12.0) / 9.3, 0.35) * k
	return clampf(v / CAD, 0.5, 2.25) * k


## Pisadas previstas a partir da próxima, até a barreira.
func _plants(r: Dictionary, adj := 9.0) -> Array:
	var out: Array = []
	var hs := h_first + h_gap * int(r["h"])
	var p := float(r["pn"])
	var ls := _stride(float(r["v"]), adj)
	while p < hs - 0.6 and out.size() < 12:
		out.append(p)
		p += ls
	return out


func _my_hurdles(r: Dictionary) -> void:
	var k := int(r["h"])
	if k >= hurdles:
		return
	var hs := h_first + h_gap * k
	var s := float(r["s"])
	if float(r["jump"]) >= 0.0:
		# no ar: passa a barreira e cai do outro lado
		if s >= hs and not r.has("cleared"):
			r["cleared"] = true
			_clear(r, k)
			if float(r["fall"]) > 0.0:
				return
		if s >= float(r["land"]):
			r["jump"] = -1.0
			r["h"] = k + 1
			r.erase("cleared")
			r["pc"] = 0
			r["pn"] = s + _stride(float(r["v"])) * 0.92
		return
	if Ctl.hit("a") and hs - s < 7.0:
		r["arm"] = true
	if s >= float(r["pn"]):
		r["pc"] = int(r["pc"]) + 1
		var gap := hs - s
		if bool(r["arm"]) or gap < 1.25:
			_takeoff(r, k, gap, not bool(r["arm"]))
		else:
			r["pn"] = s + _stride(float(r["v"]))


func _takeoff(r: Dictionary, k: int, gap: float, forced: bool) -> void:
	r["arm"] = false
	r["jump"] = 0.0
	r["e"] = gap - H_TAKE
	r["alto"] = Ctl.held("a")
	r["forced"] = forced
	# perna de impulso: com 3 passadas entre barreiras o impulso é sempre na mesma perna
	r["wrong"] = k > 0 and int(r["pc"]) % 2 == 0
	r["land"] = h_first + h_gap * k + H_LAND + (0.15 if bool(r["alto"]) else 0.0)
	note("barreira %d e=%.2f passadas %d" % [k + 1, gap - H_TAKE, int(r["pc"])])


func _clear(r: Dictionary, k: int) -> void:
	var e := float(r["e"])
	var alto := bool(r.get("alto", false))
	var wrong := bool(r.get("wrong", false))
	var forced := bool(r.get("forced", false))
	var p := smoothstep(0.22, 0.8, absf(e)) * (0.45 if alto else 1.0) + (0.35 if wrong else 0.0)
	if forced:
		p = 1.0
	var hit := rng.randf() < p
	var hard := hit and (absf(e) > 0.7 or forced or rng.randf() < (0.15 if alto else 0.32))
	var why := "PERNA TROCADA · " if wrong else ""
	if not hit:
		if alto:
			r["v"] = float(r["v"]) * 0.975
			hud.pop(why + "PASSAGEM ALTA", Hud.GOLD)
		else:
			my_q = minf(1.0, my_q + 0.03)
			hud.pop(why + "PASSAGEM RASANTE", Hud.TEAL)
			Sfx.play("ok", 0.5)
		r["hard"] = false
		return
	_knock(me, k)
	if not hard:
		r["v"] = float(r["v"]) * 0.96
		hud.pop(why + "TOCOU A BARREIRA", Hud.WHITE)
		r["hard"] = false
		return
	if bool(r["hard"]):
		# segunda batida forte seguida: vai ao chão, levanta e termina
		r["fall"] = 1.9
		r["top_k"] = float(r["top_k"]) * 0.95
		r["hard"] = false
		r["jump"] = -1.0
		r["h"] = k + 1
		r.erase("cleared")
		r["pn"] = float(r["s"]) + 2.5
		r["pc"] = 0
		runner(me).play("queda", {"blend": 0.08, "loop": false})
		cam.shake = 0.8
		Sfx.play("queda", 0.8)
		Sfx.aww(0.8)
		hud.say("QUEDA", "Duas batidas fortes seguidas", Hud.CORAL, 1.6)
		note("queda na barreira %d" % (k + 1))
		return
	r["hard"] = true
	r["v"] = float(r["v"]) * 0.86
	r["stumble"] = 0.45
	my_q *= 0.9
	cam.shake = 0.5
	hud.pop(why + ("SEM ATAQUE · " if forced else "") + "BATEU FORTE", Hud.CORAL)


func _knock(i: int, k: int) -> void:
	var n: Node3D = bars[i][k]
	if n.has_meta("caiu"):
		return
	Sfx.play("barra")
	n.set_meta("caiu", true)
	var tw := create_tween()
	tw.tween_property(n, "rotation:x", 1.5, 0.32).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ revezamento

func _my_relay(r: Dictionary, dt: float) -> void:
	var leg := int(r["leg"])
	if leg >= 3:
		return
	var k := leg + 1
	var z0 := _zone0(k)
	var z1 := _zone1(k)
	var s := float(r["s"])
	var nxt := runner(me, k)
	var wait := z0 + 0.6
	# a receptora sai quando a companheira pisa a marca
	if not bool(r["rgo"]) and s >= wait - MARK_M[mark]:
		r["rgo"] = true
		r["rt"] = 0.0
		r["rs"] = wait
		r["rv"] = 0.0
		note("receptora sai, perna %d" % (k + 1))
	if bool(r["rgo"]):
		r["rt"] = float(r["rt"]) + dt
		var top := vmax * 0.925 * (0.9 + 0.1 * my_q) * float(r["lk"][k])
		if float(r["drop"]) >= 0.0:
			r["rv"] = move_toward(float(r["rv"]), 0.0, dt * 9.0)
		else:
			r["rv"] = lerpf(float(r["rv"]), top, 1.0 - exp(-dt / 1.05))
		r["rs"] = float(r["rs"]) + float(r["rv"]) * dt
		_place(nxt, me, float(r["rs"]))
		nxt.run_at(float(r["rv"]))
	r["cool"] = maxf(0.0, float(r["cool"]) - dt)
	var d := float(r["rs"]) - s
	var bpos := s + 0.5
	if float(r["drop"]) >= 0.0:
		# bastão no chão: quem recebeu apanha
		r["v"] = move_toward(float(r["v"]), 0.0, dt * 10.0)
		r["s"] = s + float(r["v"]) * dt
		r["drop"] = float(r["drop"]) + dt
		if (Ctl.hit("a") and float(r["drop"]) > 0.3) or float(r["drop"]) > 2.6:
			hud.pop("APANHOU", Hud.WHITE)
			_pass(r, k, float(r["rs"]), 0.5)
		return
	if bpos > z1:
		r["dq"] = true
		Sfx.aww(0.9)
		hud.say("DESCLASSIFICADA", "O bastão passou da zona de passagem", Hud.CORAL, 2.6)
		note("dq fora da zona")
		return
	if not bool(r["rgo"]):
		return
	var a_hit := Ctl.hit("a")
	var x_hit := Ctl.hit("x")
	if d < 0.25:
		hud.pop("ENGAVETOU", Hud.CORAL)
		r["v"] = float(r["v"]) * 0.85
		_pass(r, k, float(r["rs"]), float(r["rv"]) * 0.85)
		return
	if (a_hit or x_hit) and float(r["cool"]) <= 0.0:
		var over := x_hit
		var reach := 1.5 if over else 1.1
		if d > reach + 0.35:
			hud.pop("CEDO", Hud.CORAL)
			r["rv"] = float(r["rv"]) * 0.97
			r["cool"] = 0.4
			return
		if bpos < z0:
			r["dq"] = true
			Sfx.aww(0.9)
			hud.say("DESCLASSIFICADA", "Passagem antes da zona", Hud.CORAL, 2.6)
			return
		var drop := 0.0
		if d > reach:
			drop = 0.2 + 0.6 * (d - reach) / 0.35
		elif over and d > 1.3:
			drop = 0.12
		if rng.randf() < drop:
			r["drop"] = 0.0
			Sfx.play("barra", 0.5, 1.6)
			Sfx.aww(0.7)
			hud.say("BASTÃO NO CHÃO", "{a} apanha", Hud.CORAL, 1.6)
			note("bastão caiu d=%.2f por cima=%s" % [d, str(over)])
			return
		var good := d > reach - 0.45
		hud.pop(("POR CIMA" if over else "POR BAIXO") + (" · PERFEITA" if good else " · CURTA"), Hud.TEAL if good else Hud.GOLD)
		Sfx.play("perfeito" if good else "ok", 0.6)
		note("passagem perna %d d=%.2f" % [k + 1, d])
		_pass(r, k, s + d - 0.2, float(r["rv"]))


## O bastão passa para a perna k: a equipe avança até onde está a mão da receptora.
func _pass(r: Dictionary, k: int, s_new: float, v_new: float) -> void:
	var old := runner(me, k - 1)
	var nw := runner(me, k)
	batons[me].get_parent().remove_child(batons[me])
	nw.hold(1, batons[me])
	nw.grip[1] = 1.0
	old.grip[1] = 0.3
	old.set_meta("solta", float(r["v"]))
	old.set_meta("s", float(r["s"]))
	r["leg"] = k
	r["off"] = float(r["rs"]) - maxf(s_new, float(r["s"]))
	r["s"] = maxf(s_new, float(r["s"]))
	r["v"] = maxf(v_new, 0.5)
	r["rgo"] = false
	r["drop"] = -1.0


func _hand_over(i: int, leg: int) -> void:
	var old := runner(i, leg)
	var nw := runner(i, leg + 1)
	batons[i].get_parent().remove_child(batons[i])
	nw.hold(1, batons[i])
	nw.grip[1] = 1.0
	old.grip[1] = 0.3
	run[i]["leg"] = leg + 1
	old.set_meta("solta", float(run[i]["v"]))
	old.set_meta("s", float(run[i]["s"]))


# ------------------------------------------------------------------ rivais em cena

func _rival(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if float(r["done"]) > 0.0:
		# passa da linha desacelerando, anda um pouco e para: aí cada um reage ao que fez
		var stop := dist + 16.0 + 2.2 * float((i * 5) % 7)
		r["v"] = maxf(1.5 if float(r["s"]) < stop else 0.0, float(r["v"]) - dt * 3.0)
		r["s"] += float(r["v"]) * dt
		return
	var tt := gun - float(r["react"])
	if tt < 0.0:
		return
	r["pen"] = maxf(0.0, float(r["pen"]) - dt * 0.5)
	r["v"] = _curve(float(r["pk"]), r, tt, float(r["s"])) * (1.0 - float(r["pen"]))
	r["s"] += float(r["v"]) * dt
	if hurdles > 0 and int(r["h"]) < hurdles:
		var gap := h_first + h_gap * int(r["h"]) - float(r["s"])
		if gap < H_TAKE and float(r["jump"]) < 0.0:
			r["jump"] = 0.0
		if gap < 0.0:
			r["h"] += 1
			var sk := clampf((power(i) - 0.35) / 0.65, 0.0, 1.0)
			var x := rng.randf()
			if x < lerpf(0.05, 0.015, sk):
				_knock(i, int(r["h"]) - 1)
				r["pen"] = 0.12
			elif x < lerpf(0.2, 0.08, sk):
				_knock(i, int(r["h"]) - 1)
				r["pen"] = 0.03
	if relay and int(r["leg"]) < 3:
		var k := int(r["leg"]) + 1
		var wait := _zone0(k) + 0.6
		var nxt := runner(i, k)
		if not bool(r["rgo"]) and float(r["s"]) >= wait - float(r["mark"]):
			r["rgo"] = true
			r["rs"] = wait
			r["rv"] = 0.0
		if bool(r["rgo"]):
			r["rv"] = lerpf(float(r["rv"]), float(r["pk"]) * 0.97 * float(r["lk"][k]), 1.0 - exp(-dt / 1.05))
			r["rs"] = float(r["rs"]) + float(r["rv"]) * dt
			_place(nxt, i, float(r["rs"]))
			nxt.run_at(float(r["rv"]))
			if float(r["rs"]) - float(r["s"]) <= 1.2 or float(r["s"]) > _zone1(k) - 3.0:
				r["off"] = maxf(0.0, float(r["rs"]) - float(r["s"]))
				r["rgo"] = false
				_hand_over(i, int(r["leg"]))
				if rng.randf() < 0.02:
					r["pen"] = 1.0
					hud.pop("%s: BASTÃO NO CHÃO" % people[i]["pais"], Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 0.9)
	r["off"] = move_toward(float(r["off"]), 0.0, dt * 0.9)
	if float(r["s"]) >= dist:
		r["done"] = gun - (float(r["s"]) - dist) / maxf(float(r["v"]), 1.0)
		_crossed(i)


func _crossed(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	run[i]["place"] = pos
	var a := runner(i)
	var n := people.size()
	var eff := clampf(0.4 + dist / 1000.0, 0.4, 0.9)
	after(0.35 + 0.1 * float(i % 3), func() -> void: a.celebrate(pos, n, eff))
	if pos == 1:
		cheer(1.0)
		slow = 0.45
		after(0.9, func() -> void: slow = 1.0)
	if i == me:
		var better := 1
		for r: Dictionary in run:
			if float(r["done"]) > 0.0 and float(r["done"]) < float(run[me]["done"]):
				better += 1
		hud.say("%dº LUGAR" % better, Sport.fmt_time(run[me]["done"]) + " s", Hud.GOLD if better <= 3 else Hud.WHITE, 2.4)
		Sfx.play("bipe_fino", 0.5)
	_photo_check()


## Foto-finish: quando o jogador e alguém cruzam com menos de cinco centésimos, a câmera da linha mostra o corte.
func _photo_check() -> void:
	if pf_said or float(run[me]["done"]) <= 0.0:
		return
	var tm := float(run[me]["done"])
	for i in people.size():
		if i == me or float(run[i]["done"]) <= 0.0:
			continue
		if absf(float(run[i]["done"]) - tm) < 0.05:
			pf_said = true
			hud.say("FOTO-FINISH", "%s %s  ×  %s %s" % [people[me]["pais"], Sport.fmt_time(tm, 3), people[i]["pais"], Sport.fmt_time(run[i]["done"], 3)], Hud.GOLD, 2.6)
			slow = 0.35
			after(0.5, func() -> void: slow = 1.0)
			pf_t = 1.4
			note("foto-finish")
			return


## No ciclo CMU 09_01 o antepé passa sob o quadril perto dos
## quadros 5 e 27 de 44. O passo marca esse instante do apoio.
static func sync_stride(a: Athlete, beat: float, dt: float) -> void:
	if a.mode != 0 or a.clip != "corrida":
		return
	var period := Clips.length(a.clip)
	var contact := fposmod(beat * 0.5 + 5.0 / 44.0, 1.0) * period
	# tick integra também o tempo pendente quando pula quadros de
	# animação. Conservar a velocidade preserva o gesto individual.
	a.clip_t = fposmod(contact - (dt + a._owed) * a.speed, period)


func _animate(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if relay:
		for k in int(r["leg"]):
			var o := runner(i, k)
			if o.has_meta("solta"):
				var v := maxf(0.0, float(o.get_meta("solta")) - dt * 4.0)
				o.set_meta("solta", v)
				o.set_meta("s", float(o.get_meta("s")) + v * dt)
				_place(o, i, float(o.get_meta("s")))
				o.run_at(v)
	if not Sport.draw_anim and i != me:
		return
	var a := runner(i)
	if gun < float(r["react"]) and i != me:
		return
	if i == me and float(r["pow"]) == 0.0:
		return
	if i == me and float(r["drop"]) >= 0.0:
		return
	_place(a, i, float(r["s"]) + float(r["off"]))
	if i == me:
		r["off"] = move_toward(float(r["off"]), 0.0, dt * 0.9)
	if float(r["fall"]) > 0.0:
		return
	var v := float(r["v"])
	if float(r["jump"]) >= 0.0:
		r["jump"] = float(r["jump"]) + dt
		if a.clip != "barreira":
			var air := (H_TAKE + H_LAND) / maxf(v, 4.0)
			a.play("barreira", {"blend": 0.08, "speed": Clips.length("barreira") / maxf(air * 1.35, 0.3), "loop": false})
		if i != me and float(r["jump"]) > 0.5:
			r["jump"] = -1.0
			a.play("corrida", {"blend": 0.12})
		return
	elif a.clip == "barreira":
		a.play("corrida", {"blend": 0.12})
	a.run_at(v)
	if i == me and a.clip == "corrida" and float(r["done"]) < 0.0:
		sync_stride(a, rh.pos, dt)
	# tronco: baixo na saída, sobe na transição (no jogador, quando ele ergue), mergulho na linha
	var leg_s := float(r["s"]) - (int(r["leg"]) * 100.0 if relay else 0.0)
	var lean: float
	if relay and int(r["leg"]) > 0:
		lean = 14.0 * (1.0 - smoothstep(0.0, 12.0, leg_s))
	elif i == me and _rise_win().x >= 0.0:
		var rise := float(r["rise"])
		lean = lerpf(40.0, 22.0, smoothstep(0.0, 16.0, leg_s)) if rise < 0.0 else lerpf(22.0, 4.0, smoothstep(rise, rise + 6.0, leg_s))
	else:
		lean = 40.0 * (1.0 - smoothstep(0.0, 30.0 if hurdles == 0 else 10.0, leg_s))
	var dip := 0.0
	if float(r["done"]) < 0.0 and dist - float(r["s"]) < 1.6:
		if i == me:
			dip = 18.0 if r.has("dip") else 0.0
		else:
			dip = 16.0 * smoothstep(1.6, 0.4, dist - float(r["s"]))
	# Inclina o peito sem estalo e desfaz o gesto já do outro lado da linha.
	var tilt: Vector3 = a.layers.get(1, Vector3(lean * 0.35, 0, 0))
	a.layers[1] = tilt.lerp(Vector3(lean * 0.35 + dip, 0, 0), 1.0 - exp(-dt * 19.0))
	a.hip_turn = Quaternion(Vector3.RIGHT, deg_to_rad(lean * 0.65))


# ------------------------------------------------------------------ câmeras, placar, fim

func _cams(dt: float) -> void:
	if lap and state == "corrida" and pf_t <= 0.0:
		lap_cams(dt)
		return
	var r: Dictionary = run[me]
	var c := _pos(me, float(r["s"]))
	var f := c.basis.z
	var side := c.basis.x                # esquerda do corredor (para dentro do campo)
	var s := float(r["s"])
	if dolly != null and (not relay or int(r["leg"]) == 3):
		dolly.position.x = move_toward(dolly.position.x, clampf(c.origin.x - 12.0, -70.0, Venues.TL + 5.0), dt * 13.0)
	if state in ["ajuste", "marcas", "prontos", "volta", "dq"]:
		if state == "volta" and recall_who >= 0 and recall_who != me:
			var o := _pos(recall_who, 0.0)
			cam.to(o.origin + o.basis.z * 4.6 - o.basis.x * 2.6 + Vector3(0, 1.4, 0), o.origin + Vector3(0, 0.7, 0), 38, 2.5)
			return
		if state == "marcas" and st_t < 1.5:
			# às suas marcas: plano aberto por trás do juiz de partida, com a fila de blocos
			var bk := (starter_pos - starter_look)
			bk.y = 0.0
			bk = bk.normalized()
			cam.to(starter_pos + bk * 2.6 + Vector3(bk.z, 0, -bk.x) * 1.2 + Vector3(0, 1.1, 0), starter_look.lerp(starter_pos, 0.4) + Vector3(0, 0.6, 0), 40, 3.0)
			return
		cam.to(c.origin + f * 5.2 - side * 3.4 + Vector3(0, 1.5, 0), c.origin + Vector3(0, 0.6, 0) + side * 0.8, 40, 2.5)
		return
	if pf_t > 0.0:
		# câmera da linha de chegada, de dentro do campo, enquadrando o corte
		pf_t -= dt
		var fl := Vector3(Venues.TL, 0, Venues.TR + 4 * Venues.LANE)
		cam.to(Vector3(Venues.TL + 0.2, 2.2, Venues.TR - 7.0), fl + Vector3(0, 0.9, 0), 22, 20.0)
		return
	if float(r["done"]) > 0.0:
		# de frente, com lente longa, recuando junto com quem chegou (do lado do campo, que está sempre livre)
		cam.tripod = false
		cam.to(_pos(me, s + 6.5).origin + side * ((int(r["lane"]) + 0.5) * Venues.LANE + 1.4) + Vector3(0, 1.75, 0), c.origin + Vector3(0, 1.15, 0), 34, 4.0)
		return
	var u := smoothstep(0.0, 14.0, s)
	if TvCam.mode != 0:
		# nas outras vistas, a câmera de jogo vai atrás do corredor, mostrando o que vem pela frente
		if relay:
			cam.to(c.origin - f * 6.5 - side * 2.6 + Vector3(0, 3.6, 0), c.origin + f * 7.0 + Vector3(0, 0.8, 0), 52, 6.0)
			return
		if hurdles > 0:
			cam.to(c.origin - f * 5.4 - side * 2.4 + Vector3(0, 2.7, 0), c.origin + f * 5.0 + Vector3(0, 0.9, 0), 50, 7.0)
			return
	if relay:
		# a volta inteira é vista de dentro do campo, com a arquibancada ao fundo; na troca, abre para as duas
		var lead := 1.2
		if bool(r["rgo"]):
			lead = clampf((float(r["rs"]) - s) * 0.5, 1.2, 6.0)
		cam.to(c.origin + f * (5.6 + lead) + side * 7.4 + Vector3(0, 2.7, 0), c.origin + f * lead + Vector3(0, 0.95, 0) - side * 0.6, 42, 6.0)
		return
	# de fora da pista, sem passar das placas: a lente longa multiplica a distância (antes a câmera caía na torcida)
	cam.to(c.origin + f * lerpf(5.0, 6.4, u) - side * lerpf(4.0, 5.0, u) + Vector3(0, lerpf(1.5, 2.6, u), 0), c.origin + f * lerpf(0.0, 1.6, u) + Vector3(0, 0.95, 0) + side * 0.8, 42, 6.0)


## Os nomes na faixa da largada; depois da prova, com os tempos.
func _start_names() -> void:
	if nomes == null:
		return
	var rs: Array = []
	for L in range(8, 0, -1):
		var r := {"raia": L, "cod": "", "nome": ""}
		for i in people.size():
			if lane_of(i) == L - 1:
				r = {"raia": L, "cod": str(people[i]["pais"]), "nome": str(people[i]["sobrenome"]).to_upper(), "eu": i == me}
				if i < run.size() and float(run[i]["done"]) > 0.0 and not bool(run[i]["dq"]):
					r["txt"] = Sport.fmt_time(float(run[i]["done"]), 2)
		rs.append(r)
	nomes.muda({"raias": rs})


## Relógio da chegada: corre até o primeiro cruzar e para no tempo do vencedor.
func _clock() -> void:
	if clock.is_empty():
		return
	var first := 1.0e9
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			first = minf(first, float(r["done"]))
	var d := {"t": Sport.fmt_time(maxf(minf(gun, first), 0.0), 2 if first < 1.0e8 else 1), "parado": first < 1.0e8, "titulo": str(ev["prova"]).to_upper(), "sub": ("VENTO " + _wind_txt()) if not relay and not lap else ""}
	for c in clock:
		c.muda(d)


func _order() -> Array:
	var rows: Array = []
	var times: Array = []
	for r: Dictionary in run:
		if float(r["done"]) > 0.0 and not bool(r["dq"]):
			times.append(snappedf(float(r["done"]), 0.01))
	for i in people.size():
		var r: Dictionary = run[i]
		var dn := float(r["done"]) > 0.0 and not bool(r["dq"])
		var txt := ""
		if bool(r["dq"]):
			txt = "DQ"
		elif dn:
			# empate no centésimo: o foto-finish desempata no milésimo
			txt = Sport.fmt_time(r["done"], 3 if times.count(snappedf(float(r["done"]), 0.01)) > 1 else 2)
		var val := float(r["done"]) if dn else (5000.0 + i if bool(r["dq"]) else 3000.0 - float(r["s"]))
		rows.append({"p": people[i], "valor": val, "txt": txt, "i": i})
	return Sport.rank(rows, true)


func _end() -> void:
	_start_names.call_deferred()
	for i in people.size():
		var r: Dictionary = run[i]
		if float(r["done"]) < 0.0 and not bool(r["dq"]) and lap:
			r["done"] = lap_eta(i)
		elif float(r["done"]) < 0.0 and not bool(r["dq"]):
			# quem não chegou (o jogador saiu da prova): o tempo planejado, ou o que falta na velocidade atual
			var plan := float(r.get("alvo", 0.0)) + float(r["react"]) + rng.randfn(0.0, 0.03)
			if gun < 0.0:
				r["done"] = plan
			else:
				var ext := gun + maxf(0.02, (dist - float(r["s"])) / maxf(6.0, float(r["v"])))
				r["done"] = maxf(plan, ext) if r.has("alvo") else ext
	finish(_order(), 3.2)


func _after(dt: float) -> void:
	_starter(dt)
	for i in people.size():
		var r: Dictionary = run[i]
		if bool(r["dq"]) or gun < 0.0:
			continue
		r["v"] = maxf(0.0, float(r["v"]) - dt * 3.0)
		r["s"] += float(r["v"]) * dt
		_place(runner(i), i, float(r["s"]))
		var a := runner(i)
		a.run_at(float(r["v"]))
		a.hip_turn = a.hip_turn.slerp(Quaternion.IDENTITY, 1.0 - exp(-dt * 6.0))
		if a.layers.has(1):
			a.layers[1] = (a.layers[1] as Vector3) * exp(-dt * 6.0)
	_cams(dt)
	super._after(dt)


# ------------------------------------------------------------------ HUD

func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	h.clock(Sport.fmt_time(maxf(0.0, minf(gun, float(run[me]["done"]) if float(run[me]["done"]) > 0.0 else gun)), 2), str(ev["prova"]))
	if not relay and (not lap or wind_t >= 10.0 or (wind_t >= 0.0 and float(run[me]["done"]) > 0.0)):
		h.text(Vector2(h.W - 60, 206), "VENTO %s%s" % [_wind_txt(), "  · acima de 2,0: não vale recorde" if wind > 2.0 else ""], 20, Hud.WHITE, "texto_forte", 1, 5)
	if int(run[me]["card"]) == 1 and state in ["marcas", "prontos", "volta", "ajuste"]:
		h.text(Vector2(h.W * 0.5, 150), "CARTÃO AMARELO: mais uma queima e você está fora", 24, Hud.GOLD, "destaque", 0, 6)
	match state:
		"ajuste":
			if lap:
				lap_menu_hud(h)
			else:
				_choice_hud(h)
			return
		"marcas", "prontos":
			h.hint("Espere o tiro e aperte {a}  ·  reação abaixo de 0,100 s é queima", -1, 30)
			return
		"volta", "dq":
			return
	h.board(str(ev["prova"]), _order())
	if lap:
		_split_hud(h)
		lap_hud(h)
		return
	var r: Dictionary = run[me]
	h.bar(Rect2(h.W - 348, 178, 300, 10), clampf(float(r["s"]) / dist, 0, 1), Hud.CORAL)
	if float(r["done"]) > 0.0 or bool(r["dq"]):
		return
	if float(r["pow"]) == 0.0:
		h.hint("{a} LARGAR!", -1, 44)
		return
	_split_hud(h)
	rh.draw(h)
	var leg_s := float(r["s"]) - (int(r["leg"]) * 100.0 if relay else 0.0)
	h.text(Vector2(h.W * 0.5, h.H - 186), _phase_name(r, leg_s), 22, Hud.WHITE, "destaque", 0, 6)
	var win := _rise_win()
	if win.x >= 0.0 and float(r["rise"]) < 0.0:
		# faixa para erguer o tronco
		var span := win.y + 8.0
		var q4 := (win.y - win.x) * 0.25
		h.bar(Rect2(h.W * 0.5 - 200, h.H - 240, 400, 14), leg_s / span, Hud.TEAL, Vector2(win.x / span, win.y / span), Vector2((win.x + q4) / span, (win.y - q4) / span), "TRONCO BAIXO: erga na faixa")
		h.hint(rh.cue() + " no ritmo  ·  {up} ergue o tronco na faixa", h.H - 50, 24)
		return
	if hurdles > 0 and int(r["h"]) < hurdles:
		_hurdle_hud(h, r)
		h.hint("{up}{down} alonga ou encurta a passada  ·  {a} ataca na próxima pisada (segure: passagem alta)", h.H - 50, 22)
		return
	if relay and int(r["leg"]) < 3:
		_relay_hud(h, r)
		return
	h.hint(rh.cue() + " no ritmo das passadas  ·  {a} projeta o peito a 1 m da linha", h.H - 50, 24)


func _phase_name(r: Dictionary, leg_s: float) -> String:
	if relay:
		return "PERNA %d · %s" % [int(r["leg"]) + 1, "CURVA" if int(r["leg"]) % 2 == 0 else "RETA"]
	if float(r["rise"]) < 0.0 and _rise_win().x >= 0.0:
		return "SAÍDA · ACELERAÇÃO"
	if hurdles > 0:
		return ("BARREIRA %d DE %d" % [int(r["h"]) + 1, hurdles]) if int(r["h"]) < hurdles else "RETA FINAL"
	return "VELOCIDADE MÁXIMA" if leg_s < 60.0 else "MANUTENÇÃO"


func _choice_hud(h: Hud) -> void:
	var names: Array = MARKS if relay else BLOCKS
	var tips: Array = MARK_TIP if relay else BLOCK_TIP
	var w := 640.0
	var r0 := Rect2(h.W * 0.5 - w * 0.5, h.H * 0.5 - 150, w, 300)
	h.rect(r0, Color(Hud.NAVY, 0.9), 12)
	h.text(Vector2(h.W * 0.5, r0.position.y + 34), "MARCA DE SAÍDA DAS RECEPTORAS" if relay else "AJUSTE DOS BLOCOS", 28, Hud.GOLD, "destaque", 0, 5)
	for k in 3:
		var y := r0.position.y + 92 + k * 66
		var on := k == pick
		if on:
			h.slab(Rect2(r0.position.x + 30, y - 26, w - 60, 54), Color(Hud.TEAL, 0.35), 10)
		var lab: String = names[k]
		if relay:
			lab += " (%s m)" % Sport.num(MARK_M[k], 1)
		h.text(Vector2(r0.position.x + 60, y - 8), lab, 26, Hud.WHITE if on else Color(1, 1, 1, 0.6), "texto_forte", -1, 4)
		h.text(Vector2(r0.position.x + 60, y + 15), str(tips[k]), 18, Hud.WHITE if on else Color(1, 1, 1, 0.5), "texto", -1, 3)
	h.hint("{up}{down} escolhe  ·  {a} confirma", h.H - 50, 26)


## Faixa das barreiras: pisadas previstas até a próxima barreira e a faixa boa de impulso.
func _hurdle_hud(h: Hud, r: Dictionary) -> void:
	var hs := h_first + h_gap * int(r["h"])
	var s := float(r["s"])
	var span := 9.0
	var rc := Rect2(h.W * 0.5 - 330, h.H - 262, 660, 44)
	h.rect(rc.grow(5), Color(Hud.NAVY, 0.88), 10)
	var X := func(p: float) -> float: return rc.position.x + rc.size.x * clampf(1.0 - (hs - p) / span, 0.0, 1.0)
	var g0: float = X.call(hs - H_TAKE - 0.22)
	var g1: float = X.call(hs - H_TAKE + 0.22)
	h.draw_rect(Rect2(g0, rc.position.y, g1 - g0, rc.size.y), Color(Hud.TEAL, 0.55))
	var o0: float = X.call(hs - H_TAKE - 0.6)
	var o1: float = X.call(hs - H_TAKE + 0.6)
	h.draw_rect(Rect2(o0, rc.position.y + rc.size.y - 6, o1 - o0, 6), Color(Hud.GOLD, 0.6))
	var hx: float = X.call(hs)
	h.draw_rect(Rect2(hx - 3, rc.position.y - 6, 6, rc.size.y + 12), Color.WHITE)
	h.text(Vector2(hx, rc.position.y - 18), "BARREIRA", 16, Hud.WHITE, "texto_forte", 0, 4)
	if float(r["jump"]) < 0.0:
		var pl := _plants(r)
		for k in pl.size():
			var x: float = X.call(float(pl[k]))
			if x <= rc.position.x + 1.0:
				continue
			var take := bool(r["arm"]) and k == 0
			var c := Hud.GOLD if take else (Color.WHITE if k == 0 else Color(1, 1, 1, 0.55))
			h.draw_circle(Vector2(x, rc.position.y + rc.size.y * 0.5), 9.0 if k == 0 else 7.0, c, true, -1, true)
		if int(r["h"]) > 0:
			h.text(Vector2(rc.position.x - 24, rc.position.y + rc.size.y * 0.5), "%d" % int(r["pc"]), 26, Hud.GOLD, "numero", 1, 4)
		if bool(r["arm"]):
			h.text(Vector2(rc.end.x + 18, rc.position.y + rc.size.y * 0.5), "ATAQUE", 20, Hud.GOLD, "destaque", -1, 4)
	var mx: float = X.call(s)
	h.draw_rect(Rect2(mx - 2, rc.position.y + 4, 4, rc.size.y - 8), Hud.CORAL)


func _relay_hud(h: Hud, r: Dictionary) -> void:
	var k := int(r["leg"]) + 1
	var s := float(r["s"])
	var z0 := _zone0(k)
	var z1 := _zone1(k)
	if z0 - s > 26.0:
		h.hint(rh.cue() + " no ritmo  ·  zona de passagem em %d m" % int(z0 - s), h.H - 50, 24)
		return
	var rc := Rect2(h.W * 0.5 - 330, h.H - 262, 660, 40)
	var a0 := z0 - 12.0
	var X := func(p: float) -> float: return rc.position.x + rc.size.x * clampf((p - a0) / (z1 + 2.0 - a0), 0.0, 1.0)
	h.rect(rc.grow(5), Color(Hud.NAVY, 0.88), 10)
	var x0: float = X.call(z0)
	var x1: float = X.call(z1)
	h.draw_rect(Rect2(x0, rc.position.y, x1 - x0, rc.size.y), Color(Hud.GOLD, 0.35))
	h.text(Vector2((x0 + x1) * 0.5, rc.position.y - 16), "ZONA DE PASSAGEM (30 m)", 16, Hud.WHITE, "texto_forte", 0, 4)
	var mk: float = X.call(z0 + 0.6 - MARK_M[mark])
	h.draw_rect(Rect2(mk - 2, rc.position.y - 6, 4, rc.size.y + 12), Color("#58e08a"))
	h.draw_circle(Vector2(X.call(s + 0.5), rc.position.y + rc.size.y * 0.5), 9, Hud.CORAL, true, -1, true)
	var rs := float(r["rs"]) if bool(r["rgo"]) else z0 + 0.6
	h.draw_circle(Vector2(X.call(rs), rc.position.y + rc.size.y * 0.5), 9, Hud.TEAL, true, -1, true)
	if float(r["drop"]) >= 0.0:
		h.hint("{a} apanha o bastão!", h.H - 50, 30)
		return
	if bool(r["rgo"]):
		var d := rs - s
		var ok_a := d <= 1.1 and d > 0.25
		var ok_x := d <= 1.5 and d > 0.25
		h.text(Vector2(h.W * 0.5, h.H - 300), "DISTÂNCIA %s m" % Sport.num(d, 1), 24, Hud.TEAL if ok_a else (Hud.GOLD if ok_x else Hud.WHITE), "destaque", 0, 5)
		h.hint("{a} passa por baixo (alcance 1,1 m)  ·  {x} por cima (1,5 m, cai mais)", h.H - 50, 24)
	else:
		h.hint("A receptora sai quando você pisa a marca verde  ·  " + rh.cue(), h.H - 50, 24)


# ------------------------------------------------------------------ robô

func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	bot_t += dt
	var r: Dictionary = run[me]
	if lap and (state == "ajuste" or (state == "corrida" and float(r["pow"]) > 0.0)):
		lap_bot(dt)
		return
	match state:
		"ajuste":
			if bot_pick < 0:
				bot_pick = rng.randi() % 3
			if st_t > 0.6:
				var tick := int(bot_t * 10) % 2 == 0
				if pick != bot_pick:
					Ctl.bot_dir.y = ((1.0 if pick > bot_pick else -1.0) if tick else 0.0)
				else:
					Ctl.bot_btn["a"] = tick
			return
		"prontos":
			# teste: QUEIMA=n faz o robô queimar as n primeiras largadas
			if bot_fs < dbg_fs and st_t > set_t - 0.3 and bot_seq != seq:
				bot_fs += 1
				bot_seq = seq
				Ctl.bot_btn["a"] = true
			return
		"corrida":
			pass
		_:
			return
	if float(r["done"]) > 0.0 or bool(r["dq"]):
		return
	if float(r["pow"]) == 0.0:
		Ctl.bot_btn["a"] = gun > bot_rt
		bot_rise = rng.randf_range(_rise_win().x - 3.0, _rise_win().y + 2.0)
		return
	rh.bot(0.8, rng)
	var leg_s := float(r["s"]) - (int(r["leg"]) * 100.0 if relay else 0.0)
	if _rise_win().x >= 0.0 and float(r["rise"]) < 0.0:
		Ctl.bot_dir.y = 1.0 if leg_s > bot_rise else 0.0
		return
	if hurdles > 0 and int(r["h"]) < hurdles:
		_bot_hurdles(r)
		return
	if relay and int(r["leg"]) < 3:
		if float(r["drop"]) >= 0.0:
			Ctl.bot_btn["a"] = float(r["drop"]) > 0.6
		elif bool(r["rgo"]):
			var d := float(r["rs"]) - float(r["s"])
			if bot_off == 0.0:
				bot_off = rng.randfn(0.0, 0.13) + 0.0001
				bot_kind = 1 if rng.randf() < 0.3 else 0
			var reach := 1.5 if bot_kind == 1 else 1.1
			if d < reach - 0.15 + bot_off:
				Ctl.bot_btn["x" if bot_kind == 1 else "a"] = true
				bot_off = 0.0
		return
	if bot_off == 0.0:
		bot_off = rng.randfn(0.0, 0.25) + 0.0001
	Ctl.bot_btn["a"] = dist - float(r["s"]) < 1.05 + bot_off


## Robô nas barreiras: escolhe a pisada mais perto da faixa, acerta a passada e ataca na pisada anterior.
func _bot_hurdles(r: Dictionary) -> void:
	if float(r["jump"]) >= 0.0:
		bot_off = 0.0
		Ctl.bot_btn["a"] = bot_kind == 1
		return
	if bot_off == 0.0:
		bot_off = rng.randfn(0.0, 0.26) + 0.0001
		bot_kind = 1 if rng.randf() < 0.2 else 0
	var hs := h_first + h_gap * int(r["h"])
	var pl := _plants(r, 0.0)
	if pl.is_empty():
		return
	var best := 0
	for k in pl.size():
		if absf(hs - float(pl[k]) - H_TAKE - bot_off) < absf(hs - float(pl[best]) - H_TAKE - bot_off):
			best = k
	# segura a correção que leva a pisada escolhida para a faixa (cada passada que falta muda 7% no máximo)
	var e := hs - float(pl[best]) - H_TAKE - bot_off
	if best >= 1:
		Ctl.bot_dir.y = clampf(e / (best * 0.07 * _stride(float(r["v"]), 0.0)), -1.0, 1.0)
	if best == 0 and not bool(r["arm"]):
		Ctl.bot_btn["a"] = true
	elif bool(r["arm"]) and bot_kind == 1:
		Ctl.bot_btn["a"] = true


func vale_recorde(_i: int) -> bool:
	return wind <= 2.0 or dist > 200.0 or relay
