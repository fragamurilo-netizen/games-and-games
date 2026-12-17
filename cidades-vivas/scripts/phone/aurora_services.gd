class_name AuroraServices
extends Node
## Apps operam em cima dos moradores, do relógio, da malha viária e do bolso da partida.
## Nenhuma conversa usa número, contato ou aplicativo do mundo real.

signal changed
const MIN_JOB_DISTANCE := 19.0
const SAVE := "user://save/aurora_os.json"

var game: Node
var cfg := {}
var contacts := {}
var inbox: Array = []
var diary := {}
var prefs := {"alto_contraste":false, "silencioso":false, "texto_grande":false}
var stats := {"metros":0.0, "treinos":0, "minutos_treino":0.0}
var radio: AuroraRadio
var delivery := {}
var route_job := {}
var ride_pick := {}
var _store := false
var _period := 0.0
var _training_at := -1.0
var _last_pos := Vector3.INF
var _rider: Person
var _courier: Person
var _carrier: Vehicle
var _date_person: Person


func setup(g: Node, opts: Dictionary, save_enabled: bool) -> void:
	game = g
	_store = save_enabled
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/phone/aurora.json"))
	if raw is Dictionary:
		cfg = raw
	radio = AuroraRadio.new()
	add_child(radio)
	radio.configure(cfg.get("radio", []))
	if opts.get("continuar", false):
		load_progress()
	elif _store:
		save_progress()
	_sync_contacts()


func _key(p: Person) -> String:
	if Game.domestic and p.household >= 0:
		var key: String = Game.domestic._key_for(p)
		if not key.is_empty():
			return key
	return "%s|%s|%d" % [p.first, p.last, p.age]


func person(key: String) -> Person:
	for p: Person in game.sim.people:
		if _key(p) == key and p.alive():
			return p
	return null


func _sync_contacts() -> void:
	var new_contact := false
	for p: Person in game.sim.people:
		if not p.rel.has(-1) or not p.alive() or p.relation_to(-1) in ["inimigo", ""]:
			continue
		var key := _key(p)
		if not contacts.has(key):
			contacts[key] = {"nome":p.display_name(), "idade":p.age}
			new_contact = true
	if new_contact:
		changed.emit()
		_record()


func _building(template: String) -> Building:
	for b: Building in game.city.buildings:
		if b.lot.get("predio", "") == template:
			return b
	return null


func bakery() -> Building:
	return _building(String(cfg.get("entrega", {}).get("coleta", "")))


func mark(p: Vector3) -> void:
	game.hud.set_waypoint(p)


func add_message(who: String, body: String, action := "") -> void:
	if inbox.size() >= 48:
		inbox.pop_front()
	inbox.append({"de":who, "texto":body, "hora":Clock.hhmm(), "acao":action})
	if not prefs.silencioso:
		game.hud.toast("Aurora OS · mensagem de %s" % who, "info")
	changed.emit()
	_record()


func _maybe_offer() -> void:
	if not Game.domestic or bakery() == null or not Clock.in_window(Clock.hour_f(), 6.0, 11.0):
		return
	var tag := "oferta_%d" % Clock.day()
	if diary.get("ultima_oferta", "") == tag:
		return
	for p: Person in game.sim.people:
		if p.job != "caixa_padaria" or not contacts.has(_key(p)):
			continue
		diary["ultima_oferta"] = tag
		add_message(p.display_name(), cfg.mensagens.turno, "turno")
		return


func set_shift() -> bool:
	var b := bakery()
	if b == null or not Game.domestic:
		return false
	var day := Clock.day() + (1 if Clock.hour_f() >= 12.0 else 0)
	var days: Array = Game.domestic.cfg.diaria.dias
	for i in 7:
		if SimWorld._has_day(days, (Clock.weekday() + day - Clock.day()) % 7):
			break
		day += 1
	diary["diaria"] = {"dia":day, "hora":8, "lembrado":false}
	mark(b.entrance_world)
	add_message(b.display_name, cfg.mensagens.turno_sim)
	_record()
	return true


func _check_reminders() -> void:
	var shift_: Dictionary = diary.get("diaria", {})
	if not shift_.is_empty() and not shift_.get("lembrado", false) and int(shift_.dia) == Clock.day() and Clock.in_window(Clock.hour_f(), 7.5, 12.0):
		shift_["lembrado"] = true
		add_message("Agenda", "Lembrete: o caixa da manhã funciona das 8h ao meio-dia.", "rota_turno")


