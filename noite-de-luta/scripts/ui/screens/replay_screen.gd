extends BaseScreen
static var _studio_runtime: GDScript
## A transmissão roda as ações arquivadas sem voltar a simular a luta.
const Recording := preload("res://scripts/systems/bout_recording.gd")
const Review := preload("res://scripts/ui/components/tape_review.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const TV := preload("res://scripts/ui/cagepulse_tv.gd")
const Special := preload("res://scripts/systems/tv_specials.gd")
const Theater := preload("res://scripts/ui/components/fight_theater.gd")
const BREAK_S := 3.0
## Velocidades do botão, em ordem de toque. 1× é o ritmo real da luta (antes 0,82×, o mais
## lento da tela de luta, e o replay parecia arrastado).
const SPEEDS: Array[float] = [1.0, 2.0, 0.5, 0.25]
const SPEED_LABELS := ["1×", "2×", "0,5×", "0,25×"]
## O lance que fecha o recorte, quando é grande (knockdown, nocaute, finalização encaixada,
## golpe que balança), passa em câmera lenta, como na reprise da TV. O resto corre no ritmo.
const CLIMAX_MIN := 3.4
const CLIMAX_RATE := 0.5
## Recorte fraco (o maior lance do round foi um golpe de raspão) é pulado na sequência
## automática quando a luta tem algum lance de verdade. Tocar em "próximo lance" ainda mostra.
const WEAK := 1.6
## Pausa entre um recorte e outro e o máximo de segundos de luta antes do lance.
const GAP_S := 0.45
const LEAD_S := 8.0

var _b: Bout
var _slot: VBoxContainer
var _toggle: Button
var _prev: Button
var _next: Button
var _round_label: Label
var _stage: FightStage2D
var _display: Control
var _index := 0
var _pending: Array
var _pause := false
const ANGLES := ["Transmissão", "Lateral", "De cima", "Detalhe"]
var _angle := 0
var _angle_button: Button
var _speed := 0
var _climax := false
var _armed := false
var _seeking := false
var _done := false
var _gap := 0.0
var _clock_action := -1
var _lineup: Array[int] = []
var _cursor := 0
var _summary: Label
var _numbers: VBoxContainer
var _countdown := 0.0
## Tela cheia: a mesma escolha da luta ao vivo. O fim do replay volta à página da luta.
var _cinema := false
var _cinema_want := false
var _was_land := false
var _seen := false
var _sheet: ColorRect
var _theater: Theater
var _speed_button: Button


func world() -> GameWorld:
	# Exibições dos Especiais têm IDs próprios e nunca entram na lista da carreira.
	return params.get("tv_world", GameManager.world)


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = TV.NAME
	_cinema_want = AppSettings.fight_theater
	show_nav = false
	intro_enabled = false
	fit_content = false
	scroll().follow_focus = true
	set_process(false)
	for id: int in p.get("queue", []):
		if not _lineup.has(id) and Reel.playable(world(), world().bout(id)):
			_lineup.append(id)
	if not _lineup.is_empty():
		_cursor = maxi(0, _lineup.find(int(p.get("bout", -1))))
		params.bout = _lineup[_cursor]
	_index = int(p.get("clip", 0))


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_stage) or UIManager.current() != self or UIManager.has_modal():
		return
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START: _toggle_play()
			JOY_BUTTON_LEFT_SHOULDER: _step(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _step(1)
			JOY_BUTTON_Y: _cycle_speed()
			JOY_BUTTON_BACK: _cycle_angle()
			JOY_BUTTON_X: _set_cinema(not _cinema)
			_: return
		_sync_cinema()
		get_viewport().set_input_as_handled()
		return
	if not preload("res://scripts/ui/pc_controls.gd").enabled():
		return
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.is_command_or_control_pressed():
		return
	match event.keycode:
		KEY_SPACE: _toggle_play()
		KEY_C: _cycle_angle()
		KEY_LEFT: _step(-1)
		KEY_RIGHT: _step(1)
		_: return
	get_viewport().set_input_as_handled()


func _motion(on: bool) -> void:
	_stage.set_process(on)
	if _display is FightView3D:
		(_display as FightView3D).play_motion(on)
	elif _display != _stage:
		_display.set_process(on)


func editor_back() -> bool:
	if not _cinema:
		return false
	_set_cinema(false)
	return true


func _exit_tree() -> void:
	Theater.lie_down(false)
	if _cinema:
		Theater.spread(_sheet, false)


func on_hide() -> void:
	set_process(false)
	Theater.lie_down(false)
	if _cinema:
		Theater.spread(_sheet, false)
	if is_instance_valid(_stage):
		_motion(false)
		Sfx.crowd_stop(0.25)


func on_show() -> void:
	super.on_show()
	if is_instance_valid(_stage) and not _done and not _pause:
		_crowd()
		_motion(_countdown <= 0.0)
		set_process(true)
	_sync_cinema()


func _crowd() -> void:
	Sfx.crowd_start([0.55, 0.9, 1.12][clampi(_stage.production, 0, 2)])


func refresh() -> void:
	var w := world()
	var land := UILayout.is_landscape() and OS.has_feature("mobile")
	if land != _was_land:
		# Deitar o aparelho abre o replay inteiro; levantar volta à página.
		_was_land = land
		_cinema_want = land or AppSettings.fight_theater
	var target := w.bout(int(params.get("bout", -1)))
	# Girar o aparelho redistribui o quadro e os controles. Mantém a pose,
	# o próximo lance, a câmera lenta e uma pausa durante a passagem de luta.
	var keep := is_instance_valid(_stage) and _b == target and Reel.playable(w, target)
	if keep:
		_display.get_parent().remove_child(_display)
	var c := reset()
	_b = target
	if not Reel.playable(w, _b):
		set_process(false)
		_studio().state(c, _studio().scope({}, true), "empty", I18n.t("Luta sem gravação"))
		return
	var ev := w.event(_b.event_id)
	var studio: Dictionary = _studio().scope(Promotions.identity(w, ev), true)
	screen_subtitle = RealOrgs.title_of(w, ev).trim_prefix(TV.NAME + " · ")
	UIManager.refresh_chrome()
	var details := UIKit.vbox(UITokens.S2)
	_slot = UIKit.vbox(0)
	_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if UILayout.is_landscape():
		var split := UIKit.hbox(UITokens.S3)
		c.add_child(split)
		split.add_child(_slot)
		details.custom_minimum_size.x = clampf(content_width() * 0.38, 452.0, 510.0)
		split.add_child(details)
	else:
		c.add_child(_slot)
		c.add_child(details)
	var bar := UIKit.hbox(UITokens.S1)
	var title := UIKit.fit_font(UIKit.label(TV.names(w, _b), "Section"), UITokens.F_META)
	title.add_theme_font_override(&"font", studio.display_font)
	title.tooltip_text = TV.names(w, _b)
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(title)
	_round_label = UIKit.label("", "Caps")
	_studio().number(_round_label, studio)
	_round_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_round_label)
	if not params.has("tv_world"):
		bar.add_child(TV.favorite(w, _b))
	details.add_child(bar)
	_summary = UIKit.label("", "H3", true)
	_summary.visible = false
	details.add_child(_summary)
	details.add_child(_controls())
	if params.get("view", AppSettings.fight_view) == "octagon3d":
		_angle_button = UIKit.button(_angle_text(), "GhostButton", _cycle_angle)
		_angle_button.tooltip_text = I18n.t("Mudar câmera") + "  ·  C / Back"
		details.add_child(_angle_button)
	if _b.result.has("tape"):
		details.add_child(UIKit.button(I18n.t("Leitura da luta"), "GhostButton", _review, "tactics"))
	if not params.has("tv_world"):
		_connections(details, w, ev)
	else:
		details.add_child(UIKit.button(I18n.t("Voltar ao resultado" if params.has("exhibition") else "Voltar ao especial"), "GhostButton", UIManager.back, "trophy"))
	_numbers = UIKit.vbox(UITokens.S2)
	_numbers.visible = false
	details.add_child(_numbers)
	if _lineup.size() > 1:
		_queue_rows(w, c)
	elif not params.has("tv_world"):
		_related(w, ev, c)
	if keep:
		_mount()
		_update_controls()
		if _done or _countdown > 0.0:
			_score()
	else:
		_play(clampi(_index, 0, _b.reel.size() - 1))


