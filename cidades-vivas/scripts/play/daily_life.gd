extends Node
## Vida do jogador e serviços no celular. As ofertas só são calculadas ao abrir o
## aplicativo. A simulação acompanha os minutos do mundo, inclusive durante o sono.

const Orders = preload("res://scripts/play/local_orders.gd")
const Gym = preload("res://scripts/play/gym.gd")
const Exercise = preload("res://scripts/play/furnishing_actions.gd")
var game: Node
var market: RefCounted
var desk := Orders.new()
var cfg: Dictionary
var metabolism := preload("res://scripts/play/metabolism.gd").new()
var gym := Gym.new()
var income := 0
var deliveries := 0
var job: Dictionary
var order: Dictionary
var _shop: Dictionary
var _offer: Dictionary
var _clock := 0.0
var _confirm_until := 0
var _next_job := 0.0
var _serial := 0
var _retry := 0.0


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/cotidiano.json", {})
	desk.game = game
	desk.cfg = cfg
	metabolism.setup(g.player, cfg)
	restore({})


func snapshot() -> Dictionary:
	return {"corpo": metabolism.body.duplicate(true), "porcoes": metabolism.portions.duplicate(),
		"renda": income, "entregas": deliveries, "pedido": order.duplicate(true),
		"bico": job.duplicate(true), "proximo": _next_job, "numero": _serial}


func restore(data: Dictionary) -> void:
	_clock = Clock.minutes
	metabolism.restore(data)
	income = int(data.get("renda", 0))
	deliveries = int(data.get("entregas", 0))
	var prev := _courier()
	if prev:
		desk.release(prev)
	order = data.get("pedido", {}).duplicate(true)
	# Os moradores das células serão recriados aos poucos. Não cobrar de novo
	# ao retomar um trajeto. Um pacote já entregue continua na porta.
	if not order.is_empty():
		order.erase("id_entregador")
	_retry = 0.0
	if _tracked():
		game.hud.set_waypoint(Vector3.INF)
	job = data.get("bico", {}).duplicate(true)
	_serial = int(data.get("numero", 0))
	_next_job = float(data.get("proximo", 0.0))
	_confirm_until = 0
	_offer = {}
	_shop = {}
	if not job.is_empty():
		game.hud.set_waypoint(marker())


func _process(_delta: float) -> void:
	var mins := Clock.minutes - _clock
	if mins < 0.1:
		return
	_clock = Clock.minutes
	if Clock.day() != int(metabolism.body.dia):
		income = 0
		deliveries = 0
	if metabolism.update(mins):
		game.phone.notify("Saúde · Corrida mais lenta", "Confira alimentação, água e repouso no celular.")
	if not job.is_empty() and Clock.minutes > float(job.vence):
		_end_job()
		game.phone.notify("Bico expirado", "O prazo para a entrega terminou.")
	if not order.is_empty():
		_update_order()


func run_factor() -> float:
	return metabolism.run_factor()


func marker() -> Vector3:
	if job.is_empty():
		return Vector3.INF
	return DB.v3(job.entrega if job.coletado else job.retirada)


func _tracked() -> bool:
	return not job.is_empty() and marker().is_equal_approx(game.hud.waypoint)


func _grounded() -> bool:
	var p: Player = game.player
	return p.mode == Player.FOOT and p.carrying == null and p._thrown_t <= 0.0 and p.swim.state < Swimmer.SWIM


func _near(dest: Vector3) -> bool:
	var pos: Vector3 = game.player.global_position
	return absf(dest.y - pos.y) < 2.8 and Orders.distance(pos, dest) < 3.5


func _remaining(until: float) -> int:
	return maxi(0, ceili(until - Clock.minutes))


func _job_text() -> String:
	var record := "Hoje  ·  Entregas  %d  ·  R$ %d" % [deliveries, income]
	if not job.is_empty():
		var title := "Deixe na porta de %s\n%s" % [job.cliente, job.endereco] if job.coletado else "Retire em %s" % job.loja
		var tip := "Prazo da gorjeta encerrado."
		if Clock.minutes <= float(job.pontual):
			tip = "Gorjeta de R$ %d em até %d min" % [cfg.bico.gorjeta, _remaining(job.pontual)]
		return "%s\n\n%s\n%.0f m  ·  Use E a pé\n\nR$ %d  ·  %d min restantes\n%s" % [
			record, title, Orders.distance(game.player.global_position, marker()), job.pagamento, _remaining(job.vence), tip]
	if _next_job > Clock.minutes:
		return "%s\n\nNovas ofertas em %d min." % [record, _remaining(_next_job)]
	var from: Vector3 = game.player.global_position
	_offer = desk.customer(desk.shop(from), _serial, int(order.get("id_entregador", -1)))
	if _offer.is_empty():
		return "%s\n\nSem pedidos por aqui. Tente perto de um comércio aberto." % record
	var rain := "  ·  Inclui R$ %d de chuva" % _offer.chuva if int(_offer.chuva) else ""
	return "%s\n\n%s  ·  %.0f m\n%s para %s\n%s  ·  %d m da loja\n\nR$ %d%s\nGorjeta de R$ %d em até %d min" % [
		record, _offer.loja, Orders.distance(from, DB.v3(_offer.retirada)), _offer.produto, _offer.cliente,
		_offer.endereco, _offer.metros, _offer.pagamento, rain, cfg.bico.gorjeta, _offer.prazo]


