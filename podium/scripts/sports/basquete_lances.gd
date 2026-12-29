class_name BasqueteLances
## Lances que decidem jogo de basquete: ponte aérea, flutuante, passo europeu, arremesso recuando, marcador que fica no
## chão, mão quente e pedido de tempo. As contas de voo, toco e aro continuam sendo as da partida.

const QUENTE := 3                  # cestas seguidas do mesmo atleta
const CORRIDA := 7                 # pontos seguidos que levam o outro técnico a parar o jogo


# ------------------------------------------------------------------ ponte aérea

## r pode receber no alto, em cima do aro, um passe de m?
static func pode_ponte(b: Basket, m: Mover, r: Mover, rigor := true) -> bool:
	if b.half and b.clear_need or r.busy() or r.air() or float(r.data["stun"]) > 0.0 or r.data.has("fora"):
		return false
	var s := int(m.data["s"])
	var g := b.goal_of(s)
	var d := r.dist(g)
	if d < 1.0 or d > 5.4 or m.dist(r.p) < 2.4 or m.dist(r.p) > 11.5:
		return false
	var indo := r.v.dot((g - r.p).slide(Vector3.UP).normalized())
	if d > 2.6 and indo < (2.0 if rigor else 0.8):
		return false
	if b.standing_reach(r) + 0.74 * float(r.a.fitness().power) < b.RIM + 0.06:
		return false
	if not rigor:
		return true
	# protetor de aro plantado debaixo da cesta mata a jogada
	for o: Mover in b.M[1 - s]:
		if o.dist(g) < 1.5 and o.dist(g) < d and float(o.data["stun"]) <= 0.0:
			return false
	return b.action_skill(m, "visao") > 0.45


static func ponte(b: Basket, m: Mover, r: Mover) -> void:
	b._release(m, r.p, "passe", func() -> void: _solta_ponte(b, m, r))
	var marco := Lance.instante("passe_alto", "solta")
	b.pend["t"] = 0.24
	b._gesto(m, "passe_alto", "passe", {"em": 0.24, "de": maxf(0.0, marco - 0.36), "ate": marco + 0.36, "mira": r.p, "tronco": m.v.length() > 1.6, "ritmo2": 1.2, "mirror": false})


static func _solta_ponte(b: Basket, m: Mover, r: Mover) -> void:
	var s := int(m.data["s"])
	var g := b.goal_of(s)
	var dir := ((g - r.p) * Vector3(1, 0, 1)).normalized()
	var stop := g - dir * 0.52
	var de := Lance.entrada("bandeja", r.dist(stop) + 0.25, r.a.hip_h, 0.34, 0.74)
	var tt := (Lance.instante("bandeja", "solta") - de) / 1.18
	var alvo := g - dir * 0.36 + Vector3.UP * (b.RIM + 0.34)
	var T := maxf(maxf(tt, 0.52), b.bp.distance_to(alvo) / 11.5)
	b.bv = b._launch_v(b.bp, alvo, T - 0.12)
	b._let_go(m)
	b.rcv = r
	b.receive_at = alvo
	b.lock = T
	b.ar = {"r": r, "de": m, "t": 0.0, "T": T, "tt": tt, "s": s, "stop": stop}
	b._stat("passes", s)
	Sfx.play("vento_passa", 0.5)
	b.note("ponte aérea %d: voo de %.2f s" % [s, T])


