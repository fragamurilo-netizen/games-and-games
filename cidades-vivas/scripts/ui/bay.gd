extends Control
## Gravura vetorial da baía. O cenário fica no cache do CanvasItem, apenas os
## faróis e os reflexos se movem. No carregamento até essa camada é estática.

const UI := preload("res://scripts/ui/aurora.gd")
var loading := false
var _lights: Lights


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights = Lights.new()
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_lights)


func set_motion(on: bool) -> void:
	_lights.set_process(on)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var rng := RandomNumberGenerator.new()
	rng.seed = 231726
	var sea := h * 0.62
	var sun := Vector2(w * 0.713, h * 0.385)
	_sky(0, h * 0.28, Color("102344"), Color("865374"))
	_sky(h * 0.28, h * 0.48, Color("865374"), Color("ff8961"))
	_sky(h * 0.48, sea + 1, Color("ff8961"), Color("ffd991"))
	for k in 23:
		draw_circle(sun, h * (0.31 - k * 0.008), Color(1.0, 0.61, 0.28, 0.021))
	draw_circle(sun, h * 0.125, Color("ffe0a0"), true, -1, true)
	# Nuvens finas em leques de luz.
	for i in 16:
		var x := rng.randf_range(w * 0.16, w)
		var y := rng.randf_range(h * 0.15, h * 0.49)
		var width := w * rng.randf_range(0.055, 0.18)
		for k in 4:
			var a := Vector2(x + k * 17, y + k * 6)
			var b := a + Vector2(width * rng.randf_range(0.3, 1.0), -3)
			draw_line(a, b, Color(1.0, 0.84, 0.61, 0.15), 5.0 if k == 1 else 1.6, true)
	for i in 7:
		var a := Vector2(w * (0.54 + i * 0.021), h * (0.23 - sin(i * 0.6) * 0.035 + rng.randf() * 0.027))
		var k := rng.randf_range(5, 13)
		draw_polyline(PackedVector2Array([a + Vector2(-k, -k * 0.5), a, a + Vector2(k, -k * 0.35)]), Color("462e47"), 2, true)
	for level in 3:
		var line := PackedVector2Array([Vector2(0, sea + 1)])
		for i in 181:
			var u := i / 180.0
			var height := 0.15 + 0.055 * sin(u * 19 + level) + 0.042 * sin(u * 31 + level * 4) + 0.011 * sin(u * 60)
			height *= 0.6 + minf(1, absf(u - 0.72) * 7.0)
			height *= 1.0 - level * 0.23
			line.append(Vector2(u * w, sea - (height + rng.randf() * 0.009) * h))
		line.append(Vector2(w, sea + 1))
		draw_colored_polygon(line, [Color("ba6462"), Color("80465a"), Color("523550")][level])
	for layer in 2:
		var x := 0.0
		while x < w:
			var bw := rng.randf_range(11.0, 34.0) * (1 + layer * 0.65)
			var tall := rng.randf_range(0.028, 0.13 + layer * 0.076)
			tall *= 0.25 + minf(1.0, absf(x / w - 0.72) * 7.0)
			var bh := h * tall
			var ink := Color("482e49") if layer == 0 else Color("192039")
			var p := Vector2(x, sea - bh)
			draw_rect(Rect2(p, Vector2(bw, bh + 1)), ink)
			draw_rect(Rect2(x, p.y, 3.0, bh), Color("a35259"))
			draw_rect(Rect2(x + bw * 0.28, p.y - 5, bw * 0.59, 6), ink)
			if layer == 1:
				if bh > h * 0.14:
					draw_line(p + Vector2(8, 0), p + Vector2(8, -28), ink, 2)
					draw_circle(p + Vector2(8, -28), 2.0, UI.ACCENT)
				for row in int(bh / 10.0):
					for col in int(bw / 10.0):
						if rng.randf() < 0.42:
							draw_rect(Rect2(x + 5 + col * 10, p.y + 6 + row * 10, 6, 3), Color(1.0, 0.74, 0.43, rng.randf_range(0.3, 0.95)))
			x += bw + rng.randf_range(0, 7)
	_sky(sea, h, Color("734058"), Color("0b192a"))
	for i in 390:
		var x := rng.randf_range(0, w)
		var y := rng.randf_range(sea, h)
		var light := Color("ffb266") if absf(x - sun.x) < rng.randf_range(40, 210) else Color("13283b")
		draw_rect(Rect2(x, y, rng.randf_range(12, 116), rng.randf_range(1, 4)), Color(light, rng.randf_range(0.1, 0.48)))
	_bridge(w, h)
	# Palmeiras, cais e encosta em primeiro plano.
	var p := Vector2(w * 0.915, h * 0.306)
	_palm(p, h * 0.60, 1)
	_palm(Vector2(w * 1.006, h * 0.45), h * 0.41, -1)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.65, h), Vector2(w * 0.83, h * 0.91), Vector2(w * 0.935, h * 0.86), Vector2(w, h * 0.78), Vector2(w, h)]), UI.INK)
	var shade := Color(UI.INK, 0.95)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.625, 0), Vector2(w * 0.625, h), Vector2(0, h)]),
		PackedColorArray([shade, Color(shade, 0.0), Color(shade, 0.0), shade]))
	_sky(h * (0.59 if loading else 0.82), h, Color(UI.INK, 0.0), UI.INK)


