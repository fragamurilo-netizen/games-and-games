extends CanvasLayer
## Bloco de ideias da direção. Congela o turno até o jogador confirmar
## o alcance, a duração e o custo da sua escolha.
const UI := preload("res://scripts/ui/office_theme.gd")
const DISPLAY := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const RUST := Color("a13c26")
const LINE := Color("c9c0a7")
var game: Node
var sim: OfficeSim
var ticket := Button.new()
var panel := ColorRect.new()
var _sheet: Control
var _list: Array[Button] = []
var _title: Label
var _description: Label
var _target: OptionButton
var _line: LineEdit
var _choices: Array[Button] = []
var _method: Label
var _labels: Array[Label] = []
var _effects: Array[Label] = []
var _scope: Label
var _terms: Label
var _warning: Label
var _feedback: Label
var _go: Button
var _index := 0
var _choice := 0
var _prior_speed := 1
var _active := false
var _countdown := -1


func bind(host: Node) -> void:
	game = host
	sim = game.sim
	layer = 19
	game.hud.improv = self
	game.hud._root.add_child(ticket)
	ticket.name = "Improvisar"
	ticket.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	ticket.offset_left = -592
	ticket.offset_right = -400
	ticket.offset_top = 21
	ticket.offset_bottom = 80
	ticket.focus_mode = Control.FOCUS_NONE
	ticket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ticket.accessibility_name = "Improvisar"
	ticket.tooltip_text = "Improvisar no escritório   ·   I"
	for state: String in ["normal", "pressed", "hover", "focus"]:
		ticket.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	ticket.mouse_entered.connect(ticket.queue_redraw)
	ticket.mouse_exited.connect(ticket.queue_redraw)
	ticket.draw.connect(_draw_ticket)
	ticket.pressed.connect(_toggle)
	ticket.hide()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.theme = UI.create()
	panel.color = Color("03171bc7")
	panel.mouse_force_pass_scroll_events = false
	panel.hide()


func _draw_ticket() -> void:
	var active := _countdown >= 0
	var ink := UI.INK
	var bg := UI.MINT if active else UI.PAPER if ticket.is_hovered() else UI.GOLD
	var shape := PackedVector2Array([Vector2(5, 0), Vector2(192, 0), Vector2(187, 57), Vector2(0, 57)])
	ticket.draw_set_transform(Vector2(0, 4))
	ticket.draw_colored_polygon(shape, Color("021517bf"))
	ticket.draw_set_transform(Vector2.ZERO)
	ticket.draw_colored_polygon(shape, bg)
	# Megafone com o cabo recortado e ondas saindo da boca.
	ticket.draw_colored_polygon(PackedVector2Array([Vector2(16, 21), Vector2(29, 21), Vector2(42, 13), Vector2(42, 39), Vector2(29, 31), Vector2(16, 31)]), ink)
	ticket.draw_line(Vector2(22, 30), Vector2(26, 42), ink, 6)
	for i in 2:
		ticket.draw_arc(Vector2(39, 26), 9 + i*5, -0.71, 0.71, 14, ink, 2.3, true)
	ticket.draw_string(UI.TITLE, Vector2(59, 36), "IMPROVISO" if not active else "%d MIN" % _countdown, HORIZONTAL_ALIGNMENT_CENTER, 93, 22, ink)
	ticket.draw_rect(Rect2(156, 15, 22, 26), ink)
	ticket.draw_string(UI.NUMBERS, Vector2(156, 35), "I", HORIZONTAL_ALIGNMENT_CENTER, 22, 19, bg)


func _can_use() -> bool:
	return game._menu == null and game._editor == null and game._desk_overlay == null and game._chat_overlay == null \
		and game.hud.visible and not game.hud.modal_open() and not game.hud._destinations.get_popup().visible \
		and not game.story.active and not game.lift.blocks_world() and not game.lift.is_offsite() and not game.scene_cut.busy \
		and (game.home_screen == null or not game.home_screen.visible) and not sim.day_over and sim.pending_event.is_empty() and not sim.response.serving() and sim.visit.guest.is_empty() and sim.boss.task.get("acao") != "confrontation"


