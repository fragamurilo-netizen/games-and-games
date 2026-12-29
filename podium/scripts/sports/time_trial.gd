extends "res://scripts/sports/velodromo.gd"
## Contrarrelógio individual de estrada. Cada um larga sozinho da rampa, a intervalos iguais, e vale o tempo.
## Regras da UCI (parte 2): é proibido andar na roda de quem foi alcançado (2 m ao lado; depois de 1 km, 25 m atrás); quem se
## abriga recebe punição em segundos. O corpo, o vento de cada setor e as curvas são os mesmos para todos: muda a cabeça.
const LARG := 3.6                  # meia largura útil da rua
const G := 9.81
const TT := 13.5                   # cada metro e cada segundo daqui valem por 13,5 da prova
const INTERVALO := 6.7             # noventa segundos no relógio da prova
const RAMPA := 9.0
const PARC := [0.27, 0.53, 0.78]

var rota: Curve3D
var L := 2300.0
var kurva := PackedFloat32Array()  # curvatura a cada metro (+ direita)
var rampa := PackedFloat32Array()
var alt := PackedFloat32Array()
var rumo: Array = []               # direção a cada metro
var extensor := true               # bicicleta de contrarrelógio
var valem := TT                    # quanto cada segundo daqui vale na prova
var curvas: Array = []             # [{a, b, k, sg}] trechos em curva
var larga: Array = []              # ordem de largada
var chegou := 0
var rel := 0.0
var parc: Array = [[], [], [], []] # tempos de cada um em cada ponto e na chegada
var aviso_t := -9.0
var pot := 330.0                   # potência que o jogador pede
var fim_eu := -1.0
var aero_txt := 0.0
var mostra := 0.0                  # quanto tempo a parcial fica na tela
var mostra_k := -1
var _ult_curva := -1


func _setup() -> void:
	fem = ev["sexo"] == "f"
	intro_len = 6.0
	hype_base = 0.25
	rota = _estrada([Vector2(-30, 0), Vector2(455, 0), Vector2(455, -410), Vector2(32, -418), Vector2(32, -700), Vector2(400, -700), Vector2(520, -600), Vector2(1000, -600)],
		[0.0, 31.0, 25.0, 23.0, 33.0, 60.0, 60.0, 0.0],
		[Vector2(0, 0), Vector2(300, 2), Vector2(520, 6), Vector2(800, 17), Vector2(930, 19), Vector2(1250, 7), Vector2(1500, 4), Vector2(1780, 3), Vector2(1960, 11), Vector2(2080, 10), Vector2(2320, 1), Vector2(2700, 0)])
	var total := rota.get_baked_length()
	L = total - 30.0 - 60.0
	_mede()
	if not OS.has_environment("SEM_CENA"):
		Stage.sky(self, "dia", 60.0)
		Stage.ground(self, "mato", Vector2(3400, 2400), Vector3(500, -1.0, -300))
		var h := Node3D.new()
		add_child(h)
		h.position = Vector3(500, -2, -300)
		Stage.hills(h, 900.0, 130.0, Color("#6f8f66"), 5)
		Venues.road(self, rota, {"w": 9.0, "publico": L - 330.0, "publico_antes": 0.16, "sd": 11})
		Venues.arch(self, _xf(L, 0), "CHEGADA", 11.0, Hud.CORAL)
		for k in PARC.size():
			Venues.arch(self, _xf(L * float(PARC[k]), 0), "PARCIAL %d" % (k + 1), 11.0, Hud.TEAL)
		_monta_rampa()
		_barreiras()
	for i in people.size():
		var cor := Person.col(people[i]["pais"], 0)
		var r := ciclista(ath[i], cor, cor if i % 2 else Color.WHITE, true, "estrada")
		var c: Ciclo = r["c"]
		var mt := _meio(0.55 * dom(i, "contrarrelogio") + 0.45 * dom(i, "resistencia"))
		c.corpo("perseguidor", fem, mt, mt, mt)
		c.m = 63.0 if fem else 80.0
		c.cp = (282.0 if fem else 398.0) * (1.0 + 0.10 * (mt - 0.70))
		c.cp *= 1.0 - 0.006 * athlete_plan(i)
		c.w1 = (15500.0 if fem else 22000.0) * (1.0 + 0.12 * athlete_plan(i))
		c.w = c.w1
		c.pmax = 760.0 if fem else 1080.0
		c.crr = 0.0036
		c.escala = 4.6
		c.s = -0.4
		c.x = 0.0
		r["i"] = i
		r["cda"] = (0.198 if fem else 0.216) * (1.0 - 0.030 * (_meio(dom(i, "postura")) - 0.70))
		r["t"] = -1.0             # tempo de prova, desde a largada dele
		r["fim"] = -1.0
		r["base"] = 0.0           # 1 = mãos fora do extensor
		r["cai"] = 0.0
		r["roda_t"] = 0.0
		r["pune"] = 0.0
		r["ax"] = 0.0
		r["aero"] = 1.0
		_plano(r)
	# os mais fortes largam por último; o jogador, no meio do caminho para eles
	larga = range(people.size())
	larga.sort_custom(func(a: int, b: int) -> bool: return power(a) < power(b))
	for k in larga.size():
		gr[larga[k]]["hora"] = 3.4 + k * INTERVALO
	var meu := float(gr[me]["hora"])
	# a prova começa pouco antes da sua vez: quem largou antes já está na rua
	rel = meu - 4.4
	for r: Dictionary in gr:
		_onde(r, 0.0)


