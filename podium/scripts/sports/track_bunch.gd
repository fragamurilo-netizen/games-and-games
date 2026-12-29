extends "res://scripts/sports/velodromo.gd"
## Provas em pelotão no velódromo: keirin e omnium (scratch, tempo, eliminação e corrida por pontos).
## Regras da UCI (parte 3, 2026). Keirin: seis voltas, a moto-guia sobe de 30 a 50 km/h e sai a três do fim; ninguém a ultrapassa.
## Omnium: 40, 38, 36... pontos nas três primeiras provas; na quarta entram direto os pontos dos sprints (5, 3, 2, 1, em dobro no
## último). As distâncias daqui são menores e o esforço de cada volta conta mais, na mesma proporção.
const NOMES := {"scratch": "SCRATCH", "tempo": "TEMPO", "elim": "ELIMINAÇÃO", "pontos": "CORRIDA POR PONTOS", "keirin": "KEIRIN"}
const VOLTAS := {"scratch": 3, "tempo": 3, "elim": 4, "pontos": 5, "keirin": 6}
const EXPLICA := {"scratch": "Ganha quem cruzar primeiro no fim", "tempo": "Um ponto para quem passar na frente a cada volta",
	"elim": "O último em cada linha está fora", "pontos": "Sprint a cada duas voltas: 5, 3, 2 e 1. O último vale o dobro",
	"keirin": "Fique atrás da moto até ela sair, a três voltas do fim"}
const MOTO_SAI := VOLTA * 3.0

var kei := false
var lista: Array = []              # provas do programa
var qual := 0
var prova := ""
var rel := 0.0
var marcos: Array = []             # {s, tipo, pts}
var prox := 0                      # marco em disputa
var total: Array = []              # pontos do omnium
var pts: Array = []                # pontos nesta prova
var ativos: Array = []
var fora_em: Array = []            # ordem de saída na eliminação
var cruz: Array = []               # cruz[i][m] = hora em que i passou no marco m
var ordem_final: Array = []
var pos: Array = []                # colocação ao vivo de cada um
var tabelas: Array = []            # pontos por prova, para o quadro
var linha_ultima := -1             # último sprint: desempate
var moto_s := 0.0
var moto_x := 0.5
var moto_v := 8.3
var moto_fora := 0.0
var motor: Node3D
var guide: Athlete
var livre := true
var aviso := -9.0
var fim_t := -1.0
var adiante := false               # o jogador já saiu: o resto corre sem desenho
var _antes: Array = []             # [s, v, x] de cada um no começo do passo


func _setup() -> void:
	kei = str(ev["p"].get("tipo", "")) == "keirin"
	lista = ["keirin"] if kei else ["scratch", "tempo", "elim", "pontos"]
	_palco()
	for i in people.size():
		var cor := Person.col(people[i]["pais"], 0)
		var r := ciclista(ath[i], cor, cor if i % 2 else Color.WHITE)
		var c: Ciclo = r["c"]
		if kei:
			c.corpo("velocista", fem, dom(i, "sprint"), dom(i, "resist_vel"), dom(i, "aceleracao"))
			c.cp *= 1.12
		else:
			c.corpo("fundista", fem, _meio(dom(i, "sprint")), _meio(dom(i, "resistencia")), _meio(dom(i, "potencia")))
			c.escala = 1.8
		c.dev *= 1.0 + 0.03 * athlete_plan(i)
		r["i"] = i
		r["w0"] = c.w1
		total.append(0.0)
	if kei:
		_moto()
	_poe_na_largada(lista[0])


## No pelotão o corpo de todos é parecido: o que separa é escolher a roda e a hora.
static func _meio(x: float) -> float:
	return 0.70 + (x - 0.70) * 0.6


func _moto() -> void:
	motor = Node3D.new()
	add_child(motor)
	var b := Gear.bike("pista", Color("#22252d"))
	motor.add_child(b)
	var g := Build.new()
	g.color(Color("#e8b020"), 0.35)
	g.box(Vector3(0, 0.55, 0.12), Vector3(0.24, 0.3, 0.4))
	motor.add_child(g.node())
	var a := Cast.make(Person.create("USA", "m", "tecnico", rng), "arbitro")
	motor.add_child(a)
	guide = a
	a.set_rig(Rider.cycle(a, 0.2, "pista", 0.0, 0.34), 0.0)
	Gear.spin(b, "pista", 0.0, 0.2)
	a.set_process(false)
	a.advance(0.0)
	Gear.helmet(a, "bike", Color("#22252d"))


