class_name TitleScreen
extends CanvasLayer
## Abertura do jogo: antes de cair na cidade, uma tela de título com a baía de Costa Verde ao
## entardecer (morros, prédios com janelas acendendo, mar com reflexo, tudo desenhado aqui
## mesmo, sem imagem de fora) e o menu: Novo jogo, Continuar, Opções e Sair. Teclado (setas,
## Enter, Esc) ou mouse.
## Quem começa a partida é o main.gd: escolher Novo jogo chama main.start_game({}) e Continuar
## chama main.start_game({"continuar": true}). A tela fica por cima mostrando "Carregando…"
## até a partida existir e então some.

signal start_requested(opts: Dictionary)

const ACCENT := Color("ff6b4a")
const TXT := Color(0.96, 0.95, 0.93)
const DIM := Color("c9d1d9")
const QUALITY := {"baixa": "Baixa", "media": "Média", "alta": "Alta", "ultra": "Ultra"}
const QUALITY_NOTE := {
	"baixa": "Prioriza a fluidez. Sombras mais curtas e menos vegetação ao longe.",
	"media": "Equilíbrio entre alcance, nitidez e desempenho.",
	"alta": "Resolução nativa, sombras distantes e reflexos em tempo real.",
	"ultra": "Neblina volumétrica e sombras de alta precisão. Exige mais da placa de vídeo."
}
const OPTIONS_PATH := "user://opcoes.cfg"
const SAVE_PATH := "user://save/partida.json"

var f_title: Font
var f_med: Font
var f_body: Font
var bg: Backdrop
var menu: VBoxContainer
var options_panel: PanelContainer
var loading: Label
var _items: Array = []         # [Button, id, habilitado]
var _sel := 0
var _busy := false
var _hint: Label
var _options_hint: Label
var _quality_note: Label
var _save_status: Label
var _stick_dir := 0              # analógico no menu: só anda um item por empurrada
var main: Node


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	f_title = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_med = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	apply_options(load_options())
	bg = Backdrop.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 110
	col.offset_top = -342
	col.offset_right = 930
	col.offset_bottom = 342
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var sup := _label("COSTA VERDE    /    2026", f_med, 26, Color("ffb095"))
	col.add_child(sup)
	var t := _label("CIDADES VIVAS", f_title, 140, TXT)
	t.add_theme_constant_override("line_spacing", -20)
	col.add_child(t)
	var bar := ColorRect.new()
	bar.color = ACCENT
	bar.custom_minimum_size = Vector2(140, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 56)
	col.add_child(gap)
	menu = VBoxContainer.new()
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.add_theme_constant_override("separation", 8)
	col.add_child(menu)
	var has_save := FileAccess.file_exists(SAVE_PATH)
	_add_item("NOVO JOGO", "novo", true)
	_add_item("CONTINUAR", "continuar", has_save)
	_add_item("OPÇÕES", "opcoes", true)
	_add_item("SAIR", "sair", true)
	if has_save:
		_sel = 1
		_save_status = _label("Último salvamento  ·  " + _save_time(), f_body, 20, DIM)
	else:
		_save_status = _label("Use F5 durante a partida para salvar.", f_body, 20, DIM)
	col.add_child(_save_status)
	var foot := _label("18+    Violência, crime e temas adultos", f_body, 21, DIM)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 110
	foot.offset_top = -64
	foot.offset_right = 1000
	foot.offset_bottom = -36
	add_child(foot)
	var hint := _label("", f_med, 23, DIM)
	_hint = hint
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -620
	hint.offset_top = -64
	hint.offset_right = -60
	hint.offset_bottom = -36
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	loading = _label("", f_med, 34, TXT)
	loading.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	loading.offset_left = -700
	loading.offset_top = -130
	loading.offset_right = -60
	loading.offset_bottom = -80
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(loading)
	_build_options()
	_refresh()
	_update_hint()


func _save_time() -> String:
	var seconds := FileAccess.get_modified_time(SAVE_PATH) + int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(seconds)
	return "%02d/%02d/%04d às %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


