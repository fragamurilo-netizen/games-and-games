extends RefCounted
## Só o código do acontecimento e o id do colega sobrevivem ao diálogo.
## Uma pergunta em aberto é local à conversa, sem aceite implícito ao reabrir.
const MEMORY := 6
const FOLLOW := {"chat_peer":"peer", "chat_review":"peer", "chat_quality":"quality", "chat_lead":"lead",
	"chat_thanks":"thanks", "chat_pause":"pause", "chat_pause_done":"pause"}
const TOPICS := {"elogiar":"thanks", "elogiar_publico":"thanks", "agradecer":"thanks",
	"pedir_desculpa":"apology", "xingar":"hurt", "humilhar":"hurt", "ameacar":"hurt",
	"dialogo_help":"offered", "dialogo_break":"pause", "work_style":"style",
	"dialogo_personal_start":"goal", "dialogo_personal_goal":"goal", "dialogo_personal_yes":"plan",
	"dialogo_morning":"mood", "dialogo_good":"mood", "dialogo_evening":"mood", "dialogo_tired":"mood",
	"dialogo_stress":"mood", "dialogo_hours":"pledge", "dialogo_raise":"pledge", "dialogo_bonus":"pledge"}
static var _aliases := {}


static func _rules() -> Dictionary:
	return IntentParser.chat_data()


static func _contains(text: String, terms: Array) -> bool:
	var words := " " + text + " "
	for phrase: String in terms:
		if phrase.ends_with("*"):
			if " " + phrase.left(-1) in words:
				return true
		elif " " + phrase + " " in words:
			return true
	return false


static func prepare(s: OfficeSim, e: Employee, typed: String) -> Dictionary:
	var rules := _rules()
	NpcVoice.profile(e, s.company.id)
	if _aliases.is_empty():
		for key: String in rules.aliases:
			for alias: String in rules.aliases[key]:
				_aliases[alias] = key
	var text := IntentParser.normalize(typed)
	var original := text
	var phrase_only: bool = text in rules.more or text in rules.salutation
	var addressed := IntentParser.normalize(e.apelido)
	var full := IntentParser.normalize(e.nome)
	var call := [full, addressed, full.get_slice(" ", 0)]
	var prefixes: Array = rules.salutation + rules.polite + call
	for pass_index in 3:
		var before := text
		for phrase: String in prefixes:
			if text.begins_with(phrase + " "):
				text = text.substr(phrase.length() + 1)
				break
		# “Oi, Dra. Heloísa” contém o primeiro nome no próprio vocativo.
		# Remover esse sufixo de novo deixaria apenas “Dra.” como assunto.
		if text in call:
			break
		for phrase: String in call + ["por favor", "por gentileza"]:
			if text.ends_with(" " + phrase):
				text = text.trim_suffix(" " + phrase)
		if before == text:
			break
	var called: bool = text in call and original != text
	if text.is_empty() or text in call or phrase_only:
		text = original
	var question: String = e.mente.get("dialogo", {}).get("question", "")
	var canonical: String = _aliases.get(text, text)
	if question == "taste" and text in ["nem tanto", "nao muito"]:
		canonical = text
	if "meio dia e meia" in canonical:
		canonical = canonical.replace("meio dia e meia", "12h30")
	for phrase: String in rules.prefix_time:
		if canonical.ends_with(phrase):
			canonical = canonical.trim_suffix(phrase) + str(rules.prefix_time[phrase])
			break
	var p := IntentParser.parse(canonical, s.staff, "", e.id)
	p.texto = typed
	p.grito = IntentParser._shout(typed)
	p.pergunta = typed.contains("?")
	p.stopped = text in rules.quit_listening
	p.greeting = text in rules.salutation or called
	p.negated = _contains(text, rules.negation)
	p.hypothetical = _contains(text, rules.conditional)
	p.chat_guard = _guard(p, rules)
	return p


