extends CenterContainer
## Prévia do mesmo corpo e das mesmas roupas que o jogador usa na partida.
## Um trabalho por vez, aproveitando só a escolha mais recente dos controles.

signal confirmed(options: Dictionary)
signal canceled

const UI := preload("res://scripts/ui/aurora.gd")
const Appearance := preload("res://scripts/ui/creator_appearance.gd")
const HISTORY := 48
const VIEW_HEIGHT := 2.28
const EYE_HEIGHT := 1.02

var model := Appearance.new()
var config: Dictionary
var looks: Dictionary
var _starting: Dictionary
var _mode: OptionButton
var _description: Label
var _name: LineEdit
var _preview := preload("res://scripts/ui/fitting_room.gd").new()
var _figure: Node3D
var _head := false
var _angle := -0.22
var _job: HumanBuilder.BuildJob
var _delay := 0.0
var _dirty := true
var _accepting := false
var _go: Button
var _status: Label
var _zoom: Button
var _stage: Studio

var _panels := []
var _tabs := []
var _pages := []
var _sections := []
var _active := 0
var _widgets := {}
var _undo_button: Button
var _redo_button: Button
var _before := []
var _after := []
var _last_key := ""
var _last_time := 0
var _slots := []
var _overwrite := -1
var _notice: Label
var _syncing := false
var _current_mode := 0
var _current_name := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	config = model.config
	_starting = model.initial
	looks = _starting.duplicate(true)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.panel(20, UI.PANEL, UI.EDGE, 36, 28))
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 38)
	card.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	row.add_child(left)
	left.add_child(UI.brand("COSTA VERDE     /     NOVO JOGO", 46))
	_studio(left)
	var right := VBoxContainer.new()
	row.add_child(right)
	right.custom_minimum_size.x = 932
	right.add_theme_constant_override("separation", 12)
	_header(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	right.add_child(tabs)
	var editor := PanelContainer.new()
	editor.custom_minimum_size = Vector2(932, 532)
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.add_theme_stylebox_override("panel", UI.tile(UI.INK, UI.EDGE, 20, 16))
	right.add_child(editor)
	for title: String in config.secoes.keys() + ["Modelos"]:
		var tab := _tab(tabs, title, _switch.bind(_tabs.size()))
		_tabs.append(tab)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 10)
		editor.add_child(column)
		_panels.append(column)
		if config.secoes.has(title):
			_section(column, config.secoes[title])
		else:
			_presets(column)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	right.add_child(buttons)
	buttons.add_child(UI.button("Voltar", _back))
	buttons.add_child(UI.button("Restaurar original", _restore))
	_go = UI.button("Começar", _confirm, true)
	_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_go)
	_sync()
	_switch(0)
	_name.grab_focus.call_deferred()


func _header(parent: Control) -> void:
	var title := HBoxContainer.new()
	parent.add_child(title)
	var heading := UI.label("SEU PERSONAGEM", UI.HEAD, 48)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(heading)
	title.add_child(UI.button("Sortear tudo", _shuffle.bind(true)))
	_undo_button = UI.button("Desfazer", _history.bind(false))
	_redo_button = UI.button("Refazer", _history.bind(true))
	_undo_button.tooltip_text = "Ctrl + Z"
	_redo_button.tooltip_text = "Ctrl + Y"
	for action: Button in [_undo_button, _redo_button]:
		action.add_theme_stylebox_override("disabled", UI.tile(UI.INK))
		action.add_theme_color_override("font_disabled_color", Color("849dad"))
	title.add_child(_undo_button)
	title.add_child(_redo_button)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	parent.add_child(info)
	info.add_child(UI.label("Nome", UI.BODY, 22, UI.DIM))
	_name = LineEdit.new()
	_name.placeholder_text = "Como quer ser chamado?"
	_name.max_length = 24
	_name.add_theme_stylebox_override("normal", UI.tile(UI.TILE))
	_name.add_theme_stylebox_override("focus", UI.focus_ring())
	_name.add_theme_color_override("font_color", UI.TXT)
	_name.add_theme_color_override("font_placeholder_color", UI.DIM)
	_name.add_theme_color_override("caret_color", UI.TEAL)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(_edit_name)
	info.add_child(_name)
	info.add_child(UI.label("Modo de jogo", UI.BODY, 22, UI.DIM))
	_mode = OptionButton.new()
	_mode.custom_minimum_size = Vector2(214, 48)
	for line: String in config.modos:
		_mode.add_item(line)
	info.add_child(_mode)
	_mode.item_selected.connect(_edit_mode)
	_description = UI.label(config.descricao[0], UI.BODY, 21, UI.TEAL)
	parent.add_child(_description)


