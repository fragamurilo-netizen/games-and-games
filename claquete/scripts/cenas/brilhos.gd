class_name Brilhos
extends Control
## O que passa por cima do palco: fachos de refletor no céu, estouros de flash e papel picado. Tudo desenhado na hora.

var fachos := []        ## [ponto na tela, fase, cor]
var flashes := []       ## [ponto, tempo, tamanho]
var papeis := []        ## [ponto, velocidade, giro, cor, vida]
var t := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD


func flash(p: Vector2, tam := 26.0) -> void:
	flashes.append([p, 0.0, tam])


func confete(p: Vector2, n := 90, largura := 500.0) -> void:
	for i in n: papeis.append([p + Vector2(randf_range(-largura, largura), randf_range(-260, 0)), Vector2(randf_range(-30, 30), randf_range(90, 200)), randf() * TAU, [Color("f5c542"), Color("ff7a8a"), Color("7fd0ff"), Color("fff1c8"), Color("9be08a")][i % 5], randf_range(3.0, 6.0)])


func _process(dt: float) -> void:
	t += dt
	for f in flashes: f[1] += dt
	flashes = flashes.filter(func(f): return f[1] < 0.28)
	for q in papeis:
		q[0] += (q[1] + Vector2(sin(t * 3.0 + q[2]) * 40.0, 0)) * dt
		q[2] += dt * 5.0
		q[4] -= dt
	papeis = papeis.filter(func(q): return q[4] > 0.0)
	queue_redraw()


func _draw() -> void:
	for f in fachos:
		var a := -PI / 2 + sin(t * 0.45 + f[1]) * 0.5
		var d := Vector2.from_angle(a)
		var n := d.orthogonal()
		var c: Color = f[2]
		draw_polygon(PackedVector2Array([f[0] - n * 7, f[0] + n * 7, f[0] + d * 900 + n * 95, f[0] + d * 900 - n * 95]), PackedColorArray([Color(c, 0.34), Color(c, 0.34), Color(c, 0.0), Color(c, 0.0)]))
	for f in flashes:
		var k: float = 1.0 - f[1] / 0.28
		draw_circle(f[0], f[2] * (0.5 + k), Color(0.8, 0.9, 1.0, 0.25 * k))
		draw_circle(f[0], f[2] * 0.4 * k, Color(1, 1, 1, 0.95 * k))
		for i in 4:
			var d: Vector2 = Vector2.from_angle(i * PI / 2 + 0.4) * f[2] * 2.4 * k
			draw_line(f[0], f[0] + d, Color(0.85, 0.93, 1.0, 0.6 * k), 1.6)
	for q in papeis:
		var w := absf(cos(q[2])) * 7.0 + 1.0
		draw_rect(Rect2(q[0] - Vector2(w, 4) * 0.5, Vector2(w, 9)), Color(q[3], minf(1.0, q[4])))
