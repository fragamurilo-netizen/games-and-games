extends Duel
## Vôlei de quadra (6 contra 6) e de praia (duplas).
## Cada toque é um voo da bola até a mão de alguém: passe, levantamento, ataque. O jogador controla
## quem vai tocar na bola: ajuda a posicionar, aperta na hora certa e escolhe a direção.

const HOME6 := [Vector2(1.0, 1.0), Vector2(-3.1, 2.6), Vector2(-0.2, 1.6), Vector2(3.2, 5.6), Vector2(0.2, 6.8), Vector2(-3.0, 6.0)]
const DEF6 := [Vector2(3.0, 0.9), Vector2(-3.0, 0.9), Vector2(0.0, 0.9), Vector2(3.3, 5.4), Vector2(0.0, 7.4), Vector2(-3.3, 5.4)]
const HOME2 := [Vector2(-2.0, 5.2), Vector2(2.0, 5.2)]
const DEF2 := [Vector2(0.0, 0.9), Vector2(0.0, 5.8)]

var beach := false
var N := 6
var HW := 4.5
var HL := 9.0
var NET := 2.43
var HC := 3.15                     # altura do ataque
var M: Array = [[], []]
var ball: MeshInstance3D
var trail: Trail
var st := "saque"
var st_t := 0.0
var server := 0
var srv := 5
var fl := {"p0": Vector3.ZERO, "v": Vector3.ZERO, "g": 9.8, "T": 1.0}
var tb := 0.0
var bp := Vector3(0, 1, 0)
var nx := {}                       # próximo toque: kind, s, i, t, pos, hard
var last := 0                      # lado que tocou por último
var last_i := 0
var touch := 0
var out := false                   # a bola vai cair fora
var press_t := -9.0
var press_k := "a"
var press_d := Vector2.ZERO
var blk := [[], []]                # bloqueadores: {m, tc}
var my_blk: Mover
var serve_u := 0.0
var ring_u := -1.0
var ring_lab := ""
var rally := 0
var win_pts := 7
var dust: GPUParticles3D
var sand: Sand
var _bp0 := Vector3(0, 5, 0)
var bot_q := {}
## Rodízio de saque: o líbero (4) não saca. Muda quando o time recupera o saque.
const ORDER := [5, 3, 1, 2, 0]
var rot := [0, 0]
var pv := Vector3.ZERO             # velocidade da bola depois do ponto


func _side(p: Dictionary, fora: bool) -> Array:
	var b := str(ev["p"]["tipo"]) == "praia"
	var k := "praia" if b else "volei"
	var f := fora and swap_kit(p)
	var ms := Roster.mates(p, 1 if b else 5, "alto")
	if b:
		return [[p, k, f], [ms[0], k, f]]
	# levantador, ponta (o craque), central, oposto, líbero, ponta 2
	return [[ms[0], k, f], [p, k, f], [ms[1], k, f], [ms[2], k, f], [ms[3], k, not f], [ms[4], k, f]]


func _setup() -> void:
	beach = str(ev["p"]["tipo"]) == "praia"
	N = 2 if beach else 6
	HW = 4.0 if beach else 4.5
	HL = 8.0 if beach else 9.0
	NET = 2.43 if ev["sexo"] == "m" else 2.24
	HC = 3.16 if ev["sexo"] == "m" else 2.90
	win_pts = int(ev["p"].get("pontos", 7))
	hype_base = 0.3
	intro_len = 5.0
	_split()
	if beach:
		_court_beach()
	else:
		_court_hall()
	var nn := Node3D.new()
	nn.position.y = NET - 1.0
	add_child(nn)
	Stage.net(nn, Vector3(-HW - 0.4, 0, 0), Vector3(HW + 0.4, 0, 0), 1.0, 0.1, 0.07)
	var b := Build.new()
	b.color(Hud.CORAL if beach else Color("#2a55c0"), 0.5)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3((HW + 0.9) * s, 0, 0), Vector3((HW + 0.9) * s, 2.55, 0), 0.07, 12)
		b.color(Color.WHITE, 0.5)
		for i in 6:
			b.color(Color("#d8202c") if i % 2 == 0 else Color.WHITE, 0.5)
			b.cyl(Vector3(HW * s, NET - 0.2 + i * 0.17, 0), Vector3(HW * s, NET - 0.03 + i * 0.17, 0), 0.008, 6)
		b.color(Hud.CORAL if beach else Color("#2a55c0"), 0.5)
	add_child(b.node())
	ball = Gear.ball("praia" if beach else "volei", 1.12)
	add_child(ball)
	trail = Trail.new(0.07, Color(1, 1, 0.85, 0.45), 16)
	add_child(trail)
	dust = Fx.burst(self, "poeira" if not beach else "terra", 26)
	_movers()
	_new_point()
	_step_movers(0.02)


func _court_hall() -> void:
	Stage.sky(self, "interno", 60)
	Stage.arena(self, 12, 16, 16, {"seat": Color("#ff5a4e"), "seat2": Color("#6c3bd1")})
	Stage.ground(self, "lona", Vector2(24, 32), Vector3.ZERO, {"col": Color("#1f9a8a"), "col2": Color("#1d9384")})
	Stage.ground(self, "lona", Vector2(9, 18), Vector3(0, 0.006, 0), {"col": Color("#ea7a3c"), "col2": Color("#e37437")})
	Stage.lines(self, [["r", -4.5, -9, 4.5, 9], ["l", -4.5, 0, 4.5, 0], ["l", -4.5, -3, 4.5, -3], ["l", -4.5, 3, 4.5, 3]], 0.05, Color.WHITE, 0.012)


