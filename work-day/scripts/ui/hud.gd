class_name Hud
extends CanvasLayer
## Interface do expediente com relógio de ponto, identificação da empresa,
## projetos, notícias do escritório, ficha de quem está selecionado com as ações do chefe,
## lista da equipe, janela de evento e relatório do fim do dia.

signal speed_changed(i: int)
signal select_request(id: String)
signal action_request(id: String, action: String)
signal follow_request(id: String)
signal edit_request(id: String)
signal boss_desk_request
signal desk_request(desk: String)
signal chat_request(id: String)
signal project_request(id: String)
signal next_day_request
signal event_choice(index: int)

const UI := preload("res://scripts/ui/office_theme.gd")
const Incidents := preload("res://scripts/ui/incident_panel.gd")
const GROUPS := {"conversa": "Conversar", "elogio": "Elogiar", "cobranca": "Cobrar", "duro": "Pegar pesado",
	"pessoal": "Pessoal", "dinheiro": "Dinheiro e cargo", "demissao": "Demitir"}
const GROUP_ORDER := ["conversa", "elogio", "cobranca", "duro", "pessoal", "dinheiro", "demissao"]
const KIND_COL := {"bom": Color(0.55, 0.9, 0.6), "ruim": Color(1.0, 0.5, 0.45), "romance": Color(1.0, 0.6, 0.85),
	"segredo": Color(0.85, 0.7, 1.0), "historia": Color(0.6, 0.85, 1.0), "evento": Color(1.0, 0.85, 0.45), "info": Color(0.85, 0.87, 0.9)}

var sim: OfficeSim
var improv: CanvasLayer
var breaks: CanvasLayer
var agenda: CanvasLayer
var play: Control
var coach: Control
var selected_id := ""
var speed_i := 1
var _resume_speed := 1

var _action := Label.new()
var _action_hint := ""
var _top: Label
var _money: Label
var _style: Label
var _coffee_btn: Button
var _destinations: MenuButton
var _use_fixture: Button
var _leave_fixture: Button
var _speed_btns: Array = []
var _projects: VBoxContainer
var _feed: VBoxContainer
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _team: PanelContainer
var _team_box: VBoxContainer
var _modal: PanelContainer
var _modal_box: VBoxContainer
var _refresh_t := 0.0
var _panel_sig := ""
var _root := Control.new()
var _header := PanelContainer.new()
var _dial := Control.new()
var _badge := PanelContainer.new()
var _status := Label.new()
var _last_second := -1
var _controls := HBoxContainer.new()
var _manage := Button.new()
var _team_btn: Button
var _clock: Label
var _day := Label.new()
var _projects_panel: PanelContainer
var board := Button.new()
var _news_panel: PanelContainer
var _projects_count := Label.new()
var _project_name := Label.new()
var _project_meter := ProgressBar.new()
var _headline := Label.new()
var _news_time := Label.new()
var _project_rows: Array[Dictionary] = []
var _feed_dirty := true
var _action_group := "conversa"
var _profile_tabs := TabBar.new()
var _profile_title := Label.new()
var _profile_job := Label.new()
var _profile_salary := Label.new()
var _profile_strip := Control.new()
var _photos := preload("res://scripts/ui/staff_photo.gd").new()
var _portrait: TextureRect
var _profile_scroll: ScrollContainer
var _search := LineEdit.new()
var _sort := OptionButton.new()
var _team_count := Label.new()
var _team_sig := ""
var _shade := ColorRect.new()
var _choices: Array[Button] = []
var _modal_scroll: ScrollContainer
var _bold := UI.TITLE
var _last_money := INF


func _ready() -> void:
	layer = 5
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UI.create()
	_top_bar()
	_activity()
	_people()
	_prompts()


func _button(parent: Control, caption: String, callback: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = tip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _title(parent: Control, l: Label, size_px: int, color := UI.TEXT) -> void:
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func _metric(row: HBoxContainer, caption: String) -> Label:
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1, 38)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.color = UI.LINE
	row.add_child(divider)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	col.add_child(_label(caption, 14, UI.SOFT, false))
	var value := Label.new()
	_title(col, value, 19)
	return value


## Relógio de ponto. O ponteiro mais fino acompanha os segundos da simulação.
func _draw_clock() -> void:
	var c := _dial.size * 0.5
	var hours := sim.hour if sim != null else 0.0
	_dial.draw_circle(c, 57, UI.WELL, true, -1, true)
	_dial.draw_circle(c, 54, UI.GOLD, true, -1, true)
	_dial.draw_circle(c, 51, UI.INK, true, -1, true)
	_dial.draw_circle(c, 47, UI.PAPER, true, -1, true)
	for i in 60:
		var axis := Vector2.UP.rotated(i * TAU / 60.0)
		var heavy := i % 5 == 0
		_dial.draw_line(c + axis * (36 if heavy else 41), c + axis * 44, UI.INK, 3 if heavy else 1, true)
	for i in 4:
		var p := c + Vector2.UP.rotated(i * TAU / 4.0) * 26
		_dial.draw_string(UI.TITLE, p + Vector2(-10, 6), ["12", "3", "6", "9"][i], HORIZONTAL_ALIGNMENT_CENTER, 20, 16, UI.INK)
	for hand: Array in [[hours / 12, 23, 5, UI.INK], [hours, 36, 3, UI.INK], [hours * 60, 40, 2, UI.VERMILION]]:
		var axis := Vector2.UP.rotated(float(hand[0]) * TAU)
		_dial.draw_line(c - axis * 7, c + axis * float(hand[1]), hand[3], hand[2], true)
	_dial.draw_circle(c, 4, UI.VERMILION, true, -1, true)
	_dial.draw_circle(c, 2, UI.INK, true, -1, true)


## O primeiro aro fica livre. O console encaixa por baixo dele e termina em chanfro.
func _draw_console() -> void:
	var w := _header.size.x
	var h := _header.size.y
	var points := PackedVector2Array([Vector2(59, 2), Vector2(w - 21, 2), Vector2(w, 23),
		Vector2(w, h - 2), Vector2(59, h - 2)])
	_header.draw_set_transform(Vector2(1, 4))
	_header.draw_colored_polygon(points, Color("061316b0"))
	_header.draw_set_transform(Vector2.ZERO)
	_header.draw_colored_polygon(points, UI.INK)
	_header.draw_line(Vector2(86, 3), Vector2(w - 21, 3), UI.GOLD, 3)
	_header.draw_line(Vector2(w - 21, 3), Vector2(w - 1, 23), UI.VERMILION, 3, true)
	_header.draw_line(Vector2(126, h - 56), Vector2(w - 12, h - 56), UI.LINE, 1)


