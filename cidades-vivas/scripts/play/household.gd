extends Node
## Orçamento da casa (6.6, 24 e 29). Centavos de rendimento ficam na reserva
## até formar um real inteiro. A fatura é paga pelo jogador no Banco Sol.

const Market := preload("res://scripts/play/marketplace.gd")
const Calendar := preload("res://scripts/play/calendar_events.gd")
const UI := preload("res://scripts/ui/aurora.gd")
var game: Node
var calendar := Calendar.new()
var market := Market.new()
var cfg: Dictionary
var home: Building
var ledger: Array
var finance: Dictionary
var kitchen: Dictionary
var _balance := 0
var _label := ""
var _last_month := 0


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("life/patrimonio.json", {})
	home = g.city.index.building(int(g.sim.player_home.get("bid", -1)))
	_number_door()
	calendar.setup(g)
	market.setup(self)
	restore({})
	Bus.money_changed.connect(_money_changed)
	Clock.day_changed.connect(_new_day)
	# entregas de veículo comprado na loja
	var courier := Timer.new()
	courier.wait_time = 2.0
	courier.autostart = true
	courier.timeout.connect(func() -> void: market.orders.update())
	add_child(courier)


func _number_door() -> void:
	if not home or not home.lot.has("numero_porta"):
		return
	# O identificador técnico do apartamento permanece igual nos saves.
	# A plaqueta fica no batente voltado para o hall, fora do giro da folha.
	for door: Door in home.door_for_unit(game.sim.player_home.unit):
		for sign_: float in [1.0, -1.0]:
			if home.locate(door.to_global(Vector3(0, 0.4, sign_ * 0.8))).unit != "comum":
				continue
			var label := Label3D.new()
			label.text = String(home.lot.numero_porta)
			label.font = UI.HEAD
			label.font_size = 58
			label.outline_size = 8
			label.modulate = Color("edd5a3")
			label.outline_modulate = Color("382211")
			label.pixel_size = 0.003
			label.position = Vector3(0, door.height + 0.19, sign_ * 0.12)
			label.rotation.y = PI if sign_ < 0 else 0.0
			label.name = "NumeroDaPorta"
			door.add_child(label)
			return


func _month() -> int:
	var d := Clock.date()
	return int(d.year) * 12 + int(d.month) - 1


func snapshot() -> Dictionary:
	return {"mes": _last_month, "conta": finance.duplicate(), "extrato": ledger.duplicate(true),
		"cozinha": kitchen.duplicate(), "ingressos": calendar.tickets.duplicate(),
		"compras": market.snapshot()}


func restore(data: Dictionary) -> void:
	_balance = Game.money
	_last_month = int(data.get("mes", _month()))
	ledger = data.get("extrato", []).duplicate(true)
	finance = {"reserva": 0, "parcelas": 0, "contas": 0, "vence": -1, "renda": 0, "resumo": ""}
	finance.merge(data.get("conta", {}), true)
	kitchen = {"porcoes": int(cfg.casa.estoque_inicial), "validade": Clock.day() + int(cfg.casa.validade_dias),
		"pratos": 0, "copos": 0, "forno": 0}
	kitchen.merge(data.get("cozinha", {}), true)
	calendar.tickets = data.get("ingressos", {}).duplicate()
	market.restore(data.get("compras", {}))
	# A gravação automática da hora cheia pode preceder o sinal da virada.
	if _last_month < _month() or (kitchen.porcoes > 0 and int(kitchen.validade) <= Clock.day()):
		_new_day(Clock.day())


func _money_changed(balance: int) -> void:
	var amount := balance - _balance
	_balance = balance
	if amount == 0:
		return
	var label := _label
	if label == "":
		label = "Recebimento" if amount > 0 else "Pagamento"
	ledger.push_front({"dia": Clock.date_label(), "hora": Clock.hhmm(), "descricao": label, "valor": amount, "saldo": balance})
	if ledger.size() > int(cfg.banco.extrato):
		ledger.pop_back()


