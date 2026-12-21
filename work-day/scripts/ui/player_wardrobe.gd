extends Control
## Foto para o crachá. A prévia, o escritório e as cenas usam o mesmo esqueleto.
signal closed
const UI := preload("res://scripts/ui/office_theme.gd")
const Profile := preload("res://scripts/sim/player_profile.gd")
const SLOPE := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const FAINT := Color("ddd6c3")
const RUST := Color("a13c26")
var look := {}
var _catalog: Dictionary
var _sheet: Control
var _form: Control
var _tabs: Array[Button] = []
var _frames: Array[Button] = []
var _notice: Label
var _badge: Label
var _tab := 0
var _frame := 1
var _row := 0
var _backdrop: TextureRect
var _display: TextureRect
var _camera: Camera3D
var _turn: Node3D
var _body: Node3D
var _anim: HumanAnimator
var _job: HumanBuilder.BuildJob
var _delay := -1.0
var _revision := 0
var _blocked := false
var _zoom := 1.0
var _drag := false


func open(sex: String) -> void:
	look = Profile.load_look(sex)
	_catalog = DB._read("guarda_roupa.json", {})
	theme = UI.create()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var background := ColorRect.new()
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	background.color = UI.WELL
	_sheet = Control.new()
	add_child(_sheet)
	_sheet.set_anchors_preset(PRESET_CENTER)
	_sheet.size = Vector2(1920, 1080)
	_sheet.position = (size - _sheet.size) / 2
	_sheet.draw.connect(_draw_paper)
	_label(_sheet, "WORK DAY   /   DIRETORIA", Rect2(80, 30, 580, 54), 23, UI.MINT, UI.NUMBERS)
	_label(_sheet, "SEU PERSONAGEM", Rect2(932, 52, 765, 100), 76, UI.INK, SLOPE)
	var back := _button(_sheet, "Voltar   Esc", Rect2(1626, 78, 168, 52), UI.PAPER)
	back.pressed.connect(func() -> void: closed.emit())
	_stage()
	_badge = _label(_sheet, "", Rect2(97, 856, 688, 78), 52, UI.INK, UI.TITLE)
	_badge.clip_text = true
	_notice = _label(_sheet, "", Rect2(493, 31, 333, 53), 20, UI.GOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for title: String in ["Rosto", "Retrato", "Corpo inteiro"]:
		var i := _frames.size()
		var button := _button(_sheet, title, Rect2(78 + 255*i, 965, 242, 57), UI.INK)
		button.pressed.connect(func() -> void: _focus(i))
		_frames.append(button)
	for title: String in ["Identidade", "Rosto", "Cabelo", "Roupas", "Acessórios"]:
		var i := _tabs.size()
		var button := _button(_sheet, title, Rect2(932 + 174*i, 179, 166, 61), FAINT)
		button.pressed.connect(func() -> void: _page(i))
		_tabs.append(button)
	_button(_sheet, "Restaurar padrão", Rect2(932, 916, 272, 73), FAINT).pressed.connect(_reset)
	var save := _button(_sheet, "Salvar personagem", Rect2(1388, 916, 408, 73), UI.GOLD)
	save.name = "Salvar"
	save.add_theme_font_size_override("font_size", 33)
	save.pressed.connect(_save)
	_page(0)
	_changed(0.0)


func _draw_paper() -> void:
	var c := _sheet
	c.draw_rect(Rect2(883, 64, 957, 980), Color("bc8033"))
	c.draw_rect(Rect2(873, 53, 957, 980), UI.PAPER)
	for i in 21:
		c.draw_circle(Vector2(894, 91 + i * 45), 6, UI.WELL, true, -1, true)
	c.draw_dashed_line(Vector2(914, 53), Vector2(914, 1033), Color("ad9c80"), 1, 8)
	c.draw_line(Vector2(932, 155), Vector2(1796, 155), UI.INK, 3)
	c.draw_dashed_line(Vector2(932, 885), Vector2(1796, 885), Color("948b79"), 2, 8)
	c.draw_rect(Rect2(78, 105, 752, 837), UI.PAPER)
	for i in 9:
		c.draw_line(Vector2(731 + 9*i, 872), Vector2(731 + 9*i, 919), UI.INK, 2 if i % 3 == 0 else 5)
	c.draw_rect(Rect2(78, 105, 752, 10), UI.GOLD)


func _label(parent: Control, title: String, r: Rect2, px: int, color := UI.INK, font: Font = UI.FACE) -> Label:
	var l := Label.new()
	parent.add_child(l)
	l.position = r.position
	l.size = r.size
	l.text = title
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _button(parent: Control, text: String, r: Rect2, color := UI.INK) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.position = r.position
	b.size = r.size
	b.text = text
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UI.TITLE)
	b.add_theme_font_size_override("font_size", 27)
	_paint(b, color)
	return b


