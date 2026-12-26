extends Node
## Fotos dos minigames em andamento: -- --tool=reality/trial_shot --out=DIR [--so=id,id] (com janela).
const Leave = preload("res://scripts/reality/leave.gd")
const Mini := preload("res://scripts/reality/trials/minigame.gd")

func _ready() -> void:
	var out := "user://fotos/provas"
	var so := []
	var at := 11.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--so="): so = a.substr(5).split(",")
		if a.begins_with("--seg="): at = float(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out)
	var provas: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/provas.json")) if FileAccess.file_exists("res://data/reality/provas.json") else []
	var layer := CanvasLayer.new()
	add_child(layer)
	for id: String in (so if so.size() else Mini.ids()):
		var def := {"nome": "Prova de " + id, "minigame": id}
		for p: Dictionary in provas:
			if p.minigame == id:
				def = p
				break
		var m := Mini.new()
		layer.add_child(m)
		m.bot_seed = 5
		m.auto_close = false
		m.start(def, 0.5, 0.5)
		m.bot_p = 0.72
		if id == "equilibrio":
			await _run(m, 0.95)
			await _snap(out + "/contagem.png")
		await _run(m, 3.2 - m.clock)
		await _run(m, at)
		await _snap("%s/%s.png" % [out, id])
		if id in ["empilhar", "equilibrio"]:
			while m.phase == "jogo":
				m.step(1.0 / 60.0)
			await _run(m, 1.6)
			await _snap("%s/%s_fim.png" % [out, id])
		m.queue_free()
		print("foto ", id)
	Leave.close(get_tree())

func _run(m, secs: float) -> void:
	for i in int(secs * 60.0) - 6:
		m.step(1.0 / 60.0)
	for i in 6:
		await get_tree().process_frame

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
