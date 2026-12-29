extends "res://scripts/sports/time_trial.gd"
## Corrida de estrada: todos juntos, vento, subida, descida e chegada em grupo. O ar é o adversário comum: atrás de alguém pesa
## menos; com vento de lado o abrigo fica na diagonal e o pelotão se abre em leque, que só cabe até a beira da rua.
## Quem chega no mesmo grupo recebe o mesmo tempo (UCI 1.2.107 e 2.3.040); a ordem é a da linha.
const VALE := 96.0

var pos: Array = []
var _antes: Array = []             # [s, v, x] no começo do passo
var chegada: Array = []            # [{i, t}] na ordem da linha
var fuga_avisada := false
var _lateral := 0.0                # vento de lado no ponto do jogador
var _alvo_x := 0.0                 # onde está o melhor abrigo do jogador
var _grupo_t := 0.0


func _setup() -> void:
	extensor = false
	valem = VALE
	fem = ev["sexo"] == "f"
	intro_len = 6.0
	hype_base = 0.25
	rota = _estrada([Vector2(-60, 0), Vector2(360, 0), Vector2(450, -400), Vector2(30, -610), Vector2(110, -870), Vector2(560, -920), Vector2(900, -920)],
		[0.0, 80.0, 60.0, 46.0, 52.0, 90.0, 0.0],
		[Vector2(0, 0), Vector2(230, 1), Vector2(480, 6), Vector2(700, 20), Vector2(880, 33), Vector2(950, 34), Vector2(1220, 16), Vector2(1420, 6), Vector2(1580, 4), Vector2(1850, 1), Vector2(2500, 0)])
	L = rota.get_baked_length() - 30.0 - 60.0
	_mede()
	if not OS.has_environment("SEM_CENA"):
		Stage.sky(self, "dia", 60.0)
		Stage.ground(self, "mato", Vector2(3400, 2600), Vector3(400, -1.0, -460))
		var h := Node3D.new()
		add_child(h)
		h.position = Vector3(400, -2, -460)
		Stage.hills(h, 960.0, 130.0, Color("#6f8f66"), 5)
		Venues.road(self, rota, {"w": 9.0, "publico": L - 300.0, "publico_antes": 0.14, "sd": 6})
		Venues.arch(self, _xf(L, 0), "CHEGADA", 11.0, Hud.CORAL)
		Venues.arch(self, _xf(2.0, 0), "LARGADA", 11.0, Hud.TEAL)
		var topo := 0
		for k in alt.size():
			if alt[k] > alt[topo]:
				topo = k
		Venues.arch(self, _xf(topo, 0), "ALTO DA SERRA", 11.0, Hud.GOLD)
		_barreiras()
	var grade: Array = range(people.size())
	for k in range(grade.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var g: int = grade[k]
		grade[k] = grade[j]
		grade[j] = g
	for i in people.size():
		var cor := Person.col(people[i]["pais"], 0)
		var r := ciclista(ath[i], cor, cor if i % 2 else Color.WHITE, false, "estrada")
		var c: Ciclo = r["c"]
		var motor := _meio(dom(i, "resistencia"))
		c.corpo("fundista", fem, _meio(dom(i, "sprint")), motor, _meio(dom(i, "sprint")))
		c.m = 62.0 if fem else 76.0
		c.cp = (262.0 if fem else 372.0) * (1.0 + 0.12 * (motor - 0.70)) * (1.0 - 0.006 * athlete_plan(i))
		c.w1 = (14500.0 if fem else 20500.0) * (1.0 + 0.10 * athlete_plan(i))
		c.w = c.w1
		c.pmax = (1250.0 if fem else 1900.0) * (1.0 + 0.22 * (_meio(dom(i, "sprint")) - 0.70))
		c.crr = 0.0040
		c.escala = 1.6
		var lg: int = grade[i]
		c.s = -2.0 - floorf(lg / 3.0) * 2.3 - 0.4 * (lg % 3)
		c.x = float(lg % 3 - 1) * 1.35
		c.v = 11.0
		r["i"] = i
		r["cda"] = 0.262 if fem else 0.292
		r["t"] = -1.0
		r["fim"] = -1.0
		r["base"] = 1.0
		r["cai"] = 0.0
		r["roda_t"] = 0.0
		r["pune"] = 0.0
		r["ax"] = 0.0
		r["hora"] = 0.0
		_plano(r)
	for r: Dictionary in gr:
		_onde(r, 0.0)
	_antes.clear()


func _adere(r: Dictionary) -> float:
	return 0.72 * clampf(Clima.pega("asfalto"), 0.5, 1.0) * G * (0.96 + 0.08 * dom(int(r["i"]), "descida"))


## Vento de lado (+ empurra para a direita de quem pedala).
func _vento_lado(s: float, tt := 0.0) -> float:
	var d := _dir(s)
	return Ar.vento(Vector3(s, 2, 0), tt).dot(Vector3(-d.z, 0, d.x)) * 0.62


## Quanto o abrigo foge para o lado a cada metro atrás da roda.
func _inclina_ar(s: float, v: float) -> float:
	return clampf(_vento_lado(s, rel) / maxf(v - _vento(s, rel), 4.0), -0.62, 0.62)


func _abrigos(r: Dictionary, _dt: float, fim: bool) -> void:
	var c: Ciclo = r["c"]
	var i := int(r["i"])
	c.abrigo = 0.0
	if fim or _antes.is_empty():
		return
	var tg := _inclina_ar(c.s, c.v)
	var melhor := 0.0
	var outros := 0
	for j in _antes.size():
		if j == i:
			continue
		var ds: float = float(_antes[j][0]) - c.s
		if ds > 0.7 and ds < 13.0:
			var a := Ciclo.roda(maxf(ds, 1.7), absf(c.x - float(_antes[j][2]) - ds * tg))
			melhor = maxf(melhor, a)
			outros += int(a > 0.06)
	c.abrigo = minf(0.50, melhor * (0.92 + 0.14 * dom(i, "vacuo")) * (1.0 + 0.06 * maxi(0, outros - 1))) * smoothstep(4.0, 9.0, c.v)


func _play() -> void:
	state = "prova"
	rel = 0.0
	Sfx.play("tiro")
	hud.say("CORRIDA DE ESTRADA", Clima.texto(), Hud.GOLD, 2.6)
	report.begin(self)


func _tick(dt: float) -> void:
	rel += dt
	_antes.clear()
	for r: Dictionary in gr:
		var c: Ciclo = r["c"]
		_antes.append([c.s, c.v, c.x])
	pos = range(people.size())
	pos.sort_custom(func(a: int, b: int) -> bool: return _antes[a][0] > _antes[b][0])
	if OS.has_environment("DBGV") and int(rel / dt) % 180 == 0:
		print("%.0f s%.0f vl%.1f vf%.1f inc%.2f: " % [rel, _antes[pos[0]][0], _vento_lado(_antes[pos[0]][0], rel), _vento(_antes[pos[0]][0], rel), _incl(_antes[pos[0]][0])] + " | ".join(pos.map(func(i: int) -> String: return "%d%s -%.0f v%.1f x%.1f w%.2f ab%.2f p%d%s" % [i, "*" if i == me else "", _antes[pos[0]][0] - _antes[i][0], _antes[i][1], _antes[i][2], (gr[i]["c"] as Ciclo).folego(), (gr[i]["c"] as Ciclo).abrigo, int((gr[i]["c"] as Ciclo).pot), "S" if bool(gr[i]["foi"]) else ("A" if float(gr[i]["ate"]) > rel else "")])))
	var eu: Dictionary = gr[me]
	var c0: Ciclo = eu["c"]
	for r: Dictionary in gr:
		_anda(r, dt, _pensa(r) if r != eu or float(r["fim"]) >= 0.0 else _comando(dt))
	_separa(dt)
	for r: Dictionary in gr:
		_onde(r, dt)
	_lateral = _vento_lado(c0.s, rel)
	decisivo = smoothstep(0.80, 1.0, c0.s / L)
	hype_base = 0.25 + 0.6 * smoothstep(0.75, 1.0, c0.s / L)
	_narra()
	_camera()
	_ronco(c0.v if float(eu["fim"]) < 0.0 else 0.0)
	if state == "prova" and float(eu["fim"]) >= 0.0 and (rel - fim_eu > 4.0 or chegou >= people.size() and rel - fim_eu > 2.0):
		_fecha()


func _narra() -> void:
	var p: int = pos[0]
	var abre: float = _antes[pos[0]][0] - _antes[pos[1]][0]
	if not fuga_avisada and abre > 14.0 and _antes[p][0] < L - 150.0:
		fuga_avisada = true
		hud.pop("VOCÊ ABRIU" if p == me else "FUGA DE %s" % str(people[p]["sobrenome"]).to_upper(), Hud.GOLD if p == me else Hud.CORAL)
		note("fuga de %s" % ("mim" if p == me else str(people[p]["pais"])))
		cheer(0.5)
	elif fuga_avisada and abre < 4.0:
		fuga_avisada = false


func _separa(dt: float) -> void:
	for a in gr.size():
		for b in range(a + 1, gr.size()):
			var p: Ciclo = gr[a]["c"]
			var q: Ciclo = gr[b]["c"]
			var ds := p.s - q.s
			var dx := q.x - p.x
			if absf(ds) >= 1.80 or absf(dx) >= 0.58:
				continue
			if absf(ds) > 1.2:
				var tras := q if ds > 0.0 else p
				var frente := p if ds > 0.0 else q
				tras.v = minf(tras.v, frente.v)
				tras.s = move_toward(tras.s, frente.s - 1.80, dt * 3.0)
				continue
			var sg := signf(dx) if dx != 0.0 else 1.0
			var falta := minf(0.58 - absf(dx), dt * 2.0) * 0.5
			p.x -= sg * falta
			q.x += sg * falta


func _marca(q: int, i: int, tt: float) -> void:
	if q < 3:
		return
	chegada.append({"i": i, "t": tt})
	var lugar := chegada.size()
	note("chega %d" % lugar if i != me else "chego em %dº" % lugar)
	if lugar == 1:
		cheer(1.0)
	gr[i]["nota"] = 1.0 if lugar == 1 else (0.5 if lugar <= 3 else -0.4)
	if i == me:
		hud.say("%dº LUGAR" % lugar, _relogio(float(chegada[0]["t"])) if lugar == 1 else "", Hud.GOLD if lugar <= 3 else Hud.WHITE, 2.8)


static func _relogio(tt: float) -> String:
	return Sport.fmt_time(tt * VALE, 0)


func _fecha() -> void:
	if state == "fim":
		return
	state = "fim"
	var ja := {}
	for q: Dictionary in chegada:
		ja[q["i"]] = true
	for i: int in pos:
		if not ja.has(i):
			var c: Ciclo = gr[i]["c"]
			chegada.append({"i": i, "t": maxf(float(gr[i]["t"]) + (L - c.s) / maxf(c.v, 5.0), float(chegada[chegada.size() - 1]["t"]) + 0.05)})
	var rows: Array = []
	var grupo := float(chegada[0]["t"])
	var ant := grupo
	for k in chegada.size():
		var tt := float(chegada[k]["t"])
		if tt - ant > 0.9:
			grupo = tt
		ant = tt
		var falta := roundi((grupo - float(chegada[0]["t"])) * VALE)
		rows.append({"p": people[chegada[k]["i"]], "valor": roundf(grupo * VALE) + k * 0.01, "txt": _relogio(grupo) if k == 0 else ("mesmo tempo" if falta == 0 else "+%s" % Sport.fmt_time(float(falta), 0))})
	Sfx.stop_loops()
	finish(rows, 1.2)


# ------------------------------------------------------------------ comandos

## Potência para manter v aqui, com vento e rampa.
func _preciso(c: Ciclo, v: float) -> float:
	var ra := v - _vento(c.s, rel)
	return (0.5 * Ar.rho * c.cda * (1.0 - c.abrigo) * ra * absf(ra) + c.m * G * (c.crr + _incl(c.s))) * v / 0.975


## Quem está à frente e pode servir de roda: o mais perto dentro da faixa.
func _da_frente(i: int, larg: float, ate := 12.0) -> Dictionary:
	var c: Ciclo = gr[i]["c"]
	var out := {}
	var melhor := ate
	for j in _antes.size():
		if j == i or float(gr[j]["fim"]) >= 0.0:
			continue
		var ds: float = float(_antes[j][0]) - c.s
		if ds > 0.8 and absf(float(_antes[j][2]) - c.x) < larg:
			if bool(gr[j]["rende"]) and (ds > 2.0 or absf(float(_antes[j][2]) - c.x) > 0.45):
				continue
			var nota := ds + 0.8 * absf(float(_antes[j][2]) - c.x)
			if nota < melhor:
				melhor = nota
				out = {"j": j, "ds": ds, "v": float(_antes[j][1]), "x": float(_antes[j][2])}
	return out


func _acompanha(c: Ciclo, q: Dictionary, teto: float) -> Dictionary:
	var ds := float(q["ds"])
	var vt := maxf(0.0, float(q["v"]) + clampf((ds - 2.15) * (0.45 if ds < 4.5 else 0.6), -0.9, 1.7))
	var quer := clampf(_preciso(c, vt) + c.m * (vt - c.v) * 0.9 * maxf(c.v, 1.0), 0.0, teto)
	var freia := 0.0
	if c.v > vt + 0.25:
		quer = 0.0
		freia = clampf((c.v - vt - 0.25) * 0.35, 0.0, 0.5)
	return {"pot": quer, "freia": freia}


## Solto, segue a roda da frente. Para cima, força; para baixo, alivia e freia; A é o ataque e o sprint.
func _comando(_dt: float) -> Dictionary:
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	var y := Ctl.dir.y
	var out := {"pot": 0.0, "freia": 0.0, "lado": Ctl.dir.x, "base": 1.0, "pe": 0.0}
	var q := _da_frente(me, 1.5, 9.0)
	_alvo_x = c.x
	if not q.is_empty():
		_alvo_x = clampf(float(q["x"]) + float(q["ds"]) * _inclina_ar(c.s, c.v), -LARG, LARG)
	if Ctl.held("a"):
		out["pot"] = 99999.0
		out["pe"] = 1.0
	elif y > 0.15:
		out["pot"] = c.cp * (0.9 + 0.95 * y)
	elif y < -0.15:
		out["freia"] = clampf(-y - 0.35, 0.0, 1.0)
	elif not q.is_empty():
		out.merge(_acompanha(c, q, c.cp * 1.35), true)
	else:
		out["pot"] = clampf(_preciso(c, c.v), 0.0, c.cp * 1.02)
	# colado na roda não se atropela ninguém
	var na := _da_frente(me, 0.55, 2.6)
	if not na.is_empty() and float(na["ds"]) < 2.0 and c.v > float(na["v"]):
		out["pot"] = minf(float(out["pot"]), maxf(0.0, _preciso(c, float(na["v"])) * 0.7))
	return out


# ------------------------------------------------------------------ a cabeça do ciclista

func _plano(r: Dictionary) -> void:
	var i := int(r["i"])
	var d := decide(i)
	var sobe := dom(i, "subida")
	var chega := dom(i, "sprint")
	var sofre := dom(i, "sofrimento")
	r["agr"] = float(d["agr"])
	r["foi"] = false
	r["rende"] = false
	r["rt"] = 0.0
	r["puxou"] = 0.0
	r["ate"] = -1.0
	r["turno"] = rng.randf_range(5.0, 12.0)
	r["margem"] = clampf(lerpf(0.84, 0.95, dom(i, "descida")) + rng.randfn(0.0, 0.02), 0.78, 0.97)
	r["lanca"] = lerpf(230.0, 135.0, clampf(chega + rng.randfn(0.0, 0.15), 0.0, 1.0))
	r["passa"] = rng.randf_range(45.0, 85.0)
	r["sofre"] = 1.45 + 0.5 * sofre
	r["reage"] = lerpf(0.9, 0.25, clampf(0.5 * float(d["ler"]) + 0.5 * dom(i, "leitura"), 0.0, 1.0))
	r["viu"] = -1.0
	r["mao"] = rng.randfn(0.0, 0.16) * (1.35 - dom(i, "vacuo"))
	# quem sobe bem e não confia no sprint ataca antes
	var falta_sprint := clampf(0.55 + 1.6 * (sobe - chega), 0.0, 1.0)
	var pontos: Array = []
	if rng.randf() < 0.20 + 0.55 * falta_sprint * (0.5 + float(d["agr"])):
		pontos.append(rng.randf_range(640.0, 870.0))
	if rng.randf() < 0.10 + 0.30 * float(d["risco"]):
		pontos.append(rng.randf_range(980.0, 1420.0))
	if rng.randf() < 0.05 + 0.30 * float(d["risco"]) * falta_sprint:
		pontos.append(L - rng.randf_range(330.0, 520.0))
	r["ataques"] = pontos


func _pensa(r: Dictionary) -> Dictionary:
	var i := int(r["i"])
	var c: Ciclo = r["c"]
	var out := {"pot": 0.0, "freia": 0.0, "lado": 0.0, "base": 1.0, "pe": 0.0}
	if float(r["fim"]) >= 0.0 or _antes.is_empty():
		return out
	var resta := L - c.s
	var lugar: int = pos.find(i)
	var inc := _incl(c.s)
	var x := c.x
	var frente := _da_frente(i, 1.9, 11.0)
	var tg := _inclina_ar(c.s, c.v)
	# a frente escapou? decide se vai atrás
	var lider: int = pos[0]
	var gap: float = float(_antes[lider][0]) - c.s
	if float(gr[lider]["ate"]) > rel and lider != i and gap > 3.0 and float(r["viu"]) < 0.0:
		r["viu"] = rel + float(r["reage"])
	var ataques: Array = r["ataques"]
	if not ataques.is_empty() and c.s > float(ataques[0]):
		ataques.pop_front()
		if c.folego() > 0.38 and lugar < 7 and resta > 250.0:
			r["ate"] = rel + 7.0 + 5.0 * float(r["agr"])
			r["rende"] = false
	if float(r["viu"]) > 0.0 and rel > float(r["viu"]):
		r["viu"] = -1.0
		var vale_ir := c.folego() - 0.34 + 0.35 * (float(r["agr"]) - 0.5) + 0.25 * smoothstep(1100.0, 400.0, resta) + rng.randfn(0.0, 0.10)
		if vale_ir > 0.12 and gap < 26.0 and resta > 430.0:
			r["ate"] = rel + 4.0 + gap * 0.16
	# sprint
	if not bool(r["foi"]) and gap < 45.0:
		var hora := float(r["lanca"]) + 10.0 * mini(lugar, 5)
		var disparou := false
		for j in _antes.size():
			if j != i and bool(gr[j]["foi"]) and float(_antes[j][1]) > c.v + 0.8:
				disparou = true
		if resta < hora or disparou and resta < hora + 60.0:
			r["foi"] = true
	if bool(r["foi"]):
		out["pot"] = 99999.0
		out["pe"] = 1.0
		x = 0.0 if frente.is_empty() else float(frente["x"])
		if not frente.is_empty() and float(frente["ds"]) < 6.0:
			if resta > float(r["passa"]) and float(frente["v"]) > c.v - 0.2 and float(frente["ds"]) < 3.6:
				x = float(frente["x"]) + float(frente["ds"]) * tg
				if float(frente["ds"]) < 2.4:
					out["pot"] = maxf(0.0, _preciso(c, float(frente["v"]) + 0.1))
					out["pe"] = 0.4
			else:
				x = _livre(i, float(frente["x"]))
	elif float(r["ate"]) > rel and c.folego() > 0.10:
		out["pot"] = c.cp * (2.05 if float(r["ate"]) - rel > 3.0 else 1.5)
		out["pe"] = 1.0 if c.v < 12.5 or inc > 0.02 else 0.4
		if not frente.is_empty() and float(frente["ds"]) < 4.5:
			x = _livre(i, float(frente["x"]))
	elif bool(r["rende"]):
		# já puxou: escorrega pelo lado protegido até achar vaga
		out["pot"] = _preciso(c, maxf(float(_antes[lider][1]) - 0.8, 4.0)) * 0.8
		x = clampf(float(r["rx"]), -2.9, 2.9)
		r["rt"] = float(r["rt"]) + 1.0 / 60.0
		if float(r["rt"]) > 2.2 or lugar >= people.size() - 2:
			r["rende"] = false
			r["puxou"] = 0.0
	elif not frente.is_empty():
		var teto := c.cp * (1.30 if c.folego() < 0.18 else float(r["sofre"]))
		if resta < 420.0:
			teto = c.cp * 2.2
		out.merge(_acompanha(c, frente, teto), true)
		x = clampf(float(frente["x"]) + float(frente["ds"]) * tg + float(r["mao"]), -LARG + 0.35, LARG - 0.35)
		# lugar tomado: procura do outro lado da mesma roda
		if _tomado(i, x):
			x = clampf(float(frente["x"]) + (0.75 if x < float(frente["x"]) else -0.75), -LARG + 0.35, LARG - 0.35)
		if resta < 420.0 and lugar > 3 and c.folego() > 0.25 and float(frente["ds"]) < 4.0:
			x = _livre(i, float(frente["x"]))
			out["pot"] = maxf(float(out["pot"]), c.cp * 1.5)
	else:
		# na ponta, sem roda: puxa o seu turno
		var longe: float = 999.0
		if lugar > 0:
			longe = float(_antes[pos[lugar - 1]][0]) - c.s
		var ritmo := 0.90 + 0.10 * float(r["agr"])
		if inc > 0.015:
			ritmo = 1.10 + 0.22 * dom(i, "subida") * clampf(c.folego() * 1.4, 0.0, 1.0)
		elif inc < -0.02:
			ritmo = 0.55
		if longe < 90.0:
			ritmo += 0.16 + 0.12 * smoothstep(900.0, 350.0, resta)
		if resta < 650.0:
			ritmo += 0.10
		if c.folego() < 0.15:
			ritmo = minf(ritmo, 0.98)
		if lugar == 0 and resta < 420.0 and c.folego() > 0.2:
			ritmo = 0.86          # ninguém quer lançar os outros
		out["pot"] = c.cp * ritmo
		x = clampf(-signf(tg) * 2.4 * smoothstep(0.08, 0.25, absf(tg)), -2.6, 2.6)
		if lugar == 0:
			r["puxou"] = float(r["puxou"]) + 1.0 / 60.0
			if float(r["puxou"]) > float(r["turno"]) and resta > 500.0 and inc < 0.03 and float(_antes[lider][0]) - float(_antes[pos[1]][0]) < 5.0:
				r["rende"] = true
				r["rt"] = 0.0
				r["rx"] = c.x + 1.35 * (signf(tg) if absf(tg) > 0.05 else (1.0 if i % 2 else -1.0))
	# curva: freia antes, todos com o mesmo pneu
	var lim_a := _adere(r)
	for q: Dictionary in curvas:
		if c.s > float(q["b"]):
			continue
		var d := float(q["a"]) + 4.0 - c.s
		if d > 110.0:
			break
		var vb := sqrt(lim_a / float(q["k"])) * float(r["margem"])
		if c.v > vb and d < (c.v * c.v - vb * vb) / 6.0 + 4.0:
			out["freia"] = clampf((c.v - vb) * 0.7, 0.15, 1.0)
			out["pot"] = 0.0
			out["pe"] = 0.0
		break
	out["lado"] = clampf((clampf(x, -3.2, 3.2) - c.x) * 0.75, -1.0, 1.0)
	return out


## Lado livre para ultrapassar quem está em x.
func _livre(i: int, x: float) -> float:
	var c: Ciclo = gr[i]["c"]
	var melhor := c.x
	var nota := 99.0
	for sg: float in [-1.0, 1.0]:
		for passo: float in [0.95, 1.8]:
			var q := x + sg * passo
			if absf(q) > LARG - 0.3:
				continue
			var n := absf(q - c.x) + (4.0 if _tomado(i, q, 3.2) else 0.0)
			if n < nota:
				nota = n
				melhor = q
	return melhor


func _tomado(i: int, x: float, longe := 1.9) -> bool:
	var c: Ciclo = gr[i]["c"]
	for j in _antes.size():
		if j != i and absf(float(_antes[j][0]) - c.s) < longe and absf(float(_antes[j][2]) - x) < 0.6:
			return true
	return false


# ------------------------------------------------------------------ tela

func _intro_cam(u: float) -> void:
	var b := _xf(-3.0, 0.0)
	cam.to(b * Vector3(lerpf(6.0, 3.6, u), lerpf(2.6, 1.5, u), lerpf(10.0, 6.4, u)), b * Vector3(0, 0.95, 0), 44, 3.0)


func _camera() -> void:
	var c: Ciclo = gr[me]["c"]
	if state == "fim" or float(gr[me]["fim"]) >= 0.0:
		var b := _xf(L + 14.0, 0.0)
		cam.to(b * Vector3(2.4, 2.1, 4.0), b * Vector3(0, 1.1, -16.0), 40, 3.0)
		return
	var ladeira := clampf(-_incl(c.s) * 6.0, -0.4, 0.5)
	var tras := _xf(maxf(c.s - 7.6, -8.0), c.x * 0.75)
	var frente := _xf(c.s + 9.0, c.x * 0.6)
	cam.to(tras.origin + Vector3(0, 2.7 + ladeira, 0), frente.origin + Vector3(0, 0.7, 0), 50.0 + 7.0 * smoothstep(12.0, 21.0, c.v), 7.0)


func _hud(h: Hud) -> void:
	if phase == "intro" or state == "fim" or pos.is_empty():
		return
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	h.clock(Sport.fmt_time(maxf(0.0, float(r["t"]) if float(r["fim"]) < 0.0 else float(r["fim"])) * VALE, 0), "faltam %s km" % Sport.num(maxf(0.0, L - c.s) * VALE / 1000.0, 1))
	_perfil(h)
	var rows: Array = []
	if chegada.is_empty():
		for i: int in pos:
			var g: float = float(_antes[pos[0]][0]) - float(_antes[i][0])
			rows.append({"p": people[i], "txt": "" if rows.is_empty() else ("%d m" % int(g))})
	else:
		for q: Dictionary in chegada:
			rows.append({"p": people[q["i"]], "txt": ""})
	h.board("Chegada" if not chegada.is_empty() else "Na estrada", _recorta(rows, 6), 48.0, 48.0, 6, 320.0)
	if float(r["fim"]) >= 0.0:
		return
	_seta(h)
	for q: Dictionary in curvas:
		if c.s > float(q["b"]):
			continue
		var d := float(q["a"]) - c.s
		var vb := sqrt(_adere(r) / float(q["k"])) * 3.6
		if d < 130.0 and c.v * 3.6 > vb * 0.92:
			h.text(Vector2(h.W * 0.5, 178), "CURVA %s%s: ATÉ %d km/h" % ["À DIREITA" if float(q["sg"]) > 0.0 else "À ESQUERDA", " EM %d m" % int(d) if d > 0.0 else "", int(vb)], 29, Hud.CORAL if c.v * 3.6 > vb else Hud.GOLD, "destaque", 0, 6)
		break
	var y := h.H - 138.0
	var x := h.W * 0.5 - 415.0
	h.slab(Rect2(x - 30, y - 34, 890, 78), Color(Hud.NAVY, 0.84), 20)
	h.bar(Rect2(x, y + 8, 220, 20), c.folego(), Hud.TEAL if c.folego() > 0.30 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Pernas")
	h.text(Vector2(x + 306, y + 12), "%d" % int(c.v * 3.6), 46, Hud.WHITE, "numero")
	h.text(Vector2(x + 352, y + 20), "km/h", 19, Hud.DIM.lightened(0.3), "texto_forte", -1)
	h.text(Vector2(x + 470, y + 2), "%d W" % int(c.pot), 24, Hud.GOLD if c.pot > c.cp else Hud.WHITE, "numero", -1)
	h.text(Vector2(x + 470, y + 28), "rampa %d%%" % roundi(_incl(c.s) * 100.0), 18, Hud.DIM.lightened(0.3), "texto", -1)
	var v := _vento(c.s, rel)
	var lado := absf(_lateral) > absf(v) and absf(_lateral) > 0.8
	h.text(Vector2(x + 610, y + 2), "Vento " + ("da esquerda" if _lateral > 0.0 else "da direita") if lado else ("Vento fraco" if absf(v) < 0.5 else ("Vento a favor" if v > 0.0 else "Vento contra")), 20, Hud.GOLD if lado else (Hud.TEAL if v > 0.5 else (Hud.CORAL if v < -0.5 else Hud.WHITE)), "texto_forte", -1)
	h.text(Vector2(x + 610, y + 28), "%s m/s" % Sport.num(absf(_lateral) if lado else absf(v), 1), 18, Hud.DIM.lightened(0.3), "texto", -1)
	h.text(Vector2(x + 800, y + 12), "%dº" % (pos.find(me) + 1), 42, Hud.GOLD, "numero")
	if c.abrigo > 0.06:
		h.text(Vector2(h.W * 0.5, y - 58), "ABRIGADO  −%d%% DE AR" % roundi(c.abrigo * 100.0), 27, Hud.TEAL, "destaque", 0, 6)
	elif absf(_alvo_x - c.x) > 0.35:
		h.text(Vector2(h.W * 0.5, y - 58), "ABRIGO À DIREITA  ▶" if _alvo_x > c.x else "◀  ABRIGO À ESQUERDA", 27, Hud.GOLD, "destaque", 0, 6)
	h.hint("solto segue a roda   ·   {up} força   ·   {down} alivia e freia   ·   {left}{right} posição   ·   {a} ataque", h.H - 46, 23)


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or _antes.is_empty() or float(gr[me]["fim"]) >= 0.0:
		return
	var c: Ciclo = gr[me]["c"]
	var m := _pensa(gr[me])
	Ctl.bot_dir.x = float(m["lado"])
	if float(m["freia"]) > 0.1:
		Ctl.bot_dir.y = -clampf(0.35 + float(m["freia"]), 0.2, 1.0)
	elif float(m["pot"]) > c.cp * 1.9:
		Ctl.bot_btn["a"] = true
	else:
		var q := _da_frente(me, 1.5, 9.0)
		var solto: float = float(_acompanha(c, q, c.cp * 1.35)["pot"]) if not q.is_empty() else clampf(_preciso(c, c.v), 0.0, c.cp * 1.02)
		if float(m["pot"]) > solto + 25.0:
			Ctl.bot_dir.y = clampf((float(m["pot"]) / c.cp - 0.9) / 0.95, 0.16, 1.0)
		elif float(m["pot"]) < solto - 60.0:
			Ctl.bot_dir.y = -0.3
