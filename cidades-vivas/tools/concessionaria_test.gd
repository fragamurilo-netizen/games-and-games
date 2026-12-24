extends Node
## godot --headless --path . -- --tool=concessionaria_test
## Catálogo, app Carros, compra à vista e financiada, entrega, partida salva e a loja no mapa
## (prédio, carros expostos, vendedor, ficha e test-drive). Com Vulkan e --out=pasta salva fotos;
## --so=app ou --so=loja fotografa só uma parte.

var g: Node
var h: Node
var phone: Phone
var market: RefCounted
var checks := 0
var failures := 0
var output := ""
var only := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = option.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(output)
		if option.begins_with("--so="):
			only = option.trim_prefix("--so=")
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHA  ", label)


func _shot(label: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if output != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join(label + ".png"))


func _run() -> void:
	_catalog()
	# sem placa de vídeo a cidade leva minutos por foto: o 3D só liga nas fotos da loja
	get_viewport().disable_3d = output != ""
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.built:
		await g.ready_to_play
	await get_tree().physics_frame
	h = g.household
	phone = g.phone
	market = h.market
	Clock.advance(fposmod(10.0 * 60.0 - Clock.minute_of_day(), 1440.0))
	while Clock.weekday() == 0:
		Clock.advance(1440.0)
	if only != "loja":
		await _app()
		_buy()
	if only != "app":
		await _store()
	print("CONCESSIONÁRIAS · %d verificações · %d falhas" % [checks, failures])
	if output != "":
		OS.kill(OS.get_process_id())
	get_tree().quit(1 if failures else 0)


func _catalog() -> void:
	var ids := CarCatalog.ids()
	_check(ids.size() >= 80, "Catálogo com %d veículos" % ids.size())
	var names := {}
	for id: String in ids:
		_check(not CarCatalog.entry(id).is_empty(), "Anúncio de " + id)
		_check(not names.has(CarCatalog.full_name(id)), "Nome repetido: " + CarCatalog.full_name(id))
		names[CarCatalog.full_name(id)] = true
		_check(CarCatalog.cfg()["segmentos"].has(CarCatalog.segment(id)), "Segmento de " + id)
		for view: String in CarCatalog.VIEWS:
			_check(CarCatalog.photo(id, view) != null, "Foto %s de %s" % [view, id])
		_check(CarCatalog.specs(id).size() == 7, "Ficha de " + id)
		_check(not CarCatalog.store(CarCatalog.store_of(id)).is_empty(), "Loja de " + id)
	for s: Dictionary in CarCatalog.cfg()["lojas"]:
		for id: String in s["vitrine"] + s["patio"]:
			_check(id in ids, "Exposto fora do catálogo: " + id)
	var q := CarOrders.quote(100000)
	_check(q["entrada"] == 30000 and q["parcela"] * q["parcelas"] > 70000, "Financiamento cobra juros")


func _app() -> void:
	phone.show_phone()
	await _shot("celular_inicio")
	var before := Game.money
	phone._open("carros")
	for i in 14:
		await get_tree().process_frame
	_check(phone.store._grid.get_child_count() == CarCatalog.ids().size(), "Todos os veículos na lista")
	_check(get_viewport().get_visible_rect().encloses(phone.get_node("Aurora").get_global_rect()), "Celular dentro da tela")
	await _shot("celular_lista")
	phone.store._pick_segment("esportivo")
	await get_tree().process_frame
	_check(phone.store._grid.get_child_count() == phone.store.stock("esportivo").size(), "Filtro por segmento")
	await _shot("celular_esportivos")
	phone.store.open("superesportivo")
	_check(phone.store._photo.texture != null, "Foto grande")
	await _shot("celular_ficha")
	Game.add_money(-Game.money)
	phone.store._ask("avista")
	_check(phone.store.asking == "" and phone.store._feedback.text.begins_with("Faltam"), "Sem saldo não chega à confirmação")
	Game.add_money(before)
	phone._back()
	_check(phone.open_app == "carros" and phone.store.model == "", "Voltar da ficha para a lista")
	phone._back()
	_check(phone.open_app == "" and not phone.store.visible, "Voltar da lista para o início")
	_check(Game.money == before and market.orders.orders.is_empty(), "Consultar não compra")
	phone.hide_phone()


