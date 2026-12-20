extends CanvasLayer
## A história é opcional. A ficha convida sem interromper o expediente.
## A simulação só para quando o jogador entra na história.
const Arc := preload("res://scripts/story/story_arc.gd")
const Stage := preload("res://scripts/story/meeting_stage.gd")
const UI := preload("res://scripts/ui/office_theme.gd")
var game: Node
var arc := Arc.new()
var stage: Stage
var active := false
var replay := false
var deciding := false
var auto_play := true
var ticket := HBoxContainer.new()
var _invite := Button.new()
var _archive := Button.new()
var _panel := Control.new()
var _lines: Array
var _cast: Dictionary
var _index := 0
var _page := 0
var _auto: Button
var _skip: Button
var _next: Button
var _exit: Button
var _speaker: Label
var _text: Label
var _status: Label
var _count: Label
var _progress: ProgressBar
var _dialogue: VBoxContainer
var _buttons: HBoxContainer
var _hidden: Array[CanvasLayer] = []
var _mouse := false
var _muted := false
var _was_ready := false


func bind(host: Node) -> void:
	game = host
	arc.setup(host.sim)
	Campanha.register("historia", arc)
	_muted = bool(Campanha.settings.get("story_hidden", false))
	layer = 17
	add_child(ticket)
	ticket.theme = UI.create()
	ticket.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ticket.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ticket.offset_top = 23
	ticket.offset_bottom = 75
	ticket.hide()
	_button(ticket, _invite, "", _play_next)
	UI.primary(_invite)
	_invite.icon = UI.icon(UI.Icon.CINEMA)
	_invite.add_theme_constant_override("icon_max_width", 27)
	_invite.add_theme_color_override("icon_normal_color", UI.INK)
	_invite.add_theme_color_override("icon_hover_color", UI.INK)
	_button(ticket, _archive, "História   H", open_archive)
	_archive.tooltip_text = "Rever capítulos e ajustar os avisos da história"
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.theme = UI.create()
	_panel.hide()


func _exit_tree() -> void:
	Campanha.unregister("historia")


func blocks_click(p: Vector2) -> bool:
	return active or (ticket.visible and ticket.get_global_rect().has_point(p))


func _can_open() -> bool:
	var sim := arc.sim
	return not arc.book.is_empty() and not sim.day_over and not sim.response.serving() and not sim.boss.get("detained", false) and sim.pending_event.is_empty() and sim.boss.task.is_empty() and not sim.boss.moving \
		and not game.lift.blocks_world() and not game.lift.is_offsite() and not game.scene_cut.busy \
		and not game.hud.modal_open() and not game.hud._team.visible and not game.hud._panel.visible \
		and not game.structure_panel.is_open() and not game.hud._destinations.get_popup().visible \
		and game._menu == null and game._editor == null and game._desk_overlay == null and game._chat_overlay == null \
		and (game.home_screen == null or not game.home_screen.visible) and game.boss_w.ready_body()


func step(dt: float, blocked: bool) -> bool:
	if not active:
		var visible_now := not blocked and _can_open()
		ticket.visible = visible_now
		if visible_now:
			var ready := not _muted and arc.available()
			if ready and not _was_ready:
				_invite.text = "Assistir  ·  %s   %d/%d" % [arc.book.title, arc.history.size() + 1, arc.book.chapters.size()]
			_was_ready = ready
			_invite.visible = ready
		return false
	if stage:
		stage.animate(minf(dt, 0.25))
		_progress.value = stage.time / stage.duration
		if auto_play and not deciding and stage.time >= stage.duration:
			advance()
	return true


func _button(parent: Control, button: Button, title: String, cb: Callable) -> Button:
	parent.add_child(button)
	button.text = title
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(cb)
	return button


func _label(parent: Control, title: String, size: int, color: Color, font: Font = UI.FACE) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.text = title
	parent.add_child(l)
	return l


func _gap(parent: Control) -> void:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(gap)


func _enter() -> void:
	if not active:
		_mouse = game.rig.is_mouse_look_active()
		game.rig.set_world_input_blocked(true)
		for node: Node in game.get_children():
			if node != self and node is CanvasLayer and node.visible:
				_hidden.append(node)
				node.hide()
		active = true
		ticket.hide()
	_clear_panel()
	_panel.show()


