class_name PeNaBola
## Passe e chute do futebol com movimento gravado (assets/animacoes/lances_futebol.*). O atleta entra no gesto já correndo, a
## passada se ajusta para o pé chegar na bola e a bola segue rolando até o ponto do contato: ninguém a teleporta para o pé.

const PASSES := ["passe_a", "passe_b", "passe_c"]
const BallStyle := preload("res://scripts/sports/ball_style.gd")
const TOQUES := ["toque_a", "toque_b"]
const CHUTES := ["chute_a", "passe_c", "chute_a", "passe_a"]      # as três gravações em que o pé passa mais rápido (13 a 15 m/s)


## Começa o gesto de m para mandar a bola em direção a `to` e devolve o que a partida precisa saber até o contato.
## parada: cobrança com corrida. A bola parte de bp e chega a "bola" em "duration" segundos.
static func comeca(s: TeamSport, m: Mover, to: Vector3, tipo: String, parada := false) -> Dictionary:
	var chute := tipo == "chute"
	var sp := m.v.length()
	var perto := Vector2(to.x - m.p.x, to.z - m.p.z).length() < 9.0
	var nome: String
	if chute:
		nome = CHUTES[s.rng.randi() % CHUTES.size()]
	elif sp < 2.2 and perto and not parada:
		nome = TOQUES[s.rng.randi() % TOQUES.size()]
	else:
		nome = PASSES[s.rng.randi() % PASSES.size()]
	var esq := BallStyle.left(m) if parada else canhota(m, s.bp, to)
	var toca := Lance.instante(nome, "toca")
	# quanto dura até o contato e quanto da captura cabe nisso: o apoio, a perna que arma e a batida
	var em := 0.30 if chute else 0.21
	var antes := 0.37 if chute else 0.27
	if parada:
		em = 0.80
		antes = minf(toca, 0.90)
	elif s._pressure(m) > 0.75:
		em *= 0.85
	var hip := m.a.hip_h
	var R := float(s.C["R"])
	var o := {"de": toca - antes, "em": em, "mirror": esq, "mira": to, "ate": toca + (0.62 if chute else (0.34 if sp > 2.0 else 0.46)), "ritmo2": 1.05}
	var alvo := Vector3(to.x, 0, to.z)
	var L := Lance.novo(nome, m.p, m.yaw, m.v, hip, o)
	# onde o pé bateria se ninguém corrigisse a passada, e onde a bola vai estar
	var fim := L._p0 + L._caminho(toca) - L._caminho(L.de) + L._v0 * 0.13 * (1.0 - exp(-em / 0.13))
	var pe := fim + Basis(Vector3.UP, L.giro(toca)) * L.bola(toca)
	var carry: Vector3 = m.data.get("leva", {}).get("v", m.data.get("carry_v", m.v))
	var rola := Vector3.ZERO if parada else carry.slide(Vector3.UP).limit_length(sp + 2.8)
	var bola := Vector3(s.bp.x, 0, s.bp.z) + rola * em * 0.85
	var falta := Vector3(bola.x - pe.x, 0, bola.z - pe.z)
	if not parada:
		bola = pe + falta.limit_length(0.42 + 0.05 * sp)
	for k in 2:
		var corpo := bola - Basis(Vector3.UP, L.giro(toca)) * L.bola(toca)
		o["para"] = Vector3(corpo.x, 0, corpo.z)
		L = Lance.novo(nome, m.p, m.yaw, m.v, hip, o)
	# a frente do corpo muda um pouco com o lugar do apoio: a bola fica exatamente onde o pé vai passar
	var c: Vector3 = o["para"] + Basis(Vector3.UP, L.giro(toca)) * L.bola(toca)
	if not parada:
		bola = c
	m.gesto(nome, o)
	m.data.erase("batida")
	m.data["toque"] = 0.0
	m.data["pe_toque"] = "pe_e" if esq else "pe_d"
	m.face = alvo
	return {"t": em, "duration": em, "tipo": tipo, "left": esq, "start": s.bp, "vb": rola, "bola": Vector3(bola.x, R, bola.z), "lance": nome,
		"rumo": ((alvo - bola) * Vector3(1, 0, 1)).normalized()}


