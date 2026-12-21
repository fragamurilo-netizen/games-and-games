extends RefCounted
## Ribeira do Norte. Cada bairro guarda uma combinação de acabamentos.
## A malha de longe só recebe detalhes presos à construção. Na planta habitável,
## cada unidade escolhe as próprias cores sem alterar a posição de móveis e portas.

const IVORY := Color("#f3e6c9")
const WOOD := Color("#805235")
const DARK := Color("#364349")
const T := Vector2(WorldCell.S_PLAIN, 30.0)
static var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/cidades/ribeira_do_norte.json"))


static func trim_palette(district: String, key: int) -> Dictionary:
	var row: Dictionary = cfg.bairros.get(district, {})
	return {} if row.is_empty() else {"modelo": "lambrequim", "cor": row.cor[key % row.cor.size()], "filete": IVORY.to_html(false)}


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary, key: int) -> void:
	var profile: Dictionary = cfg.bairros.get(district.nome, {})
	if profile.is_empty():
		return
	var style: String = profile.estilo
	var paint := Color(profile.cor[key % profile.cor.size()])
	var w: float = b.w
	var d: float = b.d
	var front := xf.translated_local(Vector3(0, 0, d * 0.5))
	var left := xf.translated_local(Vector3(-w * 0.5, 0, 0)).rotated_local(Vector3.UP, -PI * 0.5)
	match int(b.kind):
		WorldCell.K_PALAFITA:
			# Os pisos de cima variam de tamanho. Prender as peças no primeiro piso
			# preserva o encaixe tanto na várzea como em terra firme.
			match style:
				"marina":
					_strake(g, front, w, paint)
					if key % 3 != 0:
						_buoy(g, left.translated_local(Vector3(d * 0.27, 0.49, 0)), key)
				"remo":
					_paddle(g, front, w, paint, key)
					if key % 3 == 0:
						_strake(g, front, w, paint)
				_:
					_lattice(g, left, d, paint, key)
		WorldCell.K_BARRACO:
			# Muitos lotes por célula. Alternar a tubulação e a pintura no embasamento.
			if key % 5 < 2:
				return
			if style == "ondas" and key % 3 != 1:
				_wave(g, left, d, paint, key)
			else:
				_pipe(g, front, w, paint, key)
		WorldCell.K_CASA, WorldCell.K_SOBRADO:
			if style == "bois":
				# Os dois bois do festival, com emblemas da estrela e da lua.
				_badge(g, front, w, paint, key % 2 == 0)
			elif style == "palacete" and int(b.kind) == WorldCell.K_SOBRADO:
				_cornice(g, front, w, height, paint)
			else:
				_wave(g, left, d, paint, key)
				if key % 2 == 0:
					_paddle(g, front, w, paint, key)
		WorldCell.K_CHALE:
			# O oitão dos chalés fica de lado. O topo inclui a altura da cumeeira.
			_gable(g, left.translated_local(Vector3(0, height, 0)), d, paint)
		WorldCell.K_GALPAO:
			_dock(g, front, w, paint, style == "cais")
		WorldCell.K_CONTEINERES:
			# Cantoneiras da primeira camada na face livre da última fileira.
			var rows := maxi(1, int(w / 13.0))
			var last := maxi(0, int(d / 3.0) - 1)
			for i in rows:
				var end := xf.translated_local(Vector3(-w * 0.5 + 6.3 + i * 13.0, 0, -d * 0.5 + 2.525 + last * 2.9))
				_patch(g, end, 5.45, 2.14, 0.02, 0.86, 0.36, IVORY)
				_patch(g, end, 5.45, 2.14, 0.031, 0.62, 0.14, paint)
		WorldCell.K_BLOCO:
			# Dar uma cor à caixa de escada e marcar os patamares.
			var core := front.translated_local(Vector3(w * 0.5 + 1.4, 0, 2.0 - d * 0.5))
			_patch(g, core, 0, (height + 1) * 0.5, 0.02, 2.62, height + 0.92, paint)
			for i in int(b.floors):
				_patch(g, core, 0, 2.68 + WorldCell.FH * i, 0.035, 1.68, 0.36, DARK)
				_patch(g, core, 0, 2.62 + WorldCell.FH * i, 0.052, 1.54, 0.17, IVORY)
		WorldCell.K_PREDIO:
			if int(b.floors) >= 4 and not (int(b.flags) & WorldCell.FL_GLASS):
				_balcony(g, front, w, int(b.floors), paint, key)
			else:
				for side: float in [-1.0, 1.0]:
					_patch(g, front, side * (w * 0.5 - 0.26), height * 0.5, 0.02, 0.38, height, paint)
		WorldCell.K_COMERCIO:
			# Esquadrias laterais e duas travessas na parte alta das vitrines.
			for side: float in [-1.0, 1.0]:
				var x := side * (w * 0.5 - 0.37)
				_box(g, front, Vector3(x, 1.51, 0.048), Vector3(0.19, 2.9, 0.12), paint)
				_patch(g, front, side * w * 0.25, 2.48, 0.033, w * 0.5 - 0.86, 0.11, IVORY)
		WorldCell.K_POSTO:
			var roof := xf.translated_local(Vector3(0, 5.8, 3.0 + 0.3 * d))
			_patch(g, roof, 0, -0.13, 0.02, w * 0.75, 0.13, IVORY)
			_patch(g, roof, 0, 0.05, 0.02, w * 0.75, 0.19, paint)
		WorldCell.K_IGREJA:
			# Pilastras de canto. O centro é ocupado pela torre.
			for side: float in [-1.0, 1.0]:
				var x := side * (w * 0.5 - 0.36)
				_box(g, front, Vector3(x, 4.5, 0.06), Vector3(0.49, 9, 0.15), paint.lightened(0.34))
				_box(g, front, Vector3(x, 8.78, 0.1), Vector3(0.71, 0.32, 0.24), IVORY)


