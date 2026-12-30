extends "res://scripts/sports/velodromo.gd"
## Velocidade individual. 200 metros lançados para a chave e duelos de dois: gato e rato, surplace, mergulho da curva alta e sprint.
## Regras da UCI (parte 3, 2026): quem larga por dentro puxa até a linha do outro lado; até dois surplaces por corrida; lançado o
## sprint, cada um segura a sua linha; ninguém passa por dentro de quem está no corredor dos velocistas; quartas, semifinais e
## finais em melhor de três. Aqui a corrida tem uma volta e meia (são três) e as quartas saem em uma corrida só.

const SAIDA := VOLTA * 1.5
const LANCE := 200.0
const NOMES := {"q": "QUARTAS DE FINAL", "s": "SEMIFINAL", "f": "FINAL", "b": "DISPUTA DO BRONZE"}

var tempos: Array = []             # 200 m lançados de cada um
var ordem: Array = []              # índices pelo tempo
var fase := "200"
var rival := 1
var chave := {}                    # fase -> rival
var vit := [0, 0]
var corrida := 0
var larguei := 0                   # quem saiu por dentro (0 eu, 1 rival)
var rel := 0.0                     # relógio do estado
var t200 := -1.0
var t100 := -1.0
var quem_ganhou := -1
var margem := 0.0
var fim_da_corrida := 0.0
var surpl: Array = [{}, {}]
var linha := [-1.0, -1.0]          # raia de cada um quando o sprint começou
var empurra := [0.0, 0.0]
var punido := -1
var log_fases: Array = []
var fotos := false
var _bal := 0.0


func _setup() -> void:
	_palco()
	for i in people.size():
		var cor := Person.col(people[i]["pais"], 0)
		var r := ciclista(ath[i], cor, cor if i % 2 else Color.WHITE)
		var c: Ciclo = r["c"]
		c.corpo("velocista", fem, _meio(dom(i, "sprint")), _meio(dom(i, "resist_vel")), _meio(dom(i, "aceleracao")))
		# marcha: relação leve arranca antes, pesada rende na reta
		c.dev *= 1.0 + 0.035 * athlete_plan(i)
		c.s = -float(i) * 2.3 - 1.0
		c.x = 0.9
		r["i"] = i
		tempos.append(99.0)
		_veste(r, 0.0)


## Numa chave de velocistas as pernas são parecidas: decide quem lança na hora e na linha certas.
static func _meio(x: float) -> float:
	return 0.70 + (x - 0.70) * 0.45


func _play() -> void:
	for i in people.size():
		if i != me:
			tempos[i] = _lancado_sim(i)
	_prepara_200()


func _so(quais: Array) -> void:
	for i in gr.size():
		(gr[i]["n"] as Node3D).visible = i in quais


# ------------------------------------------------------------------ 200 metros lançados

func _prepara_200() -> void:
	fase = "200"
	state = "lancado"
	t200 = -1.0
	t100 = -1.0
	rel = 0.0
	_so([me])
	var c: Ciclo = gr[me]["c"]
	c.w = c.w1
	c.s = -450.0
	c.x = 4.0
	c.v = 9.0
	c.lado = 0.0
	_corta()
	hud.say("200 METROS LANÇADOS", "Ganhe velocidade no alto e mergulhe na linha branca", Hud.GOLD, 2.4)
	Miolo.conta(miolo, 2)


## O rival faz a mesma tomada de tempo com as mesmas contas: muda a hora do mergulho e o capricho na linha.
func _lancado_sim(i: int) -> float:
	var c := Ciclo.new()
	c.corpo("velocista", fem, _meio(dom(i, "sprint")), _meio(dom(i, "resist_vel")), _meio(dom(i, "aceleracao")))
	c.dev *= 1.0 + 0.035 * athlete_plan(i)
	var capricho := clampf(dom(i, "posicao"), 0.2, 1.05)
	var ini := 318.0 + rng.randfn(0.0, 48.0 * (1.25 - capricho))
	var merg := 228.0 + rng.randfn(0.0, 34.0 * (1.25 - capricho))
	var fio := 0.32 + absf(rng.randfn(0.0, 1.3 * (1.2 - capricho)))
	c.s = -450.0
	c.x = 4.0
	c.v = 9.0
	var u := 0.0
	var dt := 1.0 / 30.0
	while c.s < 0.0:
		var antes := c.s
		c.lado = clampf(((6.2 if -c.s > merg else fio) - c.x) * 2.0, -lateral(c.v), 1.2)
		c.anda(dt, c.pede(13.0) if -c.s > ini else 99999.0)
		if c.s > -LANCE:
			u += dt if antes > -LANCE else dt * (c.s + LANCE) / (c.s - antes)
	return snappedf(u - c.s / c.v, 0.001)