func _court_beach() -> void:
	Stage.sky(self, "tarde" if ev["sexo"] == "f" else "dia", 40.0)
	sand = Sand.make(self, Rect2(-8, -12, 16, 24), 0.0, 60.0, 420)
	Stage.water(self, Vector2(700, 260), Vector3(0, -0.5, -190), {}, 6.0)
	Stage.lines(self, [["r", -4, -8, 4, 8]], 0.06, Color("#2457c8"), 0.035)
	Stage.stand(self, Vector3(-9.5, 0, -14), Vector3(-9.5, 0, 14), 12, {"seed": 4})
	Stage.stand(self, Vector3(9.5, 0, 14), Vector3(9.5, 0, -14), 12, {"seed": 5})
	Stage.stand(self, Vector3(8.5, 0, -15.5), Vector3(-8.5, 0, -15.5), 8, {"seed": 6})
	Stage.boards(self, Vector3(-8.4, 0, -15.4), Vector3(8.4, 0, -15.4), 0.9, 0)
	Stage.boards(self, Vector3(-9.4, 0, 14), Vector3(-9.4, 0, -14), 0.9, 1)
	Stage.boards(self, Vector3(9.4, 0, -14), Vector3(9.4, 0, 14), 0.9, 2)
	var pts: Array = []
	for i in 12:
		pts.append(Vector3(-30 + i * 5.6 + rng.randf() * 2.0, 0, -27.0 - rng.randf() * 4.0))
	Stage.trees(self, pts, "palmeira", 3)
	Stage.skyline(self, Vector3(-220, 0, -260), 200, 20)


func _movers() -> void:
	for s in 2:
		M[s] = []
		var l: Array = home if s == 0 else away
		for i in l.size():
			var m := Mover.new(l[i], W(s, HOME6[i] if not beach else HOME2[i]), PI if s == 0 else 0.0)
			m.a.grip = [0.12, 0.12]
			m.hands = 2
			m.data = {"s": s, "i": i}
			m.inert = true
			m.acc = 20.0 if not beach else 15.0     # a areia segura a arrancada
			m.grip_v = 18.0 if not beach else 13.0
			m.pace = rng.randf_range(0.97, 1.04)
			M[s].append(m)


func _swapped() -> void:
	_movers()


## Posição de quadra (x para a direita do time, z para o fundo) no mundo.
func W(s: int, q: Vector2, y := 0.0) -> Vector3:
	return Vector3(q.x, y, q.y) if s == 0 else Vector3(-q.x, y, -q.y)


func _match() -> void:
	server = rng.randi() % 2
	pts = [0, 0]
	rot = [rng.randi() % 2, rng.randi() % 2] if beach else [0, 0]
	_new_point()


func _new_point() -> void:
	st = "saque"
	st_t = 0.0
	serve_u = 0.0
	rally = 0
	touch = 0
	nx = {}
	blk = [[], []]
	my_blk = null
	out = false
	press_t = -9.0
	ring_u = -1.0
	slow = 1.0
	if trail:
		trail.clear()
	srv = rot[server] % 2 if beach else ORDER[rot[server] % ORDER.size()]
	last = server
	_shape("saque")


## Lugares de quem não está envolvido na bola.
func _shape(fase: String) -> void:
	for s in 2:
		for i in N:
			var m: Mover = M[s][i]
			var base: Vector2
			var defend := false
			match fase:
				"saque":
					base = (HOME2 if beach else HOME6)[i]
					if s == server and i == srv:
						base = Vector2(1.8, HL + (1.3 if not beach else 1.0))
					elif s == server:
						base = (DEF2[0] if beach else DEF6[i])
				"ataque0", "ataque1":
					defend = s != int(fase.right(1))
					base = (DEF2 if beach else DEF6)[i] if defend else (HOME2 if beach else HOME6)[i]
				_:
					base = (HOME2 if beach else HOME6)[i]
			m.goal = W(s, base)
			m.top = 5.0
			m.stance = "rede" if defend and base.y < 1.2 else ("baixa" if base.y > 4.0 else "base")


# ------------------------------------------------------------------ voo da bola

## g acima de 9,8 é a bola que gira para a frente e mergulha; w é o balanço da bola flutuante.
func _launch(p0: Vector3, p1: Vector3, T: float, g := 9.8, w := 0.0) -> void:
	var v := (p1 - p0) / T
	v.y += 0.5 * g * T
	fl = {"p0": p0, "v": v, "g": g, "T": T, "w": w}
	tb = 0.0
	trail.clear()


func _bpos(u: float) -> Vector3:
	var q := (fl["p0"] as Vector3) + (fl["v"] as Vector3) * u - Vector3(0, 0.5 * float(fl["g"]) * u * u, 0)
	var w := float(fl.get("w", 0.0))
	if w != 0.0:
		var k := clampf(u / float(fl["T"]), 0.0, 1.0)
		q.x += w * sin(k * TAU * 1.5) * sin(PI * k)
	return q


func _is_out(L: Vector3) -> bool:
	return absf(L.x) > HW + 0.10 or absf(L.z) > HL + 0.10


## Bola a caminho do chão em L do lado s: quem defende e onde.
func _receive(s: int, hard: float) -> void:
	var T := float(fl["T"])
	var vy := (fl["v"] as Vector3).y
	var g := float(fl["g"])
	var h := 0.80
	var y0 := (fl["p0"] as Vector3).y
	var th := (vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * (y0 - h)))) / g
	th = clampf(th, 0.12, T)
	var pd := _bpos(th)
	var best := 1e9
	var bi := 0
	for i in N:
		var m: Mover = M[s][i]
		var c := maxf(0.0, m.dist(pd) - 0.5) / 5.0
		if m.air():
			c += 0.35
		if i == 0 and not beach:
			c += 0.30
		if s == last and i == last_i:
			c += 9.0
		if c < best:
			best = c
			bi = i
	nx = {"kind": "dig", "s": s, "i": bi, "t": th, "pos": pd, "hard": hard}
	var m: Mover = M[s][bi]
	m.release()


