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
var _gps_btn: Button
var _mode_btn: Button
var _fit_btn: Button
var _clear_btn: Button
var _nav_card: StyleBoxFlat
var _fit_pending := false
var _occupied: Array[Rect2] = []
var _cursor_keys := false
var _legend: PanelContainer
var _legend_rows: Dictionary = {}    # categoria -> Button
var _drawn_places: Array = []        # [Vector2 tela, lugar] desenhados neste quadro
var _hover_place: Dictionary = {}
const FOOTER := 104.0
var _labels: Array = []          # [texto, Vector2 mundo, tipo]

static var _cell_meshes: Dictionary = {}   # Vector2i -> MapTile ou null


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
	_build_legend()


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
	if game.get("ferry"):
		for stop: Dictionary in game.ferry.stops:
			_labels.append([stop.name, Vector2(stop.from.x, stop.from.z), "balsa"])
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
	zoom = 0.26
	_fit_pending = false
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
			KEY_R:
				fit_route()
			KEY_DELETE:
				_clear_gps()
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
	zoom = clampf(zoom * factor, _min_zoom(), MAX_ZOOM)
	queue_redraw()


## Controle: analógico esquerdo anda pelo mapa, gatilhos dão zoom (R2 aproxima, L2 afasta).
func _process(delta: float) -> void:
	if not visible:
		return
	# A simulação está pausada. O cálculo em segundo plano pode terminar
	# enquanto o jogador consulta o mapa.
	if game.hud.gps.network.task != -1:
		game.hud._update_route()
		if game.hud.gps.network.task == -1:
			if _fit_pending:
				fit_route()
			queue_redraw()
	if not Pad.active:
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
		zoom = clampf(zoom * pow(2.2, z * delta), _min_zoom(), MAX_ZOOM)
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
			zoom = clampf(zoom * k, _min_zoom(), MAX_ZOOM)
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
		_hover_place = place_at(mm.position)
		queue_redraw()


func _to_screen(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * zoom


func _to_world(s: Vector2) -> Vector2:
	return center + (s - size * 0.5) / zoom


# ------------------------------------------------------------------ desenho

## Menor zoom em que o mapa ainda cobre a tela inteira.
func _min_zoom() -> float:
	var d := costa.data
	if d == null or d.w <= 0 or size.x <= 0.0:
		return MIN_ZOOM
	return maxf(MIN_ZOOM, maxf(size.x / (d.w * d.res), size.y / (d.h * d.res)))


## A tela do mapa nunca mostra o que fica fora do mapa: trava o zoom e o centro na borda.
func _clamp_view() -> void:
	var d := costa.data
	if d == null or d.w <= 0 or size.x <= 0.0:
		return
	zoom = clampf(zoom, _min_zoom(), MAX_ZOOM)
	var lo := Vector2(d.x0, d.z0)
	var hi := lo + Vector2(d.w, d.h) * d.res
	var half := size * 0.5 / zoom
	center.x = clampf(center.x, lo.x + half.x, hi.x - half.x) if hi.x - lo.x > half.x * 2.0 else (lo.x + hi.x) * 0.5
	center.y = clampf(center.y, lo.y + half.y, hi.y - half.y) if hi.y - lo.y > half.y * 2.0 else (lo.y + hi.y) * 0.5


func _draw() -> void:
	var d := costa.data
	_clamp_view()
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var x0 := _to_screen(Vector2(d.x0, d.z0))
	draw_texture_rect(tex, Rect2(x0, Vector2(d.w, d.h) * d.res * zoom), false)
	if zoom >= DETAIL_ZOOM:
		var a := _to_world(Vector2.ZERO) - Vector2.ONE * MAP_MARGIN
		var b := _to_world(size) + Vector2.ONE * MAP_MARGIN
		var c0 := CostaVerde.cell_of(Vector3(a.x, 0, a.y))
		var c1 := CostaVerde.cell_of(Vector3(b.x, 0, b.y))
		if (c1.x - c0.x + 1) * (c1.y - c0.y + 1) <= 420:
			draw_set_transform(size * 0.5 - center * zoom, 0.0, Vector2(zoom, zoom))
			# no máximo algumas células novas por quadro (cada uma leva alguns ms para montar)
			var budget := 4
			var pending := false
			var tiles: Array[MapTile] = []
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
						tiles.append(got)
			var local = game.hud.map
			if local and local.tex:
				draw_texture(local.tex, local.origin)
			if local and local.slice_tile:
				tiles.append(local.slice_tile)
			_draw_tiles(self, tiles, Transform2D.IDENTITY)
			if pending:
				queue_redraw.call_deferred()
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var local = game.hud.map
			if local and local.tex:
				draw_texture_rect(local.tex, Rect2(_to_screen(local.origin), local.tex.get_size() * zoom), false)
	_occupied.clear()
	if game.hud.gps.target.is_finite():
		_occupied.append(Rect2(24, 94, 370, 172))
	_draw_labels()
	if zoom > 1.1:
		_draw_streets()
	game.hud.gps.draw_path(self, _to_screen, false)
	_draw_places()
	_draw_waypoint()
	_draw_pin()
	_draw_player()
	_draw_navigation()
	if Pad.active or _cursor_keys:
		_draw_pad_cross()
	if teleport_armed and _mouse != Vector2.INF and not _ui_blocks(_mouse):
		draw_arc(_mouse, 13.0, 0.0, TAU, 24, Color("3cc8c0"), 2.0, true)
	# barra de baixo: indicação do destino e o botão Teleportar (filho, à direita)
	_layout_chrome()
	draw_rect(Rect2(0, size.y - FOOTER, size.x, FOOTER), Color("0c1421f5"))
	draw_rect(Rect2(0, size.y - FOOTER, size.x, 2), Color("354657"))
	var cap_col := Color("9ef0ea") if _pin != Vector2.INF or teleport_armed else Color(0.85, 0.86, 0.86)
	draw_string(f_body, Vector2(36, size.y - 61), _caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 520.0, 24, cap_col)
	var hint := "Arraste ou setas   ·   + / −  Zoom   ·   Espaço ou botão direito  GPS   ·   R  Rota inteira   ·   Enter  Teleportar   ·   M  Fechar"
	if Pad.active:
		hint = "Analógico move  ·  %s aproxima, %s afasta  ·  %s marca o GPS  ·  %s teleporta  ·  %s volta para você  ·  %s fecha" % [
			Pad.label("rt"), Pad.label("lt"), Pad.label("a"), Pad.label("y"), Pad.label("rs"), Pad.label("b")]
	draw_string(f_body, Vector2(36, size.y - 23), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 510.0, 19, Color("c6d4de"))
	# A faixa protege os nomes da cidade e da posição do ponteiro sobre as áreas claras.
	draw_rect(Rect2(0, 0, size.x, 84), Color("0c1421ef"))
	draw_rect(Rect2(36, 21, 5, 42), Color("ff7958"))
	draw_string(f_title, Vector2(58, 56), "COSTA VERDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 39, Color.WHITE)
	_draw_place_card()
	if _hover != "":
		draw_string(f_body, Vector2(280, 51), _hover, HORIZONTAL_ALIGNMENT_LEFT, maxf(0, size.x - _controls.size.x - 550.0), 23, Color("ccdae7"))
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
			"balsa":
				col = Color("6de4ce")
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
		if not _reserve(Rect2(at - Vector2(7, size_px+5), Vector2(w+14, size_px+12))):
			continue
		if kind == "rodovia":
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color("1d6b3a"))
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color(1, 1, 1, 0.9), false, 1.5)
		elif kind in ["marco", "balsa"]:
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
		var pl := place_at(sp)
		if not pl.is_empty():
			go_to_place(pl)
			queue_redraw()
			return
		var w := _snap_label(sp)
		if not w.is_finite():
			w = _to_world(sp)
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
		"balsa":
			return 17 if zoom > 0.045 else 0
		"marco":
			return 16 if zoom > 0.09 else 0
		"rodovia":
			return 13 if zoom > 0.04 else 0
	return 0


