class_name GymGeral
extends Sport
## Individual geral da ginástica (artística e rítmica): todos os aparelhos em sequência, valendo a soma das notas.
##
## Como na final olímpica, os classificados se dividem em grupos que rodam pelos aparelhos ao mesmo tempo: o do jogador é
## disputado em cena, os outros saem na mesma lógica (sem imagem) enquanto ele se apresenta, e a classificação anda ao vivo.
## Cada ginasta tem um nível por aparelho, tirado dos atributos, e um cansaço só, que passa de um aparelho para o outro:
## série difícil e queda gastam mais. Entre as rotações se escolhe quanto arriscar no próximo aparelho e o que fazer do
## intervalo; a previsão do técnico simula a série do jogador com a mesma física dos rivais.
## Encurtado: três elementos por série (o resto entra na nota de partida pelo valor médio) e um salto sobre a mesa.

const Aereo := preload("res://scripts/sports/air.gd")

## a chave; nome; curto; prova irmã (de onde vêm as regras); at atributos que contam; g cansaço por série.
const APS := {
	"solo": {"nome": "Solo", "curto": "Solo", "at": {"rotacao": 0.4, "aterrissagem": 0.35, "forca": 0.25}, "g": 0.075},
	"cavalo": {"nome": "Cavalo com alças", "curto": "Cavalo", "at": {"equilibrio": 0.6, "execucao": 0.4}, "g": 0.055},
	"argolas": {"nome": "Argolas", "curto": "Argolas", "at": {"forca": 1.0}, "g": 0.07},
	"mesa": {"nome": "Salto sobre a mesa", "curto": "Salto", "at": {"forca": 0.4, "aterrissagem": 0.35, "rotacao": 0.25}, "g": 0.035},
	"simetricas": {"nome": "Barras paralelas", "curto": "Paralelas", "at": {"equilibrio": 0.5, "forca": 0.5}, "g": 0.055},
	"barra": {"nome": "Barra fixa", "curto": "Barra", "at": {"rotacao": 0.6, "frieza": 0.4}, "g": 0.06},
	"paralelas": {"nome": "Paralelas assimétricas", "curto": "Assimétr.", "at": {"rotacao": 0.6, "forca": 0.4}, "g": 0.065},
	"trave": {"nome": "Trave", "curto": "Trave", "at": {"equilibrio": 0.7, "frieza": 0.3}, "g": 0.05},
	"arco": {"nome": "Arco", "curto": "Arco", "at": {"aparelho": 0.5, "flexibilidade": 0.5}, "g": 0.055},
	"bola": {"nome": "Bola", "curto": "Bola", "at": {"equilibrio": 0.6, "artistica": 0.4}, "g": 0.045},
	"macas": {"nome": "Maças", "curto": "Maças", "at": {"aparelho": 0.6, "execucao": 0.4}, "g": 0.055},
	"fita": {"nome": "Fita", "curto": "Fita", "at": {"artistica": 0.5, "aparelho": 0.5}, "g": 0.055},
}
const ORDEM := {"m": ["solo", "cavalo", "argolas", "mesa", "simetricas", "barra"], "f": ["mesa", "paralelas", "trave", "solo"], "r": ["arco", "bola", "macas", "fita"]}
## Escolhas do intervalo: [nome, explicação, cansaço, rendimento no próximo aparelho].
const PREPARO := [
	["AQUECER NO APARELHO", "Entra firme, mas gasta corpo.", 0.05, 0.05],
	["REPASSAR A SÉRIE", "Descansa um pouco e entra ligado.", -0.03, 0.015],
	["DEITAR E GELO", "Recupera bastante, só que entra frio.", -0.14, -0.03],
]
const PLANO := [["SEGURA", "Elementos fáceis, quase sem queda"], ["NORMAL", "O que se treina todo dia"], ["OUSADA", "Nota de partida alta, chegada difícil"]]
const RISCO := [0.15, 0.5, 0.85]

var aps: Array = []                # aparelhos na ordem oficial
var gr: Array = []                 # grupos: listas de índices em people
var meu := 0                       # grupo do jogador
var cur: Sport
var elenco: Array = []             # índices em people de quem está no aparelho com o jogador
var stage := 0
var first := 0
var pts := PackedFloat32Array()
var nt: Array = []                 # por atleta: {aparelho: nota}
var fad := PackedFloat32Array()
var bon := PackedFloat32Array()
var gosto: Array = []              # por atleta: {aparelho: quanto rende a mais ou a menos nele}
var mode := "etapa"                # etapa, placar, troca, fim
var mode_t := 0.0
var plano := 1
var prep := 1
var linha := 0
var _cast := -1
var _pronto := false
var _era: Array = []
var _fila: Array = []              # quem ainda se apresenta nos outros aparelhos: [atleta, aparelho]
var _fila_t := 0.0
var _saiu: Array = []              # últimas notas dos outros aparelhos
var _prev: Dictionary = {}         # previsão do técnico: "plano/preparo" -> [n, soma, quedas]
var _prev_n := 0
var _vivo: Array = []
var _vivo_t := 0.0
var _seco: Dictionary = {}         # esportes sem cena que simulam as séries
var _rng2 := RandomNumberGenerator.new()