## O corpo de todos é parecido: quem dosa melhor e freia menos ganha.
static func _meio(x: float) -> float:
	return 0.70 + (x - 0.70) * 0.6


## Ruas retas ligadas por curvas de raio certo, com a altura dada ao longo do caminho.
static func _estrada(pts: Array, raios: Array, altos: Array) -> Curve3D:
	var l: Array = []                                    # [ponto, direção]
	for i in pts.size():
		var p: Vector2 = pts[i]
		if float(raios[i]) <= 0.0:
			l.append([p, ((pts[i + 1] - p) if i == 0 else (p - pts[i - 1])).normalized()])
			continue
		var d0: Vector2 = (p - pts[i - 1]).normalized()
		var d1: Vector2 = (pts[i + 1] - p).normalized()
		var ang := d0.angle_to(d1)
		var rr := float(raios[i])
		var corte := rr * tan(absf(ang) * 0.5)
		var ini := p - d0 * corte
		var n := maxi(3, int(rr * absf(ang) / 7.0))
		for k in n + 1:
			var a := ang * k / n
			var dir := d0.rotated(a)
			var centro := ini + d0.rotated(PI * 0.5 * signf(ang)) * rr
			l.append([centro - dir.rotated(PI * 0.5 * signf(ang)) * rr, dir])
	# pontos no meio das retas para a rua subir e descer com suavidade
	var cheio: Array = []
	for i in l.size():
		if i > 0:
			var d := (l[i][0] as Vector2).distance_to(l[i - 1][0])
			for k in range(1, int(d / 45.0) + 1):
				var u := k / (d / 45.0 + 1.0)
				if u < 0.97:
					cheio.append([(l[i - 1][0] as Vector2).lerp(l[i][0], u), ((l[i][0] as Vector2) - l[i - 1][0]).normalized()])
		cheio.append(l[i])
	var c := Curve3D.new()
	c.bake_interval = 1.0
	var s := -30.0
	for i in cheio.size():
		var antes := 0.0 if i == 0 else (cheio[i][0] as Vector2).distance_to(cheio[i - 1][0])
		var depois := 0.0 if i == cheio.size() - 1 else (cheio[i][0] as Vector2).distance_to(cheio[i + 1][0])
		s += antes
		var y := _alto(altos, s)
		var dy := (_alto(altos, s + 4.0) - _alto(altos, s - 4.0)) / 8.0
		var t := Vector3(cheio[i][1].x, dy, cheio[i][1].y)
		c.add_point(Vector3(cheio[i][0].x, y, cheio[i][0].y), -t * antes / 3.0, t * depois / 3.0)
	return c


static func _alto(altos: Array, s: float) -> float:
	for k in range(1, altos.size()):
		if s <= altos[k].x:
			return lerpf(altos[k - 1].y, altos[k].y, smoothstep(altos[k - 1].x, altos[k].x, s))
	return altos[altos.size() - 1].y


## Percurso medido metro a metro: curva, rampa, altura e rumo.
func _mede() -> void:
	var n := int(L) + 60
	for k in n:
		var a := Venues.road_xf(rota, 30.0 + k - 2.0)
		var b := Venues.road_xf(rota, 30.0 + k + 2.0)
		var fa := a.basis.z
		var fb := b.basis.z
		kurva.append(-Vector3(fa.x, 0, fa.z).signed_angle_to(Vector3(fb.x, 0, fb.z), Vector3.UP) / 4.0)
		rampa.append((b.origin.y - a.origin.y) / 4.0)
		alt.append((a.origin.y + b.origin.y) * 0.5)
		rumo.append(Vector3(fa.x + fb.x, 0, fa.z + fb.z).normalized())
	# suaviza e separa os trechos em curva
	if OS.has_environment("DBGV"):
		after(0.0, func() -> void: print("  L %.0f curvas " % L, curvas.map(func(q: Dictionary) -> String: return "%d-%d R%.0f %s" % [q["a"], q["b"], 1.0 / float(q["k"]), "D" if float(q["sg"]) > 0 else "E"])))
	var s := kurva.duplicate()
	for k in range(4, n - 4):
		var m := 0.0
		for j in range(-4, 5):
			m += s[k + j] / 9.0
		kurva[k] = m
	var a0 := -1
	for k in n:
		var forte := absf(kurva[k]) > 0.008
		if forte and a0 < 0:
			a0 = k
		elif not forte and a0 >= 0:
			var mx := 0.0
			for j in range(a0, k):
				if absf(kurva[j]) > absf(mx):
					mx = kurva[j]
			if k - a0 > 8:
				curvas.append({"a": a0, "b": k, "k": absf(mx), "sg": signf(mx)})
			a0 = -1


func _k(s: float) -> float:
	return kurva[clampi(int(s), 0, kurva.size() - 1)]


func _incl(s: float) -> float:
	return rampa[clampi(int(s), 0, rampa.size() - 1)] if s > RAMPA else 0.0