static func _guard(p: Dictionary, rules: Dictionary) -> String:
	var text: String = p.norm
	if _contains(text, rules.romance_negative):
		return "relationship"
	if text == "nao precisamos mais dos seus servicos" or _contains(text, rules.should_not):
		return ""
	if (p.negated or p.hypothetical) and p.intencao in ["flertar", "sair_junto", "convidar_reservado"]:
		return "negated"
	if p.intencao in ["dar_aumento", "dar_bonus"] and (p.negated or p.hypothetical):
		return "finance_no" if p.negated else "finance_question"
	var risky: bool = p.intencao in rules.guarded or _contains(text, rules.actions)
	if (p.negated or p.hypothetical) and (risky or _contains(text, rules.review) or _contains(text, rules.pause)):
		if text in ["nao entregou", "ainda nao", "ainda nao terminou"] or text.begins_with("nao te pago pra"):
			return ""
		return "negated" if p.negated else "question"
	if p.intencao in ["demitir", "promover", "cortar_salario"] and (p.pergunta or not _contains(text, rules.commands)):
		return "question"
	if p.intencao in ["folga", "pedir_hora_extra"] and (p.pergunta or text in ["folga", "hora extra", "e a folga", "e a hora extra"]) and not _contains(text, rules.pause):
		return "question"
	if text in ["tarefa", "prazo", "proposta", "relatorio", "contrato", "a entrega", "entrega", "planilha", "apresentacao", "aumento", "bonus"]:
		return "unclear" if p.intencao not in ["dar_aumento", "dar_bonus"] else "finance_question"
	return ""


static func intercept(p: Dictionary) -> bool:
	var text: String = p.norm
	if p.chat_guard != "" or p.greeting:
		return true
	var rules := _rules()
	if text in rules.smalltalk or text in rules.open_up:
		return true
	if text in rules.lead or text in rules.acknowledge or text in rules.ack_space or text in rules.feedback or text in rules.joke:
		return true
	if text in rules.partner or text in ["o que fez depois do trabalho", "como foi depois do expediente", "como foi sua noite", "voce tem um gato", "qual o nome do seu gato", "seu gato", "seu pet", "como vai seu gato", "como esta seu gato"]:
		return true
	return _contains(text, rules.review) or text in rules.review_status


static func _turn(m: Dictionary, key: String, topic: String, ask: String, line: String) -> Dictionary:
	m.last = "chat_" + key
	m.topic = "chat_" + topic
	m.question = ask
	return {"id":m.last, "line":line}


static func _say(e: Employee, m: Dictionary, key: String, topic: String, ask := "", fields: Dictionary = {}, variant := "") -> Dictionary:
	var data := _rules()
	var voice: Dictionary = e.mente.get("voz", {})
	var register := "formal" if voice.get("formalidade", 0.0) > 0.58 else ("brief" if voice.get("prolixo", 0.5) < 0.37 else "casual")
	var part := variant if variant != "" else key
	var pool: Array = data.registers[register].get(part, data.lines[part])
	# A mesma palavra pode nomear uma fala de humor no diálogo principal.
	# Contadores independentes impedem que uma saudação pule a sua própria réplica.
	var counter := "chat_" + part
	var n := int(m.lines.get(counter, absi(hash(e.id + "/reply/" + part)) + m.day))
	m.lines[counter] = n + 1
	return _turn(m, key, topic, ask, str(pool[n % pool.size()]).format(fields))


static func _date(s: OfficeSim) -> int:
	return s.social.runtime_day(s.day)


static func _note(s: OfficeSim, e: Employee, kind: String, peer := "") -> void:
	if not e.mente.has("personal") or not _rules().history.has(kind):
		return
	var p: Dictionary = e.mente.personal
	var notes: Array = p.get("chat_notes", [])
	if not notes.is_empty() and notes[0].day == _date(s) and notes[0].kind == kind:
		return
	notes.push_front({"kind":kind, "day":_date(s), "peer":peer})
	if notes.size() > MEMORY:
		notes.pop_back()
	p.chat_notes = notes