func _draw_waypoint() -> void:
	var hud: Node = game.get("hud")
	if hud == null:
		return
	var wp: Vector3 = hud.gps_target()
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
	for cand: float in [25.0, 50.0, 100.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0]:
		if cand * zoom >= 80.0:
			m = cand
			break
	var px := m * zoom
	var at := Vector2(_controls.position.x - 40 - px, 59)
	draw_line(at, at + Vector2(px, 0), Color(1, 1, 1), 3.0)
	var txt := ("%d km" % int(m / 1000.0)) if m >= 1000.0 else ("%d m" % int(m))
	draw_string(f_body, at + Vector2(0, -8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))


# ------------------------------------------------------------------ teleporte

func _build_button() -> void:
	_controls = HBoxContainer.new()
	_controls.add_theme_constant_override("separation", 8)
	add_child(_controls)
	_nav_card = _style_of(Color("101e2ef5"))
	_nav_card.set_corner_radius_all(14)
	_nav_card.border_color = Color("345064")
	_mode_btn = _map_button("Automático", "Alternar entre automático, a pé e carro", _switch_mode)
	_fit_btn = _map_button("Rota inteira", "Enquadrar o percurso (R)", fit_route)
	_clear_btn = _map_button("Limpar", "Apagar destino do GPS (Delete)", _clear_gps)
	_map_button("−", "Afastar", _zoom.bind(0.8))
	_map_button("+", "Aproximar", _zoom.bind(1.25))
	_map_button("Centralizar", "Voltar ao jogador", _recenter)
	_gps_btn = _map_button("Marcar GPS", "Traçar rota até o ponto escolhido ou o centro", _mark_gps)
	_gps_btn.reparent(self)
	_gps_btn.add_theme_stylebox_override("normal", _style_of(Color("ff5d8f")))
	_gps_btn.add_theme_stylebox_override("hover", _style_of(Color("ff93b4")))
	_gps_btn.add_theme_color_override("font_color", Color("180c1e"))
	_gps_btn.add_theme_color_override("font_hover_color", Color("180c1e"))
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


func _map_button(caption: String, hint: String, action: Callable) -> Button:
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
	return b


func _layout_chrome() -> void:
	if _btn == null:
		return
	_fit_btn.disabled = not game.hud.gps.target.is_finite()
	_clear_btn.disabled = not game.hud.waypoint.is_finite()
	_controls.reset_size()
	_controls.position = Vector2(size.x - _controls.size.x - 34, 18)
	_gps_btn.position = Vector2(size.x - 450, size.y - 80)
	_gps_btn.size = Vector2(200, 56)
	_btn.position = Vector2(size.x - 234.0, size.y - 80.0)
	_btn.size = Vector2(200.0, 56.0)
	if _legend:
		_legend.reset_size()
		_legend.position = Vector2(size.x - _legend.size.x - 34.0, 100.0)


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
		_caption = "Clique no mapa para escolher um destino e traçar a rota." if not Pad.active else "Mire no destino para teleportar ou marcar o GPS."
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
	if game.hud.gps.target.is_finite() and Rect2(30, 100, 354, 160).has_point(sp):
		return true
	if sp.y > size.y - FOOTER or sp.y < 84.0:
		return true
	if _legend and _legend.visible and Rect2(_legend.position, _legend.size).has_point(sp):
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
	var pl := place_at(sp)
	if not pl.is_empty():
		click_world(pl["pos"], String(pl["nome"]))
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
	"academia": Color("138d7c"),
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


# Um pedaço tem no máximo 32 m de eixo. Inclui as pontas e acostamentos
# que a câmera vê mesmo quando o centro desse pedaço fica fora da tela.
const MAP_MARGIN := 50.0
const STRIP_LENGTH := 32.0
const TILE_LAYERS := 5


class MapTile:
	var layers: Array[ArrayMesh] = []

	func append(tris: Tris) -> void:
		if tris.v.is_empty():
			layers.append(null)
			return
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = tris.v
		arr[Mesh.ARRAY_COLOR] = tris.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		layers.append(mesh)


static func _draw_tiles(ci: CanvasItem, tiles: Array[MapTile], xf: Transform2D) -> void:
	# Desenha a mesma camada em TODAS as células antes de passar à seguinte.
	# Uma calçada da vizinha jamais recobre uma pista no limite da célula.
	for i in TILE_LAYERS:
		for tile in tiles:
			if tile.layers[i]:
				ci.draw_mesh(tile.layers[i], null, xf)


static func cached_cell_mesh(k: Vector2i) -> Variant:
	## null indica célula vazia. false indica célula ainda sem leitura.
	return _cell_meshes[k] if _cell_meshes.has(k) else false


