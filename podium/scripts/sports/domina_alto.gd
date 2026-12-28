class_name DominaAlto
extends RefCounted
## Domínio da bola que chega pelo alto: coxa, peito ou testa. O corpo recua no contato e tira a força; a bola sobe um palmo, cai
## sozinha à frente do atleta e o pé a amansa quando ela toca o chão. Ela nunca deixa de voar pela própria física.
## Também decide quando o passe forte demais escapa do primeiro toque.

const PEITO := [
	[0.0, {"hip": Vector3(0, 0.90, 0.00), "spine": Vector3(-9, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.50, 1.16, 0.12), "hr": Vector3(-0.50, 1.16, 0.12), "fl": Vector3(0.17, 0.085, 0.15), "fr": Vector3(-0.17, 0.085, -0.17), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.12, {"hip": Vector3(0, 0.84, -0.05), "spine": Vector3(-19, 0, 0), "head": Vector3(24, 0, 0), "hl": Vector3(0.58, 1.12, 0.05), "hr": Vector3(-0.58, 1.12, 0.05), "fl": Vector3(0.17, 0.085, 0.17), "fr": Vector3(-0.17, 0.085, -0.17), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.42, {"hip": Vector3(0, 0.88, 0.00), "spine": Vector3(10, 0, 0), "head": Vector3(16, 0, 0), "hl": Vector3(0.38, 0.98, 0.20), "hr": Vector3(-0.38, 0.98, 0.20), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.14, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
const TESTA := [
	[0.0, {"hip": Vector3(0, 0.88, 0.00), "spine": Vector3(-4, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.44, 1.10, 0.16), "hr": Vector3(-0.44, 1.10, 0.16), "fl": Vector3(0.16, 0.085, 0.13), "fr": Vector3(-0.16, 0.085, -0.15), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.11, {"hip": Vector3(0, 0.80, -0.03), "spine": Vector3(-10, 0, 0), "head": Vector3(-6, 0, 0), "hl": Vector3(0.50, 1.02, 0.12), "hr": Vector3(-0.50, 1.02, 0.12), "fl": Vector3(0.16, 0.085, 0.14), "fr": Vector3(-0.16, 0.085, -0.15), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.42, {"hip": Vector3(0, 0.88, 0.00), "spine": Vector3(8, 0, 0), "head": Vector3(18, 0, 0), "hl": Vector3(0.34, 0.96, 0.20), "hr": Vector3(-0.34, 0.96, 0.20), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.14, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]


## A coxa sobe até a altura da bola: sg = 1 perna esquerda. h em metros do corpo padrão.
static func coxa(sg: float, h: float) -> Array:
	var joelho := clampf(h - 0.10, 0.56, 0.86)
	var sobe := "fl" if sg > 0.0 else "fr"
	var fica := "fr" if sg > 0.0 else "fl"
	var base := {"hip": Vector3(-sg * 0.03, 0.89, 0.0), "spine": Vector3(3, 0, 0), "head": Vector3(26, 0, 0), "hl": Vector3(0.44, 1.02, 0.16), "hr": Vector3(-0.44, 1.02, 0.16)}
	var out := []
	for q: Array in [[0.0, joelho - 0.40, 0.30], [0.10, joelho - 0.46, 0.27], [0.40, 0.10, 0.08]]:
		var k := base.duplicate()
		k[sobe] = Vector3(sg * 0.12, q[1], q[2])
		k[sobe + "p"] = Vector3(sg * 0.10, 0.45, 1.0)
		k[sobe + "f"] = Vector3(sg * 0.08, -0.35 if float(q[0]) < 0.3 else 0.0, 1)
		k[fica] = Vector3(-sg * 0.13, 0.085, -0.03)
		k[fica + "f"] = Vector3(-sg * 0.2, 0, 1)
		out.append([q[0], k])
	return out


## Chamado quando m ganha a bola ainda no ar. chega = velocidade dela em relação a ele. Devolve true se o domínio é pelo alto.
static func comeca(s: TeamSport, m: Mover, chega: Vector3) -> bool:
	var k := m.a.hip_h / 0.95
	var h := (s.bp.y - m.y) / k
	if h < 0.55 or m.data["gk"] or m.air() or m.busy() or s.st != "jogo" or s.fixo > 0.0 or not s.pend.is_empty():
		return false
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var hab := s.action_skill(m, "conducao")
	var quer := s._wdir() if m == s.ctl and not Ctl.bot_on else m.v.normalized()
	if quer.length_squared() < 0.04:
		quer = f
	var parte := "coxa" if h < 1.04 else ("peito" if h < 1.52 else "testa")
	var sobe := {"coxa": 1.9, "peito": 1.25, "testa": 1.0}[parte] as float
	# quem domina bem mata a bola; quem domina mal a deixa saltar para onde ela já ia
	var resto := (chega * Vector3(1, 0, 1)) * lerpf(0.20, 0.05, clampf(hab, 0.0, 1.0))
	var v := m.v + quer.normalized() * (0.55 + 0.10 * m.v.length()) - resto.limit_length(2.2)
	v.y = sobe + absf(chega.y) * 0.08
	m.data["mata"] = {"parte": parte, "t": 0.0, "w": s.bspin * 0.25}
	s.bv = v
	# a bola encosta na frente do corpo, nunca dentro dele
	var fora := (s.bp - m.p) * Vector3(1, 0, 1)
	var perto := (0.30 if parte == "coxa" else 0.24) * k + float(s.C["R"]) * 0.5
	if fora.dot(f) < perto:
		m.data["mata"]["puxa"] = f * (perto - fora.dot(f))
	var sg := 1.0 if (Basis(Vector3.UP, -m.yaw) * fora).x > 0.0 else -1.0
	if m.v.length() < 3.6:
		m.act(coxa(sg, h) if parte == "coxa" else (PEITO if parte == "peito" else TESTA))
	s._stat("matadas", int(m.data["s"]))
	return true


## Um passo do domínio pelo alto. Devolve false quando a bola já está no chão e a condução comum assume.
static func passo(s: TeamSport, m: Mover, dt: float) -> bool:
	var g: Dictionary = m.data["mata"]
	g["t"] = float(g["t"]) + dt
	var R := float(s.C["R"])
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	if g.has("puxa"):
		# tira a bola de cima do corpo em um décimo de segundo
		var falta: Vector3 = g["puxa"]
		var anda := falta.limit_length(3.2 * dt)
		s.bp += anda
		g["puxa"] = falta - anda
		if (g["puxa"] as Vector3).length_squared() < 0.0001:
			g.erase("puxa")
	# quem domina se ajeita debaixo da bola: a diferença de rumo some aos poucos
	var alvo := m.p + f * (0.40 + 0.05 * m.v.length())
	var quer := m.v + (alvo - s.bp) * Vector3(1, 0, 1) * 2.6
	var hv := (s.bv * Vector3(1, 0, 1)).move_toward(quer, 7.0 * dt)
	var q := [s.bp, Vector3(hv.x, s.bv.y, hv.z), g["w"]]
	var caindo := s.bv.y < 0.0
	s._advance_ball(q, dt)
	s.bp = q[0]
	s.bv = q[1]
	g["w"] = q[2]
	var cai := s.bp.y - R
	if caindo and cai < 0.32 and s.draw_anim and float(m.data.get("toque", 0.0)) <= 0.0:
		m.data["toque"] = 0.16          # o pé desce junto e a recebe
		m.data.erase("pe_toque")
	if caindo and (cai < 0.05 or s.bv.y > 0.0) or float(g["t"]) > 1.3 or m.dist(s.bp) > 1.5:
		m.data.erase("mata")
		s.bspin = Vector3.ZERO
		if m.dist(s.bp) > 1.05:
			# saltou longe demais: a bola é de quem chegar
			s.bv = Vector3(s.bv.x, minf(s.bv.y, 0.5), s.bv.z)
			s._let_go(m)
			s.lock = 0.10
			s._stat("escapadas", int(m.data["s"]))
			return true
		s.bp.y = maxf(R, minf(s.bp.y, R + 0.05))
		s.bv = Vector3.ZERO
		m.data["gap"] = clampf(m.dist(s.bp), 0.30, 0.95)
		m.data["gv"] = m.v.length() + 0.3
		return false
	return true


## Passe forte demais para quem recebe: a bola bate no pé e sai viva. Devolve true quando escapou.
static func escapa(s: TeamSport, m: Mover) -> bool:
	if m.data["gk"] or s.st != "jogo" or s.last == null or s.last == m:
		return false
	var rel := s.bv - m.v
	var forca := rel.length()
	var corre := m.v.length()
	var hab := clampf(s.action_skill(m, "conducao"), 0.0, 1.1)
	var risco := smoothstep(11.0, 26.0, forca) * 0.55 + smoothstep(5.5, 8.0, corre) * 0.10 + 0.14 * s._pressure(m) * smoothstep(6.0, 12.0, forca) + 0.10 * s.rain * smoothstep(8.0, 16.0, forca)
	risco *= 1.30 - hab
	if s.rng.randf() >= risco:
		return false
	var n := ((s.bp - m.p) * Vector3(1, 0, 1)).normalized()
	if n.length_squared() < 0.5 or n.dot(rel) > 0.0:
		n = -(rel * Vector3(1, 0, 1)).normalized()
	n = n.rotated(Vector3.UP, s.rng.randf_range(-0.5, 0.5))
	var bate := -rel.dot(n)
	# o pé cede e a bola volta com um quinto da força; o resto escorrega para o lado
	s.bv = m.v * 0.85 + rel.slide(n) * 0.35 + n * (0.8 + bate * 0.20)
	s.bv.y = clampf(absf(rel.y) * 0.25 + s.rng.randf_range(0.1, 0.9), 0.0, 2.4)
	s.bspin = n.cross(rel) * (0.3 / float(s.C["R"]))
	s.last = m
	s.lock = 0.16
	s.rcv = null
	s.shots += 1
	s.path_t = 0.0
	s._stat("escapadas", int(m.data["s"]))
	Sfx.em("chute", s.bp, 0.22, 1.25)
	return true