func _mount() -> void:
	var h := UILayout.viewport.y - 168.0 if UILayout.is_landscape() else content_width() * 0.78
	_display.custom_minimum_size = Vector2.ZERO if _cinema else Vector2(0.0, clampf(h, 292.0, 818.0))
	if _cinema:
		_sheet.add_child(_display)
		_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		_slot.add_child(_display)
	_sync_cinema()


func _set_cinema(on: bool) -> void:
	_cinema_want = on
	AppSettings.fight_theater = on
	AppSettings.save_settings()
	if on and _done:
		_play(0)
	_sync_cinema()


func _sync_cinema() -> void:
	if not is_instance_valid(_display) or _display.get_parent() == null or not is_inside_tree():
		return
	var on := _cinema_want and not _done
	Theater.lie_down(on and AppSettings.fight_theater)
	if on != _cinema:
		_cinema = on
		if on:
			_sheet = ColorRect.new()
			_sheet.color = Color.BLACK
			add_child(_sheet)
			_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_theater = Theater.new()
			_theater.action.connect(_theater_action)
			add_child(_theater)
		var old := _sheet
		_display.get_parent().remove_child(_display)
		if not on:
			Theater.spread(old, false)
			remove_child(old)
			old.queue_free()
			_sheet = null
			remove_child(_theater)
			_theater.queue_free()
			_theater = null
		show_top = not on
		get_node("Body").visible = not on
		UIManager.refresh_chrome()
		_mount()
		return
	var edge := Theater.spread(_sheet, true) if on else Rect2()
	_stage.set_theater(on, AppSettings.theater_score, edge.position)
	if on:
		var commands := [["prev", "", "Anterior"], ["toggle", "", I18n.t("Continuar") if _pause else I18n.t("Pausar")],
			["next", "", "Próximo"], ["speed", "", SPEED_LABELS[_speed]],
			["score", "", "Placar"], ["exit", "", "Painéis"]]
		if _display is FightView3D:
			commands.insert(4, ["angle", "", I18n.t(ANGLES[_angle])])
		_theater.set_buttons(commands)
		_theater.button("prev").disabled = _prev.disabled
		_theater.button("next").disabled = _next.disabled
		_theater.pin(_pause)
		if not _seen:
			_seen = true
		elif not _pause:
			_theater.rest()


