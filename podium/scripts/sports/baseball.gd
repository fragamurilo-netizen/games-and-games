extends BatGame
## Beisebol e softbol: duelo entre arremessador e rebatedor, com corrida de bases e defesa ao vivo.
## Casa na origem, arremessador em +X, primeira base para +Z. Duas entradas por jogo (as oficiais são
## nove e sete) e, se empatar, entradas extras já com corredor em base, como no regulamento.

# nome, velocidade real (m/s), efeito vertical e lateral reais (m/s²; lateral positivo foge do destro)
const PITCH_B := [["RETA", 42.0, 4.2, -1.5], ["CURVA", 34.5, -5.5, 3.0], ["SLIDER", 38.0, -0.5, 6.5], ["MUDANÇA", 36.0, -1.0, -3.0]]
const PITCH_S := [["RETA", 30.5, 1.0, -0.5], ["DROP", 28.5, -7.0, 0.5], ["ASCENDENTE", 29.5, 7.5, 0.0], ["MUDANÇA", 22.5, 0.0, 0.0]]
const BTN := ["a", "b", "x", "y"]
const ZW := 0.255                   # meia largura da zona de strike (com o raio da bola)
const Z0 := 0.50
const Z1 := 1.08
const LEAD := 0.20                  # do toque até o taco encontrar a bola

var soft := false
var B := 27.43
var RP := 18.44
var LN := 99.0
var CT := 122.0
var WALL := 2.6
var PT: Array = PITCH_B
var inn := 1
var maxinn := 2
var top_side := 0                   # quem rebate primeiro
var half := 0
var outs := 0
var balls := 1
var strikes := 1
var order := [0, 0]
var batter: Athlete
var bat_a := 0
var club: Node3D
var R: Array = []                   # corredores: {a, s, goal, start, v, out, forced, bat}
var crossed: Array = []
var cover := {}
var fence_n := {}
var gear := {}
var pit := {}                       # arremesso: {k, tgt, rel, F, v, a, err}
var pt_t := 0.0
var wind := 0.0
var wind_rel := 1.0
var cur := Vector2.ZERO             # z, y do taco na placa
var aimp := Vector2(0, 0.8)
var sw := {}                        # golpe: {tc, err, pw, made, c}
var sw_t := -9.0
var ai := {}
var foul := false
var fly_wait := false               # corredores esperam a bola no ar
var play_done := 0.0
var hr := false
var last_k := 0
var hits := [0, 0]
var lines := [[], []]
var ptd := -1.0                     # acerto do tempo do arremessador
var catcher_up := 0.0
var bot := {}
var walkoff := false


func _side(p: Dictionary, fora: bool) -> Array:
	var f := fora and swap_kit(p)
	var ms := Roster.mates(p, 8, "forca")
	var out: Array = [[p, "beisebol", f]]
	for m: Dictionary in ms:
		out.append([m, "beisebol", f])
	return out


func _extra() -> Array:
	var u := P().duplicate()
	u["num"] = 1
	return [[u, "arbitro"]]


func _setup() -> void:
	soft = str(ev["p"]["tipo"]) == "softbol"
	if soft:
		B = 18.29
		RP = 13.11
		LN = 61.0
		CT = 67.0
		WALL = 1.9
		PT = PITCH_S
		vthrow = 27.0
		vrun = 6.5
	else:
		vthrow = 34.0
		vrun = 7.2
	maxinn = [1, 2, 3][clampi(Save.opt("dur"), 0, 2)]
	hype_base = 0.3
	intro_len = 5.0
	_split()
	Venues.diamond(self, {"base": B, "mound": RP, "line": LN, "center": CT, "wall": WALL, "soft": soft}, str(ev["p"].get("ceu", "dia")))
	_ball_setup("softbol" if soft else "beisebol")
	club = Gear.bat("softbol" if soft else "beisebol", Color("#c8944e") if not soft else Color("#1d6fd0"))
	add_child(club)
	_dress(home)
	_dress(away)
	var ump: Athlete = ath[-1]
	ump.position = Vector3(-2.7, 0, 0.25)
	ump.rotation.y = PI / 2
	Gear.helmet(ump, "bone", Color("#0b1437"))
	_place_intro()


func _swapped() -> void:
	_dress(away)


func _dress(l: Array) -> void:
	for a: Athlete in l:
		var c: Color = a.kit.get("top_col", Color("#1c3a78"))
		if c.get_luminance() > 0.7:
			c = a.kit.get("top_col2", Color("#1c3a78"))
		var g := {}
		if Cast.stub:
			gear[a] = {}
			continue
		g["luva"] = Gear.mitt(a, 0, "campo")
		if l.find(a) == 1:
			g["prot"] = Gear.catcher(a, c)
		g["bone"] = Gear.helmet(a, "bone", c)
		g["capacete"] = Gear.helmet(a, "beisebol", c)
		gear[a] = g


func _wear(a: Athlete, field: bool) -> void:
	var g: Dictionary = gear.get(a, {})
	if g.is_empty():
		return
	(g["luva"] as Node3D).visible = field
	(g["bone"] as Node3D).visible = field
	(g["capacete"] as Node3D).visible = not field
	if g.has("prot"):
		(g["bone"] as Node3D).visible = false
		for n: Node3D in g["prot"]:
			n.visible = field
	a.grip[0] = 0.35 if field else 0.3


func base(i: int) -> Vector3:
	var c := B * 0.7071
	match posmod(i, 4):
		1: return Vector3(c, 0, c)
		2: return Vector3(c * 2.0, 0, 0)
		3: return Vector3(c, 0, -c)
	return Vector3(0.2, 0, 0)


func _spots() -> Array:
	var k := B / 27.43
	var of := (CT - 30.0) / 92.0
	return [Vector3(RP, 0, 0), Vector3(-1.45, 0, 0), Vector3(25.5, 0, 20.0) * k, Vector3(38.0, 0, 10.5) * k, Vector3(25.0, 0, -20.0) * k, Vector3(37.0, 0, -11.5) * k,
		Vector3(64, 0, -40) * of, Vector3(88, 0, 2) * of, Vector3(64, 0, 40) * of]


func _place_intro() -> void:
	for side in [home, away]:
		for a: Athlete in side:
			a.play("parado", {"from": rng.randf() * 2.0})
	top_side = 0 if stage == "s" else 1
	_half()
	_anim(0.0)


func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-9, -3, u), lerpf(9.0, 2.4, u), lerpf(-9.0, 1.0, u)), Vector3(lerpf(26, 9, u), 1.0, 0), 46, 3.0)


# ------------------------------------------------------------------ andamento do jogo