func ride_as_passenger(option: Dictionary) -> bool:
	if game.player.mode == Player.TAXI and is_instance_valid(game.player._taxi):
		game.player._taxi_go(option)
		return game.player._taxi_dest != Vector3.ZERO
	if game.player.mode != Player.FOOT or game.traffic.nearest_taxi(game.player.global_position, 400.0) == null:
		return false
	ride_pick = option
	game.player._call_taxi()
	return is_instance_valid(game.player._taxi)


func order(item: String) -> bool:
	if not delivery.is_empty() or not cfg.entrega.pratos.has(item) or not Game.domestic:
		return false
	var shop := bakery()
	if shop == null or not shop.is_open_at(Clock.hour_f(), Clock.weekday()):
		return false
	var food: Dictionary = DB.items.get(item, {})
	var price := int(food.get("preco", 0)) + int(cfg.entrega.taxa)
	var dst: Vector3 = game.sidewalk_near(game.player.global_position)
	if price > Game.money or dst.distance_to(shop.entrance_world) > 220.0:
		return false
	var worker := _neighbor(shop.entrance_world, 200.0)
	if worker == null:
		return false
	delivery = {"item":item, "preco":price, "ponto":dst, "fim":Clock.minutes + 95.0,
		"coleta":shop.entrance_world, "fase":"coleta"}
	_courier = worker
	game.sim._go_free(worker, "entrega_aurora", shop.entrance_world)
	add_message(cfg.entrega.servico, "O entregador está indo buscar o pedido na padaria.")
	return true


func receive_order() -> bool:
	if delivery.get("fase", "") != "espera" or Game.money < int(delivery.preco) or _courier == null:
		return false
	if game.player.global_position.distance_to(_courier.pos) > 3.0:
		return false
	Game.add_money(-int(delivery.preco))
	_courier.money += int(cfg.entrega.taxa)
	var food: Dictionary = DB.items.get(delivery.item, {})
	Game.domestic.needs["fome"] = minf(1.0, float(Game.domestic.needs.fome) + float(food.get("fome", 0.18)))
	_release_guest(_courier)
	_courier = null
	delivery.clear()
	game.hud.set_waypoint(Vector3.INF)
	add_message(cfg.entrega.servico, "Pedido entregue. Boa refeição.")
	if _store:
		Game.domestic.save_progress()
	return true


func _neighbor(c: Vector3, max_d: float, delivery_stop := false) -> Person:
	var out: Person
	for p: Person in game.sim.people:
		# A IA continua escolhendo trabalho e descanso: não se retira quem já
		# está em atividade, com medo, em deslocamento ou no turno de outro emprego.
		if p.state != Person.IDLE and not (p.state == Person.ACT and p.goal.get("act", "") == "esperar_livre"):
			continue
		if not p.is_adult() or not p.alive() or p.fear > 0.28 or p == _courier or p == _rider or p == _date_person:
			continue
		if not p.job.is_empty() and game.sim._on_shift(p, Clock.hour_f(), Clock.weekday(), 0.45):
			continue
		var dist := p.pos.distance_to(c)
		if dist < max_d and dist > 7.5:
			# A calçada do cliente mais próximo pode coincidir com o ponto
			# de coleta. Não descarte os demais pedidos do bairro nesse caso.
			if delivery_stop and game.sidewalk_near(p.pos).distance_to(c) < MIN_JOB_DISTANCE:
				continue
			max_d = dist
			out = p
	return out


func begin_work(deliver := false) -> bool:
	if not route_job.is_empty() or game.player.mode != Player.DRIVE or not is_instance_valid(game.player.vehicle):
		return false
	var carrier: Vehicle = game.player.vehicle
	var seat := -1
	for i in carrier.parts.seats.size():
		if carrier.parts.seats[i].get("papel", "") in ["passageiro", "carona"]:
			seat = i
			break
	if seat < 0 and not deliver:
		return false
	var b := bakery()
	if b == null:
		return false
	var pickup: Vector3 = game.sidewalk_near(b.entrance_world if deliver else game.player.global_position)
	var guest := _neighbor(pickup, 180.0, deliver)
	if guest == null:
		return false
	var dst: Vector3 = game.sidewalk_near(guest.pos if deliver else _town_drop(pickup))
	if dst.distance_to(pickup) < MIN_JOB_DISTANCE:
		return false
	_carrier = carrier
	_rider = guest
	var pay := int(cfg.corrida.tarifa_base) + int(pickup.distance_to(dst) * float(cfg.corrida.por_metro))
	route_job = {"modo":"entrega" if deliver else "corrida", "fase":"coleta", "origem":pickup,
		"destino":dst, "valor":pay, "banco":seat, "fim":Clock.minutes + 110.0}
	game.sim._go_free(guest, "entrega_aurora" if deliver else "corrida_aurora", dst if deliver else pickup)
	mark(pickup)
	add_message(cfg.corrida.servico, "Serviço aceito. Pare no ponto de coleta marcado.")
	return true


