extends Node
## Confere os perfis base, diálogo, escolhas e adaptação de um novo funcionário por empresa.
var failed := 0
var names := {}
var voices := {}


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		push_error(what)


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_profiles(cid)
		_newcomer(cid)
		_proposal(cid, true)
		_proposal(cid, false)
		_shift(cid)
	print("Identidades ", names.size(), " · vozes ", voices.size(), " · falhas ", failed)
	get_tree().quit(1 if failed else 0)


func _profiles(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "m", 777)
	var profiles: Dictionary = s.ai._individuality._profiles
	check(profiles.size() == s.staff.size(), cid + " cobrir todo o elenco original")
	for e: Employee in s.staff:
		var p: Dictionary = e.mente.identity
		var key := cid + " " + e.id
		_biography(e, key)
		check(p.authored and p.name == e.nome, key + " identidade")
		var card := s.ai.personality(e)
		for field: String in ["title", "goal", "routine", "approach", "reason"]:
			check(not str(card.get(field, "")).is_empty(), key + " campo " + field)
		check(not names.has(card.title) and not voices.has(p.voice), key + " perfil individual")
		names[card.title] = true
		voices[p.voice] = true
		var chat := s.ai.chat(e.id, "Como você prefere trabalhar?")
		check(chat.get("intencao") == "work_style" and str(chat.fala).length() > 12 and not str(chat.fala).contains("{"), key + " voz")
		check(str(chat.fala).contains(str(p.voice).get_slice(" ", 3)), key + " fala pessoal")
		check(DB.activities.has(p.activity) and DB.boss_actions.has(p.likes) and DB.boss_actions.has(p.dislikes), key + " ids")
		var act: Dictionary = DB.activities[p.activity]
		if act.onde == "vaga":
			check(not s.layout.slots_by_tag(act.tag).is_empty(), key + " destino disponível")
		var baseline := e.v("motivacao")
		s.ai.on_boss_action(e, DB.boss_actions[p.likes], false)
		check(e.v("motivacao") > baseline, key + " ganho de motivação")
		baseline = e.v("motivacao")
		s.ai.on_boss_action(e, DB.boss_actions[p.likes], false)
		check(e.v("motivacao") == baseline, key + " sem empilhar")
		baseline = e.v("estresse")
		s.ai.on_boss_action(e, DB.boss_actions[p.dislikes], false)
		check(e.v("estresse") > baseline, key + " reação ao estilo de liderança")
		e.mente.agenda = []
		e.mente.erase("peer_plan")
		s.hour = 8.0
		s.ai._individuality.prepare(s, e)
		var outside := s.ai.decide_bonus(e, p.activity)
		s.hour = (float(p.minute) + 1.0) / 60.0
		s.ai._individuality.prepare(s, e)
		check(s.ai.decide_bonus(e, p.activity) > outside + 1.0, key + " prioridade na rotina")
		e.estado.bexiga = 100.0
		s.ai._individuality.prepare(s, e)
		check(s.ai.decide_bonus(e, p.activity) <= outside + 0.01, key + " necessidade urgente")
	print(cid, " · ", profiles.size(), " perfis e preferências")


func _biography(e: Employee, key: String) -> void:
	var life := e.vida
	var story := e.historia.to_lower()
	var civil := str(life.estado_civil)
	var children := int(life.filhos)
	check(DB.details.estado_civil.has(civil), key + " estado civil válido")
	if e.id == "renata":
		check(civil == "divorciado" and children == 2, key + " divorciada com dois filhos")
	if "viúva" in story or "falecido marido" in story:
		check(civil == "viuvo", key + " viuvez")
	if "casada" in story or "dois filhos pequenos" in story:
		check(civil == "casado", key + " casamento")
	if "dois filhos" in story or "sem filhos" in story:
		check(children == (2 if "dois filhos" in story else 0), key + " número de filhos")
	if "divide a guarda" in story or "separado," in story:
		check(civil == "separado", key + " separação")
	if "quando o filho nasceu" in story or "guarda do filho" in story or "mãe solo" in story:
		check(children > 0, key + " parentalidade")
	for chapter: Dictionary in e.capitulos:
		if "o filho " in str(chapter.texto) or "do filho " in str(chapter.texto):
			check(children > 0, key + " filhos nos capítulos")
	if "dois cachorros" in story:
		check(civil == "namorando" and life.get("pet", {}).get("tipo") == "cachorro" and "o namorada" not in story, key + " casal com cães")
	if "gato que se chama" in story:
		check(life.get("pet", {}).get("nome") == "Contrato", key + " pet")
	if "trinta e cinco" in story:
		check(e.idade < 35, key + " meta compatível com a idade")