static func _benefit(s: OfficeSim, e: Employee, key: String, note := "") -> bool:
	var m: Dictionary = e.mente.dialogo
	var days: Dictionary = m.get("benefits", {})
	if days.get(key) == s.day:
		return false
	days[key] = s.day
	m.benefits = days
	var effects: Dictionary = _rules().effects[key]
	for metric: String in effects:
		e.add(metric, float(effects[metric]))
	NpcMind.remember(e, s.day, s.abs_min, "chat_" + key, 0.1 if key == "greet" else 0.3)
	_note(s, e, note if note else key)
	return true


static func _recall(s: OfficeSim, e: Employee, m: Dictionary, text: String) -> Dictionary:
	var notes: Array = e.mente.get("personal", {}).get("chat_notes", [])
	var pos := 0
	if m.topic == "chat_recall" and text in ["e antes", "e antes disso"]:
		pos = int(m.get("scroll", -1)) + 1
	for i in range(pos, notes.size()):
		var note: Dictionary = notes[i]
		if "ontem" in text and int(note.day) != _date(s) - 1:
			continue
		var other: Employee = s.by_id.get(note.peer)
		if note.peer != "" and other == null:
			continue
		m.topic = "chat_recall"
		m.scroll = i
		m.last = "chat_recall"
		var fields := {"name":other.apelido if other != null else "", "voice":e.mente.identity.voice,
			"subject":Dialogue.Continuity.SUBJECTS.get(m.get("appointment", {}).get("kind", ""), "o trabalho")}
		return {"id":m.last, "line":str(_rules().history[note.kind]).format(fields)}
	return _say(e, m, "no_memory", "social")


static func _pair_ok(e: Employee, other: Employee) -> bool:
	if other == null or e == other or other.gone() or other.status != "presente" or other.mente.has("casualty"):
		return false
	for who: Employee in [e,other]:
		var peer := other if who == e else e
		var tie: Dictionary = who.relacoes.get(peer.id, {})
		if tie.get("blocked", false) or tie.get("boundary", false) or who.mente.get("peer_conflict", {}).get("other") == peer.id:
			return false
		if float(tie.get("amizade", 0.0)) < -25 or float(tie.get("confianca", 0.0)) < -25:
			return false
	return true


static func _candidate(s: OfficeSim, e: Employee) -> Employee:
	var best: Employee
	var high := -INF
	for o: Employee in s.staff:
		if not _pair_ok(e, o) or not s.social.available(e, o, s.abs_min):
			continue
		var score := s.formula(_rules().peer_score, o.vars({"afinidade":float(e.relacoes.get(o.id, {}).get("amizade", 0.0)) / 100.0}))
		if score > high:
			best = o
			high = score
	return best


static func _status(s: OfficeSim, e: Employee, m: Dictionary) -> Dictionary:
	var review: Dictionary = e.mente.get("chat_review", {})
	if review.is_empty():
		return _say(e, m, "no_memory", "social")
	var other: Employee = s.by_id.get(review.other)
	if other == null:
		return _say(e, m, "missed", "social")
	return _say(e, m, review.state, "review", "", {"name":other.apelido})


static func _ask_peer(s: OfficeSim, e: Employee, m: Dictionary, id: String, confirm: bool) -> Dictionary:
	var old: Dictionary = e.mente.get("chat_review", {})
	if old.get("day") == s.day and old.state in ["pending", "done"]:
		return _status(s, e, m)
	if s.hour >= e.saida_h - 0.25 or not s._work_hours() or e.v("estresse") > 0.92:
		return _say(e, m, "unavailable", "social")
	var other := _candidate(s, e) if id == "" else s.by_id.get(id) as Employee
	if other == null:
		return _say(e, m, "unavailable", "social")
	if not _pair_ok(e, other):
		return _say(e, m, "blocked", "social")
	m.candidate = other.id
	if not confirm:
		return _say(e, m, "peer", "peer", "chat_peer", {"name":other.apelido})
	e.mente.chat_review = {"other":other.id, "day":s.day, "state":"pending",
		"until":s.abs_min + 105.0, "before":e.mente.get("reviewed_at", -1.0)}
	_note(s, e, "asked", other.id)
	return _say(e, m, "asked", "review", "", {"name":other.apelido})


