class_name DribleCampo
## Dribles do futebol que não são troca de direção: roleta, chapéu e caneta. A bola nunca atravessa ninguém: na roleta ela
## vai debaixo da sola, no chapéu passa por cima de quem está na frente e na caneta por entre as pernas abertas.

## O corpo gira uma volta inteira por cima da bola. Um pé puxa, o outro pé leva.
static func roleta(s: TeamSport, m: Mover, side: float) -> void:
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	if m.v.length() > 1.2:
		f = m.v.slide(Vector3.UP).normalized()
	var r := Vector3(-f.z, 0, f.x)
	var len := 0.70 / float(m.a.fitness().agility)
	m.data["cut"] = {"axis": (f * 0.7 + r * side * 0.7).normalized(), "side": side, "f": f, "back": false, "fake": false, "t": 0.0, "len": len,
		"roleta": true, "yaw": m.yaw, "v": clampf(m.v.length(), 2.2, 4.4)}
	m.data["cool"] = len + 0.35
	m.data.erase("pe_toque")
	m.data["toque"] = 0.0
	s._stat("dribles", int(m.data["s"]))
	s._stat("roletas", int(m.data["s"]))
	if m == s.ctl:
		s.stam = maxf(0.0, s.stam - 0.08)
		s.hud.pop("ROLETA", Hud.TEAL)
		Ctl.rumble(0.2, 0.1, 0.09)


static func gira(s: TeamSport, m: Mover, move: Dictionary) -> void:
	var u := clampf(float(move["t"]) / float(move["len"]), 0.0, 1.0)
	var f: Vector3 = move["f"]
	var r := Vector3(-f.z, 0, f.x)
	var side := float(move["side"])
	var dir := (f + r * side * 0.55 * smoothstep(0.35, 0.85, u)).normalized()
	m.go(s._keep_out(m, m.p + dir * 2.6), float(move["v"]) * (1.0 - 0.30 * sin(PI * u)) + 2.6 * smoothstep(0.70, 1.0, u))
	# gira para o lado contrário ao da saída, protegendo a bola com as costas
	m.yaw = float(move["yaw"]) + side * TAU * smoothstep(0.02, 0.94, u)
	m.face = m.p + Vector3(sin(m.yaw), 0, cos(m.yaw)) * 4.0
	m.slide = u < 0.92
	m.data["gap"] = 0.30
	m.data["gv"] = m.v.length() + 0.4
	for k in 2:
		if u > [0.06, 0.48][k] and not move.has("t%d" % k):
			move["t%d" % k] = true
			Sfx.em("quique", m.p, 0.13, 1.4)


## Onde a bola vai durante a roleta: a sola segura, puxa para baixo do corpo e solta à frente na saída.
static func bola_roleta(m: Mover, move: Dictionary, R: float) -> Vector3:
	var u := clampf(float(move["t"]) / float(move["len"]), 0.0, 1.0)
	var f: Vector3 = move["f"]
	var r := Vector3(-f.z, 0, f.x)
	var frente := lerpf(0.36, 0.12, smoothstep(0.0, 0.40, u)) + 0.36 * smoothstep(0.52, 1.0, u)
	return m.p + f * frente + r * float(move["side"]) * (0.16 * sin(PI * u) + 0.10 * smoothstep(0.6, 1.0, u)) + Vector3.UP * R


static func pes_roleta(m: Mover, c: Vector3, move: Dictionary, R: float) -> void:
	var u := clampf(float(move["t"]) / float(move["len"]), 0.0, 1.0)
	var side := float(move["side"])
	var a := m.a
	a.layers[Athlete.Bn.PEITO] = Vector3(7.0 * sin(PI * u), side * 11.0 * sin(TAU * u), 0)
	a.layers[Athlete.Bn.BRACO_E] = Vector3(0, 0, 26.0 * sin(PI * u))
	a.layers[Athlete.Bn.BRACO_D] = Vector3(0, 0, -26.0 * sin(PI * u))
	m.data["cut_layer"] = true
	for k in 2:
		var de := [0.02, 0.44][k] as float
		var ate := [0.40, 0.80][k] as float
		var w := smoothstep(de, de + 0.09, u) * (1.0 - smoothstep(ate - 0.09, ate, u))
		if w <= 0.01:
			continue
		var esq := (side > 0.0) == (k == 0)
		a.ik["pe_e" if esq else "pe_d"] = {"pos": c + Vector3(0, R + 0.075, -0.085), "polo": Vector3(0.12 if esq else -0.12, 0.2, 1.0), "dedos": Vector3(0, -0.22, 1), "w": w * 0.94, "bounded": true}


