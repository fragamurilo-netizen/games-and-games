extends RefCounted
## Detalhes de Porto Aurora. As peças são solidárias à fachada e somem junto
## dela na troca para o interior. A rua e os vãos de acesso continuam livres.

static var neighborhoods: Dictionary = JSON.parse_string(
	FileAccess.get_file_as_string("res://data/world/cidades/porto_aurora.json")
)["bairros"]

const PLAIN := Vector2(WorldCell.S_PLAIN, 30.0)


static func trim_palette(district: String, _key: int) -> Dictionary:
	var row: Dictionary = neighborhoods.get(district, {})
	return {} if row.is_empty() else {"modelo": "ladrilho", "cor": row.esmalte, "filete": row.moldura}


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var profile: Dictionary = neighborhoods.get(district.get("nome", ""), {})
	var w := float(b.w)
	var d := float(b.d)
	if profile.is_empty() or minf(w, d) < 2.6 or height < 2.65:
		return
	var motif: String = profile.detalhe
	var glaze := Color(profile.esmalte)
	var stone := Color(profile.moldura)
	var side := 1.0 if key & 1 else -1.0
	var variant := (key >> 5) % 5
	var accent := glaze.lerp(stone, variant * 0.095)
	var front := xf.translated_local(Vector3(0.0, 0.0, d * 0.5))
	match int(b.kind):
		WorldCell.K_SOBRADO, WorldCell.K_COMERCIO:
			var shop := int(b.kind) == WorldCell.K_COMERCIO
			if motif in ["arco", "frontao"] and variant != 0:
				# Sobre a platibanda, sem tampar a faixa de azulejo ou o letreiro.
				var cap := height + (0.90 if shop else 1.20)
				_pediment(g, front.translated_local(Vector3(0, cap, 0)), w, accent, stone, motif == "arco")
			elif shop:
				_pipe(g, front, w, height + 0.50, side, stone)
			else:
				_corners(g, front, w, height, accent, stone)
		WorldCell.K_CASA:
			if motif == "soco" or variant == 4:
				_plinth(g, front, w, d, accent, stone)
			elif variant == 3:
				_pipe(g, front, w, height - 0.06, side, stone)
			else:
				_corners(g, front, w, height - 0.08, accent, stone)
		WorldCell.K_BARRACO:
			# Os puxadinhos têm recuos próprios. Os ramais se fixam no térreo.
			if variant == 0:
				_plinth(g, front, w, d, glaze.lightened(0.21), stone)
			elif variant % 2 == 1:
				_meter(g, front, w, side, accent, stone)
			else:
				_pipe(g, front, w, 2.79, side, stone)
		WorldCell.K_PALAFITA:
			if (int(b.flags) & WorldCell.FL_STILTS) and float(b.get("base", -9999.0)) > -9000.0:
				_braces(g, xf, w, d, side, stone)
			else:
				_corners(g, front, w, 2.7, accent, stone)
		WorldCell.K_PREDIO:
			# A cantoneira acompanha a altura da empena, não a da casa de máquinas.
			_corners(g, front, w, height + 0.88, stone if variant == 1 else accent, stone)
		WorldCell.K_MANSAO:
			# O corpo da frente usa só 62% da largura do lote.
			_corners(g, front, w * 0.62, height + 0.87, accent, stone)
		WorldCell.K_BLOCO:
			_stair_mural(g, xf, w, height, accent, stone)
		WorldCell.K_GALPAO, WorldCell.K_USINA, WorldCell.K_HANGAR:
			_loading_bay(g, front, w, height, accent, stone)


static func _face(g: GeoBuf, f: Transform3D, p: Vector3, w: float, h: float, color: Color) -> void:
	# Faixa aplicada no plano da face, sem gerar cinco lados escondidos.
	var a := f * (p - Vector3(w, h, 0) * 0.5)
	var u := f.basis.x * w
	var v := f.basis.y * h
	g.quad(a, a + u, a + u + v, a + v, f.basis.z, color, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), PLAIN)


static func _piece(g: GeoBuf, f: Transform3D, p: Vector3, size: Vector3, color: Color) -> void:
	g.box(f.translated_local(p), size, color, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30.0, f.origin.y)