static func review_plan(s: OfficeSim, e: Employee) -> bool:
	var review: Dictionary = e.mente.get("chat_review", {})
	if review.get("state") != "pending":
		return false
	var other: Employee = s.by_id.get(review.other)
	if review.day != s.day or review.until <= s.abs_min or not _pair_ok(e, other):
		return false
	if s.social.available(e, other, s.abs_min):
		e.mente.peer_plan = {"kind":"review", "other":other.id, "until":review.until,
			"bonus":s.formula(_rules().peer_priority, e.vars({}))}
	# Enquanto espera, não procura outra pessoa para revisar o mesmo trabalho.
	return true


static func tick(s: OfficeSim, e: Employee) -> void:
	var review: Dictionary = e.mente.chat_review
	if review.state != "pending":
		return
	var other: Employee = s.by_id.get(review.other)
	var rows: Array = s.social.records.get(e.id, [])
	var last: Dictionary = rows.back() if not rows.is_empty() else {}
	var finished: bool = last.get("kind") == "review" and last.get("other") == review.other and last.get("day") == _date(s)
	if finished and last.get("received", false) and e.mente.get("reviewed_at", -1.0) > review.before:
		review.state = "done"
	elif review.day != s.day or review.until < s.abs_min or not _pair_ok(e, other) or (review.get("attempt", false) and finished and not last.get("received", false)):
		review.state = "missed"
	elif s.social.active.get(e.id, {}).get("other") == review.other:
		review.attempt = true
	if review.state != "pending":
		_note(s, e, review.state, review.other)


static func _greet(s: OfficeSim, e: Employee, m: Dictionary, tense: bool, shock: bool) -> Dictionary:
	if shock or tense:
		return _say(e, m, "unsafe" if shock else "guarded", "social")
	if e.v("estresse") > 0.64 or e.v("energia") < 0.2:
		return _say(e, m, "busy", "social", "", {}, "drained" if e.v("energia") < 0.2 else "busy")
	if not _benefit(s, e, "greet"):
		var heard: Dictionary = m.get("heard", {})
		if heard.get("day") == s.day and not heard.get("checked", false):
			heard.checked = true
			return _say(e, m, "return", "listening", "chat_better", {}, "check_in")
		var notes: Array = e.mente.get("personal", {}).get("chat_notes", [])
		if notes.is_empty():
			return _say(e, m, "return", "open", "", {}, "open")
		var recent: String = notes[0].kind
		var variant := "return_" + recent
		if not _rules().lines.has(variant) or notes[0].day != _date(s):
			variant = "return"
		return _say(e, m, "return", "again", "chat_again", {}, variant)
	var key := "morning" if s.hour < 12 else ("afternoon" if s.hour < 18 else "evening")
	var variant := "lunch" if e.v("fome") > 0.72 and s.hour >= 11.5 and s.hour <= 14.0 else key
	return _say(e, m, key, "greet", "you", {}, variant)