func _tick_200(dt: float) -> void:
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	_comanda(r)
	var antes := c.s
	c.abrigo = 0.0
	c.anda(dt, r["quer"], r["freia"])
	_borda(c)
	if t200 < 0.0 and c.s >= -LANCE:
		t200 = (c.s + LANCE) / maxf(c.v, 1.0)
		Sfx.play("bipe")
		note("abre os 200 m a %.1f km/h" % (c.v * 3.6))
		hud.pop("%s km/h" % Sport.num(c.v * 3.6, 1), Hud.GOLD)
	elif t200 >= 0.0 and state == "lancado":
		t200 += dt
		if antes < -100.0 and c.s >= -100.0:
			t100 = t200
			hud.pop("100 m em %s" % Sport.num(t100, 3), Hud.WHITE)
	if state == "lancado" and c.s >= 0.0:
		tempos[me] = snappedf(t200 - c.s / maxf(c.v, 1.0), 0.001)
		note("200 m em %.3f" % tempos[me])
		state = "quadro"
		rel = 0.0
		ordem = range(people.size())
		ordem.sort_custom(func(a: int, b: int) -> bool: return tempos[a] < tempos[b])
		var pos: int = ordem.find(me) + 1
		hud.say(Sport.num(tempos[me], 3), "%dº tempo" % pos, Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)
		cheer(0.9 if pos <= 2 else 0.5)
		_monta_chave()
	elif state == "quadro":
		r["quer"] = 0.0
		r["sprint"] = 0.0
		c.lado = 0.4
		if rel > 5.2:
			_abre("q")


## 1º contra 8º, 2º contra 7º e assim por diante. Os outros duelos saem dos tempos, com o dia de cada um.
func _monta_chave() -> void:
	var n := ordem.size()
	var pares: Array = []
	for k in n / 2:
		pares.append([ordem[k], ordem[n - 1 - k]])
	var vence := {}
	var meu := 0
	for k in pares.size():
		if me in pares[k]:
			meu = k
			chave["q"] = pares[k][0] if pares[k][1] == me else pares[k][1]
		else:
			vence[k] = _duelo(pares[k][0], pares[k][1])
	# cruzamento: vencedor do 1 com o do 4, do 2 com o do 3
	var outro: int = pares.size() - 1 - meu
	chave["s"] = vence.get(outro, chave["q"])
	var lado_de_la: Array = []
	for k in pares.size():
		if k != meu and k != outro:
			lado_de_la.append(vence[k])
	if lado_de_la.size() == 2:
		var f := _duelo(lado_de_la[0], lado_de_la[1])
		chave["f"] = f
		chave["b"] = lado_de_la[1] if f == lado_de_la[0] else lado_de_la[0]
	else:
		chave["f"] = chave["s"]
		chave["b"] = chave["s"]


func _duelo(a: int, b: int) -> int:
	var va := -float(tempos[a]) * 2.2 + dom(a, "frieza") * 0.5 + rng.randfn(0.0, 0.35)
	var vb := -float(tempos[b]) * 2.2 + dom(b, "frieza") * 0.5 + rng.randfn(0.0, 0.35)
	return a if va >= vb else b


# ------------------------------------------------------------------ os duelos

func _abre(f: String) -> void:
	fase = f
	rival = int(chave[f])
	vit = [0, 0]
	corrida = 0
	larguei = 0 if rng.randf() < 0.5 else 1
	_larga_corrida()


func precisa() -> int:
	return 1 if fase == "q" else 2


func _larga_corrida() -> void:
	corrida += 1
	if corrida == 3:
		larguei = 0 if rng.randf() < 0.5 else 1
	elif corrida == 2:
		larguei = 1 - larguei
	state = "largada"
	rel = 0.0
	quem_ganhou = -1
	punido = -1
	linha = [-1.0, -1.0]
	empurra = [0.0, 0.0]
	_so([me, rival])
	for k in 2:
		var i := me if k == 0 else rival
		var r: Dictionary = gr[i]
		var c: Ciclo = r["c"]
		c.w = c.w1 * (1.0 - 0.055 * (corrida - 1) * (1.35 - dom(i, "resist_vel")))
		c.s = -SAIDA - 0.3
		c.x = 0.75 if (k == 0) == (larguei == 0) else 2.1
		c.v = 0.0
		c.lado = 0.0
		c.abrigo = 0.0
		r["fim_t"] = -1.0
		r["sprint"] = 0.0
		r["stand"] = 0.0
		r["tomba"] = 0.0
		r["guid"] = 0.0
		surpl[k] = {"n": 0, "t": 0.0, "eq": 0.0, "on": false, "aviso": false}
		_plano(r, k)
	decisivo = 0.5 if fase in ["q", "s"] else 0.85
	var nome := str(NOMES[fase])
	if etapa.has("nome") and not bool(etapa.get("final", true)):
		nome = str(etapa["nome"]).to_upper()
	hud.say(nome, ("Corrida %d   ·   " % corrida if precisa() > 1 else "Corrida única   ·   ") + ("você puxa por dentro" if larguei == 0 else "%s puxa por dentro" % people[rival]["sobrenome"]), Hud.GOLD, 2.2)
	Miolo.conta(miolo, 2)
	_corta()
	report.begin(self)


