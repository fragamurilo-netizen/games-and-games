class_name Conducao
## Condução do futebol, do futsal e da areia: a bola é um corpo solto que rola entre um toque e outro, e o atleta joga com o
## corpo em função dela. Antes de tocar, ele calcula onde vai estar na próxima passada (com a arrancada, a freada e a curva que
## tem de verdade) e manda a bola para lá. Virou o direcional, ele dá mais uma passada até alcançar a bola e já toca para o
## rumo novo. A bola nunca muda de velocidade sem um pé nela.
##
## m.data["leva"]: v velocidade da bola, t segundos desde o último toque, per segundos previstos até o próximo, marca segundos
## até o contato já decidido (-1 sem contato marcado), pe o pé que vai tocar.

const ALCANCE := 0.88            # até onde o pé chega, em metros, para uma perna de tamanho médio
const ARMA := 0.055              # do instante em que decide ao contato: a perna sai da passada e vai à bola
const DESCANSA := 0.14           # menor intervalo entre dois toques
const CONTACT_PEAK := 0.085     # pico do ajuste do tornozelo no instante em que a bola recebe o impulso
const PASSO := 0.05
const BallStyle := preload("res://scripts/sports/ball_style.gd")


static func vale(s: TeamSport, m: Mover) -> bool:
	return s.kind == "futebol" and s.own == m and s.pend.is_empty() and s.fixo <= 0.0 and s.st == "jogo" and not m.busy() and not m.air() \
		and not m.data.has("cut") and not m.data.has("mata") and not m.data.get("caught", false) and not s._throwing() and s.bp.y < 0.32


static func alcance(m: Mover) -> float:
	return ALCANCE * float(m.a.fitness().reach)


## Bola recebida: o que ela trazia de velocidade fica guardado, e o primeiro toque já sai para onde o atleta quer ir.
static func recebe(m: Mover, chega: Vector3, pesado: float) -> void:
	m.data["leva"] = {"v": chega.slide(Vector3.UP), "t": 1.0, "per": 0.0, "marca": 0.012, "pe": "", "pesado": pesado, "chega": chega.slide(Vector3.UP).normalized()}


## Bola já rolando à frente do atleta, sem contato marcado.
static func rolando(v: Vector3, per := 0.0) -> Dictionary:
	return {"v": v.slide(Vector3.UP), "t": 0.0, "per": per, "marca": -1.0, "pe": ""}


static func _estado(s: TeamSport, m: Mover) -> Dictionary:
	if not m.data.has("leva"):
		var v: Vector3 = m.data.get("carry_v", m.v)
		m.data["leva"] = {"v": v.slide(Vector3.UP).limit_length(m.v.length() + 2.5), "t": 1.0, "per": 0.0, "marca": -1.0, "pe": ""}
	return m.data["leva"]


## Onde o corpo estará daqui a T segundos se correr para `quer` (velocidade desejada): [posição, velocidade].
static func corpo_em(m: Mover, quer: Vector3, T: float) -> Array:
	var v0 := m.v
	var p := m.p
	var n := maxi(1, ceili(T / PASSO))
	var h := T / n
	var fit := m.a.fitness()
	for i in n:
		if m.inert:
			m._push(quer, h, m.acc * float(fit.acceleration), m.acc * float(fit.balance), float(fit.agility))
		else:
			m.v = m.v.move_toward(quer, m.acc * h)
		p += m.v * h
	var v1 := m.v
	m.v = v0
	return [p, v1]


## A velocidade que o atleta quer agora, do destino e do ritmo que recebeu.
static func vontade(m: Mover) -> Vector3:
	var d := (m.goal - m.p).slide(Vector3.UP)
	return d.normalized() * minf(m.top * m.pace, d.length() * 5.0) if d.length() > 0.06 else Vector3.ZERO


