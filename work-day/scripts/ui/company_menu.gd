extends Control
## Seleção de empresa. A ficha de contratação e a vista do andar mudam juntas.
signal start_requested(company: String)
signal edit_requested(company: String)
signal profile_changed(sex: String)

const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const TITLE := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const TYPE := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const BODY := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const PAPER := Color("f4ecd6")
const INK := Color("10282d")
const GOLD := Color("ffbf44")
const RED := Color("ff633d")
const MINT := Color("94d9c9")
const MUTED := Color("a5bdbb")
const BACK := preload("res://assets/shaders/menu_photo.gdshader")

var busy := false
var _choice := -1
var _sheet := Control.new()
var _photo := TextureRect.new()
var _companies: Array = []
var _names: Array[Button] = []
var _offers: Array[PanelContainer] = []
var _images: Array[Texture2D] = []
var _options := PanelContainer.new()
var _edit: Button
var _gear: Button
var _status: Label
var _bar: ProgressBar
var _transition: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_photo)
	_photo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var material_ := ShaderMaterial.new()
	material_.shader = BACK
	_photo.material = material_
	add_child(_sheet)
	_sheet.set_anchors_preset(PRESET_CENTER)
	_sheet.position = (size - Vector2(1920, 1080)) * 0.5
	_sheet.size = Vector2(1920, 1080)
	_sheet.draw.connect(_draw_brand)
	_companies = DB.companies.values()
	_text(_sheet, "ESCOLHA SUA EMPRESA", Rect2(95, 287, 600, 40), 21, MINT, TYPE)
	for i in _companies.size():
		var company: Dictionary = _companies[i]
		_images.append(load("res://assets/menu/%s.webp" % company.id))
		_company(company, i)
		_offer(company, i)
	_controls()
	_preferences()
	_select(0, false)


func _text(parent: Control, value: String, rect: Rect2, px: int, tint: Color, font: Font = BODY) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _button(parent: Control, caption: String, rect: Rect2, px: int, font: Font = BODY) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	b.text = caption
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", px)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.add_theme_color_override("font_" + (state + "_" if state != "normal" else "") + "color", PAPER if state == "normal" else GOLD)
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b


