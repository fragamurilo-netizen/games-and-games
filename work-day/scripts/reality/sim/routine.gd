extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
const Presentation := preload("res://scripts/reality/sim/presentation.gd")
const TRAINING := ["treinar", "esteira", "nadar", "alongar"]
const HOME := ["fornada", "servir_bolo", "repor", "cafe_passado", "secar_roupa", "recolher_roupa", "regar", "refeicao", "cozinhar", "lavar_louca", "limpar", "lavar_roupa", "guardar_roupa", "arrumar_cama"]
static var _bank: Dictionary = {}


static func data() -> Dictionary:
	if _bank.is_empty(): _bank = D.read("rotina.json")
	return _bank


static func identity(p: RefCounted, rng: RandomNumberGenerator) -> void:
	var styles: Array = data().ritmos.keys()
	var rhythm: String = styles[rng.randi_range(0, styles.size() - 1)]
	var muscle: float = p.looks.get("musculo", 0.45)
	if p.profissao in ["personal trainer", "lutador de jiu-jitsu", "lutadora de jiu-jitsu"]: rhythm = "atleta"
	elif p.profissao in ["professora de natação", "professor de natação"]: rhythm = "agua"
	elif muscle > 0.69 and rng.randf() < 0.6: rhythm = "academia"
	elif p.t("preguica") > 0.66 and rng.randf() < 0.55: rhythm = "pausa"
	p.bio.treino = rhythm
	p.bio.preferencia = "inventivo" if p.t("flexibilidade") > 0.62 else "palco" if p.t("vaidade") > 0.53 else "pratico" if p.t("organizacao") > 0.45 else "conforto"
	var base: float = data().ritmos[rhythm][1]
	var condition := clampf(rng.randfn(base, 0.083), 0.1, 0.97)
	var age := maxf(0.0, p.idade - 43.0) * 0.0035 * (1.2 - condition)
	for skill: String in ["resistencia", "agilidade", "forca", "equilibrio"]:
		var worth: float = 0.65 * muscle + 0.35 * condition if skill == "forca" else condition
		p.skills[skill] = clampf(lerpf(float(p.skills[skill]), worth, 0.48) - age, 0.06, 0.98)
	if rhythm == "agua": p.skills.natacao = minf(0.98, p.skills.natacao + 0.17)
	p.looks.condicionamento = condition


static func ensure(p: RefCounted) -> Dictionary:
	if not p.habits.is_empty(): return p.habits
	var v: Dictionary = p.looks
	var body: Dictionary = v.get("corpo", {})
	var fit: float = v.get("condicionamento", p.skills.get("resistencia", 0.5))
	var base := {"vigor": fit, "peso": v.get("peso", body.get("gordura", 0.45)), "musculo": v.get("musculo", body.get("musculo", 0.35)),
		"cintura": body.get("cintura", 0.0), "barriga": body.get("barriga", 0.0), "m_bracos": body.get("m_bracos", 0.0)}
	p.habits = {"inicio": base, "hoje": _empty(), "dias": [], "foco": "livre", "estado": "inicio", "vigor": fit,
		"massa": 0.0, "volume": 0.0, "visivel": [0.0, 0.0, fit], "mala": 0, "pronto": -1, "roupa": "", "tarefas": 0}
	return p.habits


static func _empty() -> Dictionary:
	return {"sono": 0.0, "exercicio": 0.0, "forca": 0.0, "refeicoes": 0.0, "casa": 0.0, "pausa": 0.0, "vezes": {}}


static func record(s: RefCounted, p: RefCounted) -> void:
	var a: Dictionary = p.act
	if a.is_empty() or not a.has("ini"): return
	var start: float = a.get("contado", a.ini)
	var end: float = minf(a.ate, s.now)
	var elapsed := end - start
	if elapsed <= 0.0: return
	a.contado = end
	var part := elapsed / maxf(1.0, a.ate - a.ini)
	var logbook: Dictionary = ensure(p).hoje
	match a.id:
		"dormir", "cochilar": logbook.sono += elapsed
		"meditacao", "sofa", "cama_pensando", "sessao", "descanso_rede", "roda_fogo": logbook.pausa += elapsed
		"comer": logbook.refeicoes += part * (0.8 if p.id in s.basic else 1.0)
		"lanche", "beliscar": logbook.refeicoes += part * 0.45
		"treinar":
			logbook.exercicio += elapsed
			logbook.forca += elapsed * (0.34 if p.slot >= 0 and s.space.slots[p.slot].pose == "bicicleta" else 1.0)
		"esteira", "nadar":
			if a.get("boiar", false): logbook.pausa += elapsed
			else: logbook.exercicio += elapsed
		"alongar", "dancar": logbook.exercicio += elapsed * 0.5
	if a.id in HOME: logbook.casa += elapsed


