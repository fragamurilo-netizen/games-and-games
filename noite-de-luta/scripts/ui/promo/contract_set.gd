extends "res://scripts/ui/fightweek/week_stage.gd"
## O estúdio do Contender Series para o anúncio dos contratos: a jaula pequena, de 25 pés, com a grade preta e a lona clara, o
## painel da série no fundo, a mesa do presidente encostada na grade e poucas fileiras de convidados no escuro. A lona fica em
## y = 0, para os corpos pisarem onde a cena manda.

## Do centro ao poste, em metros: 25 pés de lado a lado.
const R := 4.12

var hall: RefCounted


func build(place: Place, _kind: String, d: Dictionary) -> void:
	hall = Jaula.new()
	hall.build(place, d)
	crowd = hall.crowd
	spots = {"fila": Vector2(-0.25, -1.60), "dirigente": Vector2(0.55, 2.20), "reporter": Vector2(1.62, 2.05), "saida": Vector2(-3.05, 0.9), "foto": Vector2(0.0, -0.55)}


class Jaula extends "res://scripts/ui/gym3d/place_hall.gd":
	const BACK := -8.6
	var gold := Color("#C9A227")
	var logo: Texture2D

	func build(place: Place, data: Dictionary) -> void:
		s = place
		tier = 2
		var ident: Dictionary = data.get("ident", {})
		logo = data.get("logo")
		c1 = Color("#141416")
		c2 = gold
		var night := int(data.get("night", 0))
		var season := int(data.get("season", 10))
		info = {"name": ContenderSeries.nome(), "short": "", "seed": int(data.get("seed", 1)), "fill": 0.9,
			"small": (I18n.t("Temporada %d · Noite %d") % [season, night]) if night > 0 else I18n.t("Temporada %d") % season}
		rng.seed = hash([data.get("seed", 1), "estudio", String(ident.get("name", ""))])
		# O tablado desce para a lona ficar na altura do piso da cena.
		s.position.y = -DECK * Place.M
		s.size = Vector3(21.0, 7.4, 24.0)
		s.tone = Color(0.94, 0.96, 1.0)
		s.ambience = Color(0.085, 0.085, 0.10)
		s.lamp(Vector3(0, 6.0, 0.4), Color(1.0, 0.97, 0.92), 1.50, 6.2)
		s.lamp(Vector3(-2.6, 5.4, -1.6), Color(1.0, 0.95, 0.86), 0.55, 4.8)
		s.lamp(Vector3(2.6, 5.4, -1.6), Color(0.90, 0.95, 1.0), 0.55, 4.8)
		var hx := s.size.x * 0.5
		s.plane(Vector3(-hx, 0, BACK), Vector3(hx * 2.0, 0, 0), Vector3(0, 0, 20.0), Color("#131418"), Place.CONCRETE, Color("#0C0D10"), 1.2)
		s.plane(Vector3(-hx, 0, BACK), Vector3(0, s.size.y, 0), Vector3(hx * 2.0, 0, 0), Color("#08090B"), Place.CLOTH)
		# O pano preto fecha os outros três lados: a câmera de dentro da jaula nunca vê o fundo vazio.
		s.plane(Vector3(hx, 0, 11.4), Vector3(0, s.size.y, 0), Vector3(-hx * 2.0, 0, 0), Color("#07080A"), Place.CLOTH)
		s.plane(Vector3(-hx, 0, 11.4), Vector3(0, s.size.y, 0), Vector3(0, 0, BACK - 11.4), Color("#07080A"), Place.CLOTH)
		s.plane(Vector3(hx, 0, BACK), Vector3(0, s.size.y, 0), Vector3(0, 0, 11.4 - BACK), Color("#07080A"), Place.CLOTH)
		cage_at = Vector2.ZERO
		cage_r = R
		_octagon(Vector2.ZERO, R, 6)
		_mark()
		_wall()
		_boss_table()
		_rig()
		place.flush()
		crowd = Crowd.new()
		crowd.rng.seed = hash([data.get("seed", 1), "torcida"])
		place.add_child(crowd)
		_people()
		crowd.flush()

	## A marca da série no meio da lona.
	func _mark() -> void:
		if logo == null:
			return
		var spot := s.picture(Vector3(0, DECK + 0.016, 0.0), Vector2(1.55, 1.55), logo, 0.0, Color(0.95, 0.95, 0.95), true)
		spot.rotation = Vector3(-PI * 0.5, 0.0, 0.0)

	func _wall() -> void:
		var span := Vector2(9.0, 3.0)
		var at := Vector3(0, 3.45, BACK + 0.40)
		s.box(at + Vector3(0, 0, -0.07), Vector3(span.x + 0.18, span.y + 0.18, 0.08), Color("#0A0B0D"), Place.METAL)
		_screen(at, span)
		for k: float in [-1.0, 1.0]:
			s.box(Vector3(k * (span.x * 0.5 + 1.15), 2.7, BACK + 0.55), Vector3(1.4, 5.0, 0.10), Color("#0D0E11"), Place.PAINT)
			s.box(Vector3(k * (span.x * 0.5 + 0.34), 2.7, BACK + 0.62), Vector3(0.05, 5.0, 0.05), gold, Place.GLOW)
			if logo != null:
				s.picture(Vector3(k * (span.x * 0.5 + 1.15), 3.6, BACK + 0.63), Vector2(1.05, 1.05), logo, 0.0, Color(0.9, 0.9, 0.9), true)

	## A mesa encostada na grade, de onde o presidente e os casamenteiros viram a noite. Está vazia: ele entrou na jaula.
	func _boss_table() -> void:
		var z := -R * cos(PI / 8.0) - APRON - 0.75
		s.box(Vector3(0.0, 0.76, z), Vector3(3.2, 0.05, 0.72), Color("#101114"), Place.CLOTH)
		s.box(Vector3(0.0, 0.38, z + 0.36), Vector3(3.2, 0.74, 0.04), Color("#0C0D10"), Place.CLOTH)
		s.box(Vector3(0.0, 0.66, z + 0.385), Vector3(3.2, 0.03, 0.012), gold, Place.GLOW)
		for i in 3:
			var x := (i - 1) * 1.0
			s.box(Vector3(x, 0.80, z - 0.62), Vector3(0.46, 0.62, 0.06), Color("#17181C"), Place.LEATHER)
			s.box(Vector3(x + 0.05, 0.90, z + 0.08), Vector3(0.36, 0.22, 0.02), Color("#1B1D22"), Place.METAL)
			s.tube(Vector3(x - 0.30, 0.79, z + 0.06), Vector3(x - 0.30, 0.95, z + 0.06), 0.028, Color("#7E9BB0"), Place.VINYL)

	## A treliça quadrada por cima da jaula, com os refletores.
	func _rig() -> void:
		var y := 5.7
		var half := 3.8
		for z: float in [-half, half]:
			for dy: float in [0.0, 0.32]:
				s.tube(Vector3(-half, y + dy, z), Vector3(half, y + dy, z), 0.025, Color("#3A3D44"))
		for x: float in [-half, half]:
			for dy: float in [0.0, 0.32]:
				s.tube(Vector3(x, y + dy, -half), Vector3(x, y + dy, half), 0.025, Color("#3A3D44"))
		for i in 7:
			var x := lerpf(-half + 0.4, half - 0.4, i / 6.0)
			var from := Vector3(x, y - 0.14, -half)
			var aim := (Vector3(x * 0.3, 0, 0.4) - from).normalized()
			s.tube(from, from + aim * 0.32, 0.11, Color("#111216"))
			s.halo(from + aim * 0.36, Vector2(0.7, 0.7), Color(1.0, 0.97, 0.90, 0.9))
			if i % 2 == 0:
				s.shaft(from, Vector3(x * 0.35, 0, -0.6), Color(1.0, 0.97, 0.90), 0.30, 1.1, 0.16)

	## Plateia de estúdio: convidados e família, em degraus dos dois lados e atrás da mesa.
	func _people() -> void:
		for side: float in [-1.0, 1.0]:
			for r in 4:
				for i in 9:
					if crowd.rng.randf() > 0.90:
						continue
					crowd.put(Vector3(side * (6.3 + r * 0.74), 0.30 * (r + 1) - 0.02, -4.6 + i * 0.98 + (0.3 if r % 2 == 1 else 0.0)), 0.0 if side < 0.0 else PI, 1, lerpf(0.85, 0.5, r / 4.0))
		for r in 2:
			for i in 9:
				if crowd.rng.randf() < 0.9:
					crowd.put(Vector3((i - 4) * 0.72 + (0.3 if r == 1 else 0.0), 0.16 + 0.30 * r, -6.55 - 0.72 * r), PI * 0.5, 1, 0.55 - 0.12 * r)
		crowd.light(Color(0.34, 0.34, 0.37), gold.lerp(Color("#9FB8E8"), 0.55) * 0.55)
