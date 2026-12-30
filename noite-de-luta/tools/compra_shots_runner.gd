extends "res://tools/mods_shots_runner.gd"
## Compra única pela tela: a carreira chega ao fim do ano grátis, trava, compra e segue da mesma semana.
## -- --runner=compra_shots_runner --out=DIR [--lang=en]
const Play := preload("res://tools/full_career_probe.gd").FakePlay
const FILE := "user://loja_prova.cfg"


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.world_real = false
	FullCareer.force = 1
	FullCareer.owned = false
	Store.file = FILE
	var play: Node = Play.new()
	Store.use(play)
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	for role: String in ["empresario", "presidente"]:
		FullCareer.owned = false
		play.owned = []
		var w: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": role, "funds": 1, "seed": 2027})
		w.week = FullCareer.FREE_WEEKS
		GameManager.start_career(w)
		Tutorial.skip(w)
		UIManager.goto("hub")
		await _frames(6)
		GameManager.advance_week()
		_check(w.week == FullCareer.FREE_WEEKS, role + ": a semana não vira sem a compra")
		await DashKit.close_week(UIManager.current())
		_check(w.week == FullCareer.FREE_WEEKS and UIManager.current().screen_name == "full_career", role + ": abre a tela da compra")
		await _shot("compra_" + role)
		play.owned = [{"product_ids":["carreira_completa"], "purchase_state":1, "purchase_token":"ficha", "is_acknowledged":true}]
		play.on_purchase_updated.emit({"response_code":0, "purchases":play.owned})
		await _frames(6)
		_check(FullCareer.unlocked(), role + ": compra libera")
		await _shot("comprada_" + role)
		UIManager.back()
		await _frames(4)
		await DashKit.close_week(UIManager.current())
		_check(w.week == FullCareer.FREE_WEEKS + 1, role + ": a carreira segue da mesma semana")
	FullCareer.owned = false
	UIManager.goto("settings")
	await _shot("opcoes_loja")
	DirAccess.remove_absolute(FILE)
	print("Compra na tela · %d falhas" % fails)
	GameManager.close_career()
	get_tree().quit(int(fails > 0))