static func daily(s: RefCounted, p: RefCounted) -> void:
	record(s, p)
	var h := ensure(p)
	var d: Dictionary = h.hoje
	d.dia = s.day() - 1
	h.dias.push_front(d)
	if h.dias.size() > 7: h.dias.pop_back()
	h.hoje = _empty()
	var effort := clampf(d.exercicio / 55.0, 0.0, 1.55)
	var nutrition := clampf(d.refeicoes / 3.0, 0.0, 1.0)
	var recovery := clampf((d.sono + minf(36.0, d.pausa * 0.35)) / 430.0, 0.0, 1.0)
	var strain := maxf(0.0, d.exercicio - 100.0) / 180.0
	var repair := clampf(nutrition * recovery - strain * 0.4, 0.0, 1.0)
	h.estado = "intervalo" if strain > 0.34 else "energia" if nutrition < 0.6 else "descanso" if recovery < 0.73 else "equilibrio"
	var target := 0.19 + 0.53 * effort * repair + 0.19 * recovery
	h.vigor = clampf(move_toward(float(h.vigor), target, 0.009), maxf(0.05, h.inicio.vigor - 0.22), minf(0.98, h.inicio.vigor + 0.26))
	var growth := minf(1.0, d.forca / 45.0) * 0.006 * repair + 0.0015 * repair * effort
	h.massa = clampf(h.massa + growth - 0.0011 * (1.1 - repair) - 0.00045, -0.07, 0.15)
	var balance := clampf((d.refeicoes - 3.25) * 0.0018 - 0.00125 * effort, -0.003, 0.003)
	h.volume = clampf(h.volume + balance, -0.13, 0.13)
	if h.estado in ["intervalo", "descanso"]:
		p.fatigue = minf(1.0, p.fatigue + 0.035)
		p.feel(18, 0.1, "sono")
	elif h.estado == "equilibrio":
		p.fatigue = maxf(0.0, p.fatigue - 0.015)
	if absf(h.massa - h.visivel[0]) >= 0.012 or absf(h.volume - h.visivel[1]) >= 0.012 or absf(h.vigor - h.visivel[2]) >= 0.038:
		var base: Dictionary = h.inicio
		var v: Dictionary = p.looks
		var body: Dictionary = v.get("corpo", {})
		v.musculo = clampf(base.musculo + h.massa, 0.0, 1.0)
		v.peso = clampf(base.peso + h.volume, 0.0, 1.0)
		v.condicionamento = h.vigor
		body.musculo = v.musculo
		body.gordura = v.peso
		body.cintura = clampf(base.cintura + h.volume * 0.5, -1.0, 1.0)
		body.barriga = clampf(base.barriga + h.volume * 0.86, -1.0, 1.0)
		body.m_bracos = clampf(base.m_bracos + h.massa * 0.75, -1.0, 1.0)
		v.corpo = body
		h.visivel = [h.massa, h.volume, h.vigor]
		p.fit_seen = p.fit
		p.look_rev += 1


static func wardrobe(s: RefCounted, p: RefCounted, outfit := "") -> String:
	if not outfit in ["", "casual", "festa"]: return outfit
	var h := ensure(p)
	if s.party != "" or outfit == "festa":
		var festival: int = p.st.get("festas", 0)
		return "festa:%d" % posmod(festival + h.mala + int(p.bio.get("preferencia") == "palco"), 4)
	if h.get("manual_ate", -1) > s.now: return h.manual
	var daypart := int(floorf((s.now - 360.0) / 1440.0))
	var dusk := int(s.minute() >= 1020 or s.minute() < 360)
	var slot := daypart * 2 + dusk
	if h.get("turno", -1) != slot:
		h.turno = slot
		var choice := 0
		if slot > 0:
			var style: String = p.bio.get("preferencia", "pratico")
			var rain: float = s.weather().chuva
			if rain > 0.2 or p.emo[16] > 0.55 or style == "conforto": choice = 1
			elif style == "inventivo": choice = 1 + posmod(slot + h.mala, 3)
			elif dusk == 1 and (style == "palco" or p.mood() > 0.24): choice = 2
			else: choice = posmod(daypart + h.mala, 3)
		h.roupa = "casual:%d" % choice if choice else "casual"
	return h.roupa


