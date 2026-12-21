extends RefCounted
## Serra Azul. O perfil do bairro é compartilhado pelas fachadas e pelos interiores.
## Medidas em metros. As peças do telhado acompanham a inclinação do WorldCell.
## Só se escreve nos vetores da célula ou na planta recebida pela thread.

static var _profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cidades/serra_azul.json"))["bairros"]


static func trim_palette(district: String, key: int) -> Dictionary:
	var row: Dictionary = _profiles.get(district, {})
	return {} if row.is_empty() else {"modelo": "alpino", "cor": row.estrutura, "filete": row.detalhes[key % row.detalhes.size()]}


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var profile: Dictionary = _profiles.get(district.get("nome", ""), {})
	if profile.is_empty():
		return
	var w := float(b.w)
	var d := float(b.d)
	var frame := Color(profile.estrutura)
	var paint := Color(profile.detalhes[key % profile.detalhes.size()])
	var side := 1.0 if key & 8 else -1.0
	var front := xf.translated_local(Vector3(0, 0, d * 0.5))
	match int(b.kind):
		WorldCell.K_CHALE, WorldCell.K_ENXAIMEL:
			# Em chalé, height já inclui a cumeeira. As águas têm 70 cm de beiral.
			var slope := 0.55 * d / (d * 0.5 + 0.7)
			if key % 100 < int(profile.get("lucarnas", 55)) and d >= 6.0:
				var z := (d * 0.5 + 0.7) * 0.69
				var x := 0.0 if key % 5 < 3 else side * w * 0.18
				_dormer(g, xf.translated_local(Vector3(x, height - z * slope, z)), slope, frame, paint)
			else:
				var z := d * 0.13
				var foot := Vector3(w * 0.27 * side, height - (z + 0.36) * slope, z)
				_chimney(g, xf.translated_local(foot), 0.82, 1.54 + 0.14 * (key % 4), frame, paint)
		WorldCell.K_MANSAO:
			# A ala de vidro da casa moderna ocupa 62% da frente, com anexo à direita.
			var wall := xf.translated_local(Vector3(-0.31 * w - 0.15, 0, d * 0.22))
			_chimney(g, wall, 1.44, height + 1.78, frame, paint)
		WorldCell.K_BARRACO:
			_splash_guard(g, front, w, key, frame, paint)
		WorldCell.K_SOBRADO:
			# A platibanda do sobrado é mais alta que a das lojas.
			_cornice(g, front, w, height + 1.2, frame, paint)
		WorldCell.K_CASA:
			_porch(g, front, w, profile.get("alpendre", "madeira"), key, frame, paint)
		WorldCell.K_COMERCIO:
			_cornice(g, front, w, height + 0.9, frame, paint)
		WorldCell.K_GALPAO:
			var ridge := height + minf(w, d) * 0.08
			var top := xf.translated_local(Vector3(0, ridge - 0.35, 0))
			_roof_monitor(g, top, d * 0.66, frame, paint)
		WorldCell.K_IGREJA:
			var tower := minf(w * 0.32, 4.5)
			var bell := front.translated_local(Vector3(0, height - 0.22, tower * 0.5 - 0.2))
			g.box(bell, Vector3(tower + 0.18, 0.24, tower + 0.18), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, 0, false)
			g.box(bell.translated_local(Vector3(0, -0.27, 0)), Vector3(tower + 0.09, 0.12, tower + 0.09), paint, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0)
		WorldCell.K_POSTO:
			# Testeira da cobertura de bombas, sem avançar no pátio.
			var edge := xf.translated_local(Vector3(0, 5.8, 3.0 + d * 0.3))
			_panel(g, edge, 0, 0, 0.03, w * 0.75, 0.65, paint)
			_panel(g, edge, 0, -0.18, 0.05, w * 0.75, 0.09, frame)
		WorldCell.K_CAMPUS:
			_panel(g, front, 0, height - 0.19, 0.04, w, 0.22, paint)


## Peça fina sobre uma face já fechada. A largura usada pelo shader é curta
## para não gerar janelas dentro de uma veneziana ou de um barrado.
static func _panel(g: GeoBuf, xf: Transform3D, x: float, y: float, z: float, w: float, h: float, color: Color, style := WorldCell.S_PLAIN) -> void:
	var l := x - 0.5 * w
	var r := x + 0.5 * w
	var low := y - 0.5 * h
	var high := y + 0.5 * h
	color.a = 0.01
	g.quad(xf * Vector3(l, low, z), xf * Vector3(r, low, z), xf * Vector3(r, high, z), xf * Vector3(l, high, z),
		xf.basis.z, color, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), Vector2(style, 30.0))