## O corpo vai ao encontro da bola. Devolve o destino e o ritmo de antes, para a decisão do atleta não se perder.
static func corpo(s: TeamSport, m: Mover, dt: float) -> Array:
	var antes := [m.goal, m.top]
	var L := _estado(s, m)
	var quer := vontade(m)
	m.data["quer"] = quer
	var bv: Vector3 = L["v"]
	var rel := (s.bp - m.p).slide(Vector3.UP)
	var r := alcance(m)
	var rumo := quer.normalized() if quer.length() > 0.5 else Vector3(sin(m.yaw), 0, cos(m.yaw))
	var falta := maxf(float(L["per"]) - float(L["t"]), 0.0)
	# para onde a vontade levaria o corpo e onde a bola estará: se os dois se separam, primeiro ele busca a bola
	var T := clampf(falta, 0.12, 0.40)
	var bola := s.bp + bv.normalized() * BolaCampo.rola(bv.length(), s.turf_drag, T).x
	var livre: Vector3 = corpo_em(m, quer, T)[0]
	var longe := (bola - livre).slide(Vector3.UP).length()
	if rel.length() > r * 0.92 and longe > r * 0.80:
		var pega := bola - rumo * 0.30
		m.goal = m.p + (pega - m.p).slide(Vector3.UP).normalized() * 3.0
		m.top = clampf((pega - m.p).slide(Vector3.UP).length() / T, minf(antes[1], 2.5), maxf(float(antes[1]), bv.length() + 2.6))
		m.top = minf(m.top, float(s.C["sprint"]) * 1.02)
	elif quer.length() > 1.0:
		# em linha: acerta o corpo com a bola para o pé passar por ela, em vez de correr em paralelo
		var lado := rumo.cross(Vector3.UP)
		var fora := (bola - livre).dot(lado)
		m.goal = m.p + rumo * 3.0 + lado * clampf(fora - signf(fora) * 0.09, -0.5, 0.5) * 1.6 * float(absf(fora) > 0.09)
	return antes


## Um passo da bola conduzida. Muda s.bp; devolve false se ela escapou.
static func passo(s: TeamSport, m: Mover, dt: float) -> bool:
	var L := _estado(s, m)
	var R := float(s.C["R"])
	var bv: Vector3 = L["v"]
	var r := alcance(m)
	var quer: Vector3 = m.data.get("quer", vontade(m))
	L["t"] = float(L["t"]) + dt
	m.data["toque"] = maxf(0.0, float(m.data.get("toque", 0.0)) - dt)
	var rel := (s.bp - m.p).slide(Vector3.UP)
	if float(L["marca"]) >= 0.0:
		L["marca"] = float(L["marca"]) - dt
		if float(L["marca"]) < 0.0:
			if rel.length() < r + 0.06:
				bv = _bate(s, m, L, quer)
			else:
				L["marca"] = -1.0
	elif float(L["t"]) >= DESCANSA and rel.length() < r + 0.05:
		var quando := _hora(s, m, L, quer, rel, dt)
		if quando >= 0.0:
			_marca(s, m, L, quando, quer)
	var rola := BolaCampo.rola(bv.length(), s.turf_drag, dt)
	bv = bv.normalized() * rola.y
	s.bp = Vector3(s.bp.x, move_toward(s.bp.y, R, dt * 1.6), s.bp.z) + bv.normalized() * rola.x
	# a bola não entra no corpo: a canela de apoio a segura
	rel = (s.bp - m.p).slide(Vector3.UP)
	var perto := rel.length()
	if perto < 0.21:
		var n := rel / perto if perto > 0.02 else Vector3(sin(m.yaw), 0, cos(m.yaw))
		s.bp += n * (0.21 - perto)
		var entra := (bv - m.v).dot(n)
		if entra < 0.0:
			bv -= n * entra
	L["v"] = bv
	m.data["gap"] = clampf(perto, 0.20, 1.6)
	m.data["gv"] = bv.length()
	if perto > r * 1.55 and rel.dot(bv - m.v) > 0.4 or perto > r * 2.1:
		s.bv = bv
		s.bspin = BolaCampo.rolando(bv, R)
		m.data.erase("leva")
		return false
	return true


## Quanto falta para o toque, ou -1 se ainda não é hora.
static func _hora(s: TeamSport, m: Mover, L: Dictionary, quer: Vector3, rel: Vector3, dt: float) -> float:
	var bv: Vector3 = L["v"]
	var sp := m.v.length()
	var t := float(L["t"])
	var parado := quer.length() < 0.5
	if parado and sp < 0.6:
		# parado com a bola: ela descansa ao lado do pé. Só é puxada se o corpo virou e ela ficou para trás, ou se ainda rola
		var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
		return ARMA if bv.length() > 0.25 or rel.length() > 0.62 or rel.normalized().dot(f) < 0.35 and t > 0.30 else -1.0
	# a vontade mudou? Compara onde o corpo vai estar com onde a bola vai estar
	var T := clampf(float(L["per"]) - t, 0.10, 0.34)
	var fim := corpo_em(m, quer, T)
	var bola := s.bp + bv.normalized() * BolaCampo.rola(bv.length(), s.turf_drag, T).x
	var rumo: Vector3 = (fim[1] as Vector3).normalized() if (fim[1] as Vector3).length() > 0.6 else Vector3(sin(m.yaw), 0, cos(m.yaw))
	var d := (bola - (fim[0] as Vector3)).slide(Vector3.UP)
	var fora := (d - rumo * clampf(d.dot(rumo), 0.22, 0.62)).length()
	if fora > 0.24:
		return ARMA
	# corrida normal: o pé que passa para a frente encontra a bola
	var frente := rel.dot(m.v / sp) if sp > 0.7 else rel.length()
	var foge := bv.dot(m.v / sp) - sp if sp > 0.7 else 0.0
	if s.draw_anim and sp > 0.7 and foge <= 0.35:
		var pe := PeNaBola.passa(m, frente, foge, float(s.C["R"]), dt)
		if not pe.is_empty():
			L["pe"] = pe[0]
			return maxf(float(pe[1]), 0.02)
	if frente < (0.27 if s.draw_anim else 0.40) and foge <= 0.0:
		return 0.03
	return -1.0


