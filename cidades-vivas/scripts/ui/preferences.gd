extends PanelContainer
## Painel compartilhado entre a abertura e a pausa. Não reconstrói o mundo
## durante a partida. A qualidade das células é escolhida antes de entrar.

signal closed
signal changed(options: Dictionary)

const UI := preload("res://scripts/ui/aurora.gd")
const QUALITY := {"baixa": "Baixa", "media": "Média", "alta": "Alta", "ultra": "Ultra"}
const QUALITY_NOTE := {
	"baixa": "Prioriza a fluidez. Sombras curtas e menos vegetação ao longe.",
	"media": "Equilíbrio entre alcance, nitidez e desempenho.",
	"alta": "Resolução nativa, sombras distantes e reflexos em tempo real.",
	"ultra": "Neblina volumétrica e sombras de alta precisão. Exige mais da placa de vídeo."
}
const VIEW_NAMES := {"isometrica": "Isométrica", "terceira": "3ª pessoa", "primeira": "1ª pessoa"}
const OPTIONS_PATH := "user://opcoes.cfg"

var in_game := false
var _options: Dictionary
var _hint: Label
var _quality_note: Label
var _picker: OptionButton
var _preview: Reticle
var _views: OptionButton
var _controls: ControlsPanel
var _keys_button: Button


func _ready() -> void:
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -655
	offset_right = 655
	offset_top = -406
	offset_bottom = 406
	add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 34, 28))
	_options = load_options()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	add_child(col)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 22)
	header.add_child(UI.brand("OPÇÕES"))
	header.add_spacer(false)
	_hint = UI.label("Alterações salvas automaticamente", UI.BODY, 20, UI.DIM)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_hint)
	col.add_child(header)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 34)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(cols)
	var left := _column(cols, "Imagem e som")
	var picker_row := _row(left, "Qualidade gráfica")
	_picker = OptionButton.new()
	_picker.name = "Qualidade"
	_picker.custom_minimum_size.x = 190
	for key: String in QUALITY:
		_picker.add_item(QUALITY[key])
		if key == _options.qualidade:
			_picker.select(_picker.item_count - 1)
	_picker.item_selected.connect(func(i: int) -> void:
		var key: String = QUALITY.keys()[i]
		_quality_note.text = QUALITY_NOTE[key]
		_set_opt("qualidade", key))
	_add_control(picker_row, _picker, "Qualidade gráfica")
	_quality_note = UI.label(QUALITY_NOTE[_options.qualidade], UI.BODY, 20, UI.DIM)
	_quality_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quality_note.custom_minimum_size.y = 55
	left.add_child(_quality_note)
	_switch(left, "Tela cheia", "tela_cheia")
	_switch(left, "Sincronia vertical (VSync)", "vsync")
	_slider(left, "Volume geral", "volume", 0.0, 1.0)
	_slider(left, "Vozes dos moradores", "volume_vozes", 0.0, 1.0)
	left.add_child(_section("Leitura e movimento"))
	_switch(left, "Legenda das falas dos moradores", "legendas_falas")
	_switch(left, "Texto maior nos diálogos", "legendas_grandes")
	_switch(left, "Mostrar falas completas de imediato", "texto_imediato")
	_switch(left, "Reduzir animações da interface", "reduzir_movimento")
	var right := _column(cols, "Câmera e mira")
	var views := OptionButton.new()
	views.custom_minimum_size.x = 190
	for key: String in VIEW_NAMES:
		views.add_item(VIEW_NAMES[key])
		if key == _options.visao:
			views.select(views.item_count - 1)
	views.item_selected.connect(func(i: int) -> void: _set_opt("visao", VIEW_NAMES.keys()[i]))
	_views = views
	_add_control(_row(right, "Vista (tecla V)"), views, "Vista da câmera")
	_slider(right, "Campo de visão em 1ª pessoa", "campo_visao", 60.0, 100.0)
	_slider(right, "Balanço da cabeça em 1ª pessoa", "balanco", 0.0, 1.0)
	_switch(right, "Inverter o eixo vertical", "inverter_y")
	_slider(right, "Sensibilidade da câmera", "sens_camera", 0.08, 0.8)
	_slider(right, "Tamanho da mira", "mira_tamanho", 0.6, 1.8)
	var colors := _row(right, "Cor da mira")
	var swatch := OptionButton.new()
	swatch.custom_minimum_size.x = 190
	var keys: Array = HudCrosshair.COLORS.keys()
	for i in keys.size():
		swatch.add_item(String(keys[i]).capitalize())
		if keys[i] == _options.mira_cor:
			swatch.select(i)
	swatch.item_selected.connect(func(i: int) -> void: _set_opt("mira_cor", keys[i]))
	_add_control(colors, swatch, "Cor da mira")
	_switch(right, "Linha do cano ao mirar", "mira_linha")
	_preview = Reticle.new()
	_preview.options = _options
	_preview.custom_minimum_size.y = 70
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_preview)
	var footer := HBoxContainer.new()
	var info := "A qualidade gráfica será aplicada na próxima partida." if in_game else "Use as setas ou o direcional para navegar."
	var note := UI.label(info, UI.BODY, 21, UI.DIM)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(note)
	footer.add_spacer(false)
	_controls = ControlsPanel.new()
	_controls.setup(_options)
	_controls.visible = false
	_controls.option_changed.connect(_set_opt)
	_controls.closed.connect(func() -> void:
		col.show()
		_keys_button.grab_focus())
	_keys_button = UI.button("Controles", func() -> void:
		col.hide()
		_controls.open())
	_keys_button.custom_minimum_size.x = 220
	footer.add_theme_constant_override("separation", 16)
	footer.add_child(_keys_button)
	var back := UI.button("Voltar", close, true)
	back.custom_minimum_size.x = 220
	footer.add_child(back)
	col.add_child(footer)
	add_child(_controls)
	_controls.add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # a moldura já é a deste painel