func setup(p_ev: Dictionary, p_people: Array, p_hud: Hud, sd := 0) -> void:
	super.setup(p_ev, p_people, p_hud, sd)
	cine.cala = true
	GymPerf.masc = str(ev["sexo"]) == "m"
	aps = ORDEM["r" if str(ev["p"].get("tipo", "")) == "ritmica" else str(ev["sexo"])]
	_rng2.seed = rng.randi()
	fad.resize(people.size())
	bon.resize(people.size())
	pts.resize(people.size())
	for i in people.size():
		nt.append({})
		_era.append(i + 1)
		var r := RandomNumberGenerator.new()
		r.seed = hash("%s|ap" % people[i]["semente"])
		var g := {}
		for a: String in aps:
			g[a] = r.randfn(0.0, 0.035)
		gosto.append(g)
	# grupos pela classificação: os melhores começam juntos no primeiro aparelho da ordem olímpica
	var o := range(people.size())
	var q: Array = []
	for i in people.size():
		q.append(float(people[i]["forca"]) + rng.randfn(0.0, 0.05))
	o.sort_custom(func(a: int, b: int) -> bool: return float(q[a]) > float(q[b]))
	var ng := maxi(1, ceili(people.size() / 6.0))
	for k in ng:
		gr.append([])
	for k in o.size():
		gr[mini(k * ng / o.size(), ng - 1)].append(o[k])
	for k in ng:
		if (gr[k] as Array).has(me):
			meu = k
	# conferência: ETAPA=3 começa pela quarta rotação, com notas simuladas nas anteriores
	first = clampi(int(OS.get_environment("ETAPA")), 0, aps.size() - 1) if OS.has_environment("ETAPA") else 0
	for r in first:
		for i in people.size():
			_anota(i, _ap(i, r), _simula(i, _ap(i, r), -1, fad[i], 0.0))
			fad[i] = clampf(fad[i] + 0.03, 0.0, 0.9)
	stage = first
	if first > 0:
		_era = _lugares()
	_make()


func _exit_tree() -> void:
	for k: String in _seco:
		(_seco[k] as Sport).free()
	_seco = {}
	super._exit_tree()


# ------------------------------------------------------------------ conta

func _grupo(i: int) -> int:
	for k in gr.size():
		if (gr[k] as Array).has(i):
			return k
	return 0


## Aparelho de people[i] na rotação r: cada grupo começa num aparelho e segue a ordem.
func _ap(i: int, r: int) -> String:
	return str(aps[(_grupo(i) * (aps.size() / gr.size() if aps.size() == 4 and gr.size() == 2 else 1) + r) % aps.size()])


## Nível de people[i] num aparelho, na escala de `forca`.
func _nivel(i: int, a: String) -> float:
	var p: Dictionary = people[i]
	var base := float(p["forca"])
	var x := 0.0
	for k: String in APS[a]["at"]:
		x += Atributos.v(p, k) * float(APS[a]["at"][k])
	return clampf(base + 0.55 * (x - base) + float(gosto[i][a]), 0.2, 1.05)


## O atleta naquele aparelho: mesma pessoa, com o cansaço que carrega e o efeito do intervalo.
func _pessoa(i: int, a: String, f: float, b: float) -> Dictionary:
	var p: Dictionary = people[i]
	var q := p.duplicate()
	var alvo := clampf(_nivel(i, a) + b - 0.20 * f, 0.15, 1.05)
	var d := alvo - float(p["forca"])
	q["forca"] = alvo
	if p.has("atr"):
		var at2 := {}
		for k: String in p["atr"]:
			at2[k] = clampf(float(p["atr"][k]) + d, 0.1, 1.12)
		q["atr"] = at2
	return q


## Esporte sem cena que joga as séries dos ausentes: a mesma lógica de quem aparece.
func _banca(a: String) -> Sport:
	if not _seco.has(a):
		var s: Sport = Aereo.new() if a == "mesa" else Routine.new()
		s.ev = _prova(a)
		s.dif = dif
		s.clima = clima
		s.rng.seed = _rng2.randi()
		if s is Aereo:
			(s as Aereo).prepara_seco()
		else:
			(s as Routine).kind = a
			(s as Routine).curta = true
			for j in GymPerf.juizes(a):
				(s as Routine).rigor.append(rng.randfn(0.0, 0.07))
		_seco[a] = s
	return _seco[a]