## Cavada curta por cima do marcador. A bola fica viva: quem chega primeiro do outro lado leva.
static func chapeu(s: TeamSport, m: Mover, direcao: Vector3) -> void:
	var dir := direcao.slide(Vector3.UP).normalized()
	var perto := _na_frente(s, m, dir, 3.4)
	var d := m.dist(perto.p) if perto != null else 2.0
	# sobe o bastante para passar da mão de quem está à frente e cai logo atrás dele
	var alto := clampf(2.35 + 0.10 * d, 2.35, 2.75)
	var vy := sqrt(2.0 * 9.8 * (alto - s.bp.y))
	var T := 2.0 * vy / 9.8
	s.bv = dir * clampf((d + 2.4) / T, 2.8, 4.6) + Vector3.UP * vy
	s.bspin = Vector3.UP.cross(dir) * -0.5
	m.act(Plays.PASS_IN, 0.26, 0.48, null, 0.35, 1.35)
	m.data["cool"] = 0.8
	m.data["burst"] = 0.75
	m.data["run"] = 0.8
	s._let_go(m)
	s.rcv = m
	s.receive_at = m.p + dir * (d + 2.4)
	s.lock = 0.42
	if perto != null:
		perto.data["roll"] = s.shots
		perto.data["stun"] = maxf(float(perto.data["stun"]), 0.22)
		perto.watch = s.bp
	s._stat("dribles", int(m.data["s"]))
	s._stat("chapeus", int(m.data["s"]))
	Sfx.em("chute", s.bp, 0.26, 1.2)
	if m == s.ctl:
		s.stam = maxf(0.0, s.stam - 0.09)
		s.hud.pop("CHAPÉU", Hud.TEAL)
	s.hype = maxf(s.hype, 0.55)


## No toque longo com o marcador de frente e as pernas abertas a bola passa pelo meio delas.
static func caneta(s: TeamSport, m: Mover, dir: Vector3) -> bool:
	var o := _na_frente(s, m, dir, 1.9)
	if o == null or m.dist(o.p) < 0.75 or o.busy():
		return false
	var olha := Vector3(sin(o.yaw), 0, cos(o.yaw))
	if olha.dot(dir) > -0.62:
		return false
	# de lado ou dando o bote ele abre a base; parado de frente quase não abre
	var abre := smoothstep(0.6, 3.2, absf(o.v.dot(dir.cross(Vector3.UP)))) * 0.55 + (0.30 if float(o.data["cool"]) > 0.0 else 0.0)
	if s.rng.randf() > 0.16 + abre * (0.6 + 0.6 * s.action_skill(m, "conducao")):
		return false
	o.data["roll"] = s.shots + 1
	o.data["stun"] = maxf(float(o.data["stun"]), 0.42)
	o.contact(-dir * 0.5, 0.2, 0.2)
	s._stat("canetas", int(m.data["s"]))
	s.hype = maxf(s.hype, 0.8)
	s.crowd_reaction(o.p, 0.8)
	return true


static func _na_frente(s: TeamSport, m: Mover, dir: Vector3, alcance: float) -> Mover:
	var melhor: Mover = null
	var bd := alcance
	for o: Mover in s.M[1 - int(m.data["s"])]:
		if o.data.has("fora") or o.data["gk"] and s._box(o.p, s.goal_of(int(m.data["s"])).z):
			continue
		var v := (o.p - m.p).slide(Vector3.UP)
		var d := v.length()
		if d < bd and v.normalized().dot(dir) > 0.86:
			bd = d
			melhor = o
	return melhor
