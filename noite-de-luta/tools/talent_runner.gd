extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=talent_runner
var out_dir := "user://talentos"
var failures := 0
var checks := 0
var headless := DisplayServer.get_name() == "headless"


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _shot(label: String, page: BaseScreen) -> void:
	for i in (2 if headless else 7):
		await get_tree().process_frame
	if not headless:
		for i in 1200:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		await get_tree().create_timer(0.28).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	var sc := page.scroll()
	_check(sc.get_h_scroll_bar().max_value <= sc.size.x + 2, label + " não cabe na tela")
	print(label)


func _ready() -> void:
	if headless:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	AppSettings.real_ufc = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	RealWorld.pending = true
	var w := Org.new_career("UFC","UFC","USA",Color.RED,Color.BLACK,50000000.,2027,"Las Vegas","UFC APEX",true)
	GameManager.world = w
	RealWorld.sync(w)
	UIManager.goto("hub")
	var state := w.rng.state
	UIManager.push("talentos",{"ufc":true})
	var page = UIManager.current()
	await _shot("01-mercado",page)
	_check(page.view == "ufc" and not page.hits.is_empty(),"candidatos")
	if page.hits.is_empty():
		get_tree().quit(1)
		return
	var f := w.fighter(int(page.hits.front().id))
	page._division(f.division)
	page._search(f.display_name())
	_check(not page.hits.is_empty() and page.hits.front().id == f.id, "pesquisa por nome")
	page._open(f.id)
	await _shot("02-avaliacao",UIManager.current())
	_check(state == w.rng.state,"consultar não sorteia a próxima semana")
	Promotions.recruit(w,f)
	UIManager.back()
	f.promo.n = 1
	f.history.append({"tier":2,"week":w.week,"res":"V","method":"FIN"})
	page._filter("renew")
	await _shot("02-fim-do-contrato",page)
	_check(page._renewal_note(w, f).contains("1V"),"retrospecto do vínculo")
	page._section("moves")
	_check(page.hits.size() == 1 and page.hits[0].id == f.id,"primeira entrada")
	var pool := Promotions.prospects(w)
	for row: Dictionary in pool.slice(0,3):
		Promotions.recruit(w,w.fighter(int(row.id)))
	Promotions.dismiss(w,f)
	page._section("moves")
	await _shot("03-movimentos",page)
	page._filter("saida")
	_check(page.hits.size() == 1 and page.hits[0].id == f.id,"saída")
	page._section("radar")
	await _shot("04-buscar",page)
	page._filter("am")
	_check(not page.hits.is_empty(),"amadores")
	for item: Dictionary in page.hits:
		_check(not w.fighter(item.id).is_pro(),"sem profissionais na busca amadora")
	page._section("events")
	await _shot("05-viagens",page)
	var events := w.events.values().filter(func(ev: FightEvent) -> bool: return Scouting.visitable(w,ev))
	_check(not events.is_empty(),"visitas disponíveis")
	if events.is_empty():
		get_tree().quit(1)
		return
	events.sort_custom(func(a: FightEvent,b: FightEvent) -> bool: return a.week < b.week)
	var ev: FightEvent = events.front()
	page._event(ev)
	await _shot("06-card",page)
	UIManager.close_modal()
	var cash := w.user_team().balance
	var price := Scouting.travel_cost(w,ev)
	w.user_team().balance = 50.0
	_check(not Scouting.visit(w,ev).is_empty() and Scouting.slots_used(w) == 0, "caixa insuficiente")
	w.user_team().balance = cash
	_check(Scouting.visit(w,ev) == "", "viagem aceita")
	_check(Scouting.visit(w,ev) != "" and w.user_team().balance == cash - price, "sem cobrança duplicada")
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check(Scouting.trips(back).size() == 1, "visita no save")
	var dropped := back.event(ev.id)
	for b: Bout in Card.bouts(back,dropped):
		b.status = "cancelada"
	dropped.done = true
	Scouting.week(back)
	_check(Scouting.trips(back).is_empty() and back.user_team().balance == cash,"cancelamento reembolsado")
	Scouting.week(back)
	_check(back.user_team().balance == cash,"reembolso único")
	while w.week <= ev.week:
		Career.advance_week(w,true)
	page._section("reports")
	await _shot("07-relatorios",page)
	_check(Scouting.trips(w).is_empty() and not page.hits.is_empty(),"relatório após a noite")
	for r: Dictionary in w.scouting.get("relatorios",[]):
		var bout := w.bout(int(r.bout))
		_check(bout != null and bout.event_id == ev.id and int(bout.result.winner_id) == int(r.id), "resultado do card")
		_check(w.fighter(int(r.id)).known > 0,"ganho de conhecimento")
	if "--short" not in OS.get_cmdline_user_args():
		w = Career.new_career("Equipe Teste","TST","BRA","Recife",Color.RED,Color.BLACK,250000,2027)
		GameManager.world = w
		RealWorld.sync(w)
		UIManager.goto("hub")
		UIManager.push("market")
		await _shot("08-livres",UIManager.current())
		UIManager.push("talentos")
		page = UIManager.current()
		page._filter("free")
		page._search("brasil")
		_check(not page.hits.is_empty(), "busca por país no mercado")
		for item: Dictionary in page.hits:
			var person := w.fighter(item.id)
			_check(person.team_id < 0 and person.nation == "BRA","sem vínculo no Brasil")
		await _shot("09-brasil",page)
		if not page.hits.is_empty():
			var base: String = w.fighter(page.hits.front().id).base
			page._school(base)
			_check(not page.hits.is_empty(), "busca por país e escola")
			for row: Dictionary in page.hits:
				var p := w.fighter(int(row.id))
				_check(p.nation == "BRA" and base in [p.base,p.base2],"estilo filtrado")
	print("Talentos • %d verificações • %d falhas" % [checks,failures])
	get_tree().quit(0 if failures == 0 else 1)
