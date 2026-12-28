extends Sport
## Remo (skiff simples) e canoagem velocidade (K1): final direta em oito raias.
## Não há trilha de ritmo: o jogador rema no tempo que quiser. Voga alta anda mais e gasta mais energia, remada
## fora do tempo freia, vento e marola tiram o barco da linha e a boia tocada custa velocidade.
## Os rivais remam com a mesma física (`_phys`), cada um com um plano de prova (`_ai`).

const TD_ROW := 0.72               # duração da puxada do remo (s)
const RMIN_ROW := 0.42             # volta mínima antes da próxima entrada
const TD_KAY := 0.30               # duração da remada do caiaque
const TMIN_KAY := 0.33             # intervalo mínimo entre remadas
const REST_ROW := 0.5              # a energia só volta depois disto na volta
const REST_KAY := 0.36
## O que vento, correção de rumo e erros custam em média sobre o plano ideal (medido com o robô).
const LOSS_ROW := 0.985
const LOSS_KAY := 1.005
const EV_CATCH := 1
const EV_CLEAN := 2
const EV_CRAB := 4
const EV_RUSH := 8
const EV_BUOY := 16
const EV_TIP := 32
const EV_SHORT := 64

var LANE := 7.0
var kind := "remo"
var kay := false
var L := 300.0                     # metros percorridos no jogo
var K := 1.0                       # quantos metros da prova vale cada metro do jogo
var run: Array = []
var gun := -1.0
var set_t := 0.0
var state := "apresenta"           # apresenta, atencao, prova, fora
var warned := false                # já levou advertência por queimar a largada
var energy := 1.0
var water: Sea
var fx: GPUParticles3D
var fx2: GPUParticles3D
var lim := 1.6                     # folga lateral até a boia
var C := 0.004                     # arrasto (desaceleração = C·v³)
var F0 := 1.0                      # força da remada
var G := 0.2                     # energia que volta por segundo de descanso
var D := 0.0935                    # energia de uma remada cheia
var w0 := 0.0                      # vento lateral constante (m/s, + para o lado da câmera)
var gusts: Array = []              # rajadas [início, duração, força]
var swells: Array = []             # marolas [instante, lado]
var launch: Node3D                 # lancha do árbitro
var light: Dictionary = {}         # semáforo da largada
var gates: Array = []              # suportes da proa (canoagem), afundam no sinal
var board: Dictionary = {}
var board_t := 0.0
var last_ev := ""
var last_ev_t := 9.0
var last_ev_c := Color.WHITE
var bot_tap := 0
var dbg := {}                      # contagem dos eventos do jogador (DBG=1 imprime no fim)


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	kay = kind == "caiaque"
	L = float(ev["p"]["dist"])
	K = float(ev["p"]["escala"])
	LANE = float(ev["p"].get("raia", 7.0))
	if kay:
		C = 0.0058
		G = 0.19
		D = 0.0252
		lim = LANE * 0.5 - 1.0
	else:
		lim = LANE * 0.5 - 2.9
	var sc: Dictionary = Venues.regatta(self, L, LANE, str(ev["p"].get("ceu", "manha")), {"k": K, "caiaque": kay, "prova": str(ev["prova"])})
	water = sc["agua"]
	launch = sc["lancha"]
	light = sc["luz"]
	gates = sc["botas"]
	board = sc["placar"]
	fx = Fx.burst(self, "agua", 18)
	fx2 = Fx.burst(self, "agua", 18)
	# força para um barco de referência andar na velocidade do meio da faixa
	var fa: Array = ev["p"]["faixa"]
	var vref := L * K / ((float(fa[0]) + float(fa[1])) * 0.5)
	F0 = 1.3 * C * vref * vref * vref / (0.6 if kay else 0.41)
	w0 = rng.randf_range(0.10, 0.26) * (1.0 if rng.randf() < 0.5 else -1.0)
	var tg := rng.randf_range(7.0, 11.0)
	while tg < 200.0:
		gusts.append([tg, rng.randf_range(3.0, 4.5), rng.randf_range(0.4, 0.75) * (signf(w0) if rng.randf() < 0.7 else -signf(w0))])
		tg += rng.randf_range(9.0, 15.0)
	tg = rng.randf_range(13.0, 19.0)
	while tg < 200.0:
		swells.append([tg, 1.0 if rng.randf() < 0.5 else -1.0])
		tg += rng.randf_range(17.0, 26.0)
	var kinds := ["regular", "saida", "chegada"]
	for i in people.size():
		var c := Person.col(people[i]["pais"], 0)
		var c2 := Person.col(people[i]["pais"], 1)
		var n := Node3D.new()
		add_child(n)
		var raia: int = [3, 4, 2, 5, 1, 6, 0, 7][(i - me + 8) % 8]
		var barco := Barcos.caiaque(c, c2, people[i]["pais"], false, raia + 1) if kay else Barcos.skiff(c, c2, people[i]["pais"], raia + 1)
		n.add_child(barco)
		var d := {"node": n, "lane": raia, "assento": barco.get_node_or_null("assento"), "s": 0.0, "v": 0.0, "y": 0.0, "h": 0.0, "lean": 0.0, "lw": 0.0, "E": 1.0, "st": "rec", "ut": 9.0, "pf": 1.0, "pw": false,
			"side": 1, "since": 9.0, "spm": 0.0, "q": 0.8, "cool": 0.0, "was": false, "done": -1.0, "k": 1.0, "ph": 0.0, "n": 0, "rel": 0.97, "next": 0.0, "resp": 0, "rcool": 0.0, "sim": false,
			"react": rng.randf_range(0.16, 0.38), "swl": 0, "tm": 0.0, "due": 0.0, "go": false}
		d["load_k"] = athlete_plan(i) if i != me else 0.0
		d["plan"] = _plan(kinds[rng.randi() % 3] if i != me else "regular", clampf(0.45 + 0.5 * power(i), 0.4, 0.97) if i != me else 0.8)
		if kay:
			var p := Gear.paddle()
			n.add_child(p)
			d["pad"] = p
		else:
			d["oars"] = []
			for s: float in [1.0, -1.0]:
				var o := Barcos.remo(c, c2, s)
				n.add_child(o)
				d["oars"].append(o)
		ath[i].get_parent().remove_child(ath[i])
		n.add_child(ath[i])
		if not kay:
			ath[i].rotation.y = PI       # remador de costas para a proa
		else:
			ath[i].position.y = -0.07
		run.append(d)
	# rivais: a força de cada um é acertada para o plano dele fechar no tempo sorteado
	for i in people.size():
		var r: Dictionary = run[i]
		var pw := 0.62 + 0.25 * float(P()["forca"]) if i == me else power(i)
		var tt := (lerpf(float(fa[0]), float(fa[1]), clampf((pw - 0.35) / 0.65, 0, 1.05)) + (0.0 if i == me else rng.randfn(0.0, 0.25 * K / 4.762))) / K
		r["tt"] = tt
		var k := 1.0
		# no mesmo passo da prova: com passo largo sobrava fôlego na água e o rival chegava meio minuto antes da conta
		for _n in 3:
			k *= pow(_sim(r, k) / (tt * (LOSS_KAY if kay else LOSS_ROW)), 3.0)
		# o jogador recebe a força de quem cumpriria o plano padrão no tempo da sua seleção
		r["k"] = k * (float(ev["p"].get("eu", 1.0)) * byd(1.06, 1.0, 0.96) if i == me else 1.0)
	if OS.has_environment("DBGSIM"):
		_sim(run[me], float(run[me]["k"]), 0.05)
		_sim(run[me], float(run[me]["k"]), 1.0 / 60.0)
		_sim(run[me], float(run[me]["k"]), 0.005)
	for i in people.size():
		_place(i)
	intro_len = 6.0
	hype_base = 0.2


