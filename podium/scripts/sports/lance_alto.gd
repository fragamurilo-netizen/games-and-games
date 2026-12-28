class_name LanceAlto
## Finalização com a bola no ar, sem dominar: voleio de lado, voleio em salto e bicicleta.
## A bola segue o próprio voo até o ponto do contato. Quem se ajeita é o atleta: o corpo dá o último passo, inclina para
## longe da bola e a perna chega nela no instante marcado.

const TEMPO := {"voleio": 0.27, "tesoura": 0.33, "bicicleta": 0.40}
const TETO := {"campo": 19.0, "areia": 15.0, "futsal": 10.0}
const BallStyle := preload("res://scripts/sports/ball_style.gd")


## Tenta começar o lance com m. Devolve true quando ele assumiu a bola.
static func tenta(s: TeamSport, m: Mover) -> bool:
	if m.data["gk"] or m == s.last and s.lock > 0.0 or not s.pend.is_empty() or m.busy() or m.air() or s.fixo > 0.0:
		return false
	var lado := int(m.data["s"])
	var gol := s.goal_of(lado)
	var d := m.dist(gol)
	if d > float(TETO.get(s.pitch, 15.0)) or d < 2.5 or s.bp.y < 0.55 or m.dist(s.bp) > 6.0:
		return false
	var humano: bool = m == s.ctl and not Ctl.bot_on
	if humano and not Ctl.held("x"):
		return false
	if s.last != null and int(s.last.data["s"]) != lado and s.bv.length() > 12.0:
		return false
	var rumo := Vector3(gol.x - m.p.x, 0, gol.z - m.p.z).normalized()
	for tipo: String in ["voleio", "tesoura", "bicicleta"]:
		var tt := float(TEMPO[tipo])
		var c := _onde(s, tt)
		if not c.is_finite():
			continue
		var h := (c.y - m.y) * 0.95 / m.a.hip_h
		var pm := m.p + m.v * tt * 0.55
		var falta := Vector3(c.x - pm.x, 0, c.z - pm.z)
		var costas := Vector3(sin(m.yaw), 0, cos(m.yaw)).dot(rumo)
		var serve := false
		match tipo:
			"voleio": serve = h > 0.42 and h < 1.02 and falta.length() < 1.15
			"tesoura": serve = h >= 1.02 and h < 1.48 and falta.length() < 1.10 and costas > -0.35
			"bicicleta": serve = h >= 1.42 and h < 2.32 and falta.length() < 0.85 and costas < 0.30 and s.pitch != "futsal"
		if serve and tipo == "tesoura" and _desce(s, m, tt):
			return false                     # daqui a pouco ela chega na altura do voleio de pé no chão
		if not serve:
			continue
		if not humano:
			# cada atleta decide uma vez por bola: o recurso é raro, e a bicicleta mais ainda
			if int(m.data.get("alto", -1)) == s.shots:
				return false
			m.data["alto"] = s.shots
			var gosto := {"voleio": 0.52, "tesoura": 0.40, "bicicleta": 0.42}[tipo] as float
			if s.rng.randf() > gosto * (0.45 + 0.75 * s.action_skill(m, "finalizacao")) * (1.5 if s.pitch == "areia" else 1.0):
				return false
		_comeca(s, m, tipo, c, rumo)
		return true
	return false


## Quando cair para a altura do voleio comum, a bola vai estar ao lado do corpo, no alcance da perna? Então compensa esperar.
static func _desce(s: TeamSport, m: Mover, tt: float) -> bool:
	for i in 13:
		var c := _onde(s, tt + 0.02 * i)
		if not c.is_finite():
			return false
		if (c.y - m.y) * 0.95 / m.a.hip_h < 0.80:
			var d := Vector2(c.x - m.p.x, c.z - m.p.z).length()
			return d > 0.30 and d < 0.72
	return false


## Onde a bola estará daqui a tt segundos, no mesmo voo da partida. Infinito se tocar o chão antes.
static func _onde(s: TeamSport, tt: float) -> Vector3:
	var q := [s.bp, s.bv, s.bspin]
	var n := maxi(1, roundi(tt * 60.0))
	for i in n:
		s._advance_ball(q, tt / n)
		if (q[0] as Vector3).y < float(s.C["R"]) + 0.05:
			return Vector3.INF
	return q[0]