func step() -> void:
	ticket.visible = not panel.visible and _can_use()
	var action: Dictionary = sim.improv.active
	var minutes := maxi(0, ceili(float(action.end) - sim.abs_min)) if not action.is_empty() else -1
	if minutes != _countdown:
		_countdown = minutes
		ticket.tooltip_text = "Improvisar no escritório   ·   I" if minutes < 0 else str(action.name) + "   /   I para enquadrar"
		ticket.queue_redraw()
	if not _active and minutes >= 0 and ticket.visible:
		_frame_action()
	if _active and minutes < 0 and not sim.improv.last.is_empty():
		var last: Dictionary = sim.improv.last
		ticket.tooltip_text = "%s   /   %s" % [last.name, last.summary]
	_active = minutes >= 0


func _toggle() -> void:
	if panel.visible:
		_close(false)
		return
	if not _can_use():
		return
	if not sim.improv.active.is_empty():
		_frame_action()
		return
	if sim.boss.task.get("acao") == "improv":
		game.rig.frame_group(sim.boss.pos)
		game.rig.follow = game.boss_w
		return
	if _sheet == null:
		_build()
	_prior_speed = game.hud.speed_i
	game.hud.set_speed(0)
	game.rig.set_world_input_blocked(true)
	game.story.ticket.hide()
	panel.show()
	ticket.hide()
	_target.clear()
	for person: Employee in sim.improv.targets():
		_target.add_item(person.nome + "    /    " + person.cargo)
		var i := _target.item_count - 1
		_target.set_item_metadata(i, person.id)
		if person.id == game.selected:
			_target.select(i)
	var last: Dictionary = sim.improv.last
	_feedback.text = "Escolha uma ideia e o jeito de colocá-la em prática." if last.is_empty() else str(last.summary)
	_show(_index)
	_sheet.pivot_offset = _sheet.size * 0.5
	_sheet.create_tween().tween_property(_sheet, "scale", Vector2.ONE, 0.16).from(Vector2(0.94, 0.94)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close(started: bool) -> void:
	panel.hide()
	game.hud.set_speed(1 if started else _prior_speed)
	game.rig.set_world_input_blocked(false)
	if started:
		game._select("")
		game.structure_panel.set_open(false)
		if game.hud._team.visible:
			game.hud._close_team()
		game.rig.frame_group(sim.boss.pos)
		game.rig.follow = game.boss_w
	step()


func _frame_action() -> void:
	var center: Vector3 = sim.boss.pos
	var n := 1
	var reach := 0.0
	for id: String in sim.improv.active.get("people", []):
		var person: Employee = sim.by_id.get(id)
		if person and person.pos.distance_to(sim.boss.pos) < 6.0:
			center += person.pos
			n += 1
			reach = maxf(reach, person.pos.distance_to(sim.boss.pos))
	game.rig.frame_group(center / n, reach * 0.74)


func _input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	if panel.visible and e.keycode == KEY_ESCAPE:
		_close(false)
	elif get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	elif e.keycode == KEY_I and (panel.visible or ticket.is_visible_in_tree()):
		_toggle()
	elif panel.visible and e.keycode in [KEY_1, KEY_2]:
		_pick(e.keycode - KEY_1)
	elif panel.visible and e.keycode in [KEY_UP, KEY_DOWN] and not _target.has_focus():
		_show(posmod(_index + (1 if e.keycode == KEY_DOWN else -1), _list.size()))
	else:
		return
	get_viewport().set_input_as_handled()


func _label(parent: Control, text: String, rect: Rect2, px: int, color: Color, font: Font = UI.FACE) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(rect: Rect2, text: String, cb: Callable, size := 26) -> Button:
	var b := Button.new()
	_sheet.add_child(b)
	b.position = rect.position
	b.size = rect.size
	b.text = text
	b.pressed.connect(cb)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UI.TITLE)
	b.add_theme_font_size_override("font_size", size)
	return b