## Nota de people[i] no aparelho a: {tot, D, falls}. pl força a dificuldade (0 a 2); -1 deixa o atleta decidir.
func _simula(i: int, a: String, pl: int, f: float, b: float) -> Dictionary:
	var s := _banca(a)
	s.people = [_pessoa(i, a, f, b)]
	s.me = 0 if i == me else -1
	s.game_plan = athlete_plan(i)
	s._preferences = PackedFloat32Array([athlete_plan(i)])
	if s is Aereo:
		var v := s as Aereo
		var nivel := float(RISCO[pl]) if pl >= 0 else -1.0
		return v.nota_seca(0, nivel)
	var r := s as Routine
	r.ev["p"]["placar"] = _placar(i)
	r.ev["p"]["resta"] = 1.0 - float(stage) / aps.size()
	var q := r.rival(0, pl)
	q.run_ai()
	return r._row(q)


## Situação de people[i] para a cabeça dele: 1 lidera com folga, -1 longe do pódio.
func _placar(i: int) -> float:
	if stage == 0:
		return 0.0
	var o := _order()
	var ref := pts[o[mini(2, o.size() - 1)]]
	return clampf((pts[i] - ref) / 1.2, -1.0, 1.0)


func _anota(i: int, a: String, r: Dictionary) -> void:
	nt[i][a] = snappedf(float(r["tot"]), 0.001)
	pts[i] = 0.0
	for k: String in nt[i]:
		pts[i] += float(nt[i][k])


## O que a série custa ao corpo: mais difícil e com queda, mais caro. Quem tem força sente menos.
func _custa(i: int, a: String, D: float, quedas: int) -> void:
	var lv := 0.5
	if a != "mesa":
		var d0 := GymPerf.d_of(a, [0, 0, 0, 0, 0, 0], true)
		lv = clampf((D - d0) / maxf(0.1, GymPerf.d_of(a, [2, 2, 2, 2, 2, 2], true) - d0), 0.0, 1.0)
	var res := Atributos.v(people[i], "forca" if (people[i].get("atr", {}) as Dictionary).has("forca") else "execucao")
	fad[i] = clampf(fad[i] + (float(APS[a]["g"]) * (0.7 + 0.9 * lv) + 0.035 * quedas) * (1.3 - 0.5 * res) * 1.25, 0.0, 0.95)


## Cansaço e rendimento depois do intervalo com o preparo k.
func _depois(i: int, k: int) -> Array:
	var rec := 1.0 if not (people[i].get("cond", {}) as Dictionary).has("idade") else clampf(1.0 - 0.15 * float(people[i]["cond"]["idade"]), 0.7, 1.3)
	var x := float(PREPARO[k][2])
	return [clampf(fad[i] - 0.015 + (x * rec if x < 0.0 else x), 0.0, 0.95), float(PREPARO[k][3])]


func _intervalo() -> void:
	for i in people.size():
		var k := prep
		if i != me:
			var est := Atributos.estilo(people[i])
			k = 2 if fad[i] > 0.34 - 0.1 * float(est["fecha"]) else (0 if float(est["agr"]) * (1.0 - fad[i]) > 0.46 else 1)
		var d := _depois(i, k)
		fad[i] = float(d[0])
		bon[i] = float(d[1])


## Nota que se espera de people[i] num aparelho: a média que o aparelho vem dando, puxada pelo nível dele.
func _espera(i: int, a: String) -> float:
	var n := 0
	var m := 0.0
	var l := 0.0
	for j in people.size():
		if nt[j].has(a):
			n += 1
			m += float(nt[j][a])
			l += _nivel(j, a)
	if n == 0:
		m = 13.4 if not GymPerf.RITMICA.has(a) else 26.0
		for j in people.size():
			l += _nivel(j, a) / people.size()
		n = 1
	return m / n + 3.2 * (_nivel(i, a) - l / n)


## Soma provável no fim.
func _projecao(i: int) -> float:
	var v := pts[i]
	for a: String in aps:
		if not nt[i].has(a):
			v += _espera(i, a)
	return v


func _order() -> Array:
	var o := range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool: return pts[a] > pts[b] if absf(pts[a] - pts[b]) > 0.0005 else _venceu(a, b))
	return o


## Empate na soma: vale a soma sem a pior nota.
func _venceu(a: int, b: int) -> bool:
	var s := [0.0, 0.0]
	for k in 2:
		var l: Array = (nt[a if k == 0 else b] as Dictionary).values()
		l.sort()
		for j in range(1, l.size()):
			s[k] += float(l[j])
	return s[0] > s[1] if absf(float(s[0]) - float(s[1])) > 0.0005 else a < b