func _dir(s: float) -> Vector3:
	return rumo[clampi(int(s), 0, rumo.size() - 1)]


## Vento a favor (+) ou contra (-) neste ponto da rua, já no nível do ciclista.
func _vento(s: float, tt := 0.0) -> float:
	return Clima.a_favor(_dir(s), Vector3(s, 2, 0), tt) * 0.62


func _xf(s: float, x: float) -> Transform3D:
	var t := Venues.road_xf(rota, 30.0 + s)
	t.origin -= t.basis.x * x
	if s < RAMPA and extensor:
		t.origin.y += 1.15 * (1.0 - smoothstep(0.6, RAMPA, s))
	return t


func _monta_rampa() -> void:
	var b := Build.new()
	var base := _xf(0.0, 0.0)
	base.origin.y -= 1.15
	b.color(Color("#1f3fa8"), 0.5)
	var n := 12
	for k in n:
		var s0 := RAMPA * k / n
		var s1 := RAMPA * (k + 1) / n
		var y0 := 1.12 * (1.0 - smoothstep(0.6, RAMPA, s0))
		var y1 := 1.12 * (1.0 - smoothstep(0.6, RAMPA, s1))
		b.quad(Vector3(1.1, y0, s0), Vector3(-1.1, y0, s0), Vector3(-1.1, y1, s1), Vector3(1.1, y1, s1))
		b.quad(Vector3(1.1, 0, s0), Vector3(1.1, y0, s0), Vector3(1.1, y1, s1), Vector3(1.1, 0, s1))
		b.quad(Vector3(-1.1, y0, s0), Vector3(-1.1, 0, s0), Vector3(-1.1, 0, s1), Vector3(-1.1, y1, s1))
	b.box(Vector3(0, 0.56, -1.3), Vector3(2.6, 1.12, 2.6))
	b.color(Color("#e9ecf0"), 0.5)
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(sg * 1.45, 1.9, -1.9), Vector3(0.12, 3.8, 0.12))
		b.cyl(Vector3(sg * 1.2, 1.12, -2.5), Vector3(sg * 1.2, 2.1, -2.5), 0.02, 8)
		b.cyl(Vector3(sg * 1.2, 2.1, -2.5), Vector3(sg * 1.2, 2.1, 0.0), 0.02, 8)
		b.cyl(Vector3(sg * 1.2, 1.12, 0.0), Vector3(sg * 1.2, 2.1, 0.0), 0.02, 8)
	b.color(Hud.CORAL, 0.55)
	b.box(Vector3(0, 3.9, -1.9), Vector3(3.6, 0.8, 0.3), Basis.IDENTITY, 0.06)
	var nd := b.node()
	nd.transform = base
	add_child(nd)
	for sg: float in [-1.0, 1.0]:
		Stage.label(nd, "LARGADA", Vector3(0, 3.9, -1.9 + 0.17 * sg), 0.5, Color.WHITE, Vector3(0, 0 if sg > 0 else 180, 0))


## Fardos de espuma por fora das curvas: é ali que se cai.
func _barreiras() -> void:
	var b := Build.new()
	b.color(Color("#e8e4d6"), 0.9).mat("espuma")
	for q: Dictionary in curvas:
		if float(q["k"]) < 0.014:
			continue
		var s := float(q["a"]) + 4.0
		while s < float(q["b"]) + 14.0:
			var t := _xf(s, -float(q["sg"]) * 4.75)
			b.box(t.origin + Vector3(0, 0.42, 0), Vector3(0.55, 0.84, 2.1), Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)), 0.08)
			s += 2.3
	add_child(b.node())


func _play() -> void:
	state = "rampa"
	var r: Dictionary = gr[me]
	# quem já largou anda até onde estaria agora
	for q: Dictionary in gr:
		if float(q["hora"]) < rel:
			var tt := float(q["hora"])
			while tt < rel:
				tt += 1.0 / 30.0
				_anda(q, 1.0 / 30.0, _pensa(q))
	var antes: int = larga.find(me)
	hud.say("CONTRARRELÓGIO", "Você larga em %dº" % (antes + 1) + ("" if antes == 0 else ", noventa segundos depois de %s" % people[larga[antes - 1]]["sobrenome"]), Hud.GOLD, 2.6)
	pot = (r["c"] as Ciclo).cp
	report.begin(self)


