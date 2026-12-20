extends RefCounted
## Nova Paulânia. Os detalhes acompanham o lote, sem novos nós, luzes, materiais
## nem corpos de colisão. A malha da fachada sai junto com o prédio distante.

enum { PALETTE, PAINT, ACCENT, FORM }
enum { WALL, OTHER_WALL, FLOORING, TILE, LOBBY, DADO }
const PLAIN := WorldCell.S_PLAIN
const LIGHT := WorldCell.S_GLOW
static var _cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cidades/nova_paulania.json"))


static func trim_palette(district: String, _key: int) -> Dictionary:
	var row: Array = _cfg.bairros.get(district, [])
	return {} if row.is_empty() else {"modelo": "deco", "cor": row[PAINT], "filete": row[ACCENT]}


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var row: Array = _cfg.bairros.get(district.get("nome", ""), [])
	if row.is_empty() or height < 2.5:
		return
	var w := float(b.w)
	var d := float(b.d)
	var kind := int(b.kind)
	var paint := Color(row[PAINT]).lightened(float(key % 5) * 0.048)
	var accent := Color(row[ACCENT])
	var form := String(row[FORM])
	var front := xf.translated_local(Vector3(0, 0, d * 0.5))
	match kind:
		WorldCell.K_TORRE:
			# A largura da casa de máquinas acompanha o recuo do terço superior.
			var inset := 1.0
			if int(b.floors) >= 14 and minf(w, d) >= 16.0:
				inset = 0.8 if int(b.pal) % 2 == 0 else 0.72
			_crown(g, xf.translated_local(Vector3.UP * height), w * inset * 0.62, d * inset * 0.62, paint, accent, key)
		WorldCell.K_PREDIO, WorldCell.K_BLOCO, WorldCell.K_CAMPUS:
			if form == "deco" or (kind == WorldCell.K_PREDIO and key % 3 == 0):
				_piers(g, front, w, height, paint, accent)
			else:
				_stairwell(g, front, w, height, paint, accent, key, form == "vidro")
		WorldCell.K_COMERCIO:
			_shop(g, front, w, paint, accent, form, key)
		WorldCell.K_SOBRADO:
			# A platibanda do sobrado termina 1,20 m acima da parede.
			if form == "deco" or key % 3 == 0:
				_pediment(g, front, w, height + 1.2, paint, accent)
			else:
				_piers(g, front, w, height, paint, accent)
		WorldCell.K_MANSAO:
			# A ala da garagem é mais baixa. O painel fica na ala principal.
			_folded_screen(g, front, w * 0.62, height, paint, accent, key)
		WorldCell.K_CASA, WorldCell.K_BARRACO:
			# No morro só o térreo tem posição e tamanho fixos. Deixa livres
			# o balanço do andar de cima e a laje montada pela célula.
			if kind == WorldCell.K_CASA and form == "ripas" and w >= 5.0 and key % 3 != 0:
				_folded_screen(g, front, w, minf(height, 2.65), paint, accent, key)
			elif key % 4 == 0 or w < 3.0:
				_meter(g, front, w, paint, accent, key)
			else:
				_base(g, front, w, paint, accent, key, form == "mosaico")
		WorldCell.K_GALPAO, WorldCell.K_HANGAR, WorldCell.K_USINA:
			_clerestory(g, front, w, height, paint, accent, key)
		WorldCell.K_TERMINAL:
			_clerestory(g, xf.translated_local(Vector3(0, 0, d * 0.4)), w * 0.86, height - 0.8, paint, accent, key)
		WorldCell.K_IGREJA:
			var tower := minf(w * 0.32, 4.5)
			_belfry(g, front.translated_local(Vector3(0, 0, tower - 0.2)), tower, paint, accent)
		WorldCell.K_POSTO:
			# Duas luminárias embutidas na face inferior da cobertura, entre pilares.
			for side: float in [-1.0, 1.0]:
				_solid(g, xf, Vector3(side * w * 0.15, 5.42, 3.0), Vector3(0.15, 0.08, d * 0.42), accent.lightened(0.7), LIGHT, true)
		WorldCell.K_ESTADIO:
			_stands(g, xf, w, d, paint, accent)


