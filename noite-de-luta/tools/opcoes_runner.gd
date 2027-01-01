extends "res://tools/pausa_runner.gd"
## As Opções, página por página, no toque, no teclado e no controle: troca de página, volta em dois passos, luta de
## amostra, folhas de idioma e de foto, com e sem carreira aberta.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=opcoes_runner [--pc]

const PAGES := ["graficos", "som", "controles", "luta", "jogo", "dados"]


func _ready() -> void:
	_photo = DisplayServer.get_name() != "headless"
	AppSettings.intro = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	if _photo:
		RenderingServer.render_loop_enabled = false
	await _frames(8)
	await UIManager.screens_ready()
	await _settings()
	print("opções: %d certas, %d erradas" % [_ok, _bad])
	get_tree().quit(int(_bad > 0))


func _option(words: String) -> OptionRow:
	for row: OptionRow in (UIManager.current().get("_list") as OptionList).rows():
		if row.title == words:
			return row
	return null


func _settings() -> void:
	UIManager.goto("menu")
	await _frames(2)
	UIManager.push("settings")
	await _frames(6)
	var s: Variant = UIManager.current()
	_check(s.screen_name == "settings" and s._tab == "graficos", "as opções abrem nos gráficos")
	for p: String in PAGES:
		s._turn_to(p)
		await _shot("menu_" + p)
		_check(s._tab == p and not s._list.rows().is_empty(), "página %s tem linhas" % p)
		for row: OptionRow in s._list.rows():
			_check(row.size.x > 200.0 and row.get_global_rect().end.x <= UILayout.viewport.x + 1.0, "linha cabe na largura: " + row.title)
	s._turn_to("graficos")
	await _frames(3)
	# A linha escolhida explica o ajuste no pé.
	var shade := _option("Sombras")
	s.scroll().ensure_control_visible(shade)
	await _frames(3)
	await _tap(shade.get_global_rect().get_center() - Vector2(shade.size.x * 0.3, 0))
	_check(s._hint.text != "", "a frase do ajuste aparece no pé")
	var step := shade.index
	await _tap(Vector2(shade.get_global_rect().end.x - 16, shade.get_global_rect().get_center().y))
	_check(shade.index != step, "tocar na seta da direita troca o valor")
	await _shot("sombras")
	GraphicsOptions.use_preset("auto")
	# A luta de amostra entra no lugar da foto e sai quando a página muda.
	s.scroll().scroll_vertical = 0
	s.refresh()
	await _frames(3)
	_option("Ver numa luta").nudge(1)
	await _frames(24)
	_check(s._preview != null and s._preview._bench.view != null, "a luta de amostra abre na própria página")
	await _shot("amostra")
	s._turn_to("som")
	await _frames(3)
	_check(s._preview == null, "sair dos gráficos fecha a luta de amostra")
	# Folhas.
	s._turn_to("jogo")
	await _frames(3)
	_option("Idioma").pressed.emit()
	await _shot("idioma")
	_check(UIManager.has_modal(), "o idioma abre numa folha")
	UIManager.close_modal()
	await _frames(14)
	_option("Foto do menu").pressed.emit()
	await _shot("foto_menu")
	UIManager.close_modal()
	await _frames(14)
	# Controle: LB e RB trocam de página; B sai da lista e, depois, da tela.
	s._turn_to("graficos")
	await _frames(2)
	await _joy(JOY_BUTTON_DPAD_DOWN)
	await _joy(JOY_BUTTON_RIGHT_SHOULDER)
	_check(s._tab == "som", "RB vai para a página seguinte")
	await _joy(JOY_BUTTON_LEFT_SHOULDER)
	_check(s._tab == "graficos", "LB volta a página")
	if not s._rail.is_empty():
		s._rail[0].pressed.emit()
		await _frames(2)
		_check(get_viewport().gui_get_focus_owner() is OptionRow, "entrar na página leva à primeira linha")
		await _shot("controle")
		await _joy(JOY_BUTTON_B)
		_check(UIManager.current() == s and get_viewport().gui_get_focus_owner() is PosterButton, "B volta às páginas")
	await _joy(JOY_BUTTON_B)
	await _frames(12)
	_check(UIManager.current().screen_name == "menu", "B sai das opções")
	# Com carreira aberta.
	GameManager.start_career(Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027))
	UIManager.goto("hub")
	await _frames(6)
	UIManager.push("settings", {"tab": "dados"})
	await _shot("carreira_dados")
	s = UIManager.current()
	_check(_option("Sair para o menu") != null and _option("Exportar carreira") != null, "com carreira aberta dá para sair e exportar")
	s._turn_to("jogo")
	await _shot("carreira_jogo")