## Classificação durante a rotação: quem ainda não se apresentou entra com a nota que se espera dele, para comparar iguais.
func _ao_vivo() -> Array:
	var v := PackedFloat32Array()
	for i in people.size():
		var a := _ap(i, stage)
		v.append(pts[i] + (0.0 if nt[i].has(a) else _espera(i, a)))
	var o := range(people.size())
	o.sort_custom(func(a: int, b: int) -> bool: return v[a] > v[b])
	return o


func _lugares() -> Array:
	var o := _order()
	var l: Array = []
	for i in people.size():
		l.append(o.find(i) + 1)
	return l


# ------------------------------------------------------------------ rotações

func _prova(a: String) -> Dictionary:
	var irma := {"solo": "solo_m" if GymPerf.masc else "solo", "cavalo": "cavalo", "argolas": "argolas", "mesa": "salto_m" if GymPerf.masc else "mesa", "simetricas": "paralelas_m",
		"barra": "barra", "paralelas": "paralelas", "trave": "trave", "arco": "arco_r", "bola": "bola_r", "macas": "macas_r", "fita": "fita"}
	var b := Roster.event(str(irma[a]))
	var p: Dictionary = (b["p"] as Dictionary).duplicate(true)
	p["curta"] = true
	p["rodadas"] = 1
	p["plano"] = plano
	return {"id": "%s_%s" % [ev["id"], a], "esporte": ev["esporte"], "prova": APS[a]["nome"], "sexo": ev["sexo"], "script": b["script"], "kit": b["kit"], "corpo": b["corpo"], "forte": b["forte"],
		"mod": b.get("mod", ev.get("mod", "ginastica")), "un": "pontos", "dec": 3, "p": p, "ajuda": b["ajuda"]}