func _match() -> void:
	if log_txt.is_empty() and st == "pausa":
		_announce_half()
		return
	inn = 1
	half = 0
	lines = [[], []]
	hits = [0, 0]
	order = [0, 0]
	top_side = 0 if stage == "s" else 1
	walkoff = false
	_half()


func _half() -> void:
	note("== entrada %d.%d placar %d a %d" % [inn, half, pts[0], pts[1]])
	bat_side = top_side if half == 0 else 1 - top_side
	outs = 0
	R = []
	(lines[bat_side] as Array).append(0)
	D.clear()
	var sp := _spots()
	var dt: Array = team(1 - bat_side)
	for i in 9:
		var a: Athlete = dt[i]
		_wear(a, true)
		a.visible = true
		var m := Mover.new(a, sp[i], -PI / 2)
		m.stance = "base" if i > 5 else "baixa"
		m.data["i"] = i
		m.data["vel"] = vrun - (0.0 if soft else 0.9) + (0.4 if i > 5 else 0.0) + (minf(0.0, lv() - 0.7) if ours() else 0.0)
		m.face = Vector3.ZERO
		D.append(m)
	ath[-1].visible = not ours()       # na visão do rebatedor o juiz ficaria na frente da câmera
	var ot: Array = team(bat_side)
	for i in 9:
		_wear(ot[i], false)
		_bench(ot[i], i)
	# entrada extra: corredores já em base, pelo regulamento
	if inn > maxinn:
		var n := 1 if soft else 2
		for k in n:
			var who_i := posmod(int(order[bat_side]) - 1 - k, 9)
			_add_runner(ot[who_i], 2 - k)
	batter = null
	_next_batter(1.4)
	if live:
		_announce_half()


func _announce_half() -> void:
	var nm := "%dª ENTRADA" % inn if inn <= maxinn else "ENTRADA EXTRA"
	hud.say(nm, ("VOCÊS REBATEM" if ours() else "VOCÊS ARREMESSAM"), Hud.TEAL if ours() else Hud.GOLD, 1.5)


func _bench(a: Athlete, i: int) -> void:
	var s := 1.0 if bat_side == 0 else -1.0
	var k := B / 27.43
	var d := Vector3(0.7071, 0, s * 0.7071)
	var n := Vector3(-0.7071, 0, s * 0.7071)
	a.position = d * (13.0 + i * 1.35) * k + n * 11.2 * k
	a.rotation.y = atan2(-n.x, -n.z)
	a.play("parado", {"from": i * 0.4})
	a.visible = true


func _add_runner(a: Athlete, b: int) -> void:
	R.append({"a": a, "s": float(b), "goal": b, "start": b, "v": 0.0, "out": false, "forced": false, "bat": false, "x": 0.0})
	a.position = base(b)


func _next_batter(wait := 0.6) -> void:
	bat_a = int(order[bat_side])
	order[bat_side] = (bat_a + 1) % 9
	batter = team(bat_side)[bat_a]
	balls = 1
	strikes = 1
	_reset_play()
	st = "pausa"
	st_t = wait


func _reset_play() -> void:
	var sp := _spots()
	for m: Mover in D:
		m.release()
		var q: Vector3 = sp[int(m.data["i"])]
		m.p = q
		m.v = Vector3.ZERO
		m.goal = q
		m.y = 0.0
		m.face = Vector3(0, 0, 0) if int(m.data["i"]) != 1 else Vector3(20, 0, 0)
		m.yaw = atan2(-q.x, -q.z)
	_show_field()
	batter.position = Vector3(-0.36, 0, 1.06 if lefty() else -1.06)
	batter.rotation.y = PI if lefty() else 0.0
	batter.visible = true
	if club.get_parent() != batter:
		club.reparent(batter)
	sw = {}
	sw_t = -9.0
	ai = {}
	pit = {}
	holder = null
	thr = {}
	pend = {}
	take = {}
	barred = {}
	trail.clear()
	for r: Dictionary in R:
		r["start"] = r["goal"]
		r["s"] = float(r["goal"])
		r["v"] = 0.0
		r["bat"] = false
		r["forced"] = false


## Três em cada nove rebatem do outro lado da placa. CANHOTO=1 põe todos, para foto.
func lefty() -> bool:
	return bat_a in [2, 5, 7] or OS.has_environment("CANHOTO")


func occupied(b: int) -> bool:
	for r: Dictionary in R:
		if not r["out"] and int(r["goal"]) == b:
			return true
	return false


# ------------------------------------------------------------------ laço

func _tick(dt: float) -> void:
	if not live and st == "fim":
		_anim(dt)
		return
	st_t -= dt
	match st:
		"pausa":
			if st_t <= 0.0:
				st = "sinal"
				st_t = 1.2 if ours() else 0.0
				cur = Vector2(0, 0.80)
				aimp = Vector2(0, 0.80)
				pt_t = 0.0
		"sinal":
			_signal(dt)
		"gesto":
			_windup(dt)
		"voo":
			_flight(dt)
		"vivo":
			_live(dt)
		"morta":
			if holder != null:
				_put_ball(hand(holder))
			if st_t <= 0.0:
				_after_call()
	_anim(dt)
	_camera(dt)


## Escolha do arremesso.
func _signal(dt: float) -> void:
	_put_ball(hand(D[0]))
	pt_t += dt
	if ours():
		cur = cur.move_toward(cur + Ctl.dir * 0.4, dt * 1.2).clamp(Vector2(-0.45, 0.35), Vector2(0.45, 1.25))
		if st_t <= 0.0:
			var k := _ai_pick()
			_start_pitch(k, _ai_target(k), rng.randfn(0.0, lerpf(0.10, 0.045, lv())))
		return
	aimp = (aimp + Ctl.dir * dt * 0.75).clamp(Vector2(-0.48, 0.30), Vector2(0.48, 1.28))
	for i in 4:
		if Ctl.hit(BTN[i]) and pt_t > 0.15:
			_start_pitch(i, aimp, 0.0)
			return


func _ai_pick() -> int:
	var w := [0.46, 0.18, 0.20, 0.16]
	if strikes == 2:
		w = [0.30, 0.25, 0.25, 0.20]
	elif balls >= 2:
		w = [0.62, 0.10, 0.14, 0.14]
	var x := rng.randf()
	for i in 4:
		x -= float(w[i])
		if x <= 0.0:
			return i
	return 0


func _ai_target(k: int) -> Vector2:
	var inz := rng.randf() < (0.72 if balls >= 2 else (0.42 if strikes == 2 else 0.58))
	var s := 1.0 if rng.randf() < 0.55 else -1.0
	var q := Vector2(s * rng.randf_range(0.06, 0.20), rng.randf_range(0.58, 1.0))
	if not inz:
		q = Vector2(s * rng.randf_range(0.28, 0.40), rng.randf_range(0.45, 1.0))
		if k == 1:
			q = Vector2(rng.randf_range(-0.2, 0.25), rng.randf_range(0.28, 0.42))
	return q


