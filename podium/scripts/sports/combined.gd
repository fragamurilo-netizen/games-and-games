class_name Combined
extends Sport
## Decatlo e heptatlo: dez ou sete provas inteiras, uma depois da outra, somadas pela tabela oficial.
##
## Pontos (World Athletics, tabela das combinadas): corrida = a·(b − T)^c em segundos; salto = a·(M − b)^c em
## centímetros; lançamento = a·(M − b)^c em metros; sempre sem a fração.
## Cada atleta tem um nível por prova, tirado dos atributos (velocista, saltador, lançador, fundista), e um cansaço só,
## que passa de uma prova para a outra: cada tentativa gasta, o intervalo e a noite devolvem. O jogador e os rivais
## usam a mesma conta. Encurtado: três tentativas nos saltos e lançamentos, sarrafo que sobe de 6 em 6 cm (15 na vara)
## até a altura de corte e pela metade depois, e o miolo dos 1500 m acelerado na transmissão.

## k chave; abc coeficientes; un "s" corrida, "cm" salto, "m" lançamento; f faixa [força 0,35, força 1]; at atributos que
## contam; g cansaço por tentativa; ceu hora do dia.
const DEC := [
	{"k": "100m", "nome": "100 m rasos", "curto": "100 m", "script": "race_track", "mod": "velocidade", "abc": [25.4347, 18.0, 1.81], "un": "s", "f": [11.32, 10.34], "p": {"dist": 100}, "at": {"vel_max": 1.0}, "g": 0.13, "ceu": "manha"},
	{"k": "distancia", "nome": "Salto em distância", "curto": "Distância", "script": "field_jump", "mod": "distancia", "abc": [0.14354, 220.0, 1.4], "un": "cm", "f": [6.92, 7.98], "p": {"tipo": "distancia"}, "at": {"impulsao": 0.6, "vel_max": 0.4}, "g": 0.05, "ceu": "manha"},
	{"k": "peso", "nome": "Arremesso de peso", "curto": "Peso", "script": "field_throw", "mod": "arremesso", "abc": [51.39, 1.5, 1.05], "un": "m", "f": [13.1, 16.6], "p": {"tipo": "peso"}, "max": 16.7, "at": {"explosao": 1.0}, "g": 0.038, "ceu": "dia"},
	{"k": "altura", "nome": "Salto em altura", "curto": "Altura", "script": "field_jump", "mod": "altura", "abc": [0.8465, 75.0, 1.42], "un": "cm", "f": [1.93, 2.15], "p": {"tipo": "altura", "inicio": 1.81, "passo": 0.06, "afina": 1.99}, "at": {"impulsao": 0.5, "curva_salto": 0.5}, "g": 0.024, "ceu": "tarde"},
	{"k": "400m", "nome": "400 m rasos", "curto": "400 m", "script": "race_track", "mod": "velocidade_curva", "abc": [1.53775, 82.0, 1.81], "un": "s", "f": [50.1, 46.6], "p": {"dist": 400}, "at": {"resist_vel": 0.7, "vel_max": 0.3}, "g": 0.40, "ceu": "noite"},
	{"k": "110mb", "nome": "110 m com barreiras", "curto": "110 m b.", "script": "race_track", "mod": "barreiras", "abc": [5.74352, 28.5, 1.92], "un": "s", "f": [14.95, 13.62], "p": {"dist": 110, "barreiras": 10}, "at": {"ataque_barreira": 0.6, "vel_max": 0.4}, "g": 0.16, "ceu": "manha"},
	{"k": "disco", "nome": "Lançamento de disco", "curto": "Disco", "script": "field_throw", "mod": "arremesso", "abc": [12.91, 4.0, 1.1], "un": "m", "f": [39.5, 52.5], "p": {"tipo": "disco"}, "max": 54.0, "at": {"explosao": 0.5, "soltura": 0.5}, "g": 0.045, "ceu": "manha"},
	{"k": "vara", "nome": "Salto com vara", "curto": "Vara", "script": "field_jump", "mod": "vara", "abc": [0.2797, 100.0, 1.35], "un": "cm", "f": [4.45, 5.40], "p": {"tipo": "vara", "inicio": 4.25, "passo": 0.2, "afina": 4.84}, "at": {"encaixe": 0.7, "vel_max": 0.3}, "g": 0.03, "ceu": "dia"},
	{"k": "dardo", "nome": "Lançamento de dardo", "curto": "Dardo", "script": "field_throw", "mod": "dardo", "abc": [10.14, 7.0, 1.08], "un": "m", "f": [51.0, 71.5], "p": {"tipo": "dardo"}, "max": 76.0, "at": {"soltura": 0.75, "explosao": 0.25}, "g": 0.05, "ceu": "tarde"},
	{"k": "1500m", "nome": "1500 m", "curto": "1500 m", "script": "race_run", "mod": "meio_fundo", "abc": [0.03768, 480.0, 1.85], "un": "s", "f": [285.0, 248.0], "p": {"tipo": "1500", "cfg": {"W": 9.0, "fim": 420.0, "momentos": 1}, "animo": 1.0}, "at": {"resistencia": 1.0}, "g": 0.0, "ceu": "noite"},
]
const HEP := [
	{"k": "100mb", "nome": "100 m com barreiras", "curto": "100 m b.", "script": "race_track", "mod": "barreiras", "abc": [9.23076, 26.7, 1.835], "un": "s", "f": [13.98, 12.78], "p": {"dist": 100, "barreiras": 10}, "at": {"ataque_barreira": 0.6, "vel_max": 0.4}, "g": 0.15, "ceu": "manha"},
	{"k": "altura", "nome": "Salto em altura", "curto": "Altura", "script": "field_jump", "mod": "altura", "abc": [1.84523, 75.0, 1.348], "un": "cm", "f": [1.69, 1.91], "p": {"tipo": "altura", "inicio": 1.56, "passo": 0.06, "afina": 1.74}, "at": {"impulsao": 0.5, "curva_salto": 0.5}, "g": 0.024, "ceu": "dia"},
	{"k": "peso", "nome": "Arremesso de peso", "curto": "Peso", "script": "field_throw", "mod": "arremesso", "abc": [56.0211, 1.5, 1.05], "un": "m", "f": [11.9, 15.6], "p": {"tipo": "peso"}, "max": 15.9, "at": {"explosao": 1.0}, "g": 0.038, "ceu": "tarde"},
	{"k": "200m", "nome": "200 m rasos", "curto": "200 m", "script": "race_track", "mod": "velocidade_curva", "abc": [4.99087, 42.5, 1.81], "un": "s", "f": [25.35, 23.05], "p": {"dist": 200}, "at": {"vel_max": 0.6, "resist_vel": 0.4}, "g": 0.26, "ceu": "noite"},
	{"k": "distancia", "nome": "Salto em distância", "curto": "Distância", "script": "field_jump", "mod": "distancia", "abc": [0.188807, 210.0, 1.41], "un": "cm", "f": [5.88, 6.82], "p": {"tipo": "distancia"}, "at": {"impulsao": 0.6, "vel_max": 0.4}, "g": 0.05, "ceu": "manha"},
	{"k": "dardo", "nome": "Lançamento de dardo", "curto": "Dardo", "script": "field_throw", "mod": "dardo", "abc": [15.9803, 3.8, 1.04], "un": "m", "f": [37.0, 54.5], "p": {"tipo": "dardo"}, "max": 58.0, "at": {"soltura": 0.75, "explosao": 0.25}, "g": 0.05, "ceu": "tarde"},
	{"k": "800m", "nome": "800 m rasos", "curto": "800 m", "script": "race_run", "mod": "meio_fundo", "abc": [0.11193, 254.0, 1.88], "un": "s", "f": [138.0, 122.5], "p": {"tipo": "800", "animo": 1.0}, "at": {"resistencia": 0.8, "resist_vel": 0.2}, "g": 0.0, "ceu": "noite"},
]
const HELP := {
	"race_track": ["Alterne {left} {right} no ritmo e reaja ao tiro com {a}.", "Aqui o adversário é a tabela: cada centésimo vale pontos."],
	"barreiras": ["Alterne {left} {right} e ataque a barreira com {a} na hora certa.", "Derrubar custa tempo e pontos."],
	"volta": ["{up}{down} regulam o esforço: dose as pernas, elas servem para as próximas provas.", "Quem chega morto aqui paga na prova seguinte."],
	"distancia": ["Alterne {left} {right}, {a} no último passo e segure para subir.", "Três tentativas: garanta uma marca, depois arrisque. {x} passa a vez."],
	"altura": ["Alterne {left} {right}, {a} no ponto e segure meio segundo.", "Cada 3 cm valem uns 28 pontos. Encerrar cedo poupa as pernas."],
	"vara": ["Alterne {left} {right}, {a} encaixa, {a} de novo no alto.", "Três falhas na primeira altura são zero ponto."],
	"peso": ["Marque o ritmo do giro e segure {a} até o ângulo certo.", "Depois de soltar, {a} para firmar os pés no círculo."],
	"disco": ["Marque o ritmo do giro e segure {a} até o ângulo certo.", "Depois de soltar, {a} para firmar os pés no círculo."],
	"dardo": ["Alterne {left} {right}, segure {a} perto da linha e solte na faixa verde.", "Uma marca segura primeiro: queimar as três é zero ponto."],
	"race_run": ["{up}{down} esforço, {b} abriga-se atrás de alguém, segure {a} para atacar.", "O painel mostra quantos segundos decidem cada lugar no pódio."],
}
## Escolha entre uma prova e outra: [nome, explicação, cansaço, rendimento na próxima].
const PREPARO := [
	["SOLTAR AS PERNAS", "Trote e alongamento: recupera um pouco e chega pronto.", -0.06, 0.0],
	["AQUECER FORTE", "Rende mais na próxima prova, mas gasta corpo.", 0.05, 0.045],
	["MASSAGEM E GELO", "Recupera bastante, só que entra frio na próxima.", -0.15, -0.035],
]
const RECORDE := {"m": 9126, "f": 7291}

