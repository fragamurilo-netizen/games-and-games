class_name StateMap
extends Control
## Tela do mapa do estado de Costa Verde (tecla M): a imagem assada (mapa.dat) com arrastar e
## zoom, nomes das cidades, vilas, bairros, rios, lagos, ilhas, marcos e rodovias, e o jogador.
## Clique marca o destino do teleporte; o botão Teleportar (Enter, ou △ no controle) leva até lá.
## De perto desenha também as ruas e os prédios gerados de cada célula. O minimapa do HUD usa
## draw_world() para mostrar o mapa gerado fora da fatia de Porto Aurora.

const MIN_ZOOM := 0.012        ## px por metro (o estado inteiro na tela)
const MAX_ZOOM := 3.0
const DETAIL_ZOOM := 0.45      ## a partir daqui entram ruas e prédios das células
const SEA := Color("0d2a3f")
const ROAD_COL := [Color("c9c4b8"), Color("e8dcc0"), Color("a39e94"), Color("f2c46b"), Color("f5a84a"),
	Color("b08a62"), Color("8a8580"), Color("bdbdbd"), Color("a88d6c"), Color("d0d0d0")]
const BUILDING_COL := Color("6f6a64")

var game: Node
var costa: CostaVerde
var tex: ImageTexture
var zoom := 0.05
var center := Vector2.ZERO
var f_title: Font
var f_body: Font
var _hover := ""
var _rpress := Vector2.INF       # onde o botão direito desceu (clique sem arrastar marca destino)
var _lpress := Vector2.INF       # clique esquerdo sem arrastar marca o teleporte
var _mouse := Vector2.INF
var _pin := Vector2.INF          # destino do teleporte, em metros (x, z)
var _pin_name := ""
var _caption := ""
var teleport_armed := false      # o botão foi apertado: o próximo clique teleporta
var _btn: Button
var _controls: HBoxContainer
var _cursor_keys := false
const FOOTER := 104.0
var _labels: Array = []          # [texto, Vector2 mundo, tipo]

static var _cell_meshes: Dictionary = {}   # Vector2i -> ArrayMesh 2D (ruas e prédios)


func setup(g: Node, cv: CostaVerde) -> void:
	game = g
	costa = cv
	name = "MapaDoEstado"
	# pai é um CanvasLayer: âncoras E margens, senão o tamanho fica 0 e o mapa sai cortado no canto
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	f_title = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	tex = cv.map_texture()
	_collect_labels()
	_build_button()


func _collect_labels() -> void:
	var m: Dictionary = costa.data.meta
	for c: Dictionary in m.get("cidades", []):
		_labels.append([String(c["nome"]), _v2(c["c"]), "vila" if c.get("vila", false) else "cidade"])
	for d: Dictionary in m.get("bairros", []):
		if String(d["nome"]) != String(d["cidade"]):
			_labels.append([String(d["nome"]), _v2(d["c"]), "bairro"])
	for r: Dictionary in m.get("rios", []):
		var pts: Array = r["pts"]
		if not pts.is_empty():
			var p: Array = pts[pts.size() / 2]
			_labels.append([String(r["nome"]), Vector2(float(p[0]), float(p[1])), "agua"])
	for l: Dictionary in m.get("lagos", []):
		var s := Vector2.ZERO
		for p: Array in l["pts"]:
			s += Vector2(float(p[0]), float(p[1]))
		_labels.append([String(l["nome"]), s / maxf((l["pts"] as Array).size(), 1.0), "agua"])
	for i: Dictionary in m.get("ilhas", []):
		_labels.append([String(i["nome"]), _v2(i["c"]), "ilha"])
	for k: Dictionary in m.get("marcos", []):
		_labels.append([String(k["nome"]), _v2(k["c"]), "marco"])
	for r: Dictionary in m.get("rodovias", []):
		if String(r.get("id", "")) != "":
			_labels.append([String(r["id"]), _v2(r["c"]), "rodovia"])


static func _v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


# ------------------------------------------------------------------ abrir e fechar

func open() -> void:
	visible = true
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var p: Vector3 = game.player.global_position
	center = Vector2(p.x, p.z)
	zoom = 0.08
	_cursor_keys = false
	_hover = ""
	_mouse = Vector2.INF
	_rpress = Vector2.INF
	_lpress = Vector2.INF
	teleport_armed = false
	get_tree().paused = true
	_layout_chrome()
	_refresh_ui()
	queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("mapa") or ev.is_action_pressed("pausar") \
			or ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		close()
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_A:
		# controle: marca (ou tira) o destino na mira do centro
		_toggle_waypoint(size * 0.5)
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
		shortcut_teleport()
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo \
			and not (ev as InputEventKey).ctrl_pressed and not (ev as InputEventKey).alt_pressed \
			and ((ev as InputEventKey).keycode == KEY_ENTER or (ev as InputEventKey).keycode == KEY_KP_ENTER):
		shortcut_teleport()
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK:
		_recenter()
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed:
		var key := ev as InputEventKey
		match key.keycode:
			KEY_HOME:
				_recenter()
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				_zoom(1.25)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom(0.8)
			KEY_SPACE:
				if not key.echo:
					_toggle_waypoint(size * 0.5)
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
				_cursor_keys = true
				var dir := Vector2.RIGHT if key.keycode == KEY_RIGHT else Vector2.LEFT
				if key.keycode == KEY_UP or key.keycode == KEY_DOWN:
					dir = Vector2.UP if key.keycode == KEY_UP else Vector2.DOWN
				center += dir * (110.0 if key.shift_pressed else 45.0) / zoom
				_hover = costa.place_name(Vector3(center.x, 0, center.y))
				queue_redraw()
			_:
				return
		get_viewport().set_input_as_handled()


func _recenter() -> void:
	var p: Vector3 = game.player.global_position
	center = Vector2(p.x, p.z)
	_hover = costa.place_name(p)
	queue_redraw()


func _zoom(factor: float) -> void:
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	queue_redraw()