func _top_bar() -> void:
	_root.add_child(_header)
	_header.position = Vector2(20, 18)
	_header.add_theme_stylebox_override("panel", UI.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 12, 5))
	_header.draw.connect(_draw_console)
	var machine := HBoxContainer.new()
	machine.add_theme_constant_override("separation", 9)
	_header.add_child(machine)
	_dial.custom_minimum_size = Vector2(116, 116)
	_dial.tooltip_text = "Use 4 para acelerar. Escolha Ir para casa no relatório de fim de expediente."
	_dial.draw.connect(_draw_clock)
	machine.add_child(_dial)
	var time := VBoxContainer.new()
	time.add_theme_constant_override("separation", 4)
	time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	machine.add_child(time)
	var display := HBoxContainer.new()
	display.add_theme_constant_override("separation", 14)
	time.add_child(display)
	_clock = Label.new()
	_clock.add_theme_font_override("font", UI.NUMBERS)
	_clock.add_theme_font_size_override("font_size", 38)
	_clock.add_theme_color_override("font_color", UI.PAPER)
	_clock.add_theme_stylebox_override("normal", UI.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 3, 1))
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	display.add_child(_clock)
	var stamp := VBoxContainer.new()
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.add_theme_constant_override("separation", -3)
	display.add_child(stamp)
	_title(stamp, _day, 26, UI.GOLD)
	_status.add_theme_font_size_override("font_size", 15)
	stamp.add_child(_status)
	var speeds := HBoxContainer.new()
	speeds.add_theme_constant_override("separation", 3)
	time.add_child(speeds)
	for i in 5:
		var b := _button(speeds, ["", "", "3×", "8×", "20×"][i], toggle_pause if i == 0 else set_speed.bind(i))
		var tip := "Pausar ou continuar (Espaço)" if i == 0 else "Velocidade %s (tecla %d)" % [["", "1×", "3×", "8×", "20×"][i], i]
		UI.key(b, UI.Icon.PAUSE + i, tip, 39 if i < 2 else 51, 42, 19)
		b.add_theme_font_size_override("font_size", 18)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		_speed_btns.append(b)
	_company_badge()
	# Esta fileira só aparece durante pedidos e visitas e não desloca os controles.
	var centered := CenterContainer.new()
	_root.add_child(centered)
	centered.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	centered.offset_top = 90
	centered.offset_bottom = 140
	centered.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centered.add_child(_controls)
	_coffee_btn = _button(_controls, "", func() -> void:
		if sim != null and not modal_open() and sim.pending_event.is_empty() and not sim.day_over:
			if not sim.boss_drink_coffee():
				sim.boss_cancel_coffee())
	_use_fixture = _button(_controls, "", func() -> void:
		if sim != null and not modal_open():
			sim.boss_use_fixture())
	UI.primary(_use_fixture)
	_leave_fixture = _button(_controls, "", func() -> void:
		if sim != null and not modal_open():
			sim.boss_leave_fixture())
	for b: Button in [_coffee_btn, _use_fixture, _leave_fixture]:
		b.hide()


func _company_badge() -> void:
	_root.add_child(_badge)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_badge.offset_right = -20
	_badge.offset_top = 18
	_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge.add_theme_stylebox_override("panel", UI.housing(0, 0))
	_badge.offset_left = -384
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_badge.add_child(column)
	var paper := PanelContainer.new()
	var ticket := UI.box(UI.PAPER, 0, Color.TRANSPARENT, 15, 7)
	ticket.content_margin_right = 28
	paper.add_theme_stylebox_override("panel", ticket)
	paper.tooltip_text = "Caixa da empresa e sua reputação com a equipe"
	paper.draw.connect(func() -> void:
		paper.draw_rect(Rect2(0, 0, 6, paper.size.y), UI.VERMILION)
		var x := paper.size.x - 20
		paper.draw_dashed_line(Vector2(x, 2), Vector2(x, paper.size.y - 2), Color("968d72"), 1, 4)
		for i in 4:
			paper.draw_circle(Vector2(x + 10, (i + 0.5) * paper.size.y / 4.0), 3.4, UI.INK, true, -1, true))
	column.add_child(paper)
	var printout := VBoxContainer.new()
	printout.add_theme_constant_override("separation", 1)
	paper.add_child(printout)
	_top = Label.new()
	_top.uppercase = true
	_title(printout, _top, 21, UI.INK)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 5)
	printout.add_child(line)
	_symbol(line, UI.Icon.MONEY, UI.INK, 23)
	_money = _label("", 20, UI.INK, false)
	_money.add_theme_font_override("font", UI.NUMBERS)
	line.add_child(_money)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	_symbol(line, UI.Icon.STAR, Color("c45229"), 21)
	_style = _label("", 17, UI.INK, false)
	line.add_child(_style)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	column.add_child(actions)
	_team_btn = _button(actions, "", _toggle_team)
	_team_btn.toggle_mode = true
	_manage.toggle_mode = true
	actions.add_child(_manage)
	_button(actions, "", func() -> void: boss_desk_request.emit())
	_button(actions, "", func() -> void: desk_request.emit(DeskInteractions.OWN_DESK))
	_destinations = MenuButton.new()
	_destinations.flat = false
	_destinations.get_popup().id_pressed.connect(func(i: int) -> void:
		if sim == null or modal_open():
			return
		var row_data: Dictionary = _destinations.get_popup().get_item_metadata(i)
		if row_data.has("interval"):
			if is_instance_valid(breaks):
				breaks.open()
			return
		var why := sim.boss_go_service(row_data["room"], row_data.get("tag", ""), int(row_data.get("slot", -1)))
		if why != "":
			sim._feed("Não deu: " + why))
	actions.add_child(_destinations)
	var captions := ["Equipe", "Gestão da sala, RH e opções", "Voltar à sua mesa", "Seu computador", "Locais do escritório"]
	for i in actions.get_child_count():
		var key: Button = actions.get_child(i)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.key(key, i, captions[i], 54, 52, 31)


func _symbol(parent: Control, glyph: int, tint: Color, px: int) -> void:
	var symbol := TextureRect.new()
	symbol.texture = UI.icon(glyph)
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.custom_minimum_size = Vector2(px, px)
	symbol.self_modulate = tint
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(symbol)


func bind_management(panel: StructurePanel) -> void:
	_manage.pressed.connect(func() -> void: panel.set_open(_manage.button_pressed))
	panel._panel.visibility_changed.connect(func() -> void:
		_manage.set_pressed_no_signal(panel.is_open())
		if panel.is_open() and _panel.visible:
			select_request.emit(""))
	_panel.visibility_changed.connect(func() -> void:
		if _panel.visible and panel.is_open():
			panel.set_open(false))