static func _comeca(s: TeamSport, m: Mover, tipo: String, c: Vector3, rumo: Vector3) -> void:
	var tt := float(TEMPO[tipo])
	var voo: Array = [s.bp]
	var q := [s.bp, s.bv, s.bspin]
	var n := maxi(1, roundi(tt * 60.0))
	for i in n:
		s._advance_ball(q, tt / n)
		voo.append(q[0])
	var dir := Vector3(-rumo.z, 0, rumo.x)               # direita de quem olha para o gol
	var lado := Vector3(c.x - m.p.x, 0, c.z - m.p.z).dot(dir)
	var esq: bool = lado < 0.0 if absf(lado) > 0.18 else BallStyle.left(m)
	var sg := 1.0 if esq else -1.0
	var k := m.a.hip_h / 0.95
	var local: Vector3
	var yaw := atan2(rumo.x, rumo.z)
	var h := (c.y - m.y) / k
	match tipo:
		"voleio":
			yaw += sg * 0.72
			local = Vector3(sg * 0.56, h, 0.46)
		"tesoura":
			yaw += sg * 0.95
			local = Vector3(sg * 0.42, h, 0.62)
			m.leap(clampf(h - 0.92, 0.12, 0.46), tt)
		_:
			yaw += PI
			local = Vector3(sg * 0.12, h, -0.16)
			m.leap(clampf(h - 1.62, 0.16, 0.60), tt)
	var y := m._jh if tipo != "voleio" else 0.0
	local.y -= y / k
	var keys: Array
	match tipo:
		"voleio": keys = voleio(local, sg, tt)
		"tesoura": keys = tesoura(local, sg, tt)
		_: keys = bicicleta(local, sg, tt)
	var alvo := c - Basis(Vector3.UP, yaw) * (local * k)
	s._stat({"voleio": "voleios", "tesoura": "voleios", "bicicleta": "bicicletas"}[tipo], int(m.data["s"]))
	s.gain(m)
	m.data.erase("leva")
	m.data.erase("mata")
	m.data["alto_lance"] = {"tipo": tipo, "voo": voo, "t": 0.0, "tt": tt, "de": m.p, "ate": Vector3(alvo.x, 0, alvo.z), "yaw0": m.yaw, "yaw": yaw,
		"sg": sg, "local": local * k, "rumo": rumo, "c": c}
	m.act(keys)
	m.freeze = true
	var humano: bool = m == s.ctl and not Ctl.bot_on
	s._shoot(m, s._wdir().x if humano else s.rng.randf_range(-1, 1), 0.42 if tipo == "bicicleta" else 0.50, false, tipo)
	if m.data["s"] == 0:
		s.hud.pop("BICICLETA!" if tipo == "bicicleta" else "VOLEIO!", Hud.GOLD, Vector2(-1, -1), 1.15)
	if tipo == "bicicleta":
		s.hype = 1.0
		s.crowd_reaction(c, 0.95)


## Um passo do lance: leva o corpo ao lugar e a bola pelo voo. Devolve onde a bola está.
static func passo(s: TeamSport, m: Mover, dt: float) -> Vector3:
	var g: Dictionary = m.data["alto_lance"]
	g["t"] = float(g["t"]) + dt
	var u := clampf(float(g["t"]) / float(g["tt"]), 0.0, 1.0)
	var w := smoothstep(0.0, 1.0, u)
	m.p = (g["de"] as Vector3).lerp(g["ate"], w)
	m.goal = m.p
	m.v = Vector3.ZERO
	m.yaw = lerp_angle(float(g["yaw0"]), float(g["yaw"]), smoothstep(0.0, 0.72, u))
	m.face = m.p + Vector3(sin(m.yaw), 0, cos(m.yaw)) * 4.0
	var voo: Array = g["voo"]
	var x := u * (voo.size() - 1)
	var i := mini(int(x), voo.size() - 2)
	return (voo[i] as Vector3).lerp(voo[i + 1], x - i)


