extends "res://tools/career_diary_runner.gd"
## Perfil isolado: valida opções e o retorno ao menu nas duas direções da troca.

func _capture(page: String) -> void:
	await _frames(4)
	_fit(page)
	if DisplayServer.get_name() != "headless":
		for i in 120:
			if Portraits.pending() == 0:
				break
			await _frames(1)
		await _frames(4)
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(out_dir.path_join(page+".png")) == OK, page)


func _ready() -> void:
	if GameManager.any_save() or FileAccess.file_exists(AppSettings.PATH):
		push_error("Use perfil de teste vazio.")
		get_tree().quit(1)
		return
	AppSettings.intro = false
	AppSettings.reduce_motion = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(6)
	await UIManager.screens_ready()
	var pc: bool = main.desktop != null
	var f := Fighter.new()
	f.face_seed = 628401
	f.sex = "f"
	f.look = {"fem":1}
	f.division = "F57"
	var seed_data := f.look.duplicate(true)
	var previous := Portraits.spec_of(null,f)
	_check(previous.get("procedural",false), "Realista no primeiro uso")
	await _tap("Opções")
	await _capture("mundo")
	if pc:
		await _tap("Retratos")
	await _capture("retratos")
	await _tap_prefix("Selecionar retrato 2D")
	_check(_action("2D").button_pressed, "Toque na imagem seleciona também a legenda")
	AppSettings._read()
	_check(AppSettings.portrait_style == "2d", "Desenho salvo")
	var draw := Portraits.spec_of(null, f)
	_check(not draw.get("procedural",false) and not draw.has("photo_path"), "Desenho sem foto")
	_check(Portraits.key_v(draw,2,Portraits.VERSION) != Portraits.key_v(previous,2,Portraits.VERSION), "Cache por estilo")
	_check(f.look == seed_data, "Atleta intacta")
	await _capture("retrato-2d")
	await _tap("Realista")
	await _tap("2D")
	_check(AppSettings.portrait_style == "2d", "Seleção pelo botão")
	await _tap_prefix("Selecionar retrato REALISTA")
	_check(_action("Realista").button_pressed, "Toque na imagem restaura o estilo realista")
	_check(Portraits.spec_of(null,f) == previous, "Mesmo rosto depois da troca")
	if pc:
		await _tap("Mundo")
	await _tap("Mundo fictício")
	await _capture("afc")
	_check(not AppSettings.world_real, "Fictício selecionado")
	if pc:
		await _tap("Mods")
	await _capture("pacotes")
	_check(_action("Baixar Mundo Real") != null and _action("Instalar pacote .cpmod") != null, "Instalação direta ou por arquivo")
	UIManager.back()
	await _capture("capa-afc")
	if pc:
		_check(String(UIManager.current().get("_art")).begins_with("mirror/"), "PC sem fotografia real no fictício")
	else:
		_check(_action("Próxima capa") == null, "Menu do celular respeita o fictício")
	await _tap("Opções")
	await _tap("Mundo real")
	UIManager.back()
	await _capture("capa-real")
	_check(AppSettings.world_real, "Real reativado")
	_check(_action("Editor") != null, "Uma entrada de Editor")
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Opções e estilo • ",checks," verificações, ",fails," falhas")
	get_tree().quit(1 if fails else 0)