static func _pediment(g: GeoBuf, f: Transform3D, width: float, color: Color, rim: Color, curved: bool) -> void:
	# Frontão raso de alvenaria com duas faces e capeamento sobre o coroamento.
	var radius := minf(width * 0.34, 2.65)
	var rise := minf(radius * 0.46, 0.96)
	var segments := 5 if curved else 2
	var origin := f.translated_local(Vector3(0.0, -0.02, 0.04))
	for side: float in [1.0, -1.0]:
		var z := 0.0 if side > 0.0 else -0.21
		var normal := origin.basis.z * side
		var base := g.vert(origin * Vector3(0, 0, z), normal, color, Vector2.ZERO, PLAIN)
		var previous := Vector3.ZERO
		var previous_ix := -1
		for i in segments + 1:
			var angle := PI * float(i) / segments
			var v := Vector3(-radius * cos(angle), rise * sin(angle), z)
			var point := origin * v
			var ix := g.vert(point, normal, color, Vector2(v.x, v.y), PLAIN)
			if i > 0:
				if side > 0.0:
					g.tri(base, previous_ix, ix)
					var back := origin.basis.z * -0.21
					var up := (point - previous).cross(back).normalized()
					g.quad(previous, point, point + back, previous + back, up, rim,
						Vector2.ZERO, Vector2(1, 0), Vector2(1, 0.21), Vector2(0, 0.21), PLAIN)
				else:
					g.tri(base, ix, previous_ix)
			previous = point
			previous_ix = ix
	# Chave central de cantaria e duas faixas de remate abaixo do frontão.
	_face(g, origin, Vector3(0, rise * 0.58, 0.015), 0.20, rise * 0.58, rim)
	_face(g, f, Vector3(0, -0.08, 0.045), width, 0.16, rim)
	_face(g, f, Vector3(0, -0.21, 0.046), width, 0.06, color)


static func _corners(g: GeoBuf, front: Transform3D, w: float, h: float, color: Color, cap: Color) -> void:
	# Cunhais com ressalto e arremate. Largura inferior à margem das janelas.
	var span := minf(w * 0.055, 0.32)
	for side: float in [-1.0, 1.0]:
		var x := side * ((w - span) * 0.5 + 0.035)
		_piece(g, front, Vector3(x, h * 0.5, -0.06), Vector3(span, h, 0.25), color)
		_face(g, front, Vector3(x, h - 0.26, 0.08), span, 0.16, cap)
		_face(g, front, Vector3(x, 0.36, 0.08), span, 0.72, cap.darkened(0.23))


static func _plinth(g: GeoBuf, front: Transform3D, w: float, d: float, color: Color, cap: Color) -> void:
	# Rodapé lavável nas laterais, dobrando só até a ombreira da frente.
	for side: float in [-1.0, 1.0]:
		var wall := front.translated_local(Vector3(w * side * 0.5, 0, -d * 0.5)).rotated_local(Vector3.UP, side * PI * 0.5)
		_face(g, wall, Vector3(0, 0.29, 0.022), d, 0.58, color)
		_face(g, wall, Vector3(0, 0.62, 0.024), d, 0.08, cap)
		var x := (w - 0.48) * side * 0.5
		_face(g, front, Vector3(x, 0.29, 0.022), 0.48, 0.58, color)
		_face(g, front, Vector3(x, 0.62, 0.024), 0.48, 0.08, cap)


static func _pipe(g: GeoBuf, front: Transform3D, w: float, h: float, side: float, color: Color) -> void:
	# Descida pluvial e braçadeiras na lateral. A curva superior entra no beiral.
	var pipe := front.translated_local(Vector3(w * 0.5 * side, 0, -0.25)).rotated_local(Vector3.UP, PI * 0.5 * side)
	var base := pipe * Vector3(0, 0.13, 0.081)
	g.cyl(base, 0.067, h - 0.13, 6, color, PLAIN, false)
	for y: float in [0.45, h - 0.18]:
		_face(g, pipe, Vector3(0, y, 0.155), 0.15, 0.055, color.darkened(0.45))
	_piece(g, pipe, Vector3(0, h, 0.053), Vector3(0.14, 0.13, 0.21), color)


static func _meter(g: GeoBuf, front: Transform3D, w: float, side: float, color: Color, trim: Color) -> void:
	var panel := front.translated_local(Vector3(side * (w * 0.5 - 0.25), 1.38, 0.05))
	_piece(g, panel, Vector3.ZERO, Vector3(0.34, 0.48, 0.16), trim)
	_face(g, panel, Vector3(0, 0.05, 0.091), 0.21, 0.14, color.darkened(0.53))
	_face(g, panel, Vector3(0, -0.14, 0.093), 0.19, 0.04, color)
	_face(g, panel, Vector3(0, 0.81, -0.02), 0.055, 1.14, trim.darkened(0.22))