## O pé procura a bola nos últimos centésimos e segue por ela depois da batida.
static func perna(s: TeamSport, m: Mover, dt: float) -> void:
	var g: Dictionary = m.data["alto_lance"]
	var solto: bool = s.pend.get("m") != m
	if solto:
		g["t"] = float(g["t"]) + dt
	var dtq := float(g["t"]) - float(g["tt"])
	if dtq > 0.12 or not m.busy():
		m.data.erase("alto_lance")
		m.a.ik.clear()
		return
	var w := smoothstep(-0.10, -0.015, dtq) * (1.0 - smoothstep(0.02, 0.12, dtq))
	if w <= 0.01:
		return
	var sg := float(g["sg"])
	var inv := Basis(Vector3.UP, -m.yaw)
	var c: Vector3 = g["c"]
	var rumo: Vector3 = g["rumo"]
	var ponta := inv * rumo.rotated(Vector3.UP, sg * 1.25)
	match str(g["tipo"]):
		"voleio": ponta.y = -0.12
		"tesoura": ponta.y = 0.12
		_: ponta = inv * rumo * 0.35 + Vector3.UP
	ponta = ponta.normalized()
	# tornozelo atrás da bola, na linha do chute, com o peito do pé encostado
	var atras := rumo if str(g["tipo"]) != "bicicleta" else (rumo + Vector3.DOWN * 0.45).normalized()
	var alvo := c - atras * (float(s.C["R"]) + 0.055 - dtq * (9.0 if dtq < 0.0 else 7.0))
	var q := inv * (alvo - m.p) - ponta * 0.10
	q.y = alvo.y - m.y - ponta.y * 0.10
	m.a.ik["pe_e" if sg > 0.0 else "pe_d"] = {"pos": q, "polo": Vector3(sg * 0.6, 0.35, 0.8) if str(g["tipo"]) != "bicicleta" else Vector3(sg * 0.25, -0.1, -1.0),
		"dedos": ponta, "bounded": true, "w": w}


static func _par(sg: float, r: Dictionary, bate: Vector3, ponta: Vector3, apoio: Vector3, ponta_a: Vector3) -> Dictionary:
	r["fl" if sg > 0.0 else "fr"] = bate
	r["flf" if sg > 0.0 else "frf"] = ponta
	r["fr" if sg > 0.0 else "fl"] = apoio
	r["frf" if sg > 0.0 else "flf"] = ponta_a
	return r