func _make() -> void:
	var a := _ap(me, stage)
	elenco = (gr[meu] as Array).duplicate()
	var gente: Array = []
	for i: int in elenco:
		gente.append(_pessoa(i, a, fad[i], bon[i]))
	var e := _prova(a)
	e["n"] = gente.size()
	e["p"]["folga"] = 1.0 - 0.18 * fad[me] + 1.6 * bon[me]
	e["p"]["placar"] = _placar(me)
	e["p"]["resta"] = 1.0 - float(stage) / aps.size()
	cur = (load("res://scripts/sports/%s.gd" % e["script"]) as Script).new()
	cur.dif = dif
	add_child(cur)
	cur.setup(e, gente, hud, int(rng.randi() % 100000) + 1)
	cur.game_plan = game_plan
	cur.finished.connect(_stage_done)
	if cam != null and is_instance_valid(cam):
		cam.queue_free()
	cam = cur.cam
	_fila = []
	_saiu = []
	_vivo = []
	_fila_t = 5.0
	for i in people.size():
		if not elenco.has(i):
			_fila.append([i, _ap(i, stage)])
	# ordem embaralhada: as notas dos outros aparelhos pingam durante a rotação
	for k in range(_fila.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var x: Array = _fila[k]
		_fila[k] = _fila[j]
		_fila[j] = x


func specs() -> Array:
	return cur.specs()


func build() -> void:
	cur.build()


func _outra_nota() -> void:
	var x: Array = _fila.pop_back()
	var i := int(x[0])
	var a := str(x[1])
	var r := _simula(i, a, -1, fad[i], bon[i])
	_anota(i, a, r)
	_custa(i, a, float(r["D"]), int(r["falls"]))
	_saiu.push_front([i, a, float(nt[i][a])])
	if _saiu.size() > 4:
		_saiu.pop_back()


func _stage_done(rows: Array) -> void:
	var a := _ap(me, stage)
	while not _fila.is_empty():
		_outra_nota()
	for r: Dictionary in rows:
		var i := int(elenco[cur.index_of(r["p"])])
		var quedas := 0
		if cur is Routine:
			var rt := cur as Routine
			quedas = rt.me_v.p.falls if i == me else int((rt.rivals[elenco.find(i)] as Dictionary)["falls"])
		_anota(i, a, {"tot": maxf(0.0, float(r["valor"]))})
		_custa(i, a, float(r.get("D", 0.0)), quedas)
	var lug := _lugares()
	report.stage_totals.append([str(APS[a]["nome"]), "%s  ·  %dº na soma" % [Sport.num(float(nt[me][a]), 3), int(lug[me])]])
	note("rotação %d %s: eu %s, soma %s (%dº), corpo %d%%" % [stage + 1, a, Sport.num(float(nt[me][a]), 3), Sport.num(pts[me], 3), int(lug[me]), roundi(100.0 * (1.0 - fad[me]))])
	mode = "placar"
	mode_t = 0.0
	Sfx.stop_loops()
	if stage == aps.size() - 1:
		mode = "fim"
		var out: Array = []
		for i: int in _order():
			out.append({"p": people[i], "valor": snappedf(pts[i], 0.001), "txt": Sport.num(pts[i], 3)})
		finish(out, 5.0 if not Ctl.bot_on else 0.8)
		return
	_prev = {}
	_prev_n = 0
	plano = 1
	prep = 2 if fad[me] > 0.32 else 1
	linha = 0


## Uma simulação por quadro para a previsão do técnico, sempre na opção marcada até ela ter amostra boa.
func _preve() -> void:
	if _prev_n > 160:
		return
	_prev_n += 1
	var alvo := "%d/%d" % [plano, prep]
	var menos := 99
	for k in 3:
		var c := "%d/%d" % [k, prep]
		var n := int((_prev.get(c, [0]) as Array)[0])
		if n < menos:
			menos = n
			alvo = c
	if menos >= 16:
		return
	var d := _depois(me, prep)
	var r := _simula(me, _ap(me, stage + 1), int(alvo.get_slice("/", 0)), float(d[0]), float(d[1]))
	var v: Array = _prev.get(alvo, [0, 0.0, 0])
	_prev[alvo] = [int(v[0]) + 1, float(v[1]) + float(r["tot"]), int(v[2]) + int(int(r["falls"]) > 0)]


func step(dt: float) -> void:
	pt += dt
	mode_t += dt
	match mode:
		"placar":
			cur.step(dt)
			if (draw_anim or not Ctl.bot_on) and Engine.get_process_frames() % 2 == 0:
				_preve()
			if Ctl.hit("up") or Ctl.hit("down"):
				linha = 1 - linha
				Sfx.play("bipe_fino", 0.5)
			var d := int(Ctl.hit("right")) - int(Ctl.hit("left"))
			if d != 0:
				if linha == 0:
					plano = clampi(plano + d, 0, 2)
				else:
					prep = clampi(prep + d, 0, 2)
				Sfx.play("bipe_fino", 0.5, 1.2)
			if (mode_t > 0.8 and (Ctl.hit("a") or Ctl.hit("ok"))) or (Ctl.bot_on and mode_t > maxf(0.5, float(OS.get_environment("GYM_PLACAR")))):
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
					_era = _lugares()
					_intervalo()
					stage += 1
					_make()
					_cast = Cast.start(cur.specs())
			elif Cast.ready(_cast) and not _pronto and (mode_t > 2.2 or Ctl.bot_on):
				_pronto = true
				Cast.wait(_cast)
				cur.build()
				mode = "etapa"
				mode_t = 0.0
				Ctl.clear()
		"fim":
			cur.step(dt)
		_:
			decisivo = clampf((stage - aps.size() + 3) / 3.0, 0.0, 1.0)
			cur.decisivo = decisivo
			cur.step(dt)
			if cur.phase == "play" and not _fila.is_empty():
				_fila_t -= dt
				if _fila_t <= 0.0:
					_fila_t = 1.7
					_outra_nota()
	if phase == "fim":
		_after(dt)
	elif stage == first and cur.phase == "intro":
		phase = "intro"
		# a ficha da apresentação é a de quem está no aparelho
		destaque = int(elenco[clampi(cur.destaque, 0, elenco.size() - 1)])
		destaque_cam = cur.destaque_cam
	else:
		if phase == "intro":
			pt = 0.0
		phase = "play"
		t += dt
	hype = cur.hype


func no_ar() -> bool:
	return cur != null and is_instance_valid(cur) and cur.cine != null and cur.cine.no_ar()


func help() -> Array:
	return ev.get("ajuda", [])


func comando() -> String:
	return cur.comando() if cur != null and is_instance_valid(cur) else super.comando()


func athlete_of(i: int) -> Athlete:
	var k := elenco.find(i)
	return cur.athlete_of(k) if k >= 0 and cur != null and is_instance_valid(cur) else null


func _chase() -> Array:
	return []


func _bot(_dt: float) -> void:
	pass


# ------------------------------------------------------------------ grafismo

func _nome() -> String:
	return "GERAL DA RÍTMICA" if aps[0] == "arco" else "INDIVIDUAL GERAL"


func _hud(h: Hud) -> void:
	match mode:
		"troca":
			_cartao(h)
			return
		"placar", "fim":
			_board(h)
			return
	cur._hud(h)
	if cur.phase == "intro":
		if stage > first:
			_apresenta(h)
		return
	if cur.phase == "play" or cur.phase == "fim":
		_faixa(h)


## Faixa fixa: rotação, soma, colocação ao vivo, corpo e as notas que saem nos outros aparelhos.
func _faixa(h: Hud) -> void:
	var w := 392.0
	var x := h.W - 48.0 - w
	var y := h.H - 168.0
	if _vivo.is_empty() or t - _vivo_t > 0.4:
		_vivo = _ao_vivo()
		_vivo_t = t
	var o := _vivo
	var lugar := o.find(me) + 1
	h.slab(Rect2(x, y, w, 84), Color(Hud.NAVY, 0.92), 14)
	h.slab(Rect2(x, y, w, 30), Color(Hud.CORAL, 0.96), 14)
	h.text(Vector2(x + 16, y + 16), "%s  ·  ROTAÇÃO %d DE %d" % [_nome(), stage + 1, aps.size()], 19, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + 16, y + 57), Sport.num(pts[me], 3), 32, Hud.WHITE, "numero", -1)
	h.text(Vector2(x + 146, y + 57), "%dº" % lugar, 24, Hud.GOLD if lugar <= 3 else Hud.WHITE, "texto_forte", -1)
	var corpo := 1.0 - fad[me]
	h.text(Vector2(x + w - 126, y + 62), "corpo", 16, Hud.DIM.lightened(0.3), "texto", 1)
	h.draw_rect(Rect2(x + w - 116, y + 58, 100, 7), Color(1, 1, 1, 0.15))
	h.draw_rect(Rect2(x + w - 116, y + 58, 100.0 * corpo, 7), Hud.TEAL if corpo > 0.75 else (Hud.GOLD if corpo > 0.55 else Hud.CORAL))
	if stage == aps.size() - 1:
		_podio(h, x, y, w)
		return
	for k in _saiu.size():
		var s: Array = _saiu[k]
		var yy := y - 38.0 - k * 34.0
		h.slab(Rect2(x, yy, w, 30), Color(Hud.NAVY, 0.88 - 0.16 * k), 10)
		h.flag(str(people[s[0]]["pais"]), Rect2(x + 10, yy + 6, 27, 18))
		h.text(Vector2(x + 46, yy + 16), str(people[s[0]]["sobrenome"]), 18, Hud.WHITE, "texto_forte", -1, 0, 128)
		h.text(Vector2(x + 184, yy + 16), str(APS[s[1]]["curto"]), 17, Hud.DIM.lightened(0.3), "texto_forte", -1)
		h.text(Vector2(x + 316, yy + 16), Sport.num(s[2], 3), 19, Hud.GOLD, "numero", 1)
		h.text(Vector2(x + w - 14, yy + 16), "%dº" % (o.find(int(s[0])) + 1), 18, Hud.WHITE, "texto_forte", 1)


