extends ColorRect
## Modal do menu inicial. Até confirmar, inclusive ao trocar de perfil ou
## restaurar, só mexe em rascunhos, nunca em DB.config nem no checkpoint.

const Profile = preload("res://scripts/actors/bastos_profile.gd")
const Preview = preload("res://scripts/ui/bastos_preview.gd")
const INK := Color("#101921")
const SURFACE := Color("#1b2a34")
const FG := Color("#f4f2ea")
const MUTED := Color("#abc1c7")
const ACCENT := Color("#ff805d")
const COLD := Color("#8ddbcc")
const VIEWS := ["Corpo", "Tronco", "Rosto"]

var profile := Profile.new()
var preview := Preview.new()
var controls := {}
var _base: Dictionary
var _fields := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _tabs: Array[Button] = []
var _slots: Array[Button] = []
var _views: Array[Button] = []
var _group := 0
var _caption: Label
var _status: Label
var _summary: Label
var _save: Button
var _heading: Label
var _closed := false


func _ready() -> void:
	name = "CriadorBastos"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = INK
	theme = Theme.new()
	theme.default_font = load("res://assets/fonts/Barlow-SemiBold.ttf")
	theme.default_font_size = 22
	_base = DB.cfg("jogador.aparencia", {}).duplicate(true)
	profile.read()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 40 if edge in ["top", "bottom"] else 60)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	margin.add_child(column)

	var top := _row(column, 16)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(identity)
	_label(identity, "MARÉ ALTA    /    PERFIL DO PROTAGONISTA", 20, COLD)
	_caption = _label(identity, "", 52, FG)
	_caption.add_theme_font_override("font", load("res://assets/fonts/BarlowCondensed-Bold.ttf"))
	for i in Profile.COUNT:
		_slots.append(_button(top, "Perfil %02d" % (i + 1), _select_slot.bind(i)))

	var body := _row(column, 26)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 252
	nav.add_theme_constant_override("separation", 8)
	body.add_child(nav)
	for i in profile.groups.size():
		var title: String = profile.groups[i]["nome"]
		var tab := _button(nav, "%02d    %s" % [i + 1, title], _select_tab.bind(i))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_tabs.append(tab)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 762
	panel.add_theme_stylebox_override("panel", _style(SURFACE, 26))
	body.add_child(panel)
	var area := VBoxContainer.new()
	area.add_theme_constant_override("separation", 16)
	panel.add_child(area)
	var header := _row(area, 18)
	_heading = _label(header, "", 32, FG)
	_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(header, "Restaurar seção", _reset_group)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	area.add_child(_scroll)
	_fields.size_flags_horizontal = SIZE_EXPAND_FILL
	_fields.add_theme_constant_override("separation", 10)
	_scroll.add_child(_fields)

	var studio := VBoxContainer.new()
	studio.add_theme_constant_override("separation", 14)
	studio.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(studio)
	var line := _row(studio, 8)
	_summary = _label(line, "", 22, FG)
	_summary.size_flags_horizontal = SIZE_EXPAND_FILL
	_status = _label(line, "", 20, COLD)
	preview.size_flags_vertical = SIZE_EXPAND_FILL
	preview.busy_changed.connect(_progress)
	preview.tooltip_text = "Arraste para girar a prévia"
	studio.add_child(preview)
	var toolbar := _row(studio, 10)
	var left := _button(toolbar, "↶", preview.turn.bind(-PI / 6))
	left.tooltip_text = "Girar para a esquerda"
	for i in VIEWS.size():
		var b := _button(toolbar, VIEWS[i], _view.bind(i))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_views.append(b)
	var right := _button(toolbar, "↷", preview.turn.bind(PI / 6))
	right.tooltip_text = "Girar para a direita"

	var bottom := _row(column, 16)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	bottom.add_child(notes)
	_label(notes, "Arraste para girar. O perfil escolhido vale para Maré Alta e Mundo Livre.", 21, MUTED)
	_label(notes, "Salvar grava os três perfis. Cancelar descarta todas as alterações.", 21, MUTED)
	_button(bottom, "Restaurar perfil", _reset_slot)
	_button(bottom, "Cancelar", cancel)
	_save = _button(bottom, "", confirm)
	_mark(_save, true)
	_select_slot(profile.active)
	_tabs[0].grab_focus()


func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _label(parent: Control, text: String, fs: int, tint: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", tint)
	parent.add_child(l)
	return l


func _style(tint: Color, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(8)
	box.set_content_margin_all(pad)
	return box


func _button(parent: Control, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(62, 54)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	_mark(b, false)
	parent.add_child(b)
	return b


func _mark(b: Button, active: bool) -> void:
	var fg := INK if active else FG
	var bg := ACCENT if active else Color("#263944")
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fg)
	b.add_theme_stylebox_override("normal", _style(bg, 12))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.12), 12))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.12), 12))


func _select_slot(i: int) -> void:
	profile.active = i
	for n in Profile.COUNT:
		_mark(_slots[n], i == n)
	_save.text = "Salvar e usar perfil %02d" % (i + 1)
	_select_tab(_group)


