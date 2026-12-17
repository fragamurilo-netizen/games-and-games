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


func _select(title: Node, id: String) -> bool:
	for _i in title._items.size():
		if title._items[title._sel][1] == id:
			_key(KEY_ENTER)
			return true
		_key(KEY_DOWN)
	return false


func _check_editor(title: Node) -> bool:
	if not _select(title, "bastos"):
		return false
	await process_frame
	var editor := title.get_node_or_null("CriadorBastos")
	if not editor or not title._busy:
		return false
	var start := Time.get_ticks_msec()
	while editor.preview.actor == null:
		if Time.get_ticks_msec() - start > 20000:
			return false
		await process_frame
	_key(KEY_ESCAPE)
	await process_frame
	return not title._busy and not title.has_node("CriadorBastos")


func _check_phone() -> bool:
	var phone: Node = root.get_node("Game").aurora_phone
	if not phone:
		return false
	_key(KEY_F4)
	await process_frame
	if not phone.open_now or not phone.panel.visible:
		return false
	phone.show_page("Música")
	var radio: Node = phone.services.radio
	if radio.presets.size() < 2:
		return false
	for station: Dictionary in radio.presets:
		if not radio.tune(station.id):
			return false
		if radio.player.stream.get_length() <= 0 or not radio.player.stream.loop:
			return false
	_key(KEY_F4)
	await process_frame
	return not phone.open_now and not phone.panel.visible and not paused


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
	var title := current_scene.get_child(0)
	if not await _check_editor(title):
		_fail("Não abriu e fechou o editor de Bastos com prévia 3D.")
		return
	if not _select(title, "novo"):
		_fail("Não encontrou o item de nova campanha.")
		return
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
	if not await _check_phone():
		_fail("O celular da campanha ou o áudio empacotado falhou.")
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
	print("PACOTE OK: menu, prévia de Bastos, campanha, checkpoint, diário, celular, rádio, duas câmeras, conversa e retrato.")
	quit(0)