static func passo_ponte(b: Basket, dt: float) -> void:
	var q: Dictionary = b.ar
	var r: Mover = q["r"]
	if b.st != "jogo" or b.own != null or not is_instance_valid(r.a):
		_desfaz(b)
		return
	q["t"] = float(q["t"]) + dt
	var t := float(q["t"])
	var T := float(q["T"])
	var s := int(q["s"])
	# defensor que alcança a linha do passe corta a jogada
	for o: Mover in b.M[1 - s]:
		if float(o.data["stun"]) <= 0.0 and o.dist(b.bp) < 0.50 and b.bp.y < b.standing_reach(o) + o.y + 0.04 and t > 0.10:
			_desfaz(b)
			return
	if not q.has("subiu"):
		r.go(q["stop"], float(b.C["sprint"]))
		if t >= T - float(q["tt"]) - 0.001:
			q["subiu"] = true
			b._sobe(r, _forte(b, r), b.rng.randf() < 0.4, maxf(T - t, 0.30))
	elif t >= T - 0.13:
		var forte := _forte(b, r)
		var crava: Dictionary = r.data.get("crava", {})
		var L := r.lance
		b.ar = {}
		if L == null or r.dist(b.bp) > 1.3:
			return
		b.gain(r)
		r.data["gather"] = "bandeja" if not forte else ("cravada" if crava.get("uma", false) else "dupla")
		r.data["receive"] = (b.bp - r.p).limit_length(3.6)
		b.lay = true
		b._stat("pontes", s)
		b.pend = {"m": r, "t": 0.13, "f": func() -> void:
			if r.lance != null:
				if forte:
					r.data["aro"] = 0.42
				r.lance.ritmo2 = 0.22 if forte else 0.7
			b._launch(r, 0.96 - 0.14 * b._pressure(r), 0.10 if forte else 0.42, forte)
			b.shot["ponte"] = true}


## Termina com enterrada ou, sem impulso para isso, com um toque para dentro.
static func _forte(b: Basket, r: Mover) -> bool:
	return str(b.ev["sexo"]) == "m" or b.skill(r) > 0.85


static func _desfaz(b: Basket) -> void:
	var r: Mover = b.ar["r"]
	b.ar = {}
	b.lock = minf(b.lock, 0.05)
	r.data.erase("crava")


# ------------------------------------------------------------------ na infiltração

## Quem fecha o caminho da cesta: o defensor entre m e o aro, a até 2,4 m.
static func ajuda(b: Basket, m: Mover) -> Mover:
	var s := int(m.data["s"])
	var g := b.goal_of(s)
	var dir := ((g - m.p) * Vector3(1, 0, 1)).normalized()
	var melhor: Mover = null
	var bd := 2.4
	for o: Mover in b.M[1 - s]:
		var v := (o.p - m.p) * Vector3(1, 0, 1)
		var d := v.length()
		if d < bd and d > 0.05 and v.dot(dir) / d > 0.55 and o.dist(g) < m.dist(g) + 0.2 and float(o.data["stun"]) <= 0.0:
			bd = d
			melhor = o
	return melhor


## Passo europeu: a segunda passada cai do outro lado do defensor. Devolve o desvio do ponto de salto.
static func europeu(b: Basket, m: Mover, dir: Vector3) -> Vector3:
	var o := ajuda(b, m)
	if o == null or m.v.length() < 2.4:
		return Vector3.ZERO
	var lado := dir.cross(Vector3.UP)
	var x := (o.p - m.p).dot(lado)
	var para := -signf(x) if absf(x) > 0.08 else (1.0 if m.p.x * lado.x < 0.0 else -1.0)
	if m == b.ctl and not Ctl.bot_on:
		var d := b._wdir()
		if absf(d.dot(lado)) < 0.35:
			return Vector3.ZERO
		para = signf(d.dot(lado))
	elif b.rng.randf() > 0.15 + 0.55 * b.action_skill(m, "infiltracao"):
		return Vector3.ZERO
	b._stat("europeus", int(m.data["s"]))
	if m == b.ctl:
		b.hud.pop("PASSO EUROPEU", Hud.TEAL)
	return lado * para * 0.62


## Flutuante: a bola sai alta e cedo, antes de o pivô chegar no toco.
static func flutuante(b: Basket, m: Mover) -> void:
	var s := int(m.data["s"])
	var g := b.goal_of(s)
	m.face = g
	var marco := Lance.instante("suspensao", "solta")
	var dir := ((g - m.p) * Vector3(1, 0, 1)).normalized()
	b._gesto(m, "suspensao", "suspensao", {"em": 0.40, "de": maxf(0.0, marco - 0.46), "mira": g, "salto": 1.0 * float(m.a.fitness().power), "livre": 0.9, "para": m.p + dir * minf(0.75, m.dist(g) - 1.3)})
	b._stat("flutuantes", s)
	if m == b.ctl:
		b.hud.pop("FLUTUANTE", Hud.TEAL)
	b._contest(m)
	b.pend = {"m": m, "t": 0.40, "f": func() -> void:
		var standard := b._time_for(m.dist(g))
		var flight := standard + 0.26
		b._launch(m, floater_accuracy(b, m), flight, false, 0.0, flight / standard)}


