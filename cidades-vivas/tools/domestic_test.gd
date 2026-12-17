extends Node
## Rodar com -- --tool=domestic_test. Entra pela mesma cena da partida.
## Não usa o save do jogador. Testa os comandos reais de interação.

var failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func expect(ok: bool, failure: String) -> void:
	if not ok:
		failures.append(failure)


func _run() -> void:
	Clock.paused = true
	Clock.setup()
	var g: Node = load("res://scripts/game_root.gd").new()
	add_child(g)
	while not g.built:
		await get_tree().process_frame
	var life: DomesticLife = Game.domestic
	var pl: Player = g.player
	var idx: WorldIndex = g.city.index
	var home: Building = idx.building(int(g.sim.sale_home.get("bid", -1)))
	expect(home != null and not g.sim.sale_home.is_empty(), "imóvel não encontrado no mapa real")
	expect(g.sim.people.filter(func(p: Person) -> bool: return p.has_meta("historia")).size() == 3, "três personagens escritos devem trabalhar na padaria")
	if home == null:
		get_tree().quit(1)
		return
	pl.global_position = home.entrance_world
	var old_money := Game.money
	life._buy_property()
	expect(Game.money == old_money, "venda não deveria aceitar saldo insuficiente")
	var unit := String(g.sim.sale_home.unit)
	expect(not pl.has_key_for(home, unit), "casa já abriu antes da compra")
	Game.add_money(1500)
	var buy := life.property_prompt(pl.global_position)
	expect(not buy.is_empty(), "não apareceu ação de compra perto da porta")
	if buy.is_empty():
		get_tree().quit(1)
		return
	buy[1].call()
	expect(pl.has_key_for(home, unit) and Game.money == old_money + 1500 - int(life.cfg.imovel.preco), "compra tem de dar chave e debitar o preço")
	var aid_objects := {}
	for o: Dictionary in idx.objects:
		if int(o["building"]) != home.bid or o["unit"] != unit:
			continue
		var slot := idx.free_slot(o)
		if slot >= 0:
			aid_objects[life.action_for(o, slot)] = o
	for pair: Array in [["dormir", "energia"], ["comer", "fome"], ["banho", "higiene"], ["descansar", "conforto"]]:
		var o: Dictionary = aid_objects.get(pair[0], {})
		# Ócio na TV também é válido quando o assento é indexado pelo uso principal.
		if o.is_empty() and pair[0] == "descansar":
			o = aid_objects.get("assistir_tv", {})
		expect(not o.is_empty(), "sem móvel doméstico de " + String(pair[0]))
		if o.is_empty():
			continue
		var slot := idx.free_slot(o)
		life.needs[pair[1]] = 0.25
		pl.global_position = o["pos"]
		pl._use(o, slot, pair[0] == "dormir")
		expect(int(o.slots[slot].user) == -2, "vaga de jogador não reservada")
		if o.slots.size() == 1:
			expect(idx.free_slot(o) == -1, "NPC pode tomar vaga do jogador")
		life._last = Clock.minutes
		Clock.advance(25)
		life._process(0.0)
		expect(float(life.needs[pair[1]]) > 0.25, "ação não recuperou " + String(pair[1]))
		if pl.mode != Player.FOOT:
			pl._stop_use()
		expect(int(o.slots[slot].user) == -1, "vaga não liberada")
	pl.global_position = home.entrance_world
	var adopts := life.pet_prompt(pl.global_position)
	expect(not adopts.is_empty(), "a família de adoção não fica disponível depois da compra")
	if not adopts.is_empty():
		adopts[1].call()
		expect(is_instance_valid(life.dog) and life.pet.id == "pingo", "adoção não instalou o cachorro em casa")
		if is_instance_valid(life.dog):
			pl.global_position = life.dog.global_position
			var fee := Game.money
			life._feed_pet()
			expect(life.pet.refeicoes == 1 and life.pet.fome == 1.0 and Game.money == fee - 4, "alimentar o pet não alterou a saciedade e o saldo")
			var bond := float(life.pet.vinculo)
			life._pet_dog()
			expect(float(life.pet.vinculo) > bond, "carinho não criou vínculo")
			life._last = Clock.minutes
			Clock.advance(60)
			life._process(0.0)
			expect(float(life.pet.fome) < 0.99, "pet não sentiu fome com o tempo")
	# Segunda, caixa de manhã: a vaga existe na padaria, sem a caixa da tarde ocupando.
	Clock.setup()
	Clock.advance(60.0)
	life._last = Clock.minutes
	var station := {}
	for o: Dictionary in idx.objects:
		if not life.job_prompt(o).is_empty():
			station = o
			break
	expect(not station.is_empty(), "caixa da manhã não foi oferecido")
	if not station.is_empty():
		var before := Game.money
		pl.global_position = station["pos"]
		var offer := life.job_prompt(station)
		offer[1].call()
		life.serve_order()
		Clock.advance(10)
		life._process(0.0)
		expect(Game.money == before, "recebeu por marcar ponto sem completar a diária")
		for i in 4:
			Clock.advance(57)
			life._process(0.0)
			life.serve_order()
		Clock.advance(2)
		life._process(0.0)
		expect(Game.money == before + 110 and not life.in_job(), "expediente de caixa não creditou a diária ao fim do turno")
	# Um funcionário fora da tela realmente vai à padaria; não ganha por aparecer.
	Clock.setup()
	g.sim._last_min = Clock.minutes
	var worker: Person
	for p: Person in g.sim.people:
		if p.has_meta("historia") and p.job == "caixa_padaria":
			worker = p
			break
	expect(worker != null, "caixa da tarde não existe")
	if worker != null:
		var base := worker.money
		var moved := false
		var worked := false
		for minute in 15 * 60:
			Clock.advance(1)
			g.sim._process(1.0)
			if worker.path.size() > 1 and worker.state == Person.WALK:
				moved = true
			if worker.state == Person.ACT and worker.goal.get("act", "") == "trabalhar_caixa":
				worked = true
			if Clock.hour_f() < 20.5:
				expect(worker.money == base, "NPC recebeu antes de fechar a folha")
		expect(moved and worked and worker.money > base, "caixa invisível não fez percurso, turno e pagamento")
		var saved_funds := worker.money
		Clock.advance(5)
		g.sim._process(1.0)
		expect(worker.money == saved_funds, "NPC recebeu duas vezes pelo turno")
	var file := "/tmp/cv-domestic-test-progress.json"
	expect(life.save_progress(file), "falha ao gravar a vida doméstica")
	var money := Game.money
	var energy := float(life.needs.energia)
	life.owned.clear()
	life.pet.clear()
	Game.add_money(500)
	life.needs.energia = 0.1
	expect(life.load_progress(file), "falha ao ler a vida doméstica")
	expect(pl.has_key_for(home, unit) and Game.money == money and is_equal_approx(float(life.needs.energia), energy), "chave, dinheiro ou necessidade perderam-se no save")
	expect(life.pet.get("id") == "pingo" and int(life.pet.get("refeicoes", 0)) == 1, "adoção e cuidados não reapareceram no save")
	for f in failures.slice(0, 16):
		print("FALHA: ", f)
	print("Vida doméstica: %d falha(s)." % failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)