## Última rotação: a nota que falta ao jogador para cada lugar do pódio, contando o que os rivais ainda devem fazer.
func _podio(h: Hud, x: float, y: float, w: float) -> void:
	var l: Array = []
	for i in people.size():
		if i != me:
			l.append([_projecao(i), i])
	l.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var n := mini(3, l.size())
	h.slab(Rect2(x, y - 40.0 - n * 36.0, w, 32), Color(Hud.TEAL, 0.95), 12)
	h.text(Vector2(x + 16, y - 23.0 - n * 36.0), "VOCÊ PRECISA DE", 19, Hud.NAVY, "destaque", -1)
	for k in n:
		var falta := float(l[k][0]) - pts[me] + 0.001
		var i := int(l[k][1])
		var yy := y - 6.0 - (n - k) * 36.0
		h.rect(Rect2(x, yy, w, 34), Color(Hud.NAVY, 0.9), 4)
		h.medal(Vector2(x + 22, yy + 17), k, 11)
		h.text(Vector2(x + 44, yy + 18), Sport.num(maxf(0.0, falta), 3), 23, Hud.GOLD if falta < _espera(me, _ap(me, stage)) + 0.4 else Hud.WHITE, "numero", -1)
		h.text(Vector2(x + w - 14, yy + 18), ("passa %s" if nt[i].size() == aps.size() else "%s ainda se apresenta") % str(people[i]["sobrenome"]), 17, Hud.DIM.lightened(0.3), "texto_forte", 1, 0, 230)


func _cartao(h: Hud) -> void:
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(Hud.NAVY, 1.0))
	var r := mini(stage + (1 if _cast == -2 else 0), aps.size() - 1)
	h.text(Vector2(h.W * 0.5, h.H * 0.5 - 170), "%s  ·  ROTAÇÃO %d DE %d" % [_nome(), r + 1, aps.size()], 28, Hud.GOLD, "texto_forte")
	h.text(Vector2(h.W * 0.5, h.H * 0.5 - 110), str(APS[_ap(me, r)]["nome"]).to_upper(), 62, Hud.WHITE, "destaque")
	_trilho(h, h.H * 0.5 - 40.0, r)
	# para onde vai cada grupo
	var w := 300.0
	var x0 := h.W * 0.5 - w * gr.size() * 0.5
	for k in gr.size():
		var rc := Rect2(x0 + k * w + 6, h.H * 0.5 + 60.0, w - 12, 46.0 + 30.0 * (gr[k] as Array).size())
		h.rect(rc, Color(Hud.NAVY2, 0.96), 8)
		h.text(Vector2(rc.position.x + 16, rc.position.y + 22), str(APS[_ap(int(gr[k][0]), r)]["nome"]), 20, Hud.GOLD if k == meu else Hud.TEAL, "texto_forte", -1, 0, w - 40)
		for j in (gr[k] as Array).size():
			var i := int(gr[k][j])
			var yy := rc.position.y + 52.0 + j * 30.0
			h.flag(str(people[i]["pais"]), Rect2(rc.position.x + 16, yy - 9, 27, 18))
			h.text(Vector2(rc.position.x + 52, yy), str(people[i]["sobrenome"]), 18, Hud.GOLD if i == me else Hud.WHITE, "texto_forte", -1, 0, 130)
			h.text(Vector2(rc.end.x - 14, yy), Sport.num(pts[i], 3), 18, Hud.WHITE, "numero", 1)


