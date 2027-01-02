extends "res://tools/ranking_event_layout_runner.gd"
## XDG_DATA_HOME=$(mktemp -d) godot --resolution 390x844 -s res://tools/design_shots.gd -- --runner=legend_return_runner --out=DIR

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC","UFC","USA",Color.RED,Color.BLACK,50000000.,2027,"Las Vegas","UFC APEX",true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var f := History.fighter_of(w, "jones")
	UIManager.goto("talentos", {"ufc":true})
	await _frames()
	UIManager.current().call("_filter", "legends")
	await _frames()
	await _capture("lendas")
	var market = UIManager.current()
	_check(market.hits.any(func(row: Dictionary): return row.id == f.id), "Jones no Mercado UFC")
	market._open(f.id)
	await _capture("ficha")
	await _tap("Conversar sobre retorno")
	await _capture("categoria")
	await _tap(Matchmaker.division_title("M120"))
	await _tap("Duas lutas pelo UFC")
	await _capture("proposta")
	await _tap("Rever proposta")
	await _tap("Uma luta de despedida")
	await _tap("Cancelar")
	_check(f.retired, "Cancelar preserva a aposentadoria")
	# A verificação da assinatura usa uma carreira descartável.
	if "--assinar" in OS.get_cmdline_user_args() and not FileAccess.file_exists(GameManager.save_path()):
		await _tap("Conversar sobre retorno")
		await _tap(Matchmaker.division_title("M120"))
		await _tap("Duas lutas pelo UFC")
		await _tap("Assinar contrato")
		_check(Promotions.on_roster(w,f) and f.division == "M120", "Assinatura na ficha")
		await _capture("contrato")
		GameManager.flush()
	UIManager.goto("menu")
	await _frames()
	UIManager.close_all_modals()
	GameManager.world = null
	RealWorld.sync(null)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Conversa de retorno · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