const OCCASIONS := {"casual": "Dia a dia", "festa": "Festa", "treino": "Treino", "banho": "Piscina", "pijama": "Pijama"}
const BASE := ["casual", "treino", "festa:3", "pijama"]


static func custom_sets(p: RefCounted) -> Array:
	var wardrobe: Dictionary = p.looks.get("armario", {})
	var result := []
	for occasion: String in OCCASIONS:
		var items: Array = wardrobe.get(occasion, [])
		for i in items.size():
			var item: Dictionary = items[i]
			var title := str(item.get("titulo", "")).strip_edges()
			if title == "": title = str(item.get("linha", "")).strip_edges().capitalize()
			var caption := "%s %d" % [OCCASIONS[occasion], i + 1]
			if title != "": caption = title + "   ·   " + caption
			result.append({"nome": caption, "id": "%s:%d" % [occasion, i]})
	return result


static func choose(p: RefCounted, s: RefCounted, variant: int) -> bool:
	if p.busy or not p.in_house() or p.conv >= 0 or not p.act.is_empty() or s.party != "": return false
	if variant < 0: return false
	var h := ensure(p)
	if variant < BASE.size():
		h.manual = BASE[variant]
	else:
		var extra := custom_sets(p)
		var i := variant - BASE.size()
		if i >= extra.size(): return false
		h.manual = extra[i].id
	h.manual_ate = s.now + 180.0
	p.outfit = h.manual
	Presentation.review(s, p, true)
	return true


static func open_task(s: RefCounted) -> void:
	s.flags.erase("mutirao")
	s.flags.erase("festa_hoje")
	for item: Dictionary in s.agenda:
		if item.etapa == "festa" and int(item.abs / 1440.0) + 1 == s.day():
			s.flags.festa_hoje = s.day()
			break
	if not s.cfg.get("mutirao", true) or s.day() % 2 == 0 or s.inside.size() < 3: return
	var index: int = int((s.day() - 1) / 2.0) % data().mutiroes.size()
	var task: Array = data().mutiroes[index]
	var target := clampi(ceili(s.inside.size() * 0.32), 3, 7)
	s.flags.mutirao = {"nome": task[0], "acoes": task[1], "meta": target, "feito": 0, "pessoas": {}, "fim": s.now - s.minute() + 1200.0, "concluido": false}


static func applies(s: RefCounted, p: RefCounted, id: String) -> bool:
	var task: Dictionary = s.flags.get("mutirao", {})
	return not task.is_empty() and not task.concluido and s.now < task.fim and id in task.acoes and not task.pessoas.has(p.id)


static func _contribute(s: RefCounted, p: RefCounted, id: String) -> void:
	if not applies(s, p, id): return
	var group: Dictionary = s.flags.mutirao
	group.pessoas[p.id] = id
	group.feito = group.pessoas.size()
	p.habits.tarefas += 1
	if group.feito < group.meta: return
	group.concluido = true
	var members: Array = group.pessoas.keys()
	members.reverse()
	s.comida_pronta = minf(1.0, s.comida_pronta + 0.5)
	for i: int in s.inside:
		var helper: RefCounted = s.cast[i]
		helper.feel(0, 0.075, "mutirao")
		if i not in members: continue
		var mate: int = members[(members.find(i) + 1) % members.size()]
		s.social.remember(helper, "mutirao", [i, mate], 0.52, 0.47, "carinho", 1.0, -1, {"atividade": group.pessoas[i]}, 0.25, p.room)
		helper.needs[10] = minf(1.0, helper.needs[10] + 0.19)
		for other: int in members:
			if other == i: continue
			helper.radd(other, D.RESP, 0.017 + 0.025 * helper.t("trabalho_grupo"))
			helper.radd(other, D.CONF, 0.015)
		if helper.t("empatia") > 0.6: helper.goal("elogio", mate, "elogiar", 0.62, s.now)
	s.event("mutirao", members, p.room, 0.64, {"meta": group.meta, "feito": group.feito, "nome": group.nome}, false)