func _theater_action(command: String) -> void:
	match command:
		"prev": _step(-1)
		"next": _step(1)
		"toggle":
			_toggle_play()
			_sync_cinema()
		"speed":
			_cycle_speed()
			_sync_cinema()
		"angle": _cycle_angle()
		"score":
			AppSettings.theater_score = not AppSettings.theater_score
			AppSettings.save_settings()
			_sync_cinema()
		"exit":
			_set_cinema(false)
			return
	if is_instance_valid(_theater):
		_theater.wake()


func _angle_text() -> String:
	return I18n.t("Câmera") + "   ·   " + I18n.t(ANGLES[_angle])


func _cycle_angle() -> void:
	if not _display is FightView3D:
		return
	_angle = (_angle + 1) % ANGLES.size()
	_display.archive_camera(_angle)
	_angle_button.text = _angle_text()
	if _cinema:
		_sync_cinema()


func _cycle_speed() -> void:
	_speed = (_speed + 1) % SPEEDS.size()
	_speed_button.text = SPEED_LABELS[_speed]
	_stage.time_scale = _rate()


func _controls() -> HBoxContainer:
	var controls := UIKit.hbox(UITokens.S1)
	_prev = UIKit.icon_button("back", _step.bind(-1), I18n.t("Lance anterior"))
	controls.add_child(_prev)
	_toggle = UIKit.button("", "InkButton", _toggle_play)
	UIKit.shrink_button(_toggle)
	controls.add_child(_toggle)
	_next = UIKit.icon_button("forward", _step.bind(1), I18n.t("Próximo lance"))
	controls.add_child(_next)
	var speed := UIKit.button(SPEED_LABELS[_speed], "GhostButton")
	speed.custom_minimum_size.x = 84
	speed.tooltip_text = I18n.t("Velocidade")
	_speed_button = speed
	speed.pressed.connect(_cycle_speed)
	controls.add_child(speed)
	controls.add_child(UIKit.icon_button("tela_cheia", _set_cinema.bind(true), I18n.t("Tela cheia")))
	return controls