## Cartão do aparelho na entrada: o do jogo só aparece no primeiro.
func _apresenta(h: Hud) -> void:
	var x := h.W * 0.5 - 430.0
	var y := h.H * 0.5 - 60.0
	h.slab(Rect2(x, y, 860, 84), Color(Hud.CORAL, 0.96), 18)
	h.text(Vector2(h.W * 0.5, y + 26), "ROTAÇÃO %d DE %d" % [stage + 1, aps.size()], 22, Hud.WHITE, "texto_forte")
	h.text(Vector2(h.W * 0.5, y + 58), str(cur.ev["prova"]).to_upper(), 38, Hud.WHITE, "destaque")
	var l: Array = (cur.ev["ajuda"] as Array).slice(0, 4)
	h.rect(Rect2(x, y + 88, 860, 44.0 * l.size() + 20.0), Color(Hud.NAVY, 0.92), 10)
	var yy := y + 118.0
	for s: String in l:
		h.hint(s, yy, 21)
		yy += 44.0
	h.hint("{ok} começar", yy + 24.0, 28)


## Linha dos aparelhos com a nota do jogador e a colocação dele em cada um.
func _trilho(h: Hud, y: float, agora: int) -> void:
	var n := aps.size()
	var w := 180.0
	var x0 := h.W * 0.5 - w * n * 0.5
	for r in n:
		var a := _ap(me, r)
		var rc := Rect2(x0 + r * w + 3, y, w - 6, 66)
		var feito: bool = nt[me].has(a)
		h.rect(rc, Color(Hud.NAVY2, 0.96) if r != agora else Color(Hud.CORAL, 0.96), 6)
		h.text(Vector2(rc.get_center().x, y + 18), str(APS[a]["curto"]).to_upper(), 17, Hud.WHITE if feito or r == agora else Hud.DIM, "texto_forte", 0, 0, w - 14)
		if feito:
			var pos := 1
			for i in people.size():
				pos += int(float(nt[i].get(a, 0.0)) > float(nt[me][a]))
			h.text(Vector2(rc.get_center().x - 18, y + 46), Sport.num(float(nt[me][a]), 3), 24, Hud.GOLD if pos <= 3 else Hud.WHITE, "numero")
			h.text(Vector2(rc.end.x - 12, y + 47), "%dº" % pos, 17, Hud.GOLD if pos <= 3 else Hud.DIM.lightened(0.3), "texto_forte", 1)