var cur: Sport
var evs: Array = []
var stage := 0
var first := 0
var pts: Array = []                # soma de cada um
var pp: Array = []                 # pontos por prova, por atleta
var mk: Array = []                 # marca por prova, por atleta (texto)
var fad := PackedFloat32Array()    # cansaço que passa de uma prova para a outra
var bon := PackedFloat32Array()    # rendimento da preparação para a próxima prova
var alma := PackedFloat32Array()   # dia de cada um nesta prova
var mode := "etapa"                # etapa, placar, troca, fim
var mode_t := 0.0
var prep := 0
var _cast := -1
var _pronto := false
var _era: Array = []               # colocação antes da prova, para as setas
var _n := 0                        # tentativas do jogador já vistas
var _b := -1.0                     # melhor marca do jogador já anunciada
var _conta: Array = []             # a conta do pódio na última prova
var _conta_t := 0.0


func setup(p_ev: Dictionary, p_people: Array, p_hud: Hud, sd := 0) -> void:
	super.setup(p_ev, p_people, p_hud, sd)
	cine.cala = true               # cada prova tem a sua própria transmissão
	evs = HEP if str(ev.get("sexo", "m")) == "f" else DEC
	fad.resize(people.size())
	bon.resize(people.size())
	alma.resize(people.size())
	for i in people.size():
		pts.append(0)
		pp.append([])
		mk.append([])
		_era.append(i + 1)
	# conferência: ETAPA=5 começa pela sexta prova, com pontos de mentira nas anteriores
	first = clampi(int(OS.get_environment("ETAPA")), 0, evs.size() - 1) if OS.has_environment("ETAPA") else 0
	for k in first:
		for i in people.size():
			var f: Array = evs[k]["f"]
			_soma(i, lerpf(float(f[0]), float(f[1]), clampf((_nivel(i, evs[k]) - 0.35) / 0.65 + rng.randfn(-0.05, 0.08), 0.0, 1.0)), evs[k])
	stage = first
	if first > 0:
		_lugares()
	_make()