func _build() -> void:
	_sheet = Control.new()
	_target = OptionButton.new()
	_line = LineEdit.new()
	panel.add_child(_sheet)
	_sheet.set_anchors_preset(Control.PRESET_CENTER)
	_sheet.size = Vector2(1440, 904)
	_sheet.position = (panel.size - _sheet.size) * 0.5
	_sheet.draw.connect(_draw_pad)
	_label(_sheet, "IMPROVISO", Rect2(44, 12, 428, 110), 78, UI.GOLD, DISPLAY)
	_label(_sheet, "ESCOLHA O QUE FAZER", Rect2(47, 107, 397, 43), 20, UI.MINT, UI.NUMBERS)
	var spacing := mini(60, floori(604.0 / sim.improv.actions.size()))
	for i in sim.improv.actions.size():
		var a: Dictionary = sim.improv.actions[i]
		var b := _button(Rect2(32, 164+i*spacing, 422, spacing-4), "  %02d     %s" % [i+1, a.name], _show.bind(i), 22 if str(a.name).length() > 25 else 25)
		b.name = "Idea_" + a.id
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_list.append(b)
	_feedback = _label(_sheet, "", Rect2(47, 779, 392, 108), 20, UI.SOFT)
	_feedback.clip_text = true
	_feedback.max_lines_visible = 4
	_label(_sheet, "DIRETORIA   /   CIRCULAR INTERNA", Rect2(568, 41, 580, 48), 21, RUST, UI.NUMBERS)
	_button(Rect2(1207, 37, 168, 50), "Voltar   Esc", _close.bind(false), 23)
	_title = _label(_sheet, "", Rect2(568, 100, 808, 86), 56, UI.INK, UI.TITLE)
	_description = _label(_sheet, "", Rect2(568, 186, 804, 89), 24, UI.INK)
	_sheet.add_child(_target)
	_target.position = Vector2(568, 285)
	_target.size = Vector2(804, 57)
	_target.fit_to_longest_item = false
	_target.accessibility_name = "Escolher alguém da equipe"
	_target.item_selected.connect(func(_i: int) -> void: _refresh())
	_sheet.add_child(_line)
	_line.position = _target.position
	_line.size = _target.size
	_line.max_length = 88
	_line.placeholder_text = "Escreva seu anúncio (opcional)"
	_line.add_theme_stylebox_override("focus", UI.box(UI.INK, 1, UI.GOLD, 9, 4))
	_line.text_submitted.connect(func(_text: String) -> void: _line.release_focus())
	_method = _label(_sheet, "COMO VOCÊ VAI FAZER?", Rect2(568, 351, 805, 50), 20, RUST, UI.NUMBERS)
	for i in 2:
		var b := _button(Rect2(568, 411 + 112*i, 804, 102), "", _pick.bind(i))
		_choices.append(b)
		_labels.append(_label(b, "", Rect2(21, 5, 756, 40), 27, UI.INK, UI.TITLE))
		_effects.append(_label(b, "", Rect2(21, 42, 756, 54), 20, UI.INK))
	_scope = _label(_sheet, "", Rect2(568, 647, 804, 48), 22, UI.INK)
	_terms = _label(_sheet, "", Rect2(568, 696, 804, 66), 26, UI.INK, UI.NUMBERS)
	_warning = _label(_sheet, "", Rect2(568, 781, 466, 80), 21, RUST)
	_go = _button(Rect2(1050, 784, 322, 73), "Começar   /   1×", _start, 31)
	UI.primary(_go)
	_go.add_theme_color_override("font_disabled_color", Color("6b675d"))
	_go.add_theme_stylebox_override("disabled", UI.box(Color("d4cdb8"), 2))