func _end_job() -> void:
	if _tracked():
		game.hud.set_waypoint(DB.v3(job.anterior) if job.has("anterior") else Vector3.INF)
	job = {}
	_offer = {}
	_confirm_until = 0
	_next_job = Clock.minutes + float(cfg.bico.intervalo)


func _job_action() -> String:
	if game.get("careers") and not game.careers.shift.is_empty() and job.is_empty():
		return "Termine a escala antes de aceitar outra entrega."
	if not job.is_empty():
		if _grounded() and _near(marker()):
			return interact()
		if not _tracked():
			game.hud.set_waypoint(marker())
			return "Rota retomada."
		if _confirm_until < Time.get_ticks_msec():
			_confirm_until = Time.get_ticks_msec() + 4500
			return "Toque de novo para desistir sem receber."
		_end_job()
		return "Você desistiu do serviço."
	if _offer.is_empty() or _next_job > Clock.minutes or not desk.available(_offer):
		return "Oferta encerrada. Consulte os pedidos próximos."
	job = _offer
	_offer = {}
	_serial += 1
	job["coletado"] = false
	job["pontual"] = Clock.minutes + float(job.prazo)
	job["vence"] = float(job.pontual) + float(cfg.bico.tolerancia)
	if game.hud.waypoint.is_finite():
		job["anterior"] = Orders.point(game.hud.waypoint)
	game.hud.set_waypoint(marker())
	return "Siga o GPS até %s. Use E a pé." % job.loja


func _courier() -> Person:
	if not game.region or not order.has("id_entregador"):
		return null
	return game.region.person(int(order.id_entregador))


func _update_order() -> void:
	var p := _courier()
	if Clock.minutes > float(order.vence) or (p and (not p.alive() or p.state == Person.FLEE)):
		var price := int(order.preco)
		desk.release(p)
		order = {}
		Game.add_money(price)
		game.phone.notify("Rango · R$ %d devolvidos" % price, "O pedido não pôde ser entregue a tempo.")
		return
	if order.pronto:
		return
	if p and p.state == Person.ACT and p.label == cfg.rango.espera and Orders.distance(p.pos, DB.v3(order.entrega)) < 3.5:
		order.pronto = true
		order.vence = p.act_until
		game.phone.notify("Rango chegou · Retire com E", "Volte ao ponto do pedido em %d min." % _remaining(p.act_until))
	elif not order.has("id_entregador") and Clock.minutes >= _retry:
		_retry = Clock.minutes + 2.0
		p = desk.courier(DB.v3(order.retirada), int(job.get("id_cliente", -1)))
		if p:
			desk.dispatch(p, order)


func _order_text() -> String:
	if not order.is_empty():
		var state := "Chegou! Retire a pé com E." if order.pronto else "A caminho com %s" % order.entregador
		var dist := Orders.distance(game.player.global_position, DB.v3(order.entrega))
		return "%s  ·  %s\n\n%s\nPonto do pedido a %.0f m\nExpira em %d min\n\nPago  ·  R$ %d" % [
			order.loja, order.produto, state, dist, _remaining(order.vence), order.preco]
	_shop = desk.shop(game.player.global_position)
	if _shop.is_empty():
		return "Não há estabelecimentos abertos por perto."
	return "%s  ·  %s\n\n%s com água  ·  R$ %d\nEntrega  ·  R$ %d\n\nReceba com E onde você está.\nEm casa, busque na portaria." % [
		_shop.loja, _shop.local, _shop.produto, int(_shop.preco) - int(_shop.frete), _shop.frete]


