extends SubViewport
## Imagem do telão da sala: marca do programa, texto e até oito rostos. Só redesenha quando muda.

const F_TIT := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const F_TXT := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
var programa := "VIGIADOS"
var texto := ""
var ids: Array = []
var faces := {}          # id -> {nome, tex}
var tema := Color("#ff6a3c")
var _canvas: Control


func _init() -> void:
	size = Vector2i(1280, 720)
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	_canvas = Control.new()
	_canvas.size = Vector2(1280, 720)
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)


func show_text(t: String, who: Array, cor := Color("#ff6a3c")) -> void:
	texto = t
	ids = who
	tema = cor
	refresh()


func refresh() -> void:
	if _canvas != null:
		_canvas.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


static func eye(ci: CanvasItem, c: Vector2, r: float, a: Color, b: Color) -> void:
	## Marca: olho formado por duas lentes, com a íris em forma de lente de câmera.
	var up := PackedVector2Array()
	for k in 33:
		var t := k / 32.0 * 2.0 - 1.0
		up.append(c + Vector2(t * r * 1.7, -r * (1.0 - t * t)))
	for k in range(32, -1, -1):
		var t := k / 32.0 * 2.0 - 1.0
		up.append(c + Vector2(t * r * 1.7, r * (1.0 - t * t)))
	ci.draw_polyline(up, a, r * 0.13, true)
	ci.draw_circle(c, r * 0.66, b)
	ci.draw_circle(c, r * 0.44, a)
	ci.draw_circle(c, r * 0.24, Color("#14101c"))
	ci.draw_circle(c + Vector2(-0.14, -0.16) * r, r * 0.09, Color.WHITE)


func _draw_all() -> void:
	var ci := _canvas
	var w := 1280.0
	var esc := Color("#1a0f2e")
	ci.draw_rect(Rect2(0, 0, w, 720), esc)
	for k in 24:   # raios saindo do canto
		var a := k * TAU / 24.0
		var o := Vector2(640, 330)
		if k % 2 == 0:
			ci.draw_colored_polygon(PackedVector2Array([o, o + Vector2(cos(a), sin(a)) * 1200, o + Vector2(cos(a + TAU / 24), sin(a + TAU / 24)) * 1200]), Color(tema, 0.16))
	ci.draw_rect(Rect2(0, 640, w, 80), Color(tema, 0.92))
	eye(ci, Vector2(74, 680), 23, Color("#fff4dc"), Color("#ffb02e"))
	ci.draw_string(F_TIT, Vector2(130, 701), programa, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color("#fff4dc"))
	ci.draw_string(F_TXT, Vector2(860, 697), "AO VIVO", HORIZONTAL_ALIGNMENT_RIGHT, 370, 44, Color("#1a0f2e"))
	if texto == "" and ids.is_empty():
		eye(ci, Vector2(640, 245), 150, Color("#fff4dc"), Color("#ffb02e"))
		var s := F_TIT.get_string_size(programa, HORIZONTAL_ALIGNMENT_LEFT, -1, 150)
		ci.draw_string(F_TIT, Vector2(640 - s.x * 0.5, 570), programa, HORIZONTAL_ALIGNMENT_LEFT, -1, 150, Color("#fff4dc"))
		return
	var linhas := texto.split("\n", false)
	var com_rostos := not ids.is_empty()
	var fs := 118 if linhas.size() <= 1 else (92 if linhas.size() == 2 else 66)
	for l: String in linhas:
		while fs > 26 and F_TIT.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 1180:
			fs -= 4
	var alt := fs * 1.02
	var y := (150.0 if com_rostos else 330.0) - alt * (linhas.size() - 1) * 0.5 + fs * 0.35
	for l: String in linhas:
		ci.draw_string(F_TIT, Vector2(44, y + 5), l, HORIZONTAL_ALIGNMENT_CENTER, 1192, fs, Color(0, 0, 0, 0.5))
		ci.draw_string(F_TIT, Vector2(40, y), l, HORIZONTAL_ALIGNMENT_CENTER, 1200, fs, Color("#fff4dc"))
		y += alt
	var n := mini(ids.size(), 8)
	if n == 0:
		return
	var lado := minf(260.0, 1160.0 / n - 24.0)
	var x := 640.0 - (lado + 24.0) * n * 0.5 + 12.0
	for i in n:
		var r := Rect2(x + i * (lado + 24.0), 610.0 - lado - 58.0, lado, lado)
		var f: Dictionary = faces.get(ids[i], {})
		ci.draw_rect(r.grow(6), tema)
		ci.draw_rect(r, Color("#3a2352"))
		if f.get("tex") is Texture2D:
			ci.draw_texture_rect(f.tex, r, false)
		else:   # silhueta
			ci.draw_circle(r.get_center() - Vector2(0, lado * 0.08), lado * 0.2, Color("#ffcf8a"))
			ci.draw_circle(r.get_center() + Vector2(0, lado * 0.40), lado * 0.32, Color("#ffcf8a"))
			ci.draw_rect(Rect2(r.position + Vector2(0, lado), Vector2(lado, lado * 0.3)), esc)
		ci.draw_string(F_TXT, Vector2(r.position.x - 10, r.end.y + 44), str(f.get("nome", "")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, lado + 20, int(clampf(lado * 0.17, 22, 40)), Color("#fff4dc"))