## Voleio com o pé de apoio no chão. A perna abre para o lado, o tronco cai para o lado contrário e o quadril vira por
## cima da bola. c: contato no corpo do atleta.
static func voleio(c: Vector3, sg: float, tt: float) -> Array:
	var ap := Vector3(-sg * 0.10, 0.085, 0.02)
	var fr := Vector3(-sg * 0.25, 0, 1)
	var alto := clampf((c.y - 0.45) / 0.55, 0.0, 1.0)
	return [
		[0.0, _par(sg, {"hip": Vector3(-sg * 0.02, 0.88, 0.0), "rot": Vector3(2, sg * 14, 0), "spine": Vector3(8, sg * 8, 0), "head": Vector3(-4, -sg * 14, 0),
			"hl": Vector3(0.46, 1.10, 0.24), "hr": Vector3(-0.46, 1.10, 0.24)}, Vector3(sg * 0.24, 0.12, -0.16), Vector3(sg * 0.2, -0.3, 1), ap, fr)],
		[tt * 0.55, _par(sg, {"hip": Vector3(-sg * 0.08, 0.89, 0.0), "rot": Vector3(-6, sg * 34, sg * (8 + 10 * alto)), "spine": Vector3(-6, sg * 20, sg * 8), "head": Vector3(4, -sg * 34, 0),
			"hl": Vector3(0.62 if sg < 0.0 else 0.40, 1.34, 0.18 if sg < 0.0 else -0.34), "hr": Vector3(-0.62 if sg > 0.0 else -0.40, 1.34, 0.18 if sg > 0.0 else -0.34)},
			Vector3(sg * 0.62, 0.42 + 0.26 * alto, -0.40), Vector3(sg * 0.9, -0.4, 0.1), ap, fr)],
		[tt, _par(sg, {"hip": Vector3(-sg * 0.10, 0.91, 0.03), "rot": Vector3(-8, -sg * 6, sg * (16 + 18 * alto)), "spine": Vector3(4, -sg * 12, sg * (6 + 8 * alto)), "head": Vector3(6, sg * 8, -sg * 10),
			"hl": Vector3(0.70, 1.22, -0.08), "hr": Vector3(-0.70, 1.22, -0.08)}, c + Vector3(-sg * 0.12, 0, -0.16), Vector3(sg * 0.9, -0.1, 0.45), ap, fr)],
		[tt + 0.14, _par(sg, {"hip": Vector3(-sg * 0.06, 0.92, 0.10), "rot": Vector3(-2, -sg * 48, sg * (12 + 10 * alto)), "spine": Vector3(18, -sg * 20, 0), "head": Vector3(-4, sg * 40, 0),
			"hl": Vector3(0.52, 1.10, -0.28), "hr": Vector3(-0.52, 1.10, -0.28)}, Vector3(-sg * 0.30, maxf(0.40, c.y * 0.80), 0.66), Vector3(-sg * 0.5, 0.1, 0.8), ap + Vector3(0, 0.03, 0), Vector3(-sg * 0.7, -0.2, 0.7))],
		[tt + 0.34, _par(sg, {"hip": Vector3(-sg * 0.04, 0.84, 0.12), "rot": Vector3(4, -sg * 58, 0), "spine": Vector3(20, -sg * 8, 0), "head": Vector3(-10, sg * 46, 0),
			"hl": Vector3(0.44, 0.98, 0.10), "hr": Vector3(-0.44, 0.98, 0.10)}, Vector3(-sg * 0.34, 0.085, 0.42), Vector3(-sg * 0.7, 0, 0.7), ap, Vector3(-sg * 0.8, 0, 0.6))],
		[tt + 0.62, _par(sg, {"hip": Vector3(-sg * 0.02, 0.91, 0.10), "rot": Vector3(2, -sg * 44, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-4, sg * 36, 0),
			"hl": Vector3(0.36, 0.92, 0.16), "hr": Vector3(-0.36, 0.92, 0.16)}, Vector3(-sg * 0.16, 0.085, 0.30), Vector3(-sg * 0.5, 0, 0.8), ap, Vector3(-sg * 0.6, 0, 0.8))],
	]