func _buy() -> void:
	Game.add_money(5000000)
	var o: CarOrders = market.orders
	var before := Game.money
	var price := CarCatalog.price("hatch")
	var tone: Color = CarCatalog.colors("hatch")[1]
	o.order("hatch", tone, false, "casa")
	_check(Game.money == before - price and market.fleet.is_empty() and o.orders.size() == 1, "Pago e a caminho")
	SaveGame.apply(g, JSON.parse_string(JSON.stringify(SaveGame.capture(g))))
	_check(o.orders.size() == 1, "Pedido salvo na partida")
	Clock.advance(95.0)
	o.update()
	_check(market.fleet.size() == 1, "Entregue em casa")
	if market.fleet.size() == 1:
		var v: Vehicle = market.fleet[0]
		_check(v.kind == "hatch" and v.color.is_equal_approx(tone) and not v.locked, "Modelo, cor e chave")
		var home: Vector3 = h.home.entrance_world
		print("Entrega a %.0f m da porta" % v.global_position.distance_to(home))
		_check(v.global_position.distance_to(home) < 160.0, "Perto de casa")
	before = Game.money
	var q := CarOrders.quote(CarCatalog.price("sedan"))
	o.order("sedan", Color.WHITE, true, CarCatalog.store_of("sedan"))
	_check(Game.money == before - int(q["entrada"]) and market.fleet.size() == 2 and o.loans.size() == 1, "Financiado e retirado na loja")
	h.finance.contas = 0
	var due_before := int(h.finance.contas)
	Clock.advance(31 * 1440)
	_check(h.finance.contas >= due_before + int(q["parcela"]) and int(o.loans[0]["restam"]) == int(q["parcelas"]) - 1, "Parcela na fatura")
	SaveGame.apply(g, JSON.parse_string(JSON.stringify(SaveGame.capture(g))))
	_check(market.fleet.size() == 2 and o.loans.size() == 1, "Frota e contrato salvos")
	var plate := String(o.loans[0]["placa"])
	for row: Dictionary in market.portfolio():
		if row.has("carro") and (row["carro"] as Vehicle).plate == plate:
			before = Game.money
			var debt := o.payoff(plate)
			market.sell(row)
			_check(Game.money == before + market.resale(row) - debt and o.loans.is_empty(), "Venda quita o contrato")
	_check(market.fleet.size() == 1, "Carro vendido saiu da frota")
	Clock.advance(fposmod(10.0 * 60.0 - Clock.minute_of_day(), 1440.0))
	while Clock.weekday() == 0:
		Clock.advance(1440.0)


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


