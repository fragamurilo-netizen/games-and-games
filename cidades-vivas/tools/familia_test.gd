extends "res://tools/consequencias_test.gd"
## --tool=familia_test usa a mesma simulação pequena e os mesmos controles
## de acesso do teste de consequências. A geometria da casa é controlada.

class Home:
	extends Building
	func locate(world_pos: Vector3) -> Dictionary:
		return {"inside": absf(world_pos.x) < 1.5, "unit": "101" if absf(world_pos.z) < 2 else "102"}


class Account:
	extends RefCounted
	var home := Home.new()
	func address() -> String:
		return "Teste 101"
	func move(amount: int, _description: String) -> bool:
		if Game.money + amount < 0:
			return false
		Game.add_money(amount)
		return true


var household := Account.new()
var profile := {"nome": "Teste Família"}
var family := preload("res://scripts/life/family.gd").new()


func _act(key: String) -> String:
	var options := family.options()
	_check(options.size() <= 3 and family.text_for() != "", "Página inválida para " + key)
	_check(options.any(func(option: Array) -> bool: return option[0] == key), "Opção ausente " + key)
	return family.perform(key)


func _run() -> void:
	var home := household.home
	add_child(home)
	home.bid = 0
	home.kind = "apartamentos"
	home.entrance_world = Vector3.BACK * 10
	home.units = {"101": {"beds": [], "floor": 0}}
	city.index.buildings.append(home)
	var school := Building.new()
	school.bid = 1
	school.entrance_world = Vector3.RIGHT * 40.0
	add_child(school)
	city.index.buildings.append(school)
	sim.player_home = {"bid": 0, "unit": "101"}
	sim.school_bid = 1
	add_child(family)
	family.setup(self)
	family.restore({})
	Clock.advance(1440.0 - Clock.minute_of_day() + 600)
	_check(family.snapshot().is_empty() and Game.money == 400, "Save antigo criou gastos")
	player.age = 17
	_check(family.options().is_empty() and family.perform("pedido") != "", "Menor não inicia adoção")
	player.age = 31
	var parent := _person()
	parent.sex = "f"
	parent.looks = {"sexo": "f"}
	parent.last = "Exemplo"
	_act("planos")
	_act("adocao")
	_act("pedido")
	_check(not family.plan.is_empty() and family.children.is_empty(), "Cadastro sem adoção imediata")
	_check(_act("visita") == family.cfg.mensagens.aguardar, "Pulou espera")
	Clock.advance(1440 * int(family.cfg.visita_dias))
	player.position = Vector3.BACK * 4
	_act("visita")
	_check(hud.waypoint == home.entrance_world and family.plan.etapa == "visita", "Visita fora da unidade")
	player.position = Vector3.ZERO
	_act("visita")
	_check(family.plan.etapa == "acolher", "Visita recusada")
	family.restore(JSON.parse_string(JSON.stringify(family.snapshot())))
	Clock.advance(1440 * int(family.cfg.espera_dias))
	_act("planos")
	_act("acolher")
	_check(family.children.size() == 1 and sim.people.size() == 2, "Sem filho no mundo")
	if sim.people.size() < 2:
		get_tree().quit(1)
		return
	var p: Person = sim.people[1]
	_check(p.age == 8 and p.job == "estudante" and p.work_bid == school.bid and p.home_unit == "101", "Matrícula escolar e residência")
	_check(sim.household_of(p).has(p), "Faltou vínculo domiciliar")
	_check(not consequences.interact(p, "cafe") and consequences.choices(p).is_empty(), "Contato romântico com familiar")
	_check(consequences.talk(p) and get_tree().paused, "Conversa familiar")
	consequences._menu._choose("licao")
	_check(not get_tree().paused and int(family.children[0].nota) == 8, "Lição sem efeito")
	_check(not family.interact(p, "licao"), "Repetição de lição")
	var save: Dictionary = JSON.parse_string(JSON.stringify(family.snapshot()))
	family.restore(save)
	_check(sim.people.size() == 2 and family.children[0].nome == p.first, "Duplicação no restore")
	Game.money = 0
	Clock.advance(1440 * 7)
	_check(family.debt == int(family.cfg.cesta), "Despesa semanal não cobrada")
	_act("lar")
	_check(_act("pagar") == family.cfg.mensagens.insuficiente, "Pagamento sem saldo")
	Game.money = 400
	_act("pagar")
	_check(family.debt == 0 and Game.money == 400 - int(family.cfg.cesta), "Dívida não quitada")
	_act("preparar")
	_act("voltar")
	_act("filhos")
	_act("filho_0")
	_act("escola")
	_check(hud.waypoint == school.entrance_world and family.children[0].aviso, "Reunião à distância")
	while Clock.is_weekend():
		Clock.advance(1440)
	player.position = school.entrance_world
	_act("escola")
	_check(not family.children[0].aviso and int(family.children[0].nota) == 9, "Reunião não registrada")
	player.position = Vector3.ZERO
	# O teste de consequências cobre o namoro e o casamento. Aqui começamos com o casal unido.
	var r := consequences.record(parent)
	r.tipo = "casamento"
	r.desde = Clock.day()
	r.ultimo = Clock.day()
	r.afeto = 0.9
	r.opiniao = 0.5
	consequences.partner = parent.id
	consequences.invite = parent.id
	consequences._sync(parent, r)
	consequences.cfg.orientacao.mesmo_sexo_ate = 0
	family.begin()
	_act("planos")
	_act("gestacao")
	parent.fear = 1.0
	_act("confirmar")
	_check(family.plan.is_empty(), "Plano sem consentimento")
	parent.fear = 0.0
	parent.age = 17
	_act("confirmar")
	_check(family.plan.is_empty(), "Plano com menor")
	parent.age = 34
	_act("confirmar")
	_check(not family.plan.is_empty(), "Plano conjunto recusado")
	_act("voltar")
	_act("lar")
	_act("familia")
	_check(family._routine == Clock.day() and r.ultimo == Clock.day(), "Combinar rotina do casal")
	Clock.advance(1440 * int(family.cfg.dias_gestacao))
	_check(family.children.size() == 2 and sim.people.size() == 2, "Nascimento")
	if family.children.size() > 1:
		_check(family.children[1].guarda == "alternada", "Guarda após término")
		_check(family._weekly() == 2 * int(family.cfg.cesta) + int(family.cfg.pensao), "Pensão")
		while Clock.is_weekend():
			Clock.advance(1440)
		family.begin()
		_act("filhos")
		_act("filho_1")
		_act("acompanhar")
		_check(int(family.children[1].atividades.get("acompanhar", -1)) == Clock.day(), "Cuidado do bebê")
		_check(_act("acompanhar") == family.cfg.mensagens.tarefa, "Repetição de cuidado")
		Clock.advance(1440 * 365 * 6)
		_check(sim.people.size() == 3 and int(family.children[1].idade) == 6, "Crescimento e entrada na escola")
		var older: Person = sim.people[2]
		save = JSON.parse_string(JSON.stringify(family.snapshot()))
		older.health = 50.0
		family.restore(save)
		_check(older.health == 100.0 and sim.people.size() == 3, "Saúde restaurada")
		for day in 15:
			if family.children[1].fora:
				break
			Clock.advance(1440.0)
		_check(family.children[1].fora and older.state == Person.AWAY, "Fim de semana com o outro responsável")
		Clock.advance(1440.0 * 2)
		_check(not family.children[1].fora and older.state == Person.IDLE, "Volta da guarda compartilhada")
		consequences.record(parent).morto = true
		Clock.advance(1440.0)
		_check(family.children[1].guarda == "luto" and family._weekly() == 2 * int(family.cfg.cesta), "Luto e fim da pensão")
		family.restore({})
		_check(family.children.is_empty() and older.state == Person.AWAY and p.state == Person.AWAY, "Save anterior sem família")
	print("FAMÍLIA  ·  %d verificações, %d falhas" % [checks, fails])
	get_tree().quit(1 if fails else 0)