func _scroll(parent: Control, content: VBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.mouse_force_pass_scroll_events = false
	parent.add_child(sc)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc


## O cabeçalho inteiro abre o histórico. Recolhido, mantém apenas a próxima entrega
## ou a última notícia, sem reservar a altura da lista fora de uso.
func _activity_card(caption: String, content: VBoxContainer, bottom: bool, width: int) -> PanelContainer:
	var card := PanelContainer.new()
	_root.add_child(card)
	var shell := UI.housing(0, 0)
	shell.bg_color = Color("0b2025f4")
	shell.border_width_bottom = 0
	card.add_theme_stylebox_override("panel", shell)
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT if bottom else Control.PRESET_TOP_LEFT)
	card.offset_left = 32
	card.offset_right = 32 + width
	if bottom:
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		card.offset_top = -18
		card.offset_bottom = -18
	else:
		card.offset_top = 158
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var toggle := Button.new()
	toggle.name = "Historico" if bottom else "Prazos"
	toggle.custom_minimum_size.y = 69 if bottom else 62
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.toggle_mode = true
	toggle.tooltip_text = caption + " • Abrir lista"
	toggle.accessibility_name = caption
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var strip := UI.box(UI.LINE if "hover" in state else Color.TRANSPARENT, 0)
		strip.border_width_left = 4
		strip.border_color = UI.VERMILION if bottom else UI.GOLD
		toggle.add_theme_stylebox_override(state, strip)
	col.add_child(toggle)
	var head := HBoxContainer.new()
	toggle.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.offset_left = 14
	head.offset_right = -32
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bottom:
		_symbol(head, UI.Icon.NEWS, UI.VERMILION, 25)
	else:
		board.name = "OpenProjects"
		head.add_child(board)
		board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		board.pressed.connect(func() -> void: project_request.emit(""))
		UI.key(board, UI.Icon.PROJECTS, "Abrir quadro de projetos   ·   P", 40, 38, 26)
		board.add_theme_color_override("icon_normal_color", UI.GOLD)
		head.add_theme_constant_override("separation", 8)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 1)
	head.add_child(info)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(line)
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = caption.to_upper()
	_title(line, title, 17, UI.SOFT)
	var marker := _news_time if bottom else _projects_count
	_title(line, marker, 17, UI.MINT)
	var summary := _headline if bottom else _project_name
	summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if bottom:
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.max_lines_visible = 2
		summary.add_theme_font_size_override("font_size", 17)
	else:
		summary.add_theme_font_override("font", UI.TITLE)
		summary.add_theme_font_size_override("font_size", 21)
	info.add_child(summary)
	if not bottom:
		_project_meter.custom_minimum_size.y = 4
		_project_meter.show_percentage = false
		_project_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_project_meter)
	var inset := MarginContainer.new()
	for edge: String in ["left", "right", "bottom"]:
		inset.add_theme_constant_override("margin_" + edge, 14)
	col.add_child(inset)
	var sc := _scroll(inset, content)
	inset.hide()
	toggle.draw.connect(func() -> void:
		var center := Vector2(toggle.size.x - 17, toggle.size.y * 0.5)
		var dy := 3 if toggle.button_pressed == bottom else -3
		toggle.draw_polyline(PackedVector2Array([center + Vector2(-5, -dy), center + Vector2(0, dy),
			center + Vector2(5, -dy)]), UI.PAPER, 2, true))
	var fit := func() -> void:
		sc.custom_minimum_size.y = minf(content.get_combined_minimum_size().y, 205 if bottom else 350)
		card.size.y = 0.0
		if bottom:
			card.position.y = _root.size.y - card.size.y - 18
	content.minimum_size_changed.connect(fit)
	toggle.toggled.connect(func(open: bool) -> void:
		inset.visible = open
		summary.visible = not open
		if not bottom:
			title.text = "PRAZOS" if open else caption.to_upper()
			_project_meter.visible = not open and not _project_rows.is_empty()
		toggle.custom_minimum_size.y = 44 if open else (69 if bottom else 62)
		toggle.tooltip_text = caption + (" • Recolher" if open else " • Abrir lista")
		if open:
			sc.scroll_vertical = 0
			inset.modulate.a = 0.25
			inset.create_tween().tween_property(inset, "modulate:a", 1.0, 0.15)
		fit.call_deferred())
	return card


func _activity() -> void:
	_projects = VBoxContainer.new()
	_projects.add_theme_constant_override("separation", 15)
	_projects_panel = _activity_card("Próximo prazo", _projects, false, 392)
	_feed = VBoxContainer.new()
	_feed.add_theme_constant_override("separation", 10)
	_news_panel = _activity_card("Rádio corredor", _feed, true, 392)


func _drawer(width: int, right: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE if right else Control.PRESET_LEFT_WIDE)
	panel.offset_top = 164
	panel.offset_bottom = -18
	panel.offset_left = -width - 18 if right else 18
	panel.offset_right = -18 if right else 18 + width
	panel.hide()
	UI.drawer(panel, right)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	return box


## Ficha de pessoal datilografada. O padrão na margem identifica esta pessoa.
func _draw_identification() -> void:
	var code := selected_id.hash()
	var x := 0.0
	for i in 25:
		var w := 1.0 + float((code >> i) & 1) * 2.0
		_profile_strip.draw_rect(Rect2(x, 0, w, 11), UI.INK)
		x += w + 2.0
	_profile_strip.draw_dashed_line(Vector2(x + 9, 5), Vector2(_profile_strip.size.x, 5), Color("a79d83"), 1, 4)


func _people() -> void:
	var profile := _drawer(464, true)
	_panel = profile.get_parent()
	var badge := PanelContainer.new()
	profile.add_child(badge)
	badge.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 0, Color.TRANSPARENT, 10, 10))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	badge.add_child(head)
	add_child(_photos)
	_portrait = _photos.frame(head, 111)
	(_portrait.get_parent() as Control).add_theme_stylebox_override("panel", UI.box(UI.INK, 0, Color.TRANSPARENT, 1, 1))
	var details := VBoxContainer.new()
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 1)
	head.add_child(details)
	_profile_strip.custom_minimum_size.y = 14
	_profile_strip.draw.connect(_draw_identification)
	details.add_child(_profile_strip)
	_profile_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title(details, _profile_title, 30, UI.INK)
	_profile_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_profile_job.add_theme_color_override("font_color", Color("904327"))
	details.add_child(_profile_job)
	_profile_salary.add_theme_font_size_override("font_size", 16)
	_profile_salary.add_theme_color_override("font_color", Color("345151"))
	details.add_child(_profile_salary)
	var close := _button(head, "×", func() -> void: select_request.emit(""), "Fechar ficha (Esc)")
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.custom_minimum_size = Vector2(36, 36)
	close.add_theme_font_size_override("font_size", 25)
	close.add_theme_stylebox_override("normal", UI.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0, 0))
	close.add_theme_stylebox_override("hover", UI.box(UI.GOLD, 0, Color.TRANSPARENT, 0, 0))
	close.add_theme_color_override("font_color", UI.INK)
	close.add_theme_color_override("font_hover_color", UI.INK)
	_profile_tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	_profile_tabs.add_theme_font_override("font", UI.TITLE)
	_profile_tabs.add_theme_font_size_override("font_size", 22)
	_profile_tabs.add_theme_stylebox_override("tab_selected", UI.box(UI.GOLD, 0, Color.TRANSPARENT, 36, 5))
	for state: String in ["tab_unselected", "tab_hovered"]:
		_profile_tabs.add_theme_stylebox_override(state, UI.box(UI.LINE if state == "tab_hovered" else UI.WELL, 0, Color.TRANSPARENT, 36, 5))
	profile.add_child(_profile_tabs)
	for title: String in ["Ações", "Estado", "Perfil"]:
		_profile_tabs.add_tab(title)
	_profile_tabs.tab_changed.connect(func(_i: int) -> void:
		_profile_scroll.scroll_vertical = 0
		_fill_panel(true))
	_panel_box = VBoxContainer.new()
	_profile_scroll = _scroll(profile, _panel_box)
	var people := _drawer(490, false)
	_team = people.get_parent()
	var summary := HBoxContainer.new()
	people.add_child(summary)
	_team_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title(summary, _team_count, 30, UI.PAPER)
	_button(summary, "Fechar", _close_team)
	var filters := HBoxContainer.new()
	people.add_child(filters)
	_search.placeholder_text = "Nome ou cargo"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill_team())
	filters.add_child(_search)
	for opt: String in ["Satisfação", "Nome", "Presentes"]:
		_sort.add_item(opt)
	_sort.tooltip_text = "Ordenar por satisfação, por nome ou mostrar apenas quem está presente"
	_sort.item_selected.connect(func(_i: int) -> void: _fill_team())
	filters.add_child(_sort)
	_team_box = VBoxContainer.new()
	_scroll(people, _team_box)