static func cell_mesh(cv: CostaVerde, k: Vector2i) -> MapTile:
	if _cell_meshes.has(k):
		return _cell_meshes[k]
	var d := cv.data
	var ground := Tris.new()
	var casing := Tris.new()
	var curb := Tris.new()
	var asphalt := Tris.new()
	var paint := Tris.new()
	var deck := Tris.new()
	var shade := Tris.new()
	var roofs := Tris.new()
	_cell_trees(d, k, ground)
	_cell_areas(d, k, ground)
	_cell_roads(d, k, casing, curb, asphalt, paint, deck)
	_cell_buildings(d, k, shade, roofs)
	var tile: MapTile = null
	if not (ground.v.is_empty() and casing.v.is_empty() and asphalt.v.is_empty() and deck.v.is_empty() and roofs.v.is_empty()):
		tile = MapTile.new()
		ground.add(casing)
		ground.add(curb)
		tile.append(ground)
		tile.append(asphalt)
		tile.append(paint)
		# sombras de todas as células antes dos prédios: a sombra da vizinha não cobre telhado
		deck.add(shade)
		tile.append(deck)
		tile.append(roofs)
	_cell_meshes[k] = tile
	if _cell_meshes.size() > MAX_CELL_MESHES:
		_cell_meshes.erase(_cell_meshes.keys()[0])
	return tile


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


static func _junctions(roads: Array, bounds: Rect2) -> Dictionary:
	# V_JUNCTION marca uma região. Os dois eixos raramente têm um vértice
	# exatamente no encontro. A interseção usa a mesma tolerância de StreetGraph.
	var grid := {}
	var cuts := {}
	var area := bounds.grow(18.0)
	for rd: Dictionary in roads:
		var id := int(rd.id)
		if int(rd.cls) not in StreetGraph.CAR_CLASSES:
			continue
		var pts: PackedVector3Array = rd.pts
		var flags: PackedByteArray = rd.flags
		for i in pts.size() - 1:
			if flags[i] & flags[i + 1] & WorldData.V_TUNNEL:
				continue
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var box := Rect2(a, b - a).abs()
			if not area.intersects(box, true):
				continue
			var span := b - a
			var length := span.length()
			if length < 0.01:
				continue
			var dir := span / length
			var entry := [id, a, b, dir, pts[i].y, pts[i + 1].y, float(rd.hw)]
			var lo := Vector2i((box.position / 24.0).floor())
			var hi := Vector2i((box.end / 24.0).floor())
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var key := Vector2i(x, y)
					if not grid.has(key):
						grid[key] = []
					var bucket: Array = grid[key]
					for other: Array in bucket:
						if int(other[0]) == id or absf(dir.dot(other[3])) > 0.94:
							continue
						var hit: Variant = Geometry2D.segment_intersects_segment(a, b, other[1], other[2])
						if hit == null:
							continue
						var p: Vector2 = hit
						if Vector2i((p / 24.0).floor()) != key:
							continue
						var c: Vector2 = other[1]
						var h := lerpf(pts[i].y, pts[i+1].y, a.distance_to(p) / length)
						var h2 := lerpf(other[4], other[5], c.distance_to(p) / c.distance_to(other[2]))
						if absf(h - h2) > 2.5:
							continue
						var sine := absf(dir.cross(other[3]))
						_record_cross(cuts, id, p, float(other[6]) / sine, dir)
						_record_cross(cuts, int(other[0]), p, float(rd.hw) / sine, other[3])
					bucket.append(entry)
	return cuts


static func _record_cross(cuts: Dictionary, id: int, p: Vector2, width: float, dir: Vector2) -> void:
	if not cuts.has(id):
		cuts[id] = []
	for cross_at: Array in cuts[id]:
		if p.distance_squared_to(cross_at[0]) < 1.0:
			cross_at[1] = maxf(float(cross_at[1]), width + 4.0)
			return
	cuts[id].append([p, width + 4.0, dir])