## Plano de prova: voga de saída, de cruzeiro e de arrancada (remadas por minuto) e onde a arrancada começa.
func _plan(tipo: String, skill: float) -> Dictionary:
	var p: Dictionary
	match tipo:
		"saida": p = {"n0": 10, "r0": 43.0, "cruise": 34.0, "at": 0.88, "sprint": 38.0}
		"chegada": p = {"n0": 5, "r0": 40.0, "cruise": 33.5, "at": 0.68, "sprint": 39.5}
		_: p = {"n0": 6, "r0": 42.0, "cruise": 34.5, "at": 0.8, "sprint": 39.0}
	if kay:
		p["n0"] = int(p["n0"]) * 2
		for key: String in ["r0", "cruise", "sprint"]:
			p[key] = float(p[key]) * 3.5
	p["tipo"] = tipo
	p["skill"] = skill
	return p


## Corre o plano de um rival sem vento nem erro e devolve o tempo (s de jogo).
func _sim(r: Dictionary, k: float, sdt := 1.0 / 60.0) -> float:
	var b := {"s": 0.0, "v": 0.0, "y": 0.0, "h": 0.0, "lean": 0.0, "lw": 0.0, "E": 1.0, "st": "rec", "ut": 9.0, "pf": 1.0, "pw": false, "side": 1, "since": 9.0, "spm": 0.0, "q": 0.8, "cool": 0.0,
		"was": false, "k": k, "n": 0, "rel": 0.97, "next": 0.0, "resp": 0, "rcool": 0.0, "sim": true, "plan": r["plan"], "lane": 0, "tm": 0.0, "due": 0.0, "go": false}
	var tt := 0.0
	while float(b["s"]) < L and tt < 400.0:
		_phys(b, sdt, _ai(b), 0.0, float(r["load_k"]))
		tt += sdt
	if OS.has_environment("DBGSIM"):
		print("SIM dt %.3f k %.3f t %.2f E %.2f n %d" % [sdt, k, tt, b["E"], b["n"]])
	return tt + 0.27      # reação média


func _z(i: int) -> float:
	return (float(run[i]["lane"]) - 3.5) * LANE


func _wind(tm: float) -> float:
	var w := w0
	for g: Array in gusts:
		var u := (tm - float(g[0])) / float(g[1])
		if u > 0.0 and u < 1.0:
			w += float(g[2]) * sin(PI * u)
	return w


## Rajada que está para chegar ou soprando: [força, segundos até ela (0 = já soprando)].
func _gust_now() -> Array:
	for g: Array in gusts:
		if gun > float(g[0]) - 1.6 and gun < float(g[0]) + float(g[1]):
			return [float(g[2]), maxf(0.0, float(g[0]) - gun)]
	return []


# ------------------------------------------------------------------ física comum (jogador, rivais e simulação)

