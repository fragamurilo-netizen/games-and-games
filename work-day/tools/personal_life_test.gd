extends Node
## Teste de integração do turno, conversas, decisões de noite e memória entre sessões.
var checks := 0
var failures := 0
var sim: OfficeSim
var e: Employee
var o: Employee
var extra: Employee
var goals := {}


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_calendar(cid)
		_chat(cid)
		_friends(cid)
		_incidents(cid)
		_persistence(cid)
		print("Vida autônoma · ", cid, " · ", checks, " verificações · falhas ", failures)
	_check(goals.size() == 72, "72 objetivos únicos")
	print("Metas ", goals.size(), " · verificações ", checks, " · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s · %s" % [sim.company.id, reason])


func _fixture(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 17)
	sim.hour = 10.25
	sim._next_check = INF
	e = sim.staff[0]
	o = sim.staff[1]
	extra = sim.staff[2]
	for p: Employee in sim.staff:
		sim._release(p)
		p.act = DB.activities.trabalhar
		p.phase = "fazendo"
		p.status = "presente"
		p.pos = sim.layout.room_center("O")
		p.act_left = 80
		p.moving = false
		p.slot = {}
		p.estado.simpatia = 95
		p.estado.respeito = 88
		p.estado.estresse = 5
		p.estado.medo = 3
		p.estado.fome = 20
		p.estado.bexiga = 20
		p.relacoes.clear()
		p.mente.erase("peer_plan")
		sim.ai._next_scan[p.id] = INF
	sim.boss.pos = e.pos + Vector3(0.65, 0, 0)


func _calendar(cid: String) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", 83)
	for p: Employee in sim.staff:
		var life: Dictionary = p.mente.personal
		_check(life.goal == sim.ai.life.data.career[cid][p.id][0], "meta escrita de " + p.id)
		_check(not goals.has(life.goal) and DB.activities.has(life.action), p.id + " atividade da meta")
		goals[life.goal] = true
	var counts := {}
	for i in 2:
		sim._next_check = INF
		for minute in 1600:
			sim.tick(0.5)
			if sim.day_over:
				break
		_check(sim.day_over, "horário de saída")
		var progress := 0
		for p: Employee in sim.staff:
			if p.gone():
				continue
			var life: Dictionary = p.mente.personal
			_check(life.diary.size() == i + 1 and life.steps <= i + 1, "uma noite e no máximo uma etapa por turno de " + p.id)
			var mode: String = life.diary[0].mode
			counts[mode] = counts.get(mode, 0) + 1
			_check(not life.diary[0].line.contains("{"), "campos da noite " + mode)
			if p.mente.life_shift.done:
				progress += 1
		_check(progress > 0, "iniciativas independentes")
		print(cid, " · dia ", i+1, " · iniciativas ", progress, " · escolhas ", counts)
		if i == 0:
			sim.next_day()
	_check(counts.size() >= 3, "rotinas distintas")


func _say(who: Employee, typed: String, choice: String) -> String:
	var reply := sim.ai.chat(who.id, typed)
	_check(reply.get("intencao") == "dialogo_" + choice, typed + " → " + str(reply))
	_check(not reply.fala.is_empty() and not "{" in reply.fala and not "#" in reply.fala, "texto final " + typed)
	if sim.company.id == "agencia":
		print(typed, " → ", reply.fala)
	return reply.fala