func _draw_pad() -> void:
	var c := _sheet
	c.draw_rect(Rect2(7, 10, 1440, 904), Color("03181a96"))
	c.draw_rect(Rect2(0, 0, 1440, 904), UI.INK)
	c.draw_rect(Rect2(489, 0, 951, 904), Color("cb9138"))
	c.draw_rect(Rect2(489, 0, 943, 896), UI.PAPER)
	for i in 18:
		c.draw_circle(Vector2(515, 27 + 49 * i), 8, UI.INK, true, -1, true)
		c.draw_line(Vector2(468, 26 + 49*i), Vector2(515, 26 + 49*i), Color("8f9996"), 6)
	c.draw_dashed_line(Vector2(539, 0), Vector2(539, 896), LINE, 1, 7)
	c.draw_line(Vector2(568, 102), Vector2(1372, 102), UI.INK, 2)
	c.draw_dashed_line(Vector2(568, 696), Vector2(1372, 696), LINE, 2, 6)
	c.draw_line(Vector2(568, 766), Vector2(1372, 766), UI.INK, 2)


func _show(index: int) -> void:
	_index = index
	var action: Dictionary = sim.improv.actions[index]
	for i in _list.size():
		var b := _list[i]
		b.add_theme_stylebox_override("normal", UI.box(UI.GOLD if i == index else Color("17383e"), 1, Color.TRANSPARENT, 8, 2))
		b.add_theme_color_override("font_color", UI.INK if i == index else UI.PAPER)
	_title.text = action.name
	_description.text = action.description
	_target.visible = action.target
	_line.visible = action.id == "announcement"
	for i in 2:
		_labels[i].text = "%s     %s" % [i+1, action.choices[i].name]
		_effects[i].text = action.choices[i].description
		_choices[i].accessibility_name = action.choices[i].name
	var y := 411 if _line.visible or _target.visible else 370
	for i in 2:
		_choices[i].position.y = y + i*112
	_method.position.y = y - 60
	_pick(0)


func _pick(index: int) -> void:
	_choice = index
	for i in 2:
		var b := _choices[i]
		for state: String in ["normal", "hover", "pressed"]:
			var style := UI.box(UI.INK if i == index else Color("ded6c1"), 1)
			style.set_border_width_all(3 if state == "hover" else 0)
			style.border_width_left = 8
			style.border_color = UI.VERMILION if state == "hover" else UI.GOLD if i == index else LINE
			b.add_theme_stylebox_override(state, style)
		_labels[i].add_theme_color_override("font_color", UI.GOLD if i == index else UI.INK)
		_effects[i].add_theme_color_override("font_color", UI.PAPER if i == index else UI.INK)
	_refresh()


func _target_id() -> String:
	return str(_target.get_item_metadata(_target.selected)) if _target.visible and _target.selected >= 0 else ""


func _refresh() -> void:
	var proposal: Dictionary = sim.improv.preview(sim.improv.actions[_index].id, _target_id(), _choice)
	var scope: PackedStringArray = []
	for id: String in proposal.people:
		if sim.by_id.has(id):
			scope.append(sim.by_id[id].apelido)
	_scope.text = "Equipe    /    " + (", ".join(scope.slice(0, 4)) + ("  + %d" % (scope.size()-4) if scope.size() > 4 else "") if not scope.is_empty() else "Ninguém por perto")
	_scope.tooltip_text = ", ".join(scope)
	_scope.mouse_filter = Control.MOUSE_FILTER_STOP
	_terms.text = "%d min      /      %s" % [proposal.duration, "R$ " + OfficeSim._money(proposal.cost) if proposal.cost > 0 else "Sem custo"]
	_warning.text = proposal.reason if proposal.reason != "" else "Risco de irritar a equipe   /   " + str(proposal.risk)
	_go.disabled = proposal.reason != ""


func _start() -> void:
	var action: Dictionary = sim.improv.actions[_index]
	var reason: String = sim.improv.start(action.id, _target_id(), _choice, _line.text if _line.visible else "")
	if not reason.is_empty():
		_warning.text = reason
		return
	_line.clear()
	_close(true)