func _prompts() -> void:
	var center := CenterContainer.new()
	_root.add_child(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -135
	center.offset_bottom = -82
	center.add_child(_action)
	_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint := UI.box(UI.PAPER, 1, UI.VERMILION, 18, 10)
	hint.set_border_width_all(0)
	hint.border_width_left = 5
	hint.shadow_size = 4
	hint.shadow_offset = Vector2(0, 4)
	hint.shadow_color = Color("03111172")
	_action.add_theme_stylebox_override("normal", hint)
	_action.add_theme_font_size_override("font_size", 19)
	_action.add_theme_color_override("font_color", UI.INK)
	_action.draw.connect(func() -> void:
		if _action_hint.begins_with("E    "):
			var y := (_action.size.y - 29) * 0.5
			_action.draw_rect(Rect2(15, y + 3, 32, 29), Color("ae9e7b"))
			_action.draw_rect(Rect2(15, y, 32, 29), UI.INK)
			_action.draw_string(UI.TITLE, Vector2(15, y + 22), "E", HORIZONTAL_ALIGNMENT_CENTER, 32, 21, UI.GOLD))
	_action.hide()
	_root.add_child(_shade)
	_shade.color = Color("060e19b0")
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	var dialog := CenterContainer.new()
	_shade.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal = PanelContainer.new()
	dialog.add_child(_modal)
	_modal.custom_minimum_size.x = 720
	_modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	_modal.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 12, UI.LINE, 28, 24))
	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 14)
	_modal_scroll = _scroll(_modal, _modal_box)
	_modal_box.minimum_size_changed.connect(func() -> void:
		_modal_scroll.custom_minimum_size.y = minf(_modal_box.get_combined_minimum_size().y, _root.size.y * 0.78)
		_modal.size.y = 0)
	_modal.hide()
	_modal.visibility_changed.connect(func() -> void:
		if not _modal.visible:
			_shade.hide()
			layer = 5)


func _open_modal() -> void:
	layer = 12
	_shade.show()
	_modal.show()
	_modal_scroll.scroll_vertical = 0


func bind(s: OfficeSim) -> void:
	sim = s
	var menu := _destinations.get_popup()
	menu.clear()
	for site: Dictionary in sim.internal_destinations():
		if site["tag"] != "banheiro":
			menu.add_item(site["name"])
			menu.set_item_metadata(menu.item_count - 1, {"room": site["room"]})
			continue
		for tag: String in ["banheiro", "pia"]:
			var number := 0
			for slot: Dictionary in sim.layout.slots_by_tag(tag):
				if slot["room"] != site["room"]:
					continue
				number += 1
				menu.add_item("%s · %s %d" % [site["name"], "cabine" if tag == "banheiro" else "pia", number])
				menu.set_item_metadata(menu.item_count - 1, {"room": site["room"], "tag": tag, "slot": slot["i"]})
	menu.add_item(sim.breaks.data.menu)
	menu.set_item_metadata(menu.item_count - 1, {"interval": true, "room":""})
	_destinations.visible = menu.item_count > 0
	sim.feed.connect(func(_t: String, _k: String, _w: String) -> void: _feed_dirty = true)
	_top.text = sim.company.get("nome", "")
	sim.event_ready.connect(show_event)
	sim.day_ended.connect(show_report)
	set_speed(1)
	_fill_feed()


func toggle_pause() -> void:
	set_speed(0 if speed_i > 0 else _resume_speed)


func set_speed(i: int) -> void:
	if i > 0:
		_resume_speed = i
	speed_i = i
	_speed_btns[0].tooltip_text = "Retomar (Espaço)" if i == 0 else "Pausar (Espaço)"
	for k in _speed_btns.size():
		(_speed_btns[k] as Button).button_pressed = k == i
	speed_changed.emit(i)


func _process(delta: float) -> void:
	if sim == null:
		return
	var incident: bool = not sim.visit.guest.is_empty() or sim.response.serving() or sim.boss.task.get("acao") == "confrontation"
	_manage.disabled = incident
	_destinations.disabled = incident
	_clock.text = sim.clock_text()
	var second := int(sim.hour * 3600)
	if second != _last_second:
		_last_second = second
		_dial.queue_redraw()
	_day.text = "DIA %02d" % sim.day
	_status.text = "PAUSADO" if speed_i == 0 else "EXPEDIENTE"
	_status.modulate = UI.VERMILION if speed_i == 0 else UI.MINT
	if speed_i > 0 and not sim.boss.get("offsite", false):
		var room := sim.layout.room_at(sim.boss.pos)
		var temp := roundi(sim.climate.temperature(room))
		if not sim.climate.is_on(room) or temp > 23:
			_status.text = "%d °C  ·  %s" % [temp, "AR" if sim.climate.is_on(room) else "T  LIGAR"]
			_status.modulate = UI.GOLD if temp < 28 else UI.VERMILION
	if sim.money != _last_money:
		_last_money = sim.money
		_money.text = "R$ %s" % OfficeSim._money(sim.money)
		_money.add_theme_color_override("font_color", UI.INK if sim.money >= 0 else Color("9f2f17"))
	_style.text = sim.style_label()
	var mug := not (sim.boss.get("coffee", {}) as Dictionary).is_empty()
	_coffee_btn.visible = mug or sim._coffee_active()
	_coffee_btn.text = "Beber café" if mug else "Cancelar café"
	_coffee_btn.tooltip_text = "Xícara entregue" if mug else "Pedido de café a caminho"
	var service: Dictionary = sim.boss.get("task", {})
	var stage := str(service.get("service_stage", ""))
	_use_fixture.visible = service.get("manual", false) and stage == "at_door"
	_leave_fixture.visible = service.get("manual", false) and stage != "leaving"
	_use_fixture.text = "Lavar as mãos" if (service.get("slot", {}) as Dictionary).get("tag", "") == "pia" else "Abrir e usar cabine"
	_leave_fixture.text = "Abrir e sair" if stage in ["ready_exit", "using"] and (service.get("slot", {}) as Dictionary).get("tag", "") == "banheiro" else ("Sair" if stage == "ready_exit" else "Cancelar visita")
	_controls.visible = _coffee_btn.visible or _use_fixture.visible or _leave_fixture.visible
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.5
		_fill_projects()
		if _feed_dirty:
			_fill_feed()
		if _panel.visible:
			_fill_panel(false)
		if _team.visible:
			_fill_team()


func _clear(c: Node) -> void:
	# tira já da árvore: só queue_free deixa o texto velho um quadro por baixo do novo
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _label(text: String, size := 15, col := Color(0.9, 0.92, 0.95), wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(size, 16))
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _fill_projects() -> void:
	var soonest: Dictionary = {}
	for p: Dictionary in sim.projects:
		if soonest.is_empty() or p.prazo_dia < soonest.prazo_dia:
			soonest = p
	_project_meter.visible = _project_name.visible and not soonest.is_empty()
	if soonest.is_empty():
		_projects_count.text = ""
		_project_name.text = "Sem entregas pendentes"
	# Atualizar somente os valores evita recriar barras, fontes e estilos a cada meio segundo.
	if _project_rows.size() != sim.projects.size():
		_clear(_projects)
		_project_rows.clear()
		for p: Dictionary in sim.projects:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 4)
			_projects.add_child(col)
			var name_row := HBoxContainer.new()
			col.add_child(name_row)
			var title := _label("", 21)
			title.add_theme_font_override("font", _bold)
			name_row.add_child(title)
			var percent := _label("", 16, UI.MINT, false)
			name_row.add_child(percent)
			var go := _button(name_row, "", func() -> void: project_request.emit(str(col.get_meta("project", ""))))
			UI.key(go, UI.Icon.COMPUTER, "Abrir este projeto no computador", 44, 36, 24)
			var due := _label("", 17)
			col.add_child(due)
			var pb := ProgressBar.new()
			pb.show_percentage = false
			pb.custom_minimum_size.y = 6
			col.add_child(pb)
			_project_rows.append({"title": title, "percent": percent, "due": due, "bar": pb})
	for i in sim.projects.size():
		var p: Dictionary = sim.projects[i]
		var row := _project_rows[i]
		var left := int(p["prazo_dia"]) - sim.day
		var due := "Entrega hoje"
		if left < 0:
			due = "1 dia de atraso" if left == -1 else "%d dias de atraso" % -left
		elif left > 0:
			due = "Entrega amanhã" if left == 1 else "Entrega em %d dias" % left
		var accent := UI.RED if left < 0 else (UI.GOLD if left <= 1 else UI.MINT)
		_projects.get_child(i).set_meta("project", p.id)
		row.title.text = p.nome
		row.title.tooltip_text = "%s · %s" % [p.nome, p.cliente]
		row.title.mouse_filter = Control.MOUSE_FILTER_PASS
		row.due.text = "%s    ·    R$ %s" % [due, OfficeSim._money(p.valor)]
		row.due.add_theme_color_override("font_color", accent)
		var pb: ProgressBar = row.bar
		pb.max_value = float(p.pontos)
		pb.value = float(p.feito)
		row.percent.text = "%d%%" % floori(pb.ratio * 100)
		if is_same(p, soonest):
			_project_name.text = p.nome
			_projects_count.text = "%s   /   %s" % [due, row.percent.text]
			_projects_count.add_theme_color_override("font_color", accent)
			_project_meter.value = pb.ratio * 100.0


