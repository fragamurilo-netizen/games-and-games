extends "res://tools/menus_navegacao_runner.gd"
## Usar XDG_DATA_HOME isolado. --runner=corner_board_runner
const Book := preload("res://scripts/systems/corner_book.gd")
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Night := preload("res://scripts/systems/fight_night.gd")


func _press(key: String) -> void:
	var scope: Node = UIManager.top_modal() if UIManager.has_modal() else UIManager.current()
	var b := scope.find_child(key,true,false) as Button
	_check(b != null and b.is_visible_in_tree() and not b.disabled,"Botão "+key)
	if b!=null:
		b.pressed.emit()
	await _frames(3)


func _photo(label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await _frames(10)
	await RenderingServer.frame_post_draw
	var file := out_dir.path_join(prefix+label+".png")
	_check(get_viewport().get_texture().get_image().save_png(file)==OK,file)


func _run() -> void:
	if FileAccess.file_exists(Night.FILE) or FileAccess.file_exists(Book.FILE % "mma") or FileAccess.file_exists(Book.FILE % "boxe"):
		printerr("Use uma pasta de dados de teste vazia.")
		get_tree().quit(1)
		return
	OS.low_processor_usage_mode = false
	AppSettings.reduce_motion = true
	AppSettings.fight_theater = false
	AppSettings.fight_panels = true
	AppSettings.fight_view = "2d"
	AppSettings.music = false
	AppSettings.sound = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	var career := GameManager.world
	var choice := {"start":"range","if1":"gas","then1":"recover","if2":"out","then2":"press"}
	var rs := [{"sig_land":10},{"sig_land":15}]
	_check(Book.choose(choice,rs,0,.45,false).action=="recover","Prioridade")
	_check(Book.choose(choice,rs,0,.46,false).action=="press","Diferença de cinco")
	_check(Book.choose(choice,rs,1,.46,false).action=="range","Ordem dos cantos")
	_check(not Book.valid(choice.merged({"if1":"out"},true),false),"Não repetir condições")
	_check(not Book.valid(choice.merged({"start":"ride"},true),true),"Sem quedas no ringue")
	for k: String in Book.BOXING:
		var order := Book.box_order(k,"gelo")
		_check(Book.Box.valid_plan(order,true) and Book.Box.orders(order)[3]=="gelo",k)
	for k: String in Book.MMA:
		var plan := Book.mma_plan(FightPlan.DEFAULT,k)
		for field: Array in FightPlan.FIELDS:
			_check(plan[field[0]]>=0 and plan[field[0]]<field[2].size(),field[0])
	UIManager.goto("assistir")
	await _frames()
	UIManager.current()._side = "corner"
	await _press("PCDefault")
	await _press("Canto1")
	await _press("start")
	await _press("Item_ride")
	await _press("if1")
	await _press("Item_last")
	await _press("then1")
	await _press("Item_finish")
	await _photo("01-mma")
	await _press("Confirmar")
	var live: Variant = UIManager.current()
	_check(live._side==1 and live._e.plans[1].jogo==2 and live._play_side==-1,"Técnico azul")
	_check(Book.load_last(false)==live._book,"Preferências MMA")
	print("TV • ",live._e.plans[1])
	await _to_result(live)
	_check(live._debrief.size()==live._e.round_no,"Um relatório por round")
	_check(live._b.status=="feita" and live._b.result.has("tape"),"TV completa")
	UIManager.goto("free_fight")
	await _frames()
	UIManager.current()._side = "corner"
	await _press("PCDefault")
	await _press("Confirmar")
	live = UIManager.current()
	_check(live.params.has("series") and live._side==0,"Série com técnico")
	_check(Night.save(Night.create(0,3,52)),"Noite de teste guardada")
	UIManager.goto("fight_night")
	await _frames()
	var night: Variant = UIManager.current()
	await _frames()
	var bout: int = night._pick.id
	night._side = "corner"
	await _press("PCDefault")
	await _press("Confirmar")
	live = UIManager.current()
	await _to_result(live)
	var saved := Night.restore()
	_check(saved!=null and saved.bout(bout).result.get("board",{}).get("rows",[])==live._debrief,"Relatório salvo na noite")
	_check(GameManager.world==career,"Exibições fora da carreira")
	UIManager.goto("boxing",{"path":"user://prancheta-%d.cpb"%Time.get_ticks_usec(),"seed":78})
	var home: Variant = UIManager.current()
	home._start(home.league.ladder[2][10])
	home._training()
	home._book()
	home._live(home.league.pending,"career")
	await _frames(3)
	var ring: Variant = UIManager.current()
	await _press("Comandar")
	await _press("start")
	await _press("Item_ribs")
	await _photo("04-boxe")
	await _press("Confirmar")
	_check(ring._plan=="corpo","Abrir no tronco")
	ring._simulate_one()
	if ring._state=="corner":
		ring._plan = "clinch" if ring._plan!="clinch" else "contra"
		ring._resolve()
		_check(ring._debrief[1].action=="manual","Prioridade da ordem manual")
	_check(ring._debrief.size()==ring._engine.round_no,"Relatório do boxe")
	var replay: Variant = home.league.open_match(ring._row)
	replay.replay(ring._row.plans)
	_check(ring._engine.result==replay.result,"Boxe reprodutível")
	await _photo("05-relatorio")
	print("Boxe • ",ring._debrief)
	UIManager.goto("menu")
	await _frames()
	print("Prancheta • falhas ",fails)
	get_tree().quit(1 if fails else 0)


func _to_result(live: Variant) -> void:
	for i in 200:
		if live._state=="done":
			break
		if live._state=="recap":
			live._leave_recap()
			continue
		if live._state=="corner":
			if live._e.round_no==1:
				await _photo("02-intervalo")
			var key: String = live._decision.action
			var n: int = live._e.round_no+1
			if n==live._e.rounds:
				_check(key=="finish","Último round")
			await _tap("Começar o %dº round"%n)
			_check(live._e.plans[live._side].ritmo==Book.MMA[key][2],"Plano chegou ao motor")
		live._clock = 99999.
		live._skip = true
		await _frames(1)
	_check(live._state=="done","Decisão")
	print("MMA • ",live._debrief)
	await _photo("03-resultado")