## A infiltração prepara a subida, o toque do arremesso controla o arco.
## Na soltura, o marcador que fecha a passada pesa como no arremesso
## comum. O que vem por trás incomoda menos. Vale só a maior pressão.
static func floater_accuracy(b: Basket, m: Mover) -> float:
	var g := b.goal_of(int(m.data["s"]))
	var touch := 0.5 * (b.action_skill(m, "infiltracao") + b.action_skill(m, "arremesso"))
	var pressure := 0.07 * b._pressure(m)
	var defender := ajuda(b, m)
	if defender != null:
		pressure = maxf(pressure, 0.18 * (1.0 - smoothstep(0.8, 2.4, defender.dist(m.p))))
		# Mesma penalidade de contestação do arremesso de arco alto.
		if b._contested(m):
			pressure += 0.035
	var p := 0.50 + 0.26 * touch - pressure - 0.05 * absf(m.dist(g) - 3.0) + embalo(m)
	return clampf(p, 0.08, 0.86)


## Quer o flutuante? No comando, {y} segurado; o robô escolhe quando o garrafão está fechado.
static func quer_flutuante(b: Basket, m: Mover) -> bool:
	var d := m.dist(b.goal_of(int(m.data["s"])))
	if d < 1.9 or d > 4.6:
		return false
	if m == b.ctl and not Ctl.bot_on:
		return Ctl.held("y")
	return ajuda(b, m) != null and b.rng.randf() < 0.20 + 0.45 * b.action_skill(m, "infiltracao")


## Recuo do arremesso: puxando a alavanca para longe da cesta, o corpo sai do marcador enquanto sobe.
static func recuo(b: Basket, m: Mover) -> Vector3:
	var g := b.goal_of(int(m.data["s"]))
	var fora := ((m.p - g) * Vector3(1, 0, 1)).normalized()
	var d := m.dist(g)
	if d < 2.4 or d > 7.6 or b._pressure(m) < 0.30:
		return Vector3.ZERO
	if m == b.ctl and not Ctl.bot_on:
		if b._wdir().dot(fora) < 0.55:
			return Vector3.ZERO
	elif b.rng.randf() > 0.45 * b.action_skill(m, "arremesso"):
		return Vector3.ZERO
	b._stat("recuos", int(m.data["s"]))
	if m == b.ctl:
		b.hud.pop("RECUANDO", Hud.TEAL)
	return b._keep_out(m, m.p + fora * 0.85) - m.p


## Troca de direção com o marcador lançado para o lado errado: ele perde o apoio, e às vezes cai.
static func quebra(b: Basket, m: Mover, para: Vector3) -> void:
	var s := int(m.data["s"])
	for o: Mover in b.M[1 - s]:
		var v := (o.p - m.p) * Vector3(1, 0, 1)
		var d := v.length()
		if d > 1.9 or d < 0.2 or o.air() or float(o.data["stun"]) > 0.0 or o.busy():
			continue
		var lado := (para - v / d * para.dot(v / d)).normalized()
		var errado := -o.v.dot(lado)
		if errado < 1.3:
			continue
		var p := (0.10 + 0.17 * (errado - 1.3)) * (0.55 + 0.75 * b.action_skill(m, "conducao")) * (1.25 - 0.65 * b.action_skill(o, "defesa"))
		if o == b.ctl and not Ctl.bot_on:
			p *= b.byd(0.35, 0.6, 0.85)
		if b.rng.randf() > clampf(p, 0.0, 0.55):
			continue
		var cai := b.rng.randf() < 0.34
		o.data["stun"] = 1.55 if cai else 0.75
		if cai:
			o.body_fall(o.v * 0.55 - lado * 0.6, 1.55)
			b.hud.pop("QUEBROU O TORNOZELO!", Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.15)
			b.hype = 1.0
			b.crowd_reaction(o.p, 0.95)
			Sfx.em("respira", o.p, 0.5, 0.8)
		else:
			o.contact(-lado * 1.5, 0.35, 0.45)
			if m == b.ctl:
				b.hud.pop("DESEQUILIBROU", Hud.TEAL)
			b.hype = maxf(b.hype, 0.7)
		b._stat("quebras", s)
		return