static func _triangle(g: GeoBuf, xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	var n := xf.basis * normal
	var uv2 := Vector2(WorldCell.S_PLAIN, 30.0)
	var i := g.vert(xf * a, n, color, Vector2.ZERO, uv2)
	g.vert(xf * b, n, color, Vector2.RIGHT, uv2)
	g.vert(xf * c, n, color, Vector2.UP, uv2)
	if (b - a).cross(c - a).dot(normal) > 0.0:
		g.tri(i, i + 2, i + 1)
	else:
		g.tri(i, i + 1, i + 2)


## Lucarna de duas águas, encaixada no telhado. As duas laterais terminam
## exatamente na telha principal, inclusive quando muda a profundidade do chalé.
static func _dormer(g: GeoBuf, xf: Transform3D, slope: float, frame: Color, paint: Color) -> void:
	const HALF := 1.18
	const H := 1.26
	const RISE := 0.60
	var peak := Vector3(0, H + RISE, 0)
	var end := Vector3(0, peak.y, -peak.y / slope)
	var plaster := Color("#eadfc7")
	_panel(g, xf, 0, H * 0.5, 0, HALF * 2, H, plaster)
	_triangle(g, xf, Vector3(-HALF, H, 0), Vector3(HALF, H, 0), peak, Vector3.BACK, plaster)
	for side: float in [-1.0, 1.0]:
		var edge := Vector3(side * HALF, H, 0)
		var rear := Vector3(side * HALF, H, -H / slope)
		_triangle(g, xf, Vector3(side * HALF, 0, 0), edge, rear, Vector3.RIGHT * side, frame)
		var normal := Vector3(RISE * side, HALF, 0).normalized()
		g.quad(xf * edge, xf * rear, xf * end, xf * peak, xf.basis * normal, frame,
			Vector2.ZERO, Vector2(-rear.z, 0), Vector2(-end.z, 1.32), Vector2(0, 1.32), Vector2(WorldCell.S_TELHA, 30.0))
		_panel(g, xf, side * 0.83, 0.64, 0.025, 0.43, 0.96, paint, WorldCell.S_WOOD)
		var rake := xf * Transform3D(Basis(Vector3.BACK, -side * atan2(RISE, HALF)), (edge + peak) * 0.5)
		_panel(g, rake, 0, 0, 0.034, 1.34, 0.12, frame)
	_panel(g, xf, 0, 0.64, 0.018, 1.12, 0.95, Color("#354754"))
	_panel(g, xf, 0, 0.64, 0.04, 0.066, 0.96, plaster)
	_panel(g, xf, 0, 0.72, 0.044, 1.12, 0.072, plaster)
	_panel(g, xf, 0, 0.13, 0.05, 2.18, 0.10, frame)


static func _chimney(g: GeoBuf, xf: Transform3D, w: float, h: float, frame: Color, paint: Color) -> void:
	g.box(xf.translated_local(Vector3(0, h * 0.5, 0)), Vector3(w, h, 0.68), paint.lightened(0.18), WorldCell.S_STONE, WorldCell.S_PLAIN, 30.0, xf.origin.y)
	g.box(xf.translated_local(Vector3(0, h + 0.16, 0)), Vector3(w - 0.18, 0.32, 0.5), frame.darkened(0.4), WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0)
	g.box(xf.translated_local(Vector3(0, h + 0.38, 0)), Vector3(w + 0.19, 0.12, 0.92), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, 0, false)


## Nas vielas mais densas o detalhe fica rente à parede térrea. A casa pode
## ter um segundo pavimento deslocado e caixa, antena ou varal sobre a laje.
static func _splash_guard(g: GeoBuf, xf: Transform3D, w: float, key: int, frame: Color, paint: Color) -> void:
	var panel := (w - 1.86) * 0.5
	var h := 0.34 + 0.08 * float(key % 4)
	for side: float in [-1.0, 1.0]:
		var x := side * (w * 0.5 - panel * 0.5)
		_panel(g, xf, x, h * 0.5, 0.024, panel, h, paint)
		if (key >> 4) % 5 == 0:
			_panel(g, xf, x, h + 0.045, 0.027, panel, 0.09, frame.lightened(0.25))
	# Há células com mais de 480 dessas casas. A maioria recebe apenas os
	# dois panos laterais, deixando espaço para as outras fachadas da célula.
	if (key >> 8) % 8 == 0:
		var x := (w * 0.5 - 0.13) * (1.0 if key % 2 == 0 else -1.0)
		g.box(xf.translated_local(Vector3(x, 1.46, 0.071)), Vector3(0.12, 2.70, 0.14), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0)


static func _porch(g: GeoBuf, xf: Transform3D, w: float, style: String, key: int, frame: Color, paint: Color) -> void:
	var timber := style == "madeira"
	var span := minf(w * 0.68, (2.3 if timber else 3.2) + (key % 5) * 0.22)
	var reach := 0.56 if timber else 1.04
	var low := 2.58
	var high := 2.89
	var n := Vector3(0, reach, high - low).normalized()
	var half := span * 0.5
	var roof := WorldCell.S_ZINCO if timber else WorldCell.S_TELHA
	g.quad(xf * Vector3(-half, high, 0), xf * Vector3(half, high, 0), xf * Vector3(half, low, reach), xf * Vector3(-half, low, reach),
		xf.basis * n, paint, Vector2.ZERO, Vector2(span, 0), Vector2(span, reach), Vector2(0, reach), Vector2(roof, 30.0))
	g.quad(xf * Vector3(-half, low, 0), xf * Vector3(half, low, 0), xf * Vector3(half, low, reach), xf * Vector3(-half, low, reach),
		-xf.basis.y, frame, Vector2.ZERO, Vector2(span, 0), Vector2(span, reach), Vector2(0, reach), Vector2(WorldCell.S_PLAIN, 30.0))
	_panel(g, xf, 0, low - 0.07, reach, span, 0.14, frame)
	for side: float in [-1.0, 1.0]:
		_triangle(g, xf, Vector3(half * side, low, 0), Vector3(half * side, high, 0), Vector3(half * side, low, reach), Vector3.RIGHT * side, frame)
		if style == "pedra":
			var jamb := xf.translated_local(Vector3(side * 1.02, low * 0.5, 0.068))
			g.box(jamb, Vector3(0.29, low, 0.18), paint.lightened(0.2), WorldCell.S_STONE, WorldCell.S_PLAIN, 30.0, xf.origin.y)
		else:
			var tip := reach * 0.86
			var rise := 0.49
			var mid := Vector3(side * (half - 0.18), low - rise * 0.5, tip * 0.5)
			var brace := xf * Transform3D(Basis(Vector3.RIGHT, atan2(tip, rise)), mid)
			g.box(brace, Vector3(0.10, Vector2(tip, rise).length() + 0.04, 0.11), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0)
	if timber:
		_panel(g, xf, 0, low - 0.18, reach - 0.01, span, 0.078, paint.lightened(0.45))


static func _cornice(g: GeoBuf, xf: Transform3D, w: float, h: float, frame: Color, paint: Color) -> void:
	g.box(xf.translated_local(Vector3(0, h, 0.045)), Vector3(w + 0.18, 0.14, 0.32), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, 0, false)
	_panel(g, xf, 0, h - 0.36, 0.043, w - 0.22, 0.47, paint)
	_panel(g, xf, 0, h - 0.64, 0.046, w - 0.22, 0.068, frame)
	for side: float in [-1.0, 1.0]:
		var crest := xf * Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(side * (w * 0.5 - 0.49), h - 0.36, 0))
		_panel(g, crest, 0, 0, 0.058, 0.22, 0.22, frame.lightened(0.48))