static func _humor(s: OfficeSim, e: Employee, m: Dictionary, text: String, q: String, busy: bool) -> Dictionary:
	var rules := _rules()
	var jokes: Array = rules.jokes[s.company.id]
	var another: bool = m.topic in ["chat_joke","chat_after_joke"] and text in rules.joke_return
	if text in rules.joke or another:
		if busy or e.v("estresse") > 0.67 or e.v("humor") < 0.27:
			return _say(e, m, "joke_busy", "social")
		var count := int(m.get("jokes", 0)) if m.get("joke_day") == s.day else 0
		if count >= jokes.size():
			return _say(e, m, "joke_more", "open")
		m.jokes = count + 1
		m.joke_day = s.day
		var start := absi(hash(e.id)) + _date(s)
		if count == 0 and start % jokes.size() == m.get("punch", -1):
			start += 1
		if count == 0:
			m.joke_start = start
		m.punch = (m.joke_start + count) % jokes.size()
		return _turn(m, "joke", "joke", "chat_joke", jokes[m.punch].line)
	if m.topic != "chat_joke" or q != "chat_joke" or m.get("joke_day") != s.day or not m.has("punch"):
		return {}
	var joke: Dictionary = jokes[m.punch]
	if text in rules.flop:
		return _say(e, m, "flop", "after_joke")
	if text in rules.more:
		if m.last == "chat_why_humor":
			return _say(e, m, "flop", "after_joke")
		return _turn(m, "why_humor", "joke", q, joke.why)
	if text in rules.laugh and not busy:
		_benefit(s, e, "laugh")
		return _turn(m, "laugh", "after_joke", "", joke.echo)
	return {}


## O assunto fica aberto para uma réplica concreta. Uma negativa responde à
## pergunta da pessoa sem cancelar um combinado de trabalho em paralelo.
static func _smalltalk(s: OfficeSim, e: Employee, m: Dictionary, text: String, q: String, tense: bool) -> Dictionary:
	var rules := _rules()
	if text in rules.smalltalk:
		if tense:
			return _say(e, m, "guarded", "social")
		if e.v("estresse") > 0.67 or e.v("energia") < 0.2:
			return _say(e, m, "busy", "social")
		var style: String = e.mente.identity.style
		var clock := "before_lunch" if s.hour < 12 else ("after_lunch" if s.hour < 17 else "end_shift")
		var desk := "desk" if e.t("disciplina") > 0.52 else "notes"
		var deck := [style, s.company.id, style + "_other", s.company.id + "_other", clock, desk]
		if _date(s) % 2 == 0:
			deck.reverse()
		var index := int(m.get("daily_count", 0))
		m.daily_count = index + 1
		m.daily_key = deck[index % deck.size()]
		return _turn(m, "daily", "daily", "chat_daily", rules.daily[m.daily_key].line)
	if q != "chat_daily" or not m.has("daily_key"):
		return {}
	var card: Dictionary = rules.daily[m.daily_key]
	if text in rules.more or text in rules.mirror:
		if m.last in ["chat_daily_more", "chat_your_turn"]:
			return _say(e, m, "your_turn", "daily", "chat_daily")
		return _turn(m, "daily_more", "daily", q, card.more)
	if text in rules.no or text in rules.disagree:
		return _turn(m, "daily_no", "open", "", card.no)
	if text in rules.yes or text in rules.agree:
		return _turn(m, "daily_yes", "open", "", card.yes)
	if text in rules.laugh:
		return _say(e, m, "chuckle", "open")
	return {}


## Guarda só a categoria enquanto o dia dura. Nenhum trecho do desabafo é
## copiado para a ficha, o arquivo social ou a fala de outra pessoa.
static func _listen(s: OfficeSim, e: Employee, m: Dictionary, text: String, q: String, tense: bool) -> Dictionary:
	var rules := _rules()
	var active := q in ["listen","hear","chat_hear","chat_better","chat_choice","chat_room"]
	var heard: Dictionary = m.get("heard", {})
	if text in rules.open_up:
		if tense:
			return _say(e, m, "guarded", "social")
		return _say(e, m, "hear", "listening", "chat_hear")
	if active and tense:
		return {}
	if active or (m.topic == "chat_listening" and heard.get("day") == s.day):
		if text in rules.grateful:
			return _say(e, m, "heard", "open")
		if text in rules.relief or (q == "chat_better" and text in rules.yes):
			heard.checked = true
			return _say(e, m, "better", "open")
		if q == "chat_better" and (text in rules.no or text in rules.still):
			return _say(e, m, "still", "listening", "chat_choice")
		if text in rules.just_listen:
			return _say(e, m, "listening", "listening", "chat_room")
		if text in rules.advice or (q == "chat_choice" and text in rules.yes):
			return _say(e, m, "advice", "listening", "", {}, "advice_" + str(heard.get("issue", "unsure")))
		if active:
			for issue: String in rules.vent:
				if text in rules.vent[issue]:
					if heard.get("day") == s.day and heard.issue == issue:
						return _say(e, m, "still", "listening", "chat_choice")
					m.heard = {"issue":issue, "day":s.day}
					return _say(e, m, "vent", "listening", "chat_choice", {}, "vent_" + issue)
	return {}