static func _box(g: GeoBuf, f: Transform3D, offset: Vector3, size: Vector3, col: Color) -> void:
	g.box(f.translated_local(offset), size, col, WorldCell.S_PLAIN, WorldCell.S_PLAIN, 30, f.origin.y, false)


static func _patch(g: GeoBuf, f: Transform3D, x: float, y: float, z: float, w: float, h: float, col: Color) -> void:
	var a := f * Vector3(x - w * 0.5, y - h * 0.5, z)
	var b := a + f.basis.x * w
	var up := f.basis.y * h
	g.quad(a, b, b + up, a + up, f.basis.z, col, Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h), T)


static func _strip(g: GeoBuf, f: Transform3D, a: Vector2, b: Vector2, width: float, z: float, col: Color) -> void:
	var axis := b - a
	var mid := (a + b) * 0.5
	var strip := f.translated_local(Vector3(mid.x, mid.y, z)).rotated_local(Vector3.BACK, axis.angle())
	_patch(g, strip, 0, 0, 0, axis.length(), width, col)


static func _strake(g: GeoBuf, f: Transform3D, w: float, col: Color) -> void:
	# Tábuas pintadas no nível do assoalho, interrompidas no vão da porta.
	var span := w * 0.5 - 0.92
	for side: float in [-1.0, 1.0]:
		var x := side * (0.88 + span * 0.5)
		_patch(g, f, x, 0.37, 0.021, span, 0.52, col)
		_patch(g, f, x, 0.48, 0.036, span, 0.068, IVORY)


static func _buoy(g: GeoBuf, f: Transform3D, key: int) -> void:
	# Boia salva-vidas. O centro vazado deixa a madeira da parede aparecer.
	var red := Color("#db5428") if key & 1 else Color("#c23625")
	_patch(g, f, 0, 0.32, 0.018, 0.075, 0.22, WOOD)
	for i in 12:
		var u := Vector3(cos(TAU * i / 12), sin(TAU * i / 12), 0)
		var v := Vector3(cos(TAU * (i + 1) / 12), sin(TAU * (i + 1) / 12), 0)
		var edge := Vector3.BACK * 0.058
		var inner := Vector3.BACK * 0.094
		var normal := (f.basis.z + f.basis * (u + v) * 0.14).normalized()
		g.quad(f * (u * 0.34 + edge), f * (v * 0.34 + edge), f * (v * 0.21 + inner), f * (u * 0.21 + inner),
			normal, IVORY if i % 3 == 0 else red, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)