func _poe_na_largada(nome: String) -> void:
	prova = nome
	rel = 0.0
	fim_t = -1.0
	prox = 0
	linha_ultima = -1
	adiante = false
	marcos.clear()
	cruz.clear()
	fora_em.clear()
	ordem_final.clear()
	ativos = range(people.size())
	pts.clear()
	var tot := float(VOLTAS[nome]) * VOLTA
	match nome:
		"tempo":
			for k in int(VOLTAS[nome]):
				marcos.append({"s": (k + 1) * VOLTA, "tipo": "sprint", "pts": [1]})
		"elim":
			# dez ciclistas: dois saem em cada uma das duas primeiras linhas, depois um a cada meia volta
			var n := people.size()
			var k := 1
			while n > 1:
				var q := 2 if n > 6 else 1
				marcos.append({"s": k * VOLTA * 0.5, "tipo": "elim", "q": mini(q, n - 1)})
				n -= q
				k += 1
			tot = float(marcos[marcos.size() - 1]["s"])
		"pontos":
			for k in 3:
				marcos.append({"s": (k * 2 + 1) * VOLTA, "tipo": "sprint", "pts": [10, 6, 4, 2] if k == 2 else [5, 3, 2, 1]})
		_:
			marcos.append({"s": tot, "tipo": "fim", "pts": []})
	marcos[marcos.size() - 1]["fim"] = true
	# grade: sorteio na primeira prova; depois, quem lidera sai na frente
	var grade: Array = range(people.size())
	for k in range(grade.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var x: int = grade[k]
		grade[k] = grade[j]
		grade[j] = x
	for k in grade.size():
		var i: int = grade[k]
		var r: Dictionary = gr[i]
		var c: Ciclo = r["c"]
		if kei:
			c.s = -6.0 - k * 2.4
			c.x = 0.5
			c.v = 7.6
		else:
			c.s = -8.0 - floorf(k / 2.0) * 2.5 - 1.1 * (k % 2)
			c.x = 0.6 if k % 2 == 0 else 1.65
			c.v = 13.0
			c.w1 = float(r["w0"]) * (1.0 - 0.045 * qual * (1.35 - dom(i, "resistencia")))
			c.w = c.w1
		c.lado = 0.0
		c.abrigo = 0.0
		for q: String in ["stand", "sprint", "tomba", "guid", "quer", "freia"]:
			r[q] = 0.0
		r["fim_t"] = -1.0
		r["fora"] = false
		(r["n"] as Node3D).visible = true
		cruz.append([])
		pts.append(0.0)
	for i in people.size():
		_plano(gr[i])
	moto_s = 0.0
	moto_x = 0.5
	moto_v = 8.3
	moto_fora = 0.0
	livre = not kei
	if motor != null:
		motor.visible = true
	_posicoes()


func _play() -> void:
	_comeca()


func _comeca() -> void:
	state = "prova"
	rel = 0.0
	decisivo = (0.85 if etapa.is_empty() or bool(etapa.get("final", true)) else 0.6) if kei else 0.35 + 0.2 * qual
	hud.say(str(NOMES[prova]), str(EXPLICA[prova]), Hud.GOLD, 2.6)
	Sfx.play("apito" if kei else "tiro")
	Miolo.conta(miolo, int(VOLTAS[prova]))
	_cams()
	cam.cut(cam.pos, cam.at, cam.zoom)
	report.begin(self)


# ------------------------------------------------------------------ o passo

func _tick(dt: float) -> void:
	rel += dt
	match state:
		"prova":
			if adiante:
				var teto := 2600
				while state == "prova" and teto > 0:
					_corre(1.0 / 30.0)
					teto -= 1
			else:
				_corre(dt)
		"chegada":
			for i: int in ativos:
				var r: Dictionary = gr[i]
				var c: Ciclo = r["c"]
				_vai_para(r, 1.2 + 0.5 * (i % 3), 0.5)
				c.lado *= 0.6
				c.anda(dt, 0.0, 4.0)
				_borda(c)
			if rel > 2.8:
				_acabou_prova()
		"quadro":
			if rel > 4.2:
				qual += 1
				_poe_na_largada(lista[qual])
				_comeca()
	if motor != null:
		_leva_moto(dt)
	for r: Dictionary in gr:
		if (r["n"] as Node3D).visible:
			_veste(r, dt)
	_cams()
	_ronco((gr[me]["c"] as Ciclo).v if state != "quadro" else 0.0)


func _corre(dt: float) -> void:
	_antes.clear()
	for r: Dictionary in gr:
		var c: Ciclo = r["c"]
		_antes.append([c.s, c.v, c.x])
	_posicoes()
	for i: int in ativos:
		var r: Dictionary = gr[i]
		if i == me and not adiante:
			_comanda(r)
			_encosta(r, dt)
		else:
			_pensa(r, dt)
	if OS.has_environment("DBGV") and int(rel / dt) % 60 == 0:
		var l: Array = ativos.duplicate()
		l.sort_custom(func(a: int, b: int) -> bool: return pos[a] < pos[b])
		print("%s %.0f d%.0f: " % [prova, rel, float(marcos[mini(prox, marcos.size() - 1)]["s"]) - (gr[l[0]]["c"] as Ciclo).s] + " | ".join(l.map(func(i: int) -> String: return "%d%s -%.1f v%.1f x%.1f w%.2f ab%.2f%s%s" % [i, "*" if i == me else "", (gr[l[0]]["c"] as Ciclo).s - (gr[i]["c"] as Ciclo).s, (gr[i]["c"] as Ciclo).v, (gr[i]["c"] as Ciclo).x, (gr[i]["c"] as Ciclo).folego(), (gr[i]["c"] as Ciclo).abrigo, "S" if bool(gr[i]["foi"]) else "", "r" if bool(gr[i]["rende"]) else ""])))
	for i: int in ativos:
		var r: Dictionary = gr[i]
		var c: Ciclo = r["c"]
		c.abrigo = _vacuo(i)
		c.anda(dt, float(r["quer"]), float(r["freia"]))
		_borda(c)
	_separa(dt)
	if kei:
		_segura_moto()
	for r: Dictionary in gr:
		if bool(r["fora"]):
			var c: Ciclo = r["c"]
			c.lado = lerpf(c.lado, clampf((6.0 - c.x) * 0.7, -1.0, 1.6), 0.05)
			c.anda(dt, 0.0, 22.0)
			_borda(c)
			if c.v < 5.0:
				(r["n"] as Node3D).visible = false
	_linhas()


## O melhor abrigo entre todos que vão à frente.
func _vacuo(i: int) -> float:
	var c: Ciclo = gr[i]["c"]
	var melhor := 0.0
	for j: int in ativos:
		if j != i:
			var ds: float = _antes[j][0] - c.s
			if ds > 0.9 and ds < 16.0:
				melhor = maxf(melhor, Ciclo.roda(ds, absf(float(_antes[j][2]) - c.x)))
	if kei and not livre:
		var ds := moto_s - c.s
		if ds > 0.9 and ds < 16.0:
			melhor = maxf(melhor, Ciclo.roda(ds, absf(moto_x - c.x)))
	return melhor * (0.92 + 0.14 * dom(i, "vacuo")) * smoothstep(3.0, 9.0, c.v)


## Colado na roda, o jogador só acompanha: não é preciso dosar o pedal a cada instante.
func _encosta(r: Dictionary, _dt: float) -> void:
	var c: Ciclo = r["c"]
	var q := _da_frente(int(r["i"]), 0.56)
	if q.is_empty():
		return
	var dist := float(q["ds"])
	if dist < 2.3 and c.v > float(q["v"]) - 0.1:
		r["quer"] = minf(float(r["quer"]), c.pede(float(q["v"])) if dist > 1.95 else 0.0)
		r["freia"] = maxf(float(r["freia"]), clampf((1.98 - dist) * 900.0 + (c.v - float(q["v"])) * 260.0, 0.0, 700.0))


## Quem está logo à frente, na mesma faixa.
func _da_frente(i: int, larg: float, ate := 14.0) -> Dictionary:
	var c: Ciclo = gr[i]["c"]
	var out := {}
	var melhor := ate
	for j: int in ativos:
		if j == i:
			continue
		var ds: float = float(_antes[j][0]) - c.s
		# quem abriu para cima não puxa mais ninguém: a fila segue por dentro
		if bool(gr[j]["rende"]) and (ds > 2.4 or absf(float(_antes[j][2]) - c.x) > 0.4):
			continue
		if ds > 0.8 and ds < melhor and absf(float(_antes[j][2]) - c.x) < larg:
			melhor = ds
			out = {"j": j, "ds": ds, "v": float(_antes[j][1]), "x": float(_antes[j][2])}
	if kei and not livre:
		var ds := moto_s - c.s
		if ds > 0.8 and ds < melhor and absf(moto_x - c.x) < larg:
			out = {"j": -1, "ds": ds, "v": moto_v, "x": moto_x}
	return out


## Há alguém ao lado ou prestes a ocupar esta faixa?
func _ocupada(i: int, x: float, tras := 2.6, frente := 2.4) -> bool:
	var c: Ciclo = gr[i]["c"]
	for j: int in ativos:
		if j == i:
			continue
		var ds: float = float(_antes[j][0]) - c.s
		if ds > -tras and ds < frente and absf(float(_antes[j][2]) - x) < 0.62:
			return true
	return false


## Dois corpos não ocupam a mesma tábua: quem está por dentro mantém a linha, quem vem atrás alivia.
func _separa(dt: float) -> void:
	for a in ativos.size():
		for b in range(a + 1, ativos.size()):
			var p: Ciclo = gr[ativos[a]]["c"]
			var q: Ciclo = gr[ativos[b]]["c"]
			var ds := p.s - q.s
			var dx := q.x - p.x
			if absf(ds) >= 1.80 or absf(dx) >= 0.56:
				continue
			if absf(ds) > 1.15:
				var tras := q if ds > 0.0 else p
				var frente := p if ds > 0.0 else q
				tras.v = minf(tras.v, frente.v)
				tras.s = move_toward(tras.s, frente.s - 1.80, dt * 3.0)
				continue
			var sg := signf(dx) if dx != 0.0 else 1.0
			var falta := minf(0.56 - absf(dx), dt * 2.4)
			var dentro := p.x < q.x
			p.x -= sg * falta * (0.2 if dentro else 0.8)
			q.x += sg * falta * (0.8 if dentro else 0.2)
			if me in [ativos[a], ativos[b]] and falta > 0.004 and not adiante:
				cam.shake = maxf(cam.shake, 0.06)
				gasta(me, 0.0002)


# ------------------------------------------------------------------ moto-guia

func _leva_moto(dt: float) -> void:
	if state == "prova" and not livre:
		moto_v = lerpf(8.3, 13.9, smoothstep(0.0, MOTO_SAI - 60.0, moto_s))
		if moto_s >= MOTO_SAI:
			livre = true
			hud.say("PISTA LIVRE", "Três voltas até o fim", Hud.GOLD, 1.6)
			Sfx.play("bipe")
			note("moto sai")
			cheer(0.6)
	if livre:
		moto_fora += dt
		moto_x = 0.5 - minf(moto_fora * 1.7, 3.4)
		moto_v = maxf(moto_v - dt * 1.4, 4.0)
	if state == "prova" or livre:
		moto_s += moto_v * dt
	if moto_fora > 3.0:
		motor.visible = false
	if motor.visible:
		motor.transform = Venues.velo_xf(moto_s, moto_x)
		if Sport.draw_anim:
			var phase := moto_s * 0.1
			Gear.spin(motor.get_child(0), "pista", moto_s, phase)
			guide.set_rig(Rider.cycle(guide, phase, "pista", 0.0, 0.34))
			guide.advance(dt)


## Antes de a moto sair ninguém passa a roda de trás dela.
func _segura_moto() -> void:
	if livre:
		return
	for i: int in ativos:
		var c: Ciclo = gr[i]["c"]
		if c.s > moto_s - 2.0:
			c.s = minf(c.s, moto_s - 2.0)
			c.v = minf(c.v, moto_v)
			if i == me and rel - aviso > 3.0 and Ctl.held("a"):
				aviso = rel
				hud.pop("NÃO PASSE A MOTO", Hud.CORAL)


# ------------------------------------------------------------------ linhas, pontos e eliminações

func _posicoes() -> void:
	var l: Array = ativos.duplicate()
	l.sort_custom(func(a: int, b: int) -> bool: return (gr[a]["c"] as Ciclo).s > (gr[b]["c"] as Ciclo).s)
	pos.resize(people.size())
	for k in l.size():
		pos[l[k]] = k


func _linhas() -> void:
	if prox >= marcos.size():
		return
	var m: Dictionary = marcos[prox]
	for i: int in ativos:
		var c: Ciclo = gr[i]["c"]
		# na eliminação vale a roda de trás
		var s := c.s - (0.95 if str(m["tipo"]) == "elim" else 0.0)
		if (cruz[i] as Array).size() <= prox and s >= float(m["s"]):
			(cruz[i] as Array).append(rel - (s - float(m["s"])) / maxf(c.v, 1.0))
	var ja: Array = ativos.filter(func(i: int) -> bool: return (cruz[i] as Array).size() > prox)
	ja.sort_custom(func(a: int, b: int) -> bool: return cruz[a][prox] < cruz[b][prox])
	var fim := bool(m.get("fim", false))
	match str(m["tipo"]):
		"elim":
			var q := int(m["q"])
			if ja.size() >= ativos.size() - q:
				var saem: Array = ativos.filter(func(i: int) -> bool: return not i in ja)
				saem.sort_custom(func(a: int, b: int) -> bool: return (gr[a]["c"] as Ciclo).s < (gr[b]["c"] as Ciclo).s)
				for i: int in saem:
					_elimina(i)
				_passa_marco()
				if fim:
					ordem_final = fora_em.duplicate()
					ordem_final.append(ja[0])
					ordem_final.reverse()
					_fecha()
		"sprint":
			var vale: Array = m["pts"]
			var quantos: int = mini(vale.size(), ativos.size())
			if ja.size() >= (ativos.size() if fim else quantos):
				linha_ultima = prox
				for k in quantos:
					pts[ja[k]] = float(pts[ja[k]]) + float(vale[k])
				if me in ja.slice(0, quantos):
					var k: int = ja.find(me)
					hud.pop("+%d PONTO%s" % [vale[k], "S" if int(vale[k]) > 1 else ""], Hud.GOLD)
					note("sprint +%d" % vale[k])
					cheer(0.7)
				elif not adiante:
					hud.pop("SPRINT: %s" % str(people[ja[0]]["sobrenome"]).to_upper(), Hud.WHITE)
					cheer(0.4)
				if fim:
					ordem_final = range(people.size())
					var u := prox
					ordem_final.sort_custom(func(a: int, b: int) -> bool: return pts[a] > pts[b] if pts[a] != pts[b] else cruz[a][u] < cruz[b][u])
					_passa_marco()
					_fecha()
				else:
					_passa_marco()
		_:
			if ja.size() >= ativos.size() or not ja.is_empty() and rel - float(cruz[ja[0]][prox]) > 6.0:
				var resto: Array = ativos.filter(func(i: int) -> bool: return not i in ja)
				resto.sort_custom(func(a: int, b: int) -> bool: return (gr[a]["c"] as Ciclo).s > (gr[b]["c"] as Ciclo).s)
				ordem_final = ja + resto
				for i: int in resto:
					(cruz[i] as Array).append(rel + (float(m["s"]) - (gr[i]["c"] as Ciclo).s) / maxf((gr[i]["c"] as Ciclo).v, 6.0))
				_passa_marco()
				_fecha()
	if state == "prova" and me in ja and fim and fim_t < 0.0:
		fim_t = rel
		gr[me]["fim_t"] = 0.0


## Quem passou o marco antes do último ganha entrada vazia, para que as listas andem juntas.
func _passa_marco() -> void:
	prox += 1
	for i in people.size():
		while (cruz[i] as Array).size() < prox:
			(cruz[i] as Array).append(9999.0)
	if prox < marcos.size():
		for i: int in ativos:
			_ambicao(gr[i])
		var falta := int(roundf((float(marcos[marcos.size() - 1]["s"]) - float(marcos[prox - 1]["s"])) / VOLTA + 0.01))
		Miolo.conta(miolo, falta)
		if falta == 1 and not adiante:
			Sfx.play("sino")


func _elimina(i: int) -> void:
	ativos.erase(i)
	fora_em.append(i)
	gr[i]["fora"] = true
	gr[i]["sprint"] = 0.0
	if i == me:
		note("eliminado em %dº" % (ativos.size() + 1))
		hud.say("ELIMINADO", "%dº na eliminação" % (ativos.size() + 1), Hud.CORAL, 2.4)
		after(2.6, func() -> void: adiante = state == "prova")
	elif not adiante:
		hud.pop("FORA: %s" % str(people[i]["sobrenome"]).to_upper(), Hud.CORAL)


func _fecha() -> void:
	state = "chegada"
	rel = 0.0
	var eu: int = ordem_final.find(me) + 1
	var ganhos: Array = []
	ganhos.resize(people.size())
	for k in ordem_final.size():
		var i: int = ordem_final[k]
		gr[i]["fim_t"] = 0.0
		gr[i]["nota"] = 1.0 if k == 0 else (0.5 if k < 3 else -0.4)
		if not kei:
			ganhos[i] = float(pts[i]) if prova == "pontos" else maxf(40.0 - 2.0 * k, 2.0)
			total[i] = float(total[i]) + float(ganhos[i])
	tabelas.append(ganhos)
	note("%s: %dº" % [prova, eu])
	if kei:
		hud.say("%dº LUGAR" % eu, Sport.num(float(cruz[me][0]) if (cruz[me] as Array).size() > 0 else rel, 3), Hud.GOLD if eu <= 3 else Hud.WHITE, 2.6)
	else:
		hud.say("%dº NO %s" % [eu, NOMES[prova]] if prova != "elim" and prova != "pontos" else "%dº LUGAR" % eu, "+%d pontos" % int(ganhos[me]), Hud.GOLD if eu <= 3 else Hud.WHITE, 2.6)
	cheer(1.0 if eu == 1 else 0.6)
	if adiante:
		rel = 2.0


func _acabou_prova() -> void:
	if kei:
		state = "fim"
		var rows: Array = []
		var t0: float = cruz[ordem_final[0]][0]
		for i: int in ordem_final:
			var tt: float = snappedf(cruz[i][0], 0.001)
			rows.append({"p": people[i], "valor": tt, "txt": Sport.fmt_time(tt, 3) if rows.is_empty() else "+%s" % Sport.num(tt - t0, 3)})
		Sfx.stop_loops()
		finish(rows, 0.8)
		return
	if qual < lista.size() - 1:
		state = "quadro"
		rel = 0.0
		return
	state = "fim"
	var ultimo: Array = ordem_final.duplicate()
	var chega: Array = range(people.size())
	var u := linha_ultima
	chega.sort_custom(func(a: int, b: int) -> bool: return total[a] > total[b] if total[a] != total[b] else cruz[a][u] < cruz[b][u])
	var out: Array = []
	for i: int in chega:
		out.append({"p": people[i], "valor": float(total[i]), "txt": "%d pts" % int(total[i])})
	Sfx.stop_loops()
	finish(out, 0.8)


# ------------------------------------------------------------------ a cabeça do ciclista

## Temperamento e hora de lançar, sorteados a cada prova.
func _plano(r: Dictionary) -> void:
	var i := int(r["i"])
	var d := decide(i, {"resta": 1.0 - 0.25 * qual})
	var longo := clampf(0.5 + 1.4 * (dom(i, "resist_vel" if kei else "resistencia") - dom(i, "sprint")), 0.0, 1.0)
	r["lanca"] = (lerpf(150.0, 265.0, longo) if kei else lerpf(130.0, 215.0, longo)) + rng.randfn(0.0, 26.0)
	r["arma"] = lerpf(230.0, 430.0, clampf(0.55 * dom(i, "posicao") + 0.35 * float(d["agr"]) + rng.randfn(0.0, 0.16), 0.0, 1.0)) * (1.5 if kei else 1.0)
	r["passa"] = lerpf(48.0, 90.0, clampf(dom(i, "vacuo") + rng.randfn(0.0, 0.16), 0.0, 1.0))
	r["reage"] = lerpf(0.60, 0.18, clampf(0.5 * float(d["ler"]) + 0.5 * dom(i, "posicao"), 0.0, 1.0)) * byd(1.35, 1.0, 0.82)
	r["turno"] = rng.randf_range(110.0, 240.0) * (0.6 + float(d["agr"]))
	r["puxou"] = 0.0
	r["rende"] = false
	r["foi"] = false
	r["viu"] = -1.0
	r["ataque"] = -1.0
	r["mao"] = absf(rng.randfn(0.0, 0.12)) * (1.4 - dom(i, "posicao"))
	r["agr"] = float(d["agr"])
	if prova in ["scratch", "pontos"] and rng.randf() < 0.05 + 0.20 * float(d["risco"]) * dom(i, "coragem" if kei else "resistencia"):
		r["ataque"] = rng.randf_range(300.0, 480.0) if prova == "scratch" else rng.randf_range(700.0, 960.0)
	_ambicao(r)


## Quanto vale brigar pela próxima linha: chegada vale tudo; os sprints do meio, conforme as pernas e a tabela.
func _ambicao(r: Dictionary) -> void:
	var i := int(r["i"])
	var c: Ciclo = r["c"]
	var m: Dictionary = marcos[mini(prox, marcos.size() - 1)]
	var fim := bool(m.get("fim", false))
	r["foi"] = false
	r["viu"] = -1.0
	var v := 1.0
	var alvo := 0
	match str(m["tipo"]):
		"sprint":
			v = 0.30 + 0.75 * (c.folego() - 0.45) + 0.45 * (dom(i, "sprint") - 0.6) + rng.randf_range(-0.18, 0.30) + (0.55 if fim else 0.0)
			alvo = 0 if prova == "tempo" else rng.randi_range(0, 2)
		"elim":
			alvo = maxi(0, ativos.size() - int(m["q"]) - 2 - (1 if dom(i, "posicao") + rng.randfn(0.0, 0.15) > 0.7 else 0))
			v = 1.0
		_:
			alvo = 0 if rng.randf() < 0.5 else rng.randi_range(1, 2)
	r["vont"] = clampf(v, 0.0, 1.0)
	r["alvo_pos"] = alvo


func _pensa(r: Dictionary, dt: float) -> void:
	var i := int(r["i"])
	var c: Ciclo = r["c"]
	var m: Dictionary = marcos[mini(prox, marcos.size() - 1)]
	var d := float(m["s"]) - c.s
	var resta := float(marcos[marcos.size() - 1]["s"]) - c.s
	var elim := str(m["tipo"]) == "elim"
	var lugar := int(pos[i])
	r["freia"] = 0.0
	r["sprint"] = 0.0
	if d < 0.0:
		# já passou esta linha: retoma o embalo enquanto os outros chegam
		_mantem(r, 13.4, 0.5)
		return
	var frente := _da_frente(i, 0.62)
	if kei and not livre:
		_na_fila(r, frente, 8.3, dt)
		return
	# alguém lá na frente disparou?
	var disparou := false
	for j: int in ativos:
		if j != i and int(pos[j]) < 3 + int(kei) and float(_antes[j][1]) > c.v + 1.3 and float(_antes[j][0]) > c.s - 3.0:
			disparou = true
	if disparou and float(r["viu"]) < 0.0 and float(r["vont"]) > 0.45 and d < float(r["lanca"]) + (95.0 if kei else 70.0):
		r["viu"] = rel + float(r["reage"])
	elif disparou and kei and not bool(r["foi"]) and d < 520.0 and frente.is_empty():
		# longe demais para o sprint: vai atrás sem se matar
		_mantem(r, _v_ponta() + 0.4, 0.8)
		r["quer"] = minf(float(r["quer"]), c.cp * 3.2)
		_por_fora(r, frente)
		return
	var final2 := elim and ativos.size() <= 3
	var quer_ir := float(r["vont"]) > 0.55
	if not bool(r["foi"]):
		var hora := float(r["lanca"]) if not elim else (95.0 + 60.0 * float(r["agr"]) if not final2 else 120.0)
		if kei:
			hora += 24.0 * maxi(0, lugar - 1)      # quem vem de trás precisa sair antes
		if elim and not final2 and lugar <= int(r["alvo_pos"]):
			quer_ir = false
		if quer_ir and (d < hora or float(r["viu"]) > 0.0 and rel > float(r["viu"])):
			r["foi"] = true
			if i != me and lugar < 4 and not elim and not adiante:
				note("lança %d a %d m" % [i, int(d)])
	elif elim and not final2 and lugar <= int(r["alvo_pos"]) - 1:
		r["foi"] = false
	if bool(r["foi"]):
		_dispara(r, frente, d)
		return
	var ata := float(r["ataque"])
	if ata > 0.0 and resta < ata and resta > ata - 190.0 and c.folego() > 0.35:
		# fuga: sai por fora e tenta abrir
		r["quer"] = c.cp * 2.1
		r["sprint"] = 0.4
		_vai_para(r, 0.5 if frente.is_empty() else float(frente["x"]) + 1.0, 1.8)
		return
	# arma a posição: sobe por fora antes da hora
	if quer_ir and d < float(r["arma"]) and lugar > int(r["alvo_pos"]) + 1 and c.folego() > 0.18:
		var alvo_v := maxf(_v_ponta() + 1.1, c.v)
		_mantem(r, alvo_v, 0.8)
		r["quer"] = minf(float(r["quer"]), c.cp * 2.6)
		_por_fora(r, frente)
		return
	_na_fila(r, frente, _passo_da_prova(d, resta), dt)


func _v_ponta() -> float:
	for i: int in ativos:
		if int(pos[i]) == 0:
			return float(_antes[i][1])
	return 13.0


## O ritmo que a ponta impõe quando ninguém disparou.
func _passo_da_prova(d: float, resta: float) -> float:
	var f := 0.93 if fem else 1.0
	if kei:
		return lerpf(13.6, 17.2, smoothstep(700.0, 260.0, resta)) * f
	return (13.3 + 1.0 * smoothstep(260.0, 120.0, d) + 0.8 * smoothstep(600.0, 200.0, resta)) * f


## Roda de quem está à frente; na ponta puxa o seu turno e abre para cima.
func _na_fila(r: Dictionary, frente: Dictionary, passo: float, dt: float) -> void:
	var i := int(r["i"])
	var c: Ciclo = r["c"]
	if bool(r["rende"]):
		# escorrega para trás por fora até achar vaga
		var vp := _v_ponta()
		_mantem(r, vp - 0.9, 0.5)
		_vai_para(r, 1.65, 1.4)
		r["rt"] = float(r.get("rt", 0.0)) + dt
		if int(pos[i]) >= ativos.size() - 1 or float(r["rt"]) > 1.2 and not _ocupada(i, 0.45, 2.7, 2.3):
			r["rende"] = false
			r["puxou"] = 0.0
		return
	if frente.is_empty():
		var longe := _da_frente(i, 9.0, 24.0)
		if not longe.is_empty() and float(longe["ds"]) < 22.0:
			# procura a roda mais perto, por dentro se couber
			_mantem(r, float(longe["v"]) + clampf((float(longe["ds"]) - 2.3) * 0.35, 0.0, 1.6), 0.9)
			var xa := float(longe["x"])
			_vai_para(r, xa if not _ocupada(i, xa) else (c.x if not _ocupada(i, 0.5) else maxf(c.x, 1.2)), 1.4)
			return
		_mantem(r, passo, 0.7)
		_vai_para(r, 0.38 + float(r["mao"]) if not _ocupada(i, 0.45) else c.x, 1.4)
		r["puxou"] = float(r["puxou"]) + c.v * dt
		if float(r["puxou"]) > float(r["turno"]) and not kei and Ciclo.curva(c.s) > 0.05 and float(marcos[mini(prox, marcos.size() - 1)]["s"]) - c.s > 230.0 and ativos.size() > 3:
			r["rende"] = true
			r["rt"] = 0.0
		return
	var ds := float(frente["ds"])
	# sem sanfona: de longe fecha com pouca pressa, colado só acompanha
	var vt := maxf(0.0, float(frente["v"]) + clampf((ds - 2.15) * (0.42 if ds < 4.5 else 0.6), -0.9, 1.5))
	_mantem(r, vt, 0.9)
	r["quer"] = minf(float(r["quer"]), c.cp * (1.15 if ds < 3.2 else 2.6))
	r["freia"] = maxf(0.0, (c.v - vt - 0.25) * 110.0) if ds > 1.95 else clampf((2.0 - ds) * 700.0 + (c.v - float(frente["v"])) * 200.0, 0.0, 500.0)
	var x := float(frente["x"])
	_vai_para(r, minf(x, 2.2) if not _ocupada(i, x, 1.9, 1.5) or absf(c.x - x) < 0.3 else c.x, 1.6)


## Sai de trás e passa por fora, sem se meter onde já há alguém.
func _por_fora(r: Dictionary, frente: Dictionary) -> void:
	var i := int(r["i"])
	var c: Ciclo = r["c"]
	if not frente.is_empty() and float(frente["ds"]) < 5.0:
		var x := float(frente["x"]) + 0.92
		if _ocupada(i, x):
			x += 0.85
		if x < 4.6 and not _ocupada(i, x, 1.8, 1.8):
			_vai_para(r, x, 2.2)
		elif float(frente["ds"]) < 2.4:
			r["quer"] = minf(float(r["quer"]), maxf(0.0, c.pede(float(frente["v"]))))
		return
	var dentro := c.x - 0.8
	_vai_para(r, maxf(0.40, dentro) if not _ocupada(i, dentro, 3.2, 2.4) and c.x > 0.9 else c.x, 0.9)


func _dispara(r: Dictionary, frente: Dictionary, d: float) -> void:
	var c: Ciclo = r["c"]
	r["quer"] = 99999.0
	r["sprint"] = 1.0
	if frente.is_empty():
		var i := int(r["i"])
		_vai_para(r, 0.42 + float(r["mao"]) if not _ocupada(i, 0.45, 3.0, 2.6) else c.x, 1.3)
		return
	var ds := float(frente["ds"])
	if d > float(r["passa"]) and float(frente["v"]) > c.v - 0.25 and ds < 6.0 and float(frente["v"]) > 14.5:
		# a roda da frente ainda anda: guarda até a hora de sair
		_vai_para(r, float(frente["x"]), 2.2)
		if ds < 2.5:
			r["quer"] = maxf(0.0, c.pede(float(frente["v"]) + (ds - 2.05) * 1.2))
			r["sprint"] = 0.3
		return
	_por_fora(r, frente)
	if float(r["quer"]) > 5000.0 and ds < 2.1 and absf(float(frente["x"]) - c.x) < 0.5:
		r["quer"] = c.pede(float(frente["v"]) + 0.3)


# ------------------------------------------------------------------ tela

func _cams() -> void:
	var c: Ciclo = gr[me]["c"]
	if state in ["quadro", "chegada", "fim"]:
		var g: Ciclo = gr[ordem_final[0]]["c"] if state != "quadro" and not ordem_final.is_empty() else c
		_de_dentro(g.s + 1.0, g.x, 10.5, 2.2, 42.0)
		return
	if bool(gr[me]["fora"]) and not ativos.is_empty():
		var l: Ciclo = gr[ativos[0]]["c"]
		_de_dentro(l.s, l.x, 11.0, 2.4, 44.0)
		return
	# recua quando há gente logo atrás, para o jogador ver quem vem
	var tras := 0.0
	for j: int in ativos:
		var ds: float = c.s - (gr[j]["c"] as Ciclo).s
		if j != me and ds > 0.0 and ds < 5.0:
			tras = maxf(tras, ds * 0.45)
	_persegue(c.s, c.x, 7.4 + tras, 3.1 + tras * 0.18, 6.0, 48.0 + 5.0 * float(gr[me]["stand"]))


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	if state == "quadro":
		_quadro(h)
		return
	if state == "fim":
		return
	var c: Ciclo = gr[me]["c"]
	var m: Dictionary = marcos[mini(prox, marcos.size() - 1)]
	var fim_s := float(marcos[marcos.size() - 1]["s"])
	var resta := maxf(0.0, fim_s - c.s)
	var volta := ceili(resta / VOLTA - 0.001)
	h.clock("%d volta%s" % [volta, "" if volta == 1 else "s"] if state == "prova" else Sport.fmt_time(rel, 1),
		str(NOMES[prova]).capitalize() + ("" if kei else "  ·  %d de 4" % (qual + 1)))
	_classe(h)
	if state != "prova" or bool(gr[me]["fora"]):
		return
	_seta(h)
	var pontos: Array = []
	for i: int in ativos:
		if i != me:
			pontos.append([(gr[i]["c"] as Ciclo).s, Person.col(people[i]["pais"], 0), 5.5])
	if kei and not livre:
		pontos.append([moto_s, Color("#e8b020"), 6.5])
	pontos.append([c.s, Hud.GOLD, 9.0])
	_desenha_mapa(h, Vector2(h.W - 170, 262), 110.0, pontos, VOLTA * 0.5 if prova == "elim" else -1.0)
	var d := float(m["s"]) - c.s
	var lugar := int(pos[me]) + 1
	if str(m["tipo"]) == "elim" and d > 0.0:
		var perigo := lugar > ativos.size() - int(m["q"])
		h.text(Vector2(h.W * 0.5, 66), ("%s EM %d m" % ["OS DOIS ÚLTIMOS SAEM" if int(m["q"]) == 2 else "O ÚLTIMO SAI", int(d)]), 32, Hud.CORAL if perigo else Hud.WHITE, "destaque", 0, 6)
		if perigo:
			h.text(Vector2(h.W * 0.5, 104), "VOCÊ ESTÁ NA ZONA DE CORTE", 24, Hud.CORAL, "texto_forte", 0, 6)
	elif str(m["tipo"]) == "sprint" and d > 0.0:
		h.text(Vector2(h.W * 0.5, 66), "SPRINT EM %d m   %s" % [int(d), "-".join((m["pts"] as Array).map(func(x: int) -> String: return str(x)))], 32, Hud.GOLD if d < 220.0 else Hud.WHITE, "destaque", 0, 6)
	elif kei and not livre:
		h.text(Vector2(h.W * 0.5, 66), "A MOTO SAI EM %d m" % int(maxf(0.0, MOTO_SAI - moto_s)), 30, Hud.GOLD, "destaque", 0, 6)
	var y := h.H - 138.0
	var x := h.W * 0.5 - 330.0
	h.slab(Rect2(x - 30, y - 34, 720, 78), Color(Hud.NAVY, 0.84), 20)
	h.bar(Rect2(x, y + 8, 270, 20), c.folego(), Hud.TEAL if c.folego() > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Pernas")
	h.text(Vector2(x + 366, y + 12), "%d" % int(c.v * 3.6), 46, Hud.WHITE, "numero")
	h.text(Vector2(x + 424, y + 20), "km/h", 19, Hud.DIM.lightened(0.3), "texto_forte", -1)
	h.text(Vector2(x + 560, y + 12), "%dº" % lugar, 46, Hud.GOLD if lugar <= 3 else Hud.WHITE, "numero")
	h.text(Vector2(x + 602, y + 20), "de %d" % ativos.size(), 19, Hud.DIM.lightened(0.3), "texto_forte", -1)
	if c.abrigo > 0.06:
		h.text(Vector2(h.W * 0.5, y - 58), "NA RODA  −%d%% DE AR" % roundi(c.abrigo * 100.0), 27, Hud.TEAL, "destaque", 0, 6)
	h.hint("{up} pedala   ·   {down} segura   ·   {left}{right} linha   ·   segure {a} no sprint", h.H - 46, 23)


## Classificação ao vivo: posição no keirin; no omnium, o total com o que valeria agora.
func _classe(h: Hud) -> void:
	var l: Array = []
	var rows: Array = []
	if kei:
		l = ordem_final if not ordem_final.is_empty() else ativos.duplicate()
		if ordem_final.is_empty():
			l.sort_custom(func(a: int, b: int) -> bool: return pos[a] < pos[b])
		var s0 := (gr[l[0]]["c"] as Ciclo).s
		for i: int in l:
			rows.append({"p": people[i], "txt": "" if rows.is_empty() else "%s m" % Sport.num(s0 - (gr[i]["c"] as Ciclo).s, 1)})
		h.board("Keirin", rows, 48.0, 48.0, 7, 330.0)
		return
	if prova in ["tempo", "pontos"]:
		l = range(people.size())
		l.sort_custom(func(a: int, b: int) -> bool: return pts[a] > pts[b] if pts[a] != pts[b] else total[a] > total[b])
		for i: int in l:
			rows.append({"p": people[i], "txt": "%d" % int(pts[i]) if prova == "tempo" else "%d" % int(float(total[i]) + (float(pts[i]) if state == "prova" else 0.0))})
		if prova == "pontos":
			rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["txt"]) > int(b["txt"]))
		h.board("Pontos" if prova == "tempo" else "Omnium", _recorta(rows, 6), 48.0, 48.0, 6, 330.0)
		return
	l = ordem_final if not ordem_final.is_empty() else ativos.duplicate()
	if ordem_final.is_empty():
		l.sort_custom(func(a: int, b: int) -> bool: return pos[a] < pos[b])
	for i: int in l:
		rows.append({"p": people[i], "txt": "%d pts" % int(total[i])})
	h.board(str(NOMES[prova]).capitalize(), _recorta(rows, 6), 48.0, 48.0, 6, 330.0)