## A cabeça para esta corrida: de onde lança, se gosta da frente, se tenta o surplace.
func _plano(r: Dictionary, k: int) -> void:
	var i := int(r["i"])
	var d := decide(i, {"resta": 1.0, "placar": (vit[k] - vit[1 - k]) * 0.6})
	var longo := clampf(0.5 + 1.6 * (dom(i, "resist_vel") - dom(i, "aceleracao")), 0.0, 1.0)
	r["lanca"] = lerpf(152.0, 232.0, longo) + rng.randfn(0.0, 16.0)
	r["frente"] = clampf(0.30 + 0.5 * float(d["agr"]) + rng.randfn(0.0, 0.18), 0.0, 1.0) > 0.62
	r["surpresa"] = 268.0 + rng.randf() * 30.0 if rng.randf() < 0.10 + 0.22 * float(d["risco"]) else -1.0
	r["parar"] = rng.randf() < 0.20 + 0.45 * dom(i, "frieza") and corrida != 2
	r["reage"] = lerpf(0.62, 0.20, clampf(0.5 * float(d["ler"]) + 0.5 * dom(i, "posicao"), 0.0, 1.0)) * byd(1.35, 1.0, 0.82)
	r["passa"] = lerpf(48.0, 92.0, clampf(dom(i, "vacuo") + rng.randfn(0.0, 0.16), 0.0, 1.0))
	r["bote"] = rng.randfn(16.0, 12.0) * (0.5 + float(d["agr"]))
	r["mao"] = rng.randfn(0.0, 0.16) * (1.3 - dom(i, "posicao"))
	r["viu"] = -1.0
	r["foi"] = false
	r["ataque"] = -1.0


func _corta() -> void:
	_cams(true)
	cam.cut(cam.pos, cam.at, cam.zoom)


func _tick(dt: float) -> void:
	rel += dt
	match state:
		"lancado", "quadro":
			_tick_200(dt)
		"largada":
			if rel > 1.5:
				state = "prova"
				rel = 0.0
				Sfx.play("apito", 0.7)
		"prova", "chegada":
			_tick_corrida(dt)
	for r in gr:
		if (r["n"] as Node3D).visible:
			_veste(r, dt)
	_cams(false)
	_ronco((gr[me]["c"] as Ciclo).v)


