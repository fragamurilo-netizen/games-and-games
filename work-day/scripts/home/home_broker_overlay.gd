extends Control
## Transparent immobilizing interaction layer; it only requests changes, never writes save data.
signal purchase_requested(id: String)
signal close_requested

var choice_buttons: Dictionary = {}
var approve: Button
var close_button: Button
var _rows: Dictionary = {}
var _hint: Label
var _balance: Label
var _slot := ""

func setup(listings: Array, cash: String, evening: bool) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.035, 0.046, 0.065, 0.65)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 610
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#202533")
	bg.content_margin_top = 24
	bg.content_margin_bottom = 24
	bg.content_margin_right = 25
	bg.content_margin_left = 25
	bg.set_corner_radius_all(11)
	panel.add_theme_stylebox_override("panel", bg)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 9)
	panel.add_child(list)
	_label(list, "Corretora do bairro", 30)
	_balance = _label(list, "Saldo pessoal: " + cash, 20)
	for row: Dictionary in listings:
		var offer_id := str(row.id)
		if row.available:
			_rows[offer_id] = row.duplicate()
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 20)
		list.add_child(line)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(col)
		_label(col, "%s  ·  %s" % [row.label, _format_cash(int(row.price_cents))] if not row.owned else "%s  ·  Já é sua" % row.label, 22)
		_label(col, str(row.get("description", "")), 16)
		var pick := Button.new()
		pick.custom_minimum_size.x = 136
		pick.disabled = not row.affordable or not evening
		pick.text = "Selecionar" if not pick.disabled else ("Adquirida" if row.owned else ("Fora do horário" if row.available and not evening else ("Saldo insuficiente" if row.available else "Indisponível")))
		if not pick.disabled:
			pick.pressed.connect(func() -> void: _select(offer_id))
		line.add_child(pick)
		choice_buttons[offer_id] = pick
	_hint = _label(list, "A compra usa apenas o seu saldo pessoal.", 17)
	_hint.custom_minimum_size.y = 38
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 15)
	list.add_child(buttons)
	close_button = Button.new()
	close_button.text = "Fechar  Esc"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	buttons.add_child(close_button)
	approve = Button.new()
	approve.text = "Comprar e mudar"
	approve.disabled = true
	approve.pressed.connect(_confirm)
	buttons.add_child(approve)
	close_button.grab_focus()

func _select(id: String) -> void:
	if not _rows.has(id):
		return
	_slot = id
	var chosen: Dictionary = _rows[id]
	_hint.text = "%s do seu saldo. Você muda agora para %s." % [_format_cash(int(chosen.price_cents)), chosen.label]
	approve.disabled = not chosen.affordable

func _confirm() -> void:
	if not approve.disabled and _rows.has(_slot):
		purchase_requested.emit(_slot)

func show_problem(text: String) -> void:
	_hint.text = text

func _label(target: Control, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	target.add_child(label)
	return label

func _format_cash(cents: int) -> String:
	var whole := str(cents / 100)
	var with_points := ""
	while whole.length() > 3:
		with_points = "." + whole.right(3) + with_points
		whole = whole.substr(0, whole.length() - 3)
	return "R$ %s%s,%02d" % [whole, with_points, cents % 100]