func _tick(dt: float) -> void:
	var antes := rel
	rel += dt
	mostra = maxf(0.0, mostra - dt)
	var eu: Dictionary = gr[me]
	var hora := float(eu["hora"])
	if state == "rampa":
		for k in 3:
			var h := hora - 3.0 + k
			if antes < h and rel >= h:
				Sfx.play("bipe")
				hud.pop(str(3 - k), Hud.WHITE)
		if rel >= hora:
			Sfx.play("bipe_fino")
			state = "prova"
			gesto_em(me, "largada", 0.7)
	if state == "acelera":
		# o jogador já chegou: os que faltam correm depressa, com a parcial na tela
		for k in 9:
			rel += dt
			for r: Dictionary in gr:
				if rel >= float(r["hora"]) and float(r["fim"]) < 0.0:
					_anda(r, dt, _pensa(r))
		if chegou >= people.size():
			_fecha()
	for r: Dictionary in gr:
		if rel < float(r["hora"]):
			(r["n"] as Node3D).visible = r == eu or rel > float(r["hora"]) - 3.0
			continue
		var manda := _pensa(r) if r != eu or float(r["fim"]) >= 0.0 else _comando(dt)
		_anda(r, dt, manda)
	for r: Dictionary in gr:
		if (r["n"] as Node3D).visible:
			_onde(r, dt)
	if state == "prova" and float(eu["fim"]) >= 0.0 and rel - fim_eu > 3.2:
		if chegou >= people.size():
			_fecha()
		else:
			state = "acelera"
	_camera()
	var c: Ciclo = eu["c"]
	_ronco(c.v if float(eu["fim"]) < 0.0 else 0.0)
	decisivo = smoothstep(0.75, 1.0, c.s / L)


# ------------------------------------------------------------------ a bicicleta na rua

func _adere(r: Dictionary) -> float:
	# nos extensores o corpo fica alto e à frente: a bicicleta aceita menos inclinação
	return 0.70 * lerpf(1.0, clampf(Clima.pega("asfalto"), 0.5, 1.0), 1.0) * lerpf(0.62, 1.0, float(r["base"])) * G * (0.96 + 0.08 * dom(int(r["i"]), "descida"))


## No contrarrelógio a roda dos outros é proibida: abriga, mas quem insiste é punido.
func _abrigos(r: Dictionary, dt: float, chegada: bool) -> void:
	var c: Ciclo = r["c"]
	var i := int(r["i"])
	c.abrigo = 0.0
	# roda proibida
	var na_roda := false
	for q: Dictionary in gr:
		if q != r and float(q["t"]) >= 0.0 and float(q["fim"]) < 0.0:
			var o: Ciclo = q["c"]
			var ds := o.s - c.s
			if ds > 0.8 and ds < 14.0:
				var a := Ciclo.roda(ds, absf(o.x - c.x) * 0.6)
				c.abrigo = maxf(c.abrigo, a)
				if ds < 9.0 and absf(o.x - c.x) < 1.6:
					na_roda = true
	if na_roda and not chegada:
		r["roda_t"] = float(r["roda_t"]) + dt
		if i == me and rel - aviso_t > 2.4:
			aviso_t = rel
			hud.pop("SAIA DA RODA: DOIS METROS AO LADO", Hud.CORAL)
			Sfx.play("apito", 0.5)
		if float(r["roda_t"]) > 2.6:
			r["roda_t"] = 0.0
			r["pune"] = float(r["pune"]) + 20.0
			if i == me:
				hud.pop("PUNIÇÃO: +20 s", Hud.CORAL)
				note("punição por andar na roda")


## m: {pot, freia, lado, base, pe}
func _anda(r: Dictionary, dt: float, m: Dictionary) -> void:
	var c: Ciclo = r["c"]
	var i := int(r["i"])
	if float(r["t"]) < 0.0:
		r["t"] = 0.0
		c.v = 0.4
	r["t"] = float(r["t"]) + dt
	var chegada := float(r["fim"]) >= 0.0
	var antes := c.s
	r["base"] = move_toward(float(r["base"]), 1.0 if float(m["base"]) > 0.5 or float(m["pe"]) > 0.5 or c.v < 7.0 else 0.0, dt * 3.2)
	r["sprint"] = float(m["pe"])
	if OS.has_environment("DBGV"):
		r["tb"] = float(r.get("tb", 0.0)) + dt * float(m["base"])
		r["tf"] = float(r.get("tf", 0.0)) + dt * float(float(m["freia"]) > 0.0)
	var b := float(r["base"])
	c.cda = float(r["cda"]) * (1.0 + (0.30 * b if extensor else 0.0) + 0.18 * float(m["pe"]))
	c.dev = clampf(c.v / 1.52, 2.4, 9.8)
	_abrigos(r, dt, chegada)
	if float(r["cai"]) > 0.0:
		# raspou no fardo: perde o embalo e recomeça
		r["cai"] = float(r["cai"]) - dt
		c.v = move_toward(c.v, 3.2, dt * 9.0)
		c.s += c.v * dt
		c.x = move_toward(c.x, 0.0, dt * 1.6)
		c.lado = 0.0
		return
	var alvo := float(m["pot"])
	if float(m["pe"]) > 0.5:
		alvo = maxf(alvo, c.cp * 1.95)
	var freio := float(m["freia"]) * c.m * (4.4 if b > 0.5 else 1.8) * Clima.pega("asfalto")
	if chegada:
		alvo = 0.0
		freio = c.m * 1.1 if c.v > 3.0 else 0.0
	c.anda(dt, alvo, freio, false, _vento(c.s, rel), _incl(c.s))
	# direção: a mão pede aceleração lateral; a curva já consome a dela e o pneu tem limite
	var k := _k(c.s)
	var pede := c.v * c.v * k
	var lim := _adere(r)
	var quer := pede + clampf(float(m["lado"]) * 2.2 - c.lado, -3.0, 3.0) * 2.6
	var ax := clampf(quer, -lim, lim)
	r["ax"] = lerpf(float(r["ax"]), ax, minf(1.0, dt * 10.0))
	r["uso"] = absf(quer) / lim
	c.lado = clampf(c.lado + (ax - pede) * dt, -3.4, 3.4)
	c.x += c.lado * dt
	# por dentro da curva a rua é mais curta
	c.s += c.v * dt * clampf(k * c.x, -0.12, 0.12)
	if absf(c.x) > LARG:
		if absf(c.x) > LARG + 0.75 and signf(c.x) * c.lado > 1.0 and c.v > 8.0 and absf(k) > 0.006:
			r["cai"] = 1.0
			r["nq"] = int(r.get("nq", 0)) + 1
			c.w = maxf(0.0, c.w - c.w1 * 0.10)
			if i == me:
				hud.say("NOS FARDOS!", "A curva pedia menos velocidade", Hud.CORAL, 1.8)
				cam.shake = 0.8
				note("saiu na curva a %.0f km/h" % (c.v * 3.6))
				Sfx.play("queda")
		else:
			# acostamento: cascalho segura a roda
			c.v = maxf(4.0, c.v - 2.2 * dt)
			c.x = clampf(c.x, -LARG - 0.8, LARG + 0.8)
			c.lado *= 0.9
	# parciais e chegada
	for q in PARC.size():
		var ponto := L * float(PARC[q])
		if antes < ponto and c.s >= ponto:
			_marca(q, i, float(r["t"]) - (c.s - ponto) / maxf(c.v, 1.0))
	if not chegada and c.s >= L:
		r["fim"] = float(r["t"]) - (c.s - L) / maxf(c.v, 1.0)
		chegou += 1
		r["ff"] = c.folego()
		_marca(3, i, float(r["fim"]) + float(r["pune"]) / TT)
		r["fim_t"] = 0.0
		if i == me:
			fim_eu = rel