func _fill_feed() -> void:
	if sim == null:
		return
	_clear(_feed)
	_feed_dirty = false
	_news_panel.visible = not sim.log.is_empty() and not _team.visible
	for i in mini(12, sim.log.size()):
		var it: Dictionary = sim.log[i]
		if i == 0:
			_headline.text = it.texto
			_headline.add_theme_color_override("font_color", KIND_COL.get(it.tipo, UI.TEXT))
			_news_time.text = it.hora
		var row := HBoxContainer.new()
		_feed.add_child(row)
		var time := _label(it.hora, 15, UI.MINT, false)
		time.add_theme_font_override("font", UI.NUMBERS)
		time.custom_minimum_size.x = 52
		row.add_child(time)
		var line := _label(it.texto, 18, KIND_COL.get(it.tipo, UI.TEXT))
		row.add_child(line)


# ------------------------------------------------------------------ ficha

func show_person(id: String) -> void:
	if selected_id != id and id != "":
		_action_group = "conversa"
		set_meta("relationship_target", "")
		_profile_scroll.scroll_vertical = 0
		_profile_tabs.current_tab = 0
	selected_id = id
	_panel.visible = id != ""
	if sim.by_id.has(id):
		_photos.show_person(_portrait, sim.by_id[id].to_data())
	_panel_sig = ""
	_fill_panel(true)


func _bar(name: String, v: float, good_high := true) -> HBoxContainer:
	var hb := HBoxContainer.new()
	var l := _label(name, 16, UI.SOFT, false)
	l.custom_minimum_size = Vector2(150, 0)
	hb.add_child(l)
	var pb := ProgressBar.new()
	pb.max_value = 1.0
	pb.value = v
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 8)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var f := StyleBoxFlat.new()
	var good := v if good_high else 1.0 - v
	f.bg_color = UI.RED if good < 0.35 else (UI.GOLD if good < 0.62 else UI.MINT)
	pb.draw.connect(func() -> void:
		for i in range(1, 10):
			pb.draw_rect(Rect2(roundf(i * pb.size.x / 10.0), 0, 2, pb.size.y), UI.INK))
	pb.add_theme_stylebox_override("fill", f)
	hb.add_child(pb)
	var number := _label("%d%%" % roundi(100 * v), 16, UI.TEXT, false)
	number.add_theme_font_override("font", UI.NUMBERS)
	number.custom_minimum_size.x = 51
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(number)
	return hb


func _fill_panel(force: bool) -> void:
	var e: Employee = sim.by_id.get(selected_id)
	if e == null:
		_panel.visible = false
		return
	# só remonta se algo visível mudou (para não piscar os botões)
	var sig := "%s|%d|%d|%d|%s|%s|%d|%s|%d|%d|%s" % [e.id, int(e.v("humor") * 20), int(e.v("simpatia") * 20), e.capitulos_vistos,
		e.status, e.act.get("id", ""), e.segredos_conhecidos.size(), str(sim.boss["task"].has("acao")), int(sim.abs_min / 30.0),
		e.conhecidos.size(), e.nome + e.cargo + str(e.salario) + str(e.idade)]
	sig += str(sim.boss.task.get("service", "")) + str(e.ocupado_chefe)
	sig += "|" + str(e.mente.get("bond_version", 0)) + "|" + str(e.talking)
	if _profile_tabs.current_tab == 1:
		for key: String in ["energia", "estresse", "motivacao", "satisfacao", "respeito", "medo"]:
			sig += "/%d" % roundi(e.v(key) * 100)
	var personality := {}
	if _profile_tabs.current_tab == 2:
		personality = sim.ai.personality(e)
		sig += "|" + str(personality.reason)
	if sig == _panel_sig and not force:
		return
	_panel_sig = sig
	_clear(_panel_box)
	_profile_title.text = e.nome
	_profile_job.text = e.cargo
	_profile_salary.text = "%d anos   /   R$ %s por mês" % [e.idade, OfficeSim._money(e.salario)]
	_profile_strip.queue_redraw()
	var doing := "em casa"
	if e.status == "hospital":
		doing = ("em suspensão até o dia %d" if e.mente.has("suspenso") else "no hospital até o dia %d") % int(e.mente.get("return_day", sim.day))
	elif e.mente.has("casualty"):
		doing = "aguardando socorro"
	elif e.gone():
		doing = "não trabalha mais aqui"
	elif e.status == "fora":
		doing = "fora do escritório (%s)" % e.act.get("nome", "")
	elif e.status == "saindo":
		doing = "indo embora"
	elif e.ocupado_chefe:
		doing = "falando com você"
	elif not e.act.is_empty():
		doing = str(e.act.get("nome", e.act.get("id", ""))).to_lower()
	var current := HBoxContainer.new()
	_panel_box.add_child(current)
	_symbol(current, UI.Icon.OBSERVE, UI.MINT, 20)
	current.add_child(_label("%s   /   %s" % [doing.left(1).to_upper() + doing.substr(1), e.feeling_word()], 17, UI.MINT))
	match _profile_tabs.current_tab:
		0: _person_actions(e)
		1: _person_stats(e)
		2: _person_profile(e, personality)


