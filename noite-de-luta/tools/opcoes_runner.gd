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


func _unfold(words: String) -> void:
	var f := _option(words)
	_check(f != null and f.kind == OptionRow.Kind.FOLD, "assunto na página: " + words)
	if f != null and not f.opened:
		f.pressed.emit()
	await _frames(4)


## Os itens por assunto, com o peso de cada um; a ajuda por queixa, o desfazer e o que o teste do aparelho conclui.
func _graphics(s: Variant) -> void:
	var list: OptionList = s._list
	GraphicsPage.use_level("ultra")
	s.refresh()
	await _frames(3)
	list = s._list
	_check(list.foot is LoadBars and list.foot.is_visible_in_tree(), "o peso dos ajustes fica à vista no pé")
	for it: Dictionary in GraphicsPage.items():
		if _option(it.title) == null:
			_check(false, "item na página: " + it.title)
			continue
		var row := _option(it.title)
		_check((row.weight >= 0) == (int((it.cost as Array).max()) > 0), "barras de peso só em quem pesa: " + it.title)
		_check(row.hint != "" or it.hint == "", "o item se explica: " + it.title)
	await _unfold("Atletas")
	_check(_option("Corpo e pele").is_visible_in_tree(), "abrir o assunto mostra os itens dele")
	await _shot("grafico_atletas")
	_option("Atletas").pressed.emit()
	await _frames(3)
	_check(not _option("Corpo e pele").visible, "fechar o assunto guarda os itens")
	# Cada aperto deixa mais leve, até o fim do caminho; desfazer volta um passo por vez.
	await _unfold("O que está incomodando?")
	var heavy := GraphicsPage.load_of(GraphicsPage.items())
	var start: Dictionary = GraphicsOptions._mine[GraphicsOptions.handheld()].duplicate()
	var steps := 0
	while steps < 60 and not GraphicsPage.relieve("engasga").is_empty():
		var now := GraphicsPage.load_of(GraphicsPage.items())
		_check(now[0] + now[1] < heavy[0] + heavy[1], "aliviar pesa menos a cada passo")
		heavy = now
		steps += 1
	_check(steps > 3 and steps < 60, "a ajuda chega ao fim (%d passos)" % steps)
	GraphicsOptions._mine[GraphicsOptions.handheld()] = start.duplicate()
	GraphicsOptions._changed()
	_option("A luta engasga").pressed.emit()
	_option("O aparelho esquenta").pressed.emit()
	await _shot("grafico_queixa")
	_check(_option("Desfazer").visible and String(_option("Qualidade").value()) == "meu", "a ajuda muda itens e oferece desfazer")
	_option("Desfazer").pressed.emit()
	_option("Desfazer").pressed.emit()
	_check(GraphicsOptions._mine[GraphicsOptions.handheld()] == start and not _option("Desfazer").visible, "desfazer devolve os ajustes de antes")
	GraphicsOptions.choose("resolucao", 60)
	GraphicsOptions.choose("foco", 2)
	GraphicsPage.relieve("borrado")
	_check(GraphicsOptions.value("resolucao") > 60 and GraphicsOptions.value("foco") < 2, "imagem borrada sobe a resolução e tira o desfoque")
	var lit := GraphicsOptions.value("brilho")
	GraphicsPage.relieve("escuro")
	_check(GraphicsOptions.value("brilho") > lit, "escuro demais clareia a luta")
	# Voltar um assunto ao nível.
	GraphicsPage._sync(list)
	await _unfold("Desempenho")
	var back: OptionRow = null
	for row: OptionRow in list.rows():
		if row.get_meta(&"reset", "") == "Desempenho":
			back = row
	_check(back != null and back.visible, "assunto mexido oferece voltar ao nível")
	back.pressed.emit()
	_check(not GraphicsOptions.picked("resolucao") and GraphicsOptions.picked("brilho") and not back.visible, "voltar um assunto não mexe nos outros")
	GraphicsOptions.use_preset("auto")
	# O que o teste conclui, com medidas prontas.
	var bad := {"quadro_ms": {"media": 24.0, "p95": 30.0}, "resolucao": [1080, 1200]}
	var half := {"quadro_ms": {"media": 11.0, "p95": 13.0}, "resolucao": [540, 600]}
	var got := GraphicsPage.read(bad, half, 60)
	_check(not got.ok and got.holds == 40 and got.guilty == 0 and got.fps == 42, "o teste diz o que segura e quem segura: " + str(got))
	GraphicsPage.verdict(list, got)
	await _shot("grafico_teste")
	_check(UIManager.has_modal(), "o resultado do teste abre numa folha")
	UIManager.close_modal()
	await _frames(14)
	got = GraphicsPage.read({"quadro_ms": {"media": 12.0, "p95": 15.0}, "resolucao": [1080, 1200]}, half, 60)
	_check(got.ok and got.holds == 60, "aparelho folgado passa no teste")
	GraphicsPage._found(list, {"preset": "alto", "text": "Este aparelho segura 60 quadros por segundo no nível Alto.",
		"niveis": {0: {"media": 7.1}, 1: {"media": 10.4}, 2: {"media": 15.6}, 3: {"media": 27.0}}})
	await _shot("grafico_melhor")
	UIManager.close_modal()
	await _frames(14)
	# O teste de verdade, do começo ao fim: a luta roda na tela inteira e o resultado abre numa folha.
	await GraphicsPage._try_now(list)
	await _shot("grafico_medido")
	_check(UIManager.has_modal() and not UIManager.top_modal().has_meta(&"hold"), "testar os ajustes termina no resultado")
	UIManager.close_modal()
	await _frames(14)
	s.refresh()
	await _frames(3)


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
		for row: OptionRow in s._list.rows().filter(func(r: OptionRow) -> bool: return r.visible):
			_check(row.size.x > 200.0 and row.get_global_rect().end.x <= UILayout.viewport.x + 1.0, "linha cabe na largura: " + row.title)
	s._turn_to("graficos")
	await _frames(3)
	await _graphics(s)
	# A linha escolhida explica o ajuste no pé.
	await _unfold("Imagem")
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
