extends Node
## Capturas de todos os menus principais (presidente do UFC no Mundo real), para o antes e depois
## da revisão de visual de 18/12. Roda pelo design_shots.gd com --runner=todos_menus_runner.

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	var host: Node = UIManager.main.toast_host if UIManager.main != null else null
	_pw = 0
	while host != null and host.get_child_count() > 0 and _pw < 600:
		await get_tree().process_frame
		_pw += 1
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _scroll(px: int) -> void:
	var s: BaseScreen = UIManager.current()
	if s != null and s.scroll() != null:
		s.scroll().scroll_vertical = px


func _run() -> void:
	var mode := "claro"
	for a in OS.get_cmdline_user_args():
		if a == "--escuro":
			mode = "escuro"
	AppSettings.appearance = mode
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	await _shot("00_menu_principal")
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	GameManager.start_career(w)
	var guard := 0
	while Org.night_this_week(w) == null and guard < 20:
		guard += 1
		GameManager.advance_week()
	var ev := Org.night_this_week(w)
	for inc: Dictionary in FightWeek.pending(w, ev):
		if String(inc["kind"]) == "lesao":
			FightWeek.cancel_injury(w, inc, true)
		else:
			FightWeek.cancel_weight(w, inc)
	UIManager.goto("hub")
	await _shot("01_inicio")
	_scroll(1100)
	await _shot("01b_inicio_meio")
	_scroll(100000)
	await _shot("01c_inicio_fim")
	UIManager.switch_area("events")
	await _shot("02_eventos")
	UIManager.push("org_event", {"id": ev.id})
	await _shot("03_card_do_evento")
	_scroll(1100)
	await _shot("03b_card_do_evento_lutas")
	UIManager.switch_area("rankings")
	await _shot("04_rankings")
	_scroll(900)
	await _shot("04b_rankings_lista")
	UIManager.switch_area("titles")
	await _shot("05_cinturoes")
	UIManager.switch_area("org")
	await _shot("06_organizacao")
	_scroll(1100)
	await _shot("06b_organizacao_meio")
	var heavy: Array = w.rankings.get("M120", [])
	var hw: Fighter = w.fighter(int(heavy[2])) if heavy.size() > 2 else w.fighters.values()[0]
	UIManager.push("fighter", {"id": hw.id})
	await _shot("07_ficha")
	_scroll(1000)
	await _shot("07b_ficha_meio")
	UIManager.switch_area("hub")
	UIManager.push("inbox", {})
	await _shot("08_caixa_de_entrada")
	UIManager.back()
	UIManager.push("settings", {})
	await _shot("09_opcoes")
	UIManager.back()
	UIManager.push("night", {"id": ev.id})
	await _shot("10_noite")
	print("[fim]")
	get_tree().quit()