func _isolated(cid: String) -> OfficeSim:
	var s := OfficeSim.new()
	s.setup(cid, "m", 777)
	s.hour = 10.0
	s._next_check = INF
	for e: Employee in s.staff:
		s._release(e)
		e.slot = {}
		e.status = "casa"
		e.moving = false
		e.chegada_h = 17.0
		e.talking = false
	return s


func _newcomer(cid: String) -> void:
	var s := _isolated(cid)
	s.boss.offsite = true
	var guide := s.staff[0]
	guide.status = "presente"
	guide.pos = s.layout.room_center("O")
	guide.act = DB.activities.trabalhar
	guide.phase = "fazendo"
	guide.act_left = 65.0
	guide.estado.estresse = 10
	var entry := Employee.from_data({"id": "new_01", "nome": "Bia Alves", "sexo":"f",
		"cargo": guide.cargo, "historia":"Quer aprender tudo o que puder.", "mesa": s.staff[1].mesa}, s.rng)
	s._add(entry)
	s._arrive_office(entry, true)
	check(entry.mente.identity.style == "study" and not entry.mente.identity.authored, cid + " perfil novo pela biografia")
	check(not s.ai.personality(entry).routine.is_empty(), cid + " rotina de contratado")
	s._release(entry)
	entry.moving = false
	entry.pos = guide.pos + Vector3(1.5, 0, 0)
	s.ai.prepare_decision(entry)
	check(s.ai.preferred_peer(entry, guide), cid + " guia escolhido")
	s._start(entry, DB.activities.conversar)
	for i in 32:
		s.tick(0.5)
		if s.social.completed > 0:
			break
	check(s.social.recent_help(entry.id, guide.id, s.day) == "welcome", cid + " acolhimento concluído")
	check(not entry.mente.personal_day.has("welcome_until") and guide.mente.get("guide_day") == s.day, cid + " uma integração por guia")
	var typed := "O que você acha d%s %s?" % ["a" if guide.sexo == "f" else "o", guide.apelido]
	var reply := s.ai.chat(entry.id, typed)
	check(reply.get("ato") == "remember_welcome" and not str(reply.fala).contains("{"), cid + " lembrança do primeiro dia")
	s.ai.on_day_start(entry)
	check(not entry.mente.personal_day.has("welcome_until"), cid + " integração só na chegada inicial")


func _proposal(cid: String, accepted: bool) -> void:
	var s := _isolated(cid)
	var e := s.staff[0]
	e.status = "presente"
	e.pos = s.layout.room_center("O")
	var person := s.ai._individuality
	var vars := {"t_ambicao":1.0, "t_sociabilidade":1.0, "p_confia":1.0, "p_medo":0.0}
	s.hour = float(e.mente.identity.minute) / 60.0
	var proposal := person.request(s, e, vars)
	check(not proposal.is_empty(), cid + " proposta pessoal")
	if proposal.is_empty():
		return
	check(s.ai._approach(e, proposal), cid + " aproximação")
	person.requested(s, e)
	for i in 100:
		s._walk(e, 0.5)
		s.ai._approach_update(e, 0.5)
		if not e.moving:
			break
	check(e.fala == e.mente.identity.proposal, cid + " proposta em sala")
	var satisfaction := e.v("satisfacao")
	var reply := s.ai.chat(e.id, "Sim" if accepted else "Não")
	var outcome := "personal_yes" if accepted else "personal_no"
	check(reply.get("ato") == outcome and e.mente.personal_day.approved == accepted, cid + " ajuste combinado")
	check(not e.mente.has("abordagem"), cid + " assunto encerrado")
	check(person.request(s, e, vars).is_empty(), cid + " limite da iniciativa")
	s.ai.prepare_decision(e)
	if accepted:
		check(e.mente.personal_day.bonus > 2.0, cid + " prioridade da proposta aceita")
	else:
		check(e.v("satisfacao") < satisfaction and e.mente.personal_day.bonus < 2.0, cid + " recusa com efeito")


func _shift(cid: String) -> void:
	var s := OfficeSim.new()
	s.setup(cid, "m", 777)
	s._next_check = INF
	for i in 1700:
		s.tick(0.5)
		if s.day_over:
			break
	var habits := 0
	var requests := 0
	for e: Employee in s.staff:
		if e.mente.personal_day.done:
			habits += 1
		if e.mente.personal_day.asked:
			requests += 1
	check(s.day_over and habits > 0 and requests > 0, cid + " decisões espontâneas")
	print(cid, " · rotinas concluídas ", habits, " · iniciativas pessoais ", requests)