func _tick_corrida(dt: float) -> void:
	var eu: Dictionary = gr[me]
	var ele: Dictionary = gr[rival]
	var par: Array = [eu, ele]
	if state == "prova":
		_comanda(eu)
		_pensa(ele, eu, 1)
		_obrigacao()
	else:
		for r: Dictionary in par:
			r["quer"] = 0.0
			r["sprint"] = 0.0
			r["freia"] = 0.0
			_vai_para(r, 1.2 + 1.3 * float(r["i"] == rival), 0.6)
			(r["c"] as Ciclo).lado *= 0.5
	for k in 2:
		_equilibra(par[k], k, dt)
	var antes := [(eu["c"] as Ciclo).s, (ele["c"] as Ciclo).s]
	for k in 2:
		var c: Ciclo = par[k]["c"]
		var o: Ciclo = par[1 - k]["c"]
		c.abrigo = Ciclo.roda(o.s - c.s, absf(o.x - c.x)) * (0.92 + 0.14 * dom(int(par[k]["i"]), "vacuo")) * smoothstep(3.0, 9.0, o.v)
		var quer := float(par[k]["quer"])
		var freia := float(par[k]["freia"])
		# colado na roda da frente, quem vem atrás só acompanha
		var dist := o.s - c.s
		if dist > 0.0 and dist < 2.25 and absf(o.x - c.x) < 0.56 and c.v > o.v - 0.1:
			quer = minf(quer, c.pede(o.v) if dist > 1.95 else 0.0)
			freia = maxf(freia, clampf((1.98 - dist) * 900.0 + (c.v - o.v) * 260.0, 0.0, 700.0))
		c.anda(dt, quer, freia)
	_lado_a_lado(par, dt)
	if OS.has_environment("DBGV") and Engine.get_physics_frames() >= 0 and int(rel * 60.0) % 45 == 0:
		var e: Ciclo = eu["c"]
		var z: Ciclo = ele["c"]
		print("   %.1f eu d%.0f v%.1f x%.1f w%.2f ab%.2f sp%d | ele d%.0f v%.1f x%.1f w%.2f ab%.2f sp%d | %s" % [rel, -e.s, e.v, e.x, e.folego(), e.abrigo, int(eu["sprint"]), -z.s, z.v, z.x, z.folego(), z.abrigo, int(ele["sprint"]), "larguei" if larguei == 0 else "ele larga"])
	for k in 2:
		_borda(par[k]["c"])
	if state == "prova":
		_lances(par)
		for k in 2:
			var c: Ciclo = par[k]["c"]
			if c.s >= 0.0 and quem_ganhou < 0:
				var o: Ciclo = par[1 - k]["c"]
				# os dois podem cruzar no mesmo passo: vale quem passou antes
				var tk := c.s / maxf(c.v, 1.0)
				var to := o.s / maxf(o.v, 1.0)
				quem_ganhou = k if tk >= to else 1 - k
				margem = absf(tk - to)
				_fecha_corrida(par)
				break
	else:
		fim_da_corrida += dt
		slow = 0.35 if fotos and fim_da_corrida < 0.35 else 1.0
		if fim_da_corrida > 3.4:
			_proxima()


## Quem larga por dentro puxa até a linha de perseguição do outro lado, a menos que o passem.
func _obrigacao() -> void:
	var c: Ciclo = gr[me if larguei == 0 else rival]["c"]
	if larguei == 0 and -c.s > SAIDA - 125.0 and c.v < 2.4 and rel > 2.6 and int(rel * 60.0) % 150 == 0:
		hud.pop("VOCÊ PUXA ATÉ A LINHA VERMELHA", Hud.GOLD)


## Surplace: parado em cima da bicicleta. O equilíbrio foge para um lado e precisa ser corrigido; quem perde sai na frente.
func _equilibra(r: Dictionary, k: int, dt: float) -> void:
	var c: Ciclo = r["c"]
	var q: Dictionary = surpl[k]
	var pode := state == "prova" and int(q["n"]) <= 2
	var parado := c.v < 0.85 and pode and rel > 1.2 and float(r["quer"]) <= c.pede(maxf(c.v, 0.4)) + 1.0
	if parado and not bool(q["on"]):
		q["on"] = true
		q["n"] = int(q["n"]) + 1
		q["t"] = 0.0
		q["eq"] = 0.12 * (1.0 if rng.randf() < 0.5 else -1.0)
		q["max"] = 1.6 + 8.0 * clampf(dom(int(r["i"]), "frieza") * rng.randf_range(0.45, 1.1), 0.1, 1.0)
		if k == 0:
			hud.pop("SURPLACE", Hud.TEAL)
			note("surplace")
			cheer(0.45)
	if bool(q["on"]):
		q["t"] = float(q["t"]) + dt
		var tt := float(q["t"])
		c.v = minf(c.v, 0.12)
		var foge := (0.9 + 0.10 * tt) * float(q["eq"]) + 0.55 * sin(tt * 2.3 + float(int(r["i"]) * 2)) + 0.30 * sin(tt * 5.1)
		var maos := Ctl.dir.x * 2.3 * ease_k() if k == 0 else (-float(q["eq"]) * 2.6 if tt < float(q["max"]) else 0.0)
		q["eq"] = float(q["eq"]) + (foge + maos) * dt * 0.9
		if k == 0:
			c.lado = 0.0
		r["tomba"] = float(q["eq"]) * 0.10
		r["guid"] = lerpf(float(r["guid"]), -0.42 - 0.25 * float(q["eq"]), 0.12)
		var caiu := absf(float(q["eq"])) > 1.0
		if caiu:
			c.v = 2.2
			if k == 0:
				hud.pop("PERDEU O EQUILÍBRIO", Hud.CORAL)
			elif int(q["n"]) <= 2:
				hud.pop("%s NÃO SEGUROU" % str(people[rival]["sobrenome"]).to_upper(), Hud.TEAL)
		elif tt > 12.0 and _na_frente(k):
			# trinta segundos na regra; aqui doze. O juiz manda o da frente seguir.
			c.v = 2.4
			hud.pop("JUIZ: SIGA" if k == 0 else "JUIZ MANDA O RIVAL SEGUIR", Hud.GOLD)
			Sfx.play("apito", 0.6)
			caiu = true
		if caiu or not parado and c.v > 0.05 and float(r["quer"]) > 60.0:
			q["on"] = false
	else:
		r["tomba"] = lerpf(float(r["tomba"]), 0.0, 0.08)
		r["guid"] = lerpf(float(r["guid"]), 0.0, 0.10)