func _tick(dt: float) -> void:
	st_t += dt
	for b: String in ["a", "x", "b", "y"]:
		if Ctl.hit(b):
			press_t = t
			press_k = b
			press_d = Ctl.dir
	match st:
		"saque":
			_serve()
		"jogo":
			tb += dt
			_play_ball()
			bp = _bpos(minf(tb, float(fl["T"])))
		"ponto":
			tb += dt
			# a bola quica com a velocidade que trouxe
			pv.y -= 9.8 * dt
			bp += pv * dt
			if bp.y < 0.11:
				bp.y = 0.11
				if absf(pv.y) > 1.2 and not beach:
					Sfx.play("quique", clampf(absf(pv.y) * 0.08, 0.1, 0.6))
				pv.y = -pv.y * (0.08 if beach else 0.66) if pv.y < -0.8 else 0.0
				pv.x *= 0.25 if beach else 0.86
				pv.z *= 0.25 if beach else 0.86
			if absf(bp.z) < 0.12 and bp.y < NET and bp.y > NET - 1.0:
				pv.z *= -0.1
			if st_t > 1.7:
				_after_point()
	if sand != null:
		sand.track(ath, dt)
	if draw_anim and dt > 0.0:
		# a rede cede e volta quando a bola encosta
		NetCloth.ball(bp, (bp - _bp0) / dt, 0.11, dt)
	_bp0 = bp
	_guide(dt)
	_step_movers(dt)
	ball.position = bp
	ball.rotate_x(dt * 7.0)
	if st != "saque":
		trail.push(bp, cam.position)
	_cams()


func _step_movers(dt: float) -> void:
	for s in 2:
		for m: Mover in M[s]:
			m.face = Vector3(bp.x, 0, bp.z) if st != "saque" else Vector3(m.p.x, 0, 0)
			m.step(dt, draw_anim)


# ------------------------------------------------------------------ saque