func _tab(parent: Control, caption: String, action: Callable, small := false) -> Button:
	var tab := UI.button(caption, action)
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.toggle_mode = true
	tab.custom_minimum_size.y = 44 if small else 52
	tab.add_theme_font_override("font", UI.MED)
	tab.add_theme_font_size_override("font_size", 23 if small else 27)
	for state: String in ["pressed", "hover_pressed"]:
		tab.add_theme_stylebox_override(state, UI.tile(UI.TEAL, UI.TEAL))
		tab.add_theme_color_override("font_" + state + "_color", UI.INK)
	parent.add_child(tab)
	return tab


func _section(parent: Control, pages: Dictionary) -> void:
	var section := _pages.size()
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	parent.add_child(nav)
	var group := []
	for title: String in pages:
		var button := _tab(nav, title, _select_page.bind(section, group.size()), true)
		var column := VBoxContainer.new()
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 7)
		parent.add_child(column)
		var data: Dictionary = pages[title]
		if data.campos.has("blusa"):
			_outfits(column)
		for key: String in data.campos:
			_control(column, data.campos[key], key)
		var tip := UI.label(data.dica, UI.BODY, 20, UI.DIM)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tip.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		column.add_child(tip)
		group.append({"button": button, "column": column, "keys": data.campos.keys()})
	var dice := UI.button("Sortear", _shuffle.bind(false))
	dice.custom_minimum_size.y = 44
	dice.tooltip_text = "Sortear só os ajustes desta página"
	nav.add_child(dice)
	_pages.append(group)
	_sections.append(0)
	_select_page(section, 0)


func _select_page(section: int, page: int) -> void:
	_sections[section] = page
	for j in _pages[section].size():
		var entry: Dictionary = _pages[section][j]
		entry.button.set_pressed_no_signal(j == page)
		entry.column.visible = j == page
	if section == _active:
		_head = section == 1 or (section == 2 and page == 0)
		_frame()


func _switch(i: int) -> void:
	_active = i
	for j in _panels.size():
		_panels[j].visible = i == j
		_tabs[j].set_pressed_no_signal(i == j)
	if i < _pages.size():
		_select_page(i, _sections[i])
		_overwrite = -1
	else:
		_head = false
		_frame()
		_refresh_slots()


func _control(parent: Control, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 42
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var label := UI.label(title, UI.BODY, 22)
	label.custom_minimum_size.x = 250
	row.add_child(label)
	var entry := {"row": row}
	_widgets[key] = entry
	if model.options.has(key):
		var choice := OptionButton.new()
		var items: Dictionary = model.options[key]
		for k: String in items:
			choice.add_item(items[k])
		choice.item_selected.connect(func(i: int) -> void: _update(key, items.keys()[i]))
		entry.input = choice
	elif key == "heterocromia":
		var check := CheckButton.new()
		check.text = "Uma cor para cada olho"
		check.toggled.connect(func(on: bool) -> void: _update(key, on))
		entry.input = check
	elif model.palettes.has(key):
		_palette(entry, key, title)
	else:
		var slider := HSlider.new()
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.tooltip_text = "Clique com o botão direito para restaurar este ajuste."
		slider.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_last_key = ""
				_update(key, model.value(_starting, key)))
		var limits := model.limits(key, _current_mode)
		slider.min_value = limits[0]
		slider.max_value = limits[1]
		slider.step = limits[2]
		slider.scrollable = false
		slider.value_changed.connect(func(v: float) -> void: _update(key, v))
		slider.drag_ended.connect(func(_changed: bool) -> void: _last_key = "")
		entry.input = slider
		entry.label = UI.label("", UI.BODY, 22, UI.TEAL)
		entry.label.custom_minimum_size.x = 106
		entry.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	entry.input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(entry.input)
	if entry.has("label"):
		row.add_child(entry.label)


