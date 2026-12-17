extends Node
## Abre a cena usual e testa o celular e os serviços sem usar o save do jogador.

var failures: Array[String] = []
var game: Node


func _ready() -> void:
	_run.call_deferred()


func expect(ok: bool, problem: String) -> void:
	if not ok:
		failures.append(problem)


func _run() -> void:
	Clock.paused = true
	Clock.setup()
	game = load("res://scripts/game_root.gd").new()
	add_child(game)
	for i in 1300:
		if game.built:
			break
		await get_tree().process_frame
	if not game.built:
		push_error("Não chegou à entrada normal da partida.")
		get_tree().quit(1)
		return
	var phone: AuroraPhone = Game.aurora_phone
	if phone == null:
		get_tree().quit(1)
		return
	var svc := phone.services
	var pl: Player = game.player
	var shop := svc.bakery()
	expect(shop != null, "sem padaria real")
	expect(phone.layer > game.hud.layer, "o aparelho não aparece sobre o HUD")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F4
	e.pressed = true
	phone._input(e)
	expect(phone.open_now, "F4 não abre o Aurora OS")
	for app in AuroraPhone.APPS:
		phone.show_page(app[0])
		expect(phone.body.get_child_count() > 0, "App vazio: " + String(app[0]))
	var radio := svc.radio
	for station: Dictionary in radio.presets:
		expect(radio.tune(station.id), "não decodificou " + String(station.id))
		expect(radio.player.stream.get_length() > 14.0 and radio.player.stream.loop, "não há faixa contínua")
		radio.player.seek(2.1)
		await get_tree().create_timer(0.10).timeout
		# O servidor headless pode ficar sem buffers de reprodução. A troca não
		# muda o stream, a sintonia, a pausa, nem a posição registrada.
		var p0 := radio.player.get_playback_position()
		var stream := radio.player.stream
		radio.vehicle = 0.90
		radio.headphones = 0.20
		radio.in_vehicle = true
		radio.refresh_gain()
		var louder := radio.player.volume_db
		radio.in_vehicle = false
		radio.refresh_gain()
		expect(radio.player.playing and radio.player.stream == stream and radio.station == station.id and radio.player.volume_db < louder, "fone/veículo reiniciou a faixa ou não isolou volume")
		expect(radio.player.volume_db <= AuroraRadio.CEILING_DB and absf(radio.player.get_playback_position() - p0) < 0.3, "troca de saída saltou o áudio")
		radio.toggle()
		expect(radio.player.stream_paused, "pausa não suspendeu a fonte")
		radio.toggle()
		expect(not radio.player.stream_paused and radio.player.stream == stream, "retomar perdeu a faixa")
	var cashier: Person
	for p: Person in game.sim.people:
		if p.job == "caixa_padaria" and p.has_meta("historia"):
			cashier = p
			break
	expect(cashier != null, "sem caixa real para contato e mensagem")
	if cashier != null:
		cashier.rel[-1] = {"tipo":"conhecido", "afeto":0.15}
		svc._sync_contacts()
		svc._maybe_offer()
		expect(svc.contacts.has(svc._key(cashier)) and svc.inbox.size() > 0, "conversa não virou contato e notificação do turno")
		expect(svc.set_shift() and game.hud.waypoint == shop.entrance_world, "agenda não marcou padaria real")
		var age := cashier.age
		cashier.age = 17
		expect(not svc.eligible(cashier), "menor apareceu como convidável")
		cashier.age = age
		if svc.eligible(cashier):
			expect(not svc.invite(cashier), "convite sem interesse foi aceito")
	Clock.advance(60)
	svc._check_reminders()
	expect(svc.diary.diaria.lembrado, "a agenda não disparou lembrete")
	phone.hide_phone()
	pl.global_position = game.sidewalk_near(shop.entrance_world)
	var taxi: Vehicle = game.traffic.nearest_taxi(pl.global_position, 400)
	if taxi:
		expect(svc.ride_as_passenger({"pos":shop.entrance_world, "nome":shop.display_name}) and pl._taxi == taxi, "app não acionou táxi de verdade")
		if is_instance_valid(pl._taxi):
			game.traffic.free_taxi(pl._taxi)
			pl._taxi = null
		svc.ride_pick.clear()
	else:
		expect(false, "sem táxi no cenário da partida")
	for p: Person in game.sim.people:
		if p.age >= 18 and p.job.is_empty() and p.bid >= 0:
			p.state = Person.IDLE
			p.fear = 0
	expect(svc.order("coxinha"), "entregador não aceitou coleta na padaria")
	if not svc.delivery.is_empty():
		var courier := svc._courier
		expect(courier != null and courier.path.size() > 1, "entregador não recebeu rota a pé")
		if courier != null:
			# Executa a mesma chegada da IA em ordem; sem esperar todo o tempo real do trajeto.
			courier.pos = svc.delivery.coleta
			svc._update_jobs()
			courier.pos = svc.delivery.ponto
			pl.global_position = courier.pos
			svc._update_jobs()
			Game.domestic.needs["fome"] = 0.15
			var saldo := Game.money
			expect(svc.receive_order() and Game.money == saldo - 12 and float(Game.domestic.needs.fome) > 0.15, "pedido não entregou comida, saciedade e cobrança corretas")
			expect(not svc.receive_order(), "cobrança duplicada")
	var autos: Array = game.all_vehicles()
	var ride: Vehicle
	for v: Vehicle in autos:
		if is_instance_valid(v) and not v.is_taxi and not v.is_board() and v.parts.seats.size() > 1:
			ride = v
			break
	if ride != null:
		pl.mode = Player.DRIVE
		pl.vehicle = ride
		ride.speed = 0
		ride.global_position = pl.global_position
		expect(svc.begin_work(false), "não ofereceu corrida para dirigir com carro de passageiro")
		if not svc.route_job.is_empty():
			var p := svc._rider
			ride.global_position = svc.route_job.origem
			p.pos = svc.route_job.origem
			expect(svc.work_advance() and p.state == Person.RIDE, "não embarcou o passageiro")
			ride.global_position = svc.route_job.destino
			var saldo := Game.money
			expect(svc.work_advance() and p.state == Person.IDLE and Game.money > saldo, "não concluiu desembarque e pagamento")
		var base: Vector3 = game.sidewalk_near(shop.entrance_world)
		var closest := svc._neighbor(base, 180.0)
		var near: bool = closest != null and game.sidewalk_near(closest.pos).distance_to(base) < 19.0
		if near:
			print("Rango: retirada e primeira calçada ficam a %.1f m. Há outro pedido viável?" % game.sidewalk_near(closest.pos).distance_to(base))
		expect(svc.begin_work(true), "não ofereceu encomenda para trabalhar na entrega")
		if not svc.route_job.is_empty():
			var p := svc._rider
			expect(not near or p != closest, "não pulou o destino perto demais da coleta")
			expect(svc.route_job.origem.distance_to(svc.route_job.destino) >= 19.0, "aceitou uma entrega curta demais")
			ride.global_position = svc.route_job.origem
			expect(svc.work_advance(), "entregador não coletou a encomenda")
			ride.global_position = svc.route_job.destino
			p.pos = svc.route_job.destino
			var saldo := Game.money
			expect(svc.work_advance() and Game.money > saldo, "entregador não recebeu ao entregar")
		var stream := radio.player.stream
		svc._process(0.5)
		expect(radio.in_vehicle and radio.output() == "veiculo" and radio.player.stream == stream, "o modo direção não roteou o rádio")
		var bike: Vehicle
		for v: Vehicle in autos:
			if is_instance_valid(v) and v.def.get("classe", "") == "moto":
				bike = v
				break
		if bike == null:
			bike = Vehicle.new()
			bike.def = DB.vehicles["moto"]
			game.world.add_child(bike)
		pl.vehicle = bike
		svc._process(0.5)
		expect(radio.in_vehicle and radio.player.stream == stream, "a moto não preservou o stream")
		radio.route = "fone"
		expect(radio.output() == "fone" and radio.player.stream == stream, "a moto não permite fones")
		radio.route = "auto"
		pl.mode = Player.FOOT
		pl.vehicle = null
		svc._process(0.5)
		expect(not radio.in_vehicle and radio.output() == "fone" and radio.player.stream == stream, "a pé não retomou o mesmo áudio")
	else:
		expect(false, "sem carro no cenário da partida")
	# A métrica vem do próprio ato de usar um equipamento, não de um valor fixo do app.
	svc.begin_training()
	Clock.advance(9)
	svc.finish_training()
	expect(int(svc.stats.treinos) == 1 and int(svc.stats.minutos_treino) == 9, "treino não registrou duração")
	svc.prefs.silencioso = true
	var path := "/tmp/cv-aurora-test-save.json"
	expect(svc.save_progress(path), "celular não gravou mudanças")
	var n := svc.inbox.size()
	var saved_station := radio.station
	svc.inbox.clear()
	svc.diary.clear()
	svc.prefs.silencioso = false
	expect(svc.load_progress(path) and svc.inbox.size() == n and svc.diary.has("diaria") and svc.prefs.silencioso and radio.station == saved_station, "agenda, mensagens, preferências ou rádio não reapareceram")
	for problem in failures:
		print("FALHA: ", problem)
	print("Aurora OS: %d falha(s), %d mensagens, %d estações." % [failures.size(), svc.inbox.size(), radio.presets.size()])
	get_tree().quit(0 if failures.is_empty() else 1)