func _paint(b: Button, color: Color) -> void:
	var text := UI.PAPER if color == UI.INK else UI.INK
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var fill := color if state == "normal" else UI.MINT if state == "pressed" else UI.GOLD
		var style := UI.box(fill, 1, Color.TRANSPARENT, 3, 2)
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = UI.VERMILION
			style.set_border_width_all(2)
		b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", text if state in ["normal", "focus"] else UI.INK)


func _page(index: int) -> void:
	_tab = index
	if is_instance_valid(_form):
		_form.hide()
		_form.queue_free()
	_form = Control.new()
	_sheet.add_child(_form)
	_form.position = Vector2(932, 264)
	_form.size = Vector2(864, 615)
	_row = 0
	for i in _tabs.size():
		_paint(_tabs[i], UI.INK if i == index else FAINT)
	_focus([1, 0, 0, 2, 1][index])
	_fields()


func _line(title: String) -> int:
	var y := 76 * _row
	_row += 1
	_label(_form, title, Rect2(0, y, 239, 70), 25)
	return y


func _fields() -> void:
	var editor: Dictionary = DB.looks.editor
	match _tab:
		0:
			var entry := LineEdit.new()
			_form.add_child(entry)
			entry.name = "Nome"
			entry.position = Vector2(245, _line("Nome no crachá") + 5)
			entry.size = Vector2(618, 58)
			entry.add_theme_font_size_override("font_size", 26)
			entry.add_theme_stylebox_override("focus", UI.box(UI.INK, 1, UI.GOLD, 10, 4))
			entry.max_length = 24
			entry.text = look.nome
			entry.select_all_on_focus = true
			entry.text_changed.connect(func(value: String) -> void:
				look.nome = value.strip_edges()
				_changed())
			_range("Idade", "idade", look, 22, 85, 1, 1, "%d anos")
			_range("Altura", "altura", look, 1.45, 2.05, 0.01, 100, "%d cm")
			_palette("Tom de pele", "pele", DB.generation.peles)
			_range("Ombros", "ombros", look.corpo)
			_range("Porte físico", "musculo", look.corpo, 0, 1)
			_range("Corpulência", "gordura", look.corpo, 0, 1)
			_range("Cintura", "cintura", look.corpo)
		1:
			_palette("Cor dos olhos", "olhos_cor", DB.anatomy.olhos.cores.values())
			for key: String in ["rosto_comp", "macas", "mandibula", "olhos_tam", "sobrancelha_grossa", "nariz_larg", "labios"]:
				_range(NpcEditor.FACE_LABELS[key], key, look.rosto)
		2:
			_choice("Corte", "cabelo", editor.cabelo)
			_palette("Cor do cabelo", "cabelo_cor", _catalog.fios)
			_palette("Mechas", "mechas_cor", _catalog.fios, true)
			_choice("Barba", "barba", editor.barba)
			_palette("Cor da barba", "barba_cor", _catalog.fios, true)
			_choice("Armação", "oculos", editor.oculos)
			_label(_form, "O traço desativa as mechas ou iguala a barba ao cabelo.", Rect2(0, 480, 854, 58), 23, RUST)
		3:
			_choice("Parte de cima", "blusa", editor.blusa)
			_palette("Cor do tecido", "cor_blusa", _catalog.roupa)
			_choice("Estampa", "estampa_blusa", editor.estampa_blusa)
			if not look.blusa.begins_with("vestido"):
				_choice("Parte de baixo", "calca", _catalog.calca)
				_palette("Cor de baixo", "cor_calca", _catalog.roupa)
				_choice("Estampa de baixo", "estampa_calca", editor.estampa_blusa)
			_choice("Calçado", "calcado", _catalog.calcado)
			_palette("Cor do calçado", "cor_calcado", _catalog.roupa)
		4:
			_choice("Armação", "oculos", editor.oculos)
			_choice("Metal", "metal", _catalog.metal)
			_palette("Cor da gravata", "cor_gravata", _catalog.roupa)
			if look.blusa == "blazer":
				_palette("Camisa do blazer", "cor_camisa", _catalog.roupa)
			_toggles(editor.acessorios)