static func _cell_roads(d: WorldData, k: Vector2i, casing: Tris, curb: Tris, asphalt: Tris, paint: Tris, deck: Tris) -> void:
	var roads := d.roads_in_cell(k.x, k.y)
	var rect := Rect2(Vector2(k) * WorldData.CELL, Vector2.ONE * WorldData.CELL)
	var cuts := _junctions(roads, rect)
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
		var segs: Array = []
		var arc := float(rd.arc)
		var was_owned := false
		for i in pts.size() - 1:
			var p0 := Vector2(pts[i].x, pts[i].z)
			var p1 := Vector2(pts[i+1].x, pts[i+1].z)
			var length := p0.distance_to(p1)
			var count := maxi(1, ceili(length / STRIP_LENGTH))
			var bridge := (fl[i] & fl[i + 1] & WorldData.V_BRIDGE) != 0
			var tunnel := (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0
			for n in count:
				# O índice espacial guarda a mesma via em várias células.
				# Cada pedaço pertence a uma só, a do seu ponto médio.
				var a := p0.lerp(p1, float(n) / count)
				var b := p0.lerp(p1, float(n + 1) / count)
				if not rect.has_point((a + b) * 0.5):
					was_owned = false
					continue
				var start := arc + length * n / count
				if tunnel:
					# O traçado subterrâneo continua visível sobre o relevo.
					_stripe(casing, [[a, b, start]], 0.0, hw * 0.47, 6.0, 3.0, Color("5d6371b8"), [])
					was_owned = false
					continue
				segs.append([a, b, start])
				var ec := BRIDGE if bridge else edge_col
				var ew := edge + (0.9 if bridge else 0.0)
				casing.seg(a, b, hw + ew, ec)
				casing.disc(b, hw + ew, ec)
				if not was_owned:
					casing.disc(a, hw + ew, ec)
				if cls == WorldData.RUA or cls == WorldData.AVENIDA:
					curb.seg(a, b, hw + 0.35, CURB)
					curb.disc(b, hw + 0.35, CURB)
					if not was_owned:
						curb.disc(a, hw + 0.35, CURB)
				# A viela de cimento e a passarela terminam na beira do asfalto.
				var surface := curb if cls in [WorldData.VIELA, WorldData.PASSARELA] else asphalt
				surface.seg(a, b, hw, col)
				surface.disc(b, hw, col)
				if not was_owned:
					surface.disc(a, hw, col)
				if bridge:
					var normal := (b-a).orthogonal().normalized() * (hw + 0.45)
					deck.seg(a + normal, b + normal, 0.42, BRIDGE)
					deck.seg(a - normal, b - normal, 0.42, BRIDGE)
				was_owned = true
			arc += length
		if segs.is_empty():
			continue
		var stops: Array = cuts.get(int(rd.id), [])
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
		if cls != WorldData.RUA and cls != WorldData.AVENIDA:
			continue
		# Só pinta uma zebra se houver um braço da via para recebê-la.
		# Em uma esquina em T o lado oposto pode já ser uma calçada.
		for stop: Array in stops:
			for side: float in [-1.0, 1.0]:
				var t: Vector2 = stop[2] * side
				var p: Vector2 = stop[0] + t * (float(stop[1]) - 1.9)
				for sg: Array in segs:
					var along: Vector2 = sg[1] - sg[0]
					var u := (p - Vector2(sg[0])).dot(along) / maxf(along.length_squared(), 0.0001)
					if u < 0.0 or u >= 1.0:
						continue
					var mid: Vector2 = sg[0] + along * u
					if mid.distance_squared_to(p) > 1.0:
						continue
					var normal := along.orthogonal().normalized()
					var stripes := floori((hw - 0.6) / 1.3)
					for n in range(-stripes, stripes + 1):
						paint.box(mid + normal * (n * 1.3), t * 1.18, normal * 0.32, PAINT_W)
					break


static func _stripe(out: Tris, segs: Array, off: float, hw: float, on: float, gap: float, col: Color, stops: Array, across := false) -> void:
	## Pinta ao longo da via, deslocado "off" para a direita do eixo: traços de "on" metros com
	## "gap" de intervalo (gap 0 = linha contínua, feita em pedaços). Não pinta dentro dos "stops"
	## ([centro, raio], os cruzamentos). across = barrinhas de través (dormentes).
	var period := on + gap
	for sg: Array in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var l := a.distance_to(b)
		if l < 0.01:
			continue
		var t := (b - a) / l
		var n := Vector2(-t.y, t.x)
		var s := -fposmod(float(sg[2]), period) if gap > 0.0 else 0.0
		if s + on <= 0.0:
			s += period
		var len_on := on if gap > 0.0 else (l if stops.is_empty() else minf(3.0, l))
		var step := period if gap > 0.0 else len_on
		while s < l:
			var e := minf(s + len_on, l)
			var pa := a + t * maxf(0.0, s) + n * off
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


static func _cell_buildings(d: WorldData, k: Vector2i, shade: Tris, roofs: Tris) -> void:
	var kinds: Array = d.meta.get("tipos_predio", [])
	# o plano de serviços só é lido se já foi feito (quem faz é o InteriorStreamer, com as regiões)
	var civic: CivicPlan = CivicPlan._shared if CivicPlan._shared_for == d else null
	var list: Array = []
	for bd: Dictionary in d.buildings_in_cell(k.x, k.y):
		var c := Vector2(float(bd["x"]), float(bd["z"]))
		if CostaVerde.cell_of(Vector3(c.x, 0, c.y)) != k:
			continue
		list.append(bd)
	# de trás para a frente: o telhado alto de quem está na frente cobre quem está atrás
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["z"]) < float(b["z"]))
	for bd: Dictionary in list:
		var c := Vector2(float(bd["x"]), float(bd["z"]))
		var id := int(bd["id"])
		var ki := int(bd["kind"])
		var kind: String = kinds[ki] if ki < kinds.size() else "casa"
		var rot: float = bd["rot"]
		# Basis(UP, rot): X local vai para (cos, -sin) e Z local para (sin, cos) no plano x,z
		var ax := Vector2(cos(rot), -sin(rot))
		var az := Vector2(sin(rot), cos(rot))
		var uso := ""
		if civic:
			uso = String(civic.info(id).get("uso", ""))
		draw_building(shade, roofs, c, ax, az, float(bd["w"]) * 0.5, float(bd["d"]) * 0.5, int(bd["floors"]), kind, uso, id,
			(int(bd["flags"]) & 1) != 0)


## Para cada metro de altura, o telhado anda isto no mapa (vista um pouco inclinada, de quem
## olha do sul): aparecem as fachadas da frente com as janelas de cada andar.
const LIFT := Vector2(-0.06, -0.24)
const PLASTER := [Color("ece3d2"), Color("e6d6bd"), Color("dfe3e1"), Color("efdcc4"), Color("d9e0e6"), Color("e8cfc0")]
const GLASS := Color(0.26, 0.34, 0.43, 0.8)
## fachada de prédio (concreto, pastilha, reboco pintado, tijolo à vista, pele de vidro)
const FACADE := [Color("c9c6bf"), Color("d8cfbf"), Color("b9bec4"), Color("e2d7c4"), Color("c7b39a"),
	Color("a9b6bf"), Color("d2c2b0"), Color("b8735a")]


