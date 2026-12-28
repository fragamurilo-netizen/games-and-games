extends RefCounted
## Silhueta da cidade da noite (4.21.0): prédios sorteados pelo nome da cidade e, nas que todo mundo
## reconhece, o marco no lugar. Desenho simples de contorno, sem foto e sem arquivo.

const MARKS := {
	"Las Vegas": ["agulha", "piramide", "roda"], "Rio de Janeiro": ["morro", "bondinho"], "Paris": ["ferro"], "London": ["relogio", "roda"], "Londres": ["relogio", "roda"],
	"New York": ["pinaculo", "pinaculo"], "Nova York": ["pinaculo", "pinaculo"], "Newark": ["pinaculo"], "Brooklyn": ["ponte"], "São Paulo": ["antena", "ponte"], "Toronto": ["agulha"],
	"Seattle": ["agulha"], "San Francisco": ["ponte"], "Abu Dhabi": ["vela", "cupula"], "Dubai": ["pinaculo", "vela"], "Riyadh": ["abridor"], "Riad": ["abridor"], "Sydney": ["concha", "ponte"],
	"Tokyo": ["ferro"], "Tóquio": ["ferro"], "Shanghai": ["perola"], "Xangai": ["perola"], "Macau": ["perola"], "Berlin": ["perola"], "Berlim": ["perola"], "Singapore": ["deque"], "Singapura": ["deque"],
	"Bangkok": ["cupula"], "Istanbul": ["cupula"], "Istambul": ["cupula"], "Baku": ["cupula"], "Mexico City": ["piramide"], "Cidade do México": ["piramide"], "Chicago": ["antena", "antena"],
	"Lisboa": ["ponte"], "Porto Alegre": ["ponte"], "Florianópolis": ["ponte"], "Belo Horizonte": ["morro"], "Vitória": ["morro"], "Denver": ["serra"], "Salt Lake City": ["serra"], "Vancouver": ["serra"], "Almaty": ["serra"], "Tbilisi": ["serra", "cupula"],
	"Moscow": ["cupula", "pinaculo"], "Moscou": ["cupula", "pinaculo"], "Curitiba": ["agulha"], "Brasília": ["cupula"], "Phoenix": ["serra"], "Miami": ["palmeira", "palmeira"], "Honolulu": ["palmeira", "serra"], "Fortaleza": ["palmeira"], "Natal": ["palmeira"], "Salvador": ["palmeira"], "Recife": ["ponte", "palmeira"], "Los Angeles": ["palmeira", "palmeira"], "Anaheim": ["palmeira"], "Perth": ["palmeira"],
}


static func draw(ci: CanvasItem, city: String, box: Rect2, haze: Color, light: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["skyline", city])
	var ground := box.position.y + box.size.y
	var top := box.size.y
	# Duas camadas: a de trás mais clara, tomada pela névoa da cor da noite.
	for layer in 2:
		var ink := haze.darkened(0.62).lerp(Color("#07090D"), 0.25 + layer * 0.65)
		var x := box.position.x - rng.randf() * 20.0
		while x < box.end.x:
			var bw := rng.randf_range(0.035, 0.085) * maxf(box.size.x, top * 0.8)
			var bh := top * (rng.randf_range(0.42, 0.62) if layer == 0 else rng.randf_range(0.26, 0.46))
			var r := Rect2(x, ground - bh, bw, bh)
			ci.draw_rect(r, ink)
			if rng.randf() < 0.3:
				ci.draw_rect(Rect2(x + bw * 0.2, ground - bh - top * 0.03, bw * 0.6, top * 0.035), ink)
			if rng.randf() < 0.22:
				ci.draw_line(Vector2(x + bw * 0.5, ground - bh), Vector2(x + bw * 0.5, ground - bh - top * 0.08), ink, 2.0)
			if layer == 1:
				for i in int(bw * bh / 210.0):
					if rng.randf() < 0.42:
						ci.draw_rect(Rect2(x + 3.0 + rng.randi_range(0, maxi(1, int(bw / 6.0) - 1)) * 6.0, ground - bh + 5.0 + rng.randi_range(0, maxi(1, int(bh / 8.0))) * 8.0, 2.0, 3.0), Color(light, rng.randf_range(0.25, 0.75)))
			x += bw + rng.randf_range(0.0, 3.0)
		if layer == 0:
			var marks: Array = MARKS.get(city, [])
			for i in marks.size():
				# O centro é o vão entre os dois atletas: é ali que o marco aparece.
				var at := 0.5 if marks.size() == 1 else 0.5 + (i - (marks.size() - 1) * 0.5) * 0.24
				_mark(ci, String(marks[i]), Vector2(box.position.x + box.size.x * at, ground), top * 0.86, haze.darkened(0.72))