## Controle: analógico esquerdo anda pelo mapa, gatilhos dão zoom (R2 aproxima, L2 afasta).
func _process(delta: float) -> void:
	if not visible or not Pad.active:
		return
	var ls := Pad.stick(false)
	var d := Pad.dev()
	var z := 0.0
	if d >= 0:
		z = Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
	if ls == Vector2.ZERO and absf(z) < 0.1:
		return
	center += ls * 700.0 * delta / maxf(zoom, MIN_ZOOM)
	if absf(z) >= 0.1:
		zoom = clampf(zoom * pow(2.2, z * delta), MIN_ZOOM, MAX_ZOOM)
	_hover = costa.place_name(Vector3(center.x, 0, center.y))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED and visible:
		size = get_viewport_rect().size
		_layout_chrome()
		queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		var rb := ev as InputEventMouseButton
		if rb.pressed:
			_rpress = rb.position
		elif _rpress != Vector2.INF and rb.position.distance_to(_rpress) < 6.0:
			_toggle_waypoint(rb.position)
			_rpress = Vector2.INF
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var lb := ev as InputEventMouseButton
		if lb.pressed:
			_lpress = lb.position
		elif _lpress != Vector2.INF and lb.position.distance_to(_lpress) < 6.0:
			_map_click(lb.position)
			_lpress = Vector2.INF
		else:
			_lpress = Vector2.INF
	if ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		var k := 1.0
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			k = 1.25
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			k = 0.8
		if k != 1.0:
			# o ponto embaixo do mouse fica parado
			var before := _to_world(mb.position)
			zoom = clampf(zoom * k, MIN_ZOOM, MAX_ZOOM)
			center += before - _to_world(mb.position)
			queue_redraw()
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		_mouse = mm.position
		_cursor_keys = false
		if mm.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			center -= mm.relative / zoom
		var w := _to_world(mm.position)
		_hover = costa.place_name(Vector3(w.x, 0, w.y))
		queue_redraw()


func _to_screen(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * zoom


func _to_world(s: Vector2) -> Vector2:
	return center + (s - size * 0.5) / zoom


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	var d := costa.data
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var x0 := _to_screen(Vector2(d.x0, d.z0))
	draw_texture_rect(tex, Rect2(x0, Vector2(d.w, d.h) * d.res * zoom), false)
	if zoom >= DETAIL_ZOOM:
		var a := _to_world(Vector2.ZERO)
		var b := _to_world(size)
		var c0 := CostaVerde.cell_of(Vector3(a.x, 0, a.y))
		var c1 := CostaVerde.cell_of(Vector3(b.x, 0, b.y))
		if (c1.x - c0.x + 1) * (c1.y - c0.y + 1) <= 120:
			draw_set_transform(size * 0.5 - center * zoom, 0.0, Vector2(zoom, zoom))
			# no máximo algumas células novas por quadro (cada uma leva alguns ms para montar)
			var budget := 6
			var pending := false
			for cz in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var k := Vector2i(cx, cz)
					var got: Variant = cached_cell_mesh(k)
					if got is bool:
						if budget <= 0:
							pending = true
							continue
						budget -= 1
						got = cell_mesh(costa, k)
					if got:
						draw_mesh(got, null)
			if pending:
				queue_redraw.call_deferred()
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_labels()
	_draw_waypoint()
	_draw_pin()
	_draw_player()
	if Pad.active or _cursor_keys:
		_draw_pad_cross()
	if teleport_armed and _mouse != Vector2.INF and not _ui_blocks(_mouse):
		draw_arc(_mouse, 13.0, 0.0, TAU, 24, Color("3cc8c0"), 2.0, true)
	# barra de baixo: indicação do destino e o botão Teleportar (filho, à direita)
	_layout_chrome()
	draw_rect(Rect2(0, size.y - FOOTER, size.x, FOOTER), Color("0c1421f5"))
	draw_rect(Rect2(0, size.y - FOOTER, size.x, 2), Color("354657"))
	var cap_col := Color("9ef0ea") if _pin != Vector2.INF or teleport_armed else Color(0.85, 0.86, 0.86)
	draw_string(f_body, Vector2(36, size.y - 61), _caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 280.0, 24, cap_col)
	var hint := "Setas ou arraste para mover    ·    + / −  Zoom    ·    Home  Centralizar    ·    Espaço ou botão direito  GPS    ·    Enter  Teleportar    ·    M ou Esc  Fechar"
	if Pad.active:
		hint = "Analógico move  ·  %s aproxima, %s afasta  ·  %s marca o GPS  ·  %s teleporta  ·  %s volta para você  ·  %s fecha" % [
			Pad.label("rt"), Pad.label("lt"), Pad.label("a"), Pad.label("y"), Pad.label("rs"), Pad.label("b")]
	draw_string(f_body, Vector2(36, size.y - 23), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 288.0, 20, Color("b4c4d6"))
	# A faixa protege os nomes da cidade e da posição do ponteiro sobre as áreas claras.
	draw_rect(Rect2(0, 0, size.x, 84), Color("0c1421ef"))
	draw_rect(Rect2(36, 21, 5, 42), Color("ff7958"))
	draw_string(f_title, Vector2(58, 56), "COSTA VERDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 39, Color.WHITE)
	if _hover != "":
		draw_string(f_body, Vector2(330, 51), _hover, HORIZONTAL_ALIGNMENT_LEFT, size.x - 810.0, 23, Color("ccdae7"))
	_draw_scale()


func _draw_labels() -> void:
	var view := Rect2(Vector2(-200, -40), size + Vector2(400, 80))
	for l: Array in _labels:
		var kind: String = l[2]
		var size_px := _label_px(kind)
		var col := Color(1, 1, 1)
		match kind:
			"vila":
				col = Color(0.95, 0.93, 0.86)
			"bairro":
				col = Color(0.92, 0.92, 0.9)
			"agua":
				col = Color(0.62, 0.84, 1.0)
			"ilha":
				col = Color(0.9, 0.95, 0.85)
			"marco":
				col = Color(1.0, 0.86, 0.6)
		if size_px == 0:
			continue
		var sp := _to_screen(l[1])
		if not view.has_point(sp):
			continue
		var font := f_title if kind in ["cidade", "rodovia"] else f_body
		var text: String = (l[0] as String).to_upper() if kind == "cidade" else l[0]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var at := sp - Vector2(w * 0.5, -size_px * 0.35)
		if kind == "rodovia":
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color("1d6b3a"))
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color(1, 1, 1, 0.9), false, 1.5)
		elif kind == "marco":
			draw_circle(sp, 3.5, col)
			at.y -= 10
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0, 0, 0, 0.6))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