static func finish(s: RefCounted, p: RefCounted, id: String, fraction: float) -> void:
	if fraction < 0.65: return
	var h := ensure(p)
	var done: Dictionary = h.hoje.vezes
	done[id] = int(done.get(id, 0)) + 1
	if D.db().ativ_by.get(id, {}).get("rotina", false):
		s.freq[id] = int(s.freq.get(id, 0)) + 1
	match id:
		"meditacao":
			p.emo[16] *= 0.82
			p.emo[3] *= 0.89
		"alongar":
			p.fatigue = maxf(0.0, p.fatigue - 0.025 * fraction)
		"lanche": s.sujeira = minf(1.0, s.sujeira + 0.013)
		"refeicao":
			s.comida_pronta = minf(1.0, s.comida_pronta + 0.33 + p.skills.cozinha * 0.14)
			s.sujeira = minf(1.0, s.sujeira + 0.065)
		"arrumar_cama", "guardar_roupa":
			s.sujeira = maxf(0.0, s.sujeira - 0.035)
			if id == "guardar_roupa": h.mala = (int(h.mala) + 1) % 4
		"cabelo":
			h.penteado_dia = floori((s.now - 360.0) / 1440.0)
			p.feel(7, 0.12 * p.t("vaidade"), "espelho")
		"figurino":
			h.mala = (int(h.mala) + 1) % 4
			h.pronto = s.day()
			p.feel(13, 0.14, "figurino")
			h.erase("turno")
			p.outfit = wardrobe(s, p)
	if id in ["cabelo", "figurino"]: Presentation.review(s, p, true)
	_contribute(s, p, id)


static func bonus(s: RefCounted, p: RefCounted, id: String) -> float:
	var h: Dictionary = p.habits
	var d: Dictionary = h.hoje
	var done: Dictionary = d.vezes
	var focus: String = h.foco
	var choice := 0.0
	if id in HOME:
		if applies(s, p, id):
			choice += 0.23 + 0.22 * p.t("trabalho_grupo") + 0.18 * p.t("nec_aprovacao") - 0.24 * p.t("preguica")
		if focus == "casa": choice += 0.21
	if id in TRAINING or id == "dancar":
		var rhythm: Array = data().ritmos.get(p.bio.get("treino", "leve"), data().ritmos.leve)
		if rhythm[2] == id and d.exercicio < 45.0: choice += 0.13 + 0.12 * h.vigor
		if focus == "treino" and d.exercicio < 65.0: choice += 0.22
		if focus == "descanso" or h.estado == "intervalo" or d.exercicio >= 100.0: choice -= 0.33
	if id in ["meditacao", "cochilar", "sofa"] and (focus == "descanso" or h.estado in ["descanso", "intervalo"]):
		choice += 0.16 if d.pausa < 70.0 else 0.0
	match id:
		"lanche":
			if p.needs[0] > 0.65: choice -= 0.45
			elif s.minute() > 870 and s.minute() < 1080 and not done.has(id): choice += 0.32 + 0.14 * p.t("organizacao")
		"alongar":
			if d.exercicio < 10.0 and s.minute() < 660.0: choice += 0.14 + 0.12 * p.t("matinal")
		"cabelo":
			if done.has("banho") and not done.has(id): choice += 0.18 + 0.22 * p.t("vaidade")
		"refeicao":
			choice += 0.27 - s.comida_pronta * 0.57
		"meditacao":
			choice += 0.39 * p.emo[16] + 0.15 * p.emo[3]
		"figurino":
			if s.minute() > 1010 and s.minute() < 1260 and s.party == "" and s.flags.get("festa_hoje", -1) == s.day():
				choice += 0.26 + 0.2 * p.t("vaidade")
		"arrumar_cama":
			if s.minute() < 640: choice += 0.28
		"guardar_roupa":
			if done.has("lavar_roupa"): choice += 0.48
			elif h.dias.size() > 0 and h.dias[0].vezes.has("lavar_roupa") and not h.dias[0].vezes.has(id): choice += 0.35
			elif s.minute() > 900 and s.minute() < 1050 and d.exercicio > 25.0: choice += 0.17 + 0.18 * p.t("organizacao")
	if done.has(id) and id in ["arrumar_cama", "figurino", "cabelo", "guardar_roupa", "alongar", "meditacao"]: choice -= 0.66
	return choice