## Voleio em salto: as pernas trocam no ar como tesoura, o corpo deita de lado e cai apoiado no braço.
static func tesoura(c: Vector3, sg: float, tt: float) -> Array:
	var frente := Vector3(sg * 0.2, 0, 1)
	var dentro := "hr" if sg > 0.0 else "hl"             # braço do lado para onde o corpo cai
	var fora := "hl" if sg > 0.0 else "hr"
	var a := {"hip": Vector3(-sg * 0.02, 0.76, 0.0), "rot": Vector3(4, sg * 10, 0), "spine": Vector3(14, sg * 8, 0), "head": Vector3(-12, -sg * 10, 0)}
	a[fora] = Vector3(sg * 0.42, 0.92, -0.24)
	a[dentro] = Vector3(-sg * 0.42, 0.98, -0.20)
	var b := {"hip": Vector3(-sg * 0.06, 0.92, 0.0), "rot": Vector3(-14, sg * 22, sg * 26), "spine": Vector3(-6, sg * 14, sg * 8), "head": Vector3(8, -sg * 26, 0)}
	b[fora] = Vector3(sg * 0.36, 1.46, 0.16)
	b[dentro] = Vector3(-sg * 0.66, 1.24, 0.10)
	var g := {"hip": Vector3(-sg * 0.10, 0.90, 0.0), "rot": Vector3(-26, -sg * 6, sg * 54), "spine": Vector3(8, -sg * 10, sg * 8), "head": Vector3(12, sg * 8, -sg * 14)}
	g[fora] = Vector3(sg * 0.10, 1.52, 0.10)
	g[dentro] = Vector3(-sg * 0.80, 0.86, -0.02)
	var q := {"hip": Vector3(-sg * 0.10, 0.52, 0.02), "rot": Vector3(-18, -sg * 34, sg * 66), "spine": Vector3(10, -sg * 6, sg * 4), "head": Vector3(4, sg * 20, -sg * 24)}
	q[fora] = Vector3(-sg * 0.30, 0.86, 0.34)
	q[dentro] = Vector3(-sg * 0.70, 0.08, 0.02)
	var chao := {"hip": Vector3(-sg * 0.06, 0.17, 0.04), "rot": Vector3(-6, -sg * 44, sg * 78), "spine": Vector3(12, 0, -sg * 10), "head": Vector3(-6, sg * 14, -sg * 34)}
	chao[fora] = Vector3(-sg * 0.36, 0.30, 0.42)
	chao[dentro] = Vector3(-sg * 0.66, 0.05, 0.22)
	var senta := {"hip": Vector3(-sg * 0.02, 0.36, 0.02), "rot": Vector3(10, -sg * 30, sg * 34), "spine": Vector3(26, 0, -sg * 6), "head": Vector3(-20, 0, -sg * 10)}
	senta[fora] = Vector3(sg * 0.20, 0.52, 0.42)
	senta[dentro] = Vector3(-sg * 0.46, 0.06, 0.10)
	var pe := {"hip": Vector3(0, 0.90, 0.04), "rot": Vector3(2, -sg * 12, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.34, 0.94, 0.18), "hr": Vector3(-0.34, 0.94, 0.18)}
	return [
		[0.0, _par(sg, a, Vector3(sg * 0.16, 0.085, -0.14), frente, Vector3(-sg * 0.12, 0.085, 0.10), Vector3(-sg * 0.2, 0, 1))],
		[tt * 0.52, _par(sg, b, Vector3(sg * 0.42, 0.30, -0.42), Vector3(sg * 0.5, -0.8, 0.1), Vector3(sg * 0.02, 0.62, 0.52), Vector3(0, -0.3, 1))],
		[tt, _par(sg, g, c + Vector3(-sg * 0.10, 0, -0.16), Vector3(sg * 0.7, 0.2, 0.6), Vector3(sg * 0.10, 0.34, 0.10), Vector3(0.0, -0.5, 0.8))],
		[tt + 0.18, _par(sg, q, Vector3(sg * 0.10, 0.92, 0.78), Vector3(0, 0.4, 1), Vector3(sg * 0.36, 0.26, 0.10), Vector3(0, -0.4, 1))],
		[tt + 0.32, _par(sg, chao, Vector3(sg * 0.50, 0.42, 0.62), Vector3(sg * 0.4, 0, 1), Vector3(sg * 0.60, 0.12, 0.26), Vector3(sg * 0.4, 0, 1))],
		[tt + 0.62, _par(sg, chao, Vector3(sg * 0.52, 0.22, 0.50), Vector3(sg * 0.4, 0, 1), Vector3(sg * 0.60, 0.10, 0.20), Vector3(sg * 0.4, 0, 1))],
		[tt + 0.95, _par(sg, senta, Vector3(sg * 0.24, 0.085, 0.42), Vector3(sg * 0.2, 0, 1), Vector3(sg * 0.22, 0.10, -0.16), Vector3(0, -0.4, 1))],
		[tt + 1.35, _par(sg, pe, Vector3(sg * 0.16, 0.085, 0.20), frente, Vector3(-sg * 0.14, 0.085, -0.06), Vector3(-sg * 0.2, 0, 1))],
	]