# ------------------------------------------------------------------ conta

## Pontos da tabela oficial. m em segundos (corridas) ou metros (campo).
static func pontos(m: float, e: Dictionary) -> int:
	var k: Array = e["abc"]
	var x := 0.0
	match str(e["un"]):
		"s": x = float(k[1]) - m
		"cm": x = roundf(m * 100.0) - float(k[1])
		_: x = m - float(k[1])
	return 0 if m <= 0.0 or x <= 0.0 else int(float(k[0]) * pow(x, float(k[2])))


## Quantos segundos, a mais ou a menos que t, valem d pontos nesta corrida.
static func segundos(t0: float, d: float, e: Dictionary) -> float:
	var k: Array = e["abc"]
	var alvo := maxf(0.0, float(k[0]) * pow(maxf(0.0, float(k[1]) - t0), float(k[2])) + d)
	return t0 - (float(k[1]) - pow(alvo / float(k[0]), 1.0 / float(k[2])))


static func milhar(n: int) -> String:
	return str(n) if n < 1000 else "%d.%03d" % [n / 1000, n % 1000]


func _marca(m: float, e: Dictionary) -> String:
	if m <= 0.0:
		return "sem marca"
	return Sport.fmt_time(m) if str(e["un"]) == "s" else Sport.num(m)


func _soma(i: int, m: float, e: Dictionary) -> void:
	var v := pontos(m, e)
	pts[i] += v
	pp[i].append(v)
	mk[i].append(_marca(m, e))


## Nível de people[i] numa prova, na escala de `forca`: os atributos que ela pede, com as diferenças bem marcadas.
func _nivel(i: int, e: Dictionary) -> float:
	var p: Dictionary = people[i]
	var base := float(p["forca"])
	var x := 0.0
	for k: String in e["at"]:
		x += Atributos.v(p, k) * float(e["at"][k])
	return clampf(base + 1.5 * (x - base), 0.2, 1.05)


## O atleta como especialista da vez: mesma pessoa, força e atributos da prova, com o cansaço que ele já carrega.
func _pessoa(i: int, e: Dictionary) -> Dictionary:
	var p: Dictionary = people[i]
	var q := p.duplicate()
	var f := clampf(_nivel(i, e) + bon[i] + alma[i], 0.15, 1.05)
	q["mod"] = str(e["mod"])
	q["forca_base"] = f
	if p.has("cond"):
		var c: Dictionary = (p["cond"] as Dictionary).duplicate()
		c["fadiga"] = clampf(float(c["fadiga"]) + fad[i], 0.0, 1.0)
		# a forma e a lesão do dia já entraram no nível da prova
		c["forma"] = 0.0
		c["idade"] = 0.0
		c["lesao"] = 0.0
		q["cond"] = c
		var r := RandomNumberGenerator.new()
		r.seed = hash("%s|%s" % [p["semente"], e["k"]])
		var a := {}
		for k: String in Atributos.pesos(str(e["mod"])):
			a[k] = clampf(f + r.randfn(0.0, 0.05), 0.12, 1.12)
		q["atr"] = a
		q["forca"] = clampf(f + Atributos.ajuste(q) - 0.10 * fad[i], 0.15, 1.05)
	else:
		q["forca"] = clampf(f - 0.25 * fad[i], 0.15, 1.05)
	return q


# ------------------------------------------------------------------ provas