func move(amount: int, description: String) -> bool:
	if Game.money + amount < 0:
		return false
	_label = description
	Game.add_money(amount)
	_label = ""
	return true


func _new_day(day: int) -> void:
	# O sono, a viagem e a prisão podem saltar mais de uma data.
	while _last_month < _month():
		_last_month += 1
		var start := Time.get_unix_time_from_datetime_dict({"year": floori(_last_month / 12.0),
			"month": _last_month % 12 + 1, "day": 1})
		var period := day - roundi((Time.get_unix_time_from_datetime_dict(Clock.date()) - start) / 86400.0)
		_close_month(period)
	if day >= int(kitchen.validade) and kitchen.porcoes > 0:
		kitchen.porcoes = 0
		game.phone.notify("Geladeira", "Os alimentos venceram. Reponha as compras em casa.")
	if day == int(finance.vence) and finance.contas > 0:
		game.phone.notify("Banco Sol", "Sua fatura de R$ %s vence hoje." % UI.amount(finance.contas))
	for evt: Dictionary in calendar.program(day):
		if calendar.tickets.get(evt.id) == "pago":
			game.phone.notify(evt.nome, "Hoje às %02dh. Veja a entrada no app Ingressos." % calendar.cfg.inicio)


func _close_month(period: int) -> void:
	var rent := market.collect()
	if rent > 0:
		move(rent, "Aluguel recebido")
	finance.renda = rent
	var interest := roundi(float(finance.reserva) * float(cfg.banco.reserva_mes))
	finance.reserva += interest
	var power := int(cfg.casa.luz) + int(kitchen.forno) * int(cfg.casa.forno_luz)
	var water := int(cfg.casa.agua) + floori(float(kitchen.copos) / float(cfg.casa.copos_por_real))
	kitchen.forno = 0
	kitchen.copos = 0
	var charge := market.costs()
	var due := power + water + int(cfg.casa.condominio) + charge
	var items := "Luz R$ %d  ·  Água R$ %d\nCondomínio R$ %d" % [power, water, int(cfg.casa.condominio)]
	if charge > 0:
		items += "\nImpostos e manutenção R$ %d" % charge
	var cars: int = market.orders.bill()
	if cars > 0:
		due += cars
		items += "\nFinanciamento de veículos R$ %s" % UI.amount(cars)
	if int(finance.parcelas) > 0:
		due += instalment()
		finance.parcelas -= 1
		items += "\nCrédito pessoal R$ %d" % instalment()
	if finance.contas > 0:
		var rate := float(cfg.casa.juros_mora_mes)
		if not finance.get("multada", false):
			rate += float(cfg.casa.multa)
			finance.multada = true
		var fee := roundi(float(finance.contas) * rate)
		items += "\nEm atraso R$ %d  ·  Encargos R$ %d" % [finance.contas, fee]
		due += fee
	else:
		finance.vence = period + int(cfg.casa.prazo_dias)
	finance.contas += due
	finance.resumo = items
	game.phone.notify("Banco Sol", "Fatura de R$ %s disponível para pagamento." % UI.amount(finance.contas))


func instalment() -> int:
	var r := float(cfg.banco.juros_emprestimo_mes)
	var n := int(cfg.banco.parcelas)
	var principal := float(cfg.banco.credito)
	return ceili(principal * r / (1.0 - pow(1.0 + r, -n))) if r > 0 else ceili(principal / n)