static func _solid(g: GeoBuf, frame: Transform3D, center: Vector3, size: Vector3, color: Color, material := PLAIN, bottom := false) -> void:
	g.box(frame.translated_local(center), size, color, material, material, 30.0, frame.origin.y, not bottom)


static func _panel(g: GeoBuf, frame: Transform3D, x: float, y: float, z: float, w: float, h: float, color: Color, material := PLAIN) -> void:
	var a := frame * Vector3(x - w * 0.5, y - h * 0.5, z)
	var b := a + frame.basis.x * w
	var up := frame.basis.y * h
	g.quad(a, b, b + up, a + up, frame.basis.z, color, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), Vector2(material, 30.0))


static func _crown(g: GeoBuf, f: Transform3D, w: float, d: float, paint: Color, accent: Color, key: int) -> void:
	# Quatro águas metálicas e uma fenda de luz sob o arremate. A inclinação
	# é real e os quatro lados respeitam a iluminação do sol.
	var rise := minf(minf(w, d) * 0.21, 2.6)
	var taper := 0.62 + 0.07 * (key % 4)
	_solid(g, f, Vector3(0, 0.1, 0), Vector3(w, 0.2, d), accent, LIGHT if key % 3 != 0 else PLAIN)
	for i in 4:
		var side := f.rotated_local(Vector3.UP, i * PI * 0.5)
		var a := (w if i % 2 == 0 else d) * 0.5
		var b := (d if i % 2 == 0 else w) * 0.5
		var n := side.basis * Vector3(0, b * (1.0 - taper), rise).normalized()
		g.quad(side * Vector3(-a, 0.2, b), side * Vector3(a, 0.2, b),
			side * Vector3(a * taper, rise + 0.2, b * taper), side * Vector3(-a * taper, rise + 0.2, b * taper),
			n, paint, Vector2.ZERO, Vector2(2.0 * a, 0), Vector2(2.0 * a, rise), Vector2(0, rise), Vector2(WorldCell.S_METAL, 30.0))
	_solid(g, f, Vector3(0, rise + 0.3, 0), Vector3(w * taper, 0.2, d * taper), paint.lightened(0.16))


static func _pediment(g: GeoBuf, f: Transform3D, w: float, y: float, paint: Color, accent: Color) -> void:
	for i in 3:
		var span := minf(w * 0.75, 5.2) * (1.0 - i * 0.27)
		_solid(g, f, Vector3(0, y + 0.09 + i * 0.18, -0.1), Vector3(span, 0.18, 0.23), accent if i == 1 else paint)


static func _piers(g: GeoBuf, f: Transform3D, w: float, h: float, paint: Color, accent: Color) -> void:
	# Cunhais estreitos, por fora do alinhamento das sacadas.
	var r := minf(w * 0.046, 0.42)
	for side: float in [-1.0, 1.0]:
		var x := (w * 0.5 - r) * side
		_solid(g, f, Vector3(x, h * 0.5, 0.065), Vector3(r, h, 0.15), paint)
		_panel(g, f, x, h * 0.5, 0.15, r * 0.25, h - 0.72, accent)
		_panel(g, f, x, h - 0.17, 0.15, r * 0.9, 0.12, accent)


static func _stairwell(g: GeoBuf, f: Transform3D, w: float, h: float, paint: Color, accent: Color, key: int, glass: bool) -> void:
	var span := minf(w * 0.10, 1.65)
	var x := (w * 0.5 - span * 0.64) * (1.0 if key & 1 else -1.0)
	_solid(g, f, Vector3(x, h * 0.5, 0.09), Vector3(span, h, 0.2), paint)
	var count := clampi(floori(h / WorldCell.FH), 1, 9)
	var spacing := h / count
	for i in count:
		var lit := ((key >> i) & 7) == 1
		_panel(g, f, x, (i + 0.62) * spacing, 0.205, span * 0.72, spacing * 0.64 if glass else 0.42,
			accent.lightened(0.38) if lit else paint.darkened(0.53), LIGHT if lit else PLAIN)