func _draw_brand() -> void:
	var c := _sheet
	# Letreiro em duas cores com sombra deslocada.
	c.draw_set_transform(Vector2(93, 201), -0.04)
	for offset: Vector2 in [Vector2(-4, 8), Vector2.ZERO]:
		var front := offset == Vector2.ZERO
		c.draw_string(TITLE, offset, "WORK", HORIZONTAL_ALIGNMENT_LEFT, -1, 152, PAPER if front else Color("041a1c"))
		c.draw_string(TITLE, offset + Vector2(326, 0), "DAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 152, GOLD if front else Color("a64625"))
	for i in 3:
		c.draw_line(Vector2(6, 24 + i * 6), Vector2(524 - 72 * i, 24 + i * 6), RED if i == 0 else GOLD, 4, true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_line(Vector2(94, 758), Vector2(663, 758), Color("537175"), 1)
	c.draw_line(Vector2(94, 895), Vector2(663, 895), Color("537175"), 1)


func _mark(c: CanvasItem, i: int, color: Color) -> void:
	# Sol sobre o horizonte, balança e fone. Um símbolo por atividade.
	if i == 0:
		c.draw_arc(Vector2(0, 4), 14, PI, TAU, 24, color, 5, true)
		for j in 7:
			var ray := Vector2.from_angle(PI + j * PI / 6)
			c.draw_line(Vector2(0, 4) + ray * 21, Vector2(0, 4) + ray * 28, color, 3.5, true)
		for j in 3:
			c.draw_line(Vector2(-25 + j * 6, 6 + 7 * j), Vector2(25 - j * 6, 6 + 7 * j), color, 3.5, true)
	elif i == 1:
		c.draw_line(Vector2(0, -24), Vector2(0, 20), color, 4, true)
		c.draw_line(Vector2(-15, 21), Vector2(15, 21), color, 4, true)
		c.draw_line(Vector2(-25, -12), Vector2(25, -12), color, 4, true)
		c.draw_circle(Vector2(0, -12), 5, color)
		for x: float in [-17, 17]:
			c.draw_polyline(PackedVector2Array([Vector2(x - 10, 6), Vector2(x, -12), Vector2(x + 10, 6), Vector2(x - 10, 6)]), color, 2.5, true)
			c.draw_arc(Vector2(x, 5), 9, 0, PI, 16, color, 4, true)
	else:
		c.draw_arc(Vector2(0, 0), 21, PI, TAU, 30, color, 4, true)
		for x: float in [-21, 21]:
			c.draw_rect(Rect2(x - 5, -3, 10, 19), color)
		c.draw_polyline(PackedVector2Array([Vector2(21, 9), Vector2(16, 22), Vector2(2, 22)]), color, 3, true)
		c.draw_circle(Vector2(1, 22), 4, color)
		for j in 5:
			var h := [4, 8, 13, 6, 3][j] as int
			c.draw_line(Vector2(j * 5 - 10, -h), Vector2(j * 5 - 10, h), color, 2.5, true)


func _company(company: Dictionary, i: int) -> void:
	var b := _button(_sheet, "", Rect2(83, 347 + i * 124, 628, 110), 22)
	b.name = "Empresa_" + company.id
	b.tooltip_text = company.nome
	b.pressed.connect(func() -> void: _select(i))
	b.draw.connect(func() -> void:
		var active := _choice == i
		var over := b.is_hovered() or b.has_focus()
		var fg := INK if active else PAPER
		var hi := INK if active else GOLD if over else MINT
		var w := 616.0 if active else 587.0
		if active or over:
			var shape := PackedVector2Array([Vector2(10, 0), Vector2(w, 0), Vector2(w - 11, 110), Vector2(0, 110)])
			b.draw_colored_polygon(shape, GOLD if active else Color("cce8df1a"))
		else:
			b.draw_line(Vector2(10, 110), Vector2(w, 110), Color("b4dbd63d"), 1)
		b.draw_set_transform(Vector2(63, 54))
		_mark(b, i, hi)
		b.draw_set_transform(Vector2.ZERO)
		b.draw_string(HEAD, Vector2(116, 50), company.nome, HORIZONTAL_ALIGNMENT_LEFT, 440, 30 if company.nome.length() > 27 else 37, fg)
		b.draw_string(BODY, Vector2(117, 82), company.tipo, HORIZONTAL_ALIGNMENT_LEFT, 435, 21, hi)
		if active or over:
			b.draw_polyline(PackedVector2Array([Vector2(w-48, 43), Vector2(w-36, 55), Vector2(w-48, 67)]), fg, 4, true))
	_names.append(b)


func _paper(c: Control, floor_number: int) -> void:
	var size_ := c.size
	# Ficha com margem perfurada, linha de dobra e carimbo do andar.
	for j in 6:
		c.draw_rect(Rect2(-3 + j, 8 + 3 * j, size_.x + 6 - j, size_.y), Color("02171d22"))
	c.draw_rect(Rect2(-8, 6, size_.x, size_.y), Color("caba94"))
	c.draw_rect(Rect2(Vector2.ZERO, size_), PAPER)
	c.draw_rect(Rect2(0, 0, 29, size_.y), Color("e3d9bd"))
	for i in 18:
		c.draw_circle(Vector2(14, 13 + i * 22), 4.5, Color("483d32"))
	c.draw_dashed_line(Vector2(29, 0), Vector2(29, size_.y), Color("ad9c80"), 1, 6)
	c.draw_line(Vector2(60, 70), Vector2(585, 70), Color("53605c"), 2)
	c.draw_dashed_line(Vector2(60, 196), Vector2(741, 196), Color("897e65"), 1.4, 9)
	c.draw_set_transform(Vector2(676, 72), 0.18)
	var seal := Color("b9472a")
	for radius: float in [52, 57]:
		c.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 80, seal, 2, true)
	c.draw_string(HEAD, Vector2(-48, 6), "%dº" % floor_number, HORIZONTAL_ALIGNMENT_CENTER, 96, 46, seal)
	c.draw_string(TYPE, Vector2(-48, 30), "ANDAR", HORIZONTAL_ALIGNMENT_CENTER, 96, 15, seal)
	c.draw_set_transform(Vector2.ZERO)


func _offer(company: Dictionary, i: int) -> void:
	var panel := PanelContainer.new()
	_sheet.add_child(panel)
	panel.name = company.id
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.position = Vector2(1054, 597)
	panel.size = Vector2(775, 397)
	panel.pivot_offset = panel.size * 0.5
	panel.rotation = -0.022
	var paper := Control.new()
	panel.add_child(paper)
	var level := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/escritorios/%s.json" % company.escritorio)).andar)
	paper.draw.connect(_paper.bind(paper, level))
	_text(paper, company.nome, Rect2(60, 13, 529, 51), 32 if company.nome.length() > 27 else 39, INK, HEAD)
	var summary := _text(paper, company.resumo, Rect2(60, 75, 530, 115), 22, INK)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var data := [["EQUIPE", "%d pessoas" % int(company.total_funcionarios)],
		["CAIXA INICIAL", "R$ " + OfficeSim._money(company.dinheiro_inicial)],
		["CUSTO POR DIA", "R$ " + OfficeSim._money(company.custo_dia)]]
	for k in 3:
		var x := 61 + k * 227
		_text(paper, data[k][0], Rect2(x, 210, 218, 26), 17, Color("45605d"), TYPE)
		_text(paper, data[k][1], Rect2(x, 235, 218, 44), 35, INK, HEAD)
	var play := _button(paper, "Assumir esta empresa", Rect2(60, 302, 680, 72), 33, HEAD)
	var standard := StyleBoxFlat.new()
	standard.bg_color = INK
	standard.shadow_color = Color("84795d")
	standard.shadow_size = 1
	standard.shadow_offset = Vector2(0, 4)
	play.add_theme_stylebox_override("normal", standard)
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		var over := standard.duplicate() as StyleBoxFlat
		over.bg_color = Color("205353") if state != "pressed" else Color("0d1d20")
		play.add_theme_stylebox_override(state, over)
	play.draw.connect(func() -> void:
		var x := 630 if play.is_hovered() else 622
		play.draw_line(Vector2(x-27, 36), Vector2(x+6, 36), GOLD, 4, true)
		play.draw_polyline(PackedVector2Array([Vector2(x-6, 24), Vector2(x+6, 36), Vector2(x-6, 48)]), GOLD, 4, true))
	play.pressed.connect(func() -> void: start_requested.emit(company.id))
	_offers.append(panel)


func _select(index: int, animate := true) -> void:
	if busy or index == _choice:
		return
	if _transition and _transition.is_valid():
		_transition.kill()
	_choice = index
	_photo.texture = _images[_choice]
	for i in _names.size():
		_offers[i].visible = i == index
		_names[i].queue_redraw()
	var offer := _offers[_choice]
	offer.position = Vector2(1054, 597)
	offer.rotation = -0.022
	if animate:
		_transition = create_tween().set_parallel()
		_transition.tween_property(offer, "position:y", 597.0, 0.26).from(665.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition.tween_property(offer, "rotation", -0.022, 0.29).from(0.031).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _controls() -> void:
	_text(_sheet, "JOGAR COMO", Rect2(95, 791, 162, 65), 20, MINT, TYPE)
	var group := ButtonGroup.new()
	for i in 2:
		var b := _button(_sheet, "O chefe" if i == 0 else "A chefe", Rect2(269 + i * 193, 793, 183, 62), 29, HEAD)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == 0
		b.pressed.connect(func() -> void: profile_changed.emit("m" if i == 0 else "f"))
		b.draw.connect(func() -> void:
			b.draw_arc(Vector2(19, 32), 10, 0, TAU, 24, GOLD if b.button_pressed else MUTED, 2.5, true)
			if b.button_pressed:
				b.draw_circle(Vector2(19, 32), 6, GOLD))
	_edit = _button(_sheet, "Criar e editar funcionários", Rect2(94, 928, 352, 53), 23)
	_edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_edit.pressed.connect(func() -> void:
		edit_requested.emit(_companies[_choice].id))
	_gear = _button(_sheet, "Opções", Rect2(512, 928, 146, 53), 23)
	_gear.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gear.pressed.connect(_toggle_options)
	_gear.draw.connect(func() -> void:
		for i in 3:
			_gear.draw_line(Vector2(23, 17 + i * 10), Vector2(52, 17 + i * 10), MINT, 2)
			_gear.draw_circle(Vector2(42 if i != 1 else 31, 17 + i * 10), 4, MINT))
	var age := _text(_sheet, "18+", Rect2(1773, 55, 71, 51), 25, PAPER, HEAD)
	age.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var patch := StyleBoxFlat.new()
	patch.bg_color = Color("0e242ada")
	patch.border_color = PAPER
	patch.set_border_width_all(2)
	age.add_theme_stylebox_override("normal", patch)


func _toggle_options() -> void:
	_options.visible = not _options.visible
	if not _options.visible:
		_gear.grab_focus()


func _preferences() -> void:
	_sheet.add_child(_options)
	_options.position = Vector2(90, 472)
	_options.size = Vector2(600, 421)
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = MINT
	style.set_border_width_all(2)
	style.shadow_size = 18
	style.shadow_color = Color("051b21b0")
	_options.add_theme_stylebox_override("panel", style)
	var prefs := Control.new()
	_options.add_child(prefs)
	_text(prefs, "OPÇÕES", Rect2(30, 15, 310, 55), 39, PAPER, HEAD)
	_button(prefs, "Fechar", Rect2(441, 18, 135, 49), 23).pressed.connect(_toggle_options)
	var mosaic := CheckButton.new()
	prefs.add_child(mosaic)
	mosaic.position = Vector2(26, 95)
	mosaic.size = Vector2(535, 50)
	mosaic.text = "Censura com mosaico"
	mosaic.button_pressed = GameOptions.censura()
	mosaic.add_theme_font_override("font", BODY)
	mosaic.add_theme_font_size_override("font_size", 24)
	mosaic.toggled.connect(func(on: bool) -> void: GameOptions.set_value("censura", on))
	_text(prefs, "Qualidade gráfica", Rect2(30, 155, 275, 51), 24, PAPER)
	var quality := OptionButton.new()
	prefs.add_child(quality)
	quality.name = "Qualidade"
	quality.position = Vector2(339, 155)
	quality.size = Vector2(220, 51)
	quality.add_theme_font_override("font", BODY)
	quality.add_theme_font_size_override("font_size", 22)
	quality.get_popup().add_theme_font_size_override("font_size", 22)
	for id: String in GraphicsQuality.ORDER:
		quality.add_item(GraphicsQuality.label(id))
	quality.selected = GraphicsQuality.ORDER.find(GraphicsQuality.current_id())
	quality.item_selected.connect(func(i: int) -> void: GraphicsQuality.set_level(GraphicsQuality.ORDER[i]))
	_text(prefs, "WASD   Mover câmera      E   Interagir\nEspaço   Pausar                  F8   Gráficos\nBotão direito   Girar           Roda   Zoom", Rect2(30, 233, 544, 150), 23, MINT)
	_options.hide()


func _unhandled_key_input(e: InputEvent) -> void:
	if busy or not is_visible_in_tree() or not e.is_pressed() or e.is_echo():
		return
	match (e as InputEventKey).keycode:
		KEY_ESCAPE:
			if not _options.visible:
				return
			_toggle_options()
		KEY_1, KEY_2, KEY_3:
			_select((e as InputEventKey).keycode - KEY_1)
		KEY_ENTER, KEY_KP_ENTER:
			if _options.visible:
				return
			start_requested.emit(_companies[_choice].id)
		_:
			return
	get_viewport().set_input_as_handled()


func resume() -> void:
	show()
	_edit.grab_focus()


func begin_loading(id: String) -> void:
	busy = true
	_sheet.hide()
	var loading := Control.new()
	add_child(loading)
	loading.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	loading.position = (size - Vector2(1920, 1080)) * 0.5 + Vector2(95, 410)
	_text(loading, "WORK DAY", Rect2(0, -100, 720, 110), 102, GOLD, TITLE)
	_text(loading, DB.companies[id].nome, Rect2(0, 54, 780, 65), 46, PAPER, HEAD)
	_status = _text(loading, "Preparando o escritório…", Rect2(0, 155, 650, 60), 26, MINT)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.position = Vector2(0, 235)
	_bar.size = Vector2(620, 8)
	for kind: String in ["fill", "background"]:
		var bar_style := StyleBoxFlat.new()
		bar_style.bg_color = GOLD if kind == "fill" else INK
		_bar.add_theme_stylebox_override(kind, bar_style)
	loading.add_child(_bar)


func update_progress(ready_count: int, total: int) -> void:
	_bar.max_value = total
	_bar.value = ready_count
	_status.text = "Preparando a equipe   %d / %d" % [ready_count, total]
