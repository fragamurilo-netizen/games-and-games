extends Control
## Seleção de empresa. A ficha de contratação e a vista do andar mudam juntas.
signal start_requested(company: String)
signal continue_requested(company: String)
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
var _plays: Array[Button] = []       # continuar (se há campanha) ou assumir
var _fresh: Array[Button] = []       # começar de novo, em dois cliques
var _saved: Array[Dictionary] = []
var _offers: Array[PanelContainer] = []
var _images: Array[Texture2D] = []
var _options := PanelContainer.new()
const Profile := preload("res://scripts/sim/player_profile.gd")
var _sex := Profile.preferred()
var _wardrobe: Control
var _personalize: Button
var _edit: Button
var _gear: Button
var _status: Label
var _bar: ProgressBar
var _transition: Tween
var _seconds := 26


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
	var tick := Timer.new()
	_sheet.add_child(tick)
	tick.timeout.connect(func() -> void:
		if _sheet.is_visible_in_tree():
			_seconds = (_seconds + 1) % 60
			_sheet.queue_redraw())
	tick.start(1.0)
	_companies = DB.companies.values()
	_text(_sheet, "ESCOLHA SUA EMPRESA", Rect2(95, 261, 600, 40), 21, MINT, TYPE)
	for i in _companies.size():
		var company: Dictionary = _companies[i]
		_images.append(load("res://assets/menu/%s.webp" % company.id))
		_company(company, i)
		_offer(company, i)
	_controls()
	_preferences()
	refresh_saves()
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
	# Silhueta de telhados, caixas d'água e antenas, impressa em duas chapas.
	var rng := RandomNumberGenerator.new()
	rng.seed = 798
	for layer in 2:
		var x := -96.0
		var paint := Color("254449") if layer == 0 else Color("071d20")
		while x < 680:
			var w := minf(rng.randi_range(46, 97), 693.0 - x)
			var y := 1080.0 - rng.randf_range(58, 114) + layer * 52.0
			if x > 574 and layer == 0:
				y -= 16
			c.draw_rect(Rect2(x, y, w, 1080-y), paint)
			if rng.randf() > 0.45:
				c.draw_rect(Rect2(x+8, y-11, w*0.56, 11), paint)
				c.draw_line(Vector2(x+18, y-10), Vector2(x+18, y-27), paint, 2)
			for row in 6:
				if y + 15 + row * 15 > 1077:
					break
				for col in int(w / 13) - 1:
					if rng.randf() < 0.38:
						c.draw_rect(Rect2(x+10+13*col, y+9+row*15, 6, 7), Color("74908b") if rng.randf() > 0.14 else GOLD)
			x += w + rng.randi_range(2, 7)
	# O próprio relógio de ponto ocupa o O do letreiro.
	c.draw_set_transform(Vector2(85, 199), -0.047)
	for offset: Vector2 in [Vector2(-4, 8), Vector2.ZERO]:
		var front := offset == Vector2.ZERO
		var paint := PAPER if front else Color("03171a")
		c.draw_string(TITLE, offset, "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 155, paint)
		c.draw_circle(Vector2(156, -54) + offset, 54, paint, true, -1, true)
		c.draw_string(TITLE, offset + Vector2(209, 0), "RK", HORIZONTAL_ALIGNMENT_LEFT, -1, 155, paint)
		c.draw_string(TITLE, offset + Vector2(370, 0), "DAY", HORIZONTAL_ALIGNMENT_LEFT, -1, 155, GOLD if front else Color("a64625"))
	for i in 12:
		var ray := Vector2.UP.rotated(TAU*i/12)
		c.draw_line(Vector2(156,-54)+ray*37, Vector2(156,-54)+ray*45, INK, 4 if i%3 == 0 else 2, true)
	c.draw_polyline(PackedVector2Array([Vector2(132,-72), Vector2(156,-54), Vector2(178,-78)]), INK, 7, true)
	var hand := Vector2.UP.rotated(TAU * _seconds / 60.0)
	c.draw_line(Vector2(156, -54) - hand * 13, Vector2(156, -54) + hand * 41, RED, 3.5, true)
	c.draw_circle(Vector2(156,-54), 6, RED, true, -1, true)
	for i in 3:
		c.draw_line(Vector2(8, 22+i*7), Vector2(579-i*68, 22+i*7), RED if i == 0 else GOLD, 4, true)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_line(Vector2(94, 721), Vector2(660, 721), Color("537175"), 1)
	c.draw_line(Vector2(94, 848), Vector2(660, 848), Color("537175"), 1)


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
	var b := _button(_sheet, "", Rect2(83, 315 + i * 124, 628, 110), 22)
	b.name = "Empresa_" + company.id
	b.accessibility_name = company.nome
	b.tooltip_text = "Tecla %d" % (i + 1)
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
		b.draw_rect(Rect2(533, 39, 29, 33), hi, false, 1.5)
		b.draw_string(TYPE, Vector2(533, 62), str(i+1), HORIZONTAL_ALIGNMENT_CENTER, 29, 20, hi)
		if active:
			b.draw_polyline(PackedVector2Array([Vector2(w-36, 43), Vector2(w-24, 55), Vector2(w-36, 67)]), fg, 4, true))
	_names.append(b)