## Um passo do barco. inp: {hold, tap, power, steer}. Devolve os eventos (EV_*).
func _phys(r: Dictionary, dt: float, inp: Dictionary, wind: float, load_k := 0.0) -> int:
	var out := 0
	var E := float(r["E"])
	var v := float(r["v"])
	var fat := 0.55 + 0.45 * smoothstep(0.0, 0.3, E)
	var acc := 0.0
	var st: String = r["st"]
	var ut := float(r["ut"]) + dt
	r["since"] = float(r["since"]) + dt
	r["tm"] = float(r["tm"]) + dt
	if kay:
		E += G * clampf(float(r["since"]) - REST_KAY, 0.0, dt)
		var tap := int(inp["tap"])
		if st == "brace":
			if ut > 1.0:
				st = "rec"
		elif tap != 0:
			var weak := float(r["since"]) < TMIN_KAY
			r["pf"] = 0.45 if weak else 1.0
			r["pw"] = bool(inp["power"]) and E > 0.05
			r["h"] = float(r["h"]) - tap * 0.045 * float(r["pf"])
			r["lw"] = float(r["lw"]) + tap * 3.3 * (1.6 if weak else 1.0) * (1.2 if r["pw"] else 1.0)
			if float(r["since"]) < 3.0:
				r["spm"] = lerpf(float(r["spm"]), 60.0 / maxf(0.2, float(r["since"])), 0.35) if float(r["spm"]) > 1.0 else 60.0 / maxf(0.2, float(r["since"]))
			r["q"] = lerpf(float(r["q"]), 0.2 if weak else (0.6 if tap == int(r["side"]) else 1.0), 0.25)
			r["same"] = tap == int(r["side"])
			r["side"] = tap
			r["since"] = 0.0
			r["n"] = int(r["n"]) + 1
			st = "drive"
			ut = dt
			out |= EV_CATCH | (EV_RUSH if weak else 0)
		if st == "drive":
			# a remada empurra por TD_KAY segundos, contados sem depender do tamanho do passo
			var use := clampf(TD_KAY - (ut - dt), 0.0, dt)
			if use > 0.0:
				var bal := 1.0 - 0.3 * smoothstep(0.45, 1.0, absf(float(r["lean"])))
				acc = F0 * float(r["k"]) * fat * float(r["pf"]) * (1.15 if r["pw"] else 1.0) * bal * use / dt
				E -= D / TD_KAY * use * (1.5 if r["pw"] else 1.0) * float(r["pf"])
			if ut >= TD_KAY:
				st = "rec"
		# equilíbrio: o caiaque balança para o lado da remada e volta sozinho
		var lw := float(r["lw"])
		var lean := float(r["lean"])
		var nsub := int(ceilf(dt * 60.0 - 0.01))
		for _k in nsub:
			lw += (-100.0 * lean - 5.0 * lw) * dt / nsub
			lean += lw * dt / nsub
		if absf(lean) > 1.0 and st != "brace":
			st = "brace"
			ut = 0.0
			v *= 0.82
			lean *= 0.35
			lw = 0.0
			out |= EV_TIP
		r["lw"] = lw
		r["lean"] = lean
		r["h"] = float(r["h"]) * exp(-0.6 * dt)
	else:
		var hold := bool(inp["hold"])
		if st == "rec":
			E += G * clampf(ut - REST_ROW, 0.0, dt)
		match st:
			"rec":
				if hold and not bool(r["was"]):
					var rushed := ut < RMIN_ROW
					r["pf"] = 0.55 if rushed else 1.0
					if rushed:
						v *= 0.975
					r["pw"] = bool(inp["power"]) and E > 0.05
					if float(r["since"]) < 4.0:
						r["spm"] = lerpf(float(r["spm"]), 60.0 / maxf(0.5, float(r["since"])), 0.5) if float(r["spm"]) > 1.0 else 60.0 / maxf(0.5, float(r["since"]))
					r["since"] = 0.0
					r["n"] = int(r["n"]) + 1
					st = "drive"
					ut = 0.0
					out |= EV_CATCH | (EV_RUSH if rushed else 0)
			"drive":
				var u := ut / TD_ROW
				var start := clampf((ut - dt) / TD_ROW, 0.0, 1.0)
				var stop := minf(1.0, u)
				if stop > start:
					# Impulso da pá no trecho da puxada que coube no passo.
					var stroke := (cos(PI * start) - cos(PI * stop)) * 0.5 * TD_ROW / dt
					acc = F0 * float(r["k"]) * fat * float(r["pf"]) * (1.15 if r["pw"] else 1.0) * stroke
					E -= D * (stop - start) * (1.5 if r["pw"] else 1.0)
				if u > 1.1:
					v *= exp(-0.9 * minf(dt, ut - TD_ROW * 1.1))
				if not hold:
					st = "rec"
					ut = 0.0
					var good := u >= 0.85 and u <= 1.1
					r["q"] = lerpf(float(r["q"]), 1.0 if good else clampf(u, 0.2, 0.7), 0.3)
					out |= EV_CLEAN if good else (EV_SHORT if u < 0.85 else 0)
				elif u > 1.32:
					v *= 0.74
					st = "crab"
					ut = 0.0
					r["q"] = float(r["q"]) * 0.6
					out |= EV_CRAB
			"crab":
				if ut > 0.9 and not hold:
					st = "rec"
					ut = RMIN_ROW
		r["was"] = hold
		var steer := clampf(float(inp["steer"]), -1, 1)
		if absf(steer) > 0.1:
			acc *= 0.93
		r["h"] = lerpf(float(r["h"]), steer * 0.14, 1.0 - exp(-0.5 * dt))
	r["y"] = float(r["y"]) + (v * sin(float(r["h"])) + wind * (0.5 if kay else 0.7)) * dt
	r["cool"] = float(r["cool"]) - dt
	if absf(float(r["y"])) > lim:
		var sg := signf(float(r["y"]))
		r["y"] = sg * lim * 0.97
		r["h"] = -sg * 0.05
		if float(r["cool"]) <= 0.0:
			v *= 0.88
			r["cool"] = 1.2
			out |= EV_BUOY
	if load_k != 0.0:
		acc *= 1.0 + 0.055 * load_k
		E -= maxf(float(r["E"]) - E, 0.0) * 0.14 * load_k
	# Integra o arrasto cúbico entre dois meios impulsos da pá.
	var before := v
	var mid := v + 0.5 * acc * dt
	v = maxf(0.0, mid / sqrt(1.0 + 2.0 * C * mid * mid * dt) + 0.5 * acc * dt)
	r["E"] = clampf(E, 0.0, 1.0)
	r["v"] = v
	r["s"] = float(r["s"]) + 0.5 * (before + v) * dt
	r["st"] = st
	r["ut"] = ut
	return out


## Decisão de um remador automático (rivais, simulação e robô de teste): mesmos comandos do jogador.
func _ai(r: Dictionary) -> Dictionary:
	var p: Dictionary = r["plan"]
	var sim := bool(r["sim"])
	var sk := 1.0 if sim else float(p["skill"])
	var u := float(r["s"]) / L
	var E := float(r["E"])
	var sprint := u >= float(p["at"]) or int(r["resp"]) > 0
	var want := float(p["r0"]) if int(r["n"]) < int(p["n0"]) else (float(p["sprint"]) if sprint else float(p["cruise"]))
	if int(r["resp"]) > 0 and u < float(p["at"]):
		want = float(p["cruise"]) + (4.0 if not kay else 14.0)
	if E < 0.1 and u < 0.94:
		want = minf(want, float(p["cruise"]) - (3.0 if not kay else 10.0))
	var cyc := 60.0 / want
	var inp := {"hold": false, "tap": 0, "power": sprint and E > 0.22 and u > 0.5, "steer": 0.0}
	var y := float(r["y"])
	if kay:
		if r["st"] != "brace" and float(r["tm"]) >= float(r["due"]):
			var side := -int(r["side"])
			# corrige o rumo repetindo o lado para onde o barco escapou
			if not sim and absf(y) > lim * (0.75 - 0.4 * sk) and absf(float(r["lean"])) < 0.3 and signf(y) == float(r["side"]):
				side = int(r["side"])
			inp["tap"] = side
			r["due"] = (float(r["tm"]) if int(r["n"]) == 0 else maxf(float(r["due"]), float(r["tm"]) - cyc)) + cyc * (1.0 if sim else 1.0 + rng.randfn(0.0, 0.05 * (1.0 - sk)))
	else:
		match r["st"]:
			"rec":
				if not bool(r["go"]) and float(r["tm"]) >= float(r["due"]) and float(r["ut"]) > RMIN_ROW + 0.02:
					r["go"] = true
					r["rel"] = 0.97 if sim else clampf(0.97 + rng.randfn(0.0, 0.16 * (1.0 - sk)), 0.6, 1.4)
					r["due"] = (float(r["tm"]) if int(r["n"]) == 0 else maxf(float(r["due"]), float(r["tm"]) - cyc)) + cyc * (1.0 if sim else 1.0 + rng.randfn(0.0, 0.05 * (1.0 - sk)))
				inp["hold"] = bool(r["go"])
			"drive":
				r["go"] = false
				inp["hold"] = float(r["ut"]) / TD_ROW < float(r["rel"])
		if not sim and absf(y) > lim * (0.5 - 0.3 * sk):
			inp["steer"] = clampf(-(y * 1.2 + float(r["h"]) * 14.0), -1, 1)
	return inp