static func respond(s: OfficeSim, e: Employee, p: Dictionary, post: Dictionary, m: Dictionary, q: String) -> Dictionary:
	var text: String = p.norm
	var rules := _rules()
	var no: bool = text in rules.no
	var yes: bool = text in rules.yes
	var negative: bool = p.get("negated", false)
	var tense: bool = post.confia < 0.38 or post.raiva >= 0.46 or post.medo >= 0.60
	var shock: bool = e.mente.get("life_shift", {}).get("shock", false)
	var tag: String = p.get("chat_guard", "")
	if tag in ["finance_no", "finance_question"]:
		return Dialogue.Continuity._reply(e, tag)
	if tag != "" and not (q == "chat_feedback" and text in rules.judgement.deadline):
		return _say(e, m, tag, "shift")
	if p.get("greeting", false) or text in rules.salutation:
		return _greet(s, e, m, tense, shock)
	if m.topic == "chat_listening" and (p.get("stopped", false) or (no and q != "chat_better")):
		if m.has("heard"):
			m.heard.checked = true
		return _say(e, m, "support_end", "open")
	var support := _listen(s, e, m, text, q, tense or shock)
	if not support.is_empty():
		return support
	var everyday := _smalltalk(s, e, m, text, q, tense or shock)
	if not everyday.is_empty():
		return everyday
	if text in rules.mirror and (q == "you" or m.topic in ["chat_greet","chat_open","chat_listening"]):
		return Dialogue.Continuity._mood(s, e, post)
	if q.begins_with("chat_") and no:
		return _say(e, m, "skip", "social")
	if text in rules.recall or (text in ["retomar", "do que falamos", "onde paramos", "papo anterior", "ultimo assunto", "nossa conversa"] and not m.has("appointment") and m.topic.begins_with("chat_")):
		return _recall(s, e, m, text)
	if q == "chat_again" and yes:
		return _recall(s, e, m, text)
	if text in rules.partner:
		if tense:
			return _say(e, m, "guarded", "social")
		if e.mente.get("peer_partner", "") != "" or e.caso:
			return _say(e, m, "partner", "social")
		return Dialogue.Continuity._life(s, e, "estado_civil", post)
	if text in rules.review_status:
		return _status(s, e, m)
	var joke := _humor(s, e, m, text, q, tense or shock)
	if not joke.is_empty():
		return joke
	if (m.topic in FOLLOW or m.topic == "chat_feedback") and text in rules.more:
		if m.topic == "chat_feedback":
			return _say(e, m, "feedback", "feedback", "chat_feedback", {}, "explain_feedback")
		var why: String = "why_" + FOLLOW[m.topic]
		if m.last == "chat_lead_seen":
			return _say(e, m, why, "lead", q, {}, "trust_detail" if m.get("trusted") == s.day else "seen_detail")
		if m.topic == "chat_thanks" and m.get("trusted") == s.day:
			return _say(e, m, why, "thanks", q, {}, "trust_why")
		if m.topic == "chat_lead" and m.last != "chat_why_lead":
			return _say(e, m, why, "lead", q, {}, "lead_" + str(e.mente.identity.style))
		if m.topic == "chat_peer" and m.has("candidate") and s.by_id.has(m.candidate):
			return _say(e, m, why, "peer", q, {"name":s.by_id[m.candidate].apelido}, "peer_detail")
		return _say(e, m, why, str(m.topic).trim_prefix("chat_"), q, {"voice":e.mente.identity.voice})
	if text in rules.lead:
		if tense or shock:
			return _say(e, m, "lead_tense", "social")
		var key := "lead_space" if e.mente.identity.style in ["pace", "independence", "study"] or e.mente.get("vigiado", 0.0) > 2 else "lead"
		if m.get("benefits", {}).get("thanks") == s.day or NpcMind.count(e, "elogiar", s.day, 1) > 0:
			key = "lead_seen"
		_note(s, e, "lead")
		return _say(e, m, key, "lead", "", {}, "lead_trusted" if m.get("trusted") == s.day else key)
	if text in rules.acknowledge:
		if tense or shock:
			return _say(e, m, "thanks_guarded", "social")
		var trust: bool = text in rules.trust
		if not _benefit(s, e, "thanks", "trust" if trust else "thanks"):
			return _say(e, m, "already", "thanks", "", {}, "trust_again" if trust else "already")
		m.trusted = s.day if trust else -1
		return _say(e, m, "thanks", "thanks", "", {}, "trust" if trust else "thanks")
	if text in rules.ack_space:
		if shock or tense:
			return _say(e, m, "guarded", "social")
		if not _benefit(s, e, "respect"):
			return _say(e, m, "already", "social", "", {}, "respect_again")
		e.mente.world_focus = maxf(s.abs_min + 50.0, e.mente.get("world_focus", 0.0))
		return _say(e, m, "respect", "quality")
	if text in rules.feedback:
		if shock:
			return _say(e, m, "unsafe", "social")
		return _say(e, m, "feedback", "feedback", "chat_feedback")
	if q == "chat_feedback" and text in rules.judgement.quality:
		if not _benefit(s, e, "quality"):
			return _say(e, m, "feedback_repeat", "quality")
		e.mente.world_focus = maxf(s.abs_min + 50.0, e.mente.get("world_focus", 0.0))
		return _say(e, m, "quality", "quality")
	if q == "chat_feedback" and text in rules.judgement.deadline:
		m.topic = "task"
		return Dialogue.Continuity._work(s, e, e.mente.get("tarefa", {}))
	if q == "chat_peer" and yes:
		return _ask_peer(s, e, m, m.get("candidate", ""), true)
	if q == "chat_name" or (q == "chat_feedback" and text in rules.judgement.peer) or _contains(text, rules.review):
		if negative or shock:
			return _say(e, m, "skip", "social")
		var ids := []
		for person: Employee in s.staff:
			if person == e:
				continue
			var full := IntentParser.normalize(person.nome)
			if _contains(text, [full, full.get_slice(" ", 0), IntentParser.normalize(person.apelido)]):
				ids.append(person.id)
		if ids.size() > 1:
			return _say(e, m, "peer_many", "social", "chat_name")
		if ids.is_empty() and (q == "chat_name" or _contains(text, rules.named)):
			return _say(e, m, "peer_unknown", "social", "chat_name")
		return _ask_peer(s, e, m, str(ids[0]) if not ids.is_empty() else "", false)
	if (q == "chat_pause" and yes) or text in rules.pause:
		if shock:
			return _say(e, m, "unsafe", "social")
		if p.pergunta and not yes:
			return _say(e, m, "pause_offer", "pause", "chat_pause")
		if m.get("helped") == s.day:
			return _say(e, m, "already", "social", "", {}, "rest_again")
		Dialogue.Continuity._help(s, e, true)
		_note(s, e, "pause")
		return _say(e, m, "pause", "pause_done")
	if text in ["o que", "que", "e o", "mas e", "e a", "e sobre", "como", "o", "a", "e", "sobre", "qual", "eu queria", "me ajuda", "uma duvida"] and m.topic == "":
		return _say(e, m, "unclear", "shift")
	return {}