func _serve() -> void:
	var m: Mover = M[server][srv]
	m.stance = "base"
	if st_t < 1.0:
		press_t = -9.0
		bp = m.a.palm(0) + Vector3(0, 0.12, 0)
		return
	serve_u = (st_t - 1.0) / 0.95
	var power := serve_u
	if m.k < 0.0 and serve_u > 0.45:
		m.hands = 1
		m.act(Plays.SPIKE, 0.0, 0.9, null, 0.35, 0.35 / 0.52)
		m.leap(0.38, 0.52)
		m.goal = m.p + W(server, Vector2(0, -0.8))
	var hand: Vector3 = m.p + W(server, Vector2(0.10, -0.55)) + Vector3(0, HC - 0.45, 0)
	var h0 := m.p + W(server, Vector2(-0.1, -0.35)) + Vector3(0, 1.1, 0)
	var u := clampf(power, 0, 1.0)
	bp = h0.lerp(hand, u) + Vector3(0, 5.2 * u * (1.0 - u), 0)
	var go := false
	var q := 0.6
	var kd := "a"
	var dx := 0.0
	if server == 0:
		if press_t > 0.0 and t - press_t < 0.05 and serve_u > 0.55:
			go = serve_u >= 0.88
			if go or serve_u < 0.88:
				q = clampf(1.0 - absf(serve_u - 1.0) * 2.6, 0.05, 1.0)
				kd = press_k
				dx = press_d.x
				go = true
		elif serve_u > 1.22:
			go = true
			q = 0.25
	elif serve_u >= 1.0:
		go = true
		q = clampf(rng.randfn(0.55 + 0.3 * lv(), 0.16), 0.02, 1.0)
		var r := rng.randf()
		kd = "x" if r < 0.3 + 0.3 * lv() else ("y" if r < 0.75 else "a")
		dx = rng.randf_range(-1, 1)
	if not go:
		return
	Sfx.play("soco", 0.7, 1.3)
	st = "jogo"
	st_t = 0.0
	rally = 1
	last = server
	last_i = srv
	touch = 0
	press_t = -9.0
	ring_u = -1.0
	var o := 1 - server
	var sgn := 1.0 if server == 0 else -1.0
	var fail: float = {"a": 0.10, "y": 0.14}.get(kd, 0.24)
	if server == 0 and q > 0.88:
		hud.pop("SAQUE PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.3))
	if q < fail:
		_net_fault(server)
		return
	var L := Vector3((dx if server == 0 else dx) * HW * 0.82 + rng.randfn(0, 0.25 + 0.6 * (1.0 - q)), 0.11, -sgn * (HL * 0.78 + rng.randfn(0, 0.3) + (1.0 - q) * rng.randf_range(-1.2, 1.4)))
	var T := (1.30 if kd == "a" else 0.98) * lerpf(1.12, 0.94, q)
	if kd == "b":
		L.z = -sgn * HL * 0.40
		T = 1.35
	elif kd == "y":
		T = 1.16
	out = _is_out(L)
	# viagem mergulha com o giro; flutuante vem sem giro e balança
	_launch(bp, L, T, 13.0 if kd == "x" else 9.8, (rng.randf_range(0.16, 0.34) * (1.0 if rng.randf() < 0.5 else -1.0)) if kd == "y" else 0.0)
	_lift_over()
	slow = 0.92 if o == 0 else 1.0
	_shape("ataque%d" % server if false else "saque")
	_receive(o, float({"x": 0.42, "y": 0.28}.get(kd, 0.12)) * q)
	note("saque %d q=%.2f %s" % [server, q, kd])


## Garante que o voo passe por cima da rede.
func _lift_over() -> void:
	for i in 20:
		var v: Vector3 = fl["v"]
		var p0: Vector3 = fl["p0"]
		if absf(v.z) < 0.01 or signf(p0.z) == signf(_bpos(float(fl["T"])).z):
			return
		var tn := -p0.z / v.z
		if _bpos(tn).y > NET + 0.16:
			return
		_launch(p0, _bpos(float(fl["T"])), float(fl["T"]) * 1.05, float(fl["g"]), float(fl.get("w", 0.0)))


func _net_fault(s: int) -> void:
	var p1 := Vector3(lerpf(bp.x, 0.0, 0.2), NET - 0.35, 0.10 if s == 0 else -0.10)
	_launch(bp, p1, maxf(0.22, bp.distance_to(p1) / 14.0))
	nx = {"kind": "rede", "s": s, "t": fl["T"]}


# ------------------------------------------------------------------ toques

func _play_ball() -> void:
	var T := float(fl["T"])
	if not nx.is_empty():
		var s: int = nx["s"]
		var tn := float(nx["t"])
		match str(nx["kind"]):
			"rede":
				if tb >= T:
					Sfx.play("rede", 0.8)
					last = s
					out = true
					_launch(bp, Vector3(bp.x, 0.11, bp.z * 6.0), 0.65)
					nx = {}
				return
			"dig":
				_prep(tn - tb, Plays.DIG if (M[s][nx["i"]] as Mover).dist(nx["pos"]) < 1.25 else Plays.DIVE)
				if tb >= tn:
					_dig()
			"set":
				_prep(tn - tb, Plays.SET)
				if tb >= tn:
					_lift()
			"atk":
				_approach(tn - tb)
				if tb >= tn:
					_attack()
	if tb >= T and st == "jogo" and (nx.is_empty() or str(nx["kind"]) == "dig"):
		_floor()


## Prepara o toque: corre até a bola e arma o movimento para a hora certa.
func _prep(left: float, kk: Array) -> void:
	var m: Mover = M[nx["s"]][nx["i"]]
	if left < 0.35 and m.k < 0.0 and not nx.has("armou"):
		nx["armou"] = true
		m.hands = 1 if kk == Plays.DIVE else 2
		m.ct_off = [Vector3(0.04, -0.10, 0.02), Vector3(-0.04, -0.10, 0.02)] if kk == Plays.DIG else ([Vector3(0.12, -0.02, -0.05), Vector3(-0.12, -0.02, -0.05)] if kk == Plays.SET else [Vector3.ZERO, Vector3(0, -0.05, 0)])
		m.act(kk, 0.35 - maxf(left, 0.02), -1.0, nx["pos"], 0.35)
		if kk == Plays.DIVE:
			m.freeze = true


## Qualidade do toque do jogador pela hora do aperto. -1 = não apertou.
func _timing(w := 0.36) -> float:
	var e := t - press_t
	if e > w + 0.12 or press_t < 0.0:
		return -1.0
	return clampf(1.0 - maxf(0.0, e - 0.10) / w, 0.12, 1.0)


func _praise(q: float) -> void:
	if q > 0.88:
		hud.pop("PERFEITO!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.32), 0.8)


func _dig() -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var d := m.dist(nx["pos"])
	var hard := float(nx["hard"])
	var q := 0.0
	var ok := false
	if s == 0:
		var pt := _timing(0.42 * byd(1.25, 1.0, 0.85))
		if pt < 0.0:
			if hard < 0.3 and dif < 2:
				pt = 0.30
			else:
				nx = {}
				return
		var lim := byd(2.3, 1.9, 1.6)
		# pancada exige tempo: atrasado, a bola espirra do braço
		ok = d < lim and pt > hard * byd(0.3, 0.6, 0.75)
		q = pt * (1.0 - 0.5 * smoothstep(0.7, lim, d)) - hard * 0.35 * rng.randf()
		if ok:
			_praise(q)
	else:
		var L := lv()
		ok = d < 2.05 and rng.randf() < lerpf(0.74, 0.99, L) + (0.07 if rally == 1 else 0.0) - hard * (0.28 if not beach else 0.24) - maxf(0.0, d - 0.8) * 0.24
		q = clampf(rng.randfn(0.50 + 0.35 * L - hard * 0.3 - maxf(0.0, d - 0.8) * 0.2, 0.14), 0.0, 1.0)
		if out and rng.randf() < 0.55 + 0.3 * L:
			ok = false        # deixou sair
	if not ok:
		nx = {}
		note("defesa falhou %d d=%.2f" % [s, d])
		return
	out = false
	Sfx.play("soco", 0.5, 1.6)
	touch = 1
	last = s
	last_i = nx["i"]
	rally += 1
	press_t = -9.0
	if hard > 0.6 and q > 0.3:
		cheer(0.7)
		hud.pop("QUE DEFESA!", Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.25), 0.9)
	if q < 0.10:
		# espirrou para fora
		var a := rng.randf_range(-1, 1)
		_launch(bp, Vector3(signf(a) * (HW + 2.0 + absf(a)), 0.11, bp.z * 0.8), 1.2)
		out = true
		nx = {}
		return
	if q < 0.24 and rng.randf() < 0.45:
		# passe estourado: a bola volta de graça para o outro lado
		_launch(bp, W(1 - s, Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(2.5, 6.5)), 0.11), 1.55)
		_lift_over()
		touch = 0
		_shape("ataque%d" % (1 - s))
		_receive(1 - s, 0.0)
		note("passe estourado %d" % s)
		return
	var si := (1 - last_i) if beach else (0 if last_i != 0 else 3)
	var tx := 0.9 if not beach else clampf(m.p.x * (1 if s == 0 else -1) * 0.3, -1.5, 1.5)
	var e := (1.0 - q) * (2.6 if not beach else 1.6)
	var tp := W(s, Vector2(clampf(tx + rng.randf_range(-1, 1) * e, -4.0, 4.0), clampf((1.3 if not beach else 2.4) + rng.randf() * e, 0.9, 6.5)))
	var sm: Mover = M[s][si]
	tp.y = 2.10 * sm.a.hip_h / 0.95
	_launch(bp, tp, 1.35 if not beach else 1.45)
	nx = {"kind": "set", "s": s, "i": si, "t": fl["T"], "pos": tp, "hard": 0.0, "pq": q}
	_shape("ataque%d" % s)


