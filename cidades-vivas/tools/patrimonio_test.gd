extends Node
## godot --headless --path . -- --tool=patrimonio_test
## Usa uma partida real e salva só em memória. Com Vulkan e --out=/tmp/contas,
## salva as telas do celular sobre fundo vazio para revisão de leitura.

var g: Node
var h: Node
var phone: Phone
var checks := 0
var failures := 0
var output := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = option.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		printerr("FALHA  ", label)
		failures += 1


func _shot(label: String) -> void:
	for i in 2:
		await get_tree().process_frame
	var rect := get_viewport().get_visible_rect()
	_check(rect.encloses(phone.get_node("Aurora").get_global_rect()), "Limites de " + label)
	if output != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join(label + ".png"))


func _save_load() -> void:
	SaveGame.apply(g, JSON.parse_string(JSON.stringify(SaveGame.capture(g))))


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	await get_tree().physics_frame
	h = g.household
	phone = g.phone
	phone.show_phone()
	var initial := SaveGame.capture(g)
	for app: String in phone._services.APPS:
		phone._open(app)
		_check(phone._body.text.length() > 20, app)
		await _shot(app)
	_check(Game.money == initial.dinheiro and h.ledger.is_empty(), "Consultar sem pagar")
	_bank()
	_home()
	_market()
	_calendar()
	phone.hide_phone()
	initial.erase("patrimonio")
	SaveGame.apply(g, initial)
	_check(h.finance.contas == 0 and h.market.fleet.is_empty() and h.ledger.is_empty(), "Arquivo de uma versão anterior")
	print("PATRIMÔNIO · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _bank() -> void:
	var before := Game.money
	phone._open("banco")
	phone._service_action("conta")
	phone._service_action("aplicar")
	_check(Game.money == before and phone._choices.get_child(0).text == "Cancelar", "Aplicação requer confirmação")
	phone._service_action("cancelar")
	_check(Game.money == before, "Cancelar")
	phone._service_action("aplicar")
	phone._service_action("confirmar")
	_check(Game.money == before - 100 and h.finance.reserva == 10000, "Aplicação")
	_save_load()
	_check(h.ledger.size() == 1 and h.finance.reserva == 10000, "Extrato e reserva após recarga")
	h.transaction("credito")
	h.transaction("credito")
	_check(Game.money == before - 100 + int(h.cfg.banco.credito), "Crédito uma vez")
	Clock.advance(62 * 1440)
	_check(h.finance.reserva > 10000 and h.finance.parcelas == int(h.cfg.banco.parcelas) - 2, "Dois fechamentos em um salto")
	var due := int(h.finance.contas)
	_check(h.finance.multada and due > 2 * h.instalment(), "Atraso na fatura")
	_save_load()
	_check(h.finance.contas == due, "Reabrir não fatura de novo")
	h.transaction("resgatar")
	_check(h.finance.reserva < 100, "Reserva resgatada")
	Game.add_money(-Game.money)
	h.transaction("pagar")
	_check(h.finance.contas == due, "Sem saldo não dá baixa")
	Game.add_money(due)
	h.transaction("pagar")
	_check(Game.money == 0 and h.finance.contas == 0, "Fatura quitada")


func _home() -> void:
	var tags := {}
	print("Casa ", h.address(), "  ", g.sim.player_home, "  ", h.home.entrance_world)
	_check(g.player.has_key_for(h.home, g.sim.player_home.unit), "Chave correta")
	_check(h.home.find_child("NumeroDaPorta", true, false) != null, "Número visível no hall")
	for uid: int in h.home.object_uids:
		var obj: Dictionary = g.city.index.objects[uid]
		if obj.unit == g.sim.player_home.unit:
			for tag: String in obj.tags:
				tags[tag] = true
	print("Equipamentos em casa ", tags.keys())
	_check(tags.has("fogao") and tags.has("geladeira") and tags.has("pia"), "Cozinha equipada")
	_check(h.kitchen.porcoes == 0, "Validade dos perecíveis")
	Game.add_money(350)
	var cost := int(DB.items[h.cfg.casa.compra].preco)
	h.kitchen_prompt(["geladeira"])[1].call()
	_check(Game.money == 350 - cost and h.kitchen.porcoes > 0, "Compras")
	g.daily.metabolism.body.saciedade = 0.1
	h.kitchen_prompt(["fogao"])[1].call()
	_check(h.kitchen.pratos == 1 and g.daily.metabolism.body.saciedade > 0.1, "Preparo e metabolismo")
	_save_load()
	var used := int(h.kitchen.copos)
	h.kitchen_prompt(["pia"])[1].call()
	_check(h.kitchen.pratos == 0 and h.kitchen.copos > used, "Água e louça")
	g.daily.metabolism.body.hidratacao = 0.1
	h.kitchen_prompt(["pia"])[1].call()
	_check(g.daily.metabolism.body.hidratacao > 0.1, "Hidratação")


func _market() -> void:
	phone._open("classificados")
	var items: Array = phone._services._items.duplicate()
	var car := {}
	var property := {}
	print("Ofertas ", items.size())
	for offer: Dictionary in items:
		if offer.tipo == "imovel":
			property = offer
		elif offer.tipo == "veiculo" and offer.carro.plate != "":
			car = offer
	_check(not property.is_empty() and not car.is_empty(), "Imóvel e carro anunciados")
	if property.is_empty() or car.is_empty():
		return
	var before := Game.money
	h.market.buy(car)
	_check(before == Game.money and h.market.fleet.is_empty(), "Sem saldo, sem veículo")
	Game.add_money(1000000)
	var seller: Person = g.sim.people[car.titular]
	var old := seller.money
	h.market.buy(car)
	h.market.buy(car)
	_check(h.market.fleet.size() == 1 and h.market.fleet[0] == car.carro and not car.carro.locked, "Transferência sem cópia")
	_check(seller.money == old + int(car.preco), "Recebimento do vendedor")
	var plate: String = car.carro.plate
	var at: Vector3 = car.carro.global_position
	phone._open("achar")
	phone._service_action("proximo")
	phone._service_action("gps")
	_check(g.hud.waypoint == at, "Rastreio da vaga")
	_save_load()
	var v: Vehicle = h.market.fleet.front()
	_check(v.plate == plate and v.global_position.is_equal_approx(at) and v in g.all_vehicles(), "Placa e vaga salvas")
	g.player.vehicle = v
	g.player.mode = Player.DRIVE
	v.set_mode(Vehicle.PLAYER)
	var parked := SaveGame.capture(g)
	var jp: Dictionary = parked.jogador
	_check(Vector3(jp.x, jp.y, jp.z).distance_to(at) > v.width * 0.5, "Recarga fora da carroceria")
	SaveGame.apply(g, parked)
	_check(g.player.mode == Player.FOOT and g.player.vehicle == null, "Veículo estacionado ao retomar")
	h.market.buy(property)
	_check(h.market.rents.size() == 1, "Contrato")
	var family: Dictionary = g.sim.households[property.familia]
	var funds := 0
	for id: int in family.members:
		var p: Person = g.sim.people[id]
		if p.is_adult():
			funds += p.money
	var income: int = h.market.collect()
	_check(income == mini(funds, property.aluguel), "Renda limitada ao dinheiro dos inquilinos")
	_save_load()
	_check(h.market.rents.size() == 1 and h.market.costs() > 0, "Imóveis e impostos salvos")
	var row: Dictionary = h.market.portfolio()[0]
	before = Game.money
	h.market.sell(row)
	_check(h.market.fleet.is_empty() and Game.money == before + h.market.resale(row), "Venda")
	print("Veículo ", plate, "  ·  aluguel recebido R$ ", income)


func _calendar() -> void:
	var c: RefCounted = h.calendar
	var count := 0
	for m in range(1, 13):
		count += c.month(2026, m).size()
	_check(count == 60, "Calendário de doze meses nas cinco cidades")
	_check(Time.get_date_string_from_unix_time(c._easter(2026)) == "2026-04-05", "Páscoa móvel")
	_check(Time.get_date_string_from_unix_time(c._easter(2027)) == "2027-03-28", "Páscoa no ano seguinte")
	phone._open("ingressos")
	if phone._services._items.is_empty():
		_check(false, "Há eventos próximos")
		return
	var evt: Dictionary = phone._services._items.front()
	phone._service_action("ingresso")
	phone._service_action("confirmar")
	_check(c.tickets.get(evt.id) == "pago" and g.hud.waypoint == evt.local.pos, "Bilheteria e GPS")
	_save_load()
	_check(c.tickets.get(evt.id) == "pago", "Ingresso persistente")
	c.enter(evt)
	_check(c.tickets[evt.id] == "pago", "Sem entrada antecipada")
	Clock.advance(evt.dia * 1440 + int(c.cfg.inicio) * 60 - Clock.minutes)
	g.player.global_position = evt.local.pos
	var size: int = g.player.bag.size()
	c.enter(evt)
	c.enter(evt)
	_check(c.tickets[evt.id] == "usado" and g.player.bag.size() == size + 2, "Validação única no local e no horário")
	var attended := 0
	var p := Person.new()
	for id in 100:
		p.id = id
		if not c.outing(p, int(evt.dia), evt.local.pos).is_empty():
			attended += 1
	_check(attended > 0 and attended < 50, "Público local")
	var end := Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 12, "day": 31})
	var standings: Dictionary = c.season.standings(end)
	var sum_ := 0
	for t: Dictionary in standings.ordem:
		_check(t.jogos == 22, "Ida e volta de " + t.nome)
		sum_ += int(t.saldo)
	_check(sum_ == 0, "Soma dos saldos de gols")
	_check(c.season.standings(end).ordem == standings.ordem, "Resultados reproduzíveis")
	print("Calendário ", count, " edições e ", c.season.fixtures.size(), " rodadas. Público em 100 convidados ", attended)
