class_name Poster
extends Control
## Cartaz tipográfico gerado: cada gênero tem um desenho e cada filme, uma variação própria.

var f := {}
var nomes := []


static func novo(m: Mundo, filme: Dictionary, largura := 150) -> Poster:
	var p := Poster.new()
	p.f = filme
	for x in filme.papeis.slice(0, 2):
		if x.ator != "":
			p.nomes.append(m.pessoa(x.ator).nome)
	p.custom_minimum_size = Vector2(largura, largura * 1.48)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.clip_contents = true
	return p


func _draw() -> void:
	var w := size.x
	var h := size.y
	var r := RandomNumberGenerator.new()
	r.seed = absi(str(f.titulo).hash())
	var cor := Color(Banco.generos[f.genero].cor)
	var claro := cor.lightened(0.72)
	var escuro := cor.darkened(0.62)
	var inverte := r.randf() < 0.4
	var fundo := claro if inverte else escuro
	var traço := escuro if inverte else claro
	draw_rect(Rect2(0, 0, w, h), fundo)
	var c := Vector2(w * r.randf_range(0.35, 0.65), h * 0.4)
	match f.genero:
		"acao", "policial":
			for i in 9:
				var y := h * (0.1 + 0.075 * i)
				draw_line(Vector2(-10, y + w * 0.35), Vector2(w + 10, y - w * 0.35 * r.randf_range(0.6, 1.1)), cor if i % 2 else traço, w * r.randf_range(0.008, 0.045), true)
		"ficcao":
			draw_circle(c, w * 0.3, cor, true, -1, true)
			for i in 3:
				draw_arc(c, w * (0.36 + i * 0.09), r.randf() * 3, r.randf() * 3 + 3.5, 48, traço, w * 0.012, true)
			for i in 26:
				draw_circle(Vector2(r.randf() * w, r.randf() * h * 0.7), w * 0.005, traço)
		"terror":
			draw_circle(c, w * 0.34, cor, true, -1, true)
			var pts := PackedVector2Array([Vector2(0, h * 0.72)])
			for i in 9:
				pts.append(Vector2(w * i / 8.0, h * (0.3 + r.randf() * 0.3 if i % 2 else 0.62)))
			pts.append(Vector2(w, h * 0.72))
			draw_colored_polygon(pts, fundo)
		"fantasia", "aventura":
			draw_circle(Vector2(c.x, h * 0.3), w * 0.17, traço, true, -1, true)
			for k in 3:
				var b := h * (0.5 + k * 0.1)
				var px := w * r.randf_range(0.2, 0.8)
				draw_colored_polygon(PackedVector2Array([Vector2(px - w * 0.7, b + h * 0.25), Vector2(px, b - h * 0.18), Vector2(px + w * 0.7, b + h * 0.25)]), cor.lerp(fundo, k * 0.35))
		"comedia":
			for i in 7:
				draw_circle(Vector2(w * r.randf(), h * r.randf_range(0.12, 0.62)), w * r.randf_range(0.06, 0.17), cor if i % 2 else traço, true, -1, true)
		"romance":
			draw_circle(Vector2(w * 0.4, h * 0.38), w * 0.25, cor, true, -1, true)
			draw_circle(Vector2(w * 0.6, h * 0.38), w * 0.25, Color(traço, 0.75), true, -1, true)
		"musical":
			for i in 11:
				var alt := h * r.randf_range(0.08, 0.42)
				draw_rect(Rect2(w * (0.06 + i * 0.082), h * 0.62 - alt, w * 0.05, alt), cor if i % 3 else traço)
		"drama", "suspense":
			var lx := w * r.randf_range(0.2, 0.5)
			draw_rect(Rect2(lx, h * 0.16, w * 0.32, h * 0.46), traço if f.genero == "drama" else cor)
			draw_colored_polygon(PackedVector2Array([Vector2(lx, h * 0.62), Vector2(lx + w * 0.32, h * 0.62), Vector2(lx + w * 0.7, h), Vector2(lx - w * 0.2, h)]), Color(cor, 0.55))
		"historico":
			for i in 5:
				draw_rect(Rect2(w * (0.12 + i * 0.165), h * 0.26, w * 0.09, h * 0.36), cor)
			draw_rect(Rect2(w * 0.07, h * 0.2, w * 0.86, h * 0.045), traço)
			draw_rect(Rect2(w * 0.07, h * 0.62, w * 0.86, h * 0.03), traço)
	# Miniatura fica só com o desenho: o título já aparece ao lado.
	if w < 90:
		return
	draw_rect(Rect2(0, h * 0.69, w, h * 0.31), fundo)
	var y0 := h * 0.055
	for n in nomes:
		draw_string(Ui.forte, Vector2(w * 0.06, y0 + w * 0.03), str(n).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w * 0.88, maxi(7, int(w * 0.052)), traço)
		y0 += w * 0.075
	# O título ocupa duas linhas no máximo e encolhe até caber.
	var tam := int(w * 0.2)
	while tam > 9 and Ui.titulo.get_multiline_string_size(str(f.titulo).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w * 0.88, tam).y > h * 0.27:
		tam -= 1
	draw_multiline_string(Ui.titulo, Vector2(w * 0.06, h * 0.7 + tam * 0.95), str(f.titulo).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w * 0.88, tam, 3, traço)