func _na_frente(k: int) -> bool:
	var a: Ciclo = gr[me if k == 0 else rival]["c"]
	var b: Ciclo = gr[rival if k == 0 else me]["c"]
	return a.s > b.s


## Lançou: pegou velocidade de sprint ou passou da linha dos 200 m. Daí em diante cada um segura a sua linha.
func _lances(par: Array) -> void:
	for k in 2:
		var c: Ciclo = par[k]["c"]
		if float(linha[k]) < 0.0 and (-c.s <= LANCE or float(par[k]["sprint"]) > 0.5 and c.v > 11.0):
			linha[k] = c.x
			if -c.s > 60.0 and float(linha[1 - k]) < 0.0:
				note("%s lança a %d m" % ["eu" if k == 0 else "rival", int(-c.s)])
				hud.pop("SPRINT!" if k == 0 else "%s LANÇOU!" % str(people[rival]["sobrenome"]).to_upper(), Hud.GOLD if k == 0 else Hud.CORAL)
				cheer(0.6)
	if -(par[0]["c"] as Ciclo).s < 252.0 and corrida != int(miolo.get("sino", 0)):
		miolo["sino"] = corrida
		Sfx.play("sino")
		Miolo.conta(miolo, 1)


## Dois corpos não ocupam a mesma tábua. No sprint, quem sai da própria linha em cima do outro perde a corrida.
func _lado_a_lado(par: Array, dt: float) -> void:
	var a: Ciclo = par[0]["c"]
	var b: Ciclo = par[1]["c"]
	var ds := absf(a.s - b.s)
	var dx := b.x - a.x
	var perto := ds < 1.85
	if perto and absf(dx) < 0.60:
		var sg := signf(dx) if dx != 0.0 else 1.0
		var falta := 0.60 - absf(dx)
		# quem está no corredor dos velocistas não cede; fora dele dividem
		var culpa := 0 if a.lado * sg > 0.12 and a.lado * sg > -b.lado * sg + 0.1 else (1 if -b.lado * sg > 0.12 else -1)
		var ka := 0.5
		if a.x < 0.9 and a.x < b.x:
			ka = 0.12
		elif b.x < 0.9 and b.x < a.x:
			ka = 0.88
		a.x -= sg * falta * ka
		b.x += sg * falta * (1.0 - ka)
		if state == "prova" and culpa >= 0 and float(linha[culpa]) >= 0.0 and minf(a.v, b.v) > 9.0:
			empurra[culpa] = float(empurra[culpa]) + dt
			if culpa == 0 and float(empurra[0]) > 0.10 and float(empurra[0]) - dt <= 0.10:
				hud.pop("SEGURE A SUA LINHA", Hud.CORAL)
				cam.shake = 0.25
			if float(empurra[culpa]) > 0.55 * (ease_k() if culpa == 0 else 1.0) and punido < 0:
				punido = culpa
		a.lado *= 0.5
		b.lado *= 0.5


func _fecha_corrida(par: Array) -> void:
	state = "chegada"
	fim_da_corrida = 0.0
	fotos = margem < 0.035 and Sport.draw_anim
	var linhas := quem_ganhou
	if punido >= 0 and quem_ganhou == punido:
		quem_ganhou = 1 - punido
	vit[quem_ganhou] = int(vit[quem_ganhou]) + 1
	for k in 2:
		par[k]["fim_t"] = 0.0
		par[k]["nota"] = 1.0 if k == quem_ganhou else -0.6
	var txt := "por %s s" % Sport.num(margem, 3)
	if linhas != quem_ganhou:
		txt = "Desvio de linha: %s" % ("você foi desclassificado da corrida" if punido == 0 else "rival desclassificado da corrida")
	note("%s vence %s (%d a %d)" % ["eu" if quem_ganhou == 0 else "rival", txt, vit[0], vit[1]])
	hud.say(("FOTO: " if fotos else "") + ("VITÓRIA" if quem_ganhou == 0 else "DERROTA"), txt, Hud.GOLD if quem_ganhou == 0 else Hud.CORAL, 2.4)
	cheer(1.0 if quem_ganhou == 0 else 0.5)


