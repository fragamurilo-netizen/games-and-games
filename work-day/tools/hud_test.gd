extends Node
## Verifica os fluxos da interface sem esperar os modelos. Para conferir visualmente, passe
## --out=... com Vulkan. As capturas usam o fundo do menu e os controles reais da simulação.
var out := ""
var failed := 0


func _ready() -> void:
	var company := "advocacia"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(out)
		if arg.begins_with("--empresa="):
			company = arg.substr(10)
	var sim := OfficeSim.new()
	sim.setup(company, "m", 44)
	if out != "":
		var image := TextureRect.new()
		image.texture = load("res://assets/menu/%s.webp" % company)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rig := CameraRig.new()
	add_child(rig)
	rig._build_controls()
	sim._next_check = INF
	for i in 220:
		sim.tick(0.5)
	sim._feed("A equipe revisou a entrega de " + str(sim.projects[0].nome) + ".", "bom")
	sim._feed("Tem gente esperando na recepção.")
	var hud := Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.select_request.connect(hud.show_person)
	var bridge := StructureBridge.new()
	bridge.setup(sim)
	var management := StructurePanel.new()
	add_child(management)
	management.bind(bridge, null)
	hud.bind_management(management)
	var bounds := get_viewport().get_visible_rect()
	hud.set_speed(3)
	hud.show_action("A caminho  ·  Escrever ou apagar o plano    |    Esc  Cancelar")
	await _shot("expediente")
	var width := hud._action.size.x
	hud.show_action("E    Consultar pastas")
	hud.toggle_pause()
	await _shot("pausa")
	_check(hud.speed_i == 0 and hud._action.size.x < width, "A dica encolhe e respeita a pausa")
	_check(absf(hud._action.get_global_rect().get_center().x - bounds.get_center().x) <= 1, "Dica centralizada")
	_check(not hud._action.get_global_rect().intersects(rig._port.get_global_rect()), "Dica não cobre a câmera")
	for panel: Control in [hud._header, hud._badge, hud._projects_panel, hud._news_panel]:
		_check(bounds.encloses(panel.get_global_rect()) and hud.over_ui(panel.get_global_rect().get_center()), "Área do HUD visível e protegida " + str(panel.get_global_rect()))
	_check(not hud._projects_panel.get_global_rect().intersects(hud._news_panel.get_global_rect()), "Projetos e notícias sem sobreposição")
	_check(not hud._header.get_global_rect().intersects(hud._projects_panel.get_global_rect()), "Relógio e projetos separados")
	_check(not hud.over_ui(Vector2(bounds.size.x * 0.5, 38)), "Topo livre entre os controles")
	var story_rect := Rect2(bounds.get_center().x - 340, 23, 680, 52)
	_check(not story_rect.intersects(hud._header.get_global_rect()) and not story_rect.intersects(hud._badge.get_global_rect()), "Faixa da História livre")
	var deadlines := hud._projects_panel.find_child("Prazos", true, false) as Button
	var journal := hud._news_panel.find_child("Historico", true, false) as Button
	_check(not hud._projects.is_visible_in_tree() and not hud._feed.is_visible_in_tree(), "Listas começam recolhidas")
	_check(hud._headline.text == sim.log[0].texto, "A notícia mais recente aparece mesmo com a lista fechada")
	var nearest: Dictionary = sim.projects[0]
	for project: Dictionary in sim.projects:
		if project.prazo_dia < nearest.prazo_dia:
			nearest = project
	_check(hud._project_name.text == nearest.nome, "Mostra a entrega mais urgente")
	deadlines.button_pressed = true
	journal.button_pressed = true
	await _shot("historico")
	_check(hud._projects.is_visible_in_tree() and hud._feed.is_visible_in_tree(), "Abre os históricos")
	_check(not hud._projects_panel.get_global_rect().intersects(hud._news_panel.get_global_rect()), "Listas abertas não se sobrepõem")
	deadlines.button_pressed = false
	journal.button_pressed = false
	for i in 5:
		await get_tree().process_frame
	_check(hud._projects_panel.size.y <= 70 and hud._news_panel.size.y <= 70, "Listas recolhidas devolvem o espaço da cena")
	_check(bounds.encloses(hud._news_panel.get_global_rect()), "Notícias voltam à base da tela")
	var seconds := hud._last_second
	sim.hour += 1.0 / 60.0
	hud._process(0)
	_check(hud._last_second > seconds and hud._clock.text == sim.clock_text(), "Relógio acompanha a simulação")
	hud.toggle_pause()
	_check(hud.speed_i == 3, "Retoma a velocidade anterior")
	hud._team_btn.pressed.emit()
	await _shot("equipe")
	var member := sim.staff[0]
	hud._search.text = member.nome
	hud._search.text_changed.emit(member.nome)
	_check(hud._team_box.get_child_count() == 1, "Filtra equipe por nome")
	hud._team_box.get_child(0).pressed.emit()
	if out != "":
		for i in 200:
			if hud._portrait.texture:
				break
			await get_tree().process_frame
		_check(hud._portrait.texture != null, "Retrato da ficha")
	await _shot("ficha")
	_check(hud.selected_id == member.id and not hud._team.visible and hud._panel.visible, "Seleciona pela busca")
	if member.present() and member.status != "saindo":
		for control: Node in hud._panel_box.get_children():
			if control is Button and "ELOGIAR" in control.text:
				control.pressed.emit()
				break
		_check(hud._action_group == "elogio", "Troca a categoria de ações na ficha")
	for key: Button in hud._speed_btns + rig._buttons + [hud._team_btn, hud._manage, hud._destinations]:
		_check(key.icon != null and key.accessibility_name != "" and key.tooltip_text != "", "Atalho com ícone e texto acessível")
	hud._profile_tabs.current_tab = 1
	await _shot("estado")
	_check(hud._panel_box.find_children("*", "ProgressBar", true, false).size() == 9, "Exibe indicadores da ficha")
	hud._profile_tabs.current_tab = 2
	await _shot("perfil")
	var personality := sim.ai.personality(member)
	var observed: Array = []
	for label: Label in hud._panel_box.find_children("*", "Label", true, false):
		observed.append(label.text)
	for field: String in ["title", "goal", "approach", "routine", "reason"]:
		_check(personality[field] in observed, "Personalidade na ficha • " + field)
	management.open_hr()
	await _shot("rh")
	_check(not rig._port.get_global_rect().intersects(management._panel.get_global_rect()), "Câmera e Gestão não se sobrepõem")
	_check(not hud._badge.get_global_rect().intersects(management._panel.get_global_rect()), "Atalhos da empresa livres")
	_check(hud._manage.button_pressed and management.is_open() and not hud._panel.visible, "RH e ficha ficam na mesma lateral sem sobreposição")
	management.open_dismissal(member.id)
	await _shot("desligamento")
	_check(management._confirm_fire == member.id and not member.gone(), "Revisão sem demitir")
	management._hr_back(false)
	var vacancy := bridge.hr.open_vacancy(bridge.hr.cargos().back().id)
	if not vacancy.has("why") and not bridge.hr.waiting().is_empty():
		management._interview = bridge.hr.waiting()[0].id
		management.refresh()
		if out != "":
			for i in 200:
				if management._photos._target.texture:
					break
				await get_tree().process_frame
			_check(management._photos._target.texture != null, "Retrato da entrevista")
		await _shot("entrevista")
		_check(bounds.encloses(management._panel.get_global_rect()), "Entrevista na tela")
	management._tabs.current_tab = 0
	await _shot("sala")
	management.set_open(false)
	hud.show_event({"titulo": "Decisão pendente", "texto": "O cliente solicitou uma estimativa de entrega para amanhã.", "escolhas": [{"texto": "Revisar os prazos com a equipe antes de responder ao cliente e apresentar a nova estimativa na reunião."}, {"texto": "Manter o prazo anterior."}]})
	await _shot("decisao")
	_check(hud._modal.is_visible_in_tree() and bounds.encloses(hud._modal.get_global_rect()), "Evento visível")
	var shortcut := InputEventKey.new()
	shortcut.pressed = true
	shortcut.keycode = KEY_2
	var picked := []
	hud.event_choice.connect(func(index: int) -> void: picked.append(index))
	hud._unhandled_input(shortcut)
	_check(picked == [1], "Tecla 2 confirma a segunda alternativa")
	_check(not hud.modal_open() and not hud._shade.visible and hud.layer == 5, "Libera o HUD ao decidir")
	var report := sim.report.duplicate(true)
	report.merge({"dinheiro": sim.money, "humor": 0.68, "satisfacao": 0.8}, true)
	for i in 100:
		report.fatos.append("Atualização do expediente %d" % i)
	hud.show_report(report)
	await _shot("relatorio")
	_check(bounds.encloses(hud._modal.get_global_rect()) and hud._modal_scroll.get_v_scroll_bar().visible, "O relatório longo ganha rolagem")
	(hud._modal_box.get_child(-1) as Button).pressed.emit()
	_check(not hud.modal_open(), "Fecha o relatório")
	print("HUD %s | falhas %d" % [company, failed])
	get_tree().quit(1 if failed else 0)


func _shot(name: String) -> void:
	for i in 5:
		await get_tree().process_frame
	if out != "":
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		_check(shot.save_png(out.path_join(name + ".png")) == OK, "Imagem " + name)


func _check(ok: bool, note: String) -> void:
	if not ok:
		failed += 1
		push_error(note)