# ------------------------------------------------------------------ embalo

static func embalo(m: Mover) -> float:
	return 0.02 * clampi(int(m.data.get("serie", 0)) - 1, 0, 4)


static func acertou(b: Basket, m: Mover, s: int, n: int) -> void:
	if b.corrida[0] != s:
		b.corrida = [s, 0]
	b.corrida[1] = int(b.corrida[1]) + n
	if m == null or int(m.data["s"]) != s:
		return
	var k := int(m.data.get("serie", 0)) + 1
	m.data["serie"] = k
	if k == QUENTE or k == QUENTE + 2:
		b._stat("quentes", s)
		b.after(0.9, func() -> void: b.hud.pop("MÃO QUENTE · %s" % str(m.a.info.get("sobrenome", "")), Hud.GOLD if s == 0 else Hud.CORAL, Vector2(b.hud.W * 0.5, b.hud.H * 0.24), 1.05))
		m.a.feel("euforia", 0.8, 2.0)


static func errou(m: Mover) -> void:
	if m != null:
		m.data["serie"] = 0


# ------------------------------------------------------------------ pedido de tempo

## Com a bola parada, {y} pede tempo. O rival pede quando toma uma sequência.
static func quer_tempo(b: Basket) -> int:
	if b.half or b.st != "parada" or b.golden or b.T_all - b.tm < 3.0:
		return -1
	if b.tempos[0] > 0 and not Ctl.bot_on and Ctl.hit("y"):
		return 0
	if b.st_t < 0.15 or b.st_t > 0.9:
		return -1
	if b.tempos[1] > 0 and int(b.corrida[0]) == 0 and int(b.corrida[1]) >= CORRIDA:
		return 1
	if Ctl.bot_on and b.tempos[0] > 0 and int(b.corrida[0]) == 1 and int(b.corrida[1]) >= CORRIDA:
		return 0
	return -1


static func tempo(b: Basket, s: int) -> void:
	b.tempos[s] = int(b.tempos[s]) - 1
	b.st = "tempo"
	b.st_t = 0.0
	b.tempo_de = s
	b.jogada = ""
	Sfx.play("apito", 0.6)
	b._ref_sign("cruz", 1.4)
	b.hud.say("PEDIDO DE TEMPO", str((b.P() if s == 0 else b.foe_p()).get("time", (b.P() if s == 0 else b.foe_p())["pais"])), Hud.GOLD if s == 0 else Hud.CORAL, 1.6)
	b.note("tempo %d depois de %d a 0" % [s, int(b.corrida[1])])
	for q in 2:
		for i in b.M[q].size():
			var m: Mover = b.M[q][i]
			m.release()
			m.slide = false
			m.stance = "base"
			m.data["serie"] = 0 if q != s else int(m.data.get("serie", 0))
			var a: float = TAU * i / (b.M[q] as Array).size() + 0.5
			m.go(Vector3(-b.HW + 1.5, 0, (-1.0 if q == 0 else 1.0) * 6.2) + Vector3(cos(a), 0, sin(a)) * 0.98, 4.4)


static func passo_tempo(b: Basket) -> void:
	for q in 2:
		var c := Vector3(-b.HW + 1.5, 0, (-1.0 if q == 0 else 1.0) * 6.2)
		for m: Mover in b.M[q]:
			m.face = c
	if b.st_t > 0.4 and b.jogada == "" and not Ctl.bot_on:
		if Ctl.dir.length() > 0.6:
			b.jogada = b._pick_dir(Ctl.dir)
			b.hud.pop(b.PLAYS[b.jogada], Hud.TEAL, Vector2(b.hud.W * 0.5, b.hud.H * 0.30), 1.2)
	if b.st_t < 6.0 and not (b.st_t > 1.3 and Ctl.hit("a")):
		return
	b.stam = 1.0
	b.corrida = [-1, 0]
	b.st = "parada"
	b.st_t = 0.0
	var k: Dictionary = b.kick
	var dono := int(k["s"])
	b._restart(dono, k["pos"], str(k["tipo"]))
	if dono == b.tempo_de and (b.jogada != "" or dono == 1):
		b.jogada_t = [dono, b.jogada if b.jogada != "" else ["pick", "corte", "tres"][b.rng.randi() % 3]]
