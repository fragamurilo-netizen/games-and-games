class_name Televisor
extends PanelContainer
## Aparelho de TV da época com a imagem dentro: madeira nos anos 50, plástico nos 80, tela fina depois de 2006.

var ano := 2027
var tela: TextureRect
var chuvisco := false
var _t := 0.0


## tex pode ser nulo: a TV mostra chuvisco.
static func novo(ano_: int, tex: Texture2D, larg := 560.0) -> Televisor:
	var t := Televisor.new()
	t.ano = ano_
	t.chuvisco = tex == null
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var fina := ano_ >= 2006
	var m := StyleBoxEmpty.new()
	m.content_margin_left = 10 if fina else 30
	m.content_margin_top = 10 if fina else (86 if ano_ < 1975 else 28)
	m.content_margin_right = 10 if fina else 118
	m.content_margin_bottom = 42 if fina else (48 if ano_ < 1975 else 34)
	t.add_theme_stylebox_override("panel", m)
	t.tela = TextureRect.new()
	t.tela.texture = tex
	t.tela.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.tela.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var w := larg - m.content_margin_left - m.content_margin_right
	t.tela.custom_minimum_size = Vector2(w, w * (9.0 / 16.0 if fina else 3.0 / 4.0))
	t.tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.tela.draw.connect(t._vidro)
	t.add_child(t.tela)
	return t


func _process(dt: float) -> void:
	if chuvisco:
		_t += dt
		if _t > 0.12:
			_t = 0.0
			tela.queue_redraw()


func _vidro() -> void:
	var r := Rect2(Vector2.ZERO, tela.size)
	if chuvisco:
		tela.draw_rect(r, Color("1a1d22"))
		for i in 900:
			var c := randf()
			tela.draw_rect(Rect2(randf() * r.size.x, floorf(randf() * r.size.y / 3.0) * 3.0, 3 + randf() * 6, 2), Color(c, c, c, 0.5))
	if ano < 2006:
		for y in range(0, int(r.size.y), 4): tela.draw_line(Vector2(0, y), Vector2(r.size.x, y), Color(0, 0, 0, 0.13), 1.0)
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.set_border_width_all(9)
		s.border_color = Color("0c0d10")
		s.set_corner_radius_all(26 if ano < 1975 else 14)
		s.expand_margin_left = 4; s.expand_margin_right = 4; s.expand_margin_top = 4; s.expand_margin_bottom = 4
		tela.draw_style_box(s, r)
	tela.draw_colored_polygon(PackedVector2Array([Vector2(r.size.x * 0.62, 0), Vector2(r.size.x * 0.86, 0), Vector2(r.size.x * 0.52, r.size.y), Vector2(r.size.x * 0.28, r.size.y)]), Color(1, 1, 1, 0.045))


func _draw() -> void:
	var w := size.x
	var h := size.y
	if ano >= 2006:
		draw_style_box(Ui.caixa(Color("0a0b0e"), 6, 0, Color("3a414e")), Rect2(0, 0, w, h - 26))
		draw_rect(Rect2(w * 0.5 - 34, h - 26, 68, 14), Color("1d222b"))
		draw_style_box(Ui.caixa(Color("2a303b"), 4), Rect2(w * 0.5 - 120, h - 13, 240, 9))
		draw_circle(Vector2(w - 18, h - 33), 2.5, Color("ff5a4d"))
		return
	var velha := ano < 1975
	var madeira := Color("7a4a2a") if velha else (Color("3a3d44") if ano > 1986 else Color("5a4a3e"))
	var topo := 60.0 if velha else 0.0
	if velha:
		for x in [-1.0, 1.0]:
			draw_line(Vector2(w * 0.5, topo + 6), Vector2(w * 0.5 + x * 110, 8), Color("b9bec6"), 3.0, true)
			draw_circle(Vector2(w * 0.5 + x * 110, 8), 5, Color("d5dae1"), true, -1, true)
		draw_style_box(Ui.caixa(madeira.darkened(0.4), 8), Rect2(w * 0.5 - 34, topo - 8, 68, 16))
		for x in [46.0, w - 58.0]: draw_colored_polygon(PackedVector2Array([Vector2(x, h - 30), Vector2(x + 14, h - 30), Vector2(x + 9, h), Vector2(x + 3, h)]), madeira.darkened(0.45))
	var corpo := Rect2(0, topo, w, h - topo - (22.0 if velha else 8.0))
	draw_style_box(Ui.caixa(madeira, 18 if velha else 9, 0, madeira.darkened(0.35)), corpo)
	if velha: for i in 7: draw_line(Vector2(12, corpo.position.y + 12 + i * corpo.size.y / 7.4), Vector2(w - 12, corpo.position.y + 16 + i * corpo.size.y / 7.4), madeira.lightened(0.09), 1.0, true)
	draw_style_box(Ui.caixa(Color("17181c"), 12), Rect2(18, topo + 14, w - 122, corpo.size.y - 28))
	var px := w - 52.0
	draw_style_box(Ui.caixa(Color("d9c9a3") if velha else Color("20232a"), 8), Rect2(w - 96, topo + 16, 84, corpo.size.y - 32))
	for i in 2:
		var c := Vector2(px - 2, topo + 56 + i * 66)
		draw_circle(c, 23, Color("2a2320") if velha else Color("3a3f49"), true, -1, true)
		draw_circle(c, 17, Color("b99a55") if velha else Color("59606c"), true, -1, true)
		draw_line(c, c + Vector2.from_angle(-0.7 - i * 1.4) * 16, Color("2a2320"), 4.0, true)
	for i in 8: draw_line(Vector2(w - 84, topo + corpo.size.y - 34 - i * 9), Vector2(w - 24, topo + corpo.size.y - 34 - i * 9), Color(0, 0, 0, 0.35), 3.0)
