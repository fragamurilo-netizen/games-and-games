extends Node
## Valida a navegação 2D sem montar o mundo ou gravar preferências da pessoa.
## Com --out=/caminho e um renderer também registra os menus para inspeção.

var _dir := ""
var _failures := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_dir = a.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _frame(id: String, panel: Control = null) -> void:
	for i in 3:
		await get_tree().process_frame
	if panel:
		var bounds := get_viewport().get_visible_rect()
		_check(bounds.encloses(panel.get_global_rect()), "%s saiu da área útil" % id)
	if not _dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(get_viewport().get_texture().get_image().save_png(_dir.path_join(id + ".png")) == OK, "Erro ao salvar " + id)


func _run() -> void:
	var title := TitleScreen.new()
	add_child(title)
	await _frame("titulo", title.menu)
	_check(get_viewport().gui_get_focus_owner() != null, "Título sem foco")
	# Abertura sem partida seleciona Novo. Com partida seleciona Continuar.
	# Um único passo deve chegar a Opções, pulando qualquer linha inativa.
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	title._input(down)
	_check(title._sel == 2, "Direcional não chegou às opções")
	if title._sel != 2:
		get_tree().quit(1)
		return
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	confirm.pressed = true
	title._input(confirm)
	await _frame("opcoes", title.options_panel)
	_check(title.options_panel._picker.has_focus(), "Qualidade sem foco")
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	title.options_panel._input(cancel)
	Pad.note(cancel)
	_check(title._items[2][0].has_focus(), "Foco perdido ao voltar das opções")
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	title._input(up)
	_check(title._sel == (1 if FileAccess.file_exists(TitleScreen.SAVE_PATH) else 0), "Seleção de partida indisponível")
	title.queue_free()
	await get_tree().process_frame
	var loading := LoadingScreen.new()
	add_child(loading)
	loading._on_progress(0.7, "Ruas")
	loading._shown = loading._frac
	await _frame("carregamento", loading._bar_bg)
	_check(loading._label.text.contains("Ruas"), "Etapa incorreta")
	loading.queue_free()
	await get_tree().process_frame
	var bay := TitleScreen.Backdrop.new()
	bay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bay.set_motion(false)
	add_child(bay)
	var hud := Hud.new()
	add_child(hud)
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.f_body = Hud.UI.BODY
	hud.f_cond = Hud.UI.HEAD
	hud.f_med = Hud.UI.MED
	hud.root = Control.new()
	hud.root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(hud.root)
	hud._build_pause()
	hud.toggle_pause()
	await _frame("pausa", hud._pause_body)
	_check(hud._resume.has_focus(), "Pausa sem foco")
	for i in 3:
		hud._switch_section(i)
		await get_tree().process_frame
		_check(hud._pause_grid.get_child_count() > 0, "Aba vazia")
		_check(get_viewport().get_visible_rect().encloses(hud._pause_body.get_global_rect()), "Aba fora da janela")
	Pad.active = true
	hud._fill_pause_keys()
	_check(hud._pause_grid.get_child_count() == 44, "Faltam comandos do controle")
	Pad.active = false
	hud._fill_pause_keys()
	_check(hud._pause_grid.get_child_count() == 58, "Faltam comandos do teclado")
	_check(hud._pause_grid.get_children().any(func(c): return c is Label and c.text == "Trocar de roupa"), "Atalho do guarda-roupa ausente")
	hud._show_settings()
	_check(hud._preferences._picker.has_focus(), "Opções na pausa sem foco")
	hud._preferences.close()
	_check(hud._settings_button.has_focus(), "Não retornou às opções")
	hud._confirm_exit()
	_check(hud._exit_cancel.has_focus(), "A saída deve iniciar com Voltar selecionado")
	hud._cancel_exit()
	hud.toggle_pause()
	var phone := Phone.new()
	hud.add_child(phone)
	phone.setup(null)
	phone.show_phone()
	await _frame("celular", phone.get_node("Aurora"))
	var before := phone.snapshot()
	for pair in Phone.APPS:
		phone._open(pair[0])
		_check(not phone._body.text.is_empty(), "App vazio " + pair[0])
		phone._back()
		_check(phone._last_app.has_focus(), "App perdeu o foco " + pair[0])
	_check(before == phone.snapshot(), "Consultar alterou o telefone")
	phone.notify("Teste", "Mensagem de controle")
	_check(phone._unread.visible, "Mensagem sem indicador")
	(phone._grid.get_child(1) as Button).pressed.emit()
	_check(phone.open_app == "mensagens" and not phone._unread.visible, "Aplicativo de mensagens não foi aberto")
	phone._back()
	phone._open("notas")
	phone._notes.insert_text_at_caret("Teste J")
	await get_tree().process_frame
	_check(phone.snapshot().notas == "Teste J", "Texto da nota não chegou ao salvamento")
	phone.hide_phone()
	_check(not get_tree().paused, "Jogo permaneceu pausado")
	var dialogue := DialogueBox.new()
	hud.root.add_child(dialogue)
	dialogue.setup(hud.f_cond, hud.f_body, hud.f_med)
	dialogue.apply_options({"legendas_grandes": true})
	var id: String = DB.characters.keys()[0]
	dialogue.show_line(id, "Teste de leitura. ".repeat(16))
	dialogue.advance()
	await get_tree().process_frame
	_check(dialogue.lbl_text.visible_ratio == 1.0, "O efeito de digitação voltou após avançar")
	dialogue.advance()
	_check(not dialogue.visible, "O diálogo não fechou")
	dialogue.apply_options({"texto_imediato": true})
	dialogue.show_line(id, "Teste de exibição imediata.")
	_check(dialogue.lbl_text.visible_ratio == 1.0, "Fala imediata começou vazia")
	dialogue.advance()
	hud.queue_free()
	bay.queue_free()
	await get_tree().process_frame
	print("Interface, %d falhas" % _failures)
	get_tree().quit(1 if _failures else 0)