func _proxima() -> void:
	fotos = false
	slow = 1.0
	if int(vit[0]) < precisa() and int(vit[1]) < precisa():
		_larga_corrida()
		return
	var ganhei := int(vit[0]) > int(vit[1])
	log_fases.append([fase, ganhei, "%d a %d" % vit])
	match fase:
		"q":
			if ganhei:
				_abre("s")
				return
		"s":
			_abre("f" if ganhei else "b")
			return
	state = "fim"
	_resultado(ganhei)


func _resultado(ganhei: bool) -> void:
	var lugar: Array = []
	match fase:
		"f": lugar = ([me, rival] if ganhei else [rival, me]) + _bronze(chave["s"], chave["b"])
		"b": lugar = _final(chave["s"], chave["f"]) + ([me, rival] if ganhei else [rival, me])
		_:
			lugar = _final(chave["f"], chave["s"] if chave["s"] != rival else rival) + _bronze(chave["b"], rival)
	var vistos: Array = []
	for i: int in lugar:
		if not i in vistos:
			vistos.append(i)
	# quem caiu nas quartas fica pelo tempo dos 200 m
	for i: int in ordem:
		if not i in vistos:
			vistos.append(i)
	var rows: Array = []
	for k in vistos.size():
		rows.append({"p": people[vistos[k]], "valor": float(k + 1), "txt": ["Ouro", "Prata", "Bronze"][k] if k < 3 else "200 m %s" % Sport.num(tempos[vistos[k]], 3)})
	Sfx.stop_loops()
	finish(rows, 0.8)


func _final(a: int, b: int) -> Array:
	return [a, b] if _duelo(a, b) == a else [b, a]


func _bronze(a: int, b: int) -> Array:
	return _final(a, b)


# ------------------------------------------------------------------ a cabeça do velocista (rival e robô)

func _pensa(r: Dictionary, o_: Dictionary, k: int) -> void:
	var c: Ciclo = r["c"]
	var o: Ciclo = o_["c"]
	var d := -c.s
	var atras := o.s - c.s                    # > 0: o outro está na frente
	var q: Dictionary = surpl[k]
	var foi := bool(r["foi"])
	# o outro disparou? percebe depois do tempo de reação; quem puxa vê mais tarde
	var disparou := float(o_["sprint"]) > 0.5 and o.v > c.v + 0.4 or o.v > c.v + 2.4 and o.v > 9.0
	if disparou and float(r["viu"]) < 0.0:
		r["viu"] = t + float(r["reage"]) * (1.45 if atras < -1.0 else 1.0)
	if not foi:
		var hora := d < float(r["lanca"]) + (0.0 if atras < 0.0 else float(r["bote"])) or d < float(r["surpresa"]) and d < 300.0 and atras > -1.0
		if hora or float(r["viu"]) > 0.0 and t > float(r["viu"]) or d < 135.0:
			foi = true
			r["foi"] = true
	if foi:
		_sprinta(r, o, atras, d)
		return
	if bool(q["on"]):
		# parado: espera o outro passar ou o tempo acabar
		r["quer"] = 0.0
		r["freia"] = 0.0
		if atras > 1.2 or float(q["t"]) > float(q["max"]) + 1.0:
			_mantem(r, 5.0, 1.4)
		return
	var ritmo := lerpf(7.3, 11.4, smoothstep(300.0, 205.0, d))
	if atras > 0.0:
		# atrás: fica acima e a uma distância que permita embalar na roda
		var espaco := lerpf(2.5, 3.6, smoothstep(300.0, 220.0, d))
		_mantem(r, clampf(o.v + (atras - espaco) * 0.7, 0.0, 14.0), 1.3)
		_vai_para(r, clampf(o.x + 1.1, 1.6, 5.2))
		if bool(r["frente"]) and d < 330.0 and d > 232.0 and o.v < 7.0:
			_mantem(r, o.v + 2.6, 1.5)
			_vai_para(r, clampf(o.x + 1.0, 1.2, 5.0))
	else:
		var obrigado := d > SAIDA - 125.0 and larguei == k
		if bool(r["parar"]) and not obrigado and d < 250.0 + 12.0 and d > 205.0 and int(q["n"]) < 2 and atras > -5.0 and not bool(r["frente"]):
			_mantem(r, 0.0)
			r["quer"] = 0.0
			_vai_para(r, 1.4)
			return
		_mantem(r, ritmo, 0.8)
		_vai_para(r, lerpf(1.2, 3.8, smoothstep(330.0, 225.0, d)))