func _start_pitch(k: int, tgt: Vector2, scat: float) -> void:
	pit = {"k": k, "tgt": tgt, "scat": scat}
	ptd = -1.0
	st = "gesto"
	wind = 0.0
	var m: Mover = D[0]
	if soft:
		m.face = null
		m.yaw = -PI / 2
		wind_rel = 0.95
		m.clip("lancamento_softbol", {"from": 0.10, "speed": 1.0, "blend": 0.15}, 1.9)
	else:
		# O pé de apoio vira durante a preparação para o arremesso.
		m.face = m.p + Vector3.FORWARD
		wind_rel = 1.30
		m.clip("lancamento_beisebol", {"from": 0.68, "speed": 1.2, "blend": 0.2}, 2.1)


## Preparação: na nossa vez de arremessar, o segundo toque na hora da soltura dá precisão.
func _windup(dt: float) -> void:
	wind += dt
	_put_ball(hand(D[0]))
	if ours():
		cur = (cur + Ctl.dir * dt * 0.9).clamp(Vector2(-0.45, 0.35), Vector2(0.45, 1.25))
	elif ptd < 0.0 and wind > 0.25 and (Ctl.hit("a") or Ctl.hit(BTN[int(pit["k"])])):
		ptd = wind
	if wind >= wind_rel + (0.0 if ours() or ptd >= 0.0 else 0.14):
		_release()


func _release() -> void:
	var tgt: Vector2 = pit["tgt"]
	var d: Array = PT[int(pit["k"])]
	var spd: float = d[1]
	if ours():
		tgt += Vector2(rng.randfn(0, 1), rng.randfn(0, 1)) * absf(float(pit["scat"])) * 0.8
		spd *= lerpf(0.94, 1.0, minf(1.0, lv())) * Atributos.k(foe_p(), "velocidade_bola", 0.03)      # o braço é o da ficha
	else:
		var e := absf(ptd - wind_rel) if ptd >= 0.0 else 0.4
		var q := clampf(1.0 - e / (0.22 * ease_k()), 0.0, 1.0)
		var sc := lerpf(0.24, 0.025, q)
		tgt += Vector2(rng.randfn(0, 1), rng.randfn(0, 1)) * sc * 0.7
		spd *= lerpf(0.92, 1.03, q)
		pit["q"] = q
		hud.pop("PERFEITO" if q > 0.75 else ("BOM" if q > 0.4 else "SEM CONTROLE"), Hud.TEAL if q > 0.75 else (Hud.WHITE if q > 0.4 else Hud.CORAL))
	pit["pt"] = tgt
	var rel := hand(D[0]) if draw_anim else Vector3(RP - (0.9 if not soft else 0.3), 1.55 if not soft else 0.7, -0.45)
	pit["rel"] = rel
	var end := Vector3(0.12, tgt.y, tgt.x)
	var Fr := (rel - end).length() / (spd * 0.95)
	var tk := byd(1.75, 1.52, 1.34) * (1.0 + (ease_k() - 1.0) * 0.35)
	if not ours():
		tk = 1.35
	var F := Fr * tk
	var ac := Vector3(0, -9.81 + float(d[2]), float(d[3])) / (tk * tk)
	pit["F"] = F
	pit["a"] = ac
	pit["v"] = (end - rel - ac * 0.5 * F * F) / F
	pit["kmh"] = spd * 3.6
	pt_t = 0.0
	st = "voo"
	trail.clear()
	Sfx.play("vento_passa", 0.25, 1.4)
	if not ours():
		_ai_swing()


func ball_at(tt: float) -> Vector3:
	return (pit["rel"] as Vector3) + (pit["v"] as Vector3) * tt + (pit["a"] as Vector3) * 0.5 * tt * tt


func in_zone(q: Vector2) -> bool:
	return absf(q.x) <= ZW and q.y >= Z0 - 0.03 and q.y <= Z1 + 0.03


func _flight(dt: float) -> void:
	pt_t += dt
	var F: float = pit["F"]
	_put_ball(ball_at(pt_t), 14.0)
	trail.push(bp, cam.global_position)
	if ours():
		cur = (cur + Ctl.dir * dt * 1.15).clamp(Vector2(-0.45, 0.35), Vector2(0.45, 1.25))
		if sw.is_empty() and pt_t > 0.05 and (Ctl.hit("a") or Ctl.hit("b")):
			_swing(pt_t + LEAD, cur, Ctl.hit("b"))
	elif not ai.is_empty() and sw.is_empty() and pt_t >= float(ai["tc"]) - LEAD:
		_swing(float(ai["tc"]), ai["c"], ai["pw"])
	if not sw.is_empty() and sw["made"] and pt_t >= F:
		_contact()
		return
	# chegou na luva do receptor
	if pt_t > F + 1.15 / ((pit["v"] as Vector3).length() + 0.1):
		holder = D[1]
		Sfx.play("soco", 0.8, 1.3)
		_call()


func _ai_swing() -> void:
	var q: Vector2 = pit["pt"]
	var k: int = pit["k"]
	var L := lv()
	var out := maxf(absf(q.x) - ZW, maxf(Z0 - q.y, q.y - Z1))
	var pz := 0.76 if strikes < 2 else 0.93
	if out > 0.0:
		pz = lerpf(0.58, 0.34, L) * clampf(1.0 - out / 0.30, 0.0, 1.0) + (0.18 if strikes == 2 else 0.0)
		if k != 0:
			pz += 0.10
	if rng.randf() > pz:
		return
	var sg := lerpf(0.118, 0.078, L)
	# troca de velocidade engana; repetir o mesmo arremesso ajuda o rebatedor
	var bias := 0.0
	if k != last_k:
		bias = clampf((float(PT[k][1]) - float(PT[last_k][1])) * 0.0055, -0.06, 0.05)
	else:
		sg *= 0.85
	var tc := float(pit["F"]) + bias * rng.randf_range(0.3, 1.1) + rng.randfn(0, sg)
	var brk := (absf(float(PT[k][2])) + absf(float(PT[k][3]))) * 0.006
	var cg := lerpf(0.115, 0.07, L) + brk + float(pit.get("q", 0.5)) * 0.02
	ai = {"tc": tc, "c": q + Vector2(rng.randfn(0, cg), rng.randfn(0, cg)), "pw": rng.randf() < 0.30 and strikes < 2}