func _range(title: String, key: String, target: Dictionary, low := -1.0, high := 1.0, step := 0.01, scale_by := 100.0, fmt := "%d") -> void:
	var y := _line(title)
	var slider := HSlider.new()
	slider.name = key
	_form.add_child(slider)
	slider.position = Vector2(245, y + 14)
	slider.size = Vector2(478, 42)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = target[key]
	slider.accessibility_name = title
	for kind: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(kind, UI.box(Color("cbc2ac") if kind == "slider" else UI.INK, 2, Color.TRANSPARENT, 0, 5))
	var mark := GradientTexture2D.new()
	mark.width = 24
	mark.height = 32
	mark.gradient = Gradient.new()
	mark.gradient.colors = PackedColorArray([UI.VERMILION, RUST])
	slider.add_theme_icon_override("grabber", mark)
	slider.add_theme_icon_override("grabber_highlight", mark)
	var label := _label(_form, fmt % roundi(slider.value * scale_by), Rect2(730, y, 131, 70), 24, UI.INK, UI.NUMBERS)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(value: float) -> void:
		target[key] = roundi(value) if key == "idade" else value
		label.text = fmt % roundi(value * scale_by)
		_changed())


func _choice(title: String, key: String, catalog: Dictionary) -> void:
	var y := _line(title)
	var names := catalog.keys()
	var option := OptionButton.new()
	option.name = key
	_form.add_child(option)
	option.position = Vector2(314, y+5)
	option.size = Vector2(478, 59)
	option.fit_to_longest_item = false
	option.accessibility_name = title
	option.alignment = HORIZONTAL_ALIGNMENT_CENTER
	option.add_theme_font_size_override("font_size", 24)
	option.get_popup().add_theme_font_size_override("font_size", 22)
	_paint(option, UI.INK)
	for item: String in names:
		option.add_item(catalog[item])
	option.select(maxi(0, names.find(look.get(key, names[0]))))
	option.item_selected.connect(func(index: int) -> void:
		var dress: bool = look.blusa.begins_with("vestido")
		look[key] = names[index]
		if key == "blusa" and dress != look.blusa.begins_with("vestido"):
			if dress:
				look.calca = "calca_social"
			else:
				look.erase("calca")
			_page(_tab)
		_changed())
	for direction: int in [-1, 1]:
		var b := _button(_form, "‹" if direction < 0 else "›", Rect2(245 if direction < 0 else 801, y+5, 61, 59), FAINT)
		b.accessibility_name = title + (" anterior" if direction < 0 else " seguinte")
		b.add_theme_font_size_override("font_size", 38)
		b.pressed.connect(func() -> void:
			option.select(posmod(option.selected + direction, names.size()))
			option.item_selected.emit(option.selected))