func _outfits(column: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var label := UI.label("Conjunto completo", UI.BODY, 22, UI.TEAL)
	label.custom_minimum_size.x = 250
	row.add_child(label)
	var choice := OptionButton.new()
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.add_item("Escolher por ocasião…")
	choice.set_item_disabled(0, true)
	var catalog: Dictionary = model.wardrobe.catalog.conjuntos
	for outfit: Dictionary in catalog.values():
		choice.add_item(outfit.nome)
	choice.select(0)
	choice.item_selected.connect(func(i: int) -> void:
		_remember()
		model.outfit(looks, catalog.keys()[i - 1])
		choice.select(0)
		_changed())
	row.add_child(choice)


func _palette(entry: Dictionary, key: String, title: String) -> void:
	var palette := HBoxContainer.new()
	palette.add_theme_constant_override("separation", 4)
	entry.input = palette
	entry.swatches = {}
	for tone: String in model.palettes[key]:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(31, 34)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
			var style := UI.tile(Color(tone), UI.TXT if state != "normal" else UI.EDGE, 0, 0)
			style.set_border_width_all(3 if state != "normal" else 1)
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(_update.bind(key, tone))
		b.tooltip_text = title + " · " + str(model.wardrobe.catalog.cores.get(tone, tone))
		palette.add_child(b)
		entry.swatches[tone.to_lower()] = b
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(55, 38)
	picker.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	picker.tooltip_text = "Personalizar " + title.to_lower()
	picker.color_changed.connect(func(c: Color) -> void: _update(key, "#" + c.to_html(false)))
	entry.picker = picker
	palette.add_child(picker)


func _format(key: String, v: float) -> String:
	match key:
		"idade": return "%d anos" % roundi(v)
		"altura": return "%d cm" % roundi(v * 100)
		"peso_kg": return ("%.1f kg" % v).replace(".", ",")
	var number := roundi(v * 100)
	return ("+" if number > 0 and not config.limites.has(key) else "") + str(number)


func _sync() -> void:
	_syncing = true
	_mode.select(_current_mode)
	_description.text = config.descricao[_current_mode]
	var age: Array = config.idades[_current_mode]
	var slider: HSlider = _widgets.idade.input
	slider.min_value = age[0]
	slider.max_value = age[1]
	var dress: bool = DB.clothes.pecas[looks.blusa].has("saia")
	for key: String in _widgets:
		var entry: Dictionary = _widgets[key]
		var value = model.value(looks, key)
		match key:
			"olho_direito": entry.row.visible = looks.heterocromia
			"cor_oculos": entry.row.visible = looks.oculos != ""
			"calca", "cor_calca", "estampa_calca": entry.row.visible = not dress
			"barba": entry.row.visible = looks.sexo == "m"
		if entry.has("label"):
			entry.input.set_value_no_signal(value)
			entry.label.text = _format(key, value)
		elif entry.has("swatches"):
			for tone: String in entry.swatches:
				entry.swatches[tone].set_pressed_no_signal(tone == value.to_lower())
			entry.picker.color = Color(value)
		elif key == "heterocromia":
			entry.input.set_pressed_no_signal(value)
		else:
			entry.input.select(model.options[key].keys().find(value))
	_syncing = false
	_undo_button.disabled = _before.is_empty()
	_redo_button.disabled = _after.is_empty()
	_status.text = _measurements(looks)
	_overwrite = -1
	if _active == _pages.size():
		_refresh_slots()


func _measurements(p: Dictionary) -> String:
	return "%d anos    ·    %d cm    ·    %s" % [p.idade, roundi(p.altura * 100), _format("peso_kg", p.peso_kg)]


func _snapshot() -> Dictionary:
	return {"nome": _current_name, "modo": _current_mode, "aparencia": looks.duplicate(true)}


func _remember(key := "") -> void:
	var now := Time.get_ticks_msec()
	if key.is_empty() or key != _last_key or now - _last_time > 800:
		_before.append(_snapshot())
		if _before.size() > HISTORY:
			_before.pop_front()
	_after.clear()
	_last_key = key
	_last_time = now


func _history(redo: bool) -> void:
	var source := _after if redo else _before
	var target := _before if redo else _after
	if source.is_empty() or _accepting:
		return
	target.append(_snapshot())
	_apply(source.pop_back())


func _apply(data: Dictionary) -> void:
	_last_key = ""
	_current_mode = data.modo
	_current_name = data.nome
	_name.text = data.nome
	looks = data.aparencia.duplicate(true)
	_changed()


func _restore() -> void:
	_remember()
	looks = _starting.duplicate(true)
	_changed()


func _edit_name(value: String) -> void:
	if _accepting or _syncing:
		return
	_remember("nome")
	_current_name = value
	_undo_button.disabled = false
	_redo_button.disabled = true


func _edit_mode(i: int) -> void:
	if _accepting or i == _current_mode:
		return
	_remember()
	_current_mode = i
	var age: Array = config.idades[i]
	looks.idade = clampi(looks.idade, age[0], age[1])
	_changed()


func _shuffle(all: bool) -> void:
	_remember()
	var keys: Array = model.fields if all else _pages[_active][_sections[_active]].keys
	model.shuffle(looks, _current_mode, keys)
	_changed()


func _update(key: String, v: Variant) -> void:
	if _syncing or _accepting:
		return
	var entry: Dictionary = _widgets[key]
	if entry.has("label"):
		var span := model.limits(key, _current_mode)
		v = clampf(v, span[0], span[1])
		if key == "idade":
			v = roundi(v)
	_remember(key if entry.has("label") or entry.has("picker") else "")
	model.change(looks, key, v)
	_changed()


func _changed() -> void:
	_dirty = true
	_delay = 0.075
	_sync()


func _presets(parent: Control) -> void:
	parent.add_child(UI.label("MEUS MODELOS", UI.HEAD, 33, UI.TEAL))
	parent.add_child(UI.label("Salve nome, modo e aparência para usar em um novo jogo.", UI.BODY, 21, UI.DIM))
	for i in Appearance.SLOTS:
		parent.add_child(UI.rule())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		parent.add_child(row)
		var order := UI.label("%02d" % (i + 1), UI.HEAD, 35, UI.TEAL)
		row.add_child(order)
		var info := UI.label("", UI.BODY, 22)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(info)
		var save := UI.button("Salvar", _store.bind(i))
		var restore := UI.button("Usar", _load_slot.bind(i))
		restore.add_theme_stylebox_override("disabled", UI.tile(UI.INK))
		restore.add_theme_color_override("font_disabled_color", Color("849dad"))
		for b: Button in [save, restore]:
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
		_slots.append({"label": info, "save": save, "restore": restore, "data": {}})
	_notice = UI.label("", UI.BODY, 21, UI.GOLD)
	parent.add_child(_notice)


func _refresh_slots(message := "Os modelos ficam separados das partidas salvas.") -> void:
	for i in _slots.size():
		var row: Dictionary = _slots[i]
		var record := model.read_slot(i)
		row.data = record
		row.restore.disabled = record.is_empty()
		row.save.text = "Salvar"
		row.label.text = "Modelo vazio"
		if not record.is_empty():
			row.save.text = "Confirmar" if _overwrite == i else "Substituir"
			var title: String = record.nome if record.nome != "" else "Bastos"
			row.label.text = "%s    ·    %s\n%s" % [title, config.modos[record.modo], _measurements(record.aparencia)]
	_notice.text = message


func _store(index: int) -> void:
	if not _slots[index].data.is_empty() and _overwrite != index:
		_overwrite = index
		_refresh_slots("Clique em Confirmar para substituir o modelo %02d." % (index + 1))
		return
	var ok := model.save_slot(index, looks, _name.text, _current_mode)
	_overwrite = -1
	_refresh_slots("Modelo %02d salvo." % (index + 1) if ok else "Não foi possível salvar o modelo.")


func _load_slot(index: int) -> void:
	var data: Dictionary = _slots[index].data
	if not data.is_empty():
		_remember()
		_apply(data)
		_notice.text = "Modelo %02d aplicado. Use Desfazer para recuperar o anterior." % (index + 1)


func _studio(parent: Control) -> void:
	var image := _preview.mount(parent, Vector2i(548, 684))
	# Superamostragem só na prévia estática. O jogo mantém a resolução escolhida.
	_preview.size = Vector2i(822, 1026)
	_preview.transparent_bg = true
	_stage = Studio.new()
	_stage.show_behind_parent = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for child in _preview.get_children():
		if child is DirectionalLight3D and child.light_energy > 1.0:
			child.light_energy = 1.02
			child.light_color = Color("fff3eb")
	image.mouse_filter = Control.MOUSE_FILTER_STOP
	image.mouse_default_cursor_shape = Control.CURSOR_DRAG
	image.tooltip_text = "Arraste para girar ou clique duas vezes para mudar o enquadramento."
	image.gui_input.connect(_spin)
	_status = UI.label("Preparando…", UI.BODY, 23, UI.TEAL)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(_status)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	parent.add_child(controls)
	controls.add_child(UI.button("Girar à esquerda", _turn.bind(-0.52)))
	_zoom = UI.button("Rosto", _magnify)
	_zoom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_zoom)
	controls.add_child(UI.button("Girar à direita", _turn.bind(0.52)))