func _person_actions(e: Employee) -> void:
	var tools := HBoxContainer.new()
	_panel_box.add_child(tools)
	var follow := _button(tools, "", func() -> void: follow_request.emit(e.id))
	UI.key(follow, UI.Icon.OBSERVE, "Seguir com a câmera", 44, 44, 27)
	var edit := _button(tools, "", func() -> void: edit_request.emit(e.id))
	UI.key(edit, UI.Icon.PROJECTS, "Editar a ficha desta pessoa", 44, 44, 27)
	if not e.gone() and e.mesa != "":
		var workstation := _button(tools, "", func() -> void: desk_request.emit(e.mesa))
		UI.key(workstation, UI.Icon.COMPUTER, "Ver computador e objetos da mesa", 44, 44, 27)
		if sim.pcs.at_desk(e):
			var spy := _button(tools, "", func() -> void: play.game.peek.peek(e.id))
			spy.name = "EspiarTela"
			UI.key(spy, UI.Icon.EYE, "Espiar a tela: chegar de fininho por trás", 44, 44, 27)
	if e.present() and not e.gone():
		var chat := _button(tools, "Conversar por texto", func() -> void: chat_request.emit(e.id), "O chefe se aproxima antes de abrir a conversa.")
		chat.icon = UI.icon(UI.Icon.NEWS)
		chat.add_theme_constant_override("icon_max_width", 24)
		chat.add_theme_color_override("icon_normal_color", UI.INK)
		chat.add_theme_color_override("icon_hover_color", UI.INK)
		chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.primary(chat)
	# ações
	if e.present() and e.status != "saindo" and not e.mente.has("casualty"):
		var visit := _button(_panel_box, "Chamar à minha sala", func() -> void: action_request.emit(e.id, "office_visit"))
		visit.name = "CallToOffice"
		visit.tooltip_text = "Reservar uma cadeira e conversar na sala da direção."
		visit.add_theme_color_override("font_color", UI.MINT)
		preload("res://scripts/ui/relationship_actions.gd").build(self, _panel_box, e)
		Incidents.entry(self, _panel_box, e)
		var by_group: Dictionary = {}
		for a: Dictionary in DB.boss_actions.values():
			if sim.bonds.handles(a.id):
				continue
			var g := str(a.get("grupo", "conversa"))
			if not by_group.has(g):
				by_group[g] = []
			by_group[g].append(a)
		for g: String in GROUP_ORDER:
			if not by_group.has(g):
				continue
			var flow := VBoxContainer.new()
			flow.add_theme_constant_override("separation", 2)
			for a: Dictionary in by_group[g]:
				var why := sim.can_act(e, str(a["id"]))
				if why.begins_with("não se aplica"):
					continue
				var b := Button.new()
				b.text = "Revisar rescisão…" if a.id == "demitir" else str(a["nome"])
				b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.add_theme_stylebox_override("normal", UI.box(Color("204044"), 3, Color.TRANSPARENT, 22, 8))
				b.tooltip_text = str(a.get("desc", "")) + ("" if why == "" else "\n(" + why + ")")
				b.disabled = why != ""
				if g == "demissao" or a["id"] in ["xingar", "humilhar", "ameacar", "cortar_salario"]:
					b.add_theme_color_override("font_color", Color(1, 0.6, 0.55))
				if g == "pessoal" and a["id"] in ["flertar", "sair_junto"]:
					b.add_theme_color_override("font_color", Color(1, 0.7, 0.88))
				var aid := str(a["id"])
				b.pressed.connect(func() -> void: action_request.emit(e.id, aid))
				flow.add_child(b)
			if flow.get_child_count():
				_action_section(g, flow)
			else:
				flow.free()


func _action_section(group: String, options: VBoxContainer) -> void:
	var toggle := Button.new()
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle.add_theme_font_size_override("font_size", 22)
	toggle.add_theme_font_override("font", UI.TITLE)
	var rule := UI.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 5, 4)
	rule.border_color = UI.LINE
	rule.border_width_bottom = 1
	toggle.add_theme_stylebox_override("normal", rule)
	toggle.add_theme_stylebox_override("hover", UI.box(UI.LINE, 0, Color.TRANSPARENT, 5, 4))
	toggle.add_theme_color_override("font_color", UI.GOLD if _action_group == group else UI.PAPER)
	toggle.text = ("−    " if _action_group == group else "+    ") + GROUPS[group].to_upper()
	toggle.pressed.connect(func() -> void:
		_action_group = "" if _action_group == group else group
		_fill_panel(true))
	_panel_box.add_child(toggle)
	options.visible = _action_group == group
	_panel_box.add_child(options)


func _profile_heading(caption: String) -> void:
	var row := HBoxContainer.new()
	_panel_box.add_child(row)
	var title := _label(caption.to_upper(), 20, UI.GOLD, false)
	title.add_theme_font_override("font", UI.TITLE)
	row.add_child(title)
	var line := ColorRect.new()
	line.color = UI.LINE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.custom_minimum_size.y = 1
	row.add_child(line)


func _person_stats(e: Employee) -> void:
	_profile_heading("Bem-estar e desempenho")
	_panel_box.add_child(_bar("Humor", e.v("humor")))
	_panel_box.add_child(_bar("Estresse", e.v("estresse"), false))
	_panel_box.add_child(_bar("Energia", e.v("energia")))
	_panel_box.add_child(_bar("Motivação", e.v("motivacao")))
	_panel_box.add_child(_bar("Satisfação", e.v("satisfacao")))
	_panel_box.add_child(_bar("Habilidade", e.habilidade))
	_profile_heading("Relação com você")
	_panel_box.add_child(_bar("Gosta de você", e.v("simpatia")))
	_panel_box.add_child(_bar("Respeita você", e.v("respeito")))
	_panel_box.add_child(_bar("Medo de você", e.v("medo"), false))


func _person_profile(e: Employee, personality: Dictionary) -> void:
	# O mesmo perfil que orienta as escolhas da pessoa durante o turno.
	var notes := PanelContainer.new()
	notes.name = "EstiloDeTrabalho"
	var paper := UI.box(UI.WELL, 0, UI.VERMILION, 15, 12)
	paper.set_border_width_all(0)
	paper.border_width_left = 4
	notes.add_theme_stylebox_override("panel", paper)
	_panel_box.add_child(notes)
	var details := VBoxContainer.new()
	notes.add_child(details)
	var title := _label(personality.title, 24, UI.PAPER)
	title.add_theme_font_override("font", UI.TITLE)
	details.add_child(title)
	details.add_child(_label(personality.goal, 18, UI.TEXT))
	details.add_child(_label(personality.approach, 17, UI.SOFT))
	var habit := HBoxContainer.new()
	details.add_child(habit)
	_symbol(habit, UI.Icon.PLAN, UI.MINT, 21)
	habit.add_child(_label(personality.routine, 17, UI.MINT))
	_profile_heading("Neste momento")
	_panel_box.add_child(_label(personality.reason, 17, UI.TEXT))
	preload("res://scripts/ui/personal_life_panel.gd").build(self, _panel_box, e)
	_profile_heading("Relações")
	preload("res://scripts/ui/feelings_panel.gd").build(self, _panel_box, e)
	_profile_heading("Jeito")
	var words: Array = []
	for t: String in DB.traits:
		var v := e.t(t)
		var td: Dictionary = DB.traits[t]
		if v >= 0.68:
			words.append(e.g(str(td.get("alto", t))))
		elif v <= 0.32:
			words.append(e.g(str(td.get("baixo", t))))
	_panel_box.add_child(_label(", ".join(PackedStringArray(words)) if not words.is_empty() else e.g("equilibrado(a)"), 14))
	# vida fora daqui: o RH sabe o básico, o resto você descobre conversando
	_profile_heading("Quem é")
	var all_facts := e.life_facts(true)
	var shown := 0
	for f: Array in all_facts:
		if f[0] in e.conhecidos or f[0] == "estado_civil":
			_panel_box.add_child(_label("• " + str(f[1]), 14, Color(0.82, 0.9, 0.82)))
			shown += 1
	var acc: Array = e.aparencia.get("acessorios", [])
	if not acc.is_empty():
		var names: Array = []
		for a: String in acc:
			names.append(str(((DB.details.get("acessorios", {}) as Dictionary).get(a, {}) as Dictionary).get("nome", a)).to_lower())
		_panel_box.add_child(_label("• Usa " + ", ".join(PackedStringArray(names)), 13, Color(0.7, 0.75, 0.8)))
	var missing := all_facts.size() - shown
	if missing > 0:
		_panel_box.add_child(_label("Você ainda não sabe %d %s da vida %s. Pergunte." % [missing, "coisa" if missing == 1 else "coisas", "dela" if e.sexo == "f" else "dele"], 13, UI.SOFT))
	_profile_heading("História")
	_panel_box.add_child(_label(e.historia, 14))
	for i in e.capitulos_vistos:
		_panel_box.add_child(_label("• " + str(e.capitulos[i]["texto"]), 14, Color(0.6, 0.85, 1.0)))
	if e.capitulos_vistos < e.capitulos.size():
		_panel_box.add_child(_label("Tem mais para contar, se confiar em você.", 13, UI.SOFT))
	var known: Array = []
	for s: Dictionary in e.segredos:
		if str(s["id"]) in e.segredos_conhecidos:
			known.append(s)
	if not known.is_empty():
		_panel_box.add_child(_label("O que você sabe", 16, Color(0.85, 0.7, 1.0)))
		for s: Dictionary in known:
			var done := str(s["id"]) in e.segredos_resolvidos
			_panel_box.add_child(_label("• %s%s" % [s["texto"], " (confessou)" if done else ""], 14, Color(0.85, 0.7, 1.0)))
	if not e.memoria.is_empty():
		_profile_heading("Lembra de")
		for i in mini(5, e.memoria.size()):
			_panel_box.add_child(_label("Dia %d: %s" % [e.memoria[i]["dia"], e.memoria[i]["texto"]], 13, Color(0.75, 0.78, 0.82)))