## tc: instante em que o taco cruza a placa; c: altura e lado do taco.
func _swing(tc: float, c: Vector2, pw: bool) -> void:
	var F: float = pit["F"]
	var e := tc - F
	var w := (0.085 * ease_k() * byd(1.3, 1.0 if soft else 1.12, 0.88)) if ours() else 0.080
	var swing := side_plan(0 if ours() else 1)
	w *= 1.0 - 0.16 * swing
	var RR := (0.27 if not pw else 0.19) * (byd(1.2, 1.0, 0.9) if ours() else 1.0)
	var b := Vector2(ball_at(F).z, ball_at(F).y)
	var d := c - b
	var qt := 1.0 - pow(absf(e) / (w * 1.7), 2.0)
	var ql := 1.0 - pow(d.length() / RR, 2.0)
	sw = {"tc": tc, "err": e / w, "pw": pw, "made": qt > 0.0 and ql > 0.0, "q": maxf(qt, 0) * (0.35 + 0.65 * maxf(ql, 0)), "d": d, "y": b.y if qt > 0.0 else c.y}
	# Uma troca na pausa só entra em vigor na próxima rebatida.
	sw["plan"] = swing
	sw["anim"] = F if sw["made"] else tc
	Sfx.play("vento_passa", 0.5, 1.2)


func _contact() -> void:
	var q: float = sw["q"]
	var e: float = sw["err"]
	var d: Vector2 = sw["d"]
	var pw: bool = sw["pw"]
	var sk := power(me) if ours() else lv()
	var vm := (44.5 + sk * 5.0) if not soft else (33.0 + sk * 4.0)
	var ev_ := lerpf(vm * 0.42, vm, clampf(q + rng.randfn(0, 0.06), 0, 1.05)) * (1.07 if pw else 1.0)
	ev_ *= 1.0 + 0.072 * float(sw["plan"])
	# taco por baixo da bola levanta; por cima, rola
	var la := 9.0 - d.y * 150.0 + rng.randfn(0, 5.0) + (7.0 if pw else 0.0)
	# adiantado puxa para o lado do corpo: terceira base no destro, primeira no canhoto
	var sp := e * 42.0 * (-1.0 if lefty() else 1.0) + d.x * 40.0 + rng.randfn(0, 6.0)
	if absf(e) > 1.35:
		sp = signf(e) * rng.randf_range(50, 100) * (-1.0 if lefty() else 1.0)
		ev_ *= 0.7
	la = clampf(la, -28.0, 74.0)
	foul = absf(sp) > 45.0
	var az := deg_to_rad(sp)
	var el := deg_to_rad(la)
	var v := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el)) * ev_
	hr = false
	# Contato abaixo do centro gera giro para trás. Uma bola rasteira recebe giro contrário.
	var rpm := clampf(la / 28.0, -0.60, 1.20) * (1550.0 if soft else 2000.0)
	_launch(ball_at(float(pit["F"])), v, rpm * clampf(ev_ / vm, 0.35, 1.1))
	lt = 0.0
	press = -9.0
	crossed = []
	play_done = 0.0
	st = "vivo"
	holder = null
	trail.clear()
	Sfx.play("taco", lerpf(0.5, 1.0, q), 1.0 if not soft else 1.25)
	cam.shake = maxf(cam.shake, 0.12 + q * 0.25)
	note("rebatida v=%.0f ang=%.0f lado=%.0f q=%.2f %s" % [ev_, la, sp, q, "falta" if foul else ""])
	if ours():
		hud.pop(["CEDO", "NO TEMPO", "TARDE"][0 if e < -0.55 else (2 if e > 0.55 else 1)], Hud.TEAL if absf(e) <= 0.55 else Hud.WHITE)
	_plan(0.40 if soft else 0.52)
	hype = maxf(hype, 0.45 + q * 0.3)
	if foul:
		if not take.is_empty() and not take["air"]:
			take = {}
		return
	# corredores
	var r := {"a": batter, "s": 0.0, "goal": 1, "start": 0, "v": 0.0, "out": false, "forced": true, "bat": true, "x": 0.0}
	fly_wait = not take.is_empty() and take["air"] and outs < 2
	var chain := 0
	while occupied(chain + 1) and chain < 3:
		chain += 1
	for o: Dictionary in R:
		o["forced"] = int(o["start"]) <= chain
	if not fly_wait:
		_go_forced()
	R.append(r)
	_covers()


func _go_forced() -> void:
	for o: Dictionary in R:
		if o["forced"] and not o["bat"]:
			o["goal"] = maxi(int(o["goal"]), int(o["start"]) + 1)


func _covers() -> void:
	var f: Mover = take["m"] if not take.is_empty() else null
	cover = {4: D[1] if f != D[1] else D[0], 1: D[2], 2: D[3] if bp.z < 0.0 or f == D[5] else D[5], 3: D[4] if f != D[4] else D[5]}
	if f == D[2]:
		cover[1] = D[0]
	var right := take.is_empty() or (take["p"] as Vector3).z > 0.0
	cover[2] = D[5] if (right and f != D[5]) or f == D[3] else D[3]
	if cover[3] == cover[2]:
		cover[2] = D[3]
	for b: int in cover:
		var m: Mover = cover[b]
		if m != f:
			var q := base(b)
			m.go(q + (Vector3(12, 0, 0) - q).normalized() * 0.35, 6.4)
			m.face = bp


# ------------------------------------------------------------------ bola viva

func _edge(a: Vector3, b: Vector3) -> String:
	var r := Vector2(b.x, b.z).length()
	if r < LN * 0.6:
		return ""
	var ang := atan2(b.z, b.x)
	if absf(ang) > PI / 4.0:
		return "muro" if r > LN + 4.0 else ""
	var fr := Venues.fence(ang, LN, CT)
	if r > fr and Vector2(a.x, a.z).length() <= fr:
		return "fora" if b.y > WALL else "muro"
	return ""


func _live(dt: float) -> void:
	_defend(dt)
	for r: Dictionary in R:
		_run(r, dt)
	if foul:
		if lt >= land:
			_foul()
		return
	if edge < 90.0 and not hr and lt > edge:
		hr = true
		_over_fence()
		return
	if hr:
		return
	if ours() and Ctl.hit("b") and not fly_wait:
		_risk()
	_advance_auto()
	# acabou: bola na mão e ninguém correndo
	var moving := false
	for r: Dictionary in R:
		if not r["out"] and float(r["s"]) < float(r["goal"]) - 0.001:
			moving = true
	if (holder != null and not moving and pend.is_empty() and _choose().is_empty()) or lt > 16.0:
		play_done += dt
		if play_done > 0.35 or lt > 16.0:
			_end_play()
	else:
		play_done = 0.0
	if outs >= 3:
		_end_play()