func _make() -> void:
	var e: Dictionary = evs[stage]
	var elenco: Array = []
	for i in people.size():
		alma[i] = rng.randfn(0.0, 0.045 * (1.35 - 0.7 * Atributos.v(people[i], "consistencia")))
		elenco.append(_pessoa(i, e))
	var p: Dictionary = (e["p"] as Dictionary).duplicate(true)
	p["faixa"] = (e["f"] as Array).duplicate()
	p["ceu"] = e["ceu"]
	var sc := str(e["script"])
	var ff := float(elenco[me]["forca"]) - 0.65
	var fem := str(ev.get("sexo", "m")) == "f"
	if sc in ["field_jump", "field_throw"]:
		p["tent"] = 2 if int(Save.opt("dur")) == 0 else 3
		p["cena"] = _vizinhos()
		match str(e["k"]):
			"distancia": p["vel"] = (0.938 if not fem else 0.945) * (1.0 + 0.07 * ff)
			"altura": p["sobe"] = (-0.265 if not fem else -0.172) + 0.27 * ff
			"vara": p["sobe"] = -0.92 + 1.0 * ff
			_: p["max"] = float(e["max"]) * (1.0 + 0.24 * ff)
	var tipo := sc
	if sc != "race_run":
		tipo = "barreiras" if p.has("barreiras") else ("volta" if int(p.get("dist", 0)) >= 200 else str(p.get("tipo", sc)))
	var x := {"id": "%s_%s" % [ev["id"], e["k"]], "esporte": ev["esporte"], "prova": e["nome"], "sexo": ev["sexo"], "script": sc, "kit": "atletismo", "mod": e["mod"],
		"corpo": ev.get("corpo", "veloz"), "forte": ev.get("forte", ""), "n": people.size(), "p": p, "un": "s" if e["un"] == "s" else "m", "menor": e["un"] == "s", "ajuda": HELP.get(tipo, HELP["race_track"])}
	cur = (load("res://scripts/sports/%s.gd" % sc) as Script).new()
	cur.dif = dif
	add_child(cur)
	cur.setup(x, elenco, hud, int(rng.randi() % 100000) + 1)
	cur.game_plan = game_plan
	cur.finished.connect(_stage_done)
	if cam != null and is_instance_valid(cam):
		cam.queue_free()
	cam = cur.cam
	_n = 0
	_b = -1.0
	_conta = []
	_conta_t = 0.0


## Quem vale a pena ver em cena: o rival logo acima e o logo abaixo na soma.
func _vizinhos() -> Array:
	var o := _order()
	var k := o.find(me)
	var l: Array = []
	if k > 0:
		l.append(int(o[k - 1]))
	if k + 1 < o.size():
		l.append(int(o[k + 1]))
	return l


func specs() -> Array:
	return cur.specs()


func build() -> void:
	cur.build()


## Marca de cada um na prova em disputa: segundos ou metros, -1 se não tem.
func _agora() -> Array:
	var out: Array = []
	var sc := str(evs[stage]["script"])
	for i in people.size():
		var m := -1.0
		match sc:
			"field_jump", "field_throw":
				if "hs" in cur and i < (cur.hs as Array).size():
					m = float(cur.hs[i]["best"])
				elif i < (cur.marks as Array).size():
					m = float(cur.best(i))
			_:
				if i < (cur.run as Array).size() and float(cur.run[i]["done"]) > 0.0 and not bool(cur.run[i].get("dq", cur.run[i].get("out", false))):
					m = float(cur.run[i]["done"])
		out.append(m if m > 0.0 else -1.0)
	return out


func _stage_done(rows: Array) -> void:
	var e: Dictionary = evs[stage]
	var hv: float = Clima.cansa(0.4)
	_era = _lugares()
	for r: Dictionary in rows:
		var i := cur.index_of(r["p"])
		var m := float(r["valor"])
		var vezes := 1
		if e["un"] == "s":
			if m >= 2000.0:
				m = -1.0           # desclassificado
			else:
				m = ceilf(m * 100.0 - 0.0001) / 100.0
		elif "hs" in cur and not (cur.hs as Array).is_empty():
			m = float(cur.hs[i]["best"])
			vezes = maxi(3, int(cur.attempt)) if i == me else 7
		else:
			vezes = 0
			for v: float in cur.marks[i]:
				vezes += int(v > -1.5)
		_soma(i, m, e)
		fad[i] = clampf(fad[i] + float(e["g"]) * vezes * hv * (1.25 - 0.5 * Atributos.v(people[i], "resistencia")), 0.0, 0.95)
	report.stage_totals.append([str(e["nome"]), "%s  ·  %d pontos" % [mk[me][stage], int(pp[me][stage])]])
	note("prova %d %s: eu %s = %d, soma %d (%dº), corpo %d%%, %s" % [stage + 1, e["k"], mk[me][stage], int(pp[me][stage]), int(pts[me]), _order().find(me) + 1, roundi(100.0 * (1.0 - fad[me])), str(pts)])
	mode = "placar"
	mode_t = 0.0
	Sfx.stop_loops()
	if stage == evs.size() - 1:
		mode = "fim"
		var o := _order()
		var out: Array = []
		for i: int in o:
			out.append({"p": people[i], "valor": pts[i], "txt": milhar(pts[i])})
		finish(out, 4.5 if not Ctl.bot_on else 0.8)
		return
	prep = 2 if fad[me] > 0.40 else 0