func _marca(q: int, i: int, tt: float) -> void:
	(parc[q] as Array).append({"i": i, "t": tt})
	(parc[q] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	if i != me:
		if q == 3 and (parc[3] as Array)[0]["i"] == i and state == "acelera":
			cheer(0.6)
		return
	var l: Array = parc[q]
	var lugar := 0
	for k in l.size():
		if int(l[k]["i"]) == me:
			lugar = k
	var dif_t := 0.0
	if l.size() > 1:
		dif_t = (tt - float(l[0]["t"] if lugar > 0 else l[1]["t"])) * TT
	mostra = 4.5
	mostra_k = q
	var txt := "melhor tempo até aqui" if l.size() == 1 else ("%s%s s" % ["+" if dif_t > 0.0 else "−", Sport.num(absf(dif_t), 1)])
	if q < 3:
		hud.say("%dº NA PARCIAL %d" % [lugar + 1, q + 1], txt, Hud.GOLD if lugar == 0 else Hud.WHITE, 2.0)
		note("parcial %d: %dº %s" % [q + 1, lugar + 1, txt])
	else:
		hud.say(_hora(tt), ("Lidera a prova, " if lugar == 0 else "%dº tempo, " % (lugar + 1)) + txt, Hud.GOLD if lugar == 0 else Hud.WHITE, 3.0)
		gr[me]["nota"] = 1.0 if lugar == 0 else (0.5 if lugar < 3 else -0.4)
		note("chega em %s, %dº" % [_hora(tt), lugar + 1])
	cheer(0.9 if lugar == 0 else 0.5)


static func _hora(tt: float) -> String:
	return Sport.fmt_time(tt * TT, 2)


func _fecha() -> void:
	if state == "fim":
		return
	state = "fim"
	if OS.has_environment("DBGV"):
		for r: Dictionary in gr:
			print("  %d%s cp%.0f erro%.3f marg%.2f t %s fol %.2f quedas %d pune %.0f base %.1fs freia %.1fs" % [r["i"], "*" if r["i"] == me else "", (r["c"] as Ciclo).cp, r["erro"], r["margem"], _hora(r["fim"]), r["ff"], int(r.get("nq", 0)), r["pune"], float(r.get("tb", 0.0)), float(r.get("tf", 0.0))])
	var rows: Array = []
	var t0 := float(parc[3][0]["t"])
	for q: Dictionary in parc[3]:
		rows.append({"p": people[q["i"]], "valor": snappedf(float(q["t"]) * TT, 0.01), "txt": _hora(q["t"]) if rows.is_empty() else "+" + (Sport.num((float(q["t"]) - t0) * TT, 2) if (float(q["t"]) - t0) * TT < 60.0 else Sport.fmt_time((float(q["t"]) - t0) * TT, 2))})
	Sfx.stop_loops()
	finish(rows, 0.8)


# ------------------------------------------------------------------ comandos e cabeça

func _comando(dt: float) -> Dictionary:
	var y := Ctl.dir.y
	var c: Ciclo = gr[me]["c"]
	var freia := 0.0
	if Ctl.held("b") and y < -0.15:
		freia = -y                      # mãos na base: o freio não mexe na potência escolhida
	elif y > 0.15:
		pot = minf(pot + y * 210.0 * dt, c.cp * 1.9)
	elif y < -0.15:
		pot = maxf(pot + y * 420.0 * dt, 0.0)
		if pot < c.cp * 0.25:
			freia = -y
	return {"pot": pot if freia < 0.2 else 0.0, "freia": freia, "lado": Ctl.dir.x, "base": 1.0 if Ctl.held("b") or Ctl.held("a") else 0.0, "pe": 1.0 if Ctl.held("a") else 0.0}


func _plano(r: Dictionary) -> void:
	var i := int(r["i"])
	var rit := 0.6 * dom(i, "ritmo") + 0.4 * dom(i, "contrarrelogio")
	r["erro"] = rng.randfn(0.0, 0.075) * (1.35 - rit)          # sai forte demais ou de menos
	r["sente"] = clampf(dom(i, "vento") + rng.randfn(0.0, 0.1), 0.1, 1.1)
	r["margem"] = clampf(lerpf(0.78, 0.95, dom(i, "descida")) + rng.randfn(0.0, 0.025), 0.72, 0.985)
	r["ruido"] = 0.035 * (1.25 - rit)
	if i == me:                     # robô e cadeira do jogador: quem comanda de fora não carrega os descuidos dos atributos
		r["erro"] = float(r["erro"]) * 0.3
		r["margem"] = 0.945
		r["sente"] = 1.0
		r["ruido"] = 0.0
	r["fase"] = rng.randf() * TAU


## A cabeça: mais força na subida e contra o vento, menos na descida; mãos na base só quando a curva pede.
func _pensa(r: Dictionary) -> Dictionary:
	var c: Ciclo = r["c"]
	var i := int(r["i"])
	var u := clampf(c.s / L, 0.0, 1.0)
	var meta := 0.97 - 0.96 * pow(u, 0.82)
	var corr := clampf((c.folego() - meta) * 0.95, -0.18, 0.32) * smoothstep(0.0, 0.2, u + 0.12)
	var fator := 1.095 + float(r["erro"]) * (1.0 - u) + corr
	fator += clampf(_incl(c.s) * 3.6, -0.30, 0.24) - _vento(c.s, rel) * 0.018 * float(r["sente"])
	if u > 0.93:
		fator += 0.10 + 0.5 * c.folego()
	# distração: larga o ritmo por alguns instantes e depois compensa
	fator += float(r["ruido"]) * (sin(float(r["t"]) * 0.31 + float(r["fase"])) + 0.6 * sin(float(r["t"]) * 0.77 + 2.0 * float(r["fase"])))
	var out := {"pot": c.cp * fator, "freia": 0.0, "lado": 0.0, "base": 0.0, "pe": 1.0 if u > 0.955 and c.folego() > 0.05 or c.v < 9.0 else 0.0}
	# próxima curva
	var lim_a := 0.70 * G * clampf(Clima.pega("asfalto"), 0.5, 1.0)
	var x := 0.35 * signf(_k(c.s + 25.0))
	for q: Dictionary in curvas:
		if c.s > float(q["b"]) + 4.0:
			continue
		var d := float(q["a"]) + 6.0 - c.s
		if d > 95.0:
			break
		var vb := sqrt(lim_a / float(q["k"])) * float(r["margem"])
		var va := sqrt(lim_a * 0.62 / float(q["k"])) * float(r["margem"])
		var sg := float(q["sg"])
		x = -sg * 2.5 if d > 14.0 else (sg * 2.3 if c.s < lerpf(float(q["a"]), float(q["b"]), 0.62) else -sg * 1.2)
		if c.v > va and d < 30.0 or d < 0.0 and c.v > va * 0.97:
			out["base"] = 1.0
		var para := (c.v * c.v - vb * vb) / (2.0 * 3.4 * Clima.pega("asfalto"))
		if c.v > vb and d < para + 5.0:
			out["base"] = 1.0
			out["freia"] = clampf((c.v - vb) * 0.7, 0.15, 1.0)
			out["pot"] = 0.0
			out["pe"] = 0.0
		break
	# passa quem alcançou com dois metros de folga
	for q: Dictionary in gr:
		if q != r and float(q["t"]) >= 0.0 and float(q["fim"]) < 0.0:
			var o: Ciclo = q["c"]
			var ds := o.s - c.s
			if ds > -3.0 and ds < 26.0:
				x = o.x + (2.3 if o.x < 0.0 else -2.3)
	out["lado"] = clampf((clampf(x, -3.0, 3.0) - c.x) * 0.8, -1.0, 1.0)
	return out


# ------------------------------------------------------------------ desenho

func _veste(_r: Dictionary, _dt: float) -> void:
	pass


func _onde(r: Dictionary, dt: float) -> void:
	var c: Ciclo = r["c"]
	var n: Node3D = r["n"]
	var t := _xf(c.s, c.x)
	var fase := float(r["ph"]) + (c.v * dt / maxf(c.dev, 2.0) if c.pot > 5.0 or float(r["fim"]) < 0.0 and c.v < 1.0 else 0.0)
	r["ph"] = fase
	r["stand"] = move_toward(float(r["stand"]), float(r["sprint"]), dt * 2.4)
	var st := float(r["stand"])
	var inc := -atan(clampf(float(r["ax"]), -8.0, 8.0) / G)
	if float(r["cai"]) > 0.0:
		inc += 0.5 * sin(PI * float(r["cai"])) * signf(c.x)
	if float(r["fim_t"]) < 0.0 and extensor == false and c.v > 14.5 and c.pot < 30.0 and _incl(c.s) < -0.02:
		fase = Rider.coast(fase, dt)
		r["ph"] = fase
	n.transform = Transform3D(t.basis * Basis(Vector3.UP, clampf(-c.lado / maxf(c.v, 4.0), -0.25, 0.25)) * Basis(Vector3.BACK, -inc + st * 0.075 * sin(TAU * fase)), t.origin)
	if not Sport.draw_anim:
		return
	var a: Athlete = r["a"]
	var b := float(r["base"])
	var rig := Rider.cycle(a, fase, r["modelo"], st * 0.6, 0.72 if extensor else lerpf(0.30, 0.86, smoothstep(10.0, 15.0, c.v)))
	var clip := 0.0 if not extensor else (1.0 - b) * (1.0 - smoothstep(0.05, 0.6, st)) * smoothstep(2.0, 6.0, c.v)
	if clip > 0.0:
		Rider.clipe(a, rig, r["modelo"], clip)
	if float(r["fim_t"]) >= 0.0:
		r["fim_t"] = float(r["fim_t"]) + dt
		Rider.chegada(a, rig, float(r["fim_t"]), float(r["nota"]))
	a.set_rig(rig, 0.3)
	Gear.spin(r["bike"], r["modelo"], c.s, fase)


func _intro_cam(u: float) -> void:
	var b := _xf(0.0, 0.0)
	cam.to(b * Vector3(lerpf(5.4, 3.4, u), lerpf(1.6, 0.9, u), lerpf(8.5, 5.4, u)), b * Vector3(0, 0.85, 0.2), 42, 3.0)


func _camera() -> void:
	var c: Ciclo = gr[me]["c"]
	if state == "rampa":
		var b := _xf(0.0, 0.0)
		cam.to(b * Vector3(0.55, 1.95, -4.5), b * Vector3(-0.1, 0.55, 5.0), 50, 3.0)
		return
	if state in ["acelera", "fim"]:
		var b := _xf(L, 0.0)
		cam.to(b * Vector3(3.2, 2.0, 13.0), b * Vector3(0, 1.2, -14.0), 40, 3.0)
		return
	if float(gr[me]["fim"]) >= 0.0:
		var b := _xf(c.s, c.x)
		cam.to(b * Vector3(2.6, 1.5, 6.0), b * Vector3(0, 0.95, 0), 42, 4.0)
		return
	var tras := _xf(maxf(c.s - 6.6, -4.0), c.x * 0.8)
	var frente := _xf(c.s + 9.0, c.x * 0.6)
	cam.to(tras.origin + Vector3(0, 2.15 + (0.6 if c.s < 8.0 else 0.0), 0), frente.origin + Vector3(0, 0.75, 0), 50.0 + 6.0 * smoothstep(12.0, 19.0, c.v), 7.0)


# ------------------------------------------------------------------ tela

func _hud(h: Hud) -> void:
	if phase == "intro" or state == "fim":
		return
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	_quem_vai(h)
	if state == "acelera":
		h.clock(_hora(float(r["fim"]) + float(r["pune"]) / TT), "faltam %d" % (people.size() - chegou))
		return
	var tt := maxf(0.0, float(r["t"]) if float(r["fim"]) < 0.0 else float(r["fim"]))
	var km := maxf(0.0, (L - c.s)) * TT / 1000.0
	h.clock(Sport.fmt_time(tt * TT, 0), "faltam %s km" % Sport.num(km, 1) + ("   ·   +%d s" % int(r["pune"]) if float(r["pune"]) > 0.0 else ""))
	_perfil(h)
	if state != "prova" or float(r["fim"]) >= 0.0:
		if state == "rampa":
			h.hint("{up}{down} potência   ·   {left}{right} linha   ·   segure {b} nas curvas   ·   {a} em pé", h.H - 46, 23)
		return
	# próxima curva
	for q: Dictionary in curvas:
		if c.s > float(q["b"]):
			continue
		var d := float(q["a"]) - c.s
		if d < 120.0:
			var vb := sqrt(_adere({"base": 1.0, "i": me}) / float(q["k"])) * 3.6
			var va := sqrt(_adere({"base": 0.0, "i": me}) / float(q["k"])) * 3.6
			if c.v * 3.6 > va * 0.86:
				var forte := c.v * 3.6 > vb
				h.text(Vector2(h.W * 0.5, 176), ("%s EM %d m" if d > 0.0 else "%s") % (["CURVA À DIREITA" if float(q["sg"]) > 0.0 else "CURVA À ESQUERDA", int(d)] if d > 0.0 else ["NA CURVA"]), 29, Hud.CORAL if forte else Hud.GOLD, "destaque", 0, 6)
				h.text(Vector2(h.W * 0.5, 210), "extensor até %d km/h   ·   mãos na base até %d km/h" % [int(va), int(vb)], 21, Hud.WHITE, "texto_forte", 0, 6)
		break
	var y := h.H - 138.0
	var x := h.W * 0.5 - 415.0
	h.slab(Rect2(x - 30, y - 34, 890, 78), Color(Hud.NAVY, 0.84), 20)
	h.bar(Rect2(x, y + 8, 200, 20), c.folego(), Hud.TEAL if c.folego() > 0.30 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Reserva")
	var pw := c.pot
	h.bar(Rect2(x + 240, y + 8, 220, 20), pw / (c.cp * 1.9), Hud.GOLD, Vector2(0.50, 0.60), Vector2(-1, -1), "Potência  %d W" % int(pw))
	h.text(Vector2(x + 536, y + 12), "%d" % int(c.v * 3.6), 46, Hud.WHITE, "numero")
	h.text(Vector2(x + 582, y + 20), "km/h", 19, Hud.DIM.lightened(0.3), "texto_forte", -1)
	var v := _vento(c.s, rel)
	h.text(Vector2(x + 668, y + 2), "Vento %s" % ("de lado" if absf(v) < 0.5 else ("a favor" if v > 0.0 else "contra")), 20, Hud.TEAL if v > 0.5 else (Hud.CORAL if v < -0.5 else Hud.WHITE), "texto_forte", -1)
	h.text(Vector2(x + 668, y + 26), "%s m/s   ·   rampa %d%%" % [Sport.num(absf(v), 1), roundi(_incl(c.s) * 100.0)], 18, Hud.DIM.lightened(0.3), "texto", -1)
	h.hint("{up}{down} potência   ·   {left}{right} linha   ·   segure {b} nas curvas   ·   {a} em pé", h.H - 46, 23)


## Perfil do percurso: altura, cor do vento em cada setor e todos os ciclistas na rua.
func _perfil(h: Hud) -> void:
	var w := 560.0
	var x0 := h.W * 0.5 - w * 0.5
	var y0 := 118.0
	h.slab(Rect2(x0 - 22, 40, w + 44, 104), Color(Hud.NAVY, 0.84), 18)
	var n := 70
	var ant := Vector2.ZERO
	var topo := 20.0
	for y: float in alt:
		topo = maxf(topo, y)
	var ky := 62.0 / topo
	for k in n + 1:
		var s := L * k / n
		var p := Vector2(x0 + w * k / n, y0 - alt[clampi(int(s), 0, alt.size() - 1)] * ky)
		if k > 0:
			var v := _vento(s)
			var col := Hud.WHITE.lerp(Hud.TEAL if v > 0.0 else Hud.CORAL, clampf(absf(v) / 2.2, 0.0, 1.0))
			h.draw_line(ant, p, col, 4.0, true)
		ant = p
	for k in PARC.size() if extensor else 0:
		var px := x0 + w * float(PARC[k])
		h.draw_line(Vector2(px, y0 + 6), Vector2(px, y0 + 16), Hud.GOLD, 2.0)
	for r: Dictionary in gr:
		if float(r["t"]) >= 0.0 and float(r["fim"]) < 0.0:
			var s := clampf((r["c"] as Ciclo).s, 0.0, L)
			var p := Vector2(x0 + w * s / L, y0 - alt[clampi(int(s), 0, alt.size() - 1)] * ky)
			var eu: bool = int(r["i"]) == me
			h.draw_circle(p, 9.0 if eu else 6.0, Hud.NAVY, true, -1, true)
			h.draw_circle(p, 7.0 if eu else 4.5, Hud.GOLD if eu else Person.col(people[r["i"]]["pais"], 0), true, -1, true)


## Melhores tempos na última parcial por onde você passou, ou na chegada.
func _quem_vai(h: Hud) -> void:
	var q := 3 if state == "acelera" or float(gr[me]["fim"]) >= 0.0 else mostra_k
	if q < 0:
		q = 0
	var l: Array = parc[q]
	if l.is_empty() or q < 3 and mostra <= 0.0 and mostra_k >= 0 and mostra_k < 2 and (parc[mostra_k + 1] as Array).size() > 0:
		q = mini(q + 1, 3)
		l = parc[q]
	if l.is_empty():
		return
	var rows: Array = []
	for k in l.size():
		rows.append({"p": people[l[k]["i"]], "txt": Sport.fmt_time(float(l[k]["t"]) * TT, 1) if k == 0 else "+" + Sport.num((float(l[k]["t"]) - float(l[0]["t"])) * TT, 1)})
	h.board("Chegada" if q == 3 else "Parcial %d" % (q + 1), _recorta(rows, 8 if q == 3 else 5), 48.0, 48.0, 8 if q == 3 else 5, 340.0)


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or float(gr[me]["fim"]) >= 0.0:
		return
	var m := _pensa(gr[me])
	Ctl.bot_dir.x = float(m["lado"])
	if float(m["pe"]) > 0.5:
		Ctl.bot_btn["a"] = true
	if float(m["base"]) > 0.5:
		Ctl.bot_btn["b"] = true
	if float(m["freia"]) > 0.0:
		Ctl.bot_dir.y = -maxf(0.25, float(m["freia"]))
	else:
		Ctl.bot_dir.y = clampf((float(m["pot"]) - pot) / 14.0, 0.0 if float(m["base"]) > 0.5 else -1.0, 1.0)