func _run(r: Dictionary, dt: float) -> void:
	if r["out"]:
		r["x"] = float(r["x"]) + dt
		return
	var g := float(r["goal"])
	var s := float(r["s"])
	var top := (vrun + 0.55) * (1.0 if not hr else 0.62)
	if s < g - 0.0001:
		if r["bat"] and lt < 0.45 and s < 0.01:
			return      # termina o golpe antes de correr
		r["v"] = move_toward(float(r["v"]), top, 9.0 * dt)
		s = minf(g, s + float(r["v"]) * dt / B)
		r["s"] = s
		if s >= g:
			r["v"] = float(r["v"]) * 0.35
			if g >= 4.0:
				_scored(r)
	else:
		r["v"] = move_toward(float(r["v"]), 0.0, 14.0 * dt)


func _scored(r: Dictionary) -> void:
	crossed.append(r)
	(lines[bat_side] as Array)[-1] += 1
	pts[bat_side] += 1
	cheer(0.9 if ours() else 0.6)
	Sfx.play("ok", 0.6)
	hud.pop("CORRIDA!" if not hr else "+1", Hud.GOLD if ours() else Hud.CORAL)


## Tempo que o corredor leva até a base b.
func need(r: Dictionary, b: int) -> float:
	var top := vrun + 0.55
	return maxf(0.0, (b - float(r["s"])) * B / top) + (1.0 - float(r["v"]) / top) * 0.42 + (0.25 if r["bat"] and lt < 0.45 else 0.0)


func _free(b: int, r: Dictionary) -> bool:
	if b == 4:
		return true
	for o: Dictionary in R:
		if o != r and not o["out"] and int(o["goal"]) == b and float(o["s"]) < 3.999:
			return false
	return true


func _sorted() -> Array:
	var l: Array = []
	for r: Dictionary in R:
		if not r["out"] and float(r["s"]) < 3.999:
			l.append(r)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) > float(b["s"]))
	return l


## Todos avaliam mais uma base; só vai quem tem folga.
func _advance_auto() -> void:
	if fly_wait or int(lt * 60.0) % 4 != 0:
		return
	for r: Dictionary in _sorted():
		var g := int(r["goal"])
		if g >= 4 or not _free(g + 1, r):
			continue
		if float(r["s"]) < g - 0.55 and not (float(r["s"]) >= float(r["start"]) and lt < 0.2):
			continue
		var mg := (0.45 if ours() else lerpf(0.55, 0.25, lv())) + (0.25 if g + 1 == 4 or outs == 0 else 0.0)
		if need(r, g + 1) + mg < eta(base(g + 1)):
			r["goal"] = g + 1


## O jogador manda correr mais uma base.
func _risk() -> void:
	for r: Dictionary in _sorted():
		var g := int(r["goal"])
		if g < 4 and _free(g + 1, r):
			r["goal"] = g + 1
			r["risk"] = true
			hud.pop("MAIS UMA BASE!", Hud.GOLD)
			Sfx.play("ui_ok", 0.6)
			return


func _choose() -> Dictionary:
	if foul or outs >= 3:
		return {}
	var best := {}
	var bs := -9.0
	var want := 0
	if not ours():
		if Ctl.dir.length() > 0.6:
			want = (1 if Ctl.dir.x > 0 else 3) if absf(Ctl.dir.x) > absf(Ctl.dir.y) else (2 if Ctl.dir.y > 0 else 4)
	for r: Dictionary in _sorted():
		var g := int(r["goal"])
		if float(r["s"]) >= g - 0.0001:
			continue
		var m: Mover = cover[g]
		var p := base(g)
		var tb := 0.24 + holder.dist(p) / vthrow
		if m == holder or holder.dist(p) < 3.0:
			tb = holder.dist(p) / 6.2
			m = holder
		var mar := need(r, g) - tb - (0.0 if _force(r) else 0.22)
		var sc := [0.0, 1.0, 1.7, 1.9, 2.6][g] as float
		if mar < -0.12:
			sc = -5.0 + mar * 0.2 + g * 0.1
		elif outs == 2 and _force(r):
			sc = 2.0 + minf(mar, 1.0)
		if want == g:
			sc += 6.0
		if sc > bs:
			bs = sc
			best = {"p": p + (Vector3(12, 0, 0) - p).normalized() * 0.25, "m": m, "key": g}
	if bs < -4.0 and holder.p.length() < B * 1.5 and bs < 4.0:
		return {}
	return best


func _force(r: Dictionary) -> bool:
	if r["bat"]:
		return int(r["goal"]) == 1
	if not r["forced"] or int(r["goal"]) != int(r["start"]) + 1:
		return false
	# deixa de ser forçado quando quem vinha atrás já saiu
	for o: Dictionary in R:
		if o["out"] and int(o["start"]) < int(r["start"]):
			return false
	return true


func _arrived(key: Variant) -> void:
	var b := int(key)
	for r: Dictionary in _sorted():
		if int(r["goal"]) == b and float(r["s"]) < b - 0.0001:
			var left := (b - float(r["s"])) * B / (vrun + 0.55)
			var f := _force(r)
			if f or left > 0.10:
				_out(r, "ELIMINADO NA %s" % ["", "PRIMEIRA", "SEGUNDA", "TERCEIRA", "CASA"][b], f)
			else:
				hud.pop("SALVO!", Hud.TEAL if ours() else Hud.CORAL)
			return


func _out(r: Dictionary, txt: String, force: bool) -> void:
	r["out"] = true
	r["x"] = 0.0
	outs += 1
	Sfx.play("apito", 0.35, 0.8)
	hud.pop(txt, Hud.CORAL if ours() else Hud.TEAL)
	cheer(0.75)
	note(txt)
	if outs >= 3 and force:
		# terceira eliminação forçada: corridas do lance não valem
		for c: Dictionary in crossed:
			pts[bat_side] -= 1
			(lines[bat_side] as Array)[-1] -= 1
		if not crossed.is_empty():
			hud.pop("CORRIDA ANULADA", Hud.CORAL)
		crossed = []


func _picked(air: bool, _m: Mover) -> void:
	if not air:
		return
	for r: Dictionary in R:
		if r["bat"]:
			_out(r, "PEGA NO AR", true)
	fly_wait = false
	if foul:
		_end_play()
		return
	# depois da pegada, quem está em base pode tentar avançar
	for r: Dictionary in R:
		r["forced"] = false
		if int(r["goal"]) > int(r["start"]):
			r["goal"] = r["start"]
			r["s"] = float(r["start"])


func _dropped() -> void:
	if fly_wait:
		fly_wait = false
		_go_forced()


func _foul() -> void:
	if strikes < 2:
		strikes += 1
	last_msg = "FORA"
	hud.pop("BOLA FORA", Hud.WHITE)
	take = {}
	_dead(0.9)