func _order() -> Array:
	var o := range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool: return int(pts[a]) > int(pts[b]) if pts[a] != pts[b] else _venceu(a, b))
	return o


## Empate na soma: passa quem fez mais pontos no maior número de provas.
func _venceu(a: int, b: int) -> bool:
	var d := 0
	for k in mini(pp[a].size(), pp[b].size()):
		d += signi(int(pp[a][k]) - int(pp[b][k]))
	return d > 0 if d != 0 else a < b


func _lugares() -> Array:
	var o := _order()
	var l: Array = []
	for i in people.size():
		l.append(o.find(i) + 1)
	return l


## Fim do intervalo: cada um se prepara do seu jeito e o corpo se recupera. Entre os dois dias há uma noite.
func _intervalo() -> void:
	var noite := _vira_dia()
	for i in people.size():
		var k := prep
		if i != me:
			var est := Atributos.estilo(people[i])
			k = 2 if fad[i] > 0.42 - 0.12 * float(est["fecha"]) else (1 if float(est["agr"]) * (1.0 - fad[i]) > 0.48 else 0)
		var rec := 0.75 + 0.5 * Atributos.v(people[i], "recuperacao")
		var x := fad[i]
		if noite:
			x *= 1.0 - 0.62 * minf(rec, 1.25)
		x = x - 0.03 * rec + float(PREPARO[k][2]) * (rec if float(PREPARO[k][2]) < 0.0 else 1.0)
		fad[i] = clampf(x, 0.0, 0.95)
		bon[i] = float(PREPARO[k][3])


## A próxima prova abre o segundo dia? (cinco provas no primeiro dia do decatlo, quatro no do heptatlo)
func _vira_dia() -> bool:
	return stage == (4 if evs.size() == 10 else 3)


func step(dt: float) -> void:
	pt += dt
	mode_t += dt
	match mode:
		"placar":
			cur.step(dt)
			var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if d != 0:
				prep = clampi(prep + d, 0, PREPARO.size() - 1)
				Sfx.play("bipe_fino", 0.5, 1.2)
			if (mode_t > 0.8 and (Ctl.hit("a") or Ctl.hit("ok"))) or (Ctl.bot_on and mode_t > 0.5):
				mode = "troca"
				mode_t = 0.0
				_pronto = false
				_cast = -2
				Sfx.play("ui_ok")
		"troca":
			# um quadro com o aviso na tela; depois os corpos se montam em paralelo enquanto o cartão espera
			if _cast == -2:
				if mode_t > 0.05:
					remove_child(cur)
					cur.queue_free()
					_intervalo()
					stage += 1
					_make()
					_cast = Cast.start(cur.specs())
			elif Cast.ready(_cast) and not _pronto:
				_pronto = true
				Cast.wait(_cast)
				cur.build()
				mode = "etapa"
				mode_t = 0.0
				Ctl.clear()
		_:
			cur.step(dt)
			_segue(dt)
	if phase == "fim":
		_after(dt)
	elif stage == first and cur.phase == "intro":
		phase = "intro"
		destaque = cur.destaque
		destaque_cam = cur.destaque_cam
	else:
		if phase == "intro":
			pt = 0.0
		phase = "play"
		t += dt
	hype = cur.hype


## Acompanha a prova: traduz a marca do jogador em pontos e mantém a conta do pódio na corrida final.
func _segue(dt: float) -> void:
	if cur.phase != "play":
		return
	var e: Dictionary = evs[stage]
	if e["un"] != "s":
		var b := maxf(-1.0, float((_agora()[me])))
		if b > _b + 0.001:
			var v := pontos(b, e)
			var ganho := v - (pontos(_b, e) if _b > 0.0 else 0)
			hud.pop("%s m = %d PONTOS%s" % [Sport.num(b), v, "  (+%d)" % ganho if _b > 0.0 else ""], Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.36))
			_b = b
		return
	_conta_t -= dt
	if stage == evs.size() - 1 and _conta_t <= 0.0:
		_conta_t = 0.5
		_faz_conta()


## Tempo que o ritmo de agora prevê para people[i] na corrida em disputa.
func _previsto(i: int) -> float:
	var r: Dictionary = cur.run[i]
	if float(r["done"]) > 0.0:
		return float(r["done"])
	var f: Array = evs[stage]["f"]
	var plano := lerpf(float(f[0]), float(f[1]), clampf((float(cur.people[i]["forca"]) - 0.35) / 0.6, 0.0, 1.0))
	var L := float(cur.L)
	var d := float(r["d"])
	if d < 60.0 or float(cur.gun) <= 0.0:
		return plano
	var u := d / L
	return lerpf(plano, float(cur.gun) * L / d, smoothstep(0.05, 0.6, u))