## Lanternim longitudinal de ventilação na cumeeira da fábrica.
static func _roof_monitor(g: GeoBuf, xf: Transform3D, span: float, frame: Color, paint: Color) -> void:
	g.box(xf.translated_local(Vector3(0, 0.75, 0)), Vector3(2.8, 1.50, span), frame, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0)
	g.box(xf.translated_local(Vector3(0, 1.59, 0)), Vector3(3.5, 0.18, span + 0.68), paint, WorldCell.S_PLAIN, WorldCell.S_ZINCO, 30.0, 0, false)
	for side: float in [-1.0, 1.0]:
		var flank := xf * Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3.ZERO)
		_panel(g, flank, 0, 0.92, 1.427, span - 0.36, 0.66, Color("#8d9faa"))
		_panel(g, flank, 0, 0.93, 1.447, span - 0.36, 0.08, frame)


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var profile: Dictionary = _profiles.get(spec.get("bairro", ""), {})
	if profile.is_empty():
		return
	var seed_ := int(spec.get("semente", 0))
	var usage := String(spec.get("uso", ""))
	for room: Dictionary in plan.comodos.values():
		if room.get("externo", false):
			continue
		var unit: String = room.get("unidade", "")
		var family: Dictionary = plan.familias.get(unit, {})
		var work: Array = family.get("reformas", [])
		if "em_obra" in work:
			continue
		# O piso de madeira acompanha a unidade. Cor e barrado variam de casa
		# para casa, sem consumir o sorteio do gerador ou mudar a planta.
		var key := (hash(unit) ^ hash(seed_)) & 0x7fffffff
		if room.tipo == "nave" and usage == "igreja":
			room["barrado"] = {"sup": "lambri", "altura": 1.24}
			room["piso"] = "granilite" if key % 2 else "ladrilho_xadrez"
		elif room.tipo == "escritorio_loja" and usage == "galpao":
			room["barrado"] = {"sup": "tinta_azul_marinho", "altura": 1.1}
		elif room.tipo == "loja" and usage == "loja":
			var panel: String = profile.get("meia_parede", profile.azulejos[key % profile.azulejos.size()])
			room["barrado"] = {"sup": panel, "altura": 0.96}
		elif unit != "comum" and plan.tipo in ["residencia", "apartamentos"]:
			match String(room.tipo):
				"sala", "sala_jantar", "hall", "corredor", "quarto", "quarto_casal", "quarto_idoso", "quarto_crianca":
					if "piso_novo_sala" not in work or room.tipo != "sala":
						room["piso"] = profile.pisos[key % profile.pisos.size()]
					if "pintura_nova" not in work and room.tipo in ["sala", "sala_jantar", "hall"]:
						room["parede"] = profile.paredes[key % profile.paredes.size()]
						if profile.has("meia_parede") and key % 4 != 0:
							room["barrado"] = {"sup": profile.meia_parede, "altura": 1.08}
				"cozinha", "lavanderia":
					room["barrado"] = {"sup": profile.azulejos[(key >> 4) % profile.azulejos.size()], "altura": 1.50}