# ------------------------------------------------------------------ barcos em cena

func _place(i: int) -> void:
	var r: Dictionary = run[i]
	var n: Node3D = r["node"]
	var bob := sin((t + pt) * 1.3 + i) * 0.015
	n.position = Vector3(float(r["s"]) - L, (-0.09 if kay else -0.08) + bob, _z(i) + float(r["y"]))
	n.rotation = Vector3(0, PI / 2 - float(r["h"]), sin((t + pt) * 1.7 + i * 2.0) * 0.012 + float(r["lean"]) * 0.2)
	if not Sport.draw_anim:
		return
	var a := ath[i]
	if kay:
		# meia volta do remo por remada: esquerda em 0..0,5 e direita em 0,5..1
		var half := clampf(float(r["since"]) / maxf(TD_KAY * 1.5, 60.0 / maxf(60.0, float(r["spm"]))), 0, 1) * 0.5
		var ph := (0.0 if int(r["side"]) < 0 else 0.5) + half
		if r["st"] == "brace":
			ph = 0.25
		var rig := Moves.caiaque(a, ph, 1.0 if gun > 0.0 and float(r["since"]) < 2.0 else 0.35)
		if r.has("fim_t"):
			rig = Moves.fim_barco(a, float(r["fim_t"]), float(r["nota"]), true)
			a.grip = [0.9, 0.9]
		a.set_rig(rig, 0.2)
		(r["pad"] as Node3D).transform = Moves.lugar_do_remo(a, rig)
	else:
		var u := 0.97
		var inwater := false
		match r["st"]:
			"drive":
				u = 0.4 * clampf(float(r["ut"]) / TD_ROW, 0, 1)
				inwater = true
			"crab":
				u = 0.4
				inwater = true
			_:
				var rec := maxf(RMIN_ROW + 0.2, 60.0 / maxf(26.0, float(r["spm"])) - TD_ROW) if float(r["spm"]) > 1.0 else 0.9
				u = 0.4 + 0.57 * smoothstep(0.0, rec, float(r["ut"]))
		# a pá entra e sai da água em dois ou três quadros, e só fica em pé de novo no fim da volta
		r["pa"] = lerpf(float(r.get("pa", 0.2)), (-0.15 if r["st"] == "crab" else -0.02) if inwater else 0.20, 0.38)
		r["vira"] = lerpf(float(r.get("vira", 1.0)), 0.0 if inwater or u > 0.90 else 1.0, 0.26)
		var rig := Moves.remo(a, u, float(r["pa"]), float(r["vira"]))
		if r.has("fim_t"):
			rig = Moves.fim_barco(a, float(r["fim_t"]), float(r["nota"]), false)
		a.set_rig(rig, 0.2)
		a.grip = [1.0, 1.0] if not r.has("fim_t") else [0.35, 0.35]
		a.held = [not r.has("fim_t"), not r.has("fim_t")]      # presa no cabo, a mão não desvia da coxa nem da outra mão
		if r["assento"] != null:
			(r["assento"] as Node3D).position.z = -(rig["hip"] as Vector3).z      # o banco corre no trilho com o quadril
		for k in 2:
			(r["oars"][k] as Node3D).transform = Moves.remo_no_pino(rig, 1.0 if k == 0 else -1.0)


func _intro_cam(u: float) -> void:
	var p := Vector3(-L, 0, _z(me))
	cam.to(p + Vector3(lerpf(13, 5.0, u), lerpf(5.0, 1.7, u), lerpf(12, 4.6, u)), p + Vector3(0.3 - 3.0 * (1.0 - u), 0.6, 0), 42, 3.0)


func _play() -> void:
	state = "apresenta"
	set_t = 2.6
	hud.say(fase_txt("FINAL"), "Você larga na raia %d" % (int(run[me]["lane"]) + 1), Hud.WHITE, 2.0)


func _attention() -> void:
	state = "atencao"
	set_t = rng.randf_range(1.8, 3.2)
	_light(1)
	hud.say("ATENÇÃO", "Espere a luz verde", Hud.WHITE, 1.2)
	Sfx.play("bipe", 0.5)


func _light(v: int) -> void:
	if light.is_empty():
		return
	(light["red"] as MeshInstance3D).visible = v == 1
	(light["green"] as MeshInstance3D).visible = v == 2


## O jogador saiu antes do sinal: advertência na primeira, desclassificação na segunda.
func _false_start() -> void:
	Sfx.play("apito", 0.8)
	_light(0)
	if warned:
		hud.say("DESCLASSIFICADO", "Segunda largada queimada", Hud.CORAL, 2.4)
		run[me]["dsq"] = true
		note("desclassificado")
		after(1.6, func() -> void: finish(_order(true), 1.2))
		state = "fora"
		return
	warned = true
	hud.say("LARGADA QUEIMADA", "Advertência: na próxima você está fora", Hud.CORAL, 2.2)
	note("queimou")
	state = "apresenta"
	set_t = 2.4


func _single_paddle() -> bool:
	return kay and Rhythm.one_button()


func _my_input() -> Dictionary:
	var tap := 0
	if _single_paddle() and Ctl.hit("r") and not Ctl.hit("left") and not Ctl.hit("right"):
		# As setas continuam escolhendo o lado para corrigir o rumo.
		tap = -1 if int(run[me]["side"]) >= 0 else 1
	elif Ctl.hit("left") or Ctl.hit("l"):
		tap = -1
	elif Ctl.hit("right") or Ctl.hit("r"):
		tap = 1
	return {"hold": Ctl.held("a"), "tap": tap, "power": Ctl.held("x"), "steer": -Ctl.dir.y}