static func _folded_screen(g: GeoBuf, f: Transform3D, w: float, h: float, paint: Color, accent: Color, key: int) -> void:
	# Oito dobras de madeira junto à lateral. O relevo sai da própria malha.
	var span := minf(1.72, w * 0.185)
	var x := (w * 0.5 - span * 0.62) * (1.0 if key & 1 else -1.0)
	var a := Vector3(x - span * 0.5, 0.05, 0.0)
	for i in 8:
		var b := Vector3(a.x + span * 0.125, a.y, 0.13 if i % 2 == 0 else 0.0)
		var normal := (b - a).cross(Vector3.UP).normalized()
		g.wall(f * a, f * b, f.origin.y + 0.05, f.origin.y + h - 0.12, f.basis * normal, paint if i % 2 else paint.lightened(0.12), 0, Vector2(WorldCell.S_WOOD, 30.0))
		a = b
	_solid(g, f, Vector3(x, h - 0.066, 0.065), Vector3(span + 0.04, 0.12, 0.16), accent, PLAIN, true)


static func _base(g: GeoBuf, f: Transform3D, w: float, paint: Color, accent: Color, key: int, mosaic: bool) -> void:
	# Soco com filete de cerâmica abaixo do peitoril, interrompido nas entradas.
	var span := w * 0.5 - 1.06
	var h := 0.44 + 0.06 * (key % 5)
	for side: float in [-1.0, 1.0]:
		var x := (1.0 + span * 0.5) * side
		_solid(g, f, Vector3(x, h * 0.5, 0.017), Vector3(span, h, 0.05), paint)
		if mosaic:
			var tile := minf(h * 0.42, span * 0.3)
			_panel(g, f, x - side * tile * 0.54, h * 0.67, 0.051, tile, tile, accent)
			_panel(g, f, x + side * tile * 0.54, h * 0.33, 0.051, tile, tile, accent.lightened(0.35))
			continue
		_panel(g, f, x, h - 0.09, 0.051, span, 0.055, accent)
		if key & 1:
			_panel(g, f, x, 0.065, 0.051, span, 0.075, paint.darkened(0.32))


static func _meter(g: GeoBuf, f: Transform3D, w: float, paint: Color, accent: Color, key: int) -> void:
	if w < 2.8:
		return
	var x := (w * 0.5 - 0.30) * (1.0 if key & 1 else -1.0)
	_solid(g, f, Vector3(x, 1.45, 0.065), Vector3(0.35, 0.47, 0.15), paint.lightened(0.27), PLAIN, true)
	_solid(g, f, Vector3(x, 2.08, 0.024), Vector3(0.048, 0.80, 0.06), paint.darkened(0.32))
	_panel(g, f, x, 1.53, 0.15, 0.23, 0.14, Color("#26383a"))
	_panel(g, f, x, 1.39, 0.15, 0.17, 0.055, accent)


static func _shop(g: GeoBuf, f: Transform3D, w: float, paint: Color, accent: Color, form: String, key: int) -> void:
	# Bandeirola perpendicular à fachada, abaixo do toldo. Fica na lateral, com 2,45 m livres.
	var x := (w * 0.5 - 0.28) * (1.0 if key & 1 else -1.0)
	var sign := f.translated_local(Vector3(x, 2.78, 0.40))
	var lit := form in ["ripas", "luz"] or key % 6 == 0
	_solid(g, sign, Vector3(0, 0.23, -0.2), Vector3(0.08, 0.075, 0.46), paint.darkened(0.4), PLAIN, true)
	_solid(g, sign, Vector3.ZERO, Vector3(0.14, 0.64, 0.49), paint, WorldCell.S_METAL if form == "metal" else PLAIN, true)
	for side: float in [-1.0, 1.0]:
		var face := sign.rotated_local(Vector3.UP, side * PI * 0.5)
		_panel(g, face, 0, 0, 0.08, 0.30, 0.45, accent, LIGHT if lit else PLAIN)