## Marca o contato: a perna sai da passada e chega à bola quando `quando` zera.
static func _marca(s: TeamSport, m: Mover, L: Dictionary, quando: float, _quer: Vector3) -> void:
	L["marca"] = quando
	m.data["toque"] = CONTACT_PEAK + quando
	if str(L["pe"]) == "":
		if s.draw_anim:
			# o pé mais perto da bola, com vantagem para o que está no ar
			var alvo := s.bp + (L["v"] as Vector3) * quando
			var e := m.a.bone_pos(Athlete.Bn.PE_E)
			var d := m.a.bone_pos(Athlete.Bn.PE_D)
			var de := Vector2(e.x - alvo.x, e.z - alvo.z).length() - minf(e.y, 0.3) * 0.5
			var dd := Vector2(d.x - alvo.x, d.z - alvo.z).length() - minf(d.y, 0.3) * 0.5
			var bias := 0.07 if BallStyle.left(m) else -0.07
			L["pe"] = "pe_e" if de < dd + bias else "pe_d"
		else:
			L["pe"] = BallStyle.receiving_foot(m, s.bp + (L["v"] as Vector3) * quando)
	m.data["pe_toque"] = L["pe"]


## O contato. A bola sai para onde o corpo vai estar no próximo toque, um palmo à frente e do lado do pé que vem.
static func _bate(s: TeamSport, m: Mover, L: Dictionary, quer: Vector3) -> Vector3:
	var bv: Vector3 = L["v"]
	if str(L["pe"]).is_empty():
		L["pe"] = BallStyle.receiving_foot(m, s.bp)
		m.data["pe_toque"] = L["pe"]
	# O passo pode atravessar o instante marcado. A pose deste quadro
	# precisa mostrar o contato, mesmo a 30 Hz ou numa mudança de ritmo.
	m.data["toque"] = CONTACT_PEAK
	var esq := str(L["pe"]) == "pe_e"
	var tec := clampf(s.action_skill(m, "conducao"), 0.0, 1.0)
	var weak := BallStyle.weak(m, L["pe"], tec)
	var perto := s._pressure(m)
	var T := periodo(s, m, quer, perto, tec)
	var fim := corpo_em(m, quer, T)
	var v1: Vector3 = fim[1]
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var rumo := v1.normalized() if v1.length() > 0.8 else (quer.normalized() if quer.length() > 0.5 else f)
	var lado := rumo.cross(Vector3.UP)
	# Um toque curto favorece o pé dominante. A pressão exige proteger do lado livre.
	var bias := -1.0 if BallStyle.left(m) else 1.0
	var desvia := lado * lerpf(-0.10 if esq else 0.10, bias * 0.125, 0.38 * (1.0 - perto))
	if perto > 0.15:
		var o := _marcador(s, m)
		if o != null:
			var foge := ((m.p - o.p) * Vector3(1, 0, 1)).normalized()
			desvia = desvia.lerp((foge - rumo * foge.dot(rumo)) * 0.20, perto)
	var frente := lerpf(0.46, 0.37, tec) - 0.06 * perto if quer.length() > 0.5 else 0.33
	var alvo: Vector3 = fim[0] + rumo * frente + desvia
	if L.has("pesado"):
		# primeiro toque: passe forte num pé pior espirra para o lado de onde a bola vinha
		var behind := smoothstep(0.1, 0.9, (L["chega"] as Vector3).dot(f))
		var erro := float(L["pesado"]) * (1.0 + 0.38 * weak + 0.23 * behind + 0.18 * perto)
		alvo += (L["chega"] as Vector3) * erro * 0.75 + lado * s.rng.randfn(0.0, lerpf(0.115, 0.044, tec) + erro * 0.22)
		L.erase("pesado")
	else:
		alvo += lado * s.rng.randfn(0.0, lerpf(0.075, 0.020, tec)) + rumo * s.rng.randfn(0.0, lerpf(0.09, 0.03, tec))
	var d := (alvo - s.bp).slide(Vector3.UP)
	var novo := d.normalized() * minf(_saida(d.length(), T, s.turf_drag), 4.0 + float(s.C["sprint"]) * 1.15)
	# Sola sobre uma bola ao alcance. Em vez de empurrá-la repetidamente
	# até o alvo, amortece quando o jogador para e o corpo terminou de frear.
	if quer.length() < 0.5 and m.v.length() < 0.45 and d.length() < 0.20 and bv.length() < 3.8:
		novo = Vector3.ZERO
	# passar por dentro do corpo não vale: contorna o pé de apoio
	var rel := (s.bp - m.p).slide(Vector3.UP)
	var nr := novo - m.v
	if nr.length() > 0.5 and rel.dot(nr) < 0.0:
		var passa := rel - nr.normalized() * rel.dot(nr.normalized())
		if passa.length() < 0.27:
			var abre := passa.normalized() if passa.length() > 0.03 else lado * (1.0 if esq else -1.0)
			novo += abre * (0.27 - passa.length()) / maxf(rel.length() / nr.length(), 0.10)
	L["v"] = novo
	L["t"] = 0.0
	L["per"] = T
	L["marca"] = -1.0
	L["pe"] = ""
	m.data["stride"] = -1.0 if esq else 1.0
	m.data["roll_axis"] = rumo
	# de que lado o pé encosta: contra a mudança que deu na bola
	var dv := novo - bv
	m.data["encosta"] = dv.normalized() if dv.length() > 0.4 else rumo
	Sfx.play("quique", clampf(0.05 + dv.length() * 0.016, 0.06, 0.24), 1.4)
	return novo


