class_name StudioLogo
extends StudioStage
## O logo que está sendo montado: grande, nos tamanhos pequenos em que ele aparece no jogo e em uso (camiseta,
## calção, lona e cinturão).

const SCENES := [["logo", "Logo"], ["tamanhos", "Tamanhos"], ["uso", "Em uso"]]
const PAPER := Color("#e9e4d8")
const NIGHT := Color("#1b1c20")

var _data := {}
var _board := StudioLeague.Board.new()


func _init() -> void:
	super()
	scene = "logo"


func _ready() -> void:
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.paint = _paint
	add_child(_board)
	_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_it()


func scenes() -> Array:
	return SCENES


func show_scene(key: String) -> void:
	super(key)
	_board.queue_redraw()


func turn_to(_group: String) -> void:
	if scene != "logo":
		show_scene("logo")


func wear(_kind: String, data: Dictionary) -> void:
	_data = data
	_board.queue_redraw()


## Deitado e no PC os botões da Oficina ficam por cima do palco.
func _room(ci: Control) -> Rect2:
	var side := torn.x > 0.0
	var top := 78.0 if side else 8.0
	return Rect2(torn.x, top, ci.size.x - torn.x, ci.size.y - top - (92.0 if side else torn.w))


func _logo(ci: Control, box: Rect2, detail := 2, mono := false, tint := Color.WHITE, square := false) -> void:
	var k := ci.get_viewport().get_screen_transform().get_scale().x if ci.is_inside_tree() else 1.0
	var tex := LogoArt.texture(_data, LogoDesign.house, clampi(ceili(box.size.y * k * 1.2 / 32.0) * 32, 32, 1024), detail, square, mono)
	if tex == null:
		return
	var full := tex.get_size()
	var fit := full * minf(box.size.x / full.x, box.size.y / full.y)
	ci.draw_texture_rect(tex, Rect2(box.get_center() - fit * 0.5, fit), false, tint)


func _paint(ci: Control) -> void:
	if ci.size.x < 8.0:
		return
	var room := _room(ci)
	match scene:
		"tamanhos":
			_sizes(ci, room)
		"uso":
			_worn(ci, room)
		_:
			ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color("#56585f"))
			ci.draw_rect(Rect2(Vector2(0, ci.size.y * 0.5), Vector2(ci.size.x, ci.size.y * 0.5)), Color("#4b4d54"))
			_logo(ci, room.grow(-minf(room.size.x, room.size.y) * 0.05))


## Claro de um lado e escuro do outro, do grande ao da lista.
func _sizes(ci: Control, room: Rect2) -> void:
	var half := Vector2(ci.size.x, ci.size.y * 0.5)
	ci.draw_rect(Rect2(Vector2.ZERO, half), PAPER)
	ci.draw_rect(Rect2(Vector2(0, half.y), half), NIGHT)
	var sizes := [132.0, 92.0, 56.0, 36.0, 24.0]
	var k := minf(1.0, (room.size.x - 40.0) / 420.0)
	for row in 2:
		var x := room.position.x + 24.0
		var y := lerpf(room.position.y, half.y, 0.5) if row == 0 else lerpf(half.y, room.end.y, 0.5)
		for s: float in sizes:
			s = minf(s * k, absf(half.y - (room.position.y if row == 0 else room.end.y)) * 0.86)
			_logo(ci, Rect2(x, y - s * 0.5, s, s), LogoArt.level(s), false, Color.WHITE, true)
			x += s + 18.0 * k