static func _clerestory(g: GeoBuf, f: Transform3D, w: float, h: float, paint: Color, accent: Color, key: int) -> void:
	# Caixilho alto das naves fabris e hangares. À noite alguns módulos ficam acesos.
	var span := w * 0.72
	var y := h - 1.1
	_solid(g, f, Vector3(0, y, 0.06), Vector3(span, 0.98, 0.145), paint, PLAIN, true)
	var pitch := span / 9.0
	for i in 9:
		var lit := ((key >> i) & 3) == 0
		_panel(g, f, (i - 4.0) * pitch, y, 0.145, pitch * 0.92, 0.76,
			accent.lightened(0.40) if lit else Color("#41596a"), LIGHT if lit else PLAIN)


static func _belfry(g: GeoBuf, f: Transform3D, width: float, paint: Color, accent: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var x := width * 0.21 * side
		_panel(g, f, x, 12.0, 0.02, width * 0.25, 2.0, paint.darkened(0.65))
		for i in 5:
			_panel(g, f, x, 11.21 + i * 0.35, 0.045, width * 0.24, 0.12, accent.darkened(0.33))


static func _stands(g: GeoBuf, f: Transform3D, w: float, d: float, paint: Color, accent: Color) -> void:
	# Painéis da torcida nas duas curvas da arquibancada, ajustados ao polígono do estádio.
	for i in 14:
		var angle := float(i % 7 - 3 + (20 if i >= 7 else 0)) * TAU / 40.0
		var a := Vector3(cos(angle) * w * 0.5, 0, sin(angle) * d * 0.5)
		angle += TAU / 40.0
		var b := Vector3(cos(angle) * w * 0.5, 0, sin(angle) * d * 0.5)
		var out := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		g.wall(f * (a + out * 0.08), f * (b + out * 0.08), f.origin.y + 15.0, f.origin.y + 20.5,
			f.basis * out, paint if i % 2 == 0 else accent, 0.0, Vector2(PLAIN, 30.0))


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	# Os equipamentos públicos e as lojas de rede preservam o padrão de cada serviço.
	if spec.has("rede"):
		return
	var row: Array = _cfg.bairros.get(spec.get("bairro", ""), [])
	if row.is_empty():
		return
	var materials: Array = _cfg.materiais[row[PALETTE]]
	var seed_id := int(spec.get("semente", 0))
	var families: Dictionary = plan.get("familias", {})
	for code in plan.comodos:
		var room: Dictionary = plan.comodos[code]
		if room.get("externo", false):
			continue
		var unit := String(room.get("unidade", ""))
		var changes: Array = families.get(unit, {}).get("reformas", [])
		if "em_obra" in changes:
			continue
		# Mantém o mesmo piso na área social de cada unidade. As famílias renovam
		# seus apartamentos de forma independente, mesmo no mesmo pavimento.
		var key := hash(Vector2i(seed_id, unit.hash())) & 0x7fffffff
		var wall: String = materials[OTHER_WALL if key & 1 else WALL]
		match room.tipo:
			"sala", "sala_jantar":
				if "pintura_nova" not in changes:
					room.parede = wall
				if "piso_novo_sala" not in changes and key % 4 != 0:
					room.piso = materials[FLOORING]
			"cozinha", "lavanderia":
				if unit in families:
					var base: Dictionary = room.get("barrado", {})
					room.barrado = {"sup": materials[TILE], "altura": base.get("altura", 1.5)}
			"hall", "corredor":
				if unit == "comum":
					room.piso = materials[LOBBY]
					room.barrado = {"sup": materials[DADO], "altura": 1.02}
				elif "pintura_nova" not in changes:
					room.parede = wall
			"recepcao", "sala_reuniao", "diretoria":
				room.parede = wall
				if room.tipo == "recepcao":
					room.piso = materials[LOBBY]
					room.barrado = {"sup": materials[DADO], "altura": 0.92}
			"galpao", "estoque":
				# Preserva o piso industrial e destaca a base da parede.
				room.barrado = {"sup": materials[DADO], "altura": 1.26}
			"loja", "nave":
				if not room.has("barrado"):
					room.barrado = {"sup": materials[DADO], "altura": 0.86}