func _sprinta(r: Dictionary, o: Ciclo, atras: float, d: float) -> void:
	var c: Ciclo = r["c"]
	r["sprint"] = 1.0
	r["freia"] = 0.0
	r["quer"] = 99999.0
	var mao := float(r["mao"])
	if atras > 0.4 and atras < 14.0:
		if d > float(r["passa"]) and (atras > 2.6 or c.v < o.v + 2.2):
			# guarda a força na roda até a hora de sair
			_vai_para(r, o.x + mao, 2.4)
			if atras < 2.5:
				r["quer"] = maxf(c.pede(o.v + (atras - 2.05) * 1.2), 0.0)
			return
		if atras < 3.2 or c.v > o.v + 0.6 and atras < 6.0:
			_vai_para(r, maxf(o.x + 0.86 + absf(mao), c.x if c.x > o.x + 0.8 and c.x < o.x + 1.6 else 0.0), 2.4)
			return
		_vai_para(r, o.x + mao, 1.8)
		return
	# na frente ou lado a lado: desce para o corredor se ele estiver livre, senão segura a linha
	var livre := absf(atras) > 2.6 or o.x > c.x
	if livre and not (absf(atras) < 2.3 and o.x < c.x):
		_vai_para(r, 0.42 + absf(mao), 1.8)
	else:
		_vai_para(r, maxf(c.x, o.x + 0.70), 1.6)


# ------------------------------------------------------------------ tela

func _cams(_corte: bool) -> void:
	var c: Ciclo = gr[me]["c"]
	if state in ["lancado", "quadro"] or fase == "200":
		if state == "quadro":
			_de_dentro(c.s, c.x, 9.0, 2.2, 40.0)
			return
		_persegue(c.s, c.x, 7.4, 2.8, 8.0, 48.0 + 5.0 * float(gr[me]["stand"]))
		return
	var o: Ciclo = gr[rival]["c"]
	var gap := o.s - c.s
	if state == "largada":
		var plano := Venues.velo_xf(c.s, 1.5)
		var b := Transform3D(Basis(Vector3.UP, atan2(plano.basis.z.x, plano.basis.z.z)), plano.origin)
		cam.to(b * Vector3(3.2, 1.9, 6.4), b * Vector3(0, 0.9, 0), 42, 3.0)
		return
	if state in ["chegada", "fim"]:
		var g: Ciclo = gr[me if quem_ganhou == 0 else rival]["c"]
		_de_dentro(g.s + 1.0, g.x, 9.5, 1.9, 36.0)
		return
	if c.v < 1.6 and rel > 1.5 and absf(gap) < 9.0:
		# gato e rato quase parado: de dentro, com os dois no quadro
		_de_dentro(c.s + clampf(gap, -6.0, 6.0) * 0.5, (c.x + o.x) * 0.5, 8.6 + absf(gap) * 0.5, 2.0, 40.0)
		return
	# quem vem atrás aparece no quadro: a câmera recua quando você puxa
	var recuo := clampf(-gap + 3.6, 0.0, 8.0) if gap < 0.5 and gap > -9.0 else 0.0
	_persegue(c.s, c.x, 7.2 + recuo, 2.7 + recuo * 0.16, 7.0 - recuo * 0.4, 46.0 + 6.0 * float(gr[me]["stand"]))


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	if fase == "200":
		if state == "lancado":
			h.clock(Sport.num(maxf(t200, 0.0), 2) if t200 > 0.0 else "200 m", "abre em %d m" % int(maxf(0.0, -c.s - LANCE)) if t200 < 0.0 else "faltam %d m" % int(-c.s))
			_painel(h, r)
			h.hint("{up} pedala   ·   {left}{right} desce e sobe a curva   ·   segure {a} no sprint", h.H - 46, 23)
		else:
			_quadro(h)
		return
	h.score(people[me], people[rival], str(vit[0]), str(vit[1]), "%d m" % int(maxf(0.0, -c.s)) if state == "prova" else ("%dª" % corrida), str(NOMES.get(fase, "")).capitalize() + (" · melhor de três" if precisa() > 1 else ""))
	if state != "prova":
		return
	var o: Ciclo = gr[rival]["c"]
	_desenha_mapa(h, Vector2(h.W - 170, 196), 118.0, [[o.s, Person.col(people[rival]["pais"], 0), 8.0], [c.s, Hud.GOLD, 9.0]], VOLTA - LANCE)
	_painel(h, r)
	var q: Dictionary = surpl[0]
	if bool(q.get("on", false)):
		# o nível do equilíbrio
		var y := h.H * 0.60
		h.slab(Rect2(h.W * 0.5 - 170, y - 34, 340, 68), Color(Hud.NAVY, 0.86), 18)
		h.bar(Rect2(h.W * 0.5 - 140, y - 4, 280, 16), 0.0, Hud.TEAL)
		var e := clampf(float(q["eq"]), -1.0, 1.0)
		h.draw_circle(Vector2(h.W * 0.5 + e * 140.0, y + 4), 13, Hud.TEAL if absf(e) < 0.55 else Hud.CORAL, true, -1, true)
		h.text(Vector2(h.W * 0.5, y - 18), "Equilíbrio  %s s" % Sport.num(12.0 - float(q["t"]), 0), 20, Hud.WHITE, "texto_forte")
	h.hint("{up} pedala   ·   {down} segura   ·   {left}{right} linha   ·   segure {a} no sprint", h.H - 46, 23)