func _paper(c: Control, floor_number: int) -> void:
	var size_ := c.size
	# Ficha com margem perfurada, linha de dobra e carimbo do andar.
	for j in 6:
		c.draw_rect(Rect2(-3 + j, 8 + 3 * j, size_.x + 6 - j, size_.y), Color("02171d22"))
	# Uma pasta de arquivo atrás da folha de admissão.
	c.draw_colored_polygon(PackedVector2Array([Vector2(-12, size_.y + 11), Vector2(-12, -53),
		Vector2(265, -53), Vector2(295, -10), Vector2(size_.x + 10, -10),
		Vector2(size_.x + 10, size_.y + 11)]), Color("c38f3f"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-12, -7), Vector2(-12, -53),
		Vector2(265, -53), Vector2(295, -7)]), GOLD)
	c.draw_string(TYPE, Vector2(16, -21), "CARTA DE ADMISSÃO", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	c.draw_rect(Rect2(-4, 5, size_.x, size_.y), Color("caba94"))
	c.draw_rect(Rect2(Vector2.ZERO, size_), PAPER)
	c.draw_rect(Rect2(0, 0, 29, size_.y), Color("e3d9bd"))
	for i in 18:
		c.draw_circle(Vector2(14, 13 + i * 22), 4.5, Color("483d32"))
	c.draw_dashed_line(Vector2(29, 0), Vector2(29, size_.y), Color("ad9c80"), 1, 6)
	c.draw_line(Vector2(60, 70), Vector2(585, 70), Color("53605c"), 2)
	c.draw_dashed_line(Vector2(60, 196), Vector2(741, 196), Color("897e65"), 1.4, 9)
	# Grampo de arame junto à dobra superior.
	for color: Color in [Color("857f6b"), Color("d1d7c8")]:
		var dx := 2 if color.r < 0.7 else 0
		var path := PackedVector2Array([Vector2(539 + dx, -1), Vector2(539 + dx, -11), Vector2(541 + dx, -16),
			Vector2(547 + dx, -18), Vector2(553 + dx, -16), Vector2(556 + dx, -11), Vector2(556 + dx, 34),
			Vector2(553 + dx, 39), Vector2(547 + dx, 39), Vector2(544 + dx, 34), Vector2(544 + dx, 7)])
		c.draw_polyline(path, color, 3, true)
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
	panel.position = Vector2(1067, 592)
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
		if not _saved[i].is_empty():
			return
		var x := 630 if play.is_hovered() else 622
		play.draw_line(Vector2(x-27, 36), Vector2(x+6, 36), GOLD, 4, true)
		play.draw_polyline(PackedVector2Array([Vector2(x-6, 24), Vector2(x+6, 36), Vector2(x-6, 48)]), GOLD, 4, true))
	play.name = "Jogar"
	play.pressed.connect(_play.bind(i))
	var fresh := _button(paper, "Começar de novo", Rect2(482, 302, 258, 72), 25, HEAD)
	fresh.name = "Recomecar"
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color("e3d9bd") if state == "normal" else Color("f0b9a4")
		edge.border_color = INK
		edge.set_border_width_all(2)
		fresh.add_theme_stylebox_override(state, edge)
		fresh.add_theme_color_override("font_" + (state + "_" if state != "normal" else "") + "color", INK)
	fresh.pressed.connect(func() -> void:
		if fresh.has_meta("armed"):
			start_requested.emit(company.id)
			return
		fresh.set_meta("armed", true)
		fresh.text = "Confirmar: apagar"
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if is_instance_valid(fresh):
				fresh.remove_meta("armed")
				fresh.text = "Começar de novo"))
	_plays.append(play)
	_fresh.append(fresh)
	_saved.append({})
	_offers.append(panel)


## Com campanha gravada o botão principal continua; sem ela, assume a empresa.
func _play(i: int) -> void:
	if _saved[i].is_empty():
		start_requested.emit(_companies[i].id)
	else:
		continue_requested.emit(_companies[i].id)


func refresh_saves() -> void:
	for i in _companies.size():
		_saved[i] = CampaignSave.summary(_companies[i].id, _sex)
		var old: bool = not _saved[i].is_empty()
		_fresh[i].visible = old
		_plays[i].size.x = 410 if old else 680
		_plays[i].text = "Continuar  ·  %s %d" % ["dia" if _saved[i].phase == "manha" else "noite do dia", _saved[i].day] if old else "Assumir esta empresa"