func _connections(c: VBoxContainer, w: GameWorld, ev: FightEvent) -> void:
	var bar := UIKit.hbox(UITokens.S1)
	bar.add_child(UIKit.icon_button("home", TV.browse, TV.NAME))
	var event_btn := UIKit.button(I18n.t("Ver evento"), "GhostButton", TV.browse.bind({"event": ev.id}), "list")
	UIKit.shrink_button(event_btn)
	bar.add_child(event_btn)
	if not Social.timeline(w, "todas", _b.id).is_empty():
		bar.add_child(UIKit.icon_button("chat", func(): UIManager.push("combate",
			{"tab": "redes", "bout": _b.id}), I18n.t("Reações à luta")))
	for a: Dictionary in Combate.articles(w):
		if int(a.get("bout", -1)) == _b.id:
			bar.add_child(UIKit.icon_button("news", func(): UIManager.push("combate",
				{"art": a}), I18n.t("Matéria da luta")))
			break
	c.add_child(bar)
	var faces := UIKit.hbox(UITokens.S2)
	for fid: int in [_b.a, _b.b]:
		var f := w.fighter(fid)
		var row := UIKit.hbox(UITokens.S1)
		row.add_child(FightKit.cutout(w, f, 72, fid == _b.b))
		var name_l := UIKit.fit_font(UIKit.label(f.short_name(), "H3"), UITokens.F_CAPTION)
		name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_l)
		row.add_child(UIKit.icon_rect("forward", 18, UIColors.D_MUTED))
		var tile := UIKit.tap_row(row, TV.browse.bind({"athlete": fid}))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		faces.add_child(tile)
	c.add_child(faces)
	var a := w.fighter(_b.a)
	var b := w.fighter(_b.b)
	if Special.eligible(a) and Special.eligible(b) and a.division == b.division and Special.can_invite(GameManager.slot, TV.key(w)):
		c.add_child(UIKit.menu_row("trophy", "Revanche no Grand Prix", "Monte a chave com esta dupla",
			func(): UIManager.push("tv_specials", {"rematch": _b.id})))


func _stats() -> void:
	if _numbers.get_child_count() > 0:
		_numbers.visible = true
		return
	var totals: Array = _b.result.get("stats", [])
	if totals.size() != 2 or not (totals[0] is Dictionary and totals[1] is Dictionary):
		return
	var cards: Array = _b.result.get("rcards", [])
	if cards.size() == 3 and not cards[0].is_empty():
		_numbers.add_child(FightHud.cards_table(FightHud.judge_names(_b), cards, _b.rounds))
	_numbers.add_child(UIKit.section_header("A luta em números"))
	for line: Array in [["sig_land", "Significativos"], ["kd", "Knockdowns"], ["td", "Quedas"], ["sub_att", "Finalizações tentadas"]]:
		var a := int(totals[0].get(line[0], 0))
		var b := int(totals[1].get(line[0], 0))
		_numbers.add_child(UIKit.versus_row(line[1], str(a), str(b), a, b))
	_numbers.visible = true


func _queue_rows(w: GameWorld, c: VBoxContainer) -> void:
	var rows := []
	# A próxima atração fica visível sem rolar as lutas já assistidas.
	for step in _lineup.size():
		var i := (_cursor + 1 + step) % _lineup.size()
		var b := w.bout(_lineup[i])
		if not Reel.playable(w, b):
			continue
		var info := "%02d  ·  %s" % [i + 1, w.event(b.event_id).name]
		if i == _cursor:
			info = I18n.t("Agora")
		rows.append(TV.listing(w, b, TV.names(w, b), info, _jump.bind(i), "play" if i != _cursor else "sound"))
	c.add_child(UIKit.section_header("%s  ·  %d/%d" % [I18n.t("Em sequência"), _cursor + 1, _lineup.size()]))
	c.add_child(UIKit.menu_group(rows))