func _quadro(h: Hud) -> void:
	var l: Array = range(people.size())
	l.sort_custom(func(a: int, b: int) -> bool: return total[a] > total[b] if total[a] != total[b] else ordem_final.find(a) < ordem_final.find(b))
	var rows: Array = []
	for i: int in l:
		var partes: Array = []
		for t0: Array in tabelas:
			partes.append("%d" % int(t0[i]))
		rows.append({"p": people[i], "txt": "%s = %d" % [" + ".join(partes), int(total[i])] if partes.size() > 1 else "%d" % int(total[i])})
	h.board("Omnium depois de %d prova%s" % [tabelas.size(), "" if tabelas.size() == 1 else "s"], rows, 48.0, 48.0, 10, 560.0)
	h.clock(str(NOMES[lista[qual + 1]]).capitalize(), "próxima prova")


# ------------------------------------------------------------------ robô

func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if state != "prova" or gr.is_empty() or _antes.is_empty() or bool(gr[me]["fora"]):
		return
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	var g := {"quer": r["quer"], "freia": r["freia"], "sprint": r["sprint"], "lado": c.lado}
	_pensa(r, dt)
	var quer := float(r["quer"])
	var lado := c.lado
	r["quer"] = g["quer"]
	r["freia"] = g["freia"]
	r["sprint"] = g["sprint"]
	c.lado = g["lado"]
	if quer > 5000.0:
		Ctl.bot_btn["a"] = true
	elif quer > c.pede(c.v) + 20.0:
		Ctl.bot_dir.y = clampf((quer / c.cp - 0.4) / 3.4, 0.18, 1.0)
	elif quer < c.pede(c.v) - 25.0:
		Ctl.bot_dir.y = -clampf((c.pede(c.v) - quer) / 260.0, 0.2, 0.9)
	Ctl.bot_dir.x = clampf((float(g["lado"]) + (lado - float(g["lado"])) * 5.0) / maxf(lateral(c.v), 0.1), -1, 1)