func _painel(h: Hud, r: Dictionary) -> void:
	var c: Ciclo = r["c"]
	var y := h.H - 138.0
	var x := h.W * 0.5 - 330.0
	h.slab(Rect2(x - 30, y - 34, 720, 78), Color(Hud.NAVY, 0.84), 20)
	h.bar(Rect2(x, y + 8, 290, 20), c.folego(), Hud.TEAL if c.folego() > 0.35 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Pernas")
	h.text(Vector2(x + 392, y + 12), "%d" % int(c.v * 3.6), 46, Hud.WHITE, "numero")
	h.text(Vector2(x + 452, y + 20), "km/h", 19, Hud.DIM.lightened(0.3), "texto_forte", -1)
	h.text(Vector2(x + 560, y + 2), "%d rpm" % int(c.cadencia()), 21, Hud.WHITE, "texto_forte", -1)
	h.text(Vector2(x + 560, y + 26), "%s m de altura" % Sport.num(Ciclo.altura(c.s, c.x), 1), 18, Hud.DIM.lightened(0.3), "texto", -1)
	if c.abrigo > 0.06:
		h.text(Vector2(h.W * 0.5, y - 58), "NA RODA  −%d%% DE AR" % roundi(c.abrigo * 100.0), 27, Hud.TEAL, "destaque", 0, 6)


func _quadro(h: Hud) -> void:
	var rows: Array = []
	for i: int in ordem:
		rows.append({"p": people[i], "txt": Sport.num(tempos[i], 3)})
	h.board("200 m lançados", rows, 48.0, 48.0, 8, 420.0)
	h.clock(Sport.num(tempos[me], 3), "recorde mundial " + Sport.num(float(ev["p"].get("rm200", 8.857)), 3))


# ------------------------------------------------------------------ robô

func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	if gr.is_empty():
		return
	var r: Dictionary = gr[me]
	var c: Ciclo = r["c"]
	if state == "lancado":
		var d := -c.s
		Ctl.bot_btn["a"] = d < 324.0
		Ctl.bot_dir.y = 0.55 if c.v < 13.0 else 0.0
		Ctl.bot_dir.x = clampf(((6.2 if d > 227.0 else 0.35) - c.x) * 1.5, -1, 1)
		return
	if state != "prova":
		return
	# pensa com a mesma cabeça do rival e traduz em botões
	var ghost := {"quer": r["quer"], "freia": r["freia"], "sprint": r["sprint"], "lado": c.lado}
	_pensa(r, gr[rival], 0)
	var quer := float(r["quer"])
	var lado := c.lado
	var tudo := float(r["sprint"]) > 0.5
	r["quer"] = ghost["quer"]
	r["freia"] = ghost["freia"]
	r["sprint"] = ghost["sprint"]
	c.lado = ghost["lado"]
	if tudo and quer > 5000.0:
		Ctl.bot_btn["a"] = true
	elif quer > c.pede(c.v) + 25.0:
		Ctl.bot_dir.y = clampf(((quer / c.cp) - 0.4) / 3.4, 0.18, 1.0) if c.v > 4.0 else 1.0
	elif quer < c.pede(c.v) - 25.0 or quer <= 0.0 and c.v > 0.1:
		Ctl.bot_dir.y = -0.7 if c.v > 0.5 else 0.0
	Ctl.bot_dir.x = clampf((float(ghost["lado"]) + (lado - float(ghost["lado"])) * 5.0) / maxf(lateral(c.v), 0.1), -1, 1)
	if bool(surpl[0].get("on", false)):
		_bal = clampf(-float(surpl[0]["eq"]) * 2.2, -1, 1)
		Ctl.bot_dir = Vector2(_bal, 0)
		if float(surpl[0]["t"]) > float(surpl[0]["max"]) or (gr[rival]["c"] as Ciclo).s > c.s + 1.2:
			Ctl.bot_dir.y = 0.7