## Bicicleta: sobe a perna contrária para ganhar altura, troca no ar e bate por cima da cabeça, de costas para o gol.
## As mãos chegam ao chão antes das costas.
static func bicicleta(c: Vector3, sg: float, tt: float) -> Array:
	var tras := Vector3(0, 0.3, -1)
	return [
		[0.0, _par(sg, {"hip": Vector3(0, 0.78, -0.02), "rot": Vector3(-4, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.40, 0.86, -0.26), "hr": Vector3(-0.40, 0.86, -0.26)},
			Vector3(sg * 0.13, 0.085, -0.06), Vector3(sg * 0.2, 0, 1), Vector3(-sg * 0.14, 0.085, 0.16), Vector3(-sg * 0.2, 0, 1))],
		[tt * 0.52, _par(sg, {"hip": Vector3(0, 0.98, -0.06), "rot": Vector3(-38, 0, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.62, 1.40, -0.10), "hr": Vector3(-0.62, 1.40, -0.10)},
			Vector3(sg * 0.13, 0.32, -0.04), Vector3(0, -0.7, 0.6), Vector3(-sg * 0.12, 1.12, 0.72), Vector3(0, 0.7, 0.7))],
		[tt, _par(sg, {"hip": Vector3(0, 0.97, -0.10), "rot": Vector3(-86, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(8, 0, 0), "hl": Vector3(0.72, 0.78, -0.52), "hr": Vector3(-0.72, 0.78, -0.52)},
			c + Vector3(0, -0.10, 0.06), Vector3(0, 0.8, -0.5), Vector3(-sg * 0.16, 1.10, 0.66), Vector3(0, 0.4, 0.9))],
		[tt + 0.17, _par(sg, {"hip": Vector3(0, 0.66, -0.12), "rot": Vector3(-104, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(30, 0, 0), "hl": Vector3(0.56, 0.22, -0.66), "hr": Vector3(-0.56, 0.22, -0.66)},
			Vector3(sg * 0.14, 1.34, -0.46), tras, Vector3(-sg * 0.16, 1.18, 0.40), Vector3(0, 0.9, 0.4))],
		[tt + 0.32, _par(sg, {"hip": Vector3(0, 0.25, -0.12), "rot": Vector3(-96, 0, 0), "spine": Vector3(26, 0, 0), "head": Vector3(34, 0, 0), "hl": Vector3(0.54, 0.05, -0.52), "hr": Vector3(-0.54, 0.05, -0.52)},
			Vector3(sg * 0.15, 0.94, 0.12), Vector3(0, 0.9, 0.3), Vector3(-sg * 0.16, 0.74, 0.44), Vector3(0, 0.7, 0.7))],
		[tt + 0.56, _par(sg, {"hip": Vector3(0, 0.14, -0.10), "rot": Vector3(-88, 0, 0), "spine": Vector3(10, 0, 0), "head": Vector3(26, 0, 0), "hl": Vector3(0.62, 0.05, -0.30), "hr": Vector3(-0.62, 0.05, -0.30)},
			Vector3(sg * 0.17, 0.34, 0.62), Vector3(0, 0.5, 0.9), Vector3(-sg * 0.18, 0.20, 0.66), Vector3(0, 0.5, 0.9))],
		[tt + 0.98, _par(sg, {"hip": Vector3(0, 0.15, -0.04), "rot": Vector3(-30, 0, 0), "spine": Vector3(38, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.42, 0.06, -0.24), "hr": Vector3(-0.42, 0.06, -0.24)},
			Vector3(sg * 0.18, 0.085, 0.52), Vector3(sg * 0.2, 0.1, 1), Vector3(-sg * 0.18, 0.085, 0.46), Vector3(-sg * 0.2, 0.1, 1))],
		[tt + 1.32, _par(sg, {"hip": Vector3(0, 0.48, 0.16), "rot": Vector3(16, 0, 0), "spine": Vector3(34, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.34, 0.60, 0.46), "hr": Vector3(-0.34, 0.60, 0.46)},
			Vector3(sg * 0.18, 0.085, 0.36), Vector3(sg * 0.2, 0, 1), Vector3(-sg * 0.18, 0.085, 0.18), Vector3(-sg * 0.2, 0, 1))],
		[tt + 1.68, _par(sg, {"hip": Vector3(0, 0.92, 0.10), "rot": Vector3(2, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.32, 0.92, 0.14), "hr": Vector3(-0.32, 0.92, 0.14)},
			Vector3(sg * 0.16, 0.085, 0.20), Vector3(sg * 0.2, 0, 1), Vector3(-sg * 0.16, 0.085, 0.06), Vector3(-sg * 0.2, 0, 1))],
	]
