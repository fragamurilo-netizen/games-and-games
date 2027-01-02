extends "res://tools/menus_navegacao_runner.gd"
## Seleção de lutador da Luta rápida: peso, organização, competição, arena, regras, PRONTO e luta.
## Usar um diretório de dados isolado: grava a última escolha e os elencos montados.
## bash tools/ci_run.sh luta-rapida res://tools/design_shots.gd -- --runner=luta_rapida_runner
## Em pé, o elenco é uma parede de rostos. Com --deitado, são as duas listas.
const Screen := preload("res://scripts/ui/screens/select_screen.gd")


func _wait_ready(screen: Screen) -> void:
	# O limite é em tempo: sem desenhar, milhares de quadros passam antes de o elenco chegar.
	var limit := Time.get_ticks_msec() + 60000
	while not screen._loaded and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_check(screen._loaded, "Elencos prontos")
	await _frames(6)


## Os corpos em 3D chegam um de cada vez.
func _settle() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(2.6).timeout


func _run() -> void:
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	if "--alta" in OS.get_cmdline_user_args():
		AppSettings.fight_quality = 2
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Screen.PREFS))
	if DisplayServer.get_name() == "headless":
		get_tree().root.size = Vector2i(1280, 592) if "--deitado" in OS.get_cmdline_user_args() else Vector2i(390, 844)
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(4)
	UIManager.push("quick_fight")
	var s := UIManager.current() as Screen
	await _wait_ready(s)
	await _settle()
	await _shot("1-selecao")
	_check(s._pick[0] != null and s._pick[1] != null and s._pick[0] != s._pick[1], "Dois atletas diferentes")
	_check(s._pick[0].division == "M70" and s._org == ["ufc", "ufc"], "Abre no Leve com a maior liga")
	_fits(s)
	s._boxing_wrestling()
	await _frames(3)
	var duel := s._match()
	var test_bout: Bout = duel.bouts.values()[0]
	var red := duel.fighter(test_bout.a)
	var blue := duel.fighter(test_bout.b)
	_check(red.division == "M77" and blue.division == "M77" and red.base == "boxe" and blue.base == "wrestling", "Boxe e wrestling entram na exibição")
	_check(red.height_cm == 187 and red.reach_cm == 195 and blue.height_cm == 174 and blue.reach_cm == 178, "A exibição preservou os dois biotipos")
	s._change_weight("M70")
	await _frames(3)
	# Lutador: um passo do direcional troca só o lado em foco.
	_check(s._tall != ("--deitado" in OS.get_cmdline_user_args()), "A disposição segue a tela")
	s._wheels[0].grab_focus()
	await _pad(JOY_BUTTON_DPAD_RIGHT if s._tall else JOY_BUTTON_DPAD_DOWN)
	_check(s._wheels[0].index == 1 and s._wheels[1].index == 1 and s._wheels[0].has_focus(), "Direcional anda no elenco")
	# Organização: nas listas, esquerda e direita; na parede de rostos, os gatilhos.
	var before: String = s._org[0]
	if s._tall:
		await _pull(JOY_AXIS_TRIGGER_RIGHT)
	else:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(s._org[0] != before and s._org[1] == before, "Troca a organização de um lado só")
	_check(s._show.comp == "ufc", "Ligas diferentes ficam na competição maior")
	s._change_org(1, s._org[0])
	_check(Screen.Show.org_of(s._show.comp) == s._org[0], "Dupla da mesma liga leva a competição junto")
	_check(int(s._show.arena) == int(Screen.Show.HOME[s._show.comp]), "E a arena da casa")
	# Peso: LB e RB, dos dois lados.
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(s._division != "M70" and s._pick[0].division == s._division and s._pick[1].division == s._division, "RB troca o peso dos dois")
	s._change_weight("F57")
	await _frames(3)
	_check(s._pick[0].sex == "f" and s._pick[0].division == "F57", "Categoria feminina")
	s._change_org(0, "ufc")
	s._change_org(1, "ufc")
	await _settle()
	await _shot("2-feminino")
	# Competição e arena.
	s._open_comps()
	await _frames(4)
	await _shot("3-competicao")
	UIManager.close_modal()
	await _frames(20)
	# A noite numa folha só: arena por cima dela, rounds e cinturão nas setas.
	s._open_night()
	await _frames(4)
	await _shot("3-noite")
	s._open_arenas()
	await _frames(4)
	await _tap(Screen.Show.arena_line(24))
	_check(int(s._show.arena) == 24, "Troca a arena")
	_check(UIManager.has_modal() and s._sheet_rows.arena.value_name() == Screen.Show.arena_name(24), "A folha da noite continua aberta com a arena nova")
	for key: String in ["rounds", "belt"]:
		s._sheet_rows[key].nudge(1)
	_check(s._show.rounds == 5 and s._show.belt, "Rounds e cinturão")
	UIManager.close_all_modals()
	await _frames(4)
	_check(s._portal == 2, "A apresentação completa é a de partida")
	for shown: int in [0, 1, 2]:
		s._cycle("portal", 1)
		_check(s._portal == shown, "Escolhe quanto da apresentação assistir")
	# Busca em todos os elencos.
	s._change_weight("M93")
	var target: Fighter = Screen.Roster.fighters("ufc", "M84")[3]
	s._go_to(1, target)
	_check(s._pick[1] == target and s._division == "M84" and s._pick[0].division == "M84", "A busca leva até o atleta e o peso dele")
	s._generate(0, "wrestling")
	_check(s._pick[0] == s._guest[0] and s._wheels[0].index == 0 and s._pick[0].base == "wrestling", "Atleta criado entra na mesa")
	s._change_org(0, "ufc")
	# PRONTO nos dois lados e luta.
	s._wheels[0].grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(s._ready_side[0] and s._wheels[1].has_focus(), "A confirma o vermelho e passa para o azul")
	await _pad(JOY_BUTTON_B)
	_check(UIManager.current() == s and not s._ready_side[0], "B desfaz o PRONTO")
	s._confirm(0)
	s._confirm(1)
	_check(s._start_button.has_focus(), "Os dois prontos levam ao LUTAR")
	await _settle()
	await _shot("4-pronto")
	if DisplayServer.get_name() != "headless":
		# Com tela, só as fotos. A luta inteira é conferida sem tela, que roda bem mais rápido.
		await _close()
		return
	# Quem controla também assiste à apresentação escolhida; o controle só chega no sino.
	s._view = "2d"
	s._control = "0"
	for shown: int in [2, 1, 0]:
		s._portal = shown
		s._start()
		await _frames(6)
		var opening := UIManager.current() as FightScreen
		_check(opening != null and opening._stage.intro == (shown > 0), "A abertura segue a escolha %d" % shown)
		_check(opening != null and opening._stage.walkout == (shown == 2), "A caminhada só na completa (%d)" % shown)
		_check(opening != null and opening._after_walk == (0 if shown > 0 else -1), "O controle espera a apresentação (%d)" % shown)
		if opening != null:
			opening._stage.skip_intro()
			await _frames(4)
			_check(opening._after_walk < 0, "Pular leva ao controle (%d)" % shown)
		UIManager.back()
		await _frames(4)
	s._portal = 2
	s._control = "-1"
	var pair := s._pair()
	s._start()
	await _frames(6)
	var fight := UIManager.current() as FightScreen
	_check(fight != null and fight._exhibition != null, "Abre a luta")
	if fight != null:
		var w := fight._exhibition
		var b: Bout = w.bouts.values()[0]
		_check(w.fighter(b.a).display_name() == pair[0].display_name() and w.fighter(b.b).display_name() == pair[1].display_name(), "A dupla escolhida entra na jaula")
		_check(b.rounds == 5 and b.title and w.event(b.event_id).city == "Saitama", "Rounds, cinturão e arena valem na luta")
		await _finish(fight)
		_check(b.status == "feita", "A luta termina")
		await _tap("Revanche")
		await _frames(6)
		var second := UIManager.current() as FightScreen
		_check(second != fight and second._exhibition.events.values()[0].city == "Saitama", "A revanche fica na mesma noite")
		await _finish(second)
		UIManager.back()
	await _frames(6)
	_check(UIManager.current() == s and not s._any_ready(), "Volta para a seleção")
	var name := s._pick[1].display_name()
	UIManager.back()
	await _frames(4)
	UIManager.push("quick_fight")
	s = UIManager.current() as Screen
	await _wait_ready(s)
	_check(s._division == "M84" and s._pick[1].display_name() == name, "Lembra a última mesa")
	await _close()