func _order_action() -> String:
	if not order.is_empty():
		if order.pronto and _grounded() and _near(DB.v3(order.entrega)):
			return interact()
		game.hud.set_waypoint(DB.v3(order.entrega))
		return "Ponto do pedido marcado."
	if _shop.is_empty() or not desk.available(_shop):
		return "A loja não está mais disponível."
	if not _grounded() or not game.region:
		return "Faça o pedido a pé, numa área atendida."
	var pos: Vector3 = game.player.global_position
	var place: Dictionary = game.city.index.building_at(pos)
	if place.inside:
		# Em apartamentos, a entrega fica na entrada do prédio, no térreo.
		pos = place.building.entrance_world
	if game.region.data.is_water(pos.x, pos.z):
		return "Escolha um local em terra firme."
	if Game.money < int(_shop.preco):
		return "Dinheiro insuficiente."
	var door := DB.v3(_shop.retirada)
	var p := desk.courier(door, int(job.get("id_cliente", -1)))
	if p == null:
		return "Sem entregadores livres. Tente de novo em alguns minutos."
	order = _shop
	_shop = {}
	order["pronto"] = false
	order["entrega"] = Orders.point(pos)
	desk.dispatch(p, order)
	Game.add_money(-int(order.preco))
	return "%s vai levar seu pedido." % order.entregador


func prompt() -> String:
	if not _grounded():
		return ""
	if not order.is_empty() and order.pronto and Clock.minutes <= float(order.vence) and _near(DB.v3(order.entrega)):
		return "E  Receber e comer · %s" % order.produto
	if not job.is_empty() and Clock.minutes <= float(job.vence) and _near(marker()):
		return "E  Entregar para %s" % job.cliente if job.coletado else "E  Retirar · %s" % job.produto
	var vendor: String = market.prompt() if market and market.near else ""
	if vendor != "":
		return vendor
	var station := gym.outdoor(game)
	return Exercise.outdoor(game.player, station, false) if not station.is_empty() else ""


func interact() -> String:
	if prompt() == "":
		return ""
	var message := ""
	if not order.is_empty() and order.pronto and Clock.minutes <= float(order.vence) and _near(DB.v3(order.entrega)):
		var p := _courier()
		if p:
			p.money += int(order.frete)
			desk.release(p)
		metabolism.eat(order.item, float(cfg.rango.agua))
		message = "Rango recebido · %s com água" % order.produto
		order = {}
	elif job.is_empty() or Clock.minutes > float(job.vence) or not _near(marker()):
		if market and market.near and market.prompt() != "":
			message = market.buy()
		else:
			var station := gym.outdoor(game)
			if station.is_empty():
				return ""
			message = Exercise.outdoor(game.player, station, true)
			game.hud.toast(message, "info")
			return message
	elif not job.coletado:
		job.coletado = true
		game.hud.set_waypoint(marker())
		message = "Entregue na porta de %s" % job.cliente
	else:
		var bonus := int(cfg.bico.gorjeta) if Clock.minutes <= float(job.pontual) else 0
		var pay := int(job.pagamento) + bonus
		deliveries += 1
		income += pay
		_end_job()
		Game.add_money(pay)
		message = "Entrega feita · +R$ %d" % pay
		if bonus > 0:
			message += " com gorjeta"
	game.hud.toast(message, "dinheiro")
	return message


func text_for(app: String) -> String:
	match app:
		"academia": return gym.summary(game, metabolism)
		"saude": return metabolism.summary()
		"bico": return _job_text()
		"rango": return _order_text()
	return ""


func action_for(app: String) -> String:
	match app:
		"academia": return "Marcar academia no GPS" if not gym.nearest.is_empty() else ""
		"saude":
			var id := metabolism.snack()
			if id != "":
				return "Consumir · %s" % DB.items[id].nome
		"bico":
			if not job.is_empty():
				if _grounded() and _near(marker()):
					return "Entregar" if job.coletado else "Retirar pedido"
				if not _tracked():
					return "Retomar rota"
				return "Confirmar desistência" if _confirm_until >= Time.get_ticks_msec() else "Desistir do bico"
			if not _offer.is_empty() and _next_job <= Clock.minutes:
				return "Aceitar · R$ %d" % _offer.pagamento
		"rango":
			if not order.is_empty():
				if order.pronto and _grounded() and _near(DB.v3(order.entrega)):
					return "Receber e comer"
				return "Ver ponto no GPS"
			if not _shop.is_empty():
				return "Pedir · R$ %d" % _shop.preco
	return ""


func perform(app: String) -> String:
	match app:
		"academia": return gym.route(game)
		"saude": return metabolism.consume()
		"bico": return _job_action()
		"rango": return _order_action()
	return ""