func _select_tab(i: int) -> void:
	_group = i
	for n in _tabs.size():
		_mark(_tabs[n], i == n)
	var group: Dictionary = profile.groups[i]
	_heading.text = group["nome"]
	for child in _fields.get_children():
		_fields.remove_child(child)
		child.queue_free()
	controls.clear()
	var values := profile.values(_base)
	for spec: Array in group["campos"]:
		var key: String = spec[0]
		if (key == "barba" and values["sexo"] == "f") or (key == "corpo.busto" and values["sexo"] != "f"):
			continue
		_field(spec, values[key])
	if controls.has("chapeu") or controls.has("cabelo"):
		_label(_fields, "O chapéu recolhe o cabelo. Tire-o para ver o corte.", 20, MUTED)
	if controls.has("estampa_blusa.tipo"):
		_label(_fields, "A chave de Ciro vai no passador ou fica guardada.", 20, MUTED)
	_scroll.scroll_vertical = 0
	_view(group["vista"])
	_refresh()


func _field(spec: Array, value: Variant) -> void:
	var key: String = spec[0]
	var rule: Variant = spec[2] if spec.size() > 2 else Profile.GENE
	var row := _row(_fields, 12)
	row.custom_minimum_size.y = 47
	var title := _label(row, spec[1], 22, FG)
	title.custom_minimum_size.x = 274
	var widget: Control
	var suffix: Label
	if rule is Array:
		var slider := HSlider.new()
		slider.min_value = rule[0]
		slider.max_value = rule[1]
		slider.step = rule[2]
		slider.scrollable = false
		slider.value = value
		slider.add_theme_stylebox_override("grabber_area", _style(COLD, 4))
		slider.add_theme_stylebox_override("slider", _style(INK, 4))
		suffix = _label(row, _number(key, value), 21, COLD)
		suffix.custom_minimum_size.x = 82
		suffix.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(func(v: float) -> void:
			suffix.text = _number(key, v)
			_change(key, v))
		widget = slider
	elif rule is Dictionary:
		var choice := OptionButton.new()
		for id: String in rule:
			choice.add_item(rule[id])
			choice.set_item_metadata(choice.item_count - 1, id)
		choice.select(maxi(0, rule.keys().find(value)))
		choice.item_selected.connect(func(index: int) -> void:
			_change(key, choice.get_item_metadata(index)))
		widget = choice
	elif rule == "nome":
		var line := LineEdit.new()
		line.max_length = 24
		line.placeholder_text = "Primeiro nome"
		line.text = value
		line.text_changed.connect(func(v: String) -> void: _change(key, v))
		suffix = _label(row, "Bastos", 22, COLD)
		widget = line
	elif rule == "cor":
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.color = Color.html(value)
		picker.custom_minimum_size.y = 38
		picker.color_changed.connect(func(c: Color) -> void: _change(key, "#" + c.to_html(false)))
		widget = picker
		_palette(picker, key)
	else:
		var check := CheckButton.new()
		check.button_pressed = bool(value)
		check.toggled.connect(func(v: bool) -> void: _change(key, v))
		widget = check
	widget.tooltip_text = spec[1]
	widget.size_flags_horizontal = SIZE_EXPAND_FILL
	widget.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(widget)
	if suffix:
		row.move_child(suffix, -1)
	controls[key] = widget


func _palette(button: ColorPickerButton, key: String) -> void:
	var colors: Array = []
	if key in ["pele", "cabelo_cor"]:
		colors = DB.looks[key]
	elif key in ["rosto.olhos_cor", "rosto.olho_d_cor"]:
		colors = DB.anatomy["olhos"]["cores"].values()
	else:
		colors = DB.looks["detalhes"]["cores_armacao" if key == "cor_armacao" else "acentos"]
	# Paleta local: não altera os favoritos globais do seletor de cores.
	for hex: String in colors:
		button.get_picker().add_preset(Color.html(hex))


func _number(key: String, value: float) -> String:
	match key:
		"altura": return "%.2f m" % value
		"idade": return "%d anos" % int(value)
		"estampa_blusa.escala": return "%.2f ×" % value
		_: return str(roundi(value * 100))


func _change(key: String, value: Variant) -> void:
	profile.slots[profile.active][key] = value
	if key == "cabelo" and not profile.slots[profile.active].has("textura"):
		var pick: OptionButton = controls["textura"]
		var texture := Anatomy.texture_of({"cabelo": value})
		for i in pick.item_count:
			if pick.get_item_metadata(i) == texture:
				pick.select(i)
	_refresh(key != "prenome")


func _view(i: int) -> void:
	for n in _views.size():
		_mark(_views[n], n == i)
	preview.switch_view(i)


func _refresh(redraw := true) -> void:
	var looks := profile.compose(_base)
	_caption.text = looks.get("nome", "Bastos")
	_summary.text = "%d anos   /   %.2f m" % [int(looks.get("idade", 31)), float(looks.get("altura", 1.79))]
	if redraw:
		preview.dress(looks)


func _progress(busy: bool) -> void:
	_status.text = "Atualizando…" if busy else "Prévia 3D"


func _reset_group() -> void:
	for spec: Array in profile.groups[_group]["campos"]:
		profile.slots[profile.active].erase(spec[0])
	_select_tab(_group)


func _reset_slot() -> void:
	profile.slots[profile.active].clear()
	_select_tab(_group)


func confirm() -> void:
	if _closed:
		return
	if profile.save() != OK:
		_status.text = "Não foi possível salvar. Tente novamente."
		return
	cancel()


func cancel() -> void:
	_closed = true
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		cancel()
		accept_event()
