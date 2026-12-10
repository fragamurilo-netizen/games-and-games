extends Node
## Capturas dos três espaços de carreira: o menu com duas carreiras salvas, a folha "Carreiras" e
## a escolha de onde fica a nova quando os três estão ocupados. Apaga os saves no fim.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=slots_shots_runner --out=DIR

var out_dir := "user://shots"
var prefix := ""


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	print("[tela] ", name)


func _career(n: int, name: String, pres: bool) -> void:
	GameManager.use_slot(n, false)
	GameManager.delete_save()
	var w: GameWorld
	if pres:
		w = Org.new_career(name, "", "USA", Color("#1F3A6E"), Color("#F1F0EC"), Org.START_FUNDS[1], 300 + n)
	else:
		w = Career.new_career(name, "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 300 + n)
	GameManager.start_career(w)
	GameManager.close_career()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	for n in range(1, 4):
		GameManager.use_slot(n, false)
		GameManager.delete_save()
	_career(1, "Equipe Nova Era", false)
	_career(2, "Liga do Norte", true)
	AppSettings.last_slot = 2
	UIManager.goto("menu")
	await _shot("00-menu-duas")
	UIManager.current().call("_slots_sheet")
	await _shot("01-carreiras")
	UIManager.close_modal()
	_career(3, "Academia Leste", false)
	UIManager.goto("menu")
	await _frames(4)
	UIManager.current().call("_slots_sheet", true)
	await _shot("02-trocar")
	UIManager.close_modal()
	for n in range(1, 4):
		GameManager.use_slot(n, false)
		GameManager.delete_save()
	get_tree().quit()
