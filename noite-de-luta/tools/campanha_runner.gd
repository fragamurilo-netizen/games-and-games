extends "res://tools/luta_rapida_runner.gd"
## Menu → criação → cena → oferta → treino → encarada → luta → resultado.
## XDG_DATA_HOME deve apontar para uma pasta de ensaio sem campanha.
const Campaign := preload("res://scripts/ui/screens/campaign_screen.gd")
const Run := preload("res://scripts/systems/campaign_run.gd")


func _press(who: Node, key: String) -> void:
	var slot := who.find_child(key, true, false)
	var button := slot as Button
	if slot is PanelContainer:
		button = slot.find_children("*","Button",true,false)[0] as Button
	_check(button != null and button.is_visible_in_tree(), "Ação visível: " + key)
	if button != null:
		button.pressed.emit()
	await _frames(4)


func _run() -> void:
	if FileAccess.file_exists(Run.FILE) or FileAccess.file_exists(Run.FILE+".bak"):
		printerr("Campanha encontrada. Selecione uma pasta de ensaio vazia.")
		get_tree().quit(1)
		return
	var args := OS.get_cmdline_user_args()
	AppSettings.reduce_motion = false
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.no_rigs = "--sem-modelos" in args
	AppSettings.fight_view = "octagon3d" if "--palco" in args else "2d"
	AppSettings.fight_quality = 2 if "--alta" in args else 1
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(6)
	await _shot("00-menu")
	if not await _tap(I18n.t("Campanha")):
		await _close()
		return
	var c := UIManager.current() as Campaign
	_check(c != null and c._run == null,"Campanha no menu")
	if c == null:
		await _close()
		return
	_check(not GameManager.has_career(),"Modo independente da carreira")
	seed(73)
	_check(c._page == "create", "Sem campanha salva, a tela já abre no atleta")
	await _shot("02-atleta")
	var identity := [c._newcomer.face_seed, c._newcomer.height_cm, c._newcomer.reach_cm, c._newcomer.attrs.duplicate()]
	await _press(c,"Physique")
	var studio := UIManager.top_modal()
	var kind := studio.find_child("PhysiqueKind", true, false) as OptionRow
	_check(kind != null, "Linha do tipo de físico")
	kind.nudge(-1)
	await _tap(I18n.t("Cancelar"))
	_check(c._physique==0, "Cancelar mantém o físico")
	await _press(c,"Physique")
	studio = UIManager.top_modal()
	kind = studio.find_child("PhysiqueKind", true, false) as OptionRow
	for i in 3:
		kind.nudge(1)
	await get_tree().create_timer(.20).timeout
	await _frames(5)
	await _shot("02a-fisico")
	if "--so-fisico" in args:
		var view := studio.find_child("PhysiqueStudio", true, false) as Control
		var accept := studio.find_child("ConfirmPhysique", true, false) as Button
		var clip := view.get_parent() as ScrollContainer
		_check(clip.get_global_rect().grow(1.0).encloses(accept.get_global_rect()),"Confirmar físico sem rolar")
		if view.get("_model") != null:
			var drag := InputEventScreenDrag.new()
			drag.relative = Vector2(60,0)
			var before: float = view.get("_model").azimuth
			view.call("_drag",drag)
			_check(not is_equal_approx(before,view.get("_model").azimuth),"Giro por toque")
			view.call("_view","tronco")
			await _frames(4)
			await _shot("02b-tronco")

	await _press(studio,"ConfirmPhysique")
	_check(c._physique==3 and c._newcomer.look.get("physique")==3,"Escolha de ombros largos")
	_check(identity == [c._newcomer.face_seed, c._newcomer.height_cm, c._newcomer.reach_cm, c._newcomer.attrs], "Físico preserva identidade, medidas e atributos")
	if "--so-fisico" in args:
		await _close()
		return
	await _press(c,"Victory")
	await _tap(I18n.t("Chamar a torcida"))
	_check(c._victory == 9, "Preferência de comemoração")
	if "--feminino" in args:
		c._division = "F57"
		c._base = "judo"
		c._regenerate()
		await _frames()
		_check(c._newcomer.is_female(),"Seleção feminina")
	c._auto = false
	await _press(c,"PCDefault")
	_check(c._run != null and c._run.state.phase == "opening", "Abertura salva")
	_check(c._run.hero().look.get("physique") == 3, "Físico mantido na campanha")
	_check(c._run.hero().look.get("victory") == 9, "Comemoração mantida na campanha")
	await _shot("03-abertura")
	await _press(c,"PCDefault")
	_check(c._film._line == 1, "Próxima fala")
	c.refresh()
	await _frames()
	_check(c._film._line == 1, "Redesenhar conserva o diálogo")
	await _press(c, "Skip")
	_check(c._run.state.phase == "offer", "Propostas no fim da cena")
	await _shot("04-propostas")
	await _press(c,"ShortNotice")
	_check(c._run.state.phase == "offer" and c._poster.b.display_name() == c._run.opponent(1).display_name(), "Tocar na proposta põe o rival no cartaz, sem aceitar")
	await _press(c,"PCDefault")
	_check(c._run.state.selected == 1, "Oferta de substituição")
	await _shot("05-treino")
	await _press(c, "Camp1")
	_check(c._run.state.camp == 1, "Treino de chão")
	await _shot("06-encarada")
	await _press(c, "Skip")
	_check(c._film._waiting, "Pular não responde pela pessoa")
	await _shot("07-respostas")
	c.refresh()
	await _frames()
	await _press(c,"Heat")
	await _press(c,"PCDefault")
	_check(c._film._line == 1, "Réplica no mesmo cenário")
	c.refresh()
	await _frames()
	_check(c._film._line == 1 and c._film._reply == "heat", "Girar a tela conserva a réplica")
	await _shot("08-reacao")
	await _press(c,"PCDefault")
	_check(c._run.state.phase=="fight" and c._run.state.choice=="heat","Provocação antes da luta")
	await _shot("09-card")
	var name_before := c._run.hero().display_name()
	UIManager.back()
	await _frames()
	UIManager.push("campaign")
	await _frames()
	c = UIManager.current()
	_check(c._run.hero().display_name()==name_before and c._run.state.phase=="fight","Retomar antes da luta")
	await _shot("10-retomar")
	await _press(c,"PCDefault")
	c._auto = false
	var watch := "--assistir" in args
	if "--sem-entrada" in args:
		c._walk = false
		c.refresh()
		await _frames()
	await _press(c,"Watch" if watch else "PCDefault")
	var fight := UIManager.current() as FightScreen
	_check(fight != null,"A luta abriu")
	if fight == null:
		await _close()
		return
	if fight._stage != null:
		_check(fight._stage.production == 1, "Arena menor no circuito regional")
		if not AppSettings.no_rigs:
			_check(fight._stage.holding() == c._walk, "Apresentação conforme a preferência")
	if fight._stage != null and fight._stage.holding():
		_check(c._walk, "Entrada habilitada")
		if not watch:
			_check(fight._e.t < .01 and fight._pad == null, "O motor espera a entrada")
		print("Entrada com apresentação")
		await _shot("11-portal")
		fight._advance_broadcast()
		await _frames(8)
	if watch:
		_check(fight._pad == null and fight._e.control_side == -1, "Transmissão sem controle")
	else:
		_check(fight._pad != null and fight._e.control_side == 0,"Controle direto no canto vermelho")
	fight._set_control(1)
	_check(fight._e.control_side != 1, "Campanha não permite assumir o adversário")
	await _shot("12-luta")
	# No ensaio acelerado pode não haver lances filmados para a reprise.
	# A consulta ao arquivo acontece na própria entrega, ainda no round.
	var report: Callable = fight.params.campaign_result
	var deliveries := []
	fight.params.campaign_result = func(w: GameWorld):
		report.call(w)
		var checkpoint: Run = Run.restore()
		_check(checkpoint != null and checkpoint.state.phase == "after", "Resultado salvo antes da reprise final")
		deliveries.append(fight._state)
	await _finish(fight)
	# Em uma decisão, o rodapé mostra os cartões antes de oferecer a comemoração.
	if not fight._reveal_nodes.is_empty():
		await _tap(I18n.t("Ver o resultado"))
	if int(fight._b.result.get("winner_id",-1)) >= 0:
		_check(fight._can_celebrate(), "Anúncio com vencedor")
		await _tap(I18n.t("Comemorar"))
		await _tap(I18n.t("Mortal para trás"))
		_check(fight._stage._asked_victory == 8, "Mortal escolhido no resultado")
	fight.params.campaign_result = report
	_check(deliveries == ["round"], "Resultado entregue uma vez, antes da reprise e da tela final")
	print("Entrega do resultado ", deliveries)
	var saved: Run = Run.restore()
	_check(saved != null and saved.hero().look.get("physique")==3, "Físico permanece no save após a luta")
	_check(saved != null and saved.state.log.size()==1 and saved.state.phase=="after", "Fechar na tela de resultado mantém bolsa e cartel")
	UIManager.back()
	await _frames()
	_check(c._run.state.log.size() == 1 and c._run.state.cash == saved.state.cash, "Volta sem pagamento duplicado")
	await _shot("13-pos")
	await _press(c,"Skip")
	await _shot("14-recap")
	await _tap(I18n.t("Cartel"))
	_check(UIManager.has_modal(), "O cartel abre numa folha")
	await _shot("15-cartel")
	UIManager.handle_back()
	await _frames()
	_check(not UIManager.has_modal() and c._page == "run", "Voltar do cartel")
	await _press(c,"PCDefault")
	_check(c._run.state.phase == "opening" and Run.restore().state.week == c._run.state.week,"Calendário da segunda luta")
	await _shot("16-proximo")
	c._run._file = "user://pasta-ausente/teste.sav"
	_check(not c._save(), "Falha de gravação detectada")
	c._show_page("cover")
	UIManager.handle_back()
	_check(UIManager.has_modal() and UIManager.current() == c, "Falha de gravação protege a saída")
	UIManager.close_modal()
	c._run._file = Run.FILE
	c._retry()
	_check(not c._dirty, "Salvar novamente após recuperar o armazenamento")
	print("Campanha · %s · %s · %d semanas" % [name_before,c._run.state.log[0].method,c._run.state.week])
	await _close()