func _town_drop(from: Vector3) -> Vector3:
	var best := 50.0
	var pt := Vector3.ZERO
	for d: Dictionary in game.destinations():
		var c: Vector3 = d.pos
		var dist := c.distance_to(from)
		if dist > best and dist < 210.0:
			best = dist
			pt = c
	return pt if pt != Vector3.ZERO else from + Vector3(50, 0, 0)


func work_advance() -> bool:
	if route_job.is_empty() or game.player.mode != Player.DRIVE or game.player.vehicle != _carrier or absf(_carrier.speed) > 1.6:
		return false
	if route_job.fase == "coleta":
		if _carrier.global_position.distance_to(route_job.origem) > 9.0:
			return false
		if route_job.modo == "corrida":
			if _rider == null or not _rider.alive() or _rider.pos.distance_to(route_job.origem) > 6.0:
				return false
			_rider.state = Person.RIDE
			_rider.ride = {"v":_carrier, "seat":route_job.banco}
			_rider.bid = -1
			_rider.pos = _carrier.global_position
		route_job["fase"] = "trajeto"
		mark(route_job.destino)
		changed.emit()
		return true
	if _carrier.global_position.distance_to(route_job.destino) > 9.0:
		return false
	if route_job.modo == "entrega" and (_rider == null or _rider.pos.distance_to(route_job.destino) > 17.0):
		return false
	var award := int(route_job.valor)
	# Limpa o serviço antes de pagar, inclusive na mesma janela de interface.
	cancel_work()
	Game.add_money(award)
	if Game.domestic and _store:
		Game.domestic.save_progress()
	add_message(cfg.corrida.servico, "Serviço concluído. Você recebeu R$ %d." % award)
	return true


func cancel_work() -> void:
	if _rider != null and _rider.alive() and _rider.state == Person.RIDE:
		_rider.pos = game.sidewalk_near(_carrier.global_position) if is_instance_valid(_carrier) else Vector3.ZERO
		_rider.ride.clear()
		_rider.state = Person.IDLE
		_rider.pose = "em_pe"
	_release_guest(_rider)
	_rider = null
	_carrier = null
	route_job.clear()
	game.hud.set_waypoint(Vector3.INF)
	changed.emit()


func _release_guest(p: Person) -> void:
	if p != null and p.alive() and String(p.goal.get("act", "")) in ["entrega_aurora", "corrida_aurora", "encontro_aurora"]:
		p.state = Person.IDLE
		p.pose = "em_pe"
		p.goal.clear()


func eligible(p: Person) -> bool:
	if p == null or not p.is_adult() or not p.alive() or p.fear > 0.25 or p.relation_to(-1) == "inimigo":
		return false
	for rel: Dictionary in p.rel.values():
		if rel.get("tipo", "") in ["conjuge", "namoro", "namorado", "namorada"]:
			return false
	return contacts.has(_key(p))


func invite(p: Person) -> bool:
	if not eligible(p):
		return false
	if diary.get("encontro", {}).get("dia", -1) == Clock.day():
		return false
	if diary.get("ultima_pessoa", "") == _key(p) and int(diary.get("ultima_tentativa", -999)) + 2 >= Clock.day():
		return false
	diary["ultima_pessoa"] = _key(p)
	diary["ultima_tentativa"] = Clock.day()
	# Uma conversa e interesse em comum contam; convite não garante aceitação.
	if float(p.rel.get(-1, {}).get("afeto", 0.0)) < 0.24 or p.mood() < -0.25 or game.sim._on_shift(p, Clock.hour_f(), Clock.weekday(), 0.6):
		add_message(p.display_name(), cfg.mensagens.encontro_nao)
		return false
	var wp: Vector3 = game.sidewalk_near(Vector3(0, 0, 44))
	diary["encontro"] = {"dia":Clock.day(), "fim":Clock.minutes + 100.0, "contato":_key(p),
		"ponto":[wp.x, wp.y, wp.z], "status":"marcado"}
	mark(wp)
	add_message(p.display_name(), cfg.mensagens.encontro_sim)
	return true


func cancel_date() -> void:
	_release_guest(_date_person)
	_date_person = null
	diary.erase("encontro")
	_record()
	changed.emit()