func _palette(title: String, key: String, tones: Array, optional := false) -> void:
	var y := _line(title)
	var colors := tones.duplicate()
	if optional:
		colors.push_front("")
	var group := ButtonGroup.new()
	var current: String = look.get(key, look.rosto.get(key, ""))
	var spacing := minf(54, 559.0 / colors.size())
	var apply := func(value: String) -> void:
		if value.is_empty():
			look.erase(key)
		else:
			look[key] = value
		if key == "olhos_cor":
			look.rosto[key] = value
		_changed()
	for i in colors.size():
		var value: String = colors[i]
		var b := _button(_form, "–" if value.is_empty() else "", Rect2(245+i*spacing, y+13, spacing-5, 44), FAINT)
		b.toggle_mode = true
		b.button_group = group
		b.name = key + str(i)
		b.button_pressed = value == current
		b.tooltip_text = title + "  " + (value if not value.is_empty() else "padrão")
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			var style := UI.box(Color.from_string(value, FAINT), 1, Color.TRANSPARENT, 0, 0)
			if state in ["pressed", "hover_pressed", "focus"]:
				style.border_color = UI.VERMILION
				style.set_border_width_all(4)
			elif state == "hover":
				style.border_color = UI.INK
				style.set_border_width_all(2)
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(apply.bind(value))
	var custom := ColorPickerButton.new()
	_form.add_child(custom)
	custom.name = "Cor_" + key
	custom.position = Vector2(811, y + 11)
	custom.size = Vector2(50, 48)
	custom.color = Color.from_string(current, UI.PAPER)
	custom.edit_alpha = false
	custom.tooltip_text = "Escolher outra cor"
	custom.color_changed.connect(func(color: Color) -> void:
		apply.call("#" + color.to_html(false))
		for b: BaseButton in group.get_buttons():
			b.set_pressed_no_signal(false))
	for b: BaseButton in group.get_buttons():
		b.pressed.connect(func() -> void: custom.color = Color.from_string(look.get(key, ""), UI.PAPER))


func _toggles(accessories: Dictionary) -> void:
	var items := accessories.duplicate()
	items.cinto = "Cinto"
	var worn: Array = look.get_or_add("acessorios", [])
	var buttons := {}
	for key: String in items:
		var i := buttons.size()
		var b := _button(_form, items[key], Rect2(218*(i%4), 76*_row+12+68*(i/4), 208, 60), FAINT)
		b.name = key
		b.toggle_mode = true
		b.button_pressed = look.get(key, false) if key == "cinto" else key in worn
		b.add_theme_stylebox_override("pressed", UI.box(UI.INK, 1, UI.MINT, 1, 1))
		b.add_theme_stylebox_override("hover_pressed", UI.box(UI.INK, 1, UI.GOLD, 1, 1))
		b.add_theme_color_override("font_pressed_color", UI.MINT)
		b.add_theme_color_override("font_hover_pressed_color", UI.GOLD)
		b.toggled.connect(func(on: bool) -> void:
			if key == "cinto":
				look.cinto = on
			elif on:
				if key in ["gravata", "gravata_borboleta"]:
					var other := "gravata" if key == "gravata_borboleta" else "gravata_borboleta"
					buttons[other].set_pressed_no_signal(false)
					worn.erase(other)
				worn.append(key)
			else:
				worn.erase(key)
			_changed())
		buttons[key] = b


func _reset() -> void:
	look = Profile.original(look.sexo)
	_page(_tab)
	_changed()


func _save() -> void:
	if _blocked:
		return
	if look.nome.is_empty():
		_page(0)
		_notice.text = "Escreva seu nome no crachá."
		_form.get_node("Nome").grab_focus()
		return
	if Profile.save_look(look) != OK:
		_notice.text = "Erro ao salvar o perfil."
		return
	_blocked = true
	closed.emit()


