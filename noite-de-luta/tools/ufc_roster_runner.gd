extends Node
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=ufc_roster_runner
var out_dir := "user://elenco_ufc"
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
		for i in 600:
			if Portraits.pending() == 0:
				break
			await get_tree().process_frame
		for i in 4:
			await get_tree().process_frame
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
	UIManager.goto("menu")
	await _shot("01-menu", UIManager.current())
	var saved_world := GameManager.world
	var slot := GameManager.slot
	RealWorld.pending = true
	UIManager.push("ufc_roster")
	var page = UIManager.current()
	await _shot("02-ativos", page)
	_check(page.hits.size() == 685 and page.book.rows.size() == 706, "Cobertura da edição")
	_check(page.book.divisions.size() == 11, "Divisões oficiais")
	for wgt: String in page.book.divisions:
		for source: String in ["media","meta"]:
			var top: Array = page.book.select("top",wgt,source,"")
			_check(top.size() == 16 and top[0].position == 0 and top[-1].position <= 15, "Lista " + source + " " + wgt)
	_check(page.book.select("champs","","media","").size() == 11, "Onze campeões")
	_check(page.book.select("archive","","media","").size() == 21, "Inativos e aposentados")
	for moved: String in ["daniel-marcos", "viviane-araujo"]:
		_check(page.book.rows.has(moved) and not page.book.rows[moved].active, "Transferência para a PFL preserva o arquivo de " + moved)
	_check(page.book.select("next","","media","").size() == 94, "Com luta marcada")
	_check(page.book.select("p4p","M","media","").size() == 15, "P4P masculino")
	_check(page.book.select("p4p","F","media","").size() == 15, "P4P feminino")
	page._section("top")
	await _shot("03-leves", page)
	page.table = "meta"
	page._weight("F57")
	await _shot("04-meta", page)
	page._section("p4p")
	_check(page.hits[0].weight == "F61" and page.hits[0].div == "F61", "Categoria no P4P feminino")
	await _shot("05-p4p", page)
	page.cards = true
	page._section("champs")
	await _shot("06-cinturoes", page)
	page.cards = false
	page._section("all")
	page.field.text = "brasil"
	page.field.text_changed.emit(page.field.text)
	_check(page.hits.size() > 50 and page.hits.size() < 300, "Busca por país")
	await _shot("07-brasil", page)
	page._search("áLEx pereiRA")
	_check(page.hits.size() == 1, "Busca por partes sem acentos")
	if not page.hits.is_empty():
		page._open(page.hits.front())
		await _shot("08-perfil", UIManager.current())
		UIManager.back()
		await get_tree().process_frame
		_check(UIManager.current() == page and page.query != "", "Retorno preserva busca")
	page._search("zqxyyyzz")
	await _shot("09-vazio", page)
	page._reset_filters()
	page._section("next")
	await _shot("10-lutas", page)
	var pairs: Array = page.book.bouts(page.hits)
	_check(pairs.size() == 47 and pairs.all(func(pair: Array) -> bool: return pair.size() == 2), "Agenda sem duplicatas")
	_check(page.book.bouts(page.book.select("next","","media","yair")).size() == 1, "O filtro mantém a dupla")
	UIManager.push("ufc_roster", {"date":"2027-01-30"})
	var dated = UIManager.current()
	var ordered: Array = dated.book.bouts(dated.hits)
	_check(ordered.size() == 9 and ordered[0][0].bio.proxima.titulo == "linear" and ordered[1][0].bio.proxima.titulo == "interino", "Ordem publicada do UFC 336")
	await _shot("10-ufc336-agenda", dated)
	UIManager.back()
	await get_tree().process_frame
	_check(page.book.select("all","","media","", "wins").front().wins >= 30, "Ordenação por vitórias")
	var scheduled: Array = page.hits.filter(func(r: Dictionary) -> bool: return r.bio.ultimas.size() == 3 and not r.media.is_empty())
	if not scheduled.is_empty():
		page._open(scheduled[0])
		await _shot("11-agendado", UIManager.current())
		UIManager.back()
	page._section("archive")
	await _shot("12-inativos", page)
	_check(GameManager.world == saved_world and GameManager.slot == slot and RealWorld.pending, "Consulta não altera slot, mundo ou intenção")
	if "--catalog" in OS.get_cmdline_user_args():
		print("Elenco UFC · %d verificações · %d falhas" % [checks, failures])
		get_tree().quit(0 if failures == 0 else 1)
		return
	for pres: bool in [false,true]:
		RealWorld.pending = true
		var w := Org.new_career("UFC","UFC","USA",Color.RED,Color.BLACK,20000000,8,"Las Vegas","",true) if pres else Career.new_career("Time Recife","REC","BRA","Recife",Color.RED,Color.BLACK,250000,2027)
		GameManager.world = w
		RealWorld.sync(w)
		UIManager.goto("hub")
		var state := w.rng.state
		var week := w.week
		var next := w.next_id
		UIManager.push("rankings",{"div":"M70"})
		await _shot("13-ranking-" + str(pres),UIManager.current())
		UIManager.push("ufc_roster",{"career":true, "div":"M70"})
		page = UIManager.current()
		await _shot("14-contratos-" + str(pres),page)
		_check(page.hits.size() >= 16 and page.book.rows.size() == 685, "Categoria com elenco")
		_check(page.book.select("p4p","F","media","").size() == 15, "Peso por peso da carreira")
		for row: Dictionary in page.book.rows.values():
			var f := w.fighter(int(row.key))
			_check(f != null and not f.retired and not Leagues.signed(f) and not Rival.signed(f) and (Org.eligible(w, f) if pres else Promotions.on_roster(w,f)), "Vínculo de " + row.title)
		page._section("free")
		for row: Dictionary in page.hits:
			_check(Matchmaker.bookable(w,w.fighter(int(row.key))), "Atleta indisponível")
		page._source("real")
		_check(page.hits.size() == 104, "Leves da publicação")
		page._source("game")
		_check(w.rng.state == state and w.week == week and next == w.next_id, "Leitura não avança simulação")
		if not pres:
			var ev: FightEvent = Org.upcoming_events(w)[2]
			UIManager.push("event",{"id":ev.id})
			await _shot("15-ufc336",UIManager.current())
			UIManager.current().params.ufc_tab = "prelim"
			UIManager.current().refresh()
			await _shot("16-prelim",UIManager.current())
			UIManager.current().params.ufc_tab = "info"
			UIManager.current().refresh()
			await _shot("17-info",UIManager.current())
	print("Elenco UFC · %d verificações · %d falhas" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