## Nos últimos centésimos a perna gravada é levada ao ponto exato da bola: tornozelo atrás dela na altura do meio do pé, aberto
## no passe e mais fechado no chute. Depois da batida o pé segue por ele e devolve a perna à gravação.
## O último quadro antes de a bola sair mostra sempre o contato, qualquer que seja a sobra de tempo.
static func acerta(s: TeamSport, m: Mover, pend: Dictionary, dt: float) -> void:
	var falta := maxf(float(pend["t"]) - dt, 0.0)
	if falta > 0.075:
		return
	var esq: bool = pend["left"]
	var chute: bool = pend["tipo"] == "chute"
	var rumo: Vector3 = pend["rumo"]
	if rumo.length_squared() < 0.5:
		return
	var sg := 1.0 if esq else -1.0
	var ponta := rumo.rotated(Vector3.UP, sg * deg_to_rad(58.0 if chute else 68.0))
	var bola: Vector3 = pend["bola"]
	var c := bola - rumo * (float(s.C["R"]) + 0.050) - ponta * 0.094
	c.y = 0.125
	var g := {"pe": "pe_e" if esq else "pe_d", "c": c, "rumo": rumo, "ponta": ponta, "v": 13.0 if chute else 10.5, "sg": sg, "t": 0.0}
	m.data["batida"] = g
	_leva(m, g, -falta, 1.0 - smoothstep(0.012, 0.075, falta))


## Continuação da batida, já sem a bola.
static func segue(m: Mover, dt: float) -> void:
	var g: Dictionary = m.data["batida"]
	g["t"] = float(g["t"]) + dt
	var t := float(g["t"])
	if t > 0.09 or not m.busy():
		m.data.erase("batida")
		return
	_leva(m, g, t, 1.0 - smoothstep(0.0, 0.09, t))


static func _leva(m: Mover, g: Dictionary, t: float, w: float) -> void:
	if w <= 0.001:
		return
	var inv := Basis(Vector3.UP, -m.yaw)
	var p: Vector3 = g["c"] + (g["rumo"] as Vector3) * float(g["v"]) * t * (1.0 if t < 0.0 else 0.85)
	p.y += -t * 4.2 if t < 0.0 else t * 0.8
	var sg := float(g["sg"])
	var ponta := inv * (g["ponta"] as Vector3)
	ponta.y = -0.10
	var q := inv * (p - m.p)
	q.y = p.y - m.y
	m.a.ik[g["pe"]] = {"pos": q, "polo": Vector3(sg * 0.35, 0.14, 1.0), "dedos": ponta, "bounded": true, "w": w}


## Pé que bate: o bom, a não ser que a bola esteja bem do outro lado e o alvo também.
static func canhota(m: Mover, bola: Vector3, to: Vector3) -> bool:
	var bom := BallStyle.left(m)
	var inv := Basis(Vector3.UP, -m.yaw)
	var lado := (inv * (bola - m.p)).x + 0.02 * clampf((inv * (to - m.p)).x, -6.0, 6.0)
	if absf(lado) < 0.17:
		return bom
	return lado > 0.0


## Bola entre o começo do gesto e o contato: segue rolando e chega ao ponto da batida quase parada em relação ao pé de apoio.
static func rola(pend: Dictionary) -> Vector3:
	var d := float(pend["duration"])
	var u := clampf(1.0 - float(pend["t"]) / d, 0.0, 1.0)
	var a: Vector3 = pend["start"]
	var b: Vector3 = pend["bola"]
	var va: Vector3 = pend["vb"] * d
	var vb := (b - a) * 0.55
	var u2 := u * u
	var u3 := u2 * u
	var q := a * (2.0 * u3 - 3.0 * u2 + 1.0) + va * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + vb * (u3 - u2)
	q.y = lerpf(a.y, b.y, smoothstep(0.0, 0.8, u))
	return q


# ------------------------------------------------------------------ condução

const ANTES := 0.07        # a perna começa a procurar a bola este tempo antes do toque

## O pé que está passando para a frente e alcança a bola em instantes: devolve ["pe_e" ou "pe_d", segundos até lá], ou vazio. O
## toque nasce da passada: ninguém para a corrida para empurrar a bola nem a empurra com o pé de apoio.
static func passa(m: Mover, gap: float, foge: float, R: float, dt: float) -> Array:
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var antes: Vector2 = m.data.get("pes0", Vector2(INF, INF))
	var agora := Vector2.ZERO
	var y := Vector2.ZERO
	for k in 2:
		var q := m.a.bone_pos(Athlete.Bn.DEDOS_PE_E if k == 0 else Athlete.Bn.DEDOS_PE_D) - m.p
		agora[k] = q.dot(f)
		y[k] = q.y
	# de longe a pose é refeita só de tempos em tempos: a velocidade do pé vale entre duas poses diferentes
	var passou := float(m.data.get("pes_t", 0.0)) + dt
	if antes.is_equal_approx(agora):
		m.data["pes_t"] = passou
		return []
	m.data["pes0"] = agora
	m.data["pes_t"] = 0.0
	if antes.x == INF or passou > 0.2:
		return []
	for k in 2:
		var v := (agora[k] - antes[k]) / passou
		if v < 0.6 or v > 25.0 or y[k] > 0.36:
			continue
		var falta := (gap - agora[k] - R - 0.05) / maxf(v - foge, 0.5)
		# longe demais a perna chegaria esticada e com o pé alto: espera a passada seguinte
		if falta < ANTES and gap + foge * maxf(falta, 0.0) < 0.80 * m.a.hip_h:
			return ["pe_e" if k == 0 else "pe_d", maxf(falta, 0.0)]
	return []


