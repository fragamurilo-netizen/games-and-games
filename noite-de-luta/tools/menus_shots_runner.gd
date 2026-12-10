extends Node

## Telas com os bonecos vivos (abertura, início, ficha, noite de luta), para conferir os menus.
## Roda pelo design_shots.gd com --runner=menus_shots_runner.

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	var _pw := 0
	while Portraits.pending() > 0 and _pw < 1200:
		await get_tree().process_frame
		_pw += 1
	# Os avisos (passo concluído, conquista) cobrem a barra de cima: a captura espera eles saírem.
	var host: Node = UIManager.main.toast_host if UIManager.main != null else null
	_pw = 0
	while host != null and host.get_child_count() > 0 and _pw < 600:
		await get_tree().process_frame
		_pw += 1
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	await _shot("01_menu")
	await _frames(20)
	await _shot("01b_menu")
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var ams: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.is_pro())
	for f: Fighter in [pros[2], pros[5], ams[0]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	StaffMarket.hire(w, w.staff_market[0])
	GameManager.start_career(w)
	var guard := 0
	while Career.pending_user_bouts(w).is_empty() and guard < 30:
		guard += 1
		if not w.offers.is_empty() and guard > 2:
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	UIManager.goto("hub")
	await _shot("05_inicio")
	UIManager.switch_area("team")
	await _shot("06_equipe")
	var me: Fighter = w.user_fighters()[0]
	UIManager.push("fighter", {"id": me.id})
	await _shot("07_perfil")
	UIManager.current().scroll().scroll_vertical = 1500
	await _shot("07c_perfil_fisico")
	var pend := Career.pending_user_bouts(w)
	if not pend.is_empty():
		var b: Bout = pend[0]
		UIManager.switch_area("hub")
		UIManager.push("fight_plan", {"bout": b.id})
		await _shot("12_plano")
	get_tree().quit()