func _lift() -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var pq := float(nx["pq"])
	var d := m.dist(nx["pos"])
	var q := 0.4
	var ch := 1
	var tip := false
	if s == 0:
		var pt := _timing(0.45)
		q = 0.32 if pt < 0.0 else pt
		if pt >= 0.0:
			_praise(q)
			tip = press_k == "b"
		var dx := press_d.x if pt >= 0.0 else Ctl.dir.x
		var dy := press_d.y if pt >= 0.0 else Ctl.dir.y
		ch = 3 if dx > 0.3 else (2 if dy > 0.4 and dx > -0.3 else (4 if dy < -0.4 and dx > -0.3 else 1))
	else:
		var L := lv()
		q = clampf(rng.randfn(0.55 + 0.35 * L, 0.12), 0.2, 1.0)
		tip = rng.randf() < 0.03 + 0.04 * L
		var r := rng.randf()
		ch = 1 if r < 0.38 else (3 if r < 0.66 else (2 if r < 0.86 else 4))
	if m.a.info.get("eu", false) and beach:
		pass
	q *= 1.0 - 0.4 * smoothstep(0.7, 2.2, d)
	q = clampf(q * lerpf(0.75, 1.05, pq), 0.1, 1.0)
	Sfx.play("soco", 0.25, 2.2)
	press_t = -9.0
	last = s
	last_i = nx["i"]
	touch = 2
	if tip:
		nx = {"kind": "atk", "s": s, "i": last_i, "t": 0.0, "pos": bp, "q": 0.6, "tip": true}
		_attack()
		return
	var hi := ch
	var hx: float = {1: -3.5, 2: 0.0, 3: 3.4, 4: 0.4}[ch]
	if ch == 4 and not beach:
		hi = 5            # pipe: ataque do fundo, por trás da linha de 3 m
	if beach:
		hi = 1 - last_i
		hx = clampf((M[s][hi] as Mover).p.x * (1 if s == 0 else -1) * 0.85, -2.8, 2.8)
	elif hi == last_i:
		hi = 1
		hx = -3.5
	if pq < 0.35 and ch in [2, 4] and not beach:
		hi = 1
		hx = -3.5
	var T := 1.30 if not ch in [2, 4] or beach else (0.80 if ch == 2 else 1.05)
	var tp := W(s, Vector2(hx + rng.randfn(0, 0.5) * (1.0 - q), (0.85 if hi != 5 else 2.7) + (1.0 - q) * rng.randf_range(0.1, 1.5)))
	tp.y = HC * lerpf(0.93, 1.0, q)
	_launch(bp, tp, T)
	nx = {"kind": "atk", "s": s, "i": hi, "t": T, "pos": tp, "q": q}
	_shape("ataque%d" % s)
	_cover(s, hi, tp)
	_set_block(1 - s, tp, T, ch)


## Cobertura: quem ataca ganha companheiros em volta para a bola que volta do bloqueio; a defesa acompanha o lado do ataque.
func _cover(s: int, hi: int, tp: Vector3) -> void:
	if beach:
		var m: Mover = M[s][1 - hi]
		m.goal = W(s, Vector2(tp.x * (1.0 if s == 0 else -1.0) * 0.7, 2.8))
		m.stance = "baixa"
		return
	var x := tp.x * (1.0 if s == 0 else -1.0)
	var k := 0
	for i: int in [0, 2, 4, 3, 5, 1]:
		if i == hi or k >= 3:
			continue
		var a: float = [0.5, 1.4, 2.5][k]
		k += 1
		var m: Mover = M[s][i]
		m.goal = W(s, Vector2(clampf(x - signf(x + 0.01) * sin(a) * 2.1, -HW, HW), 1.2 + absf(cos(a)) * 2.2))
		m.stance = "baixa"
	for i: int in [3, 4, 5]:
		var m: Mover = M[1 - s][i]
		m.goal.x = clampf(m.goal.x + tp.x * 0.22, -HW + 0.4, HW - 0.4)


## Prepara o bloqueio do lado s contra o ataque em tp daqui a T segundos.
func _set_block(s: int, tp: Vector3, T: float, ch: int) -> void:
	blk = [[], []]
	var cand: Array = []
	for i in N:
		if beach and i != 0 or not beach and not i in [0, 1, 2]:
			continue
		cand.append([absf((M[s][i] as Mover).p.x - tp.x), i])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var L := lv() if s == 1 else 0.6
	var n := 1 if beach or ch in [2, 4] else (2 if rng.randf() < 0.45 + 0.4 * L else 1)
	for k in n:
		var m: Mover = M[s][cand[k][1]]
		var gx := tp.x + (0.0 if k == 0 else 0.62 * signf(m.p.x - tp.x + 0.001))
		if s == 1 and rng.randf() > 0.45 + 0.45 * L:
			gx += rng.randf_range(-1.4, 1.4)
		m.goal = Vector3(clampf(gx, -HW, HW), 0, 0.55 if s == 0 else -0.55)
		m.top = 4.4
		m.stance = "rede"
		blk[s].append({"m": m, "jump": T + rng.randfn(0.02, 0.05 + 0.10 * (1.0 - L)), "on": false, "k": k})
	if s == 0:
		my_blk = blk[0][0]["m"]


