extends CanvasLayer
## Os dois convites partilham o mesmo espaço. Só as escolhas param o relógio.
const UI := preload("res://scripts/ui/office_theme.gd")
var game: Node
var sim: OfficeSim
var hud: Hud
var ticket := Button.new()
var page := PanelContainer.new()
var _frame := PanelContainer.new()
var _mode := ""
var _root := VBoxContainer.new()
var _last_guest := ""


func bind(host: Node) -> void:
	game = host
	sim = host.sim
	hud = host.hud
	layer = 14
	hud._root.add_child(ticket)
	ticket.name = "DinnerInvite"
	ticket.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ticket.offset_top = 94
	ticket.offset_bottom = 146
	ticket.offset_left = -197
	ticket.offset_right = 197
	ticket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ticket.add_theme_font_override("font", UI.TITLE)
	ticket.add_theme_font_size_override("font_size", 22)
	ticket.add_theme_color_override("font_color", UI.INK)
	ticket.add_theme_color_override("font_hover_color", UI.INK)
	ticket.add_theme_stylebox_override("normal", UI.box(UI.PAPER, 2, UI.GOLD, 14, 6))
	ticket.add_theme_stylebox_override("hover", UI.box(UI.GOLD, 2, UI.PAPER, 14, 6))
	ticket.pressed.connect(_open_invite)
	hud._headline.gui_input.connect(_news_input)
	ticket.hide()
	# A moldura refaz a medida depois da quebra de linhas. Fixar a altura
	# do cartão antes de o rótulo ter largura deixava os botões fora da tela.
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(page)
	page.theme = UI.create()
	page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var backing := UI.housing(26, 22)
	backing.border_width_top = 4
	backing.border_color = UI.GOLD
	page.add_theme_stylebox_override("panel", backing)
	page.add_child(_root)
	_root.add_theme_constant_override("separation", 11)
	_hide_page()


func _hide_page() -> void:
	page.hide()
	_frame.hide()


func _build(mode: String, title: String, line: String) -> void:
	_mode = mode
	var visit := mode == "visit"
	page.custom_minimum_size.x = 1000 if visit else 804
	page.size_flags_vertical = Control.SIZE_SHRINK_END if visit else Control.SIZE_SHRINK_CENTER
	var shade := Color("07191c30") if visit else Color("07191c88")
	_frame.add_theme_stylebox_override("panel", UI.box(shade, 0, Color.TRANSPARENT, 0, 65 if visit else 0))
	ticket.hide()
	hud._clear(_root)
	var head := HBoxContainer.new()
	_root.add_child(head)
	var prefix := "NA DIREÇÃO    /    " if visit else "JANTAR NA CASA DE "
	var tag := hud._label(prefix + title.to_upper(), 27, UI.GOLD)
	tag.add_theme_font_override("font", UI.TITLE)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tag)
	var close := hud._button(head, "Encerrar   Esc" if visit else "Fechar   Esc", dismiss)
	close.name = "Leave"
	_root.add_child(hud._label("“" + line + "”", 24, UI.PAPER))
	page.show()
	_frame.show()


func _add(parent: Control, key: String, label: String, action: Callable) -> void:
	var b := hud._button(parent, label, action)
	b.name = key
	b.add_theme_font_override("font", UI.TITLE)
	b.add_theme_font_size_override("font_size", 22)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48
	if key in ["Accept", "Keep"]:
		UI.primary(b)


func _open_invite() -> void:
	var dinner := sim.ai.dinner
	if not dinner.available() or sim.day_over or hud.modal_open() or not sim.boss.task.is_empty():
		return
	var letter := dinner.invitation
	_build("dinner", letter.host_name, letter.text)
	_root.add_child(hud._label("Hoje, depois do expediente   ·   " + str(letter.address), 20, UI.MINT))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_root.add_child(actions)
	if letter.state == "pending":
		_add(actions, "Accept", "Aceitar o convite", _rsvp.bind(true))
		_add(actions, "Decline", "Agradecer e recusar", _rsvp.bind(false))
	else:
		_add(actions, "Keep", "Combinado para hoje", dismiss)
		_add(actions, "Cancel", "Desmarcar", _rsvp.bind(false))


func _rsvp(yes: bool) -> void:
	var done := sim.ai.dinner.accept() if yes else sim.ai.dinner.decline()
	if done:
		sim._feed("Jantar combinado para a saída do trabalho." if yes else "Você avisou que hoje não vai conseguir ir.")
	dismiss()


func _visit() -> void:
	var e: Employee = sim.by_id[sim.visit.guest]
	_build("visit", e.nome, sim.visit._intro)
	var opts := GridContainer.new()
	opts.columns = 3
	_root.add_child(opts)
	opts.add_theme_constant_override("h_separation", 9)
	for key in sim.visit.topics():
		_add(opts, "Visit_" + key, sim.visit.data.topics[key][0], _choose.bind(key))
	_add(opts, "Visit_chat", "Conversar por texto", _chat)


func _choose(key: String) -> void:
	if sim.visit.choose(key):
		_mode = ""
		_hide_page()
		hud.set_speed(1)


func _chat() -> void:
	var id := sim.visit.guest
	sim.visit.finish(true)
	_hide_page()
	_mode = ""
	game._open_chat(id)


func dismiss() -> void:
	if _mode == "visit":
		sim.visit.finish()
	_mode = ""
	_hide_page()


func step(blocked: bool) -> void:
	if _last_guest != sim.visit.guest:
		_last_guest = sim.visit.guest
		if _last_guest != "":
			var e: Employee = sim.by_id[_last_guest]
			game.rig.frame_group(e.slot.pos)
	if _mode == "visit" and sim.visit.phase != "choose":
		dismiss()
	if _mode == "dinner" and (sim.day_over or not sim.ai.dinner.available()):
		dismiss()
	if sim.visit.phase == "choose" and not page.visible and not blocked:
		_visit()
	var letter := sim.ai.dinner.invitation
	ticket.visible = not blocked and not page.visible and not sim.day_over and not game.lift.is_offsite() and not game.lift.blocks_world() and not game.story.active and not game.structure_panel.is_open() and not hud._panel.visible and not hud._team.visible and sim.boss.task.is_empty() and letter.get("state") in ["pending","accepted"] and sim.ai.dinner.available()
	if ticket.visible:
		ticket.text = ("Jantar confirmado   /   " if letter.state == "accepted" else "Convite para jantar   /   ") + str(letter.host_name)
		ticket.tooltip_text = letter.text
	# Apenas o texto da notícia do convite em aberto é um atalho.
	# O título e a seta mantêm acesso ao histórico.
	var headline := hud._headline
	var shortcut: bool = ticket.visible and headline.text == letter.get("notice")
	headline.mouse_filter = Control.MOUSE_FILTER_STOP if shortcut else Control.MOUSE_FILTER_IGNORE
	headline.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if shortcut else Control.CURSOR_ARROW
	headline.tooltip_text = "Ver convite para jantar" if shortcut else ""


func _news_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		hud._headline.accept_event()
		_open_invite()


func _input(event: InputEvent) -> void:
	if page.visible and event.is_action_pressed("ui_cancel"):
		dismiss()
		get_viewport().set_input_as_handled()
