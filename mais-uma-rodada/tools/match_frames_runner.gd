extends Node
## Lógica de tools/match_frames.gd (carregada depois dos autoloads).

var opt_out := "/tmp/match_frames"
var opt_n := "24"
var opt_every := "6"
var opt_skip := "0"
var opt_cam := "0"


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(opt_out)
	await _frames(2)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(5)
	var w := WorldGenerator.generate(WorldGenerator.DEFAULT_SEED, "padrao")
	var club_id := -1
	for c: Club in w.clubs_in_league("BRA1"):
		if c.archetype == "tradicional_decadente" or club_id < 0:
			club_id = c.id
	AppSettings.tutorial_done = true
	AppSettings.match_cam = int(opt_cam)
	GameManager.start_career(w, club_id, "Murilo", GameWorld.DIFF_NORMAL, 5)
	UIManager.goto("hub")
	await _frames(10)
	UIManager.close_all_modals()
	GameManager.begin_match()
	UIManager.goto("match")
	await _frames(8)
	UIManager.close_all_modals()
	var ms: Node = UIManager.current()
	ms.call("_drain", false)
	ms.set("_pace", 0)
	var shots := 0
	var skip := int(opt_skip)
	var tick := 0
	for i in 30 * 400:
		await get_tree().process_frame
		if bool(ms.get("_halftime")):
			UIManager.close_all_modals()
			ms.call("_start_second_half")
		elif UIManager.has_modal():
			UIManager.close_all_modals()
		if bool(ms.get("_done")):
			break
		var pitch: Node = ms.get("_pitch")
		if pitch == null or not pitch.get("motion").scripted_busy():
			continue
		tick += 1
		if tick % int(opt_every) != 0:
			continue
		if skip > 0:
			skip -= 1
			continue
		get_viewport().get_texture().get_image().save_png("%s/f%03d.png" % [opt_out, shots])
		shots += 1
		if shots >= int(opt_n):
			break
	print("[quadros] %d" % shots)
	get_tree().quit()