## Corrida e salto do atacante; salto dos bloqueadores.
func _approach(left: float) -> void:
	var s: int = nx["s"]
	var m: Mover = M[s][nx["i"]]
	var pos: Vector3 = nx["pos"]
	var back := W(s, Vector2(0, 1.0))
	if left > 0.42 and m.k < 0.0:
		# espera atrás e entra na hora
		var run := clampf((left - 0.42) * 4.2, 0.55, 3.0)
		m.go(pos + back * run - W(s, Vector2(0.16, 0)), 6.5)
	elif not nx.has("salto"):
		nx["salto"] = true
		m.hands = 1
		m.ct_off = [Vector3.ZERO, Vector3(0, -0.10, -0.06)]
		var need := maxf(0.35, pos.y - 2.08 * m.a.hip_h / 0.95 - 0.05)
		m.leap(need, maxf(left, 0.2))
		m.act(Plays.SPIKE, 0.0, 0.9, pos, 0.35, 0.35 / maxf(left, 0.2))
		var land := pos + back * 0.22 - W(s, Vector2(0.16, 0))
		m.v = Vector3(land.x - m.p.x, 0, land.z - m.p.z) / maxf(left, 0.2)
		m.goal = land
	# bloqueio
	var o := 1 - s
	for b: Dictionary in blk[o]:
		if b["on"]:
			continue
		var bm: Mover = b["m"]
		var go := false
		var tc := 0.30
		if o == 0 and b["k"] == 0 and not (dif == 0 and press_t < 0.0):
			if press_t > 0.0 and t - press_t < 0.03 and left < 0.75:
				go = true
				b["jump"] = tb + tc
				press_t = -9.0
		elif tb >= float(b["jump"]) - tc:
			go = true
		if go:
			b["on"] = true
			bm.hands = 2
			bm.leap(0.62 if ev["sexo"] == "m" else 0.52, tc)
			bm.act(Plays.BLOCK, 0.0)
			bm.freeze = true


func _attack() -> void:
	var s: int = nx["s"]
	var o := 1 - s
	var m: Mover = M[s][nx["i"]]
	var sq := float(nx["q"])
	var q := 0.5
	var kd := "a"
	var ax := 0.0
	var ay := 0.0
	var L := lv()
	if nx.get("tip", false):
		kd = "b"
		ax = press_d.x if s == 0 else rng.randf_range(-1, 1)
		q = 0.7
	elif s == 0:
		var pt := _timing(0.40)
		q = 0.22 if pt < 0.0 else pt
		kd = press_k if pt >= 0.0 else "a"
		var dd := press_d if pt >= 0.0 else Ctl.dir
		if absf(Ctl.dir.x) > 0.3:
			dd = Ctl.dir
		ax = dd.x
		ay = dd.y
		if pt >= 0.0:
			_praise(q)
	else:
		q = clampf(rng.randfn(0.54 + 0.36 * L, 0.15), 0.08, 1.0)
		var r := rng.randf()
		kd = "a" if r < 0.52 else ("x" if r < 0.80 else ("b" if r < 0.92 else "y"))
		ax = rng.randf_range(-1, 1)
		# foge do bloqueio
		if rng.randf() < 0.3 + 0.5 * L:
			ax = -signf(bp.x + rng.randf_range(-1.5, 1.5)) * rng.randf_range(0.3, 1.0)
		ay = rng.randf_range(-0.8, 0.8)
		# atacante bom enxerga o buraco na defesa
		var bg := -1.0
		for k in 1 + int(L * 4.0):
			var cx := ax if k == 0 else rng.randf_range(-1, 1)
			var cy := ay if k == 0 else rng.randf_range(-0.8, 0.9)
			var c := Vector3(cx * HW * 0.84, 0, HL * clampf(0.62 + cy * 0.24, 0.3, 0.88))
			var g := 9.0
			for o2: Mover in M[0]:
				g = minf(g, o2.dist(c))
			for b: Dictionary in blk[0]:
				g -= 1.2 * (1.0 - smoothstep(0.4, 1.0, absf((b["m"] as Mover).p.x - lerpf(bp.x, c.x, 0.12))))
			if g > bg:
				bg = g
				ax = cx
				ay = cy
	q *= lerpf(0.75, 1.0, sq)
	var sg := 1.0 if s == 0 else -1.0
	var deep := HL * clampf(0.62 + ay * 0.24, 0.3, 0.88)
	var T := 0.60
	var hard := 0.55
	match kd:
		"x":
			T = 0.46
			hard = 0.95
			q *= 0.94
		"b":
			T = 1.05
			hard = 0.30
			deep = HL * clampf(0.30 + ay * 0.10, 0.2, 0.42)
		"y":
			T = 1.25
			hard = 0.18
			deep = HL * 0.86
	T *= lerpf(1.18, 0.95, q)
	hard *= lerpf(0.55, 1.0, q)
	var sp := 1.0 - q
	var tgt := Vector3(ax * HW * 0.84 + rng.randf_range(-1, 1) * (0.25 + sp * 1.3), 0.11, -sg * (deep + rng.randf_range(-0.6, 1.0) * (0.3 + sp * 2.2)))
	note("ataque %d %s q=%.2f sq=%.2f" % [s, kd, q, sq])
	touch = 0
	last = s
	last_i = nx["i"]
	rally += 1
	press_t = -9.0
	Sfx.play("soco", 1.0 if kd in ["a", "x"] else 0.3, 0.9 if kd == "x" else 1.05)
	if kd == "x":
		cam.shake = maxf(cam.shake, 0.22)
	if q < 0.16 and kd != "b" and rng.randf() < 0.7:
		_net_fault(s)
		return
	# bloqueio: a bola cruza a rede em xc
	var from := bp
	var f := absf(from.z) / maxf(absf(from.z - tgt.z), 0.1)
	var xc := lerpf(from.x, tgt.x, f)
	if kd in ["a", "x"] or kd == "b" and nx.get("tip", false) == false and false:
		var hitb: Dictionary = {}
		var bestd := 9.0
		for b: Dictionary in blk[o]:
			if not b["on"] or absf(tb - float(b["jump"])) > 0.24:
				continue
			var dd := absf((b["m"] as Mover).p.x - xc)
			if dd < bestd:
				bestd = dd
				hitb = b
		if bestd < 0.62:
			var tim := 1.0 - absf(tb - float(hitb["jump"])) / 0.24
			var pb := (0.86 - bestd * 0.55) * lerpf(0.55, 1.0, tim) * lerpf(1.0, 0.62, q) * (byd(1.15, 1.0, 0.9) if o == 0 else lerpf(0.75, 1.05, L))
			if rng.randf() < pb:
				_blocked(o, hitb["m"], xc, tim)
				return
	out = _is_out(tgt)
	var lift := kd in ["b", "y"]
	_launch(from, tgt, T, 13.5 if kd == "x" else (12.0 if kd == "a" else 9.8))
	_lift_over()
	if lift and o == 0:
		hud.pop("LARGADA!" if kd == "b" else "POR CIMA!", Hud.WHITE, Vector2(hud.W * 0.5, hud.H * 0.26), 0.7)
	slow = byd(0.62, 0.74, 0.86) if o == 0 and kd in ["a", "x"] else 1.0
	_receive(o, hard)