static func _braces(g: GeoBuf, f: Transform3D, w: float, d: float, side: float, timber: Color) -> void:
	# Duas escoras no alinhamento das estacas existentes, sob o assoalho.
	var half := 0.21 * w
	var drop := minf(0.96, half * 0.7)
	for sign_x: float in [-1.0, 1.0]:
		var mid := Vector3(sign_x * half, -drop * 0.5 - 0.05, side * d * 0.42)
		var tilt := Basis(Vector3.BACK, sign_x * atan2(drop, 2.0 * half))
		var brace := f * Transform3D(tilt, mid)
		_piece(g, brace, Vector3.ZERO, Vector3(Vector2(2.0 * half, drop).length(), 0.12, 0.13), timber.darkened(0.36))


static func _stair_mural(g: GeoBuf, f: Transform3D, w: float, h: float, color: Color, trim: Color) -> void:
	# Painel de azulejos na empena cega da caixa de escada do conjunto.
	var wall := f.translated_local(Vector3(w * 0.5 + 2.82, 0.0, 0.0)).rotated_local(Vector3.UP, PI * 0.5)
	_face(g, wall, Vector3(0, h * 0.5 + 0.4, 0), 3.4, h + 0.8, color)
	var rows := clampi(int(h / 2.6), 1, 5)
	for row in rows:
		var y := (row + 0.5) * h / rows
		for side: float in [-1.0, 1.0]:
			var stripe := wall.translated_local(Vector3(side * 0.69, y, 0.03)).rotated_local(Vector3.BACK, side * -0.44)
			_face(g, stripe, Vector3.ZERO, 1.54, 0.46, trim)


static func _loading_bay(g: GeoBuf, front: Transform3D, w: float, h: float, color: Color, trim: Color) -> void:
	# Travessa, chapas de identificação e cantos de proteção da doca.
	var span := minf(5.2, w * 0.82)
	var top := minf(4.35, h - 0.5)
	_piece(g, front, Vector3(0, top, 0.16), Vector3(span, 0.24, 0.38), color)
	for side: float in [-1.0, 1.0]:
		var x := (span - 0.36) * 0.5 * side
		_face(g, front, Vector3(x, 0.82, 0.035), 0.36, 1.64, color.darkened(0.48))
		for k in 3:
			var marker := front.translated_local(Vector3(x, 0.30 + k * 0.48, 0.057)).rotated_local(Vector3.BACK, side * 0.57)
			_face(g, marker, Vector3.ZERO, 0.38, 0.16, trim)


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var profile: Dictionary = neighborhoods.get(spec.get("bairro", ""), {})
	if profile.is_empty() or plan.get("tipo", "") not in ["residencia", "apartamentos", "escritorio"]:
		return
	var seed_id := int(spec.get("semente", 0))
	var residential: bool = plan.tipo != "escritorio"
	var historic: bool = profile.detalhe in ["arco", "frontao"]
	for ch in plan.comodos:
		var room: Dictionary = plan.comodos[ch]
		if room.get("externo", false):
			continue
		var unit := String(room.get("unidade", "comum"))
		var reforms: Array = plan.get("familias", {}).get(unit, {}).get("reformas", [])
		if "em_obra" in reforms:
			continue
		var use: String = room.tipo
		if unit == "comum":
			if use in ["hall", "corredor", "portaria"]:
				room.piso = profile.entrada
				if historic:
					room.barrado = {"sup": profile.azulejo, "altura": 1.05}
			continue
		if not residential:
			continue
		# Sorteio por família, sem alterar a sequência da planta. Cozinha e área
		# de serviço compartilham a mesma compra de azulejos da reforma.
		var variant := (hash(Vector2i(seed_id, hash(unit))) & 0x7fffffff) % 6
		match use:
			"cozinha", "lavanderia":
				if variant != 0:
					room.barrado = {"sup": profile.azulejo, "altura": 1.5}
			"sala", "sala_jantar", "hall", "corredor":
				if "pintura_nova" not in reforms and variant != 1:
					room.parede = profile.parede
				if "piso_novo_sala" not in reforms and variant in [0, 1, 3, 5]:
					room.piso = profile.piso
			"lavabo":
				if "banheiro_reformado" not in reforms and variant >= 3:
					room.barrado = {"sup": profile.azulejo, "altura": 1.5}
			"quarto", "quarto_casal", "quarto_idoso":
				if variant == 5 and "pintura_nova" not in reforms:
					room.parede = profile.parede