func _tick(dt: float) -> void:
	last_ev_t += dt
	if state == "fora":
		_cams()
		return
	if state != "prova":
		set_t -= dt
		var inp := _my_input()
		if state == "atencao" and (int(inp["tap"]) != 0 if kay else (bool(inp["hold"]) and not bool(run[me]["was"]))):
			_false_start()
		elif set_t <= 0.0:
			if state == "apresenta":
				_attention()
			else:
				state = "prova"
				gun = 0.0
				_light(2)
				Sfx.play("buzina", 0.6)
				hud.say("JÁ!", "", Hud.GOLD, 0.7)
				note("largada")
		run[me]["was"] = bool(inp["hold"])
		for i in people.size():
			_place(i)
		_cams()
		return
	gun += dt
	var wind := _wind(gun)
	var lead := 0.0
	var last := L
	for i in people.size():
		var r: Dictionary = run[i]
		if float(r["done"]) < 0.0:
			var evs := 0
			if i == me:
				evs = _phys(r, dt, _my_input(), wind, game_plan)
				energy = float(r["E"])
				_feedback(r, evs)
			elif gun >= float(r["react"]):
				evs = _phys(r, dt, _ai(r), wind, athlete_plan(i))
				_react(i, r, dt)
			_splash(i, r, evs)
			if float(r["s"]) >= L:
				r["done"] = (gun - (float(r["s"]) - L) / maxf(1.0, float(r["v"]))) * K
				_crossed(i)
		else:
			r["v"] = maxf(0.6, float(r["v"]) - dt * 0.7)
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			r["st"] = "rec"
			r["ut"] = 9.0
			r["lean"] = float(r["lean"]) * 0.95
			r["fim_t"] = float(r.get("fim_t", 0.0)) + dt
		lead = maxf(lead, float(r["s"]))
		last = minf(last, float(r["s"]))
		_place(i)
	_swell()
	for g: Node3D in gates:
		g.position.y = maxf(-0.9, g.position.y - dt * 2.5)
	if launch != null:
		launch.position.x = lerpf(launch.position.x, minf(last, L + 20.0) - L - 22.0, 1.0 - exp(-dt * 0.8))
		launch.position.y = 0.02 * sin(gun * 1.1)
	hype_base = 0.15 + 0.7 * smoothstep(L * 0.55, L, lead)
	_wakes(dt)
	_board(dt)
	Sfx.loop("corredeira", 0.05 + 0.012 * float(run[me]["v"]), 0.7)
	Sfx.loop("vento", clampf(absf(wind) * 0.5, 0.0, 0.4), 0.9)
	# a prova acaba sozinha: pouco depois do jogador chegar ou, se ele parar de remar, 12 s depois do último rival
	var rest := 0.0
	for i in people.size():
		rest = maxf(rest, 9e9 if float(run[i]["done"]) < 0.0 and i != me else float(run[i]["done"]) / K)
	if (float(run[me]["done"]) > 0.0 and gun > float(run[me]["done"]) / K + 3.8) or gun > rest + 12.0:
		Sfx.stop_loops()
		finish(_order(true), 1.2)
	_cams()


## Depois do resultado os barcos ainda deslizam: quem falta chegar completa a prova e quem chegou reage a bordo.
func _after(dt: float) -> void:
	super._after(dt)
	if state != "prova" or not Sport.draw_anim:
		return
	gun += dt
	for i in people.size():
		var r: Dictionary = run[i]
		if float(r["s"]) < L and i != me:
			var evs := _phys(r, dt, _ai(r), 0.0, athlete_plan(i))
			_splash(i, r, evs)
			if float(r["s"]) >= L:
				_nota_fim(i)
		else:
			r["v"] = maxf(0.6, float(r["v"]) - dt * 0.7)
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			r["st"] = "rec"
			r["ut"] = 9.0
			if r.has("nota"):
				r["fim_t"] = float(r.get("fim_t", 0.0)) + dt
		_place(i)
	_wakes(dt)


func _nota_fim(i: int) -> void:
	var pos := 0
	for r: Dictionary in run:
		if r.has("nota"):
			pos += 1
	run[i]["nota"] = 1.0 if pos == 0 else (0.5 if pos <= 2 else -0.5)
	run[i]["fim_t"] = 0.0
	note("chega %d" % (pos + 1))


func _say(tx: String, c: Color) -> void:
	last_ev = tx
	last_ev_t = 0.0
	last_ev_c = c


func _feedback(r: Dictionary, evs: int) -> void:
	for k: int in [EV_CATCH, EV_CLEAN, EV_CRAB, EV_RUSH, EV_BUOY, EV_TIP, EV_SHORT]:
		if evs & k:
			dbg[k] = int(dbg.get(k, 0)) + 1
	if evs & EV_CRAB:
		_say("ENFORCOU O REMO", Hud.CORAL)
		hud.pop("ENFORCOU O REMO!", Hud.CORAL)
		Sfx.play("erro", 0.7)
		cam.shake = maxf(cam.shake, 0.25)
		note("enforcou")
	elif evs & EV_RUSH:
		_say("AFOBOU: REMADA NO VAZIO", Hud.CORAL)
		Ctl.rumble(0.0, 0.3, 0.1)
	elif evs & EV_CLEAN:
		_say("REMADA LIMPA", Hud.TEAL)
		Ctl.rumble(0.2, 0.0, 0.05)
	elif evs & EV_SHORT:
		_say("REMADA CURTA", Hud.GOLD)
	elif evs & EV_CATCH and kay:
		var same := bool(r.get("same", false)) and int(r["n"]) > 1
		_say("MESMO LADO: VIRA O BARCO" if same else "BOA", Hud.GOLD if same else Hud.TEAL)
	if evs & EV_TIP:
		hud.pop("DESEQUILIBROU!", Hud.CORAL)
		_say("APOIO: SEM REMAR", Hud.CORAL)
		Sfx.play("mergulho", 0.5, 1.3)
		cam.shake = maxf(cam.shake, 0.3)
		note("desequilibrou")
	if evs & EV_BUOY:
		hud.pop("TOCOU A BOIA", Hud.CORAL)
		Sfx.play("quique", 0.6, 0.7)
		note("boia")


func _splash(i: int, r: Dictionary, evs: int) -> void:
	if evs & EV_CATCH == 0:
		return
	if i == me or absi(int(r["lane"]) - int(run[me]["lane"])) == 1:
		Sfx.play("remada", 0.6 if i == me else 0.22, (1.0 if int(r["side"]) < 0 else 1.12) if kay else 1.0)
	if not Sport.draw_anim:
		return
	var nd: Node3D = r["node"]
	# a pá empurra a água e larga um redemoinho branco, em todos os barcos perto do jogador
	if absi(int(r["lane"]) - int(run[me]["lane"])) <= 2:
		var hits: Array = [Vector3(-0.75 * int(r["side"]), 0, 0.4)] if kay else [Vector3(2.3, 0, 1.2), Vector3(-2.3, 0, 1.2)]
		for q: Vector3 in hits:
			var p := nd.global_transform * q
			water.foam(p, 0.42, 0.85)
			water.foam(p + Vector3(-0.35, 0, 0.1), 0.26, 0.6)
	if i != me:
		return
	if kay:
		Fx.at(fx, nd.global_transform * Vector3(-0.75 * int(r["side"]), 0.15, 0.4))
	else:
		Fx.at(fx, nd.global_transform * Vector3(2.3, 0.1, 1.2))
		Fx.at(fx2, nd.global_transform * Vector3(-2.3, 0.1, 1.2))