static func _shape(ci: CanvasItem, at: Vector2, h: float, points: Array, ink: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(at + Vector2(p.x, -p.y) * h)
	ci.draw_colored_polygon(out, ink)


static func _mark(ci: CanvasItem, kind: String, at: Vector2, h: float, ink: Color) -> void:
	match kind:
		"agulha":
			_shape(ci, at, h, [Vector2(-0.05, 0), Vector2(-0.014, 0.72), Vector2(0.014, 0.72), Vector2(0.05, 0)], ink)
			_shape(ci, at, h, [Vector2(-0.04, 0.70), Vector2(-0.075, 0.76), Vector2(-0.05, 0.80), Vector2(0.05, 0.80), Vector2(0.075, 0.76), Vector2(0.04, 0.70)], ink)
			_shape(ci, at, h, [Vector2(-0.008, 0.80), Vector2(0.0, 1.0), Vector2(0.008, 0.80)], ink)
		"piramide":
			_shape(ci, at, h, [Vector2(-0.34, 0), Vector2(0, 0.66), Vector2(0.34, 0)], ink)
		"roda":
			var c := at + Vector2(0, -h * 0.60)
			ci.draw_arc(c, h * 0.21, 0, TAU, 48, ink, 4.0, true)
			for i in 8:
				ci.draw_line(c, c + Vector2.from_angle(TAU * i / 8.0) * h * 0.21, ink, 1.6, true)
			_shape(ci, at, h, [Vector2(-0.12, 0), Vector2(-0.005, 0.60), Vector2(0.005, 0.60), Vector2(0.12, 0)], ink)
		"morro":
			_shape(ci, at, h, [Vector2(-0.55, 0), Vector2(-0.30, 0.42), Vector2(-0.10, 0.70), Vector2(0.0, 0.76), Vector2(0.10, 0.69), Vector2(0.28, 0.40), Vector2(0.55, 0)], ink)
			_shape(ci, at, h, [Vector2(-0.012, 0.74), Vector2(-0.012, 0.90), Vector2(0.012, 0.90), Vector2(0.012, 0.74)], ink)
			_shape(ci, at, h, [Vector2(-0.075, 0.862), Vector2(-0.075, 0.882), Vector2(0.075, 0.882), Vector2(0.075, 0.862)], ink)
			ci.draw_circle(at + Vector2(0, -h * 0.915), h * 0.014, ink)
		"bondinho":
			_shape(ci, at, h, [Vector2(-0.22, 0), Vector2(-0.17, 0.32), Vector2(-0.07, 0.56), Vector2(0.03, 0.58), Vector2(0.13, 0.38), Vector2(0.20, 0)], ink)
		"ferro":
			_shape(ci, at, h, [Vector2(-0.20, 0), Vector2(-0.10, 0.30), Vector2(-0.045, 0.60), Vector2(-0.008, 0.94), Vector2(0, 1.0), Vector2(0.008, 0.94), Vector2(0.045, 0.60), Vector2(0.10, 0.30), Vector2(0.20, 0), Vector2(0.10, 0), Vector2(0.05, 0.14), Vector2(-0.05, 0.14), Vector2(-0.10, 0)], ink)
			_shape(ci, at, h, [Vector2(-0.12, 0.29), Vector2(-0.12, 0.32), Vector2(0.12, 0.32), Vector2(0.12, 0.29)], ink)
		"relogio":
			_shape(ci, at, h, [Vector2(-0.06, 0), Vector2(-0.06, 0.66), Vector2(-0.075, 0.67), Vector2(-0.075, 0.80), Vector2(-0.05, 0.82), Vector2(0, 0.98), Vector2(0.05, 0.82), Vector2(0.075, 0.80), Vector2(0.075, 0.67), Vector2(0.06, 0.66), Vector2(0.06, 0)], ink)
			ci.draw_circle(at + Vector2(0, -h * 0.735), h * 0.045, ink.lightened(0.45))
		"pinaculo":
			_shape(ci, at, h, [Vector2(-0.12, 0), Vector2(-0.12, 0.44), Vector2(-0.085, 0.44), Vector2(-0.085, 0.64), Vector2(-0.045, 0.64), Vector2(-0.045, 0.78), Vector2(-0.01, 0.82), Vector2(0, 1.0), Vector2(0.01, 0.82), Vector2(0.045, 0.78), Vector2(0.045, 0.64), Vector2(0.085, 0.64), Vector2(0.085, 0.44), Vector2(0.12, 0.44), Vector2(0.12, 0)], ink)
		"antena":
			_shape(ci, at, h, [Vector2(-0.10, 0), Vector2(-0.075, 0.68), Vector2(0.075, 0.68), Vector2(0.10, 0)], ink)
			for dx in [-0.03, 0.03]:
				ci.draw_line(at + Vector2(dx, -0.66) * h, at + Vector2(dx, -0.92) * h, ink, 3.0)
		"ponte":
			for dx in [-0.26, 0.26]:
				_shape(ci, at + Vector2(dx * h, 0), h, [Vector2(-0.022, 0), Vector2(-0.022, 0.74), Vector2(0.022, 0.74), Vector2(0.022, 0)], ink)
			ci.draw_rect(Rect2(at + Vector2(-0.8, -0.30) * h, Vector2(1.6, 0.035) * h), ink)
			for side in [[-0.8, -0.26], [-0.26, 0.26], [0.26, 0.8]]:
				var cable := PackedVector2Array()
				for i in 13:
					var t := i / 12.0
					var dip := 4.0 * t * (1.0 - t) if side[0] == -0.26 else (1.0 - t if side[0] < -0.5 else t)
					cable.append(at + Vector2(lerpf(side[0], side[1], t), -(0.73 - 0.38 * dip)) * h)
				ci.draw_polyline(cable, ink, 3.0, true)
		"vela":
			_shape(ci, at, h, [Vector2(-0.07, 0), Vector2(-0.07, 0.86), Vector2(0.02, 0.76), Vector2(0.10, 0.52), Vector2(0.14, 0.24), Vector2(0.14, 0)], ink)
			ci.draw_line(at + Vector2(-0.066, -0.84) * h, at + Vector2(-0.066, -0.96) * h, ink, 3.0)
		"cupula":
			var dome := [Vector2(-0.22, 0), Vector2(-0.22, 0.34)]
			for i in 13:
				var a := PI - PI * i / 12.0
				dome.append(Vector2(cos(a) * 0.17, 0.36 + sin(a) * 0.21))
			dome.append_array([Vector2(0.22, 0.34), Vector2(0.22, 0)])
			_shape(ci, at, h, dome, ink)
			ci.draw_line(at + Vector2(0, -0.56) * h, at + Vector2(0, -0.66) * h, ink, 3.0)
			for dx in [-0.30, 0.30]:
				_shape(ci, at + Vector2(dx * h, 0), h, [Vector2(-0.018, 0), Vector2(-0.018, 0.62), Vector2(0, 0.74), Vector2(0.018, 0.62), Vector2(0.018, 0)], ink)
		"abridor":
			_shape(ci, at, h, [Vector2(-0.13, 0), Vector2(-0.11, 0.50), Vector2(-0.075, 0.94), Vector2(-0.045, 0.94), Vector2(-0.035, 0.76), Vector2(0.035, 0.76), Vector2(0.045, 0.94), Vector2(0.075, 0.94), Vector2(0.11, 0.50), Vector2(0.13, 0)], ink)
		"concha":
			for it: Array in [[-0.24, 0.40], [-0.08, 0.54], [0.10, 0.44]]:
				_shape(ci, at + Vector2(float(it[0]) * h, 0), h, [Vector2(-0.14, 0), Vector2(-0.10, float(it[1]) * 0.55), Vector2(0.03, float(it[1])), Vector2(0.10, float(it[1]) * 0.62), Vector2(0.15, 0)], ink)
		"perola":
			_shape(ci, at, h, [Vector2(-0.05, 0), Vector2(-0.012, 0.80), Vector2(0, 1.0), Vector2(0.012, 0.80), Vector2(0.05, 0)], ink)
			ci.draw_circle(at + Vector2(0, -0.40) * h, h * 0.075, ink)
			ci.draw_circle(at + Vector2(0, -0.68) * h, h * 0.050, ink)
		"deque":
			for dx in [-0.17, 0.0, 0.17]:
				_shape(ci, at + Vector2(dx * h, 0), h, [Vector2(-0.055, 0), Vector2(-0.040, 0.66), Vector2(0.040, 0.66), Vector2(0.055, 0)], ink)
			_shape(ci, at, h, [Vector2(-0.25, 0.66), Vector2(-0.23, 0.71), Vector2(0.27, 0.71), Vector2(0.31, 0.685), Vector2(0.26, 0.66)], ink)
		"serra":
			_shape(ci, at, h, [Vector2(-0.95, 0), Vector2(-0.72, 0.40), Vector2(-0.55, 0.34), Vector2(-0.30, 0.68), Vector2(-0.12, 0.50), Vector2(0.10, 0.78), Vector2(0.34, 0.46), Vector2(0.55, 0.60), Vector2(0.95, 0)], ink)
		"palmeira":
			var trunk := PackedVector2Array()
			for i in 7:
				var t := i / 6.0
				trunk.append(at + Vector2(0.05 * sin(t * 1.6), -0.72 * t) * h)
			ci.draw_polyline(trunk, ink, 5.0, true)
			for a in [-2.9, -2.35, -1.9, -1.2, -0.75, -0.2]:
				var root := trunk[6]
				var tip := root + Vector2(cos(a) * 0.20, sin(a) * 0.10 + 0.05) * h
				var knee := root.lerp(tip, 0.5) + Vector2(0, -0.06) * h
				ci.draw_colored_polygon(PackedVector2Array([root, knee, tip, root.lerp(tip, 0.5) + Vector2(0, -0.02) * h]), ink)