func _spin(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn(event.relative.x * 0.012)
	if event is InputEventMouseButton and event.pressed:
		if event.double_click:
			_magnify()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_head = event.button_index == MOUSE_BUTTON_WHEEL_UP
			_frame()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_angle = 0
			_frame()


func _magnify() -> void:
	_head = not _head
	_frame()


func _turn(amount: float) -> void:
	_angle += amount
	_frame()


func _frame() -> void:
	_zoom.text = "Corpo" if _head else "Rosto"
	_stage.head = _head
	_stage.height = looks.altura
	_stage.queue_redraw()
	_preview.frame(looks, _angle, _head)
	if _figure and _head:
		var lens := _preview.get_camera_3d()
		lens.size *= 0.87
	elif _figure:
		# A câmera não acompanha a altura, para que crescer seja visível.
		var camera := _preview.get_camera_3d()
		camera.size = VIEW_HEIGHT
		camera.position.y = EYE_HEIGHT


func _process(delta: float) -> void:
	if _job:
		if not _job.done():
			return
		if _dirty:
			_job.drop()
		else:
			_figure = _preview.dress(_job)
			_frame()
		_job = null
	_delay -= delta
	if _dirty and _delay <= 0.0:
		_job = HumanBuilder.start(model.dressed(looks))
		_dirty = false


func _back() -> void:
	if not _accepting:
		canceled.emit()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
	elif ev is InputEventKey and ev.pressed and ev.is_command_or_control_pressed():
		if ev.keycode in [KEY_Z, KEY_Y]:
			get_viewport().set_input_as_handled()
			_history(ev.keycode == KEY_Y or ev.shift_pressed)


func _confirm() -> void:
	if _accepting:
		return
	_accepting = true
	_go.disabled = true
	_go.text = "Preparando…"
	get_child(0).mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	get_child(0).focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	while _dirty or _job:
		await get_tree().process_frame
	var profile := {"nome": _name.text.strip_edges(), "aparencia": model.dressed(looks)}
	if looks != _starting and DisplayServer.get_name() != "headless":
		# Um retrato da própria malha evita mostrar a ficha original nas falas.
		_angle = -0.22
		_head = true
		_preview.transparent_bg = false
		_frame()
		await RenderingServer.frame_post_draw
		var image := _preview.get_texture().get_image()
		var width := image.get_width()
		var portrait := image.get_region(Rect2i(0, (image.get_height() - width) >> 1, width, width))
		portrait.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		profile["retrato"] = Marshalls.raw_to_base64(portrait.save_png_to_buffer())
	confirmed.emit({"perfil": profile, "vida_livre": _mode.selected == 1})


func _exit_tree() -> void:
	if _job:
		_job.drop()
		_job = null


## A régua usa a mesma escala da câmera ortogonal. O fundo só redesenha
## quando o usuário muda o corpo ou a vista.
class Studio extends Control:
	var head := false
	var height := 1.75
	var backdrop := GradientTexture2D.new()

	func _init() -> void:
		backdrop.width = 256
		backdrop.height = 256
		backdrop.fill = GradientTexture2D.FILL_RADIAL
		backdrop.fill_from = Vector2(0.47, 0.40)
		backdrop.fill_to = Vector2(1.0, 0.99)
		backdrop.gradient = Gradient.new()
		backdrop.gradient.colors = PackedColorArray([Color("3b6172"), Color("102133")])

	func _draw() -> void:
		draw_texture_rect(backdrop, Rect2(Vector2.ZERO, size), false)
		if head:
			return
		var pixels := size.y / VIEW_HEIGHT
		var ground := size.y * 0.5 + (EYE_HEIGHT + 0.018) * pixels
		var accent := ground - height * pixels
		draw_set_transform(Vector2(size.x * 0.5, ground), 0.0, Vector2(1.0, 0.145))
		for i in 10:
			draw_circle(Vector2.ZERO, 74 + 8 * i, Color("0717271c"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		for cm in range(10, 201, 5):
			var y := ground - cm * 0.01 * pixels
			var major := cm % 25 == 0
			draw_line(Vector2(22, y), Vector2(48 if major else 35, y), Color("a1ced184"), 2, true)
			if major:
				draw_string(UI.MED, Vector2(56, y + 6), str(cm), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.DIM)
		draw_line(Vector2(14, accent), Vector2(48, accent), UI.TEAL, 3, true)
		draw_circle(Vector2(14, accent), 4, UI.TEAL, true, -1, true)