## Rival que é ultrapassado na segunda metade responde com uma série de remadas fortes.
func _react(i: int, r: Dictionary, dt: float) -> void:
	r["rcool"] = float(r["rcool"]) - dt
	if int(r["resp"]) > 0:
		if int(r["n"]) >= int(r["resp_end"]):
			r["resp"] = 0
		return
	if float(r["rcool"]) > 0.0 or float(r["s"]) < L * 0.45 or float(r["s"]) > L * 0.9 or float(r["E"]) < 0.45:
		return
	for j in people.size():
		if j == i or absi(int(run[j]["lane"]) - int(r["lane"])) > 2:
			continue
		var gap := float(run[j]["s"]) - float(r["s"])
		if gap > 0.3 and gap < 2.5 and float(run[j]["v"]) > float(r["v"]) + 0.03:
			r["resp"] = 1
			r["resp_end"] = int(r["n"]) + (8 if not kay else 20)
			r["rcool"] = 999.0
			if j == me:
				hud.pop("%s RESPONDEU" % str(people[i]["sobrenome"]).to_upper(), Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3), 0.8)
				note("rival respondeu")
			return


## Marola: passa pelas raias, uma depois da outra, e empurra a proa (e o equilíbrio do caiaque).
func _swell() -> void:
	for w: Array in swells:
		if gun < float(w[0]) or gun > float(w[0]) + 3.0:
			continue
		for i in people.size():
			var r: Dictionary = run[i]
			var lane := int(r["lane"]) if float(w[1]) > 0.0 else 7 - int(r["lane"])
			var at := float(w[0]) + lane * 0.3
			if gun >= at and int(r["swl"]) != int(float(w[0]) * 10.0):
				r["swl"] = int(float(w[0]) * 10.0)
				r["h"] = float(r["h"]) + float(w[1]) * (0.035 if kay else 0.04)
				r["lw"] = float(r["lw"]) + float(w[1]) * 3.6
				if i == me:
					hud.pop("MAROLA!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.36), 0.8)
					note("marola")


func _crossed(i: int) -> void:
	_nota_fim(i)
	var pos := 0
	for r: Dictionary in run:
		if float(r["done"]) > 0.0:
			pos += 1
	if pos == 1:
		cheer(1.0)
		Sfx.play("buzina", 0.5)
	if OS.has_environment("DBG") and i != me:
		print("PLACAR   %s raia %d %s plano %s alvo %.1f fez %.1f E %.2f" % [ev["id"], int(run[i]["lane"]) + 1, people[i]["pais"], run[i]["plan"]["tipo"], float(run[i].get("tt", 0.0)) * K, float(run[i]["done"]), float(run[i]["E"])])
	if i == me:
		if OS.has_environment("DBG"):
			print("PLACAR %s remadas %d limpas %d curtas %d enforcou %d afobou %d boia %d virou %d energia %.2f k %.3f alvo %.1f fez %.1f" % [ev["id"], dbg.get(EV_CATCH, 0), dbg.get(EV_CLEAN, 0), dbg.get(EV_SHORT, 0), dbg.get(EV_CRAB, 0), dbg.get(EV_RUSH, 0), dbg.get(EV_BUOY, 0), dbg.get(EV_TIP, 0), energy, float(run[me]["k"]), float(run[me]["tt"]) * K, float(run[me]["done"])])
		note("chegada")
		hud.say("%dº LUGAR" % pos, Sport.fmt_time(run[me]["done"]), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)


## Esteira na água: a popa deixa um fio de espuma, a proa abre duas linhas e cada pá larga um redemoinho.
func _wakes(dt: float) -> void:
	if not Sport.draw_anim:
		return
	for i in people.size():
		var x := float(run[i]["s"]) - L
		var z := _z(i) + float(run[i]["y"])
		var v := clampf(float(run[i]["v"]) / 6.0, 0.0, 1.0)
		if v < 0.08:
			continue
		var stern := 2.5 if kay else 4.0
		water.foam(Vector3(x - stern, 0, z), 0.26, 0.55 * v)
		if absi(int(run[i]["lane"]) - int(run[me]["lane"])) <= 2:
			var side := 0.24 + 0.05 * sin(gun * 5.0 + i)
			water.foam(Vector3(x - stern * 0.2, 0, z + side), 0.20, 0.30 * v)
			water.foam(Vector3(x - stern * 0.2, 0, z - side), 0.20, 0.30 * v)
	if launch != null:
		water.foam(launch.position + Vector3(-3.5, 0, 0), 1.1, 0.8)
	for sw: Array in swells:
		var u := (gun - float(sw[0])) / 2.4
		if u > -0.2 and u < 1.2:
			var z := lerpf(-4.0 * LANE, 4.0 * LANE, u) * float(sw[1])
			var x0 := float(run[me]["s"]) - L
			for k in 9:
				water.foam(Vector3(x0 + (k - 4) * 3.2 + sin(gun * 7.0 + k) * 1.2, 0, z), 0.55, 0.36)
	water.step(dt, Vector3(float(run[me]["s"]) - L, 0, _z(me)))


## Telão da margem: os três primeiros e o relógio.
func _board(dt: float) -> void:
	board_t -= dt
	if board.is_empty() or board_t > 0.0 or not Sport.draw_anim:
		return
	board_t = 0.5
	var rows := _order()
	Props.board_text(board, "tempo", Sport.fmt_time(gun * K, 1), Vector2(0.3, 0.3), 0.16, Props.GOLD)
	for k in 3:
		var p: Dictionary = rows[k]["p"]
		Props.board_text(board, "l%d" % k, "%d  %s  %s" % [k + 1, p["pais"], str(p["sobrenome"]).to_upper().left(12)], Vector2(0.0, 0.08 - 0.2 * k), 0.15, Props.GOLD if p["eu"] else Color.WHITE)


func _cams() -> void:
	var r: Dictionary = run[me]
	var p := Vector3(float(r["s"]) - L, 0, _z(me) + float(r["y"]))
	if state == "apresenta":
		cam.to(p + Vector3(7.5, 3.4, 9.5), p + Vector3(-1.0, 0.4, -LANE), 46, 2.0)
	elif state != "prova":
		cam.to(p + Vector3(4.6, 1.6, 4.4), p + Vector3(0.2, 0.55, 0), 42, 2.5)
	elif float(r["done"]) > 0.0:
		cam.to(p + Vector3(5.5, 1.5, 3.4), p + Vector3(0, 0.6, 0), 40, 2.0)
	elif float(r["s"]) > L * 0.93:
		cam.to(Vector3(8.0, 5.5, p.z + 16), Vector3(-8.0, 0, p.z - 2.0), 44, 1.8)
	else:
		var u := smoothstep(0.0, 8.0, gun)
		var side := sin(gun * 0.12) * 1.0
		cam.to(p + Vector3(lerpf(4.0, -7.2 + side, u), lerpf(1.6, 3.5, u), lerpf(4.4, 6.8, u)), p + Vector3(lerpf(0.2, 3.2, u), 0.3, -0.8), 46, 3.5)


func _order(final := false) -> Array:
	var rows: Array = []
	var lead := 0.0
	for r: Dictionary in run:
		lead = maxf(lead, float(r["s"]))
	for i in people.size():
		var r: Dictionary = run[i]
		if r.get("dsq", false):
			rows.append({"p": people[i], "valor": 99999.0, "txt": "DESCL."})
			continue
		if final and float(r["done"]) < 0.0:
			r["done"] = (gun + (L - float(r["s"])) / maxf(1.4, float(r["v"]))) * K if gun > 0.0 else float(r.get("tt", 90.0)) * K
		var dn := float(r["done"]) > 0.0
		rows.append({"p": people[i], "valor": float(r["done"]) if dn else 9000.0 - float(r["s"]), "txt": Sport.fmt_time(r["done"]) if dn else ("+%d m" % int((lead - float(r["s"])) * K) if lead - float(r["s"]) > 0.5 else "")})
	return Sport.rank(rows, true)


# ------------------------------------------------------------------ tela

func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = run[me]
	var left := (L - clampf(float(r["s"]), 0, L)) * K
	var total := L * K
	var trecho := "LARGADA" if left > total * 0.9 else ("ARRANCADA FINAL" if left < total * 0.25 else "MEIO DE PROVA")
	h.clock(Sport.fmt_time(maxf(0.0, gun * K if float(r["done"]) < 0.0 else float(r["done"]))), "%d m de %d  ·  %s" % [roundi(total - left), roundi(total), trecho])
	if state != "prova":
		var rows: Array = []
		for i in people.size():
			rows.append({"p": people[i], "pos": int(run[i]["lane"]) + 1, "txt": str(people[i]["pais"])})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["pos"]) < int(b["pos"]))
		h.board("RAIAS · " + str(ev["prova"]), rows)
		if state == "atencao":
			h.hint("Só reme na luz verde  ·  " + ("toque {r}" if _single_paddle() else ("{left} e {right} alternados" if kay else "aperte e segure {a}")), -1, 32)
		elif warned and state == "apresenta":
			h.hint("Advertência por queimar a largada", -1, 30)
		else:
			h.hint("Toque {r} a cada remada  ·  {x} força total" if _single_paddle() else ("{left} {right} remam de cada lado  ·  {x} força total" if kay else "Segure {a} na puxada e solte no fim  ·  {up} {down} corrigem o rumo  ·  {x} força total"), -1, 26)
		return
	h.board(str(ev["prova"]), _order())
	h.bar(Rect2(h.W - 348, 168, 300, 10), float(r["s"]) / L, Hud.CORAL)
	if float(r["done"]) > 0.0:
		return
	h.bar(Rect2(h.W - 348, 226, 300, 16), energy, Hud.TEAL if energy > 0.3 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Energia" + ("  ·  CANSADO" if energy < 0.3 else ""))
	_hud_lane(h, r, Rect2(h.W - 348, 292, 300, 92))
	var cx := h.W * 0.5
	var y := h.H - 150.0
	var w := 620.0
	h.slab(Rect2(cx - w * 0.5 - 30, y - 62, w + 60, 122), Color(Hud.NAVY, 0.82), 22)
	var spm := float(r["spm"])
	h.text(Vector2(cx - w * 0.5, y - 36), ("CADÊNCIA " if kay else "VOGA ") + ("%d" % int(round(spm)) if spm > 1.0 else "--"), 30, Hud.WHITE, "numero", -1)
	if last_ev_t < 1.2:
		h.text(Vector2(cx + w * 0.5, y - 36), last_ev, 24, Color(last_ev_c, 1.0 - maxf(0.0, last_ev_t - 0.8) * 2.5), "destaque", 1)
	var br := Rect2(cx - w * 0.5, y - 8, w, 22)
	h.rect(br.grow(5), Color(Hud.NAVY, 0.9), 8)
	h.rect(br, Color(1, 1, 1, 0.13), 5)
	if kay:
		# espera entre remadas: cedo demais não pega água; as marcas mostram a cadência de cada espera
		var span := 0.8
		var v := clampf(float(r["since"]) / span, 0, 1)
		h.draw_rect(Rect2(br.position.x, br.position.y, br.size.x * TMIN_KAY / span, br.size.y), Color(Hud.CORAL, 0.75))
		for m: int in [160, 140, 120, 100, 85]:
			var x := br.position.x + br.size.x * (60.0 / float(m)) / span
			h.draw_rect(Rect2(x - 2, br.position.y - 4, 4, br.size.y + 8), Hud.GOLD)
			h.text(Vector2(x, br.end.y + 18), str(m), 19, Hud.GOLD if m == 120 else Hud.DIM, "numero")
		h.text(Vector2(br.position.x + 4, br.end.y + 18), "CEDO", 17, Hud.CORAL, "texto_forte", -1)
		h.draw_rect(Rect2(br.position.x + br.size.x * v - 3, br.position.y - 7, 6, br.size.y + 14), Hud.WHITE)
		var nx := -int(r["side"])
		if _single_paddle():
			h.key(Vector2(cx - 10, y - 36), "r", 34, float(r["since"]) >= TMIN_KAY)
		else:
			h.key(Vector2(cx - 60, y - 36), "left", 34, nx < 0)
			h.key(Vector2(cx - 10, y - 36), "right", 34, nx > 0)
		h.dial(Vector2(180, h.H - 96), 120, 0.5 + 0.5 * clampf(float(r["lean"]), -1, 1), Vector2(0.28, 0.72), "Equilíbrio")
		if r["st"] == "brace":
			h.hint("Apoio no remo: espere o caiaque firmar", h.H - 50, 24)
		elif absf(float(r["y"])) > lim * 0.55:
			h.hint("Fugindo da linha: repita " + ("{right}" if float(r["y"]) > 0.0 else "{left}") + " para voltar ao meio", h.H - 50, 24)
		elif _single_paddle():
			h.hint("Toque {r} a cada remada  ·  {left} {right} corrigem o rumo  ·  {x} força total", h.H - 50, 24)
		else:
			h.hint("Alterne {left} {right}: mais rápido anda mais e cansa mais  ·  {x} força total", h.H - 50, 24)
	else:
		if r["st"] in ["drive", "crab"]:
			var span := 1.32
			var u := 1.32 if r["st"] == "crab" else float(r["ut"]) / TD_ROW
			h.draw_rect(Rect2(br.position.x + br.size.x * 0.85 / span, br.position.y, br.size.x * 0.25 / span, br.size.y), Color(Hud.TEAL, 0.9))
			h.draw_rect(Rect2(br.position.x + br.size.x * 1.1 / span, br.position.y, br.size.x * 0.22 / span, br.size.y), Color(Hud.CORAL, 0.75))
			h.draw_rect(Rect2(br.position.x + br.size.x * clampf(u / span, 0, 1) - 3, br.position.y - 7, 6, br.size.y + 14), Hud.WHITE)
			h.text(Vector2(br.position.x + br.size.x * 0.975 / span, br.end.y + 18), "SOLTE AQUI", 17, Hud.TEAL, "texto_forte")
			h.text(Vector2(br.position.x + 4, br.end.y + 18), "PUXADA", 17, Hud.DIM, "texto_forte", -1)
		else:
			var span := 1.7
			var v := clampf(float(r["ut"]) / span, 0, 1)
			h.draw_rect(Rect2(br.position.x, br.position.y, br.size.x * RMIN_ROW / span, br.size.y), Color(Hud.CORAL, 0.75))
			for m: int in [46, 42, 38, 34, 30]:
				var x := br.position.x + br.size.x * (60.0 / float(m) - TD_ROW) / span
				h.draw_rect(Rect2(x - 2, br.position.y - 4, 4, br.size.y + 8), Hud.GOLD)
				h.text(Vector2(x, br.end.y + 18), str(m), 19, Hud.GOLD if m == 34 else Hud.DIM, "numero")
			h.text(Vector2(br.end.x, br.end.y + 18), "VOLTA: aperte na voga que quiser", 17, Hud.DIM, "texto_forte", 1)
			h.draw_rect(Rect2(br.position.x + br.size.x * v - 3, br.position.y - 7, 6, br.size.y + 14), Hud.WHITE)
		if r["st"] == "crab":
			h.hint("Remo preso: solte {a} para recuperar", h.H - 50, 24)
		else:
			h.hint("Segure {a} na puxada e solte no verde  ·  a volta define a voga  ·  {up} {down} rumo  ·  {x} força total", h.H - 50, 22)


## Posição do barco na raia, vista de cima, com as boias e o vento.
func _hud_lane(h: Hud, r: Dictionary, q: Rect2) -> void:
	h.rect(q.grow(5), Color(Hud.NAVY, 0.85), 8)
	h.rect(q, Color(0.1, 0.32, 0.46, 0.9), 5)
	h.text(Vector2(q.position.x, q.position.y - 20), "Raia %d" % (int(r["lane"]) + 1), 21, Hud.WHITE, "texto_forte", -1, 5)
	for k in 9:
		var x := q.position.x + q.size.x * (k + 0.5) / 9.0
		h.draw_circle(Vector2(x, q.position.y + 7), 4, Hud.CORAL)
		h.draw_circle(Vector2(x, q.end.y - 7), 4, Hud.CORAL)
	var yy := q.position.y + q.size.y * 0.5 + (q.size.y * 0.5 - 14.0) * clampf(float(r["y"]) / lim, -1, 1)
	var c := Vector2(q.position.x + q.size.x * 0.42, yy)
	var d := Vector2(cos(float(r["h"]) * 4.0), sin(float(r["h"]) * 4.0))
	var s := d.orthogonal()
	var danger := absf(float(r["y"])) > lim * 0.7
	h.draw_colored_polygon(PackedVector2Array([c + d * 34, c - d * 30 + s * 5, c - d * 30 - s * 5]), Hud.CORAL if danger else Hud.GOLD)
	var w := _wind(gun)
	var g := _gust_now()
	var wc := Vector2(q.end.x - 34, q.position.y + q.size.y * 0.5)
	if absf(w) > 0.05:
		var ln := clampf(absf(w) * 44.0, 8.0, 34.0) * signf(w)
		h.draw_line(wc - Vector2(0, ln), wc + Vector2(0, ln), Hud.WHITE, 4)
		h.draw_colored_polygon(PackedVector2Array([wc + Vector2(0, ln + 8 * signf(w)), wc + Vector2(-9, ln - 4 * signf(w)), wc + Vector2(9, ln - 4 * signf(w))]), Hud.WHITE)
	h.text(Vector2(q.end.x, q.position.y - 20), "RAJADA!" if not g.is_empty() else "Vento", 21, Hud.GOLD if not g.is_empty() else Hud.DIM, "texto_forte", 1, 5)


# ------------------------------------------------------------------ robô de teste

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	# teste da largada queimada: QUEIMA=1 queima uma vez, QUEIMA=2 queima as duas
	if state == "atencao" and set_t < 1.0 and OS.get_environment("QUEIMA").to_int() > (1 if warned else 0):
		Ctl.bot_btn["a"] = true
		Ctl.bot_dir.x = 1.0
	if state != "prova" or float(run[me]["done"]) > 0.0 or gun < 0.22:
		return
	var r: Dictionary = run[me]
	# o robô decide como os rivais; a tecla da canoagem dura um quadro e solta no seguinte
	if kay and bot_tap != 0:
		bot_tap = 0
		return
	var inp := _ai(r)
	if kay:
		bot_tap = int(inp["tap"])
		Ctl.bot_dir.x = bot_tap
	else:
		Ctl.bot_btn["a"] = bool(inp["hold"])
		Ctl.bot_dir.y = -float(inp["steer"])
	Ctl.bot_btn["x"] = bool(inp["power"])
