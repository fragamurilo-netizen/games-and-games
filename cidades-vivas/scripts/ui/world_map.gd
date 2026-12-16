class_name WorldMap
extends Control
## Mapa do estado de Costa Verde em tela cheia (tecla M): imagem gerada pelo assador
## (data/world/mapa.dat, 20 m por pixel), arrastar com o mouse, zoom na roda, nomes de cidades,
## bairros, rios, lagos, ilhas e marcos tirados do mundo.json, e o marcador do jogador.
## O jogo fica pausado enquanto o mapa está aberto.

const ZOOM_MIN := 0.12     # pixels da tela por pixel do mapa
const ZOOM_MAX := 12.0
const BG := Color("10161c")
const TXT := Color(1, 1, 1, 0.96)
const OUTLINE := Color(0.06, 0.08, 0.1, 0.95)

var game: Node
var data: WorldData
var tex: ImageTexture
var zoom := 1.0
var center := Vector2.ZERO          # metros (x, z) no meio da tela
var _drag := false
var _font: Font
var _font_body: Font


func setup(g: Node, wd: WorldData) -> void:
	game = g
	data = wd
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_font = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	_font_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	var img := data.map_img
	if img and not img.is_empty():
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		var p: Vector3 = game.player.global_position
		center = Vector2(p.x, p.z)
		zoom = 2.0
		queue_redraw()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("mapa"):
		if visible or not get_tree().paused:
			toggle()
			get_viewport().set_input_as_handled()
	elif visible and ev.is_action_pressed("pausar"):
		toggle()
		get_viewport().set_input_as_handled()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var before := _to_world(mb.position)
			zoom = clampf(zoom * (1.2 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), ZOOM_MIN, ZOOM_MAX)
			var after := _to_world(mb.position)
			center += before - after
		queue_redraw()
	elif ev is InputEventMouseMotion and _drag:
		center -= (ev as InputEventMouseMotion).relative / zoom * data.res
		queue_redraw()


func _px_per_m() -> float:
	return zoom / data.res


func _to_screen(x: float, z: float) -> Vector2:
	return size * 0.5 + (Vector2(x, z) - center) * _px_per_m()


func _to_world(s: Vector2) -> Vector2:
	return center + (s - size * 0.5) / _px_per_m()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if tex == null:
		return
	var tl := _to_screen(data.x0, data.z0)
	draw_texture_rect(tex, Rect2(tl, Vector2(data.w, data.h) * zoom), false)
	var k := _px_per_m()
	var m: Dictionary = data.meta
	# rios e lagos (nome só com zoom)
	if k > 0.03:
		for r: Dictionary in m.get("rios", []):
			var pts: Array = r["pts"]
			if pts.size() > 2:
				var p: Array = pts[pts.size() / 2]
				_label(_to_screen(p[0], p[1]), String(r["nome"]), 15, Color("a9d6f0"), true)
		for l: Dictionary in m.get("lagos", []):
			var c := Vector2.ZERO
			for p: Array in l["pts"]:
				c += Vector2(p[0], p[1])
			c /= maxf(1.0, (l["pts"] as Array).size())
			_label(_to_screen(c.x, c.y), String(l["nome"]), 15, Color("a9d6f0"), true)
	for il: Dictionary in m.get("ilhas", []):
		_label(_to_screen(il["c"][0], il["c"][1]), String(il["nome"]), 15, Color("e8dfc4"), true)
	# bairros quando perto
	if k > 0.12:
		for b: Dictionary in m.get("bairros", []):
			if String(b["nome"]) != String(b["cidade"]):
				_label(_to_screen(b["c"][0], b["c"][1]), String(b["nome"]).to_upper(), 13, Color(1, 1, 1, 0.8), true)
	if k > 0.06:
		for mc: Dictionary in m.get("marcos", []):
			var s := _to_screen(mc["c"][0], mc["c"][1])
			draw_circle(s, 4.0, Color("f2c14e"))
			_label(s + Vector2(0, 14), String(mc["nome"]), 13, Color("f2e3b0"), true)
	# cidades e vilas
	for c: Dictionary in m.get("cidades", []):
		var vila := bool(c.get("vila", false))
		if vila and k < 0.04:
			continue
		var s := _to_screen(c["c"][0], c["c"][1])
		if k > 0.12 and not vila:
			s.y -= 26.0
		_label(s, String(c["nome"]).to_upper() if not vila else String(c["nome"]), 24 if not vila else 16, TXT, false)
	# jogador
	if game and game.player:
		var p: Vector3 = game.player.global_position
		var s := _to_screen(p.x, p.z)
		var yaw: float = game.player.rotation.y
		var wd := Vector2(sin(yaw), cos(yaw))
		var side := Vector2(-wd.y, wd.x)
		var pts := PackedVector2Array([s + wd * 14.0, s - wd * 9.0 + side * 9.0, s - wd * 4.0, s - wd * 9.0 - side * 9.0])
		draw_circle(s, 18.0, Color(1, 1, 1, 0.18))
		draw_colored_polygon(pts, Color("ff6b4a"))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, 2.0, true)
	# legenda e escala
	var km := 1000.0 * k
	var steps := [1.0, 2.0, 5.0, 10.0]
	var n_km := 1.0
	for s: float in steps:
		if s * km < size.x * 0.18:
			n_km = s
	var base := Vector2(36, size.y - 40)
	draw_rect(Rect2(base - Vector2(10, 32), Vector2(n_km * km + 20, 44)), Color(0, 0, 0, 0.45))
	draw_line(base, base + Vector2(n_km * km, 0), Color.WHITE, 3.0)
	draw_string(_font_body, base + Vector2(0, -10), "%d km" % int(n_km), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	var here := ""
	if game and game.has_method("place_name") and game.player:
		here = game.place_name(game.player.global_position)
	draw_string(_font, Vector2(36, 54), "COSTA VERDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	if here != "":
		draw_string(_font_body, Vector2(38, 82), "Você está em: " + here, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))
	draw_string(_font_body, Vector2(size.x - 380, size.y - 24), "Arraste para mover · roda para zoom · M fecha", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))


func _label(p: Vector2, text: String, fs: int, col: Color, italic_like: bool) -> void:
	if p.x < -200 or p.y < -50 or p.x > size.x + 200 or p.y > size.y + 50:
		return
	var f := _font_body if italic_like else _font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := p - Vector2(w * 0.5, -fs * 0.35)
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, OUTLINE)
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