## Última prova: soma prevista de cada um e os segundos que separam o jogador de cada lugar do pódio.
func _faz_conta() -> void:
	var e: Dictionary = evs[stage]
	var tv: Array = []
	var tot: Array = []
	for i in people.size():
		var x := _previsto(i)
		tv.append(x)
		tot.append(int(pts[i]) + (0 if bool(cur.run[i].get("out", false)) else pontos(x, e)))
	var o := range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool: return int(tot[a]) > int(tot[b]))
	var k := o.find(me)
	_conta = [k + 1, int(tot[me])]
	var linhas: Array = []
	# o rival mais próximo de quem tomar o lugar e o que pode tomar o do jogador
	for j: int in ([o[k - 1]] if k > 0 else []) + ([o[k + 1]] if k + 1 < o.size() else []) + ([o[0]] if k > 1 else []):
		var dif_pts := int(pts[j]) - int(pts[me])
		# para ficar à frente de j, o jogador precisa chegar este tanto antes dele (negativo: pode chegar depois)
		var s := segundos(float(tv[j]), dif_pts + 1.0, e)
		linhas.append([j, s, float(tv[me]) <= float(tv[j]) - s, o.find(j) + 1])
	_conta.append(linhas)


func no_ar() -> bool:
	return cur != null and is_instance_valid(cur) and cur.cine != null and cur.cine.no_ar()


func help() -> Array:
	return ev.get("ajuda", [])


func _chase() -> Array:
	return []


func _bot(_dt: float) -> void:
	pass


# ------------------------------------------------------------------ grafismo

func _nome() -> String:
	return "HEPTATLO" if evs.size() == 7 else "DECATLO"


func _hud(h: Hud) -> void:
	if mode == "troca":
		_cartao(h)
		return
	if mode == "placar":
		_board(h)
		return
	if mode == "fim":
		_board(h)
		return
	cur._hud(h)
	if cur.phase == "intro":
		if stage > first:
			_apresenta(h)
		return
	if cur.phase == "play":
		_faixa(h)
		if not _conta.is_empty() and stage == evs.size() - 1:
			_podio(h)


## Faixa fixa: prova, soma ao vivo, colocação e pernas.
func _faixa(h: Hud) -> void:
	var e: Dictionary = evs[stage]
	var soma: Array = pts.duplicate()
	var ag := _agora()
	for i in people.size():
		if float(ag[i]) > 0.0:
			soma[i] += pontos(float(ag[i]), e)
	var lugar := 1
	var melhor := 0
	for i in people.size():
		lugar += int(int(soma[i]) > int(soma[me]))
		melhor = maxi(melhor, int(soma[i]))
	var w := 392.0
	var x := h.W - 48.0 - w
	if str(e["script"]) == "race_run":
		return                     # na última prova quem fala é a conta do pódio
	# nas corridas a régua do ritmo ocupa o rodapé até perto da borda: a faixa sobe
	var y := h.H - (300.0 if str(e["script"]) == "race_track" else 176.0)
	h.slab(Rect2(x, y, w, 84), Color(Hud.NAVY, 0.92), 14)
	h.slab(Rect2(x, y, w, 30), Color(Hud.CORAL, 0.96), 14)
	h.text(Vector2(x + 16, y + 16), "%s  ·  PROVA %d DE %d" % [_nome(), stage + 1, evs.size()], 19, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + 16, y + 56), milhar(int(soma[me])), 34, Hud.WHITE, "numero", -1)
	h.text(Vector2(x + 122, y + 57), "%dº ao vivo" % lugar, 21, Hud.GOLD if lugar <= 3 else Hud.WHITE, "texto_forte", -1)
	h.text(Vector2(x + w - 16, y + 48), "líder" if lugar == 1 else "−%d" % (melhor - int(soma[me])), 21, Hud.TEAL if lugar == 1 else Hud.DIM.lightened(0.3), "texto_forte", 1)
	var corpo := 1.0 - fad[me]
	h.draw_rect(Rect2(x + w - 116, y + 66, 100, 7), Color(1, 1, 1, 0.15))
	h.draw_rect(Rect2(x + w - 116, y + 66, 100.0 * corpo, 7), Hud.TEAL if corpo > 0.65 else (Hud.GOLD if corpo > 0.4 else Hud.CORAL))
	h.text(Vector2(x + w - 126, y + 70), "corpo", 16, Hud.DIM.lightened(0.3), "texto", 1)


## A conta do pódio: quantos segundos separam o jogador de cada rival.
func _podio(h: Hud) -> void:
	var l: Array = _conta[2]
	var w := 470.0
	var x := h.W * 0.5 - w * 0.5
	var y := 96.0
	h.slab(Rect2(x, y, w, 34), Color(Hud.CORAL, 0.96), 14)
	h.text(Vector2(x + 16, y + 18), "%s AGORA: %dº, %s PONTOS" % [_nome(), int(_conta[0]), milhar(int(_conta[1]))], 20, Hud.WHITE, "destaque", -1)
	for k in l.size():
		var r: Array = l[k]
		var j := int(r[0])
		var s := float(r[1])
		var yy := y + 36.0 + k * 36.0
		h.rect(Rect2(x, yy, w, 34), Color(Hud.NAVY, 0.88), 4)
		h.draw_rect(Rect2(x, yy, 5, 34), Hud.TEAL if bool(r[2]) else Hud.CORAL)
		h.text(Vector2(x + 24, yy + 18), str(int(r[3])), 20, Hud.GOLD if int(r[3]) <= 3 else Hud.WHITE, "numero")
		h.flag(str(people[j]["pais"]), Rect2(x + 40, yy + 7, 28, 20))
		h.text(Vector2(x + 78, yy + 18), str(people[j]["sobrenome"]), 20, Hud.WHITE, "texto_forte", -1, 0, 150)
		var txt := "chegue %s s antes" % Sport.num(s, 1) if s > 0.05 else ("pode chegar %s s depois" % Sport.num(-s, 1) if s < -0.05 else "chegue na frente")
		h.text(Vector2(x + w - 14, yy + 18), txt, 20, Hud.TEAL if bool(r[2]) else Hud.WHITE, "texto_forte", 1)