## Um prédio do mapa: sombra, fachadas que aparecem (com faixa de janelas por andar) e o
## telhado por tipo (duas águas, laje com casa de máquinas, telha ondulada), mais a marca do
## serviço. Serve para o mapa grande e para os prédios montados da cidade.
static func draw_building(shade: Tris, roofs: Tris, c: Vector2, ax: Vector2, az: Vector2, hw: float, hd: float, floors: int,
		kind: String, uso: String, id: int, pool := false) -> void:
	floors = maxi(floors, 1)
	var jit := _rnd(id, 0, 7) - 0.5
	var col: Color
	if CIVIC_ROOF.has(uso):
		col = CIVIC_ROOF[uso]
	else:
		col = ROOF.get(kind, BUILDING_COL)
		col = col.lightened(jit * 0.14) if jit > 0.0 else col.darkened(-jit * 0.14)
		col = col.lightened(clampf(floors * 0.012, 0.0, 0.16))
	var height := float(mini(floors, 30)) * 3.0 + (1.6 if kind in PITCHED else 0.0)
	if kind in RIBBED:
		height = 7.0
	var lift := LIFT * height
	# sombra no chão: mais comprida nos prédios altos
	var so := SHADOW_OFF * (1.0 + minf(float(floors), 25.0) * 0.22)
	shade.box(c + so, ax * hw, az * hd, SHADOW)
	if pool:
		# piscina no fundo do lote (mesmo lugar da piscina 3D do WorldCell)
		var pc := c - az * (hd + 3.5)
		roofs.box(pc, ax * (hw * 0.55 * 0.5 + 0.5), az * 2.5, Color("e3e7e6"))
		roofs.box(pc, ax * (hw * 0.55 * 0.5), az * 2.0, Color("3aa6c9"))
	# fachadas: só as viradas para quem olha (contrárias ao deslocamento do telhado)
	var wall: Color
	if kind in PITCHED:
		wall = PLASTER[int(_rnd(id, 3, 11) * PLASTER.size()) % PLASTER.size()]
	elif CIVIC_ROOF.has(uso):
		wall = Color("e4e2dc").lerp(col, 0.25)
	else:
		wall = FACADE[int(_rnd(id, 4, 13) * FACADE.size()) % FACADE.size()].lightened(jit * 0.1)
	var k := [c - ax * hw - az * hd, c + ax * hw - az * hd, c + ax * hw + az * hd, c - ax * hw + az * hd]
	var view := -lift.normalized()
	for i in 4:
		var a: Vector2 = k[i]
		var b: Vector2 = k[(i + 1) % 4]
		var n := ((a + b) * 0.5 - c).normalized()
		if n.dot(view) <= 0.02:
			continue
		# lado do sol (leste) mais claro
		var fc := wall.lightened(0.08) if n.x > 0.3 else wall.darkened(0.12 + maxf(n.y, 0.0) * 0.1)
		roofs.quad(a, b, b + lift, a + lift, fc)
		roofs.seg(a, b, 0.12, fc.darkened(0.35))
		if kind in RIBBED:
			# galpão: uma faixa de portões e venezianas
			roofs.seg(a + (b - a) * 0.08 + lift * 0.4, b - (b - a) * 0.08 + lift * 0.4, lift.length() * 0.18, fc.darkened(0.25))
			continue
		# janelas por andar: uma a cada 2,6 m da fachada; prédio muito alto vira faixa contínua
		var rows := mini(floors, 22)
		var thick := clampf(lift.length() / float(rows) * 0.2, 0.1, 0.36)
		var span := (b - a).length()
		var along := (b - a) / maxf(span, 0.01)
		var cols := int(span / 2.6)
		var glass := GLASS.lerp(Color("8fb4cc"), 0.35) if n.x > 0.3 else GLASS
		for f in rows:
			var t := (float(f) + 0.5) / float(rows) * (height - (1.6 if kind in PITCHED else 0.0)) / height
			var base := lift * t
			if cols < 1 or rows * cols > 160:
				roofs.seg(a + along * 0.6 + base, b - along * 0.6 + base, thick, glass)
				continue
			var step := span / cols
			for q in cols:
				var mid := a + along * (step * (q + 0.5)) + base
				roofs.seg(mid - along * step * 0.28, mid + along * step * 0.28, thick, glass)
	# telhado no alto
	var r := c + lift
	roofs.box(r, ax * hw, az * hd, col.darkened(0.32))
	var ins := clampf(minf(hw, hd) * 0.12, 0.25, 0.9)
	var iw := maxf(hw - ins, 0.2)
	var idp := maxf(hd - ins, 0.2)
	if kind in PITCHED:
		# duas águas: cumeeira no lado comprido, uma metade no sol e a outra na sombra
		var lx := ax * iw if hw >= hd else az * idp
		var sx := az * idp if hw >= hd else ax * iw
		roofs.box(r - sx * 0.5, lx, sx * 0.5, col.lightened(0.10))
		roofs.box(r + sx * 0.5, lx, sx * 0.5, col.darkened(0.10))
		roofs.seg(r - lx, r + lx, 0.16, col.lightened(0.28))
	elif kind in RIBBED:
		roofs.box(r, ax * iw, az * idp, col)
		# telha ondulada: frisos ao longo do lado curto
		var long_ax := ax if hw >= hd else az
		var short_ax := az if hw >= hd else ax
		var lh := maxf(hw, hd) - ins
		var sh := minf(hw, hd) - ins
		var nr := mini(int(lh / 1.4), 40)
		for q in range(-nr, nr + 1):
			var o := r + long_ax * (q * lh / maxf(nr, 1))
			roofs.seg(o - short_ax * sh, o + short_ax * sh, 0.1, col.darkened(0.12))
	else:
		roofs.box(r, ax * iw, az * idp, col)
		if kind in FLAT_TOP and minf(hw, hd) > 4.0:
			# laje com mureta, casa de máquinas e aparelhos de ar
			roofs.frame(r, ax * (iw - 0.4), az * (idp - 0.4), 0.12, col.darkened(0.12))
			var m := r + ax * (iw * 0.35 * signf(jit + 0.001)) - az * (idp * 0.3)
			var ms := minf(hw, hd) * 0.22
			roofs.box(m + Vector2(0.6, 0.8), ax * ms, az * ms * 0.8, Color(0, 0, 0, 0.18))
			roofs.box(m, ax * ms, az * ms * 0.8, col.lightened(0.16))
			for u in 3:
				var up := r - ax * (iw * 0.5) + ax * (u * 1.6) + az * (idp * 0.45)
				roofs.box(up, ax * 0.5, az * 0.5, col.lightened(0.3))
	match uso:
		"hospital", "upa", "posto_saude":
			var cs := minf(hw, hd) * 0.4
			roofs.box(r, ax * cs, az * cs * 0.3, Color("d23b3b"))
			roofs.box(r, ax * cs * 0.3, az * cs, Color("d23b3b"))
		"delegacia", "batalhao", "base_policia", "bombeiros":
			roofs.frame(r, ax * (iw - 0.5), az * (idp - 0.5), 0.25, Color(1, 1, 1, 0.7))


## Tipo de prédio do mapa para um prédio montado da cidade inicial (tipo da definição + andares).
static func _slice_kind(b: Building, floors: int) -> String:
	match b.kind:
		"residencia":
			return "casa" if floors <= 1 else ("sobrado" if floors == 2 else "predio")
		"apartamentos":
			return "predio" if floors < 9 else "torre"
		"publico":
			return "ministerio"
		"industria", "deposito", "galpao":
			return "galpao"
	return "comercio" if floors <= 3 else "predio"


const SLICE_USO := {"delegacia": "delegacia", "escola": "escola", "mercado": "supermercado", "hospital": "hospital",
	"upa": "upa", "posto_saude": "posto_saude", "bombeiros": "bombeiros", "hotel": "hotel", "pousada": "pousada"}
const LOT := Color("e6e0d4")