func _clear_panel() -> void:
	for node: Node in _panel.get_children():
		_panel.remove_child(node)
		node.queue_free()


func close() -> void:
	if not active:
		return
	if stage:
		stage.restore()
		stage.queue_free()
		stage = null
	active = false
	deciding = false
	_panel.hide()
	_clear_panel()
	for node in _hidden:
		if is_instance_valid(node):
			node.show()
	_hidden.clear()
	game.rig.set_world_input_blocked(false)
	if _mouse:
		game.rig._capture_mouse()
	_was_ready = false


func open_archive() -> void:
	if active or not _can_open():
		return
	_enter()
	var shade := ColorRect.new()
	shade.color = Color("04181dc5")
	_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paper := PanelContainer.new()
	center.add_child(paper)
	paper.custom_minimum_size.x = 790
	paper.add_theme_stylebox_override("panel", UI.housing(32, 30))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	paper.add_child(col)
	_label(col, arc.sim.company.nome.to_upper() + "    /    HISTÓRIA", 18, UI.MINT, UI.NUMBERS)
	_label(col, arc.book.title, 52, UI.PAPER, UI.TITLE)
	for i in arc.book.chapters.size():
		var chapter: Dictionary = arc.book.chapters[i]
		var row := HBoxContainer.new()
		col.add_child(row)
		_label(row, "%02d" % (i + 1), 22, UI.GOLD, UI.NUMBERS)
		_label(row, "  " + str(chapter.title), 25, UI.PAPER)
		_gap(row)
		if i < arc.history.size():
			_button(row, Button.new(), "Rever  ·  Dia %d" % arc.history[i].day, play.bind(i))
		elif i == arc.history.size() and arc.available():
			UI.primary(_button(row, Button.new(), "Assistir", play.bind(i)))
		else:
			var due: int = maxi(arc.sim.day, arc.next_day()) + i - arc.history.size()
			_label(row, "A partir do dia %d" % due, 18, UI.SOFT)
	if not arc.history.is_empty():
		var entry: Dictionary = arc.history.back()
		var choice: Dictionary = arc.book.chapters[arc.history.size() - 1].choices[entry.pick]
		var note := _label(col, "Última decisão    ·    " + str(choice.memory), 19, UI.MINT)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if arc.history.size() < arc.book.chapters.size():
		var hint: String = arc.book.chapters[arc.history.size()].get("hint", "")
		if hint != "":
			var clue := _label(col, hint, 18, UI.GOLD)
			clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(col, "Uma decisão por dia. As reprises preservam suas escolhas.", 18, UI.SOFT)
	var bar := HBoxContainer.new()
	col.add_child(bar)
	var toggle := CheckButton.new()
	toggle.text = "Avisar ao liberar um capítulo"
	toggle.button_pressed = not _muted
	toggle.toggled.connect(func(on: bool) -> void:
		_muted = not on
		Campanha.set_setting("story_hidden", _muted))
	bar.add_child(toggle)
	_gap(bar)
	_button(bar, Button.new(), "Voltar ao trabalho   Esc", close)


func _play_next() -> void:
	play(arc.history.size())


func play(index: int) -> void:
	if stage or not _can_open() or index < 0 or index > arc.history.size():
		return
	replay = index < arc.history.size()
	if not replay and not arc.available():
		return
	_cast = arc.scene_cast(index)
	if _cast.is_empty():
		close()
		arc.sim._feed("A reunião precisa de duas pessoas na equipe.", "historia")
		return
	_enter()
	_index = index
	_page = 0
	_lines = arc.script_for(index, _cast)
	stage = Stage.new()
	game.add_child(stage)
	var chapter: Dictionary = arc.book.chapters[index]
	stage.setup(game.builder, game.rig, game.workers, game.boss_w, _cast, chapter.stamp, chapter.get("map_label", ""))
	_build_screen()
	_show_line()