## Camiseta, calção, lona e a placa do cinturão.
func _worn(ci: Control, room: Rect2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color("#3a3c42"))
	var c := LogoArt.colors(LogoDesign.full(_data), LogoDesign.house)
	var two := room.size.x > room.size.y * 1.9
	var cols := 4 if two else 2
	var cell := Vector2(room.size.x / cols, room.size.y / (1 if two else 2))
	for i in 4:
		var at := room.position + Vector2(cell.x * (i % cols), cell.y * (i / cols))
		var s := minf(cell.x, cell.y) * 0.9
		var box := Rect2(at + (cell - Vector2(s, s)) * 0.5, Vector2(s, s))
		match i:
			0:
				_tee(ci, box, NIGHT)
				_logo(ci, Rect2(box.position + box.size * Vector2(0.31, 0.3), box.size * Vector2(0.38, 0.36)))
			1:
				_shorts(ci, box, c)
				_logo(ci, Rect2(box.position + box.size * Vector2(0.60, 0.52), box.size * Vector2(0.24, 0.24)), 1)
			2:
				_canvas(ci, box)
			_:
				ci.draw_colored_polygon(_poly(box, [0.02, 0.36, 0.24, 0.36, 0.34, 0.22, 0.66, 0.22, 0.76, 0.36, 0.98, 0.36, 0.98, 0.66, 0.76, 0.66, 0.66, 0.8, 0.34, 0.8, 0.24, 0.66, 0.02, 0.66]), Color("#17130d"))
				ci.draw_colored_polygon(_poly(box, [0.3, 0.3, 0.38, 0.25, 0.62, 0.25, 0.7, 0.3, 0.7, 0.72, 0.62, 0.77, 0.38, 0.77, 0.3, 0.72]), Color("#b98a35"))
				ci.draw_colored_polygon(_poly(box, [0.325, 0.33, 0.395, 0.285, 0.605, 0.285, 0.675, 0.33, 0.675, 0.69, 0.605, 0.735, 0.395, 0.735, 0.325, 0.69]), Color("#5c4014"))
				_logo(ci, Rect2(box.position + box.size * Vector2(0.35, 0.33), box.size * Vector2(0.30, 0.36)), 2, true, Color("#f6d98c"))


static func _poly(r: Rect2, flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(r.position + r.size * Vector2(flat[i], flat[i + 1]))
	return out


func _tee(ci: Control, r: Rect2, c: Color) -> void:
	ci.draw_colored_polygon(_poly(r, [0.34, 0.08, 0.42, 0.13, 0.5, 0.145, 0.58, 0.13, 0.66, 0.08, 0.82, 0.14, 0.98, 0.36, 0.84, 0.45, 0.77, 0.37, 0.77, 0.95, 0.23, 0.95, 0.23, 0.37, 0.16, 0.45, 0.02, 0.36, 0.18, 0.14]), c)
	ci.draw_polyline(_poly(r, [0.34, 0.08, 0.42, 0.13, 0.5, 0.145, 0.58, 0.13, 0.66, 0.08]), c.lightened(0.22), 3.0, true)


func _shorts(ci: Control, r: Rect2, c: Dictionary) -> void:
	ci.draw_colored_polygon(_poly(r, [0.16, 0.14, 0.84, 0.14, 0.95, 0.86, 0.57, 0.9, 0.5, 0.46, 0.43, 0.9, 0.05, 0.86]), c.campo)
	ci.draw_colored_polygon(_poly(r, [0.16, 0.14, 0.84, 0.14, 0.855, 0.25, 0.145, 0.25]), c.borda)
	ci.draw_colored_polygon(_poly(r, [0.05, 0.86, 0.06, 0.8, 0.438, 0.84, 0.43, 0.9]), c.borda)
	ci.draw_colored_polygon(_poly(r, [0.95, 0.86, 0.94, 0.8, 0.562, 0.84, 0.57, 0.9]), c.borda)


## O meio da gaiola visto do alto, com a marca pintada na lona.
func _canvas(ci: Control, r: Rect2) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(r.get_center() + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r.size * 0.5)
	ci.draw_colored_polygon(pts, Color("#101114"))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(r.get_center() + (p - r.get_center()) * 0.93)
	ci.draw_colored_polygon(inner, Color("#d9d7d0"))
	_logo(ci, Rect2(r.position + r.size * 0.24, r.size * 0.52))