## A cidade inicial (montada à mão) no mesmo desenho do mapa do estado: quadras com calçada,
## ruas com meio-fio, faixas e canteiros, faixas de pedestre e os prédios em pé com fachada e
## telhado. Antes era uma imagem pixelada por cima do mapa, com outro estilo de rua.
static func slice_tile(city: CityBuilder.Result) -> MapTile:
	var ground := Tris.new()
	var casing := Tris.new()
	var curb := Tris.new()
	var asphalt := Tris.new()
	var paint := Tris.new()
	var shade := Tris.new()
	var roofs := Tris.new()
	for q: Dictionary in city.quadras:
		var rc: Rect2 = q["rect"]
		ground.box(rc.get_center(), Vector2(rc.size.x * 0.5, 0), Vector2(0, rc.size.y * 0.5), LOT)
	var net := city.net
	for rd: RoadNet.Road in net.roads.values():
		var dir := rd.dir()
		var avenue := rd.median > 0.0 or rd.fwd + rd.back >= 4
		var col: Color = ASPHALT[WorldData.AVENIDA if avenue else WorldData.RUA]
		var sw := maxf(rd.sidewalk, 1.5)
		casing.seg(rd.a - dir * sw, rd.b + dir * sw, rd.half + sw, SIDEWALK)
		curb.seg(rd.a - dir * 0.35, rd.b + dir * 0.35, rd.half + 0.35, CURB)
		asphalt.seg(rd.a, rd.b, rd.half, col)
		for sg: Dictionary in CityBuilder._segments(net, rd):
			var margin := CityBuilder.CROSS_W + 1.6
			var t0 := float(sg.t0) + (margin if int(sg.i0) >= 0 else 0.0)
			var t1 := float(sg.t1) - (margin if int(sg.i1) >= 0 else 0.0)
			if t1 - t0 < 1.0:
				continue
			var seg := [[CityBuilder._road_pt(rd, t0, 0.0), CityBuilder._road_pt(rd, t1, 0.0), t0]]
			if rd.median > 0.0:
				_stripe(paint, seg, 0.0, rd.median * 0.5, 1.0, 0.0, Color("869664"), [])
				_stripe(paint, seg, rd.median * 0.5 + 0.2, 0.1, 1.0, 0.0, PAINT_Y, [])
				_stripe(paint, seg, -rd.median * 0.5 - 0.2, 0.1, 1.0, 0.0, PAINT_Y, [])
			elif rd.fwd > 0 and rd.back > 0:
				if avenue:
					_stripe(paint, seg, 0.3, 0.1, 1.0, 0.0, PAINT_Y, [])
					_stripe(paint, seg, -0.3, 0.1, 1.0, 0.0, PAINT_Y, [])
				else:
					_stripe(paint, seg, 0.0, 0.13, 3.0, 5.0, PAINT_Y, [])
			# divisão entre faixas do mesmo sentido
			for side: int in [1, -1]:
				var n := rd.fwd if side > 0 else rd.back
				for i in n - 1:
					var off := rd.lane_offset(side, i) + rd.lw * 0.5
					_stripe(paint, seg, off * side, 0.1, 3.0, 4.0, PAINT_W, [])
	for it: RoadNet.Inter in net.inters:
		var r := it.rect()
		asphalt.box(r.get_center(), Vector2(r.size.x * 0.5, 0), Vector2(0, r.size.y * 0.5), ASPHALT[WorldData.RUA])
	for cw: Rect2 in city.crosswalks:
		var across_x := cw.size.x > cw.size.y
		var length := cw.size.x if across_x else cw.size.y
		var n := int(length / 1.2)
		for i in n:
			var t := (i + 0.5) * length / n
			if across_x:
				paint.box(Vector2(cw.position.x + t, cw.get_center().y), Vector2(0.3, 0), Vector2(0, cw.size.y * 0.5), PAINT_W)
			else:
				paint.box(Vector2(cw.get_center().x, cw.position.y + t), Vector2(cw.size.x * 0.5, 0), Vector2(0, 0.3), PAINT_W)
	# prédios: a planta do térreo (sem muro e portão) vira a caixa do prédio, de trás para a frente
	var list: Array = []
	for b: Building in city.buildings:
		if b.plan == null or b.plan.kinds.is_empty():
			continue
		var lo := Vector2i(b.plan.w, b.plan.d)
		var hi := Vector2i(-1, -1)
		for z in b.plan.d:
			for x in b.plan.w:
				var k := b.plan.kind(0, x, z)
				if k == Plan.VOID or k == Plan.MURO or k == Plan.GATE or k == Plan.GRADE:
					continue
				lo = Vector2i(mini(lo.x, x), mini(lo.y, z))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, z))
		if hi.x < lo.x:
			continue
		var xf := b.world_xf()
		var cl := Vector3((lo.x + hi.x + 1) * 0.5 - b.plan.w * 0.5, 0, (lo.y + hi.y + 1) * 0.5 - b.plan.d * 0.5)
		var wc := xf * cl
		list.append([Vector2(wc.x, wc.z), b, Vector2((hi.x - lo.x + 1) * 0.5, (hi.y - lo.y + 1) * 0.5)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for e: Array in list:
		var b: Building = e[1]
		var bs := b.world_xf().basis
		var ax := Vector2(bs.x.x, bs.x.z)
		var az := Vector2(bs.z.x, bs.z.z)
		var floors := maxi(b.plan.floors.size(), 1)
		var predio := String(b.lot.get("predio", b.def.get("id", "")))
		draw_building(shade, roofs, e[0], ax, az, e[2].x, e[2].y, floors, _slice_kind(b, floors),
			String(SLICE_USO.get(predio, "")), b.bid + 100000)
	var tile := MapTile.new()
	ground.add(casing)
	ground.add(curb)
	tile.append(ground)
	tile.append(asphalt)
	tile.append(paint)
	tile.append(shade)
	tile.append(roofs)
	return tile


static func draw_world(ci: CanvasItem, cv: CostaVerde, origin: Vector2, center: Vector3, radius := 1,
		under: Texture2D = null, under_at := Vector2.ZERO, extra: MapTile = null) -> void:
	## Para o minimapa (que já desenha em metros, relativo a "origin"): fundo do mapa do estado e
	## as ruas, prédios, praças e matas das células em volta de "center".
	if cv == null or not cv.ready_ok:
		return
	var d := cv.data
	ci.draw_texture_rect(cv.map_texture(), Rect2(Vector2(d.x0, d.z0) - origin, Vector2(d.w, d.h) * d.res), false)
	if under:
		ci.draw_texture(under, under_at - origin)
	var c0 := CostaVerde.cell_of(center)
	var budget := 2
	var tiles: Array[MapTile] = []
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
				tiles.append(got)
	if extra:
		tiles.append(extra)
	_draw_tiles(ci, tiles, Transform2D(0.0, -origin))


func _reserve(rect: Rect2) -> bool:
	for item in _occupied:
		if item.intersects(rect):
			return false
	_occupied.append(rect)
	return true


func _draw_streets() -> void:
	var local = game.hud.map
	var a := _to_world(Vector2.ZERO)
	var b := _to_world(size)
	var lo := CostaVerde.cell_of(Vector3(a.x, 0, a.y))
	var hi := CostaVerde.cell_of(Vector3(b.x, 0, b.y))
	var rect := Rect2(28, 102, size.x - 56, size.y - FOOTER - 122)
	var used := {}
	for y in range(lo.y, hi.y+1):
		for x in range(lo.x, hi.x+1):
			var data: Dictionary = local._cell_info(costa, Vector2i(x,y))
			for street: Array in data.names:
				var road: String = street[0]
				if used.has(road):
					continue
				var clip: PackedVector2Array = local._clip(_to_screen(street[1]), _to_screen(street[2]), rect)
				if clip.is_empty():
					continue
				var len_px := f_body.get_string_size(road, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				if clip[0].distance_to(clip[1]) < len_px + 12:
					continue
				var mid := (clip[0] + clip[1]) * 0.5
				var dir := clip[0].direction_to(clip[1])
				var bounds := dir.abs() * len_px + Vector2(28,28)
				if not _reserve(Rect2(mid - bounds*0.5, bounds)):
					continue
				used[road] = true
				draw_set_transform(mid, dir.angle() if dir.x >= 0 else (-dir).angle(), Vector2.ONE)
				var pos := Vector2(-len_px*0.5, 5)
				draw_string_outline(f_body, pos, road, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color("0a1422db"))
				draw_string(f_body, pos, road, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("fff5e4"))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _mark_gps() -> void:
	var w := _pin if _pin.is_finite() else center
	_pin = Vector2.INF
	teleport_armed = false
	game.hud.set_waypoint(Vector3(w.x, 0, w.y))
	_refresh_ui()
	queue_redraw()


func _clear_gps() -> void:
	game.hud.set_waypoint(Vector3.INF)
	_fit_pending = false
	queue_redraw()


func _switch_mode() -> void:
	var gps = game.hud.gps
	gps.mode = (gps.mode + 1) % 3
	_mode_btn.text = ["Automático", "A pé", "Carro"][gps.mode]
	game.hud._update_route()
	queue_redraw()


func fit_route() -> void:
	var gps = game.hud.gps
	if not gps.target.is_finite():
		return
	_fit_pending = gps.network.task != -1
	var p: Vector3 = game.player.global_position
	var area := Rect2(Vector2(p.x,p.z), Vector2.ZERO).expand(Vector2(gps.target.x,gps.target.z))
	for i in range(gps.cursor+1, gps.line.size()):
		area = area.expand(Vector2(gps.line[i].x, gps.line[i].z))
	var usable := Rect2(430, 158, size.x - 522, size.y - FOOTER - 226)
	if usable.size.x < 300:
		usable = Rect2(56, 268, size.x - 112, size.y - FOOTER - 330)
	zoom = clampf(minf(usable.size.x / maxf(1, area.size.x), usable.size.y / maxf(1, area.size.y)), _min_zoom(), MAX_ZOOM)
	center = area.get_center() - (usable.get_center() - size * 0.5) / zoom
	queue_redraw()


func _draw_navigation() -> void:
	var gps = game.hud.gps
	if not gps.target.is_finite():
		return
	var x0 := Vector2(30, 100)
	draw_style_box(_nav_card, Rect2(x0, Vector2(354, 160 if gps.eta_left > 0.0 else 134)))
	var mode := "A PÉ" if gps.foot else "CARRO"
	if gps.has_ferry:
		mode += "  +  BALSA"
	draw_circle(x0 + Vector2(24,25), 6, Color("ff5d8f"))
	draw_string(f_body, x0 + Vector2(40,31), mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("6de4ce"))
	if gps.remaining > 0:
		draw_string(f_title, x0 + Vector2(180,34), gps.distance_text(gps.remaining), HORIZONTAL_ALIGNMENT_RIGHT, 154, 26, Color("fff5e4"))
		if gps.eta_left > 0.0:
			# hora de chegada pelo relógio do jogo
			var txt: String = gps.eta_text(gps.eta_left) + "  ·  " + gps.arrival_text()
			draw_string(f_body, x0 + Vector2(18,138), txt, HORIZONTAL_ALIGNMENT_LEFT, 318, 18, Color("9ef0ea"))
	draw_string(f_title, x0 + Vector2(18,74), gps.instruction, HORIZONTAL_ALIGNMENT_LEFT, 318, 32, Color("fff5e4"))
	var name_road: String = game.hud.gps_road()
	if game.hud.waypoint.is_finite() and String(game.hud.waypoint_name) != "":
		name_road = "Para: " + String(game.hud.waypoint_name)
	if name_road == "":
		name_road = costa.place_name(gps.target)
	draw_string(f_body, x0 + Vector2(18,108), name_road, HORIZONTAL_ALIGNMENT_LEFT, 318, 19, Color("c6d4de"))


# ------------------------------------------------------------------ lugares (ícones com função)

## Lugar cujo ícone está embaixo do ponto da tela (o mais perto, até 14 px).
func place_at(sp: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 14.0
	for e: Array in _drawn_places:
		var d: float = (e[0] as Vector2).distance_to(sp)
		if d < bd:
			bd = d
			best = e[1]
	return best


## Marca o GPS até o lugar, com o nome dele no cartão da rota.
func go_to_place(pl: Dictionary) -> void:
	var at: Vector2 = pl["pos"]
	var hud: Node = game.hud
	if hud.has_method("set_waypoint_named"):
		hud.call("set_waypoint_named", Vector3(at.x, float(pl["y"]), at.y), String(pl["nome"]))
	else:
		hud.call("set_waypoint", Vector3(at.x, float(pl["y"]), at.y))
	_pin = Vector2.INF
	_refresh_ui()


func _draw_places() -> void:
	_drawn_places.clear()
	var mp := MapPlaces.of(game)
	var a := _to_world(Vector2(0, 84))
	var b := _to_world(size - Vector2(0, FOOTER))
	var r := clampf(6.0 + zoom * 6.0, 7.0, 11.0)
	var taken: Array[Rect2] = []
	for pl: Dictionary in mp.in_rect(Rect2(a, b - a)):
		var c: Dictionary = mp.cat_by_id[pl["cat"]]
		if zoom < float(c.get("zoom", 0.0)):
			continue
		var sp := _to_screen(pl["pos"])
		var box := Rect2(sp - Vector2(r + 2, r + 2), Vector2(r + 2, r + 2) * 2.0)
		var clash := false
		for t in taken:
			if t.intersects(box):
				clash = true
				break
		if clash or _ui_blocks(sp):
			continue
		taken.append(box)
		var hov := not _hover_place.is_empty() and _hover_place == pl
		MapPlaces.draw_icon(self, sp, c, r * (1.3 if hov else 1.0), mp.is_open(pl) == 0)
		_drawn_places.append([sp, pl])
		if _drawn_places.size() >= 400:
			break


## Cartão do lugar embaixo do mouse: nome, tipo, aberto/fechado, distância e o que o clique faz.
func _draw_place_card() -> void:
	if _hover_place.is_empty() or _mouse == Vector2.INF:
		return
	var mp := MapPlaces.of(game)
	var pl := _hover_place
	var c: Dictionary = mp.cat_by_id[pl["cat"]]
	var p: Vector3 = game.player.global_position
	var dist := MapPlaces.distance_text((pl["pos"] as Vector2).distance_to(Vector2(p.x, p.z)))
	var st := mp.status(pl)
	var lines := [String(pl["nome"]), "%s  ·  %s" % [String(c["nome"]), dist], st, "Clique marca  ·  Botão direito traça o GPS"]
	var w := 0.0
	for i in lines.size():
		var f := f_title if i == 0 else f_body
		w = maxf(w, f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24 if i == 0 else 17).x)
	var box := Rect2(_mouse + Vector2(18, 14), Vector2(w + 32, 112))
	if box.end.x > size.x - 10:
		box.position.x = _mouse.x - box.size.x - 18
	if box.end.y > size.y - FOOTER:
		box.position.y = _mouse.y - box.size.y - 14
	draw_style_box(_nav_card, box)
	draw_rect(Rect2(box.position + Vector2(0, 10), Vector2(4, box.size.y - 20)), c["col"])
	var x := box.position.x + 16
	draw_string(f_title, Vector2(x, box.position.y + 32), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("fff5e4"))
	draw_string(f_body, Vector2(x, box.position.y + 56), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("c6d4de"))
	var oc := Color("6de4ce") if mp.is_open(pl) != 0 else Color("ff8a80")
	draw_string(f_body, Vector2(x, box.position.y + 79), lines[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, oc)
	draw_string(f_body, Vector2(x, box.position.y + 101), lines[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.55))


## Legenda à direita: liga e desliga cada tipo de ícone e traça o GPS até o mais perto aberto.
func _build_legend() -> void:
	var mp := MapPlaces.of(game)
	_legend = PanelContainer.new()
	var st := _style_of(Color("0c1421e8"))
	st.set_corner_radius_all(12)
	st.content_margin_left = 14
	st.content_margin_right = 10
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	_legend.add_theme_stylebox_override("panel", st)
	_legend.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_legend)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_legend.add_child(v)
	var t := Label.new()
	t.text = "LUGARES"
	t.add_theme_font_override("font", f_title)
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color("fff5e4"))
	v.add_child(t)
	var sub := Label.new()
	sub.text = "Clique liga/desliga  ·  ➜ GPS no mais perto"
	sub.add_theme_font_override("font", f_body)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color("8fa3b3"))
	v.add_child(sub)
	for c: Dictionary in mp.cats:
		var id := String(c["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var tog := Button.new()
		tog.flat = true
		tog.focus_mode = Control.FOCUS_NONE
		tog.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tog.custom_minimum_size = Vector2(200, 30)
		tog.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tog.add_theme_font_override("font", f_body)
		tog.add_theme_font_size_override("font_size", 17)
		tog.text = "       " + String(c["nome"])
		tog.tooltip_text = "Mostrar ou esconder %s no mapa" % String(c["nome"]).to_lower()
		var ic := LegendIcon.new()
		ic.cat = c
		ic.position = Vector2(4, 4)
		ic.size = Vector2(22, 22)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tog.add_child(ic)
		tog.pressed.connect(_toggle_cat.bind(id))
		row.add_child(tog)
		_legend_rows[id] = tog
		var go := Button.new()
		go.text = "➜"
		go.focus_mode = Control.FOCUS_NONE
		go.custom_minimum_size = Vector2(34, 30)
		go.tooltip_text = "GPS até %s mais perto" % String(c["nome"]).to_lower()
		go.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		go.add_theme_stylebox_override("normal", _style_of(Color("202d3c")))
		go.add_theme_stylebox_override("hover", _style_of(Color("ff5d8f")))
		go.pressed.connect(nearest_of.bind(id))
		row.add_child(go)
	_refresh_legend()


func _toggle_cat(id: String) -> void:
	var mp := MapPlaces.of(game)
	if mp.hidden.has(id):
		mp.hidden.erase(id)
	else:
		mp.hidden[id] = true
	_refresh_legend()
	queue_redraw()


func _refresh_legend() -> void:
	var mp := MapPlaces.of(game)
	for id: String in _legend_rows:
		var b: Button = _legend_rows[id]
		var off := mp.hidden.has(id)
		b.modulate = Color(1, 1, 1, 0.38) if off else Color.WHITE
		b.add_theme_color_override("font_color", Color("c6d4de"))


## GPS até o lugar mais perto daquela categoria (aberto, se houver) e enquadra a rota.
func nearest_of(id: String) -> void:
	var mp := MapPlaces.of(game)
	var pl := mp.nearest(id, game.player.global_position)
	if pl.is_empty():
		game.hud.toast("Nenhum lugar desse tipo no mapa.", "info")
		return
	mp.hidden.erase(id)
	_refresh_legend()
	go_to_place(pl)
	center = pl["pos"]
	fit_route()
	queue_redraw()


class LegendIcon:
	extends Control
	var cat: Dictionary

	func _draw() -> void:
		MapPlaces.draw_icon(self, size * 0.5, cat, 9.0)