func _build_screen() -> void:
	var header := PanelContainer.new()
	_panel.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.add_theme_stylebox_override("panel", UI.box(UI.WELL, 0, Color.TRANSPARENT, 54, 22))
	var row := HBoxContainer.new()
	header.add_child(row)
	_label(row, ("REPRISE" if replay else "CAPÍTULO") + "   %02d / %02d     " % [_index + 1, arc.book.chapters.size()], 20, UI.GOLD, UI.NUMBERS)
	_label(row, arc.book.title.to_upper(), 29, UI.PAPER, UI.TITLE)
	_label(row, "   /   " + str(arc.book.chapters[_index].title), 22, UI.SOFT)
	_gap(row)
	_auto = _button(row, Button.new(), "Automático" if auto_play else "Manual", _toggle_auto)
	_skip = _button(row, Button.new(), "Pular diálogo", skip)
	_exit = _button(row, Button.new(), "Sair   Esc" if replay else "Adiar   Esc", close)
	var lower := PanelContainer.new()
	_panel.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lower.custom_minimum_size.y = 238
	lower.add_theme_stylebox_override("panel", UI.box(UI.WELL, 0, Color.TRANSPARENT, 86, 28))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	lower.add_child(col)
	var tag := HBoxContainer.new()
	col.add_child(tag)
	_speaker = _label(tag, "", 32, UI.GOLD, UI.TITLE)
	_status = _label(tag, "", 20, UI.SOFT)
	_gap(tag)
	_count = _label(tag, "", 19, UI.MINT, UI.NUMBERS)
	_dialogue = VBoxContainer.new()
	col.add_child(_dialogue)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 90)
	_dialogue.add_child(content)
	_text = _label(content, "", 34, UI.PAPER)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.y = 87
	_next = _button(content, Button.new(), "Avançar    ›", advance)
	_next.custom_minimum_size = Vector2(193, 62)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.add_theme_font_size_override("font_size", 23)
	UI.primary(_next)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 4
	_progress.max_value = 1.0
	_progress.step = 0.001
	_progress.show_percentage = false
	_dialogue.add_child(_progress)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 18)
	col.add_child(_buttons)
	_buttons.hide()


func _toggle_auto() -> void:
	auto_play = not auto_play
	_auto.text = "Automático" if auto_play else "Manual"


func _show_line() -> void:
	var line: Array = _lines[_page]
	var actor: Dictionary = _cast[line[0]]
	deciding = false
	_dialogue.show()
	_buttons.hide()
	_speaker.text = str(actor.name).to_upper()
	_status.text = "    /    " + str(actor.job)
	_text.text = line[3]
	var concluded := _index < arc.history.size()
	_skip.visible = not concluded
	_count.text = "%02d  /  %02d" % [_page + 1, _lines.size()]
	_next.text = "Avançar    ›"
	if _page == _lines.size() - 1:
		_next.text = "Voltar ao trabalho" if concluded else "Decidir    ›"
	if concluded:
		_exit.text = "Sair   Esc"
		if not replay:
			_status.text += "    ·    Decisão registrada"
		if _page == _lines.size() - 1:
			_status.text += "    ·    Fim da história" if _index == arc.book.chapters.size() - 1 else "    ·    Capítulo concluído"
	stage.frame(line, clampf(1.2 + str(line[3]).length() / 19.0, 3.1, 7.8))


func advance() -> void:
	if not stage or deciding:
		return
	_page += 1
	if _page < _lines.size():
		_show_line()
	elif replay or _index < arc.history.size():
		close()
	else:
		_decision()


func skip() -> void:
	if stage and not deciding and _index == arc.history.size():
		_page = _lines.size()
		_decision()


func _decision() -> void:
	deciding = true
	_dialogue.hide()
	_skip.hide()
	_speaker.text = "SUA DECISÃO"
	_status.text = "    /    " + str(arc.book.chapters[_index].title)
	_count.text = "1   /   2"
	stage.frame(["boss", "weigh", "pair", ""], 3.0)
	_buttons.show()
	for i in 2:
		var choice: Dictionary = arc.book.chapters[_index].choices[i]
		var can := arc.can_choose(_index, i)
		var b := _button(_buttons, Button.new(), "%d    %s\n%s" % [i+1, choice.label, choice.hint if can else "Saldo insuficiente"], choose.bind(i))
		b.custom_minimum_size.y = 105
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 24)
		b.disabled = not can


func choose(i: int) -> void:
	if not stage or not deciding or not arc.choose(_index, i, _cast):
		return
	_lines.append_array(arc.resolution(_index, i))
	_show_line()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not active:
		if event.keycode == KEY_H and ticket.visible:
			open_archive()
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_ESCAPE:
			close()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if not stage or deciding:
				return
			advance()
		KEY_1, KEY_2:
			choose(event.keycode - KEY_1)
		_:
			return
	get_viewport().set_input_as_handled()
