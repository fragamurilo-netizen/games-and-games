extends RefCounted
## Os desenhos pequenos dos lugares em que o atleta anda: cada ponto da academia e do ginásio tem o seu. Servem à placa
## em cima do 3D e às fichas de papel da versão sem bonecos.
const RED := Color("#D20A0A")


static func paint(on: CanvasItem, c: Vector2, id: String, r: float, tone := Color.WHITE, hole := RED) -> void:
	var w := maxf(2.5, r * 0.15)
	match id:
		"chave":
			# Chave de torneio: dois pares que viram um.
			for k: float in [-1.0, 1.0]:
				var y := r * 0.5 * k
				on.draw_polyline(PackedVector2Array([c + Vector2(-r, y - r * 0.32), c + Vector2(-r * 0.2, y - r * 0.32), c + Vector2(-r * 0.2, y + r * 0.32), c + Vector2(-r, y + r * 0.32)]), tone, w * 1.1)
				on.draw_line(c + Vector2(-r * 0.2, y), c + Vector2(r * 0.4, y), tone, w * 1.1)
			on.draw_line(c + Vector2(r * 0.4, -r * 0.5), c + Vector2(r * 0.4, r * 0.5), tone, w * 1.1)
			on.draw_line(c + Vector2(r * 0.4, 0), c + Vector2(r, 0), tone, w * 1.1)
		"gelo":
			for i in 3:
				var d := Vector2.from_angle(PI * i / 3.0 + PI * 0.5) * r
				on.draw_line(c - d, c + d, tone, w, true)
				for k: float in [-1.0, 1.0]:
					var tip := c + d * k * 0.62
					for a: float in [-0.7, 0.7]:
						on.draw_line(tip, tip + (d * k).normalized().rotated(a) * r * 0.34, tone, w * 0.8, true)
		"deita":
			on.draw_circle(c + Vector2(-r * 0.72, -r * 0.05), r * 0.24, tone, true, -1.0, true)
			on.draw_line(c + Vector2(-r * 0.42, r * 0.10), c + Vector2(r, r * 0.10), tone, w * 2.0)
			on.draw_line(c + Vector2(-r, r * 0.52), c + Vector2(r, r * 0.52), tone, w)
		"come":
			# Banana.
			var out := PackedVector2Array()
			for i in 13:
				out.append(c + Vector2(0, -r * 0.55) + Vector2.from_angle(lerpf(0.12, PI - 0.12, i / 12.0)) * r * 1.05)
			for i in 13:
				out.append(c + Vector2(0, -r * 0.75) + Vector2.from_angle(lerpf(PI - 0.16, 0.16, i / 12.0)) * r * 0.82)
			on.draw_colored_polygon(out, tone)
		"familia":
			for k: float in [-0.52, 0.52]:
				on.draw_circle(c + Vector2(r * k, -r * 0.42), r * 0.30, tone, true, -1.0, true)
				on.draw_rect(Rect2(c + Vector2(r * k - r * 0.40, 0), Vector2(r * 0.80, r * 0.75)), tone)
		"podio":
			on.draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.55), Vector2(r * 0.64, r * 1.25)), tone)
			on.draw_rect(Rect2(c + Vector2(-r, -r * 0.05), Vector2(r * 0.62, r * 0.75)), tone)
			on.draw_rect(Rect2(c + Vector2(r * 0.38, r * 0.15), Vector2(r * 0.62, r * 0.55)), tone)
		"gente":
			var box := Rect2(c - Vector2(r * 0.95, r * 0.78), Vector2(r * 1.9, r * 1.25))
			on.draw_rect(box, tone)
			on.draw_colored_polygon(PackedVector2Array([Vector2(box.position.x + r * 0.35, box.end.y - 1), Vector2(box.position.x + r * 0.95, box.end.y - 1), Vector2(box.position.x + r * 0.35, box.end.y + r * 0.5)]), tone)
			for i in 3:
				on.draw_circle(c + Vector2((i - 1) * r * 0.48, -r * 0.15), r * 0.13, hole, true, -1.0, true)
		"saida":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.05), c + Vector2(0, -r * 0.95), c + Vector2(r, -r * 0.05)]), tone)
			on.draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.05), Vector2(r * 1.36, r * 0.92)), tone)
			on.draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.62)), hole)
		"forca":
			on.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), tone, w * 1.2)
			for k: float in [-0.62, 0.62]:
				on.draw_rect(Rect2(c + Vector2(r * k - r * 0.13, -r * 0.68), Vector2(r * 0.26, r * 1.36)), tone)
				on.draw_rect(Rect2(c + Vector2(r * k * 1.42 - r * 0.1, -r * 0.42), Vector2(r * 0.2, r * 0.84)), tone)
		"balanca":
			on.draw_rect(Rect2(c + Vector2(-r * 0.9, r * 0.35), Vector2(r * 1.8, r * 0.4)), tone)
			on.draw_arc(c + Vector2(0, r * 0.1), r * 0.82, PI, TAU, 24, tone, w * 1.3, true)
			on.draw_line(c + Vector2(0, r * 0.1), c + Vector2(r * 0.42, -r * 0.42), tone, w, true)
		"video":
			on.draw_rect(Rect2(c + Vector2(-r, -r * 0.66), Vector2(r * 2.0, r * 1.2)), tone, false, w * 1.2)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.38), c + Vector2(r * 0.42, -r * 0.05), c + Vector2(-r * 0.25, r * 0.28)]), tone)
			on.draw_line(c + Vector2(-r * 0.5, r * 0.82), c + Vector2(r * 0.5, r * 0.82), tone, w)
		"fisio":
			on.draw_rect(Rect2(c + Vector2(-r * 0.24, -r * 0.85), Vector2(r * 0.48, r * 1.7)), tone)
			on.draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.24), Vector2(r * 1.7, r * 0.48)), tone)
		"corrida":
			on.draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.1), c + Vector2(-r * 0.4, r * 0.1), c + Vector2(-r * 0.15, -r * 0.75), c + Vector2(r * 0.2, r * 0.7), c + Vector2(r * 0.42, r * 0.1), c + Vector2(r, r * 0.1)]), tone, w * 1.2, true)
		"sparring", "jaula":
			var ring := PackedVector2Array()
			for i in 9:
				ring.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r * 0.98)
			on.draw_polyline(ring, tone, w * 1.3, true)
			on.draw_circle(c - Vector2(r * 0.3, 0), r * 0.2, tone, true, -1.0, true)
			on.draw_circle(c + Vector2(r * 0.3, 0), r * 0.2, tone, true, -1.0, true)
		"tatame":
			for x in 2:
				for y in 2:
					on.draw_rect(Rect2(c + Vector2((x - 1) * r * 0.9 + r * 0.04, (y - 1) * r * 0.9 + r * 0.04), Vector2(r * 0.82, r * 0.82)), tone)
		"quadro":
			on.draw_rect(Rect2(c + Vector2(-r * 0.5, -r * 0.85), Vector2(r, r * 0.8)), tone)
			on.draw_arc(c + Vector2(0, -r * 0.5), r * 0.78, -0.2, PI + 0.2, 20, tone, w, true)
			on.draw_rect(Rect2(c + Vector2(-r * 0.12, -r * 0.1), Vector2(r * 0.24, r * 0.6)), tone)
			on.draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.5), Vector2(r, r * 0.28)), tone)
		_:
			# Luva: saco, manopla e o que mais for soco.
			on.draw_circle(c + Vector2(r * 0.05, -r * 0.25), r * 0.66, tone, true, -1.0, true)
			on.draw_circle(c + Vector2(-r * 0.62, 0), r * 0.27, tone, true, -1.0, true)
			on.draw_rect(Rect2(c + Vector2(-r * 0.36, r * 0.12), Vector2(r * 0.86, r * 0.3)), tone)
			on.draw_rect(Rect2(c + Vector2(-r * 0.36, r * 0.52), Vector2(r * 0.86, r * 0.32)), tone)