func _section(text: String) -> Label:
	return UI.label(text.to_upper(), UI.HEAD, 34, UI.TEAL)


func _column(parent: Control, title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 11)
	col.add_child(_section(title))
	col.add_child(UI.rule())
	parent.add_child(col)
	return col


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UI.label(text, UI.BODY, 22)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	parent.add_child(row)
	return row


func _add_control(row: Control, c: Control, title: String) -> void:
	c.accessibility_name = title
	c.custom_minimum_size.y = 47
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if c is OptionButton:
		c.get_popup().theme = UI.theme()
	row.add_child(c)


func _switch(col: Control, title: String, key: String) -> void:
	var b := CheckButton.new()
	b.text = title
	b.button_pressed = bool(_options[key])
	b.toggled.connect(func(on: bool) -> void: _set_opt(key, on))
	_add_control(col, b, title)


func _slider(col: Control, title: String, key: String, lo: float, hi: float) -> void:
	var row := _row(col, title)
	var val := float(_options[key])
	var value := UI.label(_slider_value(key, val), UI.MED, 24, UI.GOLD)
	row.add_child(value)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = (hi - lo) / 100.0
	sl.value = val
	sl.accessibility_name = title
	sl.custom_minimum_size = Vector2(300, 28)
	sl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	sl.value_changed.connect(func(x: float) -> void:
		value.text = _slider_value(key, x)
		_set_opt(key, x))
	col.add_child(sl)


func _slider_value(key: String, x: float) -> String:
	if key == "campo_visao":
		return "%d°" % roundi(x)
	return ("%.2f" % x).replace(".", ",") if key == "sens_camera" else "%d%%" % roundi(x * 100.0)


func open() -> void:
	# a tecla V pode ter trocado a vista depois que este painel foi montado
	_options["visao"] = load_options()["visao"]
	_options["ombro"] = load_options()["ombro"]
	_views.select(VIEW_NAMES.keys().find(_options["visao"]))
	show()
	_picker.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _input(ev: InputEvent) -> void:
	if visible and not _controls.visible and ev.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _set_opt(key: String, val: Variant) -> void:
	_options[key] = val
	var cf := ConfigFile.new()
	for k: String in _options:
		cf.set_value("opcoes", k, _options[k])
	if cf.save(OPTIONS_PATH) != OK:
		_hint.text = "Não foi possível salvar as opções neste dispositivo."
		_hint.add_theme_color_override("font_color", UI.ACCENT)
	apply_options(_options, not in_game)
	_preview.queue_redraw()
	changed.emit(_options)


## Grava uma opção só, trocada fora deste painel (tecla V).
static func store(key: String, val: Variant) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tool="):
			return
	var cf := ConfigFile.new()
	cf.load(OPTIONS_PATH)
	cf.set_value("opcoes", key, val)
	cf.save(OPTIONS_PATH)


static func load_options() -> Dictionary:
	var o := {"tela_cheia": false, "vsync": true, "inverter_y": false, "sens_camera": 0.28, "volume": 0.8, "volume_vozes": 1.0,
		"mira_tamanho": 1.0, "mira_cor": "branco", "mira_linha": true, "qualidade": DB.cfg("grafico.qualidade", "media"),
		"visao": "isometrica", "campo_visao": 80.0, "balanco": 0.5,
		"sens_controle": 1.0, "sens_mira": 1.0, "correr_alterna": false, "agachar_alterna": false, "ombro": "direito",
		"legendas_falas": false, "legendas_grandes": false, "texto_imediato": false, "reduzir_movimento": false}
	var cf := ConfigFile.new()
	if cf.load(OPTIONS_PATH) == OK:
		for k: String in o:
			o[k] = cf.get_value("opcoes", k, o[k])
	if not QUALITY.has(o["qualidade"]):
		o["qualidade"] = "media"
	if not VIEW_NAMES.has(o["visao"]):
		o["visao"] = "isometrica"
	return o


static func apply_options(o: Dictionary, apply_quality := true) -> void:
	if apply_quality and QUALITY.has(o.get("qualidade", "")):
		DB.config["grafico"]["qualidade"] = o["qualidade"]
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(o["tela_cheia"]) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and (bool(o["tela_cheia"]) or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(want)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(o["vsync"]) else DisplayServer.VSYNC_DISABLED)
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(o["volume"]), 0.0001)))
	AudioServer.set_bus_volume_db(Voices.ensure_bus(), linear_to_db(maxf(float(o["volume_vozes"]), 0.0001)))


class Reticle extends Control:
	var options: Dictionary

	func _draw() -> void:
		var c := size * 0.5
		var col: Color = HudCrosshair.COLORS.get(options.mira_cor, UI.TXT)
		var k := float(options.mira_tamanho)
		draw_style_box(UI.tile(Color("14263a")), Rect2(Vector2.ZERO, size))
		for i in 4:
			var d := Vector2.from_angle(i * TAU / 4.0)
			draw_line(c + d * 10 * k, c + d * 25 * k, col, 2.5 * k, true)
		if options.mira_linha:
			draw_line(c + Vector2(-82, 55), c + Vector2(-16, 11) * k, Color(col, 0.58), 2, true)
		draw_circle(c, k * 2, col, true, -1, true)
