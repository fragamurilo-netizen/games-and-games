extends RefCounted


const D = preload("res://scripts/reality/sim/defs.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const PRIVATE := "nos_dois"
const PAIRED := ["sintonia", "ficando", "leve", "acordo", "namoro", "novo"]
const KISS := ["beijar", "amasso", "beijo_longo"]
var owner: WeakRef
var s: RefCounted:
	get: return owner.get_ref()
var bank: Dictionary


func setup(season: RefCounted) -> void:
	owner = weakref(season)
	bank = D.read("afetos.json")
	var cue: Dictionary = D.db().inter_by.papo.duplicate()
	cue.id = PRIVATE
	cue.nome = bank.nome
	cue.priv = 1.0
	cue.cat = "romance"
	cue.adulto = true
	D.db().inter_by[PRIVATE] = cue


func profile(p: RefCounted) -> String:
	var t: Dictionary = p.traits
	var bond: float = 0.42 * float(t.get("romantismo", 0.5)) + 0.32 * float(t.get("apego", 0.5)) + 0.26 * float(t.get("lealdade", 0.5))
	if float(t.get("guarda_segredo", 0.5)) > 0.62 and float(t.get("nec_atencao", 0.5)) < 0.52: return "reserva"
	if bond > 0.55: return "parceria"
	if 0.65 * float(t.get("impulsividade", 0.5)) + 0.35 * float(t.get("risco", 0.5)) > bond + 0.07: return "livre"
	return "calma"


func phase(p: RefCounted, o: int) -> String:
	if p.partner == o: return "namoro"
	var note: Dictionary = p.affairs.get(o, {})
	if s.now < note.get("tempo", -1): return "pausa"
	if not note.get("fase", "").is_empty(): return note.fase
	if s.social.bond(p.id, o).get("exclusivo", false): return "acordo"
	return "ficando" if p.kissed.has(o) else "inicio"


func _state(p: RefCounted, o: int) -> Dictionary:
	if not p.affairs.has(o):
		p.affairs[o] = {"fase": phase(p, o), "passos": [], "abs": s.now}
	return p.affairs[o]


func _note(p: RefCounted, o: int, text: String, status := "") -> void:
	var m := _state(p, o)
	if status != "": m.fase = status
	m.abs = s.now
	m.passos.append({"dia": s.day(), "texto": text})
	if m.passos.size() > 6: m.passos.pop_front()


func _track(topic: String) -> void:
	var key := "afetos_" + topic
	s.freq[key] = int(s.freq.get(key, 0)) + 1


func public_step(c: Dictionary, a: RefCounted, b: RefCounted) -> void:
	var key: String = c.inter
	if not c.ok and key not in ["terminar", "encerrar_acordo"]: return
	var status := ""
	if key in KISS:
		key = "beijo"
		if a.kissed.get(b.id, 0) > 1:
			if phase(a, b.id) != "novo": return
			key = "retomada"
		if a.partner != b.id: status = "ficando"
	elif key == "flertar":
		if a.kissed.has(b.id) or a.affairs.get(b.id, {}).has("flerte"): return
	elif key == "assumir_casal": status = "namoro"
	elif key == "exclusividade": status = "acordo" if a.partner != b.id else "namoro"
	elif key == "encerrar_acordo": status = "ficando" if a.partner != b.id else "namoro"
	elif key == "terminar": status = "fim"
	else: return
	for q: RefCounted in [a, b]:
		var id: int = b.id if q == a else a.id
		var m := _state(q, id)
		if key == "flertar": m.flerte = s.now
		if key == "terminar":
			m.tempo = s.now + 2880.0
			m.livre = false
			m.erase("incomodo")
			q.limits[id] = maxf(q.limits.get(id, -1), m.tempo)
			q.goals = q.goals.filter(func(g: Dictionary) -> bool: return g.tipo != "romance" or g.alvo != id)
		_note(q, id, bank.registros[key], status)


func has_limit(a: RefCounted, b: RefCounted) -> bool:
	var m: Dictionary = a.affairs.get(b.id, {})
	return m.get("fase", "") in ["amizade", "fim"] or s.now < m.get("tempo", -1)


func linked(p: RefCounted, o: int) -> bool:
	return p.partner == o or p.affairs.get(o, {}).get("fase", "") in PAIRED or (p.kissed.has(o) and not has_limit(p, s.cast[o]))


func notice(p: RefCounted, o: int, source: String, rival := -1) -> void:
	if not linked(p, o) or not s.cfg.get("adulto", true): return
	if rival != -1 and (rival == p.id or rival == o): return
	var m := _state(p, o)
	var current: Dictionary = m.get("incomodo", {})
	if current.get("prazo", 0) > s.now and current.origem in ["urna", "vi"] and source in ["ouvi", "relato"]: return
	var kind := "voto" if rival < 0 else "ciume"
	if s.now - m.get("sinal_" + kind, -10000) < 240.0 and current.get("origem", "") == source: return
	m["sinal_" + kind] = s.now
	m.incomodo = {"tipo": kind, "origem": source, "terceiro": rival, "prazo": s.now + 2880.0}
	_note(p, o, bank.registros[source].format({"terceiro": s.cast[rival].apelido if rival >= 0 else ""}))


func inclination(p: RefCounted, o: int) -> float:
	var r: PackedFloat32Array = p.rel[o]
	var value: float = 0.49 * r[D.ATRA] + 0.18 * r[D.CONF] + 0.13 * r[D.INTI] + 0.14 * r[D.AFIN] + 0.12 * r[D.RECI] + 0.11 * r[D.COMP] + 0.08 * r[D.ADMI]
	value -= 0.43 * r[D.RESS] + 0.25 * r[D.MEDO] + 0.18 * p.emo[3] + 0.09 * p.emo[16]
	var m: Dictionary = p.encounters.get(o, {})
	if m.get("ate", 0) > s.now and not m.adiado: value += 0.08
	if p.taken: value -= 0.32 * p.t("consistencia_moral")
	match profile(p):
		"calma": value += 0.19 * (r[D.CONF] - 0.47)
		"livre": value += 0.12 * (p.t("risco") - 0.32)
		"parceria": value += 0.11 * (r[D.LEAL] + r[D.RESP] - 0.52)
		"reserva": value += 0.1 * (r[D.CRED] - 0.5)
	return value


func split_ballot(p: RefCounted, votes: Dictionary) -> void:
	for o: int in p.affairs:
		var m: Dictionary = p.affairs[o]
		if not m.get("livre", false) or not votes.has(o) or votes[o] == votes[p.id]: continue
		if votes[o] == p.id or votes[p.id] == o or not linked(p, o): continue
		if m.get("votacao", -1) == s.day(): continue
		m.votacao = s.day()
		p.radd(o, D.RESP, 0.055 * p.t("flexibilidade"))
		p.radd(o, D.CONF, 0.04)
		p.feel(15, 0.06, "afetos")
		_note(p, o, bank.registros.apoio)


func vote_bias(p: RefCounted, o: int) -> float:
	if not linked(p, o): return 0.0
	var m: Dictionary = p.affairs.get(o, {})
	var r: PackedFloat32Array = p.rel[o]
	var safe: float = 0.26 + 0.42 * p.t("lealdade") + 0.32 * r[D.CONF] + 0.17 * r[D.INTI]
	if m.get("livre", false): safe *= 0.32
	if p.partner != o: safe *= 0.41 if m.get("fase") != "leve" else 0.15
	if m.get("incomodo", {}).get("prazo", 0) > s.now:
		safe *= 0.35
		safe -= 0.21 * r[D.RESS] + 0.12 * p.t("orgulho")
	return -safe


func _ready(a: RefCounted, b: RefCounted) -> bool:
	if s.finished or s.cer.active or not s.prompt.is_empty() or not s.cfg.get("adulto", true): return false
	if a == b or mini(a.idade, b.idade) < 22 or maxf(a.drunk, b.drunk) > 0.05: return false
	if not CastGen.can_attract(a, b) or not CastGen.can_attract(b, a): return false
	if s.bonds.apart(a, b.id) or s.now < maxf(a.limits.get(b.id, -1), b.limits.get(a.id, -1)): return false
	for p: RefCounted in [a, b]:
		if s.cruise and p.is_player and not p.auto: return false
		if not s.social.available(p) or p.room in ["W", "X", "C"] or p.act.has("dupla"): return false
		if p.act.get("id", "") in s.encounters.BUSY: return false
	return true


func options(a: RefCounted, b: RefCounted) -> Array:
	if not _ready(a, b): return []
	var m: Dictionary = a.affairs.get(b.id, {})
	if m.get("tempo", -1) > s.now or m.get("pausa", -1) > s.now: return []
	var state := phase(a, b.id)
	if state in ["fim", "amizade"]:
		if a.partner >= 0 or b.partner >= 0 or m.get("decidiu", a.id) != a.id: return []
		return ["recomeco"]
	var result := []
	if m.get("incomodo", {}).get("prazo", -1) > s.now: result.append(m.incomodo.tipo)
	if linked(a, b.id):
		if not m.get("livre", false) and s.now - m.get("jogo", -10000) > 2160: result.append("jogo")
		if a.partner in [-1, b.id] and b.partner in [-1, a.id]:
			if m.get("sem_encontro", a.id) == a.id: result.append("encontro")
			if state == "ficando" and not s.social.bond(a.id, b.id).get("exclusivo", false): result.append("leve")
	elif a.partner < 0 and b.partner < 0 and (a.is_player or a.rel[b.id][D.ATRA] > 0.19):
		result.append("interesse")
	return result


func _venue(a: RefCounted, b: RefCounted) -> String:
	for kind: String in ["dancar", "piscina_borda", "sofa"]:
		if not s.encounters.seats(kind, a, b).is_empty(): return kind
	return ""


func _reply(b: RefCounted, o: int, topic: String) -> int:
	var r: PackedFloat32Array = b.rel[o]
	var wish := inclination(b, o)
	var risk: float = b.t("medo_rejeicao") * 0.1 + 0.12 * b.t("inseguranca")
	match topic:
		"interesse", "recomeco":
			if r[D.ATRA] < 0.12 or wish < 0.24: return 2
			if topic == "recomeco": wish += 0.18 * (b.t("perdao") - 0.65) - r[D.RESS] * 0.26
			wish -= risk * 0.55
		"encontro":
			wish += 0.12 * b.t("romantismo") - 0.17 * (1.0 - b.needs[8])
			if r[D.ATRA] < 0.11: return 2
		"leve":
			if profile(b) == "parceria" and b.t("apego") > 0.56: return 2
			wish += 0.17 * b.t("flexibilidade") - 0.28 * b.t("apego")
		"jogo": wish = 0.29 * b.t("ambicao") + 0.35 * b.t("int_estrategica") + 0.28 * r[D.CONF] + 0.2 * b.t("autoconfianca") - 0.13 * r[D.DEPE]
		"voto", "ciume": wish = 0.38 * b.t("empatia") + 0.34 * b.t("sinceridade") + 0.19 * r[D.CONF] + 0.18 * b.t("paciencia") - 0.21 * b.emo[3] - 0.2 * r[D.RESS]
	var score: float = wish + s.rng.randfn(0.0, 0.067)
	return 0 if score > 0.415 else 1 if score > 0.25 else 2


func _line(pool: Array) -> String:
	return pool[s.trng.randi_range(0, pool.size() - 1)]


func start(a: RefCounted, b: RefCounted, topic: String, answer := -1, pending := {}) -> Dictionary:
	if topic not in options(a, b): return {}
	var venue: String = pending.get("lugar", "")
	if topic == "encontro" and venue.is_empty():
		venue = _venue(a, b)
		if venue.is_empty(): return {}
	var cfg: Dictionary = bank.assuntos[topic]
	var ask: String = pending.get("frase", "")
	if ask.is_empty():
		var issue: Dictionary = a.affairs.get(b.id, {}).get("incomodo", {})
		var third: int = issue.get("terceiro", -1)
		var origin: String = bank.causas.get(issue.get("origem", ""), "")
		origin = origin.format({"terceiro": s.cast[third].apelido if third >= 0 else ""})
		ask = _line(cfg.fala).format({"origem": origin, "lugar": bank.locais.get(venue, "")})
	if b.is_player and not b.auto and not s.cruise:
		if answer < 0:
			var replies := []
			for i in cfg.opcoes.size(): replies.append({"id": i, "txt": cfg.opcoes[i]})
			s.ask("afetos", bank.pergunta.format({"nome": a.apelido, "frase": ask}), replies, {"de": a.id, "tema": topic, "frase": ask, "lugar": venue})
			return {}
		if answer >= cfg.opcoes.size(): return {}
	else:
		answer = _reply(b, a.id, topic)
	var lines := [ask, _line(cfg.respostas[answer]), _line(cfg.fim[answer])]
	var cue := {"tema": topic, "resposta": answer, "falas": lines, "lugar": venue}
	return s.social.start(a, b, D.db().inter_by[PRIVATE], {}, {"ok": answer == 0, "afetos": cue, "estilo": 2})


func _gesture(a: RefCounted, b: RefCounted, m: Dictionary, desire: float) -> String:
	var r: PackedFloat32Array = a.rel[b.id]
	var choice := ""
	if a.partner == b.id and r[D.RESS] + 0.51 * r[D.CIUM] > 0.62 + 0.27 * a.t("perdao"):
		choice = "terminar"
	elif desire < 0.4 or a.taken and a.t("consistencia_moral") > 0.58:
		return ""
	elif a.partner == b.id:
		if s.party != "": choice = "danca_lenta"
		elif a.emo[16] < 0.54 and s.minute() > 1200 and a.needs[9] < 0.4: choice = "dividir_coberta"
		elif a.needs[9] < 0.43: choice = "ficar_agarrado"
	elif a.kissed.has(b.id) and m.get("fase") != "novo":
		if m.get("fase") != "leve" and r[D.INTI] > 0.5 and profile(a) != "livre":
			choice = "assumir_casal"
		elif s.party != "": choice = "danca_lenta"
		elif a.needs[9] < 0.58: choice = "carinho"
	elif m.get("encontros", 0) > 0:
		choice = "beijar" if r[D.ATRA] > 0.42 and r[D.INTI] > 0.28 and r[D.RECI] > 0.45 else "flertar"
	elif s.party != "": choice = "danca_lenta"
	if choice == "" or m.get("gesto", -1) > s.now: return ""
	var d: Dictionary = D.db().inter_by[choice]
	if s.social.restricted(a, b, d): return ""
	var context: Dictionary = s.social.context(a, b)
	if not s.social.allowed(d, s.social.vec(a, b, context)): return ""
	return choice


func consider(a: RefCounted) -> bool:
	if s.now < a.recent.get(-701, 0) or not s.cfg.get("adulto", true): return false
	a.recent[-701] = s.now + 85.0 + 55.0 * a.t("paciencia")
	if a.drunk > 0.05 or minf(a.needs[0], a.needs[1]) < 0.25 or a.needs[2] < 0.3 or a.needs[3] < 0.23: return false
	var chosen := -1
	var subject := ""
	var best := 0.615
	for id: int in s.inside:
		if id == a.id: continue
		var b: RefCounted = s.cast[id]
		var m: Dictionary = a.affairs.get(id, {})
		var issue: bool = m.get("incomodo", {}).get("prazo", -1) > s.now
		var close: bool = linked(a, id)
		if not issue and (a.room != b.room or a.loc.distance_squared_to(b.loc) > 28.0): continue
		if b.is_player and not b.auto and (s.cruise or s.now < b.recent.get(-702, 0)): continue
		if not issue and not close and (a.rel[id][D.ATRA] < 0.24 or a.talked.get(id, 0) < 14): continue
		if s.now < m.get("pausa", -1): continue
		var desire := inclination(a, id)
		var topics := options(a, b)
		if close and not issue and not topics.is_empty():
			var gesture := _gesture(a, b, m, desire)
			if gesture != "":
				var urge: float = 0.56 + 0.29 * desire + 0.12 * a.t("impulsividade")
				if urge > best:
					best = urge
					chosen = id
					subject = gesture
		for topic: String in topics:
			var score := 0.0
			match topic:
				"ciume", "voto": score = 0.76 + 0.25 * a.t("sinceridade") - 0.24 * a.t("evita_conflito")
				"jogo": score = 0.24 + 0.35 * s.vote_heat + 0.2 * a.t("ambicao") + (0.11 if a.ally != b.ally else 0.0)
				"encontro":
					if m.has("sem_encontro") or s.now - m.get("encontro", -10000) < 2100: continue
					score = 0.23 + 0.43 * desire + 0.16 * (1.0 - a.needs[9]) + (0.18 if s.party != "" else 0.0)
				"leve": score = 0.76 if profile(a) == "livre" else 0.0
				"interesse": score = desire + 0.13 * a.t("impulsividade") + 0.09 * a.t("autoconfianca") - 0.14 * a.t("medo_rejeicao") + (0.09 if s.party != "" else 0.0)
				"recomeco":
					if m.get("fase") == "amizade" or m.get("tentou", false): continue
					score = desire + 0.16 * a.t("perdao") - 0.15 * a.t("orgulho")
			score += s.rng.randfn(0.0, 0.055)
			if score > best:
				best = score
				chosen = id
				subject = topic
	if chosen < 0: return false
	if not bank.assuntos.has(subject):
		var b: RefCounted = s.cast[chosen]
		_state(a, chosen).gesto = s.now + 1040
		_state(b, a.id).gesto = s.now + 1040
		if b.is_player: b.recent[-702] = s.now + 720.0
		var scene: Dictionary = s.social.start(a, b, D.db().inter_by[subject])
		return not scene.is_empty() or not s.prompt.is_empty()
	return not start(a, s.cast[chosen], subject).is_empty() or not s.prompt.is_empty()


func finish(c: Dictionary, a: RefCounted, b: RefCounted) -> void:
	var topic: String = c.afetos.tema
	var answer: int = c.afetos.resposta
	var note: String = bank.assuntos[topic].nota[answer]
	_track(topic)
	for p: RefCounted in [a, b]:
		var o: int = b.id if p == a else a.id
		var m := _state(p, o)
		m.pausa = s.now + (990.0 if answer == 0 else 1440.0)
		p.recent[-701] = s.now + 300.0
		if p.is_player: p.recent[-702] = s.now + 720.0
		var status := ""
		match topic:
			"interesse", "recomeco", "leve":
				if topic == "recomeco": m.tentou = true
				if answer == 0:
					status = {"interesse": "sintonia", "recomeco": "novo", "leve": "leve"}[topic]
					m.erase("decidiu")
					if topic == "recomeco":
						m.encontros = 0
						m.erase("sem_encontro")
					p.radd(o, D.RECI, 0.12)
					p.radd(o, D.INTI, 0.06)
					p.radd(o, D.ATRA, 0.05)
					p.feel(13, 0.16, "afetos")
				elif answer == 1:
					m.tempo = s.now + 1440.0
				else:
					status = "amizade"
					m.decidiu = b.id
					m.livre = false
					p.radd(o, D.RECI, -0.2)
					if p == a: p.feel(1, 0.12 * p.t("sensibilidade"), "afetos")
			"voto", "ciume":
				if p == a:
					m.erase("incomodo")
					if answer == 0:
						p.radd(o, D.CIUM, -0.17)
						p.radd(o, D.RESS, -0.1 * p.t("perdao"))
						p.feel(15, 0.17, "afetos")
				if answer == 0:
					p.radd(o, D.CONF, 0.055)
					p.radd(o, D.RESP, 0.045)
				elif answer == 1: m.tempo = s.now + 1440.0
			"jogo":
				m.jogo = s.now
				if answer == 0:
					m.livre = true
					p.radd(o, D.RESP, 0.05)
					p.feel(15, 0.1, "afetos")
			"encontro":
				m.encontro = s.now
				if answer == 0:
					m.erase("sem_encontro")
				elif answer == 2:
					m.tempo = s.now + 1440.0
					m.sem_encontro = b.id
		_note(p, o, note, status)
		s.social.remember(p, "conversa", [p.id, o], 0.41 if answer == 0 else -0.06, 0.54, "carinho" if answer == 0 else "", 1.0, -1, {"afetos": topic, "nota": note}, 0.52 if topic in ["voto", "jogo"] else 0.24, c.room)
	if topic == "encontro" and answer == 0:
		var kind: String = c.afetos.lugar
		if s.encounters.pair(a, b, kind):
			a.act.encontro_romantico = true
			b.act.encontro_romantico = true
		else:
			_note(a, b.id, bank.registros.lotado)
			_note(b, a.id, bank.registros.lotado)


func date_ended(p: RefCounted, o: int, kind: String, mins: float) -> void:
	var m := _state(p, o)
	m.encontros = int(m.get("encontros", 0)) + 1
	m.minutos = float(m.get("minutos", 0.0)) + mins
	_note(p, o, bank.registros[kind].format({"min": int(mins)}))
	var amount := clampf(mins / 30.0, 0.14, 1.0)
	p.radd(o, D.INTI, 0.075 * amount)
	p.radd(o, D.ATRA, 0.043 * amount)
	p.radd(o, D.ADMI, 0.035 * amount)
	p.needs[9] = minf(1.0, p.needs[9] + 0.19 * amount)
	p.feel(0, 0.13 * amount, "encontro")
	if p.id < o: _track("encontro_real")