func _select(index: int, animate := true) -> void:
	if busy or index == _choice:
		return
	if _transition and _transition.is_valid():
		_transition.kill()
	var fx := _photo.material as ShaderMaterial
	fx.set_shader_parameter("previous", _photo.texture if _choice >= 0 else _images[index])
	fx.set_shader_parameter("reveal", 0.0 if animate else 1.0)
	_choice = index
	_photo.texture = _images[index]
	for i in _names.size():
		_offers[i].visible = i == index
		_names[i].queue_redraw()
	var offer := _offers[_choice]
	offer.position = Vector2(1067, 592)
	offer.rotation = -0.022
	if animate:
		_transition = create_tween().set_parallel()
		_transition.tween_method(func(open: float) -> void: fx.set_shader_parameter("reveal", open), 0.0, 1.0, 0.38)
		_transition.tween_property(offer, "position:y", 592.0, 0.31).from(665.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition.tween_property(offer, "rotation", -0.022, 0.29).from(0.031).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _controls() -> void:
	_text(_sheet, "JOGAR COMO", Rect2(95, 751, 162, 65), 20, MINT, TYPE)
	var group := ButtonGroup.new()
	for i in 2:
		var b := _button(_sheet, "O chefe" if i == 0 else "A chefe", Rect2(269 + i * 193, 753, 183, 62), 29, HEAD)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = _sex == ("m" if i == 0 else "f")
		b.pressed.connect(func() -> void:
			_sex = "m" if i == 0 else "f"
			refresh_saves()
			profile_changed.emit(_sex))
		b.draw.connect(func() -> void:
			b.draw_arc(Vector2(19, 32), 10, 0, TAU, 24, GOLD if b.button_pressed else MUTED, 2.5, true)
			if b.button_pressed:
				b.draw_circle(Vector2(19, 32), 6, GOLD))
	_personalize = _button(_sheet, "Personalizar personagem", Rect2(94, 859, 400, 52), 29, HEAD)
	_personalize.name = "Personalizar"
	_personalize.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_personalize.add_theme_color_override("font_color", GOLD)
	_personalize.add_theme_color_override("font_hover_color", MINT)
	_personalize.pressed.connect(_open_wardrobe)
	_edit = _button(_sheet, "Criar e editar funcionários", Rect2(94, 917, 352, 50), 23)
	_edit.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_edit.pressed.connect(func() -> void:
		edit_requested.emit(_companies[_choice].id))
	_gear = _button(_sheet, "Opções", Rect2(512, 891, 146, 53), 23)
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


func _open_wardrobe() -> void:
	if is_instance_valid(_wardrobe) or busy:
		return
	_options.hide()
	_sheet.hide()
	_wardrobe = preload("res://scripts/ui/player_wardrobe.gd").new()
	add_child(_wardrobe)
	_wardrobe.open(_sex)
	_wardrobe.closed.connect(func() -> void:
		_wardrobe.queue_free()
		_wardrobe = null
		_sheet.show()
		_personalize.grab_focus())


func _toggle_options() -> void:
	_options.visible = not _options.visible
	if not _options.visible:
		_gear.grab_focus()


func _preferences() -> void:
	_sheet.add_child(_options)
	_options.position = Vector2(90, 405)
	_options.size = Vector2(600, 438)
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
	for i in 6:
		var key := ["WASD", "E", "Espaço", "F8", "Botão direito", "Shift"][i] as String
		var action := ["Mover", "Interagir", "Pausar", "Gráficos", "Girar", "Correr"][i] as String
		var x := 30 if i % 2 == 0 else 345
		var y := 237 + floori(i / 2.0) * 50
		_text(prefs, key, Rect2(x, y, 150, 40), 21, GOLD, HEAD)
		_text(prefs, action, Rect2(x + (120 if i%2 == 0 else 75), y, 156, 40), 21, MINT)
	_options.hide()


func _unhandled_key_input(e: InputEvent) -> void:
	if busy or is_instance_valid(_wardrobe) or not is_visible_in_tree() or not e.is_pressed() or e.is_echo():
		return
	match (e as InputEventKey).keycode:
		KEY_ESCAPE:
			if not _options.visible:
				return
			_toggle_options()
		KEY_UP, KEY_DOWN:
			if _options.visible:
				return
			var delta := 1 if (e as InputEventKey).keycode == KEY_DOWN else -1
			_select(posmod(_choice + delta, _companies.size()))
		KEY_1, KEY_2, KEY_3:
			if _options.visible:
				return
			_select((e as InputEventKey).keycode - KEY_1)
		KEY_ENTER, KEY_KP_ENTER:
			if _options.visible:
				return
			_play(_choice)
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