func _over_fence() -> void:
	if edge_air:
		note("home run")
		hits[bat_side] += 1
		last_msg = "hr"
		hud.say("HOME RUN!", name_of(P() if ours() else foe_p()), Hud.GOLD if ours() else Hud.CORAL, 2.4)
		cheer(1.0)
		cam.shake = 0.6
		_reage_defesa(-0.9, 0.5)
		for r: Dictionary in R:
			Reage.lance(r["a"], 1.0 if r["bat"] else 0.8)
			r["goal"] = 4
			r["forced"] = false
		if ours():
			Fx.confetti(self, Vector3(6, 9, 0))
		_dead(4.2)
	else:
		# quicou e passou a cerca: duas bases para todos
		hits[bat_side] += 1
		hud.say("DUPLA", "Quicou e passou a cerca", Hud.GOLD if ours() else Hud.CORAL, 1.8)
		for r: Dictionary in R:
			r["goal"] = mini(4, int(r["start"]) + 2)
		last_msg = "dupla"
		_dead(3.2)


func _end_play() -> void:
	if st != "vivo":
		return
	for r: Dictionary in R:
		if r["bat"] and not r["out"]:
			var g := int(r["goal"])
			hits[bat_side] += 1
			hud.pop(["", "NA PRIMEIRA", "DUPLA!", "TRIPLA!", "VOLTA COMPLETA!"][g], Hud.GOLD if ours() else Hud.CORAL)
			if g >= 2:
				cheer(0.9)
			var quem: Athlete = r["a"]
			after(0.3, func() -> void: Reage.lance(quem, 0.35 + 0.25 * g))
	last_msg = "jogada"
	_dead(1.3)


func _dead(sec: float) -> void:
	st = "morta"
	st_t = sec


## Sem contato: bola ou strike.
func _call() -> void:
	var q := Vector2(ball_at(float(pit["F"])).z, ball_at(float(pit["F"])).y)
	last_k = pit["k"]
	if not sw.is_empty():
		strikes += 1
		hud.pop("ERROU O GOLPE" if strikes < 3 else "TERCEIRO STRIKE", Hud.CORAL if ours() else Hud.TEAL)
	elif in_zone(q):
		strikes += 1
		hud.pop("STRIKE", Hud.CORAL if ours() else Hud.TEAL)
	else:
		balls += 1
		hud.pop("BOLA", Hud.TEAL if ours() else Hud.CORAL)
	last_msg = "bola"
	if strikes >= 3:
		outs += 1
		last_msg = "k"
		cheer(0.7)
		_reage_defesa(0.95, 0.45)
		if batter != null:
			Reage.leve(batter, -0.9)
		hud.say("ELIMINADO", "Três strikes", Hud.CORAL if ours() else Hud.TEAL, 1.2)
		note("strikeout")
	elif balls >= 4:
		last_msg = "bb"
		hud.say("BASE POR BOLAS", "", Hud.TEAL if ours() else Hud.CORAL, 1.2)
		note("base por bolas")
		var b := 1
		var push: Array = []
		while b <= 3:
			var found: Dictionary = {}
			for r: Dictionary in R:
				if int(r["goal"]) == b:
					found = r
			if found.is_empty():
				break
			push.append(found)
			b += 1
		crossed = []
		for r: Dictionary in push:
			r["goal"] = int(r["goal"]) + 1
		R.append({"a": batter, "s": 0.0, "goal": 1, "start": 0, "v": 0.0, "out": false, "forced": false, "bat": true, "x": 0.0})
	_dead(0.75 if last_msg == "bola" else 2.2)


func _after_call() -> void:
	var R2: Array = []
	for r: Dictionary in R:
		if not r["out"]:
			if int(r["goal"]) >= 4 and float(r["s"]) < 3.9999:
				_scored(r)
		if r["out"] or int(r["goal"]) >= 4:
			_bench(r["a"], bat_a if r["bat"] else 4)
		else:
			r["s"] = float(r["goal"])
			R2.append(r)
	R = R2
	hr = false
	foul = false
	if last_msg == "k":
		_bench(batter, bat_a)
	# virou o placar no fim da última entrada: acabou
	if half == 1 and inn >= maxinn and pts[bat_side] > pts[1 - bat_side]:
		_final()
		return
	if outs >= 3:
		_next_half()
	elif last_msg in ["bola", "FORA"]:
		_reset_play()
		st = "sinal"
		st_t = 0.7
		pt_t = 0.0
		cur = Vector2(0, 0.80)
	else:
		_next_batter(0.3)


func _next_half() -> void:
	# dez corridas de vantagem encerram o jogo
	if half == 1 and absi(pts[0] - pts[1]) >= 10:
		_final()
		return
	if half == 0:
		half = 1
		# quem fecha o jogo já está na frente: não precisa rebater
		if inn >= maxinn and pts[1 - top_side] > pts[top_side]:
			_final()
			return
	else:
		if inn >= maxinn and pts[0] != pts[1]:
			_final()
			return
		half = 0
		inn += 1
		if inn > maxinn + 2:
			pts[0 if rng.randf() < 0.5 else 1] += 1
			_final()
			return
	_half()


func _final() -> void:
	st = "fim"
	over(pts[0] > pts[1], "%d a %d" % [pts[0], pts[1]])


# ------------------------------------------------------------------ corpos

func _anim(dt: float) -> void:
	var cp := Vector2(0, 0.7)
	if not pit.is_empty() and pit.has("pt"):
		cp = pit["pt"]
	for m: Mover in D:
		var i := int(m.data["i"])
		if i == 1 and st in ["pausa", "sinal", "gesto", "voo", "morta"] and m.at_goal() and m.p.x < 0.0 and draw_anim:
			# receptor agachado leva a luva até a bola
			var r := CROUCH.duplicate()
			var tg := m.a.to_local(Vector3(-0.95, clampf(cp.y, 0.35, 1.15), clampf(cp.x, -0.4, 0.4)))
			var w := smoothstep(0.0, 0.35, pt_t) if st == "voo" else (1.0 if st == "morta" and last_msg in ["bola", "k", "bb"] else 0.0)
			r["hl"] = (r["hl"] as Vector3).lerp(tg, w)
			m.a.position = m.p
			m.yaw = rotate_toward(m.yaw, PI / 2, 7.0 * dt)
			m.a.rotation.y = m.yaw
			m.a.set_rig(r, 0.15)
			continue
		if st == "morta" and not hr and m.v.length() > 0.1:
			m.go(m.p, 1.0)
		m.step(dt, draw_anim)
	if batter != null and draw_anim:
		_anim_batter()
	for r: Dictionary in R:
		if (st == "morta" and not r["out"]):
			_run(r, dt)
		_anim_runner(r, dt)