## Quanto dura até o próximo toque: miúdo sob marcação e nas viradas, comprido em campo aberto.
static func passada(s: TeamSport, m: Mover, sp: float) -> float:
	var f := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var vira := 1.0 - maxf(0.0, f.dot(m.v.normalized()))
	var perto := s._pressure(m)
	var livre := smoothstep(4.2, 7.0, sp) * (1.0 - perto) * (1.0 - clampf(vira * 3.0, 0.0, 1.0))
	return lerpf(lerpf(0.34, 0.49, smoothstep(2.0, 7.6, sp)) * (1.0 - 0.21 * vira - 0.16 * perto), 0.98, livre)


# ------------------------------------------------------------------ domínio

## Quem espera o passe estica a perna e oferece a parte de dentro do pé no caminho da bola; no contato o pé recua com ela.
## O peso entra e sai aos poucos: bola desviada no caminho não derruba a perna de um quadro para o outro.
static func recebe(s: TeamSport, m: Mover, dt: float) -> void:
	if not _estica(s, m, dt):
		solta(m, dt)


## Recolhe a perna de quem deixou de esperar a bola.
static func solta(m: Mover, dt: float) -> void:
	if not m.data.has("recebe"):
		return
	var g: Dictionary = m.data["recebe"]
	g["w"] = float(g["w"]) - dt * 7.0
	if float(g["w"]) <= 0.0 or m.busy() or m.air():
		m.data.erase("recebe")
		return
	_poe(m, g)


static func _poe(m: Mover, g: Dictionary) -> void:
	var sg := 1.0 if g["pe"] == "pe_e" else -1.0
	m.a.ik[g["pe"]] = {"pos": g["alvo"], "polo": Vector3(sg * 0.6, 0.14, 1.0), "dedos": Vector3(sg * 0.86, -0.02, 0.5), "bounded": true, "w": smoothstep(0.0, 1.0, float(g["w"])) * 0.92}


static func _estica(s: TeamSport, m: Mover, dt: float) -> bool:
	if m.busy() or m.air() or s.bp.y > 0.62:
		return false
	var R := float(s.C["R"])
	var rel := (s.bp - m.p) * Vector3(1, 0, 1)
	var q := rel
	var d := Vector3.ZERO
	var w := 0.0
	if s.own == m:
		if not m.data.has("recebe") or s.own_t > 0.26:
			return false
		w = 1.0 - smoothstep(0.06, 0.26, s.own_t)
		d = m.data["recebe"]["d"]
	else:
		var vr := (s.bv - m.v) * Vector3(1, 0, 1)
		var sv := vr.length()
		if sv < 1.5 or rel.dot(vr) >= 0.0:
			return false
		d = vr / sv
		var falta := maxf(0.0, rel.length() - 0.66) / sv
		if falta > 0.36:
			return false
		q = rel + vr * falta
		w = 1.0 - smoothstep(0.04, 0.36, falta)
	var inv := Basis(Vector3.UP, -m.yaw)
	var l := inv * q
	var pe: String
	if m.data.has("recebe"):
		pe = m.data["recebe"]["pe"]
	else:
		pe = BallStyle.receiving_foot(m, m.p + q)
	var antes := float(m.data["recebe"]["w"]) if m.data.has("recebe") else 0.0
	var sg := 1.0 if pe == "pe_e" else -1.0
	var ld := inv * d
	var alvo := l + ld * (R + 0.055)
	alvo.x = sg * clampf(sg * alvo.x, 0.02, 0.62)
	alvo.z = clampf(alvo.z, -0.15, 0.62)
	alvo.y = clampf(s.bp.y + 0.03, 0.13, 0.44)
	var g := {"pe": pe, "d": d, "alvo": alvo, "w": move_toward(antes, w, dt * 9.0)}
	m.data["recebe"] = g
	_poe(m, g)
	return true