## Segundos até o próximo toque: miúdo sob marcação, na virada e devagar; comprido em campo aberto.
static func periodo(s: TeamSport, m: Mover, quer: Vector3, perto: float, tec: float) -> float:
	var sp := m.v.length()
	var vira := 0.0
	if quer.length() > 0.5 and sp > 0.7:
		vira = clampf(1.0 - (m.v / sp).dot(quer.normalized()), 0.0, 1.0)
	var T := lerpf(0.33, 0.46, smoothstep(2.0, 7.6, sp)) * (1.0 - 0.24 * vira - 0.20 * perto)
	T += 0.14 * smoothstep(5.6, 7.6, sp) * (1.0 - perto) * (1.0 - clampf(vira * 3.0, 0.0, 1.0))
	return T * float({"futsal": 0.80, "areia": 0.84}.get(s.pitch, 1.0)) * lerpf(1.08, 0.94, tec) * float(m.a.fitness().reach) * BallStyle.cadence(m)


## Velocidade de saída para a bola andar d metros em T segundos.
static func _saida(d: float, T: float, freio: float) -> float:
	var b := BolaCampo.B * freio / BolaCampo.FREIO
	var w := BolaCampo.A / BolaCampo.B
	return maxf(0.0, (d + w * T) * b / (1.0 - exp(-T * b)) - w)


static func _marcador(s: TeamSport, m: Mover) -> Mover:
	var o: Mover = null
	for q: Mover in s.M[1 - int(m.data["s"])]:
		if not q.data.has("fora") and (o == null or q.dist(m.p) < o.dist(m.p)):
			o = q
	return o


## O pé no contato, no espaço do corpo: encosta no lado de onde a bola é empurrada. Quem freia a bola pisa nela.
static func pe(s: TeamSport, m: Mover, inv: Transform3D, peso: float) -> Dictionary:
	var R := float(s.C["R"])
	var sg := 1.0 if m.data["pe_toque"] == "pe_e" else -1.0
	var L: Dictionary = m.data.get("leva", {})
	var n: Vector3 = m.data.get("encosta", Vector3.ZERO)
	if float(L.get("marca", -1.0)) >= 0.0 or n == Vector3.ZERO:
		# ainda não bateu: o lado sai da vontade
		var quer: Vector3 = m.data.get("quer", m.v)
		n = quer - (L.get("v", m.v) as Vector3)
		n = n.normalized() if n.length() > 0.6 else Vector3(sin(m.yaw), 0, cos(m.yaw))
	var c := inv * s.bp
	var l := (inv.basis * n).normalized()
	if l.z < -0.55:
		# puxa de sola: a planta por cima da bola
		return {"pos": Vector3(c.x, c.y + R + 0.065, c.z - 0.13), "dedos": Vector3(sg * 0.10, -0.12, 1.0), "w": peso, "toque": true}
	# de lado é a parte de dentro ou de fora; para a frente, o peito do pé
	var ponta := l.rotated(Vector3.UP, sg * lerpf(0.10, 1.15, smoothstep(0.25, 0.85, absf(l.x))) * (1.0 if l.x * sg < 0.0 else -0.55))
	ponta.y = -0.16
	var p := c - l * (R + 0.055) - ponta.normalized() * 0.13
	return {"pos": Vector3(p.x, c.y + 0.035, p.z), "dedos": ponta, "w": peso, "toque": true}