func _step(delta: int) -> void:
	var target := _index + delta
	if target >= 0 and target < _b.reel.size():
		_play(target)
	else:
		_jump(_cursor + delta)


## Mesma tela e velocidade de reprodução ao avançar. Voltar leva à seleção original.
func _jump(i: int) -> void:
	if i < 0 or i >= _lineup.size():
		return
	if i == _cursor:
		_play(0)
		return
	_cursor = i
	params.bout = _lineup[_cursor]
	_index = 0
	refresh()


func _related(w: GameWorld, ev: FightEvent, c: VBoxContainer) -> void:
	var rows := []
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b == _b or not Reel.playable(w, b):
			continue
		var info := Matchmaker.division_short(b.division)
		rows.append(TV.listing(w, b, TV.names(w, b), info, func(): UIManager.replace("replay", {"bout": b.id})))
		if rows.size() == 3:
			break
	if not rows.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Na mesma noite")))
		c.add_child(UIKit.menu_group(rows))


func _rate() -> float:
	return SPEEDS[_speed] * (CLIMAX_RATE if _climax else 1.0)


## Próximo recorte da sequência automática. Pula os fracos se a luta tiver um lance forte.
func _next_clip() -> int:
	var strong := false
	for clip: Array in _b.reel:
		strong = strong or Reel.climax(clip) >= WEAK
	for i in range(_index + 1, _b.reel.size()):
		if not strong or Reel.climax(_b.reel[i]) >= WEAK:
			return i
	return -1


func _update_controls() -> void:
	var action := I18n.t("Seguir") if _pause else I18n.t("Pausar")
	_toggle.text = (I18n.t("Rever") if _done else action).to_upper()
	_toggle.tooltip_text = _toggle.text
	_prev.disabled = _index == 0 and _cursor == 0
	_next.disabled = _index + 1 == _b.reel.size() and _cursor + 1 >= _lineup.size()
	_prev.tooltip_text = I18n.t("Lance anterior") if _index > 0 else I18n.t("Luta anterior")
	_next.tooltip_text = I18n.t("Próximo lance") if _index + 1 < _b.reel.size() else I18n.t("Próxima luta")
	_round_label.text = "R%d" % int(_b.reel[_index][0])


func _review() -> void:
	var viewer := Review.new()
	if not viewer.setup(Recording.unpack(_b.result.get("tape")), Recording.fighters(world(), _b), _seek_recording):
		viewer.free()
		UIManager.toast(I18n.t("Luta sem gravação"))
		return
	if not _done and not _pause:
		_toggle_play()
	UIManager.show_modal(viewer, true)


func _seek_recording(r: int, sequence: Array) -> void:
	for j in _b.reel.size():
		if int(_b.reel[j][0]) == r:
			_play(j, sequence)
			return


func _play(index: int, sequence: Array = []) -> void:
	_seeking = not sequence.is_empty()
	_index = index
	_clock_action = -1
	scroll().scroll_vertical = 0
	_gap = 0.0
	_countdown = 0.0
	_summary.visible = false
	_numbers.visible = false
	_done = false
	_pause = false
	_update_controls()
	var w := world()
	if not params.has("tv_world"):
		TV.remember(w, _b, index, _lineup)
	var pair := Recording.fighters(w, _b)
	var fa := pair[0]
	var fb := pair[1]
	UIKit.clear(_slot)
	if _cinema:
		UIKit.clear(_sheet)
		UIKit.clear(_theater.cue)
	_stage = FightStage2D.new()
	_stage.setup(w, fa, fb)
	_stage.set_weigh(_b.weigh)
	_stage.set_event(w, w.event(_b.event_id))
	_stage.bout_info["div"] = Matchmaker.division_name(_b.division)
	_crowd()
	_display = _stage
	if params.get("view", AppSettings.fight_view) == "octagon3d":
		var view := FightView3D.new()
		view.setup(_stage, _stage._org, _stage.logo)
		view.archive_camera(_angle)
		_display = view
	_stage.archive_clip = true
	_stage.intro = false
	_stage.walkout = false
	_climax = false
	_armed = false
	_stage.time_scale = _rate()
	_stage.set_scorebug({"a": fa.short_name().to_upper(), "b": fb.short_name().to_upper(),
		"ta": "", "tb": "", "title": I18n.t(_stage.bout_info.div).to_upper(), "rounds": _b.rounds})
	_mount()
	_pending = Reel.unpack(_b.reel[index]) if sequence.is_empty() else sequence
	# Lances muito antes do principal ficam de fora: o recorte começa perto da jogada.
	while sequence.is_empty() and _pending.size() > 2 and float(_pending.back().t) - float(_pending.front().t) > LEAD_S:
		_pending.pop_front()
	var first: Dictionary = _pending.front()
	_stage.bug.r = int(first.r)
	_stage.bug.clock = Fmt.clock(FightEngine.ROUND_S - float(first.t))
	_feed()
	set_process(true)


