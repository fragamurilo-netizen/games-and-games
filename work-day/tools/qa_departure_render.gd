extends Node
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	for f in 8: await get_tree().process_frame
	if game._departure == null or game.lift.floor_id != OfficeLift.Stop.PRIMEIRO:
		push_error("visual probe must open an actual street checkpoint")
		get_tree().quit(1)
		return
	var path: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): path = arg.trim_prefix("--shots=")
	game.rig.look_at_point(Vector3(8.5, 0.0, 16.0), 19.7)
	game.rig.snap()
	for f in 22: await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var ok := image.save_png(path + "/workday-portaria-rua.png") == OK
	game.rig.set_mode(CameraRig.Mode.TERCEIRA)
	for f in 12: await get_tree().process_frame
	ok = image != null and get_viewport().get_texture().get_image().save_png(path + "/workday-rua-terceira.png") == OK and ok
	print("VISUAL_ROUTE ", ok, " ", image.get_size())
	get_tree().quit(0 if ok else 1)