func _anim_batter() -> void:
	var running := false
	for r: Dictionary in R:
		if r["bat"] and float(r["s"]) > 0.004:
			running = true
	if running:
		if club.get_parent() == batter:
			_club_down(club, Vector3(0.9, 0.05, 1.7 if lefty() else -1.7), 0.5)
		return
	if club.get_parent() != batter:
		if st == "vivo" or st == "morta":
			return
		club.reparent(batter)
	var tk := 0.0
	if st == "voo":
		tk = 0.26 * smoothstep(0.0, 0.30, pt_t)
	if not sw.is_empty():
		var now := pt_t if st == "voo" else float(pit["F"]) + (lt if st == "vivo" else 99.0)
		tk = clampf(0.48 + now - float(sw["anim"]), 0.26, 1.55)
	_bat_pose(batter, club, Strokes.BAT, tk, 0.48, float(sw.get("y", 0.9)), 0.98, lefty())


func _anim_runner(r: Dictionary, dt: float) -> void:
	var a: Athlete = r["a"]
	var s := float(r["s"])
	if r["bat"] and s <= 0.004 and not r["out"]:
		return
	var i := mini(int(s), 3)
	var f := s - i
	var p0 := base(i)
	var p1 := base(i + 1)
	var d := (p1 - p0).normalized()
	# curva aberta para fora ao passar pela base
	var out := Vector3(-d.z, 0, d.x) * -1.0
	var bul := 4.0 * f * (1.0 - f) * (1.1 if int(r["goal"]) - int(r["start"]) > 1 else 0.15)
	var p := p0.lerp(p1, f) - out * -bul
	var v := float(r["v"])
	if s >= float(r["goal"]) - 0.0001:
		p = base(int(r["goal"])) + (Vector3(-0.3, 0, 0) if int(r["goal"]) < 4 else Vector3(-1.5, 0, 0.8))
		if not (st == "vivo") and int(r["goal"]) < 4 and st != "morta":
			# dois passos fora da base enquanto espera o arremesso
			var n := base(int(r["goal"]) + 1) - base(int(r["goal"]))
			p = base(int(r["goal"])) + n.normalized() * (1.0 if st == "sinal" else 2.0)
	# Sai da caixa de rebatida e toma distância da base com passos.
	# A posição oficial da corrida continua em r.s.
	var before := a.position
	a.position = before.move_toward(p, dt * (vrun + 1.1 if v > 0.0 else 2.8))
	if not draw_anim:
		return
	if r["out"] and float(r["x"]) > 0.05:
		a.run_at(0.0)
		return
	var close := s < float(r["goal"]) - 0.0001 and (float(r["goal"]) - s) * B < 3.6 and int(r["goal"]) > 1 and st == "vivo" and eta(base(int(r["goal"]))) < 1.0
	if s < float(r["goal"]) - 0.0001:
		a.rotation.y = lerp_angle(a.rotation.y, atan2(d.x, d.z), 0.25)
		if close:
			var q := SLIDE.duplicate()
			a.set_rig(q, 0.12)
			if randf() < 0.2:
				Fx.at(fx, p + Vector3(0, 0.05, 0))
		else:
			a.run_at(maxf(v, 1.0))
	else:
		a.rotation.y = lerp_angle(a.rotation.y, atan2(-p.x + 9.0, -p.z), 0.12)
		a.run_at(before.distance_to(a.position) / maxf(dt, 0.001))


# ------------------------------------------------------------------ câmera e tela

func _chase() -> Array:
	if phase == "intro" or batter == null:
		return []
	if st == "vivo" or hr:
		return []
	return [Vector3(-1.6, 0, 0.3), PI / 2, 2.4, 2.0] if ours() else [D[0].p, -PI / 2, 4.0, 2.4]


func _camera(_dt: float) -> void:
	if st == "vivo" or (st == "morta" and (hr or last_msg in ["jogada", "FORA", "dupla", "hr"])):
		if lt < 0.10 and st == "vivo":
			return
		var q := Vector3(bp.x, minf(bp.y, 26.0) * 0.55, bp.z)
		var far := Vector2(bp.x, bp.z).length()
		if hr and lt > edge + 1.0:
			# volta para a festa na casa
			cam.to(Vector3(-7.5, 2.6, 5.0), Vector3(3.0, 1.2, 0.6), 38, 2.6)
			return
		var k := clampf(far / 60.0, 0.0, 1.0)
		cam.to(Vector3(-13.0 + bp.x * 0.34, 9.0 + k * 7.0, bp.z * 0.42), q.lerp(Vector3(B * 0.7, 0, 0), 0.22 if far < 45.0 else 0.0), lerpf(50, 32, k), 4.0)
		return
	if ours():
		var c := Vector3(-3.05, 1.86, 0.42)
		_delivery_camera(c, Vector3(8.0, 0.72, 0.06), 44)
	else:
		var c := Vector3(RP + 7.2, 3.3, 1.75) if not soft else Vector3(RP + 6.2, 3.0, 1.75)
		_delivery_camera(c, Vector3(0.0, 1.05, -0.12), 25 if soft else 21)