func _chat(cid: String) -> void:
	_fixture(cid)
	var p: Dictionary = e.mente.personal
	var action: String = p.action
	var s: Dictionary = e.mente.life_shift
	s.start = 15.0
	_check(sim.ai.life.bonus(e, action) == 0.0, "fora do horário preferido")
	_say(e, "Qual é sua meta?", "personal_start")
	_say(e, "Qual o próximo passo?", "personal_next")
	_check("Pode sim" in Dialogue.Continuity.suggestions(sim, e), "oferecer tempo")
	_say(e, "Pode sim", "personal_yes")
	_check(sim.ai.life.bonus(e, action) > 1.0, "prioridade do acordo")
	e.estado.bexiga = 90
	_check(sim.ai.life.bonus(e, action) == 0.0, "necessidade urgente")
	e.estado.bexiga = 10
	e.act = DB.activities[action]
	e.moving = true
	sim.ai.life.tick(e, 20.0)
	_check(p.steps == 0, "chegar primeiro")
	e.moving = false
	e.fala = ""
	sim.ai.life.tick(e, 2.0)
	_check(p.steps == 0, "permanecer em atividade")
	sim.ai.life.tick(e, 4.0)
	sim.ai.life.tick(e, 10.0)
	_check(p.steps == 1 and not e.fala.is_empty(), "uma etapa e um comentário")
	_say(e, "Como foi sua noite?", "personal_new")
	e.estado.medo = 85
	_say(e, "Com quem você anda?", "personal_quiet")
	_check(p.shared.is_empty(), "privacidade")
	e.estado.medo = 5
	_say(e, "Com quem você anda?", "personal_friend")
	_check(p.friend in p.shared.friend, "amizade fora da empresa")
	_say(e, "Como vai a família?", "personal_kids" if e.vida.filhos > 0 else "personal_home")
	_say(o, "Qual o próximo passo?", "personal_next")
	_say(o, "Hoje não", "personal_no")
	_check(not o.mente.life_shift.approved and o.mente.life_shift.asked, "respeitar a resposta")
	o.hora_extra = true
	extra.mente.life_shift.contact = "family"
	extra.mente.personal.distance = 0.75
	extra.act = DB.activities.enrolar
	sim.ai.life.tick(extra, 3.0)
	_check(extra.mente.life_shift.sent and extra.mente.personal.distance < 0.75, "contato familiar pelo celular")
	_say(extra, "Como está sua rotina?", "personal_sent_family")
	sim._end_day()
	_check(sim.ai.life.message(e) != "" and sim.ai.life.message(o) == "", "retorno após o acordo")
	_check(o.mente.personal.diary[0].mode == "extra", "hora extra adia planos")
	sim.ai.life.finish_day()
	_check(p.diary.size() == 1, "uma decisão por noite")
	sim.next_day()
	sim._arrive_office(e, true)
	var energy := o.v("energia")
	sim._arrive_office(o, true)
	_check(o.v("energia") < energy, "custo no dia seguinte")
	_say(e, "Como foi sua noite?", "personal_night")
	_check(p.shared.night == p.diary[0].line and sim.ai.life.message(e) == "", "retomada da decisão real")
	_say(e, "Qual sua meta?", "personal_goal")
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.show_person(e.id)
	hud._profile_tabs.current_tab = 2
	_check(hud._panel_box.find_child("PersonalLife", true, false) != null, "plano no perfil")
	hud.queue_free()


func _friends(cid: String) -> void:
	_fixture(cid)
	e.mente.personal.action = "conversar"
	for p: Employee in [e, o]:
		p.estado.social = 92
		p.estado.energia = 95
		p.tracos.sociabilidade = 1.0
		p.mente.personal.fatigue = 0.0
		p.mente.personal.distance = 0.0
		p.vida.filhos = 0
		p.vida.estado_civil = "solteiro"
	e.rel(o.id).amizade = 93
	o.rel(e.id).amizade = 93
	o.rel(e.id).boundary = true
	_check(sim.ai.life._affinity(e, o) == 0.0, "respeitar limite de um lado")
	o.rel(e.id).boundary = false
	o.estado.estresse = 95
	sim.social.begin(e, o, 1, 10, "", 0.0)
	sim.social.advance(e, o, 1, 13)
	sim.social.advance(e, o, 1, 16)
	_check(e.mente.personal.steps == 0, "recusa não conta para a meta")
	o.estado.estresse = 0
	var opening := sim.social.begin(e, o, 1, 110, "", 0.0)
	_check(e.mente.personal.goal in opening, "objetivo na conversa")
	sim.social.advance(e, o, 1, 113)
	sim.social.advance(e, o, 1, 116)
	_check(e.mente.personal.steps == 1 and e.mente.life_shift.partner == o.id, "colaboração aceita")
	sim.ai.life.data.settings.meet = "2.0"
	sim.ai.life.finish_day()
	_check(e.mente.personal.diary[0].peer == o.id and o.mente.personal.diary[0].peer == e.id, "encontro recíproco")
	_check(extra.mente.personal.diary[0].peer == "", "não inventa um encontro")
	_check(e.mente.personal.diary[0].line.replace(o.apelido, "#") == o.mente.personal.diary[0].line.replace(e.apelido, "#"), "mesma atividade para a dupla")
	sim.next_day()
	sim._arrive_office(e, true)
	sim._arrive_office(o, true)
	_check(sim.ai.life.peer_weight(e, o) > 0.0, "escolha de companhia no dia seguinte")
	var talk := sim.ai.life.peer_exchange(e, o)
	_check(talk.has("open") and o.apelido in talk.open and sim.ai.life.peer_exchange(e, o).is_empty(), "lembrança comum sem repetição")