## Tudo que se toca cabe na tela e tem tamanho para o dedo.
func _fits(screen: BaseScreen) -> void:
	var area := screen.get_global_rect().grow(1.0)
	for b: Node in screen.find_children("*", "BaseButton", true, false):
		if not (b as Control).is_visible_in_tree():
			continue
		var r := (b as Control).get_global_rect()
		_check(area.encloses(r), "Fora da tela: %s %s" % [b.accessibility_name, r])
		_check(minf(r.size.x, r.size.y) >= 50.0, "Alvo pequeno: %s %s" % [b.accessibility_name, r.size])


func _pad(button: int) -> void:
	for down: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(1)
	await _frames(3)


func _pull(axis: int) -> void:
	for force: float in [1.0, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis
		ev.axis_value = force
		Input.parse_input_event(ev)
		await _frames(2)
	await _frames(3)


func _finish(fight: FightScreen) -> void:
	if fight._pad != null:
		fight._set_control(-1)
	# Sem desenhar enquanto a luta corre: as fotos são das telas, não do combate.
	RenderingServer.render_loop_enabled = false
	for frame in 2400:
		if fight._state == "done":
			break
		if fight._state == "recap":
			fight._leave_recap()
		elif fight._state == "corner":
			fight._start_round()
		fight._clock = 99999.0
		fight._skip = true
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	_check(fight._state == "done", "A luta chega ao fim (parou em %s, round %d)" % [fight._state, fight._e.round_no])
	await _frames(4)


func _close() -> void:
	# A leitura de retratos roda em segundo plano: fechar no meio dela derruba o processo.
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limit:
		if not HumanPortrait._running and HumanPortrait._queue.is_empty() and Portraits.pending() == 0:
			break
		await get_tree().process_frame
	print("Falhas: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
