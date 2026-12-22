extends Node
## --out com tela guarda as duas vistas e o retrato resultante.
## --partida monta um jogo no modo livre e valida o perfil persistido.

var out := ""
var failures := 0
var chosen := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FALHA: ", label)
		failures += 1


func _shot(id: String, creator: Control) -> void:
	for i in 4:
		await get_tree().process_frame
	var box: Control = creator.get_child(0)
	_check(creator.get_global_rect().encloses(box.get_global_rect()), "Painel cortado " + id)
	if out != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(id + ".png"))


func _run() -> void:
	var title := TitleScreen.new()
	add_child(title)
	# Se já existir uma partida, o foco inicial estará em Continuar.
	var new_game: Button = title.menu.get_child(0)
	new_game.pressed.emit()
	var editor = title.creator
	_check(editor != null, "Novo jogo")
	if editor == null:
		get_tree().quit(1)
		return
	editor._back()
	_check(title.creator == null and title.menu.is_visible_in_tree(), "Voltar")
	await get_tree().process_frame
	new_game.pressed.emit()
	editor = title.creator
	var limit := Time.get_ticks_msec() + 120000
	while not editor._figure and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(editor._figure != null, "Prévia HM08")
	await _shot("corpo", editor)
	editor._mode.select(1)
	editor._mode.item_selected.emit(1)
	editor._name.text = "Ari"
	editor._update("barba", "rala")
	editor._update("altura", 1.84)
	editor._update("nariz_larg", 0.45)
	editor._switch(1)
	while editor._dirty or editor._job:
		await get_tree().process_frame
	await _shot("rosto", editor)
	editor._switch(2)
	await _shot("estilo", editor)
	editor.confirmed.connect(func(opts: Dictionary) -> void: chosen = opts)
	await editor._confirm()
	_check(chosen.get("vida_livre", false) and chosen.perfil.nome == "Ari", "Modo e nome")
	_check(chosen.perfil.aparencia.altura == 1.84 and DB.characters.protagonista.aparencia.altura != 1.84, "Aparência individual")
	if out != "":
		var shot := Image.new()
		_check(shot.load_png_from_buffer(Marshalls.base64_to_raw(chosen.perfil.retrato)) == OK and shot.get_size() == Vector2i(256, 256), "Retrato")
		shot.save_png(out.path_join("retrato.png"))
	if "--partida" in OS.get_cmdline_user_args():
		var g = load("res://scripts/game_root.gd").new()
		g.set_meta("opcoes_inicio", chosen)
		add_child(g)
		_check(g.missions.current_id == 0 and not g.hud.waypoint.is_finite(), "Jogo livre com missão")
		var d: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
		_check(d.perfil.nome == "Ari" and g.player.looks == chosen.perfil.aparencia, "Ficha persistida")
		g.hud.dialogue.show_line("protagonista", "Bom dia.", "neutra")
		_check(g.hud.dialogue.lbl_name.text == "Ari", "Nome no diálogo")
	print("Criação · %d falhas" % failures)
	get_tree().quit(1 if failures else 0)