func _label(text: String, f: Font, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _menu_style(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("ff7958") if selected else Color(0.016, 0.026, 0.053, 0.45)
	s.border_width_left = 5
	s.border_color = Color("ffe1c6") if selected else Color(1, 1, 1, 0.18)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.set_corner_radius_all(4)
	return s


func _add_item(text: String, id: String, enabled: bool) -> void:
	var b := Button.new()
	var idx := _items.size()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	b.disabled = not enabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(410, 74)
	b.add_theme_font_override("font", f_title)
	b.add_theme_font_size_override("font_size", 38)
	b.add_theme_color_override("font_color", TXT)
	b.add_theme_color_override("font_disabled_color", Color("a09da7"))
	for state in ["focus", "pressed", "hover", "hover_pressed"]:
		b.add_theme_color_override("font_%s_color" % state, Color("16111f"))
		b.add_theme_stylebox_override(state, _menu_style(true))
	b.add_theme_stylebox_override("normal", _menu_style(false))
	b.add_theme_stylebox_override("disabled", _menu_style(false))
	if not enabled:
		b.tooltip_text = "Nenhuma partida salva"
	b.focus_entered.connect(func() -> void: _sel = idx)
	b.mouse_entered.connect(func() -> void:
		if enabled and not _busy and not options_panel.visible:
			b.grab_focus())
	b.pressed.connect(func() -> void:
		_sel = idx
		_activate())
	menu.add_child(b)
	_items.append([b, id, enabled])


func _refresh() -> void:
	if not options_panel.visible:
		(_items[_sel][0] as Button).grab_focus()


func _move(step: int) -> void:
	for _i in _items.size():
		_sel = posmod(_sel + step, _items.size())
		if _items[_sel][2]:
			_refresh()
			break


func _update_hint() -> void:
	if options_panel.visible:
		_hint.text = "%s  Voltar" % (Pad.label("b") if Pad.active else "Esc")
	else:
		_hint.text = "Direcional   Escolher      %s   Confirmar" % Pad.label("a") if Pad.active else "↑ ↓   Escolher      Enter   Confirmar"


func _input(ev: InputEvent) -> void:
	# Também detectar a troca quando o botão consome a tecla antes de _unhandled_input.
	if Pad.note(ev):
		_update_hint()
	if _busy or options_panel.visible:
		return
	if ev is InputEventKey and ev.is_pressed():
		var k := (ev as InputEventKey).keycode
		if k == KEY_DOWN or k == KEY_UP:
			_move(1 if k == KEY_DOWN else -1)
			get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_pad_input(ev)


func _unhandled_input(ev: InputEvent) -> void:
	if not _busy and options_panel.visible and ev is InputEventJoypadButton:
		_pad_input(ev)
		return
	if _busy or not (ev is InputEventKey) or not ev.is_pressed():
		return
	var k := (ev as InputEventKey).physical_keycode
	if options_panel.visible:
		if k == KEY_ESCAPE:
			_close_options()
		return
	if k in [KEY_DOWN, KEY_S]:
		_move(1)
	elif k in [KEY_UP, KEY_W]:
		_move(-1)
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_activate()
	get_viewport().set_input_as_handled()


## Controle no menu: direcional ou analógico escolhe, ✕/A confirma, ○/B volta das opções.
## Dentro das opções a navegação é a do Godot (foco), que já entende o controle.
func _pad_input(ev: InputEvent) -> void:
	var step := 0
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_Y:
			return
		var dir := 0 if absf(m.axis_value) < 0.5 else signi(int(signf(m.axis_value)))
		if dir == _stick_dir:
			return
		_stick_dir = dir
		step = dir
	else:
		var b := ev as InputEventJoypadButton
		if not b.pressed:
			return
		if options_panel.visible:
			if b.button_index == JOY_BUTTON_B:
				_close_options()
				get_viewport().set_input_as_handled()
			return
		match b.button_index:
			JOY_BUTTON_DPAD_DOWN:
				step = 1
			JOY_BUTTON_DPAD_UP:
				step = -1
			JOY_BUTTON_A, JOY_BUTTON_START:
				_activate()
				get_viewport().set_input_as_handled()
				return
	if step != 0 and not options_panel.visible:
		_move(step)
		get_viewport().set_input_as_handled()


func _activate() -> void:
	if _busy or options_panel.visible:
		return
	var it: Array = _items[_sel]
	if not bool(it[2]):
		return
	match String(it[1]):
		"novo":
			_start({})
		"continuar":
			_start({"continuar": true})
		"opcoes":
			options_panel.visible = true
			menu.visible = false
			_save_status.visible = false
			_update_hint()
			_first_focus(options_panel)
		"sair":
			get_tree().quit()


func _start(opts: Dictionary) -> void:
	_busy = true
	_hint.visible = false
	menu.modulate.a = 0.35
	loading.text = "Carregando Porto Aurora…"
	# deixa a tela desenhar o "Carregando" antes de travar montando a cidade
	for i in 3:
		await get_tree().process_frame
	start_requested.emit(opts)
	if main and main.has_method("start_game"):
		main.call("start_game", opts)
	for i in 4:
		await get_tree().process_frame
	var tw := create_tween()
	for c in get_children():
		if c is CanvasItem:
			tw.parallel().tween_property(c, "modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


# ------------------------------------------------------------------ opções

func _build_options() -> void:
	options_panel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.045, 0.063, 0.10, 0.97)
	s.set_corner_radius_all(12)
	s.border_color = ACCENT
	s.border_width_top = 5
	s.content_margin_left = 30
	s.content_margin_right = 30
	s.content_margin_top = 22
	s.content_margin_bottom = 22
	options_panel.add_theme_stylebox_override("panel", s)
	options_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	options_panel.offset_left = -880
	options_panel.offset_top = -430
	options_panel.offset_right = -110
	options_panel.offset_bottom = 430
	options_panel.visible = false
	add_child(options_panel)
	var o := load_options()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	options_panel.add_child(v)
	v.add_child(_label("OPÇÕES", f_title, 46, TXT))
	var row := HBoxContainer.new()
	var quality := _label("Qualidade gráfica", f_body, 24, TXT)
	quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quality.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(quality)
	var picker := OptionButton.new()
	picker.name = "Qualidade"
	picker.custom_minimum_size.x = 220
	for key: String in QUALITY:
		picker.add_item(QUALITY[key])
		if key == o["qualidade"]:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(i: int) -> void:
		var key: String = QUALITY.keys()[i]
		_quality_note.text = QUALITY_NOTE[key]
		_set_opt("qualidade", key))
	row.add_child(_style_ctrl(picker))
	v.add_child(row)
	_quality_note = _label(QUALITY_NOTE[o["qualidade"]], f_body, 19, DIM)
	_quality_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quality_note.custom_minimum_size.y = 48
	v.add_child(_quality_note)
	var fs := CheckButton.new()
	fs.text = "Tela cheia"
	fs.button_pressed = bool(o["tela_cheia"])
	fs.toggled.connect(func(on: bool) -> void: _set_opt("tela_cheia", on))
	v.add_child(_style_ctrl(fs))
	var vs := CheckButton.new()
	vs.text = "Sincronia vertical (VSync)"
	vs.button_pressed = bool(o["vsync"])
	vs.toggled.connect(func(on: bool) -> void: _set_opt("vsync", on))
	v.add_child(_style_ctrl(vs))
	var inv := CheckButton.new()
	inv.text = "Inverter o eixo vertical da câmera"
	inv.button_pressed = bool(o["inverter_y"])
	inv.toggled.connect(func(on: bool) -> void: _set_opt("inverter_y", on))
	v.add_child(_style_ctrl(inv))
	v.add_child(_slider("Sensibilidade da câmera", "sens_camera", 0.08, 0.8, float(o["sens_camera"])))
	v.add_child(_slider("Volume geral", "volume", 0.0, 1.0, float(o["volume"])))
	# mira das armas (hud_crosshair.gd)
	v.add_child(_slider("Tamanho da mira", "mira_tamanho", 0.6, 1.8, float(o["mira_tamanho"])))
	var cor := HBoxContainer.new()
	cor.add_theme_constant_override("separation", 16)
	cor.add_child(_label("Cor da mira", f_body, 20, DIM))
	var ob := OptionButton.new()
	var keys: Array = HudCrosshair.COLORS.keys()
	for i in keys.size():
		ob.add_item(String(keys[i]).capitalize(), i)
		if keys[i] == String(o["mira_cor"]):
			ob.select(i)
	ob.item_selected.connect(func(i: int) -> void: _set_opt("mira_cor", keys[i]))
	cor.add_child(_style_ctrl(ob))
	v.add_child(cor)
	var ln := CheckButton.new()
	ln.text = "Linha do cano ao mirar"
	ln.button_pressed = bool(o["mira_linha"])
	ln.toggled.connect(func(on: bool) -> void: _set_opt("mira_linha", on))
	v.add_child(_style_ctrl(ln))
	_options_hint = _label("As alterações são salvas automaticamente.", f_body, 19, DIM)
	_options_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_options_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(_options_hint)
	var back := Button.new()
	back.text = "Voltar"
	back.pressed.connect(_close_options)
	v.add_child(_style_ctrl(back))


func _first_focus(n: Node) -> bool:
	for c in n.get_children():
		if c is BaseButton or c is Range:
			(c as Control).grab_focus()
			return true
		if _first_focus(c):
			return true
	return false


func _style_ctrl(c: Control) -> Control:
	c.add_theme_font_override("font", f_body)
	c.add_theme_font_size_override("font_size", 22)
	c.add_theme_color_override("font_color", TXT)
	c.custom_minimum_size.y = 44
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(1, 0.5, 0.3, 0.09)
	ring.set_corner_radius_all(5)
	ring.set_border_width_all(2)
	ring.border_color = ACCENT
	c.add_theme_stylebox_override("focus", ring)
	if c is OptionButton:
		(c as OptionButton).get_popup().add_theme_font_override("font", f_body)
		(c as OptionButton).get_popup().add_theme_font_size_override("font_size", 22)
	return c


func _slider(text: String, key: String, lo: float, hi: float, val: float) -> Control:
	var h := VBoxContainer.new()
	var row := HBoxContainer.new()
	var caption := _label(text, f_body, 21, DIM)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var value := _label(_slider_value(key, val), f_med, 22, TXT)
	row.add_child(value)
	h.add_child(row)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = (hi - lo) / 100.0
	sl.value = val
	sl.custom_minimum_size = Vector2(480, 24)
	sl.value_changed.connect(func(x: float) -> void:
		value.text = _slider_value(key, x)
		_set_opt(key, x))
	h.add_child(_style_ctrl(sl))
	return h


func _slider_value(key: String, x: float) -> String:
	return ("%.2f" % x).replace(".", ",") if key == "sens_camera" else "%d%%" % roundi(x * 100.0)


func _close_options() -> void:
	options_panel.visible = false
	menu.visible = true
	_save_status.visible = true
	_refresh()
	_update_hint()


func _set_opt(key: String, val: Variant) -> void:
	var o := load_options()
	o[key] = val
	var cf := ConfigFile.new()
	for k: String in o:
		cf.set_value("opcoes", k, o[k])
	if cf.save(OPTIONS_PATH) != OK:
		_options_hint.text = "Não foi possível salvar as opções neste dispositivo."
		_options_hint.add_theme_color_override("font_color", ACCENT)
	apply_options(o)


static func load_options() -> Dictionary:
	var o := {"tela_cheia": false, "vsync": true, "inverter_y": false, "sens_camera": 0.28, "volume": 0.8,
		"mira_tamanho": 1.0, "mira_cor": "branco", "mira_linha": true, "qualidade": DB.cfg("grafico.qualidade", "media")}
	var cf := ConfigFile.new()
	if cf.load(OPTIONS_PATH) == OK:
		for k: String in o:
			o[k] = cf.get_value("opcoes", k, o[k])
	if not QUALITY.has(o["qualidade"]):
		o["qualidade"] = "media"
	return o


static func apply_options(o: Dictionary) -> void:
	if QUALITY.has(o.get("qualidade", "")):
		DB.config["grafico"]["qualidade"] = o["qualidade"]
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(o["tela_cheia"]) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and (bool(o["tela_cheia"]) or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(want)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(o["vsync"]) else DisplayServer.VSYNC_DISABLED)
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(o["volume"]), 0.0001)))