## Botão direito sem arrastar: marca o destino do GPS ali (ou tira, se clicar perto dele).
func _toggle_waypoint(sp: Vector2) -> void:
	if _ui_blocks(sp):
		return
	var hud: Node = game.get("hud")
	if hud == null or not hud.has_method("set_waypoint"):
		return
	var cur: Vector3 = hud.get("waypoint")
	if cur != Vector3.INF and _to_screen(Vector2(cur.x, cur.z)).distance_to(sp) < 14.0:
		hud.call("set_waypoint", Vector3.INF)
	else:
		var w := _to_world(sp)
		hud.call("set_waypoint", Vector3(w.x, 0.0, w.y))
	queue_redraw()


func _draw_pad_cross() -> void:
	var c := size * 0.5
	var col := Color(1, 1, 1, 0.85)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 6.0, c + d * 18.0, Color(0, 0, 0, 0.5), 4.0, true)
		draw_line(c + d * 6.0, c + d * 18.0, col, 2.0, true)


func _label_px(kind: String) -> int:
	match kind:
		"cidade":
			return int(clampf(26.0 + zoom * 60.0, 26.0, 46.0))
		"vila":
			return 15 if zoom > 0.03 else 0
		"bairro":
			return 15 if zoom > 0.14 else 0
		"agua":
			return 15 if zoom > 0.03 else 0
		"ilha":
			return 14 if zoom > 0.025 else 0
		"marco":
			return 13 if zoom > 0.09 else 0
		"rodovia":
			return 13 if zoom > 0.04 else 0
	return 0


func _draw_waypoint() -> void:
	var hud: Node = game.get("hud")
	if hud == null:
		return
	var wp: Vector3 = hud.get("waypoint")
	if wp == Vector3.INF:
		return
	var sp := _to_screen(Vector2(wp.x, wp.z))
	var col := Color("ff5d8f")
	draw_colored_polygon(PackedVector2Array([sp, sp + Vector2(-9, -16), sp + Vector2(9, -16)]), col)
	draw_circle(sp + Vector2(0, -20), 11.0, col)
	draw_circle(sp + Vector2(0, -20), 4.0, Color.WHITE)