func _zone_box(h: Hud) -> void:
	var q := [spt(Vector3(0.12, Z1, -ZW)), spt(Vector3(0.12, Z1, ZW)), spt(Vector3(0.12, Z0, ZW)), spt(Vector3(0.12, Z0, -ZW))]
	for i in 4:
		h.draw_line(q[i], q[(i + 1) % 4], Color(1, 1, 1, 0.75), 2.5, true)
	for k in [1, 2]:
		var u: float = k / 3.0
		h.draw_line((q[0] as Vector2).lerp(q[1], u), (q[3] as Vector2).lerp(q[2], u), Color(1, 1, 1, 0.18), 1.5, true)
		h.draw_line((q[0] as Vector2).lerp(q[3], u), (q[1] as Vector2).lerp(q[2], u), Color(1, 1, 1, 0.18), 1.5, true)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "SOFTBOL" if soft else "BEISEBOL", NAMES[stage])
	_panel(h)
	if not draw_anim:
		return
	var S := absf(spt(Vector3(0.12, 0.8, 0.1)).x - spt(Vector3(0.12, 0.8, 0.0)).x) * 10.0
	if st in ["sinal", "gesto", "voo"]:
		_zone_box(h)
	if ours():
		if st in ["sinal", "gesto", "voo"]:
			var c := spt(Vector3(0.12, cur.y, cur.x))
			var rr := 0.27 * byd(1.2, 1.0, 0.9) * S * 0.55
			h.draw_arc(c, rr, 0, TAU, 40, Color(Hud.GOLD, 0.95), 4, true)
			h.draw_arc(c, rr * 0.42, 0, TAU, 28, Color(Hud.GOLD, 0.6), 2.5, true)
			h.draw_circle(c, 4, Hud.GOLD)
		if st == "voo" and sw.is_empty():
			var F: float = pit["F"]
			var u := pt_t / F
			if u > byd(0.12, 0.30, 0.52):
				var q := ball_at(F)
				var c := spt(q)
				h.draw_arc(c, 12, 0, TAU, 24, Hud.WHITE, 3, true)
				if dif < 2:
					var w := (F - LEAD - pt_t) / 0.40
					if w > -0.3:
						h.draw_arc(c, 14 + 60 * maxf(w, 0.0), 0, TAU, 40, Hud.TEAL if absf(w) < 0.22 else Color(Hud.WHITE, 0.8), 5, true)
		if st in ["sinal", "gesto", "voo"]:
			h.hint("{dir} leva o taco até a bola  ·  {a} rebate  {b} com força  ·  bola fora da zona: não rebata")
		elif st == "vivo" and not foul:
			h.hint("{b} manda correr mais uma base")
	else:
		if st == "sinal":
			var c := spt(Vector3(0.12, aimp.y, aimp.x))
			h.draw_arc(c, 20, 0, TAU, 30, Hud.GOLD, 4, true)
			h.draw_circle(c, 4, Hud.GOLD)
			var s := "{dir} mira"
			for i in 4:
				s += "  ·  {%s} %s" % [BTN[i], str(PT[i][0]).to_lower()]
			h.hint(s)
		elif st == "gesto":
			h.ring(1.0 - (wind_rel - wind) / 0.55, absf(wind - wind_rel) < 0.09, "a", "SOLTE", Vector2(h.W * 0.5, h.H - 190))
			h.hint("{a} no instante da soltura")
		elif st == "vivo" and holder == null and thr.is_empty() and pend.is_empty() and not take.is_empty():
			var m: Mover = take["m"]
			var c := spt(m.p + Vector3(0, 2.4, 0))
			h.ring(1.0 - (float(take["t"]) - lt) / 0.6, absf(float(take["t"]) - lt) < 0.15, "a", "", c)
			h.hint("{a} pega na hora certa  ·  segure {right} 1ª  {up} 2ª  {left} 3ª  {down} casa para escolher o arremesso")
	if st == "morta" and last_msg in ["bola", "k", "bb"] and pit.has("kmh"):
		var c := spt(ball_at(float(pit["F"])))
		h.draw_circle(c, 9, Hud.WHITE)
		h.draw_arc(c, 13, 0, TAU, 24, Hud.CORAL, 3, true)
		h.clock("%d km/h" % int(pit["kmh"]), str(PT[int(pit["k"])][0]))


## Entrada, bases ocupadas, contagem e eliminados.
func _panel(h: Hud) -> void:
	var o := Vector2(48, 40)
	h.rect(Rect2(o, Vector2(286, 118)), Color(Hud.NAVY, 0.90), 10)
	h.text(o + Vector2(18, 28), ("%dª ENTRADA" % inn if inn <= maxinn else "EXTRA") + (" ▲" if half == 0 else " ▼"), 24, Hud.WHITE, "numero", -1)
	var c := o + Vector2(226, 62)
	for b: int in [1, 2, 3]:
		var p: Vector2 = c + ([Vector2.ZERO, Vector2(30, 0), Vector2(0, -30), Vector2(-30, 0)][b] as Vector2)
		var on := false
		for r: Dictionary in R:
			if not r["out"] and int(roundf(float(r["s"]))) == b:
				on = true
		var sq := PackedVector2Array([p + Vector2(0, -14), p + Vector2(14, 0), p + Vector2(0, 14), p + Vector2(-14, 0)])
		h.draw_colored_polygon(sq, Hud.GOLD if on else Color(1, 1, 1, 0.16))
	for i in 3:
		h.draw_circle(c + Vector2(-22 + i * 22, 34), 7, Hud.CORAL if i < outs else Color(1, 1, 1, 0.18))
	h.text(o + Vector2(18, 62), "BOLAS", 17, Color(1, 1, 1, 0.7), "texto_forte", -1)
	h.text(o + Vector2(18, 92), "STRIKES", 17, Color(1, 1, 1, 0.7), "texto_forte", -1)
	for i in 3:
		h.draw_circle(o + Vector2(108 + i * 21, 62), 7, Hud.TEAL if i < balls else Color(1, 1, 1, 0.18))
	for i in 2:
		h.draw_circle(o + Vector2(108 + i * 21, 92), 7, Hud.GOLD if i < strikes else Color(1, 1, 1, 0.18))


# ------------------------------------------------------------------ robô

func _bot(dt: float) -> void:
	Ctl.bot_dir = Vector2.ZERO
	Ctl.bot_btn = {}
	if ours():
		if st in ["sinal", "gesto"]:
			bot = {}
		if st == "voo" and sw.is_empty():
			var F: float = pit["F"]
			if bot.is_empty():
				var q0 := Vector2(ball_at(F).z, ball_at(F).y)
				var go := in_zone(q0) or rng.randf() < 0.22
				bot = {"go": go, "e": rng.randfn(0.0, 0.072), "o": Vector2(rng.randfn(0, 0.07), rng.randfn(0, 0.07)), "pw": rng.randf() < 0.3}
			if pt_t > F * 0.3:
				var q := Vector2(ball_at(F).z, ball_at(F).y) + (bot["o"] as Vector2)
				Ctl.bot_dir = ((q - cur) * 9.0).limit_length(1.0)
			if bot["go"] and pt_t >= F - LEAD - dt + float(bot["e"]):
				Ctl.bot_btn = {"b" if bot["pw"] else "a": true}
		elif st == "vivo" and rng.randf() < 0.004:
			Ctl.bot_btn = {"b": true}
	else:
		if st == "sinal":
			if not bot.has("t"):
				var k := _ai_pick()
				bot = {"t": _ai_target(k), "k": k, "e": rng.randfn(0, 0.07)}
			var d: Vector2 = (bot["t"] as Vector2) - aimp
			Ctl.bot_dir = (d * 8.0).limit_length(1.0)
			if pt_t > 0.3 and int(pt_t * 60.0) % 4 == 0 and (d.length() < 0.05 or pt_t > 1.5):
				Ctl.bot_btn = {BTN[int(bot["k"])]: true}
		elif st == "gesto":
			if bot.has("e") and wind >= wind_rel + float(bot["e"]) - dt:
				Ctl.bot_btn = {"a": true}
				bot = {}
		elif st == "vivo" and not take.is_empty() and holder == null:
			if absf(float(take["t"]) - lt) < dt and rng.randf() < 0.75:
				Ctl.bot_btn = {"a": true}
		elif st in ["morta", "pausa"]:
			bot = {}
