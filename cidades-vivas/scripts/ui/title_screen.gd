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
const DIM := Color(0.74, 0.74, 0.78)
const OPTIONS_PATH := "user://opcoes.cfg"
const Journal = preload("res://scripts/story/journal.gd")
const SAVE_PATH := "user://save/partida.json"

var f_title: Font
var f_med: Font
var f_body: Font
var bg: Backdrop
var menu: VBoxContainer
var options_panel: PanelContainer
var loading: Label
var _items: Array = []         # [Label, id, habilitado]
var _sel := 0
var _busy := false
var _hint: Label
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
	col.offset_top = -300
	col.offset_right = 900
	col.offset_bottom = 300
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var sup := _label("COSTA VERDE  ·  2026", f_med, 24, Color(1, 1, 1, 0.75))
	col.add_child(sup)
	var t := _label("CIDADES VIVAS", f_title, 118, TXT)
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
	menu.add_theme_constant_override("separation", 6)
	col.add_child(menu)
	var has_save := FileAccess.file_exists(SAVE_PATH) or Journal.has_checkpoint()
	_add_item("MARÉ ALTA  ·  NOVO JOGO", "novo", true)
	_add_item("CONTINUAR", "continuar", has_save)
	_add_item("MUNDO LIVRE", "livre", true)
	_add_item("PERSONALIZAR BASTOS", "bastos", true)
	_add_item("OPÇÕES", "opcoes", true)
	_add_item("SAIR", "sair", true)
	var foot := _label("Jogo para maiores de 18 anos. Violência, crime e temas adultos.", f_body, 17, Color(1, 1, 1, 0.55))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 110
	foot.offset_top = -64
	foot.offset_right = 1000
	foot.offset_bottom = -36
	add_child(foot)
	var hint := _label("↑ ↓  escolher     Enter  confirmar", f_med, 20, Color(1, 1, 1, 0.6))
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


func _add_item(text: String, id: String, enabled: bool) -> void:
	var l := _label(text, f_title, 44, TXT)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	var idx := _items.size()
	l.mouse_entered.connect(func() -> void:
		if not _busy and not options_panel.visible:
			_sel = idx
			_refresh())
	l.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_sel = idx
			_activate())
	menu.add_child(l)
	_items.append([l, id, enabled])


func _refresh() -> void:
	for i in _items.size():
		var l: Label = _items[i][0]
		var on: bool = _items[i][2]
		var sel := i == _sel
		l.add_theme_color_override("font_color", (ACCENT if sel else TXT) if on else Color(1, 1, 1, 0.28))
		var base := String(l.text).trim_prefix("— ")
		l.text = ("— " + base) if sel else base
		if i == 1 and not on and sel:
			l.tooltip_text = "Nenhum jogo salvo ainda"


func _unhandled_input(ev: InputEvent) -> void:
	if Pad.note(ev):
		_hint.text = ("↑ ↓  escolher     %s  confirmar" % Pad.label("a")) if Pad.active else "↑ ↓  escolher     Enter  confirmar"
	if not _busy and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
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
		_sel = (_sel + 1) % _items.size()
		_refresh()
	elif k in [KEY_UP, KEY_W]:
		_sel = posmod(_sel - 1, _items.size())
		_refresh()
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
		_sel = posmod(_sel + step, _items.size())
		_refresh()
		get_viewport().set_input_as_handled()


func _activate() -> void:
	if _busy:
		return
	var it: Array = _items[_sel]
	if not bool(it[2]):
		return
	match String(it[1]):
		"novo":
			if Journal.has_checkpoint():
				_confirm_new_story()
			else:
				_start({"historia": true})
		"livre":
			_start({})
		"continuar":
			_start({"continuar": true})
		"bastos":
			_busy = true
			var creator := preload("res://scripts/ui/bastos_editor.gd").new()
			creator.tree_exited.connect(func() -> void: _busy = false, CONNECT_ONE_SHOT)
			add_child(creator)
		"opcoes":
			options_panel.visible = true
			menu.modulate.a = 0.35
			if Pad.active:
				_first_focus(options_panel)
		"sair":
			get_tree().quit()


func _confirm_new_story() -> void:
	_busy = true
	var confirm := ConfirmationDialog.new()
	confirm.title = "Recomeçar Maré Alta?"
	confirm.dialog_text = "A nova partida substitui o checkpoint atual da história."
	confirm.ok_button_text = "Recomeçar"
	confirm.cancel_button_text = "Voltar"
	add_child(confirm)
	confirm.confirmed.connect(func() -> void:
		confirm.queue_free()
		_start({"historia": true}), CONNECT_ONE_SHOT)
	confirm.canceled.connect(func() -> void:
		_busy = false
		confirm.queue_free(), CONNECT_ONE_SHOT)
	confirm.popup_centered()


func _start(opts: Dictionary) -> void:
	_busy = true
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
	s.bg_color = Color(0.04, 0.05, 0.07, 0.88)
	s.set_corner_radius_all(10)
	s.border_color = Color(1, 1, 1, 0.1)
	s.set_border_width_all(1)
	s.content_margin_left = 30
	s.content_margin_right = 30
	s.content_margin_top = 22
	s.content_margin_bottom = 22
	options_panel.add_theme_stylebox_override("panel", s)
	options_panel.set_anchors_preset(Control.PRESET_CENTER)
	options_panel.offset_left = -60
	options_panel.offset_top = -310
	options_panel.offset_right = 560
	options_panel.offset_bottom = 310
	options_panel.visible = false
	add_child(options_panel)
	var o := load_options()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	options_panel.add_child(v)
	v.add_child(_label("OPÇÕES", f_title, 40, TXT))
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
	var back := Button.new()
	back.text = "Voltar (Esc)"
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
	return c


func _slider(text: String, key: String, lo: float, hi: float, val: float) -> Control:
	var h := VBoxContainer.new()
	h.add_child(_label(text, f_body, 20, DIM))
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = (hi - lo) / 100.0
	sl.value = val
	sl.custom_minimum_size = Vector2(480, 24)
	sl.value_changed.connect(func(x: float) -> void: _set_opt(key, x))
	h.add_child(sl)
	return h


func _close_options() -> void:
	options_panel.visible = false
	menu.modulate.a = 1.0


func _set_opt(key: String, val: Variant) -> void:
	var o := load_options()
	o[key] = val
	var cf := ConfigFile.new()
	for k: String in o:
		cf.set_value("opcoes", k, o[k])
	cf.save(OPTIONS_PATH)
	apply_options(o)


static func load_options() -> Dictionary:
	var o := {"tela_cheia": false, "vsync": true, "inverter_y": false, "sens_camera": 0.28, "volume": 0.8,
		"mira_tamanho": 1.0, "mira_cor": "branco", "mira_linha": true}
	var cf := ConfigFile.new()
	if cf.load(OPTIONS_PATH) == OK:
		for k: String in o:
			o[k] = cf.get_value("opcoes", k, o[k])
	return o


static func apply_options(o: Dictionary) -> void:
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
					if lit_at > night * 0.75 or rng.randf() < 0.35:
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
