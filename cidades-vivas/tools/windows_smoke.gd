extends SceneTree
## Exercita as entradas normais do pacote em um perfil vazio. Não iniciar no perfil do jogador.

func _initialize() -> void:
	_run.call_deferred()


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _run() -> void:
	var isolated := OS.get_environment("CV_TEST_DIR").replace("\\", "/")
	if isolated.is_empty() or not OS.get_user_data_dir().replace("\\", "/").begins_with(isolated + "/"):
		_fail("Só execute este teste pelo exportador em um perfil temporário.")
		return
	var save := "user://save/mare_alta.json"
	if FileAccess.file_exists(save):
		_fail("Já existe uma campanha no perfil de teste.")
		return
	var entry := str(ProjectSettings.get_setting("application/run/main_scene"))
	if change_scene_to_file(entry) != OK:
		_fail("Não carregou a cena principal: " + entry)
		return
	await scene_changed
	await process_frame
	_key(KEY_ENTER)
	var start := Time.get_ticks_msec()
	while not current_scene.has_node("Jogo/MareAlta"):
		if Time.get_ticks_msec() - start > 150000:
			_fail("Enter no menu não abriu Maré Alta.")
			return
		await process_frame
	await process_frame
	var game := current_scene.get_node("Jogo")
	var story := game.get_node("MareAlta")
	if not FileAccess.file_exists(save) or not story.target.is_finite():
		_fail("A primeira missão está sem checkpoint ou sem destino.")
		return
	_key(KEY_J)
	await process_frame
	if not story.card.visible:
		_fail("J não abriu o diário da campanha.")
		return
	_key(KEY_J)
	await process_frame
	if story.card.visible or paused:
		_fail("O diário não devolveu o controle ao jogador.")
		return
	var initial: bool = game.camera.is_perspective()
	_key(KEY_V)
	await process_frame
	if game.camera.is_perspective() == initial:
		_fail("V não alternou a câmera.")
		return
	_key(KEY_V)
	await process_frame
	if game.camera.is_perspective() != initial:
		_fail("V não voltou à câmera anterior.")
		return
	_key(KEY_E)
	await process_frame
	if game.hud.dialogue.current_id != "motorista_mare_alta" or not game.hud.dialogue.story_portrait.visible:
		_fail("E não iniciou a conversa com retrato na chegada.")
		return
	print("PACOTE OK: menu, campanha, checkpoint, diário, duas câmeras, conversa e retrato.")
	quit(0)