func _blocked(o: int, m: Mover, xc: float, tim: float) -> void:
	var r := rng.randf()
	var sg := 1.0 if o == 0 else -1.0
	Sfx.play("soco", 1.0, 0.75)
	bp = Vector3(xc, maxf(bp.y - 0.2, NET + 0.15), 0.12 * sg)
	last_i = m.data["i"]
	if r < 0.52 + 0.2 * tim:
		# ponto de bloqueio, com chance de cobertura
		var L := Vector3(xc + rng.randf_range(-1.2, 1.2), 0.11, -sg * rng.randf_range(1.2, 3.4))
		last = o
		out = _is_out(L)
		_launch(bp, L, 0.42)
		hud.pop("BLOQUEIO!", Hud.GOLD if o == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.3), 1.2)
		cheer(0.8)
		_receive(1 - o, 1.0)
		note("bloqueio %d" % o)
	elif r < 0.86:
		# amortecida: sobe do lado de quem bloqueou
		var L := Vector3(xc + rng.randf_range(-1.5, 1.5), 0.11, sg * rng.randf_range(3.0, 6.5))
		last = 1 - o
		out = false
		_launch(bp, L, 1.3)
		_receive(o, 0.05)
	else:
		# explorou o bloqueio
		var side := signf(xc) if absf(xc) > 0.3 else 1.0
		last = o
		out = true
		_launch(bp, Vector3(side * (HW + rng.randf_range(1.0, 2.6)), 0.11, sg * rng.randf_range(0.5, 5.0)), 0.8)
		nx = {}


func _floor() -> void:
	if st != "jogo":
		return
	var w := last if not out else 1 - last
	Sfx.play("quique", 0.9, 0.8)
	if sand != null:
		sand.dent(bp, 0.0, 0.11, 0.11, 0.035)
		sand.puff(bp)
	else:
		Fx.at(dust, Vector3(bp.x, 0.03, bp.z))
	st = "ponto"
	st_t = 0.0
	var iv: Vector3 = fl["v"]
	pv = Vector3(iv.x, iv.y - float(fl["g"]) * float(fl["T"]), iv.z)
	pv = Vector3(pv.x * (0.2 if beach else 0.7), absf(pv.y) * (0.06 if beach else 0.6), pv.z * (0.2 if beach else 0.7))
	slow = 1.0
	pts[w] += 1
	nx = {}
	ring_u = -1.0
	var ace := rally == 1 and w == server
	var txt := "ACE!" if ace else ("FORA" if out else ("PONTO!" if w == 0 else "PONTO DELES" if ev["sexo"] == "m" else "PONTO DELAS"))
	hud.pop(txt, Hud.GOLD if w == 0 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.36), 1.4)
	note("ponto %d (%s) rali %d placar %s" % [w, txt, rally, pts])
	cheer(clampf(0.45 + rally * 0.05, 0.4, 1.0) if w == 0 else 0.4)
	if server != w:
		rot[w] += 1
	server = w
	# quem fez o ponto comemora no lugar; os outros correm para a roda no meio da quadra
	var hero: Mover = M[w][last_i] if last == w else null
	for m: Mover in M[w]:
		if m.k >= 0.0 or m.air():
			continue
		if m == hero or beach:
			m.goal = m.p
			m.clip("comemorar_pulo", {"blend": 0.25, "speed": 1.2, "from": 0.3}, 1.3)
		else:
			var i: int = m.data["i"]
			m.go(W(w, Vector2(0, HL * 0.42)) + Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0)) * 0.95, 4.5)


func _after_point() -> void:
	var a: int = pts[0]
	var b: int = pts[1]
	for s in 2:
		for m: Mover in M[s]:
			m.release()
	if maxi(a, b) >= win_pts and absi(a - b) >= 2 or maxi(a, b) >= win_pts + 3:
		st = "fim"
		var win := a > b
		for m: Mover in M[0 if win else 1]:
			m.goal = m.p
			m.clip("comemorar_pulo", {"blend": 0.3, "from": 0.0}, 9.0)
		over(win, "%d a %d" % [a, b])
	else:
		_new_point()


# ------------------------------------------------------------------ ajuda ao posicionamento

