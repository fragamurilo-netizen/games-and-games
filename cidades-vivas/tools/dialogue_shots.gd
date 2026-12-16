extends Node
## Fotos da caixa de fala com retrato: com um retrato de teste gerado aqui (para conferir a
## moldura) e sem retrato (silhueta). Confere também a ordem de busca do arquivo.
## xvfb-run godot --path . --rendering-driver vulkan -- --tool=dialogue_shots --out=/tmp/fala

var _out := "/tmp/fala"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var g: Node = load("res://scripts/game_root.gd").new()
	add_child(g)
	for i in 30:
		await get_tree().process_frame
	var box: DialogueBox = g.hud.dialogue
	var ok := box.show_line("rosangela_bastos", "Eu sei. Por isso que eu joguei.", "brava", 30.0)
	var bad := box.show_line("morador_qualquer", "Não deveria abrir.")
	print("abriu para Rô: %s, silhueta: %s; morador comum abre: %s" % [ok, box.used_fallback, bad])
	if not ok or bad or not box.visible:
		get_tree().quit(1)
		return
	for i in 90:
		await get_tree().process_frame
	await _shot("%s/fala_silhueta.png" % _out)
	# retrato de teste (gradiente) só para ver a moldura com imagem
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	for y in 512:
		for x in 512:
			img.set_pixel(x, y, Color(0.55 + 0.3 * x / 512.0, 0.4, 0.3 + 0.4 * y / 512.0))
	box.portrait.texture = ImageTexture.create_from_image(img)
	box.portrait.visible = true
	box.silhouette.visible = false
	await _shot("%s/fala_retrato.png" % _out)
	get_tree().quit(0)


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png(path)
	print("foto: ", path)