static func suggestions(m: Dictionary) -> Array:
	if not str(m.topic).begins_with("chat_"):
		return []
	var options: Dictionary = _rules().suggestions
	return options.get(m.question, options.get(m.topic, options.chat_social))


static func snapshot(s: OfficeSim, e: Employee) -> Dictionary:
	var view := e.estado.duplicate()
	view.confia = float(NpcMind.posture(e, s.day).confia) * 100.0
	view.salario = e.salario
	view.dinheiro = s.money
	view.habilidade = e.habilidade * 100.0
	view.stage = e.mente.get("boss_bond", {}).get("stage", "neutral")
	view.complaint = e.queixas
	view.task = e.mente.has("tarefa")
	view.shift = e.hora_extra or e.sai_cedo
	return view


static func finish(s: OfficeSim, e: Employee, before: Dictionary, result: Dictionary) -> void:
	if result.has("erro"):
		return
	var intent: String = result.get("intencao", "")
	if TOPICS.has(intent):
		_note(s, e, TOPICS[intent])
	sync(s, e)
	var now := snapshot(s, e)
	var lines := PackedStringArray()
	var flags := {"dialogo_chat_asked":"engaged", "dialogo_chat_quality":"quality", "dialogo_chat_respect":"space",
		"dialogo_chat_pause":"pause", "dialogo_break":"pause", "dialogo_hours":"appointment", "dialogo_raise":"appointment",
		"dialogo_bonus":"appointment", "dialogo_cancel":"cleared", "dialogo_task_new":"deadline", "dialogo_dinner_accepted":"dinner", "dialogo_dinner_declined":"cancel_dinner", "dialogo_personal_yes":"plan"}
	var key: String = flags.get(intent, "")
	if now.complaint > before.complaint:
		key = "complaint"
	elif now.stage != before.stage:
		key = "boundary" if now.stage in ["report","boundary","ended"] else ("date" if now.stage == "planned" else "bond")
	elif not before.task and now.task:
		key = "task"
	elif now.shift and not before.shift:
		key = "shift"
	if key != "":
		lines.append(_rules().events[key])
	var changes := {}
	for metric: String in _rules().delta:
		var diff := roundi(float(now.get(metric, 0.0)) - float(before.get(metric, 0.0)))
		if diff == 0:
			continue
		changes[metric] = diff
		if lines.size() < 3:
			var suffix := "R$ " if metric in ["salario", "dinheiro"] else ""
			lines.append("%s %s%s%d" % [_rules().delta[metric], "+" if diff > 0 else "−", suffix, absi(diff)])
	result.feedback = " · ".join(lines)
	result.changes = changes