func roster_changed() -> void:
	_panel_sig = ""
	_team_sig = ""
	if _team.visible:
		_fill_team()
	_feed_dirty = true


func _toggle_team() -> void:
	if _team.visible:
		_close_team()
		return
	_projects_panel.hide()
	_news_panel.hide()
	_team.show()
	_fill_team()


func _close_team() -> void:
	_team.hide()
	_team_btn.set_pressed_no_signal(false)
	_projects_panel.show()
	_news_panel.visible = not sim.log.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if _modal.visible and _modal.has_meta("confrontation") and event.is_action_pressed("ui_cancel"):
		Incidents.cancel(self)
		get_viewport().set_input_as_handled()
		return
	if _modal.visible and event is InputEventKey and event.pressed and not event.echo:
		var i: int = event.keycode - KEY_1
		if i >= 0 and i < _choices.size():
			get_viewport().set_input_as_handled()
			_choices[i].pressed.emit()
			return
	if not modal_open() and _team.visible and event.is_action_pressed("ui_cancel"):
		_close_team()
		get_viewport().set_input_as_handled()


func _fill_team() -> void:
	var list := sim.active_staff()
	var total := list.size()
	var query := _search.text.strip_edges()
	list = list.filter(func(e: Employee) -> bool:
		return (_sort.selected != 2 or e.present()) and (query.is_empty() or (e.nome + " " + e.cargo).findn(query) >= 0))
	if _sort.selected == 0:
		list.sort_custom(func(a: Employee, b: Employee) -> bool: return a.v("satisfacao") < b.v("satisfacao"))
	else:
		list.sort_custom(func(a: Employee, b: Employee) -> bool: return a.nome.naturalnocasecmp_to(b.nome) < 0)
	var sig := str(total) + "/" + str(_sort.selected)
	for e: Employee in list:
		sig += "|%s,%s,%s,%s,%s,%d" % [e.id, e.nome, e.cargo, e.status, e.feeling_word(), roundi(e.v("satisfacao") * 100)]
	if sig == _team_sig:
		return
	_team_sig = sig
	_clear(_team_box)
	_team_count.text = "EQUIPE    %d / %d" % [list.size(), total]
	if list.is_empty():
		_team_box.add_child(_label("Ninguém encontrado. Altere a busca ou o filtro.", 17, UI.SOFT))
	for e: Employee in list:
		var where := "Presente" if e.present() else ("Fora" if e.status == "fora" else "Em casa")
		var satisfaction := roundi(e.v("satisfacao") * 100)
		var b := _button(_team_box, "", _pick_person.bind(e.id))
		b.custom_minimum_size.y = 74
		b.tooltip_text = "%s · %s · %d%% de satisfação" % [e.nome, e.cargo, satisfaction]
		var line := HBoxContainer.new()
		b.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var details := VBoxContainer.new()
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_theme_constant_override("separation", 1)
		line.add_child(details)
		var name_label := Label.new()
		name_label.text = e.nome
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_title(details, name_label, 21)
		var subtitle := _label("%s  ·  %s  ·  %s" % [e.cargo, where, e.feeling_word()], 15, UI.SOFT, false)
		subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		details.add_child(subtitle)
		var score := _label("%d%%" % satisfaction, 17, UI.RED if satisfaction < 35 else UI.MINT, false)
		line.add_child(score)


func _pick_person(id: String) -> void:
	_close_team()
	select_request.emit(id)


# ------------------------------------------------------------------ janelas

func show_event(ev: Dictionary) -> void:
	_clear(_modal_box)
	_choices.clear()
	var memo := UI.box(UI.PAPER, 4, Color("b4a783"), 30, 28)
	memo.border_width_bottom = 6
	memo.shadow_color = Color("03111188")
	memo.shadow_size = 12
	memo.shadow_offset = Vector2(1, 9)
	_modal.add_theme_stylebox_override("panel", memo)
	var line := HBoxContainer.new()
	_modal_box.add_child(line)
	_symbol(line, UI.Icon.NEWS, Color("a63821"), 27)
	var stamp := _label("DECISÃO", 21, Color("a63821"), false)
	stamp.add_theme_font_override("font", UI.TITLE)
	stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(stamp)
	var time := _label("DIA %02d    %s" % [sim.day, sim.clock_text()], 17, UI.INK, false)
	time.add_theme_font_override("font", UI.NUMBERS)
	line.add_child(time)
	var heading := _label(str(ev["titulo"]), 39, UI.INK)
	heading.add_theme_font_override("font", UI.TITLE)
	_modal_box.add_child(heading)
	_modal_box.add_child(_label(str(ev["texto"]), 22, UI.INK))
	var rule := Control.new()
	rule.custom_minimum_size.y = 12
	rule.draw.connect(func() -> void: rule.draw_dashed_line(Vector2(0, 6), Vector2(rule.size.x, 6), Color("a59c83"), 1.5, 7))
	_modal_box.add_child(rule)
	for i in (ev["escolhas"] as Array).size():
		var ch: Dictionary = ev["escolhas"][i]
		var b := Button.new()
		b.text = str(ch["texto"])
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 62
		b.add_theme_font_size_override("font_size", 20)
		for state: String in ["normal", "hover", "focus", "pressed"]:
			var bg := UI.INK if state == "normal" else Color("245555")
			var slot := UI.box(bg, 4, Color("081e22"), 16, 13)
			slot.content_margin_left = 65
			slot.border_width_bottom = 4
			b.add_theme_stylebox_override(state, slot)
		b.add_theme_color_override("font_pressed_color", UI.GOLD)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx := i
		var number := _label(str(i + 1), 20, UI.INK, false)
		number.add_theme_font_override("font", UI.NUMBERS)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.add_theme_stylebox_override("normal", UI.box(UI.GOLD, 4, Color.TRANSPARENT, 0, 0))
		b.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		number.position = Vector2(15, b.size.y * 0.5 - 19)
		number.size = Vector2(34, 34)
		_choices.append(b)
		b.pressed.connect(func() -> void:
			_modal.visible = false
			_choices.clear()
			event_choice.emit(idx))
		_modal_box.add_child(b)
	_open_modal()