# ------------------------------------------------------------------ fundo

## A baía ao entardecer, desenhada à mão: céu em degradê, sol baixo, nuvens finas, morros em
## camadas, prédios com janelas acendendo aos poucos e o mar com o reflexo tremendo.
class Backdrop:
	extends Control
	var t := 0.0
	var _next_frame := 0.0
	var _hills: Array = []       # por camada: PackedFloat32Array de alturas (0..1)
	var _towers: Array = []      # [x (0..1), largura, altura, semente]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 20260302
		for layer in 3:
			var h := PackedFloat32Array()
			var n := 64
			var ph := rng.randf() * 10.0
			for i in n + 1:
				var x := float(i) / n
				var y := 0.5 + 0.28 * sin(x * (3.0 + layer) + ph) + 0.12 * sin(x * (11.0 + layer * 3.0) + ph * 2.0) + 0.05 * sin(x * 31.0 + ph)
				h.append(clampf(y, 0.05, 1.0))
			_hills.append(h)
		var x := 0.38
		while x < 0.98:
			var w := rng.randf_range(0.012, 0.03)
			var tall := rng.randf_range(0.05, 0.22) * (1.4 if x > 0.55 and x < 0.8 else 1.0)
			_towers.append([x, w, tall, rng.randi()])
			x += w + rng.randf_range(0.0, 0.008)

	func _process(delta: float) -> void:
		t += delta
		if t >= _next_frame:
			_next_frame = t + 1.0 / 30.0
			queue_redraw()

	func _draw() -> void:
		var W := size.x
		var H := size.y
		var hz := H * 0.64              # linha do horizonte
		# céu: faixas finas de cor (índigo em cima, coral e dourado embaixo)
		var top := Color("1b1733")
		var mid := Color("7a3b5e")
		var low := Color("f08a5d")
		var glow := Color("ffc98a")
		_vgrad(Rect2(0, 0, W, hz), [[0.0, top], [0.55, mid], [0.9, low], [1.0, glow]])
		# sol baixo atrás dos morros
		var sun := Vector2(W * 0.68, hz - H * 0.035)
		for k in 6:
			draw_circle(sun, H * (0.16 - k * 0.022), Color(1.0, 0.82, 0.6, 0.06 + k * 0.03))
		draw_circle(sun, H * 0.05, Color("ffe2b8"))
		# nuvens finas passando
		for i in 7:
			var cy := H * (0.12 + i * 0.06)
			var cx := fposmod(W * (0.15 * i) + t * (6.0 + i * 2.0), W * 1.4) - W * 0.2
			var cw := W * (0.18 + 0.05 * (i % 3))
			var ca := 0.10 + 0.05 * (i % 2)
			draw_rect(Rect2(cx, cy, cw, 3.0 + (i % 3)), Color(1.0, 0.8, 0.75, ca))
			draw_rect(Rect2(cx + cw * 0.2, cy + 5, cw * 0.6, 2.0), Color(1.0, 0.75, 0.7, ca * 0.7))
		# morros em camadas (mais longe = mais claro e roxo)
		var hill_cols := [Color("6a3f63"), Color("472a4a"), Color("2a1b33")]
		var hill_h := [0.16, 0.12, 0.07]
		for L in 3:
			var hs: PackedFloat32Array = _hills[L]
			var pts := PackedVector2Array()
			var drift := sin(t * 0.05 + L) * 6.0 * (L + 1)
			pts.append(Vector2(-20, hz + 2))
			for i in hs.size():
				pts.append(Vector2(float(i) / (hs.size() - 1) * (W + 40) - 20 + drift, hz - hs[i] * H * hill_h[L]))
			pts.append(Vector2(W + 20, hz + 2))
			draw_colored_polygon(pts, hill_cols[L])
		# prédios da orla com janelas
		var night := clampf(t / 6.0, 0.0, 1.0)
		for tw: Array in _towers:
			var x: float = tw[0] * W
			var w: float = tw[1] * W
			var h: float = tw[2] * H
			var r := Rect2(x, hz - h, w, h + 2)
			draw_rect(r, Color("1c1424"))
			var rng := RandomNumberGenerator.new()
			rng.seed = tw[3]
			var cols := maxi(int(w / 7.0), 1)
			var rows := maxi(int(h / 9.0), 1)
			for ry in rows:
				for cx in cols:
					var lit_at := rng.randf()
					if lit_at > night * 0.48:
						continue
					var wx := x + 3 + cx * (w - 4) / cols
					var wy := hz - h + 5 + ry * 9.0
					draw_rect(Rect2(wx, wy, 3, 4), Color(1.0, 0.84, 0.55, 0.85))
		# mar
		draw_rect(Rect2(0, hz, W, H - hz), Color("1a1a33"))
		_vgrad(Rect2(0, hz, W, H - hz), [[0.0, Color("3a2b4f")], [1.0, Color("0f1226")]])
		# reflexo do sol: tracinhos que tremem
		for i in 46:
			var a := float(i) / 46.0
			var y := hz + 4 + pow(a, 1.4) * (H - hz) * 0.9
			var wob := sin(t * 1.8 + i * 1.7) * 10.0 * (0.4 + a)
			var w := (40.0 + 140.0 * a) * (0.6 + 0.4 * sin(t * 0.9 + i * 2.3))
			draw_rect(Rect2(sun.x - w * 0.5 + wob, y, w, 2.0 + a * 2.0), Color(1.0, 0.78, 0.55, 0.35 * (1.0 - a) + 0.05))
		# luzes da cidade refletidas
		for tw: Array in _towers:
			var x: float = tw[0] * W + tw[1] * W * 0.5
			var a := 0.08 + 0.05 * sin(t * 2.0 + x)
			draw_rect(Rect2(x - 1.5, hz + 3, 3, H * 0.05), Color(1.0, 0.8, 0.5, a * night))
		# Ponte sobre a baía. A pista, os estais e os faróis seguem a mesma fuga.
		var deck := H * 0.76
		var ink := Color("121326")
		for i in 2:
			var mast := Vector2(W * (0.63 + i * 0.26), deck)
			var peak := mast - Vector2(0.0, H * 0.18)
			draw_rect(Rect2(peak - Vector2(6, 0), Vector2(12, H * 0.25)), ink)
			for cable in range(1, 10):
				for side in [-1, 1]:
					var foot := mast + Vector2(side * cable * W * 0.014, 0)
					draw_line(peak + Vector2(0, (10 - cable) * 6), foot, ink, 2.4, true)
			draw_circle(peak, 3.0, Color("ff805a"))
			draw_line(mast + Vector2(0, 0.07 * H), mast + Vector2(0, 0.13 * H), Color(0.05, 0.04, 0.11, 0.38), 13.0)
		draw_rect(Rect2(W * 0.36, deck, W * 0.64, 9.0), ink)
		for car in 16:
			var x := W * (0.36 + fposmod(car * 0.123 + t * 0.014, 0.64))
			draw_rect(Rect2(x, deck - 3, 8, 3), Color("ffc98a"))
		# escurece à esquerda para o texto ler bem
		var shade := Color(0.02, 0.02, 0.05, 0.6)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W * 0.6, 0), Vector2(W * 0.6, H), Vector2(0, H)]),
			PackedColorArray([shade, Color(shade, 0.0), Color(shade, 0.0), shade]))
		draw_rect(Rect2(0, H - 110, W, 110), Color(0, 0, 0, 0.25))

	## Degradê vertical suave (sem faixas): um quadrilátero por trecho, com cor nos vértices.
	func _vgrad(r: Rect2, stops: Array) -> void:
		for i in range(1, stops.size()):
			var a: Array = stops[i - 1]
			var b: Array = stops[i]
			var y0: float = r.position.y + r.size.y * float(a[0])
			var y1: float = r.position.y + r.size.y * float(b[0])
			draw_polygon(PackedVector2Array([Vector2(r.position.x, y0), Vector2(r.end.x, y0), Vector2(r.end.x, y1), Vector2(r.position.x, y1)]),
				PackedColorArray([a[1], a[1], b[1], b[1]]))
