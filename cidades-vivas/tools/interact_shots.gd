extends Node
## Fotos de antes e depois de usar um móvel dentro de casa: o recorte de paredes e teto
## tem de continuar valendo enquanto o jogador está sentado ou deitado.
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=interact_shots --out=/tmp/interagir

var _out := ""
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	var pl: Player = g.player
	await _frames(30)
	var fails := 0
	for pose in ["sentado", "deitado"]:
		var obj := {}
		var si := -1
		for o: Dictionary in g.city.index.objects:
			if int(o["building"]) < 0 or int(o.get("floor", 0)) != 0:
				continue
			var s: int = g.city.index.free_slot(o)
			if s >= 0 and String(o["slots"][s]["pose"]) == pose:
				obj = o
				si = s
				break
		if obj.is_empty():
			continue
		pl.global_position = obj["slots"][si]["approach"] + Vector3(0, 0.05, 0)
		g.camera.zoom = 14.0
		g.camera.set_target(pl)
		await _frames(40)
		var before: bool = g._cut != null
		await _shot("%s_antes" % pose)
		pl._use(obj, si, false)
		await _frames(40)
		var after: bool = g._cut != null
		await _shot("%s_depois" % pose)
		print("%s: recorte antes=%s depois=%s" % [pose, before, after])
		if before and not after:
			printerr("FALHA: o recorte some ao %s" % pose)
			fails += 1
		pl._stop_use()
		await _frames(5)
	get_tree().quit(1 if fails > 0 else 0)