func _incidents(cid: String) -> void:
	_fixture(cid)
	var people: Array[String] = [o.id]
	sim.ai.world.notice("incident", e, {"kind":"punch", "outcome":"hurt", "people":people})
	_check(sim.ai.world._find(e, "incident").get("sense") == "self", "vítima")
	_check(sim.ai.world._find(o, "incident").get("sense") == "seen", "testemunha")
	_check(sim.ai.world._find(extra, "incident").is_empty(), "sem contato visual")
	_check(sim.ai.world.share(o, extra).is_empty() and sim.ai.world.recall(o).is_empty(), "sem boato nem divulgação nos PCs")
	_check(e.apelido in _say(o, "O que aconteceu aqui?", "world_fact"), "nome de quem presenciou")
	_say(o, "O que você achou?", "world_end")
	_say(o, "Você está bem?", "world_end")
	_say(e, "Qual sua meta?", "personal_unsafe")
	_check(not e.apelido in _say(extra, "E a agressão?", "world_end"), "quem não viu não identifica")
	sim.ai.world.notice("incident", e, {"kind":"shoot", "outcome":"fatal", "people":people})
	_check(sim.ai.world._find(o, "incident").outcome == "fatal", "desfecho grave")
	e.mente.casualty = "fatal"
	_check(sim.ai.chat(e.id, "Oi").has("erro"), "sem conversa durante socorro")
	sim._end_day()
	_check(o.mente.personal.diary[0].mode == "support" and e.mente.personal.diary.is_empty(), "apoio à testemunha e ausência da vítima")
	_fixture(cid)
	sim.ai.world.notice("incident", e, {"kind":"prank", "outcome":"humiliated", "people":[o.id]})
	_check(sim.ai.world._find(o, "incident").activity == "prank" and sim.ai.world._find(e, "incident").sense == "self", "brincadeira humilhante")


func _persistence(cid: String) -> void:
	_fixture(cid)
	e.mente.personal.steps = 2
	o.mente.personal.steps = o.mente.personal.total
	sim._end_day()
	sim.social._persist = true
	sim.social._company = "test_life_" + cid
	sim.save_social()
	var fresh := OfficeSim.new()
	fresh.setup(cid, "m", 17)
	fresh.social._company = sim.social._company
	fresh.social._persist = true
	fresh.social.load_company(fresh.staff)
	for employee: Employee in fresh.staff:
		employee.mente.erase("personal")
		fresh.ai.life.begin(employee)
	var a: Employee = fresh.by_id[e.id]
	var b: Employee = fresh.by_id[o.id]
	_check(a.mente.personal.steps == 2 and a.mente.personal.goal == e.mente.personal.goal, "progresso restaurado")
	_check(a.mente.personal.diary[0].line == e.mente.personal.diary[0].line, "lembrança entre sessões")
	_check(b.mente.personal.cycle == 1 and b.mente.personal.private_goal and b.mente.personal.steps == 0, "nova meta no tempo livre")
	fresh.ai.life.data.settings.hobby = "3.0"
	fresh.ai.life.finish_day()
	_check(b.mente.personal.steps == 1, "hobby só avança à noite")