func _cartao(h: Hud) -> void:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, 1.0))
	var k := mini(stage + (1 if _cast == -2 else 0), evs.size() - 1)
	h.text(Vector2(h.W * 0.5, h.H * 0.5 - 70), "%s  ·  %s  ·  PROVA %d DE %d" % [_nome(), "SEGUNDO DIA" if k > (4 if evs.size() == 10 else 3) else "PRIMEIRO DIA", k + 1, evs.size()], 28, Hud.GOLD, "texto_forte")
	h.text(Vector2(h.W * 0.5, h.H * 0.5 - 10), str(evs[k]["nome"]).to_upper(), 62, Hud.WHITE, "destaque")
	_trilho(h, h.H * 0.5 + 90.0, k)


## Cartão da prova na entrada: o do jogo só aparece na primeira.
func _apresenta(h: Hud) -> void:
	var x := h.W * 0.5 - 430.0
	var y := h.H * 0.5 - 60.0
	var e: Dictionary = evs[stage]
	h.slab(Rect2(x, y, 860, 84), Color(Hud.CORAL, 0.96), 18)
	h.text(Vector2(h.W * 0.5, y + 26), "PROVA %d DE %d" % [stage + 1, evs.size()], 22, Hud.WHITE, "texto_forte")
	h.text(Vector2(h.W * 0.5, y + 58), str(e["nome"]).to_upper(), 38, Hud.WHITE, "destaque")
	var l: Array = (cur.ev["ajuda"] as Array).duplicate()
	h.rect(Rect2(x, y + 88, 860, 44.0 * (l.size() + 1) + 20.0), Color(Hud.NAVY, 0.92), 10)
	var yy := y + 118.0
	for line: String in l:
		h.hint(line, yy, 23)
		yy += 44.0
	h.text(Vector2(h.W * 0.5, yy), _referencia(e), 22, Hud.GOLD, "texto_forte")
	h.hint("{ok} começar", yy + 60.0, 28)


## O que cada marca vale, para o jogador saber onde está o ganho.
func _referencia(e: Dictionary) -> String:
	var f: Array = e["f"]
	var a := lerpf(float(f[0]), float(f[1]), 0.35)
	var b := lerpf(float(f[0]), float(f[1]), 0.85)
	if e["un"] == "s":
		a = snappedf(a, 1.0 if a > 100.0 else 0.1)
		b = snappedf(b, 1.0 if b > 100.0 else 0.1)
	else:
		a = snappedf(a, 0.05 if a < 10.0 else 0.5)
		b = snappedf(b, 0.05 if b < 10.0 else 0.5)
	return "%s = %d pontos   ·   %s = %d pontos" % [_marca(a, e), pontos(a, e), _marca(b, e), pontos(b, e)]


## Linha das provas com os pontos do jogador em cada uma.
func _trilho(h: Hud, y: float, agora: int) -> void:
	var n := evs.size()
	var w := minf(118.0, 1240.0 / n)
	var x0 := h.W * 0.5 - w * n * 0.5
	for k in n:
		var r := Rect2(x0 + k * w + 3, y, w - 6, 62)
		var feito: bool = k < pp[me].size()
		h.rect(r, Color(Hud.NAVY2, 0.96) if k != agora else Color(Hud.CORAL, 0.96), 6)
		h.text(Vector2(r.get_center().x, y + 18), str(evs[k]["curto"]), 17, Hud.WHITE if feito or k == agora else Hud.DIM, "texto_forte", 0, 0, w - 14)
		if feito:
			var melhor := true
			for i in people.size():
				melhor = melhor and int(pp[i][k]) <= int(pp[me][k])
			h.text(Vector2(r.get_center().x, y + 44), str(pp[me][k]), 25, Hud.GOLD if melhor else Hud.WHITE, "numero")