func transaction(op: String) -> String:
	var amount := int(cfg.banco.aplicacao)
	match op:
		"aplicar":
			if not move(-amount, "Aplicação"):
				return "Saldo insuficiente."
			finance.reserva += amount * 100
			return "R$ %d aplicados na reserva." % amount
		"resgatar":
			var cash := floori(float(finance.reserva) / 100.0)
			if cash <= 0:
				return "Ainda não há saldo para resgatar."
			finance.reserva -= cash * 100
			move(cash, "Resgate")
			return "Resgate de R$ %s." % UI.amount(cash)
		"credito":
			if finance.parcelas > 0 or finance.contas > 0:
				return "Quite as faturas e o crédito anterior."
			finance.parcelas = int(cfg.banco.parcelas)
			move(int(cfg.banco.credito), "Crédito pessoal")
			return "Crédito liberado. Primeira parcela na próxima fatura."
		"pagar":
			if finance.contas <= 0:
				return "Nenhuma fatura aberta."
			if not move(-int(finance.contas), "Fatura mensal"):
				return "Saldo insuficiente."
			finance.contas = 0
			finance.vence = -1
			finance.multada = false
			finance.resumo = ""
			return "Fatura quitada."
	return ""


func address() -> String:
	return "%s  ·  %s" % [home.display_name, home.lot.get("numero_porta", game.sim.player_home.unit)] if home else ""


func kitchen_prompt(tags: Array) -> Array:
	if "geladeira" in tags:
		if kitchen.porcoes > 0:
			return ["E  Conferir geladeira", _inspect]
		if cfg.casa.compra in game.player.bag:
			return ["E  Guardar as compras", _restock]
		var item: Dictionary = DB.items[cfg.casa.compra]
		return ["E  Repor compras  ·  R$ %d" % item.preco, _restock]
	if "fogao" in tags:
		return ["E  Preparar refeição  ·  %d min" % cfg.casa.preparo_min, _cook]
	if "pia" in tags and kitchen.pratos > 0:
		return ["E  Lavar louça", _clean]
	if "agua" in tags or "pia" in tags:
		return ["E  Beber água", _drink]
	return []


func _inspect() -> void:
	game.hud.toast("%d porções. Validade de %d dia(s). Use o fogão para preparar." % [
		kitchen.porcoes, int(kitchen.validade) - Clock.day()], "info")


func _restock() -> void:
	if kitchen.porcoes > 0:
		return
	var id := String(cfg.casa.compra)
	var food: Dictionary = game.daily.cfg.alimentos[id]
	var metabolism = game.daily.metabolism
	if id in game.player.bag:
		kitchen.porcoes = int(metabolism.portions.get(id, food.porcoes))
		game.player.bag.erase(id)
		metabolism.portions.erase(id)
	elif move(-int(DB.items[id].preco), "Compras para casa"):
		kitchen.porcoes = int(food.porcoes)
	else:
		game.hud.toast("Saldo insuficiente para as compras.", "info")
		return
	kitchen.validade = Clock.day() + int(cfg.casa.validade_dias)
	_inspect()


func _cook() -> void:
	if kitchen.porcoes <= 0 or Clock.day() >= int(kitchen.validade):
		game.hud.toast("Reponha as compras na geladeira.", "info")
		return
	if kitchen.pratos >= 3:
		game.hud.toast("Lave a louça na pia antes de cozinhar.", "info")
		return
	kitchen.porcoes -= 1
	kitchen.pratos += 1
	kitchen.forno += 1
	game.daily.metabolism.eat(cfg.casa.receita)
	Clock.advance(float(cfg.casa.preparo_min))
	game.hud.toast("Refeição pronta e consumida. Restam %d porções." % kitchen.porcoes, "info")


func _clean() -> void:
	kitchen.copos += int(kitchen.pratos) * 5
	kitchen.pratos = 0
	Clock.advance(4)
	game.hud.toast("Louça lavada.", "info")


func _drink() -> void:
	var body: Dictionary = game.daily.metabolism.body
	if body.hidratacao < 1.0:
		body.hidratacao = minf(1.0, float(body.hidratacao) + float(cfg.casa.agua_copo))
		kitchen.copos += 1
	game.hud.toast("Hidratação  ·  %d%%" % roundi(float(body.hidratacao) * 100.0), "info")