func _process(delta: float) -> void:
	if game == null:
		return
	var pl: Player = game.player
	var inside := pl.mode == Player.DRIVE and is_instance_valid(pl.vehicle) and not pl.vehicle.is_light()
	if inside != radio.in_vehicle:
		radio.in_vehicle = inside
		radio.refresh_gain()
	_period -= delta
	if _period > 0.0:
		return
	_period = 0.4
	var here := pl.global_position
	var dist := here.distance_to(_last_pos)
	if pl.mode == Player.FOOT and dist < 10.0:
		stats["metros"] = float(stats.metros) + dist
	_last_pos = here
	_sync_contacts()
	_maybe_offer()
	_check_reminders()
	if not ride_pick.is_empty() and pl.mode == Player.TAXI and pl._taxi_dest == Vector3.ZERO:
		ride_as_passenger(ride_pick)
		ride_pick.clear()
		changed.emit()
	_update_jobs()


func begin_training() -> void:
	_training_at = Clock.minutes


func finish_training() -> void:
	if _training_at < 0:
		return
	var elapsed := clampf(Clock.minutes - _training_at, 0.0, 90.0)
	_training_at = -1.0
	if elapsed < 5:
		return
	stats["treinos"] = int(stats.treinos) + 1
	stats["minutos_treino"] = float(stats.minutos_treino) + elapsed
	if Game.domestic:
		Game.domestic.needs["energia"] = maxf(0.0, float(Game.domestic.needs.energia) - elapsed * 0.004)
	_record()


func _update_jobs() -> void:
	if not route_job.is_empty() and (not is_instance_valid(_carrier) or Clock.minutes > float(route_job.fim) or _rider == null or not _rider.alive()):
		cancel_work()
		add_message(cfg.corrida.servico, "O serviço foi cancelado e não gerou pagamento.")
	if not route_job.is_empty() and route_job.modo == "corrida" and _rider.state == Person.RIDE:
		_rider.pos = _carrier.global_position
	if not route_job.is_empty() and route_job.modo == "entrega" and _rider.pos.distance_to(route_job.destino) < 4.0:
		_rider.state = Person.ACT
		_rider.act_until = float(route_job.fim)
	if not delivery.is_empty():
		if Clock.minutes > float(delivery.fim) or _courier == null or not _courier.alive():
			_release_guest(_courier)
			_courier = null
			delivery.clear()
			add_message(cfg.entrega.servico, "O pedido expirou e você não foi cobrado.")
		elif delivery.fase == "coleta" and _courier.pos.distance_to(delivery.coleta) < 4.0:
			delivery["fase"] = "rua"
			game.sim._go_free(_courier, "entrega_aurora", delivery.ponto)
			mark(delivery.ponto)
			add_message(cfg.entrega.servico, cfg.mensagens.entrega)
		elif delivery.fase == "rua" and _courier.pos.distance_to(delivery.ponto) < 4.0:
			delivery["fase"] = "espera"
			_courier.state = Person.ACT
			_courier.act_until = float(delivery.fim)
			changed.emit()
	var date: Dictionary = diary.get("encontro", {})
	if date.is_empty() or date.get("status") != "marcado":
		return
	if Clock.minutes >= float(date.fim):
		cancel_date()
		return
	var friend := person(date.contato)
	if not eligible(friend):
		cancel_date()
		return
	var pt := DB.v3(date.ponto)
	if _date_person == null and friend.state == Person.IDLE:
		_date_person = friend
		game.sim._go_free(friend, "encontro_aurora", pt)
	if _date_person != null and _date_person.pos.distance_to(pt) < 5.0 and game.player.global_position.distance_to(pt) < 5.0:
		date["status"] = "realizado"
		var rel: Dictionary = friend.rel[-1]
		rel["afeto"] = minf(1.0, float(rel.get("afeto", 0.0)) + 0.07)
		friend.remember(Clock.minutes, "Encontrou o jogador no calçadão")
		_date_person = null
		add_message(friend.display_name(), "Gostei de conversar com você no calçadão.")


func _record() -> void:
	if _store:
		save_progress()


func save_progress(path := SAVE) -> bool:
	var full := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var f := FileAccess.open(full + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"v":1, "contatos":contacts, "mensagens":inbox, "agenda":diary,
		"ajustes":prefs, "saude":stats, "radio":radio.snapshot()}))
	f.flush()
	f.close()
	return DirAccess.rename_absolute(full + ".tmp", full) == OK


func load_progress(path := SAVE) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or int(d.get("v", 0)) != 1:
		return false
	contacts = d.get("contatos", {})
	inbox = d.get("mensagens", [])
	diary = d.get("agenda", {})
	prefs.merge(d.get("ajustes", {}), true)
	stats.merge(d.get("saude", {}), true)
	radio.restore(d.get("radio", {}))
	changed.emit()
	return true
