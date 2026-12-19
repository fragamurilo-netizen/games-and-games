extends Node
## Fotos do criador de NPCs: lista do elenco e algumas abas da ficha.
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=editor_shot --empresa=agencia --out=/tmp/x

func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var cl := CanvasLayer.new()
	add_child(cl)
	var ed := NpcEditor.new()
	cl.add_child(ed)
	ed.open_company(args["empresa"])
	await _wait_body(ed)
	_shot("%s/editor_%s_lista.png" % [args["out"], args["empresa"]])
	var employee := (ed._cast[3]["data"] as Dictionary).duplicate(true)
	if "--visual" in OS.get_cmdline_user_args():
		# Demonstra o catálogo sem gravar uma edição sobre a ficha da partida.
		employee.aparencia.merge({"cabelo": "ondulado", "mechas_cor": "#b88958",
			"oculos": "redondo", "blusa": "blazer", "cor_blusa": "#254458",
			"estampa_blusa": "risca", "cor_camisa": "#ecddb9", "calca": "calca_social",
			"acessorios": ["gravata_borboleta", "relogio", "cracha"]}, true)
	ed._edit(employee)
	await _wait_body(ed)
	for t in [0, 2, 3, 5]:
		ed._tabs.current_tab = t
		if t == 2:
			ed._face_cam = true
			ed._place_cam()
		else:
			ed._face_cam = false
			ed._place_cam()
		for k in 8:
			await get_tree().process_frame
		_shot("%s/editor_%s_aba%d.png" % [args["out"], args["empresa"], t])
	print("ok")
	get_tree().quit()


func _wait_body(ed: NpcEditor) -> void:
	for k in 600:
		await get_tree().process_frame
		if ed._job == null and ed._rebuild_t < 0.0 and ed._body != null and k > 30:
			break
	for k in 10:
		await get_tree().process_frame


func _shot(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