func show_report(r: Dictionary) -> void:
	_choices.clear()
	_modal.add_theme_stylebox_override("panel", UI.housing(28, 24))
	_clear(_modal_box)
	_modal_box.add_child(_label("FIM DO EXPEDIENTE    /    DIA %d" % int(r.dia), 16, UI.GOLD))
	var balance := _label("R$ %s em caixa" % OfficeSim._money(r.dinheiro), 29, UI.RED if r.dinheiro < 0 else UI.TEXT)
	balance.add_theme_font_override("font", _bold)
	_modal_box.add_child(balance)
	var money := HBoxContainer.new()
	_modal_box.add_child(money)
	for item: Array in [["Receita", r.receita], ["Salários", r.salarios], ["Outros custos", r.custos]]:
		var amount := _metric(money, item[0])
		amount.text = "R$ %s" % OfficeSim._money(item[1])
		amount.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var team := HBoxContainer.new()
	_modal_box.add_child(team)
	for item: Array in [["Humor", "%d%%" % roundi(r.humor * 100)], ["Satisfação", "%d%%" % roundi(r.satisfacao * 100)], ["Reputação", sim.style_label()]]:
		var value := _metric(team, item[0])
		value.text = item[1]
		value.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: String in ["entregues", "atrasados", "saidas", "fatos"]:
		var arr: Array = r.get(k, [])
		if arr.is_empty():
			continue
		var title: String = {"entregues": "Entregues", "atrasados": "Atrasados", "saidas": "Quem saiu", "fatos": "Depois do expediente"}[k]
		_modal_box.add_child(_label(title, 18, UI.RED if k in ["atrasados", "saidas"] else UI.MINT))
		_modal_box.add_child(_label("\n".join(PackedStringArray(arr)), 17))
	_day_goals(r)
	_performance(r.get("staff_performance", []))
	if int(r.get("queixas", 0)) > 0:
		_modal_box.add_child(_label("Queixas no RH hoje: %d" % int(r["queixas"]), 15, Color(1, 0.55, 0.5)))
	if r.dinheiro < 0:
		_modal_box.add_child(_label("O caixa está negativo. O banco cobra juros e a equipe já desconfia.", 15, Color(1, 0.5, 0.45)))
	var b := Button.new()
	if sim.boss.get("legal_day", 0) == sim.day:
		_modal_box.add_child(_label("Ocorrências   /   R$ %s em despesas" % OfficeSim._money(sim.boss.legal_total), 20, UI.RED))
		if sim.boss.detained:
			_modal_box.add_child(_label("Após o depoimento, a chefia volta sob supervisão até o dia %d." % sim.response.suspended_until, 18))
	b.text = "Após o depoimento" if sim.boss.get("detained", false) else "Ir para casa"
	var dates := sim.bonds.dates
	if dates.available():
		var letter := dates.invitation
		_modal_box.add_child(_label(str(dates.data.note).format(letter), 22, UI.GOLD))
		var go := _button(_modal_box, str(dates.data.button).format(letter), func() -> void:
			_modal.hide()
			next_day_request.emit())
		go.name = "GoToDate"
		UI.primary(go)
		b.text = dates.data.return
	elif sim.ai.dinner.available():
		var dinner := sim.ai.dinner
		var letter := dinner.invitation
		_modal_box.add_child(_label("Jantar na casa de " + str(letter.host_name), 24, UI.GOLD))
		_modal_box.add_child(_label("“%s”   ·   %s" % [letter.text, letter.address], 19))
		var go := _button(_modal_box, "Aceitar e visitar " + str(letter.host_name) if letter.state == "pending" else "Ir ao jantar com " + str(letter.host_name), func() -> void:
			if dinner.available() and (dinner.invitation.state == "accepted" or dinner.accept()):
				_modal.hide()
				next_day_request.emit())
		go.name = "GoToDinner"
		UI.primary(go)
		b.text = "Avisar que não vou e voltar para casa"
	b.name = "GoHome"
	b.pressed.connect(func() -> void:
		if dates.available():
			dates.cancel()
		if sim.ai.dinner.available():
			sim.ai.dinner.decline()
		_modal.visible = false
		next_day_request.emit())
	UI.primary(b)
	_modal_box.add_child(b)
	_open_modal()


## As três metas do dia, com o que foi cumprido.
func _day_goals(r: Dictionary) -> void:
	if r.get("metas", []).is_empty():
		return
	_modal_box.add_child(_label("Metas do dia   ·   %d de 3" % int(r.estrelas), 18, UI.GOLD))
	for g: Dictionary in r.metas:
		_modal_box.add_child(_label(("✓   " if g.ok else "–   ") + str(g.texto), 17, UI.MINT if g.ok else UI.SOFT))


## Quem produziu o quê hoje. Fechado por padrão para o relatório caber na tela.
func _performance(rows: Array) -> void:
	if rows.is_empty():
		return
	var toggle := Button.new()
	toggle.name = "Desempenho"
	toggle.toggle_mode = true
	toggle.text = "Ver desempenho por pessoa"
	_modal_box.add_child(toggle)
	var list := VBoxContainer.new()
	list.hide()
	_modal_box.add_child(list)
	var sorted := rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.applied_points > b.applied_points)
	for row: Dictionary in sorted:
		var note := "   ·   saiu mais cedo" if row.get("left_early", false) else ("   ·   fez hora extra" if row.get("overtime", false) else "")
		list.add_child(_label("%s   ·   %d pontos   ·   %dh%02d de trabalho%s" % [row.name, roundi(row.applied_points),
			int(row.work_minutes) / 60, int(row.work_minutes) % 60, note], 16, UI.SOFT))
	toggle.toggled.connect(func(on: bool) -> void:
		list.visible = on
		toggle.text = "Fechar desempenho" if on else "Ver desempenho por pessoa")


func show_action(text: String) -> void:
	if text == _action_hint:
		return
	_action_hint = text
	_action.accessibility_name = text
	var direct := text.begins_with("E    ")
	var hint := _action.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	hint.content_margin_left = 59 if direct else 18
	_action.add_theme_stylebox_override("normal", hint)
	_action.text = text.trim_prefix("E    ")
	_action.visible = not text.is_empty()
	_action.queue_redraw()


func modal_open() -> bool:
	return _modal.visible or (is_instance_valid(coach) and coach.sheet.visible) or (is_instance_valid(breaks) and breaks.panel.visible) or _root.has_node("TeamNetwork") or (is_instance_valid(agenda) and agenda.page.visible) or (is_instance_valid(improv) and improv.panel.visible)


func over_ui(p: Vector2) -> bool:
	if _root.has_node("TeamNetwork"):
		return true
	if is_instance_valid(coach) and ((coach.card.is_visible_in_tree() and coach.card.get_global_rect().has_point(p)) or coach.sheet.is_visible_in_tree()):
		return true
	if is_instance_valid(play):
		for c: Control in play.rects() + play.game.brawl.rects() + play.game.peek.rects():
			if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
				return true
	if is_instance_valid(agenda) and agenda.ticket.is_visible_in_tree() and agenda.ticket.get_global_rect().has_point(p):
		return true
	if is_instance_valid(improv) and improv.ticket.is_visible_in_tree() and improv.ticket.get_global_rect().has_point(p):
		return true
	for c: Control in [_header, _badge, _panel, _team, _modal, _controls, _projects_panel, _news_panel]:
		if c.visible and c.get_global_rect().has_point(p):
			return true
	return false