func _board(h: Hud) -> void:
	var o := _order()
	var fim := mode == "fim"
	var w := 1180.0
	var x := h.W * 0.5 - w * 0.5
	var y := 54.0
	h.draw_rect(Rect2(0, 0, h.W, h.H), Color(0, 0, 0, 0.6))
	h.slab(Rect2(x, y, w, 58), Color(Hud.CORAL, 0.97), 18)
	h.text(Vector2(x + 26, y + 30), "%s  ·  %s" % [_nome(), "RESULTADO FINAL" if fim else "depois de %d de %d rotações" % [stage + 1, aps.size()]], 30, Hud.WHITE, "destaque", -1)
	h.text(Vector2(x + w - 330, y + 31), "NESTA ROTAÇÃO", 17, Hud.WHITE, "texto_forte", 1)
	h.text(Vector2(x + w - 200, y + 31), "SOMA", 17, Hud.WHITE, "texto_forte", 1)
	h.text(Vector2(x + w - 26, y + 31), "CORPO", 17, Hud.WHITE, "texto_forte", 1)
	# os primeiros e, se o jogador está longe deles, a vizinhança dele
	var meu_k := o.find(me)
	var ks: Array = range(mini(10, o.size()))
	if meu_k >= 10:
		ks = range(6)
		for k in range(meu_k - 2, mini(meu_k + 2, o.size())):
			ks.append(k)
	var novos := _lugares()
	for r in ks.size():
		var k: int = ks[r]
		var i: int = o[k]
		var yy := y + 63.0 + r * 40.0
		var eu := i == me
		var fg := Hud.NAVY if eu else Hud.WHITE
		h.rect(Rect2(x, yy, w, 38), Color(Hud.CHALK, 0.97) if eu else Color(Hud.NAVY, 0.94), 5)
		h.text(Vector2(x + 28, yy + 20), str(k + 1), 24, fg if k > 2 else (Hud.GOLD if not eu else Color("#a8741a")), "numero")
		var sobe := int(_era[i]) - int(novos[i])
		if sobe != 0 and stage > first:
			h.arrow(Vector2(x + 58, yy + 19), "▲" if sobe > 0 else "▼", 8.0, Hud.TEAL if sobe > 0 else Hud.CORAL)
		h.flag(str(people[i]["pais"]), Rect2(x + 78, yy + 8, 34, 22))
		h.text(Vector2(x + 126, yy + 20), Person.full(people[i]), 22, fg, "texto_forte", -1, 0, 320)
		var a := _ap(i, stage)
		h.text(Vector2(x + 470, yy + 20), str(APS[a]["curto"]), 18, fg if eu else Hud.DIM.lightened(0.3), "texto_forte", -1)
		if nt[i].has(a):
			h.text(Vector2(x + w - 330, yy + 20), Sport.num(float(nt[i][a]), 3), 22, Color("#0d7f74") if eu else Hud.TEAL, "numero", 1)
		h.text(Vector2(x + w - 200, yy + 20), Sport.num(pts[i], 3), 26, fg, "numero", 1)
		var c := 1.0 - fad[i]
		h.draw_rect(Rect2(x + w - 166, yy + 15, 140, 8), Color(0.5, 0.5, 0.5, 0.35))
		h.draw_rect(Rect2(x + w - 166, yy + 15, 140.0 * c, 8), Hud.TEAL if c > 0.75 else (Hud.GOLD if c > 0.55 else Hud.CORAL))
	var y2 := y + 72.0 + ks.size() * 40.0
	_trilho(h, y2, stage + 1 if not fim else -1)
	y2 += 78.0
	if fim:
		return
	var prox := _ap(me, stage + 1)
	var l3 := pts[o[mini(2, o.size() - 1)]]
	h.text(Vector2(h.W * 0.5, y2 + 10), "%s  ·  projeção %s pontos" % ["A %s do pódio" % Sport.num(l3 - pts[me], 3) if meu_k > 2 else ("%s à frente do quarto" % Sport.num(pts[me] - pts[o[mini(3, o.size() - 1)]], 3)), Sport.num(_projecao(me), 1)], 22, Hud.GOLD, "texto_forte", 0, 4)
	y2 += 30.0
	var pw := w / 3.0
	for q in 2:
		h.text(Vector2(x + 4, y2 + 14), "QUANTO ARRISCAR: %s" % str(APS[prox]["nome"]).to_upper() if q == 0 else "O INTERVALO", 19, Hud.GOLD if linha == q else Hud.WHITE, "texto_forte", -1, 4)
		for k in 3:
			var on := k == (plano if q == 0 else prep)
			var rc := Rect2(x + k * pw + 4, y2 + 28, pw - 8, 72)
			h.rect(rc, Color(Hud.TEAL, 0.95) if on else Color(Hud.NAVY2, 0.95), 8)
			if on and linha == q:
				h.frame(rc.grow(3), Hud.GOLD, 3.0, 10)
			var fg2 := Hud.NAVY if on else Hud.WHITE
			var op: Array = PLANO[k] if q == 0 else PREPARO[k]
			if q == 1:
				h.text(Vector2(rc.get_center().x, rc.position.y + 21), str(op[0]), 21, fg2, "destaque")
				h.para(Vector2(rc.position.x + 14, rc.position.y + 45), str(op[1]), 16, rc.size.x - 28, fg2)
				continue
			h.text(Vector2(rc.position.x + 16, rc.position.y + 21), str(op[0]), 21, fg2, "destaque", -1)
			h.text(Vector2(rc.position.x + 16, rc.position.y + 50), str(op[1]), 16, fg2, "texto", -1, 0, pw - 170)
			var v: Array = _prev.get("%d/%d" % [k, prep], [0, 0.0, 0])
			if int(v[0]) >= 4:
				h.text(Vector2(rc.end.x - 14, rc.position.y + 22), "~" + Sport.num(float(v[1]) / int(v[0]), 1), 26, fg2, "numero", 1)
				h.text(Vector2(rc.end.x - 14, rc.position.y + 52), "%d%% de queda" % roundi(100.0 * int(v[2]) / int(v[0])), 16, fg2, "texto_forte", 1)
		y2 += 106.0
	h.hint("{up}{down} linha  ·  {left}{right} opção  ·  {a} próxima rotação", h.H - 30, 22)
