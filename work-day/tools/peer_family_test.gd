extends Node
## Vínculos de elenco, troca presencial, diário dos dois e consequências de um adiamento.
var sim: OfficeSim
var checks := 0
var failures := 0
var e: Employee
var o: Employee


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		_roster(cid)
		_couple(cid)
		_delay(cid)
		_care(cid)
		_reload(cid)
		_autonomous(cid)
		print("Vida a dois · ", cid, " · ", checks, " verificações · falhas ", failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(str(sim.company.id) + " · " + reason)


func _fixture(cid: String, seed_value: int = 777) -> void:
	sim = OfficeSim.new()
	sim.setup(cid, "m", seed_value)
	sim._next_check = INF
	var row: Array = sim.social.peers.home.data.cast[cid][0]
	e = sim.by_id[row[0]]
	o = sim.by_id[row[1]]


func _roster(cid: String) -> void:
	for seed_value: int in [1, 114, 777, 9431]:
		_fixture(cid, seed_value)
		var found := 0
		for who: Employee in sim.staff:
			var partner := sim.social.peers.partner(who)
			if partner == null:
				continue
			found += 1
			_check(sim.social.peers.partner(partner) == who, "reciprocidade")
			_check(who.idade >= 22 and who.vida.estado_civil not in ["casado","namorando","noivo","uniao"], "adulto sem outro vínculo")
			_check(not sim.bonds.willing(who) and sim.bonds.committed(who), "não aceita flerte da chefia")
			_check(sim.social.peers._interested(who, partner), "interesse do casal")
			_check(partner.apelido in sim._life_line(who, "estado_civil"), "nome na resposta sobre estado civil")
			_check(sim.social.peers.household(who).partner == partner.id, "ficha")
			_check(who.relationship_status() == "namorando" and "Namorando" in who.life_facts(true)[0][1], "ficha distingue perfil de origem e namoro atual")
		_check(found == 4, "dois casais de elenco")
	for k: String in ["edited", "boss", "married", "blocked", "age", "stress"]:
		_fixture(cid)
		for who: Employee in [e, o]:
			who.mente.erase("peer_partner")
			who.relacoes.clear()
		match k:
			"edited": o.editado = true
			"boss": sim.bonds.state(o).stage = "planned"
			"married": o.vida.estado_civil = "casado"
			"blocked": o.rel(e.id).blocked = true
			"age": o.idade = 21
			"stress": o.estado.estresse = 90
		sim.social.peers.seed_couples()
		_check(not e.mente.has("peer_partner") and not o.mente.has("peer_partner"), "proteção " + k)


func _talk(a: Employee, b: Employee, action: String) -> void:
	a.mente.peer_plan = {"kind":action, "other":b.id, "until":sim.abs_min + 12.0}
	var first := sim.social.begin(a, b, sim.day, sim.abs_min, "", 0)
	var reply := sim.social.advance(a, b, sim.day, sim.abs_min + 2.4)
	var last := sim.social.advance(a, b, sim.day, sim.abs_min + 4.7)
	_check(not first.is_empty() and reply.get("speaker") == b.id and last.get("closed", false), "três falas " + action)
	_check(not "{" in (first + reply.get("line", "") + last.get("line", "")), "campos substituídos")
	_check(sim.social.records[a.id][-1].outcome == action, "acordo " + action)
	_check(a.rel(b.id).impressions[0].kind == action and b.rel(a.id).impressions[0].kind == action, "lembrança dos dois")


func _couple(cid: String) -> void:
	_fixture(cid)
	var peers := sim.social.peers
	e.mente.peer_plan = {"kind":"peer_family", "other":o.id, "until":20.0}
	sim.social.begin(e, o, sim.day, 0.0, "", 0)
	sim.social.interrupted(e.id)
	_check(peers.household(e).agenda == "", "conversa interrompida não reserva")
	sim.abs_min += 45
	_talk(e, o, "peer_family")
	_check(o.apelido in peers.household(e).agenda and e.apelido in peers.household(o).agenda, "compromisso dos dois")
	_check(e.mente.personal.diary.is_empty(), "não ocorreu antes da noite")
	sim.ai.life.finish_day()
	sim.ai.life.finish_day()
	var a: Dictionary = e.mente.personal.diary[0]
	var b: Dictionary = o.mente.personal.diary[0]
	_check(a.mode == "couple" and a.peer == o.id and b.peer == e.id, "noite em família para ambos")
	_check(e.mente.personal.diary.size() == 1 and a.line.replace(o.apelido,"#") == b.line.replace(e.apelido,"#"), "lembrança única e coerente")
	sim.day += 1
	sim.abs_min += 1440
	sim.ai.life.begin(e)
	var friend := sim.staff[0]
	sim.ai.life.begin(friend)
	e.rel(friend.id).amizade = 40
	friend.rel(e.id).amizade = 35
	friend.estado.estresse = 15
	_check(peers.household(e).agenda == "" and peers.household(e).news == "", "encontro não vira fofoca automática")
	_check(not peers.home.share(e, o) and peers.home.share(e, friend), "pessoa de confiança diferente do par")
	_talk(e, friend, "peer_news")
	_check(peers.household(e).confidant == friend.id and not peers.household(e).news.is_empty(), "notícia na ficha")


func _delay(cid: String) -> void:
	_fixture(cid)
	e.mente.peer_plan = {"kind":"peer_evening", "other":o.id, "until":12.0}
	sim.social.begin(e, o, sim.day, 0, "", 0)
	sim.social.advance(e, o, sim.day, 2.4)
	o.hora_extra = true
	sim.social.advance(e, o, sim.day, 4.7)
	_check(sim.social.records[e.id][-1].outcome == "declined" and sim.social.peers.household(e).agenda.is_empty(), "retirada antes do fim da conversa")
	_fixture(cid)
	_talk(e, o, "peer_evening")
	var before := e.v("estresse")
	o.hora_extra = true
	sim.ai.life.finish_day()
	_check(o.mente.personal.diary[0].mode == "extra" and e.mente.personal.diary[0].peer != o.id, "hora extra cancela")
	_check(e.v("estresse") > before and "adiar" in sim.social.peers.household(e).agenda, "adiamento com efeito")
	_fixture(cid)
	_talk(e, o, "peer_evening")
	o.rel(e.id).atracao = 0
	sim.ai.life.finish_day()
	_check(e.mente.personal.diary[0].mode != "couple", "pode desistir até a saída")
	_fixture(cid)
	_talk(e, o, "peer_evening")
	sim._leave_staff(o, "demitido")
	_check(not e.mente.has("peer_partner") and not o.mente.has("peer_partner") and not e.rel(o.id).has("stage"), "desligamento limpa vínculo")
	_check(sim.social.peers.household(e).agenda == "", "desligamento limpa acordo")


func _care(cid: String) -> void:
	_fixture(cid)
	o.estado.estresse = 85
	var peers := sim.social.peers
	_check(peers._choice(e,o) == "peer_care" and peers._choice(o,e) != "peer_breakup", "apoio sem término automático")
	o.estado.estresse = 99
	_check(peers.response(e,o,"peer_care") == "declined", "pode recusar companhia")
	o.estado.estresse = 85
	_talk(e, o, "peer_care")
	_check(o.v("estresse") < 0.8 and peers.partner(o) == e, "apoio reduz estresse")
	peers.commit(o, e, "peer_breakup", "peer_breakup")
	peers.seed_couples()
	_check(peers.partner(e) == null and peers.partner(o) == null and not peers.home.accept(e,o,"peer_evening"), "sem reatar à força")


func _reload(cid: String) -> void:
	_fixture(cid)
	var key := "test_peer_family_" + cid
	sim.social._persist = true
	sim.social._company = key
	_talk(e, o, "peer_evening")
	sim.ai.life.finish_day()
	_check(sim.social.save_company(sim.staff, 1), "salva noite")
	var line: String = e.mente.personal.diary[0].line
	_fixture(cid)
	for who: Employee in [e, o]:
		who.relacoes.clear()
		for k: String in ["personal", "life_shift", "peer_partner", "peer_note"]:
			who.mente.erase(k)
	sim.social._persist = true
	sim.social._company = key
	sim.social.load_company(sim.staff)
	sim.social.peers.seed_couples()
	sim.ai.life.begin(e)
	sim.ai.life.begin(o)
	_check(sim.social.peers.partner(e) == o and sim.social.peers.household(e).agenda == "", "retoma vínculo sem agendamento")
	_check(e.mente.personal.diary[0].line == line and o.mente.personal.diary[0].peer == e.id, "salva lembranças dos dois")


func _autonomous(cid: String) -> void:
	_fixture(cid)
	for day in 2:
		for step in 1700:
			sim.tick(0.5)
			if sim.day_over:
				break
		_check(sim.day_over, "encerra expediente")
		if day == 0:
			sim.next_day()
			sim._next_check = INF
	var events := sim.social.peers.counts
	print(cid, " · ", events)
	_check(events.has("peer_evening") or events.has("peer_family"), "acordos espontâneos")