func _feed() -> void:
	_stage.add_beat(_pending.pop_front())
	# A câmera lenta espera o lance anterior terminar: só vale quando o último entra em cena.
	_armed = not _seeking and _pending.is_empty() and Reel.climax(_b.reel[_index]) >= CLIMAX_MIN


func _process(delta: float) -> void:
	if _pause or _done:
		return
	if _countdown > 0.0:
		var before := ceili(_countdown)
		_countdown = maxf(0.0, _countdown - delta)
		if _countdown <= 0.0:
			_jump(_cursor + 1)
		elif ceili(_countdown) != before:
			_score()
		return
	if not _stage._act.is_empty() and _stage._act_n != _clock_action:
		_clock_action = _stage._act_n
		var beat: Dictionary = _stage._act.get("b", {})
		if beat.has("r"):
			_stage.set_clock(int(beat.r), Fmt.clock(FightEngine.ROUND_S - float(beat.t)))
	if _armed and _pending.is_empty() and _stage._queue.is_empty() and not _stage._act.is_empty():
		_armed = false
		_climax = true
		_stage.time_scale = _rate()
	# Só um lance na frente. Uma fila maior faria a transmissão correr para alcançar o relógio.
	if not _pending.is_empty():
		if _stage._queue.is_empty():
			_feed()
		return
	if not _stage.idle():
		return
	if _climax:
		_climax = false
		_stage.time_scale = _rate()
	_gap += delta
	if _gap < GAP_S:
		return
	if _seeking:
		# O lance escolhido termina na recuperação, sem saltar ao próximo
		# destaque nem revelar o resultado final automaticamente.
		_seeking = false
		_toggle_play()
		return
	var next := _next_clip()
	if next >= 0:
		_play(next)
		return
	_motion(false)
	if _cursor + 1 < _lineup.size():
		_countdown = BREAK_S
	else:
		_done = true
		if not params.has("tv_world"):
			TV.finished(world(), _b)
		_update_controls()
		Sfx.crowd_stop(0.7)
		set_process(false)
	_score()


func _score() -> void:
	var result := _b.result
	var winner := world().fighter(int(result.get("winner_id", -1)))
	var text := String(result.get("method", ""))
	if winner != null:
		text = "%s  ·  %s" % [I18n.t("Vitória de %s") % winner.short_name(), text]
	elif text == "EMP":
		text = I18n.t("Empate")
	if _countdown > 0.0:
		text += "    ·    " + I18n.t("Próxima luta em %d s") % ceili(_countdown)
	_summary.text = text
	_summary.visible = true
	_stats()
	if _cinema and _countdown > 0.0:
		# Entre uma luta e outra a contagem fica por cima da imagem.
		UIKit.clear(_theater.cue)
		_theater.cue.add_child(UIKit.button(I18n.t("Próxima luta em %d s") % ceili(_countdown), "PrimaryButton", _jump.bind(_cursor + 1)))
	elif _done:
		_sync_cinema()


func _toggle_play() -> void:
	if _done:
		if _lineup.size() > 1:
			_jump(0)
		else:
			_play(0)
		return
	_pause = not _pause
	if _pause:
		Sfx.crowd_stop(0.25)
	else:
		_crowd()
	set_process(not _pause)
	_motion(not _pause and _countdown <= 0.0)
	_update_controls()


static func _studio() -> GDScript:
	if _studio_runtime == null:
		_studio_runtime = load("res://scripts/ui/studio/studio_ui.gd")
	return _studio_runtime