func _stage() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(800, 800)
	stage.world_3d = World3D.new()
	stage.size_2d_override = Vector2i(730, 730)
	stage.size_2d_override_stretch = true
	stage.msaa_3d = Viewport.MSAA_2X
	add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 0
	env.background_color = Color("658984")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dee5ef")
	env.ambient_light_energy = 0.39
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0
	stage.world_3d.environment = env
	for i in 3:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = [Vector3(-24, 33, 0), Vector3(-15, -48, 0), Vector3(-30, 202, 0)][i]
		lamp.light_energy = [0.85, 0.23, 0.63][i]
		lamp.light_color = [Color("fff6e8"), Color("d3eeff"), Color("ffddb2")][i]
		stage.add_child(lamp)
	_turn = Node3D.new()
	stage.add_child(_turn)
	_turn.rotation.y = 0.22
	_camera = Camera3D.new()
	stage.add_child(_camera)
	_camera.fov = 30.0
	# A régua fica no plano do modelo, na escala da câmera de corpo inteiro.
	_backdrop = TextureRect.new()
	stage.add_child(_backdrop)
	_backdrop.size = Vector2(730, 730)
	_backdrop.clip_contents = true
	var radial := GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.47, 0.38)
	radial.fill_to = Vector2(1, 1)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color("95b6a9"), Color("345258")])
	_backdrop.texture = radial
	_backdrop.draw.connect(_draw_studio)
	_display = TextureRect.new()
	_sheet.add_child(_display)
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.position = Vector2(89, 123)
	_display.size = _backdrop.size
	_display.texture = stage.get_texture()
	_display.mouse_default_cursor_shape = CURSOR_DRAG
	_display.gui_input.connect(_rotate)
	var hint := _label(_sheet, "Arraste para girar    /    Roda para aproximar", Rect2(89, 799, 730, 54), 21, UI.PAPER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_stylebox_override("normal", UI.box(Color("081a1eb8"), 0, Color.TRANSPARENT, 0, 1))


func _draw_studio() -> void:
	var c := _backdrop
	var tint := Color("f4ecd69f")
	for corner: Vector2 in [Vector2(21, 20), Vector2(709, 20), Vector2(21, 653), Vector2(709, 653)]:
		c.draw_line(corner, corner + Vector2(26 if corner.x < 365 else -26, 0), tint, 2)
		c.draw_line(corner, corner + Vector2(0, 26 if corner.y < 365 else -26), tint, 2)
	if _frame != 2 or not _body:
		return
	var pixels := c.size.y / (2.0 * _camera.position.z * tan(deg_to_rad(_camera.fov * 0.5)))
	var floor_y := 365.0 + _camera.position.y * pixels
	for i in range(5, 43):
		var y := floor_y - i * 0.05 * pixels
		if y < 54 or y > 626:
			continue
		c.draw_line(Vector2(23, y), Vector2(50 if i % 5 == 0 else 33, y), tint, 2)
		if i % 5 == 0:
			c.draw_string(UI.NUMBERS, Vector2(59, y + 7), str(i * 5), HORIZONTAL_ALIGNMENT_LEFT, 50, 19, tint)
	c.draw_set_transform(Vector2(365, floor_y - 2), 0, Vector2(1.0, 0.148))
	for i in 18:
		c.draw_circle(Vector2.ZERO, (0.39 - i * 0.016)*pixels, Color("0a1e2110"), true, -1, true)
	c.draw_set_transform(Vector2.ZERO)


func _focus(index: int) -> void:
	_frame = index
	_zoom = 1.0
	for i in _frames.size():
		_paint(_frames[i], UI.GOLD if index == i else UI.INK)
	_frame_camera()


func _frame_camera() -> void:
	if not _body:
		return
	var h := float(_body.get_meta("j").H)
	var center: float = [0.927, 0.818, 0.46][_frame]
	var distance: float = [0.555, 0.89, 2.24][_frame]
	_camera.position = Vector3(0, center*h, h*distance/_zoom)
	_backdrop.queue_redraw()


func _rotate(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_drag = ev.pressed
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_zoom = clampf(_zoom * (1.09 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.09), 0.7, 1.45)
			_frame_camera()
	elif ev is InputEventMouseMotion and _drag:
		_turn.rotation.y += ev.relative.x * 0.009


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		_drag = false
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE and not ev.echo:
		get_viewport().set_input_as_handled()
		closed.emit()


func _changed(delay := 0.14) -> void:
	_revision += 1
	_delay = delay
	_badge.text = look.nome
	_notice.text = "Ajustando o modelo…"


func _process(delta: float) -> void:
	if _job and _job.done():
		if _job.tag != _revision:
			_job.drop()
		else:
			var next := HumanBuilder.assemble(_job.take())
			if _body:
				_body.queue_free()
			_body = next
			_turn.add_child(_body)
			_anim = HumanAnimator.new()
			_anim.setup(_body.get_node("esqueleto"), _body.get_meta("j"), 4242)
			_anim.set_pose("em_pe", 0.0)
			_frame_camera()
			_notice.text = ""
		_job = null
	if _delay >= 0.0:
		_delay = maxf(0.0, _delay - delta)
		if _delay == 0.0 and not _job:
			_job = HumanBuilder.start(look, _revision)
			_delay = -1.0
	if _anim:
		_anim.update(delta)


func _exit_tree() -> void:
	if _job:
		_job.drop()
		_job = null