static func sync(s: OfficeSim, e: Employee) -> void:
	# O arquivo social usa dias acumulados. Converter só na fronteira da sessão.
	var a: Dictionary = e.mente.get("dialogo", {}).get("appointment", {})
	if a.is_empty() or not e.mente.has("personal"):
		return
	var saved := {"day":s.social.runtime_day(int(a.day)), "hour":a.hour, "kind":a.kind, "status":a.status,
		"moved":bool(a.get("moved", false)), "apology":a.get("apology", false)}
	if a.has("closed"):
		saved.closed = s.social.runtime_day(int(a.closed))
	e.mente.personal.appointment = saved


static func restore(s: OfficeSim, e: Employee, saved: Variant) -> void:
	if not saved is Dictionary or saved.get("kind") not in ["aumento","bonus","review"] or saved.get("status") not in ["kept","late","missed","cancel","pending"]:
		return
	var day := int(saved.get("day", 0)) - s.social.runtime_day(0)
	var hour := float(saved.get("hour", -1.0))
	if hour < 8.0 or hour > 23.0 or day > s.day + 1 or day < s.day - 4:
		return
	var a := {"day":day, "hour":hour, "kind":saved.kind, "status":saved.status, "moved":bool(saved.get("moved", false))}
	if a.status != "pending":
		a.closed = int(saved.get("closed", 0)) - s.social.runtime_day(0)
	if saved.get("apology", false):
		a.apology = true
	var m := Dialogue.Continuity._memory(e)
	m.appointment = a
	m.topic = "promise"
