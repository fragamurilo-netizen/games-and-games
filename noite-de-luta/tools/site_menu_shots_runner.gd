extends Node
## Capturas dos menus no jeito do site (3.34): Início, Rankings, Menu, Equipe e Eventos.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 \
##   --script res://tools/design_shots.gd -- --runner=site_menu_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	var wait := 0
	while Portraits.pending() > 0 and wait < 800:
		await get_tree().process_frame
		wait += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _run() -> void:
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for f: Fighter in pros.slice(0, 4):
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	if not w.staff_market.is_empty():
		StaffMarket.hire(w, w.staff_market[0])
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _shot("01_inicio")
	UIManager.switch_area("team")
	await _shot("02_equipe")
	UIManager.switch_area("rankings")
	await _shot("03_rankings")
	UIManager.push("secoes")
	await _shot("04_menu")
	GameManager.delete_save()
	var org := Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.start_career(org)
	UIManager.goto("hub")
	await _shot("05_inicio_liga")
	UIManager.switch_area("events")
	await _shot("06_eventos")
	UIManager.switch_area("rankings")
	await _shot("07_rankings_liga")
	get_tree().quit()