func _draw_pin() -> void:
	if _pin == Vector2.INF:
		return
	var sp := _to_screen(_pin)
	if sp.x < -30.0 or sp.y < -30.0 or sp.x > size.x + 30.0 or sp.y > size.y + 30.0:
		return
	var col := Color("3cc8c0")
	draw_line(sp + Vector2(-16, 0), sp + Vector2(16, 0), Color(0, 0, 0, 0.45), 4.0, true)
	draw_line(sp + Vector2(0, -16), sp + Vector2(0, 16), Color(0, 0, 0, 0.45), 4.0, true)
	draw_line(sp + Vector2(-16, 0), sp + Vector2(16, 0), col, 2.2, true)
	draw_line(sp + Vector2(0, -16), sp + Vector2(0, 16), col, 2.2, true)
	draw_arc(sp, 11.0, 0.0, TAU, 28, col, 2.2, true)
	draw_circle(sp, 3.2, Color.WHITE)
	if _pin_name != "":
		draw_string(f_body, sp + Vector2(16, -6), _pin_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d7fffb"))


func _draw_player() -> void:
	var p: Vector3 = game.player.global_position
	var sp := _to_screen(Vector2(p.x, p.z))
	var cam: CameraRig = game.camera
	var f := cam.forward_flat()
	var ang := atan2(f.z, f.x)
	var pts := PackedVector2Array([Vector2(13, 0), Vector2(-8, 8), Vector2(-4, 0), Vector2(-8, -8)])
	for i in pts.size():
		pts[i] = sp + pts[i].rotated(ang)
	draw_circle(sp, 15.0, Color(1, 0.42, 0.29, 0.25))
	draw_colored_polygon(pts, Color("ff6b4a"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1), 2.0)


func _draw_scale() -> void:
	var m := 1000.0
	for cand: float in [100.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0]:
		if cand * zoom >= 80.0:
			m = cand
			break
	var px := m * zoom
	var at := Vector2(size.x - 318 - px, 59)
	draw_line(at, at + Vector2(px, 0), Color(1, 1, 1), 3.0)
	var txt := ("%d km" % int(m / 1000.0)) if m >= 1000.0 else ("%d m" % int(m))
	draw_string(f_body, at + Vector2(0, -8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))


# ------------------------------------------------------------------ teleporte

func _build_button() -> void:
	_controls = HBoxContainer.new()
	_controls.add_theme_constant_override("separation", 8)
	add_child(_controls)
	_map_button("−", "Afastar", _zoom.bind(0.8))
	_map_button("+", "Aproximar", _zoom.bind(1.25))
	_map_button("Centralizar", "Voltar ao jogador", _recenter)
	_btn = Button.new()
	_btn.name = "Teleportar"
	_btn.text = "Teleportar"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_btn.add_theme_font_override("font", f_title)
	_btn.add_theme_font_size_override("font_size", 22)
	_btn.add_theme_color_override("font_color", Color.WHITE)
	_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	_btn.add_theme_color_override("font_focus_color", Color.WHITE)
	_btn.pressed.connect(_on_teleport_pressed)
	add_child(_btn)
	_refresh_ui()


func _map_button(caption: String, hint: String, action: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.tooltip_text = hint
	b.custom_minimum_size = Vector2(50, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", f_title)
	b.add_theme_font_size_override("font_size", 23 if caption.length() > 1 else 30)
	b.add_theme_stylebox_override("normal", _style_of(Color("202d3c")))
	b.add_theme_stylebox_override("hover", _style_of(Color("224d58")))
	b.pressed.connect(action)
	_controls.add_child(b)


func _layout_chrome() -> void:
	if _btn == null:
		return
	_controls.position = Vector2(size.x - 278.0, 18.0)
	_btn.position = Vector2(size.x - 234.0, size.y - 80.0)
	_btn.size = Vector2(200.0, 56.0)


func _style_of(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(8)
	s.border_color = Color(1, 1, 1, 0.22)
	s.set_border_width_all(1)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _refresh_ui() -> void:
	if _btn == null:
		return
	var bg := Color(0.14, 0.15, 0.17, 0.96)
	var hover := Color(0.22, 0.23, 0.26, 0.98)
	if teleport_armed and _pin == Vector2.INF:
		_caption = "Modo teleporte: clique em qualquer ponto do mapa"
		_btn.text = "Clique no destino"
		bg = Color("0e6e68")
		hover = Color("14988f")
	elif _pin != Vector2.INF:
		var p: Vector3 = game.player.global_position
		var d := Vector2(p.x - _pin.x, p.z - _pin.y).length()
		var dist := ("%d m" % int(round(d))) if d < 950.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")
		var nome := _pin_name if _pin_name != "" else "ponto marcado"
		_caption = "Destino: %s  ·  %s" % [nome, dist]
		_btn.text = "Teleportar"
		bg = Color("ff6b4a")
		hover = Color("ff8668")
	else:
		_caption = "Clique para escolher o destino do teleporte. O GPS aparece em rosa." if not Pad.active else "Mire no destino para teleportar ou marcar o GPS."
		_btn.text = "Teleportar"
	var text_color := Color("17101b") if _pin != Vector2.INF else Color.WHITE
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_btn.add_theme_color_override(state, text_color)
	var normal := _style_of(bg)
	var hot := _style_of(hover)
	var down := _style_of(bg.darkened(0.08))
	_btn.add_theme_stylebox_override("normal", normal)
	_btn.add_theme_stylebox_override("hover", hot)
	_btn.add_theme_stylebox_override("pressed", down)
	_btn.add_theme_stylebox_override("focus", normal)
	_layout_chrome()


func destination_text() -> String:
	return _caption


func pin_world() -> Vector2:
	return _pin


func _ui_blocks(sp: Vector2) -> bool:
	if sp.y > size.y - FOOTER or sp.y < 84.0:
		return true
	return _btn != null and Rect2(_btn.position, _btn.size).has_point(sp)


func _snap_label(sp: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 1.0e9
	for l: Array in _labels:
		var kind: String = l[2]
		var px := _label_px(kind)
		if px == 0:
			continue
		var at: Vector2 = l[1]
		var d := _to_screen(at).distance_to(sp)
		var reach := float(px) + 12.0
		if d <= reach and d < bd:
			bd = d
			best = at
	return best


func _map_click(sp: Vector2) -> void:
	if _ui_blocks(sp):
		return
	var snapped := _snap_label(sp)
	if snapped != Vector2.INF:
		click_world(snapped, _label_text(snapped))
		return
	click_world(_to_world(sp))


func _label_text(at: Vector2) -> String:
	for l: Array in _labels:
		if (l[1] as Vector2).distance_to(at) < 0.5:
			return String(l[0])
	return ""


## Clique no mapa: marca o destino. No modo teleporte, vai na hora.
func click_world(xz: Vector2, nome := "") -> void:
	if teleport_armed and _pin == Vector2.INF:
		_set_pin(xz, nome)
		confirm_teleport()
		return
	mark_world(xz, nome)


func mark_world(xz: Vector2, nome := "") -> void:
	teleport_armed = false
	_set_pin(xz, nome)
	_refresh_ui()
	queue_redraw()


func _set_pin(xz: Vector2, nome := "") -> void:
	_pin = xz
	_pin_name = nome if nome != "" else costa.place_name(Vector3(xz.x, 0.0, xz.y))


func press_teleport() -> void:
	_on_teleport_pressed()


func _on_teleport_pressed() -> void:
	if _pin != Vector2.INF:
		confirm_teleport()
		return
	teleport_armed = not teleport_armed
	_refresh_ui()
	queue_redraw()


## Enter ou △: teleporta para o ponto marcado ou, se não houver, para o centro da tela.
func shortcut_teleport() -> void:
	if _pin == Vector2.INF:
		_set_pin(center)
	confirm_teleport()


## Leva o jogador ao ponto marcado, fecha o mapa e devolve se foi.
func confirm_teleport() -> bool:
	if _pin == Vector2.INF:
		teleport_armed = true
		_refresh_ui()
		queue_redraw()
		return false
	var xz := _pin
	var chosen := _pin_name
	_pin = Vector2.INF
	_pin_name = ""
	teleport_armed = false
	var landed: Vector3 = game.teleport_player(xz)
	close()
	var nome := chosen
	if nome == "" and game.has_method("place_name"):
		nome = String(game.place_name(landed))
	if game.hud:
		game.hud.toast("Teleportou para %s." % nome if nome != "" else "Teleportou.", "info")
	return true


# ------------------------------------------------------------------ células (ruas e prédios em 2D)

## Cores do mapa de perto (minimapa e mapa do estado com zoom): asfalto escuro com calçada clara,
## faixas pintadas, faixa de pedestre, trilhos, telhados por tipo de prédio com sombra e piscina,
## praças, campos, cemitérios e copas de árvore nas matas.
const ASPHALT := [Color("6a6e75"), Color("5e626a"), Color("b3ab9e"), Color("575b62"), Color("50545b"),
	Color("a88c68"), Color("8b857c"), Color("5b5f65"), Color("94826a"), Color("d2cdc2")]
const SIDEWALK := Color("d9d3c6")
const CURB := Color("a29c90")
const SHOULDER := Color("8e8f8b")
const BRIDGE := Color("3b3f45")
const PAINT_W := Color(0.96, 0.96, 0.93, 0.92)
const PAINT_Y := Color(0.98, 0.78, 0.25, 0.95)
const SHADOW := Color(0, 0, 0, 0.24)
const SHADOW_OFF := Vector2(1.4, 1.9)
## telhado por tipo de prédio ("tipos_predio" do mundo.json)
const ROOF := {
	"casa": Color("b5694b"), "sobrado": Color("a65f47"), "predio": Color("8e949c"), "torre": Color("7c8693"),
	"comercio": Color("9aa6a7"), "barraco": Color("9c7f69"), "bloco": Color("a49e93"), "galpao": Color("aab2b7"),
	"conteineres": Color("b5573f"), "mansao": Color("6d7e89"), "chale": Color("7b5b45"), "enxaimel": Color("8d503b"),
	"igreja": Color("d9d0be"), "campus": Color("bcae93"), "lamina": Color("7f8b9a"), "ministerio": Color("cbc4b4"),
	"palacio": Color("dbd4c2"), "terminal": Color("a9b1b6"), "hangar": Color("9ba4a9"), "estadio": Color("b9bdb6"),
	"sitio": Color("a3694c"), "celeiro": Color("8f4132"), "posto": Color("e2e2de"), "palafita": Color("8f765a"),
	"usina": Color("8b9090"),
}
const PITCHED := ["casa", "sobrado", "chale", "enxaimel", "sitio", "celeiro", "mansao", "barraco", "palafita", "igreja"]
const RIBBED := ["galpao", "hangar", "terminal", "usina"]
const FLAT_TOP := ["predio", "torre", "bloco", "lamina", "comercio", "ministerio", "campus"]
## telhado dos prédios de serviço (CivicPlan), forte para achar de longe
const CIVIC_ROOF := {
	"hospital": Color("eceae6"), "upa": Color("eceae6"), "posto_saude": Color("e6e3de"),
	"delegacia": Color("3f5a86"), "batalhao": Color("3a5079"), "base_policia": Color("466394"),
	"bombeiros": Color("b8453a"), "creche": Color("d9b44a"), "faculdade": Color("c9a24a"), "escola": Color("d4ad48"),
	"hotel": Color("8a6aa3"), "pousada": Color("9a7bb0"), "supermercado": Color("d98a3d"), "atacarejo": Color("cf7d33"),
}
## copas por bioma: [espaço médio entre árvores (m), raio mínimo, raio máximo, cor]
static var TREES := {
	WorldData.MATA: [8.0, 3.0, 4.8, Color("2f5a2a")], WorldData.AMAZONIA: [7.0, 3.4, 5.4, Color("28522a")],
	WorldData.PARQUE: [14.0, 2.8, 4.2, Color("3d6b33")], WorldData.EUCALIPTO: [6.5, 1.8, 2.6, Color("4a6b3c")],
	WorldData.BANANAL: [6.5, 1.9, 2.6, Color("5c7f33")], WorldData.MANGUE: [7.5, 2.2, 3.4, Color("3e5d3a")],
	WorldData.RESTINGA: [13.0, 1.8, 2.8, Color("5b7444")], WorldData.CERRADO: [15.0, 2.0, 3.6, Color("667a42")],
	WorldData.PASTO: [38.0, 2.6, 4.0, Color("466e35")], WorldData.CAMPO_ALTO: [34.0, 1.8, 2.6, Color("5a7046")],
	WorldData.LAVOURA: [60.0, 2.4, 3.6, Color("4b6f37")], WorldData.CANA: [70.0, 2.4, 3.4, Color("4b6f37")],
}
const MAX_CELL_MESHES := 600


## Triângulos coloridos de uma camada (metros x, z).
class Tris:
	var v := PackedVector2Array()
	var c := PackedColorArray()

	func tri(a: Vector2, b: Vector2, d: Vector2, col: Color) -> void:
		v.append(a)
		v.append(b)
		v.append(d)
		c.append(col)
		c.append(col)
		c.append(col)

	func quad(a: Vector2, b: Vector2, d: Vector2, e: Vector2, col: Color) -> void:
		tri(a, b, d, col)
		tri(a, d, e, col)

	## Retângulo de centro p e meio-eixos ux, uz.
	func box(p: Vector2, ux: Vector2, uz: Vector2, col: Color) -> void:
		quad(p - ux - uz, p + ux - uz, p + ux + uz, p - ux + uz, col)

	## Faixa de a até b com meia largura hw.
	func seg(a: Vector2, b: Vector2, hw: float, col: Color) -> void:
		var t := b - a
		var l := t.length()
		if l < 0.01:
			return
		var n := Vector2(-t.y, t.x) / l * hw
		quad(a - n, a + n, b + n, b - n, col)

	func disc(p: Vector2, r: float, col: Color, sides := 8) -> void:
		var prev := p + Vector2(r, 0)
		for i in range(1, sides + 1):
			var q := p + Vector2(r, 0).rotated(TAU * i / sides)
			tri(p, prev, q, col)
			prev = q

	func ring(p: Vector2, r: float, hw: float, col: Color, sides := 20) -> void:
		var prev := p + Vector2(r, 0)
		for i in range(1, sides + 1):
			var q := p + Vector2(r, 0).rotated(TAU * i / sides)
			seg(prev, q, hw, col)
			prev = q

	## Contorno de um retângulo (linhas de campo, muretas).
	func frame(p: Vector2, ux: Vector2, uz: Vector2, hw: float, col: Color) -> void:
		var k := [p - ux - uz, p + ux - uz, p + ux + uz, p - ux + uz]
		for i in 4:
			seg(k[i], k[(i + 1) % 4], hw, col)

	func add(o: Tris) -> void:
		v.append_array(o.v)
		c.append_array(o.c)


static func _rnd(i: int, j: int, s: int) -> float:
	return float(hash(Vector3i(i, j, s)) & 0xFFFF) / 65535.0


static func cached_cell_mesh(k: Vector2i) -> Variant:
	## A malha da célula se já foi feita (pode ser null: célula vazia); false se ainda não.
	return _cell_meshes[k] if _cell_meshes.has(k) else false


static func cell_mesh(cv: CostaVerde, k: Vector2i) -> ArrayMesh:
	## Malha 2D (metros x, z) com o que tem na célula, em camadas: chão (copas, praças, campos),
	## calçada, meio-fio, asfalto, pintura, sombra e telhados. Feita uma vez e guardada.
	if _cell_meshes.has(k):
		return _cell_meshes[k]
	var d := cv.data
	var ground := Tris.new()
	var casing := Tris.new()
	var curb := Tris.new()
	var asphalt := Tris.new()
	var paint := Tris.new()
	var shade := Tris.new()
	var roofs := Tris.new()
	_cell_trees(d, k, ground)
	_cell_areas(d, k, ground)
	_cell_roads(d, k, casing, curb, asphalt, paint)
	_cell_buildings(d, k, shade, roofs)
	var all := Tris.new()
	for t: Tris in [ground, casing, curb, asphalt, paint, shade, roofs]:
		all.add(t)
	var verts := all.v
	var cols := all.c
	var mesh: ArrayMesh = null
	if not verts.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_COLOR] = cols
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cell_meshes[k] = mesh
	if _cell_meshes.size() > MAX_CELL_MESHES:
		_cell_meshes.erase(_cell_meshes.keys()[0])
	return mesh


static func _cell_trees(d: WorldData, k: Vector2i, out: Tris) -> void:
	## Copas de árvore nos biomas de mata, num sorteio fixo por célula: sombra, copa e brilho.
	var step := 6.0
	var n := int(WorldData.CELL / step)
	var x0 := k.x * WorldData.CELL
	var z0 := k.y * WorldData.CELL
	var shadows := Tris.new()
	var tops := Tris.new()
	var shine := Tris.new()
	for j in n:
		for i in n:
			var gx := k.x * n + i
			var gz := k.y * n + j
			var x := x0 + (i + _rnd(gx, gz, 1)) * step
			var z := z0 + (j + _rnd(gx, gz, 2)) * step
			var b := d.biome_at(x, z)
			if not TREES.has(b):
				continue
			if (d.flags_at(x, z) & (WorldData.F_AGUA | WorldData.F_URB)) != 0:
				continue
			var sp: Array = TREES[b]
			var keep := minf(1.0, step * step / (float(sp[0]) * float(sp[0])))
			if _rnd(gx, gz, 3) > keep:
				continue
			var r := lerpf(sp[1], sp[2], _rnd(gx, gz, 4))
			var col: Color = (sp[3] as Color).lightened((_rnd(gx, gz, 5) - 0.5) * 0.16)
			var p := Vector2(x, z)
			shadows.disc(p + Vector2(r * 0.3, r * 0.4), r, Color(0.05, 0.1, 0.04, 0.35), 6)
			tops.disc(p, r, col, 7)
			shine.disc(p - Vector2(r * 0.3, r * 0.3), r * 0.45, col.lightened(0.14), 5)
	out.add(shadows)
	out.add(tops)
	out.add(shine)


static func _cell_areas(d: WorldData, k: Vector2i, out: Tris) -> void:
	## Praças (piso, grama, caminhos e chafariz), campos com as linhas, cemitérios com as covas.
	for a: Dictionary in d.areas_in_cell(k.x, k.y):
		var c := Vector2(float(a["x"]), float(a["z"]))
		if CostaVerde.cell_of(Vector3(c.x, 0, c.y)) != k:
			continue
		var rot: float = a["rot"]
		var ax := Vector2(cos(rot), -sin(rot))
		var az := Vector2(sin(rot), cos(rot))
		var hw: float = float(a["w"]) * 0.5
		var hd: float = float(a["d"]) * 0.5
		match String(a["tipo"]):
			"praca":
				var path := Color("dbd1b8")
				out.box(c, ax * hw, az * hd, Color("cfc5ad"))
				out.box(c, ax * maxf(hw - 1.6, 0.5), az * maxf(hd - 1.6, 0.5), Color("86ad62"))
				out.seg(c - ax * hw, c + ax * hw, 1.1, path)
				out.seg(c - az * hd, c + az * hd, 1.1, path)
				out.seg(c - ax * hw - az * hd, c + ax * hw + az * hd, 0.8, path)
				out.seg(c + ax * hw - az * hd, c - ax * hw + az * hd, 0.8, path)
				var rr := minf(hw, hd)
				out.disc(c, rr * 0.24, path, 12)
				out.disc(c, rr * 0.11, Color("7fb6cf"), 10)
			"campo_grama", "campo_terra":
				var grama := String(a["tipo"]) == "campo_grama"
				out.box(c, ax * hw, az * hd, Color("6aa24f") if grama else Color("b88e5f"))
				if grama:
					# faixas de corte da grama
					var nst := int(hw / 4.0)
					for s in range(-nst, nst, 2):
						out.box(c + ax * (s * 4.0 + 2.0), ax * 2.0, az * hd, Color("74ab58"))
				var line := Color(1, 1, 1, 0.85)
				var iw := maxf(hw - 2.0, 1.0)
				var idp := maxf(hd - 2.0, 1.0)
				var along_x := iw >= idp
				out.frame(c, ax * iw, az * idp, 0.18, line)
				if along_x:
					out.seg(c - az * idp, c + az * idp, 0.18, line)
				else:
					out.seg(c - ax * iw, c + ax * iw, 0.18, line)
				out.ring(c, minf(iw, idp) * 0.22, 0.18, line)
			"cemiterio":
				out.box(c, ax * hw, az * hd, Color("a6b293"))
				out.frame(c, ax * hw, az * hd, 0.35, Color("c9c3b6"))
				out.seg(c - az * hd, c + az * hd, 1.2, Color("d4ccb9"))
				var cols := int((hw - 3.0) / 2.6)
				var rows := int((hd - 3.0) / 3.6)
				for rj in range(-rows, rows + 1):
					for ri in range(-cols, cols + 1):
						if absi(ri) == 0:
							continue
						out.box(c + ax * (ri * 2.6) + az * (rj * 3.6), ax * 0.55, az * 1.1, Color("d7d2c8"))
			"escola":
				out.box(c, ax * hw, az * hd, Color("cdc4b0"))
				# quadra poliesportiva num canto do pátio
				var qw := minf(hw * 0.45, 9.0)
				var qd := minf(hd * 0.45, 15.0)
				var qc := c + ax * (hw - qw - 1.5) + az * (hd - qd - 1.5)
				out.box(qc, ax * qw, az * qd, Color("4f8a6a"))
				out.frame(qc, ax * (qw - 0.6), az * (qd - 0.6), 0.12, Color(1, 1, 1, 0.85))
				out.seg(qc - ax * (qw - 0.6), qc + ax * (qw - 0.6), 0.12, Color(1, 1, 1, 0.85))
			"rodoviaria":
				out.box(c, ax * hw, az * hd, Color("9d9f9c"))
				var bays := int(hw / 4.0)
				for s in range(-bays, bays + 1):
					out.seg(c + ax * (s * 4.0) - az * hd * 0.2, c + ax * (s * 4.0) + az * hd * 0.6, 0.12, PAINT_W)
			_:
				out.box(c, ax * hw, az * hd, Color("b9b3a5"))


static func _jkey(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))


static func _cell_roads(d: WorldData, k: Vector2i, casing: Tris, curb: Tris, asphalt: Tris, paint: Tris) -> void:
	var roads := d.roads_in_cell(k.x, k.y)
	# em cada cruzamento: meia largura (com calçada) das vias que chegam nele, por via
	var junc := {}
	for rd: Dictionary in roads:
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		for i in pts.size():
			if (fl[i] & WorldData.V_JUNCTION) != 0:
				var key := _jkey(pts[i])
				if not junc.has(key):
					junc[key] = []
				(junc[key] as Array).append([int(rd["id"]), float(rd["hw"])])
	for rd: Dictionary in roads:
		var cls := int(rd["cls"])
		var hw: float = rd["hw"]
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		var col: Color = ASPHALT[cls % ASPHALT.size()]
		var edge := 0.0
		var edge_col := CURB
		match cls:
			WorldData.RUA, WorldData.AVENIDA:
				edge = WorldData.SIDEWALK[cls]
				edge_col = SIDEWALK
			WorldData.RODOVIA, WorldData.RODOVIA_DUPLA, WorldData.PISTA_AVIAO:
				edge = 1.6
				edge_col = SHOULDER
			WorldData.ESTRADA_TERRA, WorldData.VICINAL:
				edge = 0.9
				edge_col = col.darkened(0.16)
			WorldData.VIELA:
				edge = 0.5
			WorldData.FERROVIA:
				edge = 1.0
				edge_col = Color("9a948a")
			WorldData.PASSARELA:
				edge = 0.3
				edge_col = Color("8f8a80")
		var segs: Array = []      # [a, b] sem túnel
		for i in pts.size() - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
				continue
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			segs.append([a, b])
			var bridge := (fl[i] & fl[i + 1] & WorldData.V_BRIDGE) != 0
			var ec := BRIDGE if bridge else edge_col
			var ew := edge + (0.9 if bridge else 0.0)
			casing.seg(a, b, hw + ew, ec)
			casing.disc(b, hw + ew, ec)
			if i == 0 or (fl[i] & WorldData.V_TUNNEL) != 0:
				casing.disc(a, hw + ew, ec)
			if cls == WorldData.RUA or cls == WorldData.AVENIDA:
				curb.seg(a, b, hw + 0.35, CURB)
				curb.disc(b, hw + 0.35, CURB)
				curb.disc(a, hw + 0.35, CURB)
			asphalt.seg(a, b, hw, col)
			asphalt.disc(b, hw, col)
			asphalt.disc(a, hw, col)
		if segs.is_empty():
			continue
		# onde a pintura para: perto dos cruzamentos (raio = via mais larga que cruza + calçada)
		var stops: Array = []
		var cross_at: Array = []
		for i in pts.size():
			if (fl[i] & WorldData.V_JUNCTION) == 0:
				continue
			var other := 0.0
			for e: Array in junc.get(_jkey(pts[i]), []):
				if int(e[0]) != int(rd["id"]):
					other = maxf(other, float(e[1]))
			if other <= 0.0:
				continue
			var p := Vector2(pts[i].x, pts[i].z)
			stops.append([p, other + 3.0])
			# faixa de pedestre logo antes do cruzamento, nas duas pontas de rua e avenida
			if cls == WorldData.RUA or cls == WorldData.AVENIDA:
				for nb in [i - 1, i + 1]:
					if nb < 0 or nb >= pts.size():
						continue
					var q := Vector2(pts[nb].x, pts[nb].z)
					var t := q - p
					var dist: float = other + float(WorldData.SIDEWALK[cls]) + 1.8
					if t.length() > dist + 2.0:
						cross_at.append([p + t.normalized() * dist, t.normalized()])
		match cls:
			WorldData.RUA:
				_stripe(paint, segs, 0.0, 0.14, 3.0, 5.0, PAINT_Y, stops)
			WorldData.AVENIDA:
				_stripe(paint, segs, 0.32, 0.12, 1.0, 0.0, PAINT_Y, stops)
				_stripe(paint, segs, -0.32, 0.12, 1.0, 0.0, PAINT_Y, stops)
				_stripe(paint, segs, hw * 0.5, 0.12, 3.0, 4.0, PAINT_W, stops)
				_stripe(paint, segs, -hw * 0.5, 0.12, 3.0, 4.0, PAINT_W, stops)
			WorldData.RODOVIA:
				_stripe(paint, segs, 0.0, 0.15, 4.0, 6.0, PAINT_Y, stops)
				_stripe(paint, segs, hw - 0.4, 0.12, 1.0, 0.0, PAINT_W, stops)
				_stripe(paint, segs, -hw + 0.4, 0.12, 1.0, 0.0, PAINT_W, stops)
			WorldData.RODOVIA_DUPLA:
				_stripe(paint, segs, 0.0, 1.5, 1.0, 0.0, Color("7d8a6a"), stops)
				_stripe(paint, segs, hw * 0.55, 0.12, 4.0, 6.0, PAINT_W, stops)
				_stripe(paint, segs, -hw * 0.55, 0.12, 4.0, 6.0, PAINT_W, stops)
				_stripe(paint, segs, hw - 0.4, 0.12, 1.0, 0.0, PAINT_W, stops)
				_stripe(paint, segs, -hw + 0.4, 0.12, 1.0, 0.0, PAINT_W, stops)
			WorldData.PISTA_AVIAO:
				_stripe(paint, segs, 0.0, 0.5, 10.0, 8.0, PAINT_W, [])
				_stripe(paint, segs, hw - 1.0, 0.3, 1.0, 0.0, PAINT_W, [])
				_stripe(paint, segs, -hw + 1.0, 0.3, 1.0, 0.0, PAINT_W, [])
			WorldData.ESTRADA_TERRA, WorldData.VICINAL:
				_stripe(paint, segs, hw * 0.45, 0.35, 1.0, 0.0, col.darkened(0.13), stops)
				_stripe(paint, segs, -hw * 0.45, 0.35, 1.0, 0.0, col.darkened(0.13), stops)
			WorldData.FERROVIA:
				_stripe(paint, segs, 0.0, 1.3, 0.2, 1.0, Color("5b4a3c"), [], true)
				_stripe(paint, segs, 0.72, 0.09, 1.0, 0.0, Color("3a3a3c"), [])
				_stripe(paint, segs, -0.72, 0.09, 1.0, 0.0, Color("3a3a3c"), [])
		for cw: Array in cross_at:
			var p: Vector2 = cw[0]
			var t: Vector2 = cw[1]
			var n := Vector2(-t.y, t.x)
			var s := -hw + 0.7
			while s <= hw - 0.7:
				paint.box(p + n * s, t * 1.5, n * 0.28, PAINT_W)
				s += 1.0


static func _stripe(out: Tris, segs: Array, off: float, hw: float, on: float, gap: float, col: Color, stops: Array, across := false) -> void:
	## Pinta ao longo da via, deslocado "off" para a direita do eixo: traços de "on" metros com
	## "gap" de intervalo (gap 0 = linha contínua, feita em pedaços). Não pinta dentro dos "stops"
	## ([centro, raio], os cruzamentos). across = barrinhas de través (dormentes).
	var acc := 0.0
	var period := on + gap
	for sg: Array in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var l := a.distance_to(b)
		if l < 0.01:
			continue
		var t := (b - a) / l
		var n := Vector2(-t.y, t.x)
		var s := fposmod(-acc, period) if gap > 0.0 else 0.0
		var len_on := on if gap > 0.0 else minf(3.0, l)
		var step := period if gap > 0.0 else len_on
		while s < l:
			var e := minf(s + len_on, l)
			var pa := a + t * s + n * off
			var pb := a + t * e + n * off
			var mid := (pa + pb) * 0.5
			var blocked := false
			for st: Array in stops:
				if mid.distance_to(st[0]) < float(st[1]):
					blocked = true
					break
			if not blocked:
				if across:
					out.box(mid, n * hw, t * (e - s) * 0.5, col)
				else:
					out.seg(pa, pb, hw, col)
			s += step
		acc += l


static func _cell_buildings(d: WorldData, k: Vector2i, shade: Tris, roofs: Tris) -> void:
	var kinds: Array = d.meta.get("tipos_predio", [])
	# o plano de serviços só é lido se já foi feito (quem faz é o InteriorStreamer, com as regiões)
	var civic: CivicPlan = CivicPlan._shared if CivicPlan._shared_for == d else null
	for bd: Dictionary in d.buildings_in_cell(k.x, k.y):
		var c := Vector2(float(bd["x"]), float(bd["z"]))
		if CostaVerde.cell_of(Vector3(c.x, 0, c.y)) != k:
			continue
		var id := int(bd["id"])
		var ki := int(bd["kind"])
		var kind: String = kinds[ki] if ki < kinds.size() else "casa"
		var rot: float = bd["rot"]
		# Basis(UP, rot): X local vai para (cos, -sin) e Z local para (sin, cos) no plano x,z
		var ax := Vector2(cos(rot), -sin(rot))
		var az := Vector2(sin(rot), cos(rot))
		var hw := float(bd["w"]) * 0.5
		var hd := float(bd["d"]) * 0.5
		var floors := int(bd["floors"])
		var jit := _rnd(id, 0, 7) - 0.5
		var uso := ""
		if civic:
			uso = String(civic.info(id).get("uso", ""))
		var col: Color
		if CIVIC_ROOF.has(uso):
			col = CIVIC_ROOF[uso]
		else:
			col = ROOF.get(kind, BUILDING_COL)
			col = col.lightened(jit * 0.14) if jit > 0.0 else col.darkened(-jit * 0.14)
			col = col.lightened(clampf(floors * 0.012, 0.0, 0.16))
		# sombra: mais comprida nos prédios altos
		var so := SHADOW_OFF * (1.0 + minf(float(floors), 25.0) * 0.22)
		shade.box(c + so, ax * hw, az * hd, SHADOW)
		if (int(bd["flags"]) & 1) != 0:
			# piscina no fundo do lote (mesmo lugar da piscina 3D do WorldCell)
			var pc := c - az * (hd + 3.5)
			roofs.box(pc, ax * (hw * 0.55 * 0.5 + 0.5), az * 2.5, Color("e3e7e6"))
			roofs.box(pc, ax * (hw * 0.55 * 0.5), az * 2.0, Color("3aa6c9"))
		roofs.box(c, ax * hw, az * hd, col.darkened(0.32))
		var ins := clampf(minf(hw, hd) * 0.12, 0.25, 0.9)
		var iw := maxf(hw - ins, 0.2)
		var idp := maxf(hd - ins, 0.2)
		if kind in PITCHED:
			# duas águas: cumeeira no lado comprido, uma metade no sol e a outra na sombra
			var lx := ax * iw if hw >= hd else az * idp
			var sx := az * idp if hw >= hd else ax * iw
			roofs.box(c - sx * 0.5, lx, sx * 0.5, col.lightened(0.10))
			roofs.box(c + sx * 0.5, lx, sx * 0.5, col.darkened(0.10))
			roofs.seg(c - lx, c + lx, 0.16, col.lightened(0.28))
		elif kind in RIBBED:
			roofs.box(c, ax * iw, az * idp, col)
			# telha ondulada: frisos ao longo do lado curto
			var long_ax := ax if hw >= hd else az
			var short_ax := az if hw >= hd else ax
			var lh := maxf(hw, hd) - ins
			var sh := minf(hw, hd) - ins
			var nr := mini(int(lh / 1.4), 40)
			for r in range(-nr, nr + 1):
				var o := c + long_ax * (r * lh / maxf(nr, 1))
				roofs.seg(o - short_ax * sh, o + short_ax * sh, 0.1, col.darkened(0.12))
		else:
			roofs.box(c, ax * iw, az * idp, col)
			if kind in FLAT_TOP and minf(hw, hd) > 4.0:
				# laje com mureta, casa de máquinas e aparelhos de ar
				roofs.frame(c, ax * (iw - 0.4), az * (idp - 0.4), 0.12, col.darkened(0.12))
				var m := c + ax * (iw * 0.35 * signf(jit + 0.001)) - az * (idp * 0.3)
				var ms := minf(hw, hd) * 0.22
				roofs.box(m + Vector2(0.6, 0.8), ax * ms, az * ms * 0.8, Color(0, 0, 0, 0.18))
				roofs.box(m, ax * ms, az * ms * 0.8, col.lightened(0.16))
				for u in 3:
					var up := c - ax * (iw * 0.5) + ax * (u * 1.6) + az * (idp * 0.45)
					roofs.box(up, ax * 0.5, az * 0.5, col.lightened(0.3))
		match uso:
			"hospital", "upa", "posto_saude":
				var cs := minf(hw, hd) * 0.4
				roofs.box(c, ax * cs, az * cs * 0.3, Color("d23b3b"))
				roofs.box(c, ax * cs * 0.3, az * cs, Color("d23b3b"))
			"delegacia", "batalhao", "base_policia", "bombeiros":
				roofs.frame(c, ax * (iw - 0.5), az * (idp - 0.5), 0.25, Color(1, 1, 1, 0.7))


static func draw_world(ci: CanvasItem, cv: CostaVerde, origin: Vector2, center: Vector3, radius := 1) -> void:
	## Para o minimapa (que já desenha em metros, relativo a "origin"): fundo do mapa do estado e
	## as ruas, prédios, praças e matas das células em volta de "center".
	if cv == null or not cv.ready_ok:
		return
	var d := cv.data
	ci.draw_texture_rect(cv.map_texture(), Rect2(Vector2(d.x0, d.z0) - origin, Vector2(d.w, d.h) * d.res), false)
	var c0 := CostaVerde.cell_of(center)
	var budget := 2
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var k := c0 + Vector2i(dx, dz)
			var got: Variant = cached_cell_mesh(k)
			if got is bool:
				# a célula do jogador sempre sai; as outras entram aos poucos
				if budget <= 0 and (dx != 0 or dz != 0):
					continue
				budget -= 1
				got = cell_mesh(cv, k)
			if got:
				ci.draw_mesh(got, null, Transform2D(0.0, -origin))