func _store() -> void:
	var lots: Array = g.dealers.lots()
	_check(lots.size() == (CarCatalog.cfg()["lojas"] as Array).size(), "Todas as lojas têm terreno")
	var data: WorldData = g.costa.data
	for l: Dictionary in lots:
		var xf := Dealership.frame(l)
		var worst := 0.0
		for x: float in [-14.0, 0.0, 14.0]:
			for z: float in [-11.0, 0.0, 11.0]:
				var q := xf * Vector3(x, 0, z)
				worst = maxf(worst, absf(data.height(q.x, q.z) - float(l["y"])))
		_check(worst < 0.03, "Terreno plano na %s (%.2f m)" % [l["nome"], worst])
	var l: Dictionary = lots[0]
	var xf := Dealership.frame(l)
	var out := xf * Vector3(11.8, 0.0, 6.0)
	g.teleport_player(Vector2(out.x, out.z))
	await _wait(20)
	for i in 400:
		await get_tree().physics_frame
		var s0: Dealership = g.dealers.shops.get(l["loja"])
		if s0 and s0.shown.size() >= s0.slots().size() and not s0.staff.is_empty():
			break
	var s: Dealership = g.dealers.shops.get(l["loja"])
	_check(s != null, "Loja montada")
	if s == null:
		return
	_check(s.shown.size() == s.slots().size(), "Carros expostos: %d de %d" % [s.shown.size(), s.slots().size()])
	_check(not s.staff.is_empty() and s.staff[0].is_adult() and s.staff[0].goal.get("vendedor", false), "Vendedor é morador adulto")
	await _wait(40)
	for i: int in s.shown:
		var v: Vehicle = s.shown[i]
		var home := s.global_transform * (s.slots()[i][0] as Transform3D)
		_check(v.global_position.distance_to(home.origin) < 0.35, "%s parado na vaga (%.2f m)" % [v.kind, v.global_position.distance_to(home.origin)])
	# a pé: entra pela porta automática e chega ao balcão
	var pl: Player = g.player
	pl.global_position = s.global_transform * Vector3(1.2, 0.1, 2.2)
	await _wait(60)
	_check(s._open > 0.9, "Porta automática abre")
	_check(absf(pl.global_position.y - s.global_position.y) < 0.4, "Jogador em pé no piso")
	pl.global_position = s.staff[0].pos + s.global_transform.basis * Vector3(0, 0.1, 1.5)
	await _wait(5)
	_check(g.dealers.prompt().begins_with("E  Ver os carros"), "Vendedor atende: " + g.dealers.prompt())
	if output != "":
		await _photos(s)
	g.dealers.interact()
	_check(g.dealers.window.visible and get_tree().paused, "Mesa da loja aberta")
	for i in 10:
		await get_tree().process_frame
	await _shot("loja_mesa")
	g.dealers.window._back()
	_check(not g.dealers.window.visible and not get_tree().paused, "Fechar devolve o jogo")
	# ficha do carro do pátio e test-drive
	var car: Vehicle = s.shown[Dealership.INSIDE.size()]
	pl.global_position = car.global_transform * Vector3(0.0, 0.1, car.length * 0.5 + 0.4)
	await _wait(3)
	_check(g.dealers.prompt().contains(CarCatalog.full_name(car.kind)), "Ficha do carro exposto")
	g.dealers.interact()
	await _shot("loja_ficha")
	_check(g.dealers.window.view.model == car.kind, "Abre no modelo certo")
	(g.dealers.window._trial(car.kind) as Callable).call()
	_check(not car.locked and not g.dealers.trial.is_empty() and not get_tree().paused, "Test-drive liberado")
	pl.vehicle = car
	g.dealers._trial_tick()
	pl.vehicle = null
	g.dealers._trial_tick()
	_check(g.dealers.trial.is_empty() and car.locked, "Devolvido e trancado")
	Game.add_money(5000000)
	market.orders.order("moto_esportiva", Color.RED, false, String(l["loja"]))
	var bought: Vehicle = market.fleet[-1] if not market.fleet.is_empty() else null
	_check(bought != null and bought.kind == "moto_esportiva" and bought.global_position.distance_to(s.global_position) < 20.0, "Retirada no pátio")
	# longe: desmonta
	g.teleport_player(Vector2(0, 0))
	await _wait(90)
	_check(not g.dealers.shops.has(l["loja"]) or (g.dealers.shops[l["loja"]] as Dealership).shown.is_empty(), "Longe, os carros saem da memória")


func _photos(s: Dealership) -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 900.0
	cam.current = true
	g.hud.visible = false
	get_viewport().disable_3d = false
	for row: Array in [["frente", Vector3(-9, 3.2, 27), Vector3(0, 2.0, 0), 58.0], ["patio", Vector3(13.5, 2.0, 12.5), Vector3(-3, 1.0, 3), 62.0], ["salao", Vector3(6.6, 2.0, -1.2), Vector3(-6, 1.0, -7.5), 70.0], ["balcao", Vector3(1.2, 1.7, -2.6), Vector3(1.0, 1.2, -9.0), 60.0], ["alto", Vector3(24, 26, 30), Vector3(0, 0, 2), 50.0]]:
		cam.fov = row[3]
		cam.global_position = s.global_transform * (row[1] as Vector3)
		cam.look_at(s.global_transform * (row[2] as Vector3))
		await _wait(12)
		await _shot("loja_" + String(row[0]))
	cam.queue_free()
	get_viewport().disable_3d = true
	g.hud.visible = true