func _guide(_dt: float) -> void:
	ring_u = -1.0
	ring_lab = ""
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) == "rede":
		return
	var s: int = nx["s"]
	var left := float(nx["t"]) - tb
	var kd := str(nx["kind"])
	var pos: Vector3 = nx["pos"]
	if kd in ["dig", "set"]:
		var m: Mover = M[s][nx["i"]]
		var off := W(s, Vector2(0, 0.52 if kd == "dig" else 0.12))
		var g := pos + off
		if m.k < 0.0 or kd == "dig" and m.keys != Plays.DIVE:
			var sp := 6.2
			if s == 0:
				sp *= byd(1.0, 0.86, 0.70)
				var d := Vector3(Ctl.dir.x, 0, -Ctl.dir.y)
				if d.length() > 0.3 and kd == "dig":
					var to := Vector3(g.x - m.p.x, 0, g.z - m.p.z)
					if to.length() > 0.5 and d.dot(to.normalized()) > 0.3:
						sp = 7.6
			else:
				sp *= lerpf(0.80, 1.05, lv())
				if tb < lerpf(0.26, 0.10, lv()):
					sp = 0.6
			m.go(g, sp)
		if s == 0:
			ring_u = 1.0 - left / 0.75
			ring_lab = "PASSE" if kd == "dig" and float(nx["hard"]) < 0.3 else ("DEFESA" if kd == "dig" else "LEVANTE")
	elif kd == "atk":
		if s == 0:
			ring_u = 1.0 - left / 0.75
			ring_lab = "ATAQUE"
		elif my_blk and not blk[0].is_empty() and not blk[0][0]["on"]:
			ring_u = 1.0 - (left - 0.28) / 0.7
			ring_lab = "BLOQUEIO"
			if absf(Ctl.dir.x) > 0.3:
				my_blk.goal.x = clampf(my_blk.goal.x + Ctl.dir.x * _dt * 3.0, -HW, HW)


func _who() -> Mover:
	if st == "saque" and server == 0:
		return M[0][srv]
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) == "rede":
		return null
	if nx["s"] == 0:
		return M[0][nx["i"]]
	return my_blk if str(nx["kind"]) == "atk" else null


# ------------------------------------------------------------------ câmera, grafismo e robô

func _intro_cam(u: float) -> void:
	cam.to(Vector3(9.0 - 3 * u, 3.4, 12.0), Vector3(0, 1.4, 0), 42, 3.0)


func _cams() -> void:
	var far := 1.0 if not beach else 0.88
	var z := 17.0 * far
	var y := 6.4
	var look := Vector3(bp.x * 0.35, 1.3, -1.8 + clampf(bp.z * 0.12, -1, 1))
	if st == "jogo" and not nx.is_empty() and str(nx["kind"]) == "atk" and nx["s"] == 0:
		cam.to(Vector3(bp.x * 0.7, 5.0, 11.5 * far), Vector3(bp.x * 0.45, 1.7, -2.0), 40, 3.0)
	else:
		cam.to(Vector3(bp.x * 0.28, y, z), look, 38, 3.0)


func _spt(w: Vector3) -> Vector2:
	return cam.unproject_position(w) * Vector2(hud.W, hud.H) / Vector2(cam.get_viewport().get_visible_rect().size)


func _hud(h: Hud) -> void:
	if phase != "play":
		return
	h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "PRAIA" if beach else "VÔLEI", NAMES[stage])
	var m := _who()
	if m and draw_anim:
		var c := _spt(m.p + Vector3(0, 2.35 + m.y, 0))
		h.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -20), c + Vector2(13, -20), c]), Hud.GOLD)
	if st == "saque" and server == 0 and serve_u > 0.0:
		h.ring(serve_u, absf(serve_u - 1.0) < 0.1, "a", "SAQUE", Vector2(h.W * 0.74, h.H * 0.56))
	elif ring_u > 0.0:
		h.ring(ring_u, absf(ring_u - 1.0) < 0.14, "a", ring_lab, Vector2(h.W * 0.80, h.H * 0.58))
	if t < 45.0 or ring_lab == "LEVANTE":
		var s := "{dir} mira  ·  {a} saque seguro  {x} viagem  {y} flutuante"
		match ring_lab:
			"PASSE", "DEFESA": s = "{a} na hora em que a bola chega  ·  {dir} corre"
			"LEVANTE": s = "{left} ponta   {up} meio   {right} saída   {down} fundo  +  {a}    {b} largada de segunda" if not beach else "{a} levanta  ·  {b} larga de segunda"
			"ATAQUE": s = "{dir} mira  ·  {a} cortada  {x} pancada  {b} largada  {y} por cima"
			"BLOQUEIO": s = "{a} salta no bloqueio  ·  {left} {right} ajusta"
		h.hint(s, h.H - 44, 23)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if st == "saque":
		Ctl.bot_btn["a"] = server == 0 and serve_u > 0.98
		Ctl.bot_dir.x = sin(t)
		return
	if st != "jogo" or nx.is_empty() or str(nx["kind"]) == "rede":
		return
	var left := float(nx["t"]) - tb
	var key := "%s%d" % [nx["kind"], rally]
	if not bot_q.has(key):
		bot_q = {key: maxf(0.02, rng.randfn(0.10, 0.09))}
	var d: float = bot_q[key]
	if nx["s"] == 0 and left < d and press_t < 0.0:
		match str(nx["kind"]):
			"set": Ctl.bot_dir = [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)][int(t) % 4]
			"atk": Ctl.bot_dir = Vector2(sin(t * 3.0), cos(t * 2.0))
		Ctl.bot_btn["x" if int(t) % 4 == 0 else ("b" if int(t) % 9 == 0 and str(nx["kind"]) == "atk" else "a")] = true
	elif nx["s"] == 1 and str(nx["kind"]) == "atk" and left < 0.24 + d and not blk[0].is_empty() and not blk[0][0]["on"]:
		Ctl.bot_btn["a"] = true