func _board(h: Hud) -> void:
	var o := _order()
	var fim := mode == "fim"
	var w := 1180.0
	var x := h.W * 0.5 - w * 0.5
	var y := 66.0
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0, 0, 0, 0.55))
	h.slab(Rect2(x, y, w, 62), Color(Hud.CORAL, 0.97), 18)
	h.text(Vector2(x + 26, y + 32), "%s  ·  %s" % [_nome(), "RESULTADO FINAL" if fim else "depois de %d de %d provas" % [stage + 1, evs.size()]], 30, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + w - 26, y + 32), str(evs[stage]["nome"]), 24, Hud.WHITE, "texto_forte", 1)
	var top := int(pts[o[0]])
	var novos := _lugares()
	h.rect(Rect2(x, y + 64, w, 26), Color(Hud.NAVY2, 0.96), 4)
	for c: Array in [["MARCA", 620.0], ["PONTOS", 720.0], ["SOMA", 860.0], ["DO LÍDER", 960.0], ["CORPO", 1150.0]]:
		h.text(Vector2(x + float(c[1]), y + 78), str(c[0]), 15, Hud.DIM.lightened(0.35), "texto_forte", 1)
	y += 26.0
	for k in o.size():
		var i: int = o[k]
		var yy := y + 68.0 + k * 45.0
		var eu := i == me
		var fg := Hud.NAVY if eu else Hud.WHITE
		h.rect(Rect2(x, yy, w, 42), Color(Hud.CHALK, 0.97) if eu else Color(Hud.NAVY, 0.94), 5)
		h.text(Vector2(x + 28, yy + 22), str(k + 1), 26, fg if k > 2 else (Hud.GOLD if not eu else Color("#a8741a")), "numero")
		var sobe := int(_era[i]) - int(novos[i])
		if sobe != 0 and stage > first:
			h.arrow(Vector2(x + 58, yy + 21), "▲" if sobe > 0 else "▼", 8.0, Hud.TEAL if sobe > 0 else Hud.CORAL)
		h.flag(str(people[i]["pais"]), Rect2(x + 78, yy + 9, 36, 24))
		h.text(Vector2(x + 128, yy + 22), Person.full(people[i]), 23, fg, "texto_forte", -1, 0, 330)
		h.text(Vector2(x + 620, yy + 22), str(mk[i][stage]) if mk[i].size() > stage else "", 23, fg, "numero", 1)
		h.text(Vector2(x + 720, yy + 22), "+%d" % int(pp[i][stage]) if pp[i].size() > stage else "", 23, Color("#0d7f74") if eu else Hud.TEAL, "numero", 1)
		h.text(Vector2(x + 860, yy + 22), milhar(int(pts[i])), 28, fg, "numero", 1)
		h.text(Vector2(x + 960, yy + 22), "líder" if k == 0 else "−%d" % (top - int(pts[i])), 20, fg if eu else Hud.DIM.lightened(0.3), "texto_forte", 1)
		# corpo que sobra a cada um: quem vem inteiro ainda ameaça
		var c := 1.0 - fad[i]
		h.draw_rect(Rect2(x + 1000, yy + 17, 150, 8), Color(0.5, 0.5, 0.5, 0.35))
		h.draw_rect(Rect2(x + 1000, yy + 17, 150.0 * c, 8), Hud.TEAL if c > 0.65 else (Hud.GOLD if c > 0.4 else Hud.CORAL))
	var y2 := y + 76.0 + o.size() * 45.0
	_trilho(h, y2, stage + 1 if not fim else -1)
	y2 += 76.0
	if fim:
		return
	var pr := _projecao(me)
	h.text(Vector2(h.W * 0.5, y2 + 10), "Projeção: %s pontos  ·  recorde mundial %s%s" % [milhar(pr), milhar(int(RECORDE[str(ev.get("sexo", "m"))])), _segundos_txt()], 22, Hud.GOLD, "texto_forte", 0, 4)
	y2 += 34.0
	h.text(Vector2(h.W * 0.5, y2 + 10), "ANTES DE %s%s" % [str(evs[stage + 1]["nome"]).to_upper(), "  ·  UMA NOITE DE DESCANSO ATÉ O SEGUNDO DIA" if _vira_dia() else ""], 20, Hud.WHITE, "texto_forte", 0, 4)
	var pw := w / 3.0
	for k in 3:
		var rc := Rect2(x + k * pw + 4, y2 + 28, pw - 8, 88)
		h.rect(rc, Color(Hud.TEAL, 0.95) if k == prep else Color(Hud.NAVY2, 0.95), 8)
		var fg2 := Hud.NAVY if k == prep else Hud.WHITE
		h.text(Vector2(rc.get_center().x, rc.position.y + 22), str(PREPARO[k][0]), 22, fg2, "destaque")
		h.para(Vector2(rc.position.x + 14, rc.position.y + 46), str(PREPARO[k][1]), 16, rc.size.x - 28, fg2)
	h.hint("{left} {right} preparo  ·  {a} próxima prova", h.H - 34, 24)


## Soma provável: o que já fez mais o que o nível dele costuma render no que falta.
func _projecao(i: int) -> int:
	var v := int(pts[i])
	for k in range(pp[i].size(), evs.size()):
		var f: Array = evs[k]["f"]
		v += pontos(lerpf(float(f[0]), float(f[1]), clampf((_nivel(i, evs[k]) - 0.35) / 0.65 - 0.05, 0.0, 1.0)), evs[k])
	return v


## Antes da última corrida: quanto tempo vale a distância para quem está logo na frente ou logo atrás.
func _segundos_txt() -> String:
	if stage != evs.size() - 2:
		return ""
	var o := _order()
	var k := o.find(me)
	var j: int = o[k - 1] if k > 0 else o[1]
	var e: Dictionary = evs[-1]
	var s := absf(segundos(lerpf(float(e["f"][0]), float(e["f"][1]), 0.5), float(int(pts[j]) - int(pts[me])), e))
	return "  ·  %d pontos para %s são %s s nos %s" % [absi(int(pts[j]) - int(pts[me])), str(people[j]["sobrenome"]), Sport.num(s, 1), e["curto"]]