func _palm(center: Vector2, height: float, side: float) -> void:
	var ink := UI.INK
	for i in 20:
		var t := i / 20.0
		var p := center + Vector2(side * t * (0.21 - 0.09 * t), t) * height
		var next := t + 0.05
		var q := center + Vector2(side * next * (0.21 - 0.09 * next), next) * height
		draw_line(p, q, ink, height * (0.027 + 0.035 * t), true)
		draw_circle(p, height * (0.014 + 0.018 * t), ink)
	for j in 13:
		var angle := -PI + j * 0.33
		var reach := height * (0.27 + sin(j * 1.4) * 0.073)
		var dir := Vector2.from_angle(angle)
		var last := center
		for k in range(1, 20):
			var t := float(k) / 19.0
			var p := center + (dir * t + Vector2(0, 0.54 * t * t)) * reach
			var len := 0.23 * sin(t * PI) * reach
			draw_line(last, p, ink, maxf(1.2, 7.0 - 6.0 * t), true)
			var tip := p + (Vector2(0, 1) + dir * (0.52 + 0.18 * sin(k * 2))) * len
			if absf((p - last).cross(tip - last)) > 0.1:
				draw_colored_polygon(PackedVector2Array([last, p + (p - last) * 0.45, tip]), ink)
			last = p


func _bridge(w: float, h: float) -> void:
	var deck := h * 0.743
	var ink := Color("0c192b")
	for i in 2:
		var mast := Vector2(w * (0.569 + i * 0.266), deck)
		var peak := mast - Vector2(0, h * 0.226)
		draw_rect(Rect2(peak - Vector2(6, 0), Vector2(12, h * 0.29)), ink)
		for cable in range(1, 10):
			for side in [-1, 1]:
				var foot := mast + Vector2(side * cable * w * 0.014, 0)
				draw_line(peak + Vector2(0, (10 - cable) * 8), foot, ink, 2.3, true)
		draw_circle(peak, 3.0, UI.ACCENT)
		draw_line(mast + Vector2(0, 0.063 * h), mast + Vector2(0, 0.13 * h), Color(0.05, 0.04, 0.11, 0.38), 13.0)
	draw_rect(Rect2(0, deck, w, 12), ink)
	for j in 25:
		var a := Vector2(w * j / 25, deck)
		draw_line(a, a - Vector2(0, 18), ink, 2)
		draw_circle(a - Vector2(0, 18), 2, UI.GOLD)


func _sky(y0: float, y1: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([a, a, b, b]))


class Lights extends Control:
	var t := 0.0
	var next := 0.0

	func _process(delta: float) -> void:
		t += delta
		if t > next:
			next = t + 1.0 / 24
			queue_redraw()

	func _draw() -> void:
		for car in 20:
			var x := size.x * (0.39 + fposmod(car * 0.123 + t * 0.014, 0.55))
			draw_rect(Rect2(x, size.y * 0.743 - 3, 8, 3), UI.GOLD)
		for i in 50:
			var a := i / 50.0
			var y := size.y * (0.62 + a * 0.105)
			var wob := sin(t * 1.8 + i * 1.7) * 28.0
			var w := (130.0 + 140.0 * a) * (0.6 + 0.4 * sin(t * 0.9 + i * 2.3))
			draw_rect(Rect2(size.x * 0.713 - w * 0.5 + wob, y, w, 2.0), Color(1.0, 0.78, 0.55, 0.5 * (1.0 - a) + 0.05))