static func _paddle(g: GeoBuf, f: Transform3D, w: float, col: Color, key: int) -> void:
	var side := 1.0 if key & 1 else -1.0
	var oar := f.translated_local(Vector3((w * 0.5 - 0.37) * side, 1.27, 0.044)).rotated_local(Vector3.BACK, side * 0.12)
	_patch(g, oar, 0, 0.26, 0, 0.068, 1.57, WOOD)
	_patch(g, oar, 0, 1.06, 0, 0.19, 0.07, WOOD)
	# A pá afunila no cabo e arredonda a ponta.
	var profile := [Vector2(0.034, -0.51), Vector2(0.132, -0.74), Vector2(0.143, -0.97), Vector2(0.072, -1.05)]
	for i in 3:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		g.quad(oar * Vector3(-a.x, a.y, 0), oar * Vector3(a.x, a.y, 0), oar * Vector3(b.x, b.y, 0), oar * Vector3(-b.x, b.y, 0),
			f.basis.z, col, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
	_patch(g, oar, 0, -0.86, 0.012, 0.255, 0.05, IVORY)
	for y: float in [-0.38, 0.72]:
		_patch(g, oar, 0, y, 0.018, 0.16, 0.071, DARK)


static func _lattice(g: GeoBuf, wall: Transform3D, d: float, col: Color, key: int) -> void:
	# Painel de treliça ventilada na lateral, abaixo do peitoril.
	var edge := 0.47 if key & 1 else 0.38
	var x := d * 0.25 * (1 if key % 3 else -1)
	_patch(g, wall, x, 0.48, 0.018, edge * 3.25, 0.63, col)
	for i in 3:
		var a := x + edge * (i - 1.5)
		_strip(g, wall, Vector2(a, 0.19), Vector2(a + edge, 0.77), 0.045, 0.034, IVORY)
		_strip(g, wall, Vector2(a, 0.77), Vector2(a + edge, 0.19), 0.045, 0.05, WOOD)
	for y: float in [0.181, 0.78]:
		_patch(g, wall, x, y, 0.068, edge * 3.28, 0.063, IVORY)


static func _wave(g: GeoBuf, wall: Transform3D, d: float, paint: Color, key: int) -> void:
	# Pintura de ondas nas tábuas ou no embasamento da casa.
	var height := 0.19 if key & 1 else 0.13
	var n := clampi(int(d / 0.59), 7, 13)
	var up := Vector3.UP * 0.2
	var last := wall * Vector3(-d * 0.5 + 0.09, 0.39, 0.025)
	for i in range(1, n + 1):
		var x := (d - 0.18) * (float(i) / n - 0.5)
		var p := wall * Vector3(x, 0.39 + sin(i * 1.26) * height, 0.025)
		g.quad(last, p, p + up, last + up, wall.basis.z, paint, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)
		last = p


static func _pipe(g: GeoBuf, front: Transform3D, w: float, col: Color, key: int) -> void:
	var pos := Vector3((w * 0.5 - 0.21) * (1 if key & 1 else -1), 0.11, 0.074)
	g.cyl(front * pos, 0.074, 2.68, 7, col, T, false)
	for h: float in [0.18, 2.28]:
		_patch(g, front, pos.x, pos.y + h, 0.159, 0.2, 0.06, DARK)
	_patch(g, front, pos.x, 2.74, 0.173, 0.232, 0.12, IVORY)


static func _badge(g: GeoBuf, front: Transform3D, w: float, col: Color, star: bool) -> void:
	var f := front.translated_local(Vector3(-w * 0.5 + 0.49, 2.03, 0.025))
	_patch(g, f, 0, 0, 0, 0.75, 0.78, col)
	if star:
		var center := g.vert(f * Vector3(0, 0, 0.035), f.basis.z, IVORY, Vector2.ZERO, T)
		for i in 11:
			var a := PI * 0.5 + i * TAU / 10
			var r := 0.32 if i % 2 == 0 else 0.15
			var idx := g.vert(f * Vector3(r * cos(a), r * sin(a), 0.017), f.basis.z, IVORY, Vector2(r, 0), T)
			if i > 0:
				g.tri(center, idx, idx - 1)
	else:
		for i in 8:
			var a := -PI * 0.5 + i * PI / 8.0
			var b := a + PI / 8.0
			var u := -0.29 * cos(a)
			var v := -0.29 * cos(b)
			g.quad(f * Vector3(u, sin(a) * 0.29, 0.018), f * Vector3(v, sin(b) * 0.29, 0.018),
				f * Vector3(0.023 + v * 0.54, sin(b) * 0.29, 0.018), f * Vector3(0.023 + u * 0.54, sin(a) * 0.29, 0.018),
				f.basis.z, IVORY, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, T)


static func _cornice(g: GeoBuf, front: Transform3D, w: float, h: float, paint: Color) -> void:
	# Cimalha de argamassa e frontão em leque acima da platibanda colonial.
	var f := front.translated_local(Vector3(0, h + 1.22, 0.07))
	_box(g, f, Vector3.ZERO, Vector3(w + 0.2, 0.18, 0.4), IVORY)
	_patch(g, f, 0, -0.015, 0.217, w, 0.056, paint)
	var r := minf(w * 0.18, 1.45)
	for side: float in [-1.0, 1.0]:
		var normal := f.basis.z * side
		var center := g.vert(f * Vector3(0, 0.09, 0.02 + 0.15 * side), normal, IVORY, Vector2.ZERO, T)
		for i in 13:
			var a := PI * i / 12
			var u := r * cos(a)
			var y := 0.09 + r * 0.54 * sin(a)
			var idx := g.vert(f * Vector3(u, y, 0.02), normal, paint if i % 2 else IVORY, Vector2(u, y), T)
			if i > 0:
				g._tri_face(center, idx, idx - 1, normal)


static func _gable(g: GeoBuf, f: Transform3D, d: float, col: Color) -> void:
	# Mãos francesas e abertura de ventilação no triângulo da empena.
	var r := d * 0.21
	var y := -d * 0.31
	for side: float in [-1.0, 1.0]:
		_strip(g, f, Vector2(0, y + r * 0.84), Vector2(side * r, y - 0.26), 0.15, 0.056, col)
	_patch(g, f, 0, y - 0.26, 0.074, 2.1 * r, 0.15, IVORY)
	_patch(g, f, 0, y + 0.2, 0.028, 0.96, 0.66, DARK)
	for j in 4:
		_patch(g, f, 0, y - 0.04 + j * 0.155, 0.044, 0.92, 0.072, WOOD.lightened(0.2))


static func _dock(g: GeoBuf, front: Transform3D, w: float, col: Color, port: bool) -> void:
	# O portão de carga ocupa os primeiros cinco metros da chapa.
	_box(g, front, Vector3(0, 5.4, 0.24), Vector3(9.0, 0.35, 0.52), col)
	if port:
		_wave(g, front.translated_local(Vector3(0, 5.82, 0)), w * 0.67, IVORY, 1)
	else:
		for i in 7:
			var x := (i - 3) * 0.93
			_strip(g, front, Vector2(x - 0.14, 5.26), Vector2(x + 0.14, 5.54), 0.22, 0.524, Color("#f9bf44"))


static func _balcony(g: GeoBuf, f: Transform3D, w: float, floors: int, paint: Color, key: int) -> void:
	# Cortinas de lona suspensas na face de baixo da laje seguinte.
	var span := w * 0.29
	for i in mini(3, floors - 2):
		var y := 4.02 + 3.0 * (floors - 2 - i) - 0.08
		var x := w * (0.16 if (i + key) % 2 else -0.16)
		var length := 0.81 + 0.06 * ((key >> i) % 7)
		_box(g, f, Vector3(x, y - length * 0.5, 1.14), Vector3(span, length, 0.035), paint.lightened(0.05 * i))
		_patch(g, f, x, y - length + 0.11, 1.173, span, 0.071, IVORY)


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var profile: Dictionary = cfg.bairros.get(spec.get("bairro", ""), {})
	if profile.is_empty():
		return
	if plan.tipo == "comercio":
		# Revestimento lavável no armazém, lambri na nave. Conservar o programa de serviço.
		if spec.get("uso", "") in ["galpao", "igreja"]:
			for room: Dictionary in plan.comodos.values():
				if room.tipo in ["galpao", "nave"] and not room.has("barrado"):
					room.barrado = {"sup": cfg.faixas[room.tipo], "altura": 1.18}
		# Uma loja de rua também pode ter moradias nos andares superiores.
		if spec.get("uso", "") != "loja":
			return
	elif plan.tipo not in ["residencia", "apartamentos"]:
		return
	var seed_v := int(spec.get("semente", 0))
	var tones := {}
	for room: Dictionary in plan.comodos.values():
		if room.get("externo", false):
			continue
		var unit: String = room.unidade
		if room.tipo == "loja" and unit == "publico" and not room.has("barrado"):
			room.barrado = {"sup": profile.azulejo[seed_v % profile.azulejo.size()], "altura": 0.56}
			continue
		if unit == "comum" and room.tipo == "hall" and not room.has("barrado"):
			room.barrado = {"sup": cfg.faixas.hall, "altura": 1.06}
			continue
		if not plan.familias.has(unit):
			continue
		var changes: Array = plan.familias[unit].get("reformas", [])
		if "em_obra" in changes:
			continue
		if not tones.has(unit):
			tones[unit] = hash(Vector2i(seed_v, hash(unit))) & 0x7fffffff
		var k: int = tones[unit]
		match room.tipo:
			"sala", "sala_jantar", "corredor":
				if "pintura_nova" not in changes:
					room.parede = profile.parede[k % profile.parede.size()]
				if room.tipo != "sala" or "piso_novo_sala" not in changes:
					room.piso = profile.piso[(k / 7) % profile.piso.size()]
			"cozinha", "lavanderia":
				var top := float(room.get("barrado", {}).get("altura", 1.5))
				room.barrado = {"sup": profile.azulejo[(k / 13) % profile.azulejo.size()], "altura": top}
			"quarto", "quarto_casal", "quarto_idoso":
				if profile.estilo in ["remo", "trelica", "marina", "serra"]:
					room.piso = profile.piso[(k / 7) % profile.piso.size()]
	_textiles(plan, profile.tecido, tones)


static func _textiles(plan: Dictionary, fabrics: Array, tones: Dictionary) -> void:
	# Só muda o índice de material da peça que a família já possui. Não substitui
	# móveis, lembranças pessoais, nem altera a passada entre eles.
	for item: Dictionary in plan.mobilia_extra:
		if not cfg.tecidos.has(item.obj):
			continue
		var floor_rows: Array = plan.andares[int(item.andar)]
		var x := floori(item.at[0])
		var z := floori(item.at[1])
		if z < 0 or z >= floor_rows.size() or x < 0 or x >= floor_rows[z].length():
			continue
		var room: Dictionary = plan.comodos.get(floor_rows[z][x], {})
		var unit: String = room.get("unidade", "")
		if not tones.has(unit) or room.get("externo", false):
			continue
		var k: int = tones[unit]
		var slot: String = cfg.tecidos[item.obj]
		var options: Array = Furnisher._objs.get(item.obj, {}).get("cores", {}).get(slot, [])
		var palette: Array = cfg.redes if slot == "$tecido" else fabrics
		var variant := options.find(palette[k % palette.size()])
		if variant >= 0:
			item["var"] = variant
