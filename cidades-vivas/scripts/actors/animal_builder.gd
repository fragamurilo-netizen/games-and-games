class_name AnimalBuilder
extends RefCounted
## Corpo dos bichos do mapa (data/animais.json), montado com MeshBatch a partir das medidas da
## espécie: quadrúpede (capivara, veado, tatu, quati, onça, anta, javali, boi, cachorro...), jacaré
## e ave (galinha, garça, urubu, arara). Cada parte que mexe é um nó próprio, com o pivô na junta:
## pernas (no quadril e no ombro), cabeça com pescoço, rabo e asas. A animação (Animal) gira
## esses nós e o shader flexiona os joelhos da passada. Cor por vértice: pelagem, ventre mais claro, pintas, rosetas, manchas e placas.

static var _mat: Material
static var _cache: Dictionary = {}     # espécie + variante -> Dictionary de malhas


static func material() -> Material:
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.88
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.6
		_mat = m
	return _mat


static func instantiate(sp_id: String, variant: int) -> Node3D:
	var d: Dictionary = (DB.animals.get("especies", {}) as Dictionary).get(sp_id, {})
	var vars: Array = d.get("variantes", [])
	var key := "%s|%d" % [sp_id, variant % maxi(vars.size(), 1)]
	if not _cache.has(key):
		var s := d.duplicate()
		if not vars.is_empty():
			s.merge(vars[variant % vars.size()], true)
		match String(s.get("corpo", "quadrupede")):
			"jacare":
				_cache[key] = _croc(s)
			"ave":
				_cache[key] = _bird(s)
			_:
				_cache[key] = _quad(s)
	var parts: Dictionary = _cache[key]
	var root := Node3D.new()
	root.name = "bicho"
	var body := MeshInstance3D.new()
	body.name = "corpo"
	body.mesh = parts["corpo"]
	root.add_child(body)
	var legs: Array = []
	for lg: Array in parts["pernas"]:
		var piv := Node3D.new()
		piv.position = lg[0]
		var mi := MeshInstance3D.new()
		mi.mesh = lg[1]
		piv.add_child(mi)
		root.add_child(piv)
		legs.append(piv)
	root.set_meta("pernas", legs)
	for nm: String in ["cabeca", "rabo", "asa_e", "asa_d"]:
		if parts.has(nm):
			var piv := Node3D.new()
			piv.name = nm
			piv.position = parts[nm][0]
			var mi := MeshInstance3D.new()
			mi.mesh = parts[nm][1]
			piv.add_child(mi)
			root.add_child(piv)
			root.set_meta(nm, piv)
	root.set_meta("altura", float(parts["altura"]))
	root.set_meta("raio", float(parts["raio"]))
	return root


static func _c(s: Dictionary, k: String, def := "#888888") -> Color:
	return Color(String(s.get(k, def)))


static func _h(v: Vector3, seed_v: int) -> float:
	var x := sin(v.x * 12.9898 + v.y * 78.233 + v.z * 37.719 + seed_v) * 43758.5453
	return x - floor(x)


# Pelos, plumas, lã e escamas com o mesmo programa e acabamentos diferentes.
static var _skins: Dictionary = {}


static func _skin(kind: String) -> ShaderMaterial:
	if not _skins.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/animal.gdshader")
		match kind:
			"ave":
				mat.set_shader_parameter("grain_scale", Vector3(116, 95, 48))
				mat.set_shader_parameter("roughness", 0.63)
				mat.set_shader_parameter("fuzz", 0.17)
			"jacare":
				mat.set_shader_parameter("grain_scale", Vector3(42, 48, 39))
				mat.set_shader_parameter("roughness", 0.54)
				mat.set_shader_parameter("fuzz", 0.0)
			"la":
				mat.set_shader_parameter("grain_scale", Vector3(60, 63, 55))
				mat.set_shader_parameter("fuzz", 0.44)
		_skins[kind] = mat
	return _skins[kind]


# Seções de uma peça, de trás para a frente. Cada fila contém Z, centro Y,
# raios X e Y, cor e opcionalmente cor da parte inferior. A base orienta a peça.
static func _profile(b: MeshBatch, m: Material, origin: Vector3, sections: Array, n: int, axis := Basis.IDENTITY) -> void:
	var rings: Array = []
	var tints: Array = []
	for row: Array in sections:
		var ring := PackedVector3Array()
		var colors := PackedColorArray()
		var upper: Color = row[4]
		var lower: Color = row[5] if row.size() > 5 else upper.darkened(0.09)
		for j in n:
			var angle := TAU * j / n
			var p := Vector3(cos(angle) * row[2], row[1] + sin(angle) * row[3], row[0])
			ring.append(origin + axis * p)
			colors.append(upper.lerp(lower, smoothstep(0.0, 0.8, -sin(angle))))
		rings.append(ring)
		tints.append(colors)
	b.loft(rings, m, true, true, sections.back()[4], tints)


static func _eye(b: MeshBatch, m: Material, at: Vector3, normal: Vector3, r: float, iris: Color, pupil_height := 0.63) -> void:
	var axis := Basis(Vector3.UP, atan2(normal.x, normal.z))
	var dark := Color(0.055, 0.038, 0.035, 0.08)
	b.sphere(Transform3D(axis, at), Vector3(1.24, 1.03, 0.57) * r, m, dark, 4, 8)
	b.sphere(Transform3D(axis, at + normal * r * 0.29), Vector3(0.98, 0.82, 0.42) * r, m, Color(iris, 0.18), 4, 8)
	b.sphere(Transform3D(axis, at + normal * r * 0.55), Vector3(0.76, pupil_height, 0.29) * r, m, dark, 4, 8)
	b.sphere(Transform3D(axis, at + (normal * 0.79 + Vector3.UP * 0.28) * r), Vector3.ONE * r * 0.16, m, Color(0.94, 0.91, 0.83, 0.0), 3, 5)


static func _radii(values: PackedFloat32Array, scale: float) -> PackedFloat32Array:
	for i in values.size():
		values[i] *= scale
	return values


# ------------------------------------------------------------------ quadrúpede

static func _quad(s: Dictionary) -> Dictionary:
	var m := _skin("la" if s.get("la", false) else s.get("corpo", "quadrupede"))
	var comp: float = s.get("comp", 1.0)
	var alt: float = s.get("alt", 0.6)
	var perna: float = s.get("perna", alt * 0.45)
	var gordo: float = s.get("gordo", 1.0)
	var col := _c(s, "cor")
	var col_b := _c(s, "cor_b")
	var belly := _c(s, "ventre")
	var pat := String(s.get("padrao", "liso"))
	var ry := maxf((alt - perna) * 0.565 * gordo, comp * 0.113)
	var rx := ry * 0.805
	var rz := comp * 0.432
	var cy := alt - ry * 0.96
	var out := {"altura": alt, "raio": maxf(rz, rx)}
	# corpo: tronco em seções (mais fino na cintura), ventre claro por baixo
	var b := MeshBatch.new()
	var rings: Array = []
	var cols: Array = []
	# Nos animais pintados, os desenhos nascem na própria pele. Isso evita
	# instanciar dezenas de pintas soltas por cima da curva do tronco.
	var wool: bool = s.get("la", false)
	var detailed := wool or pat in ["rosetas", "pintas", "tigrado", "manchas", "faixa"]
	var ns := 40 if pat == "rosetas" else (32 if detailed else 18)
	var sections := 55 if pat == "rosetas" else (41 if detailed else 19)
	for k in sections + 1:
		var t := float(k) / sections
		var z := lerpf(-rz, rz, t)
		# Costelas, flanco recolhido e anca em vez de um cilindro.
		var outline := pow(sin(lerpf(0.002, PI - 0.002, t)), 0.29)
		var waist := exp(-pow((t - 0.356) * 7.1, 2))
		var prof := outline * (1.06 - waist * (0.06 if wool else 0.137))
		var saddle := 0.108 * cos(2.0 * TAU * (t - 0.173))
		var rr := PackedVector3Array()
		var cc := PackedColorArray()
		for i in ns:
			var a := TAU * i / ns
			var under := smoothstep(0.18, 0.91, -sin(a))
			var fleece := 1.0
			if wool:
				fleece += 0.035 * sin(a * 9.0 + 1.1 * cos(t * 43.0)) * cos(t * 46.0) + 0.041 * _h(Vector3(i, k, 1), 43)
			if pat == "placas" and sin(a) > -0.26:
				fleece += 0.072 * (k % 2)
			var p := Vector3(cos(a) * rx * prof * fleece, sin(a) * ry * prof * fleece, z)
			p.y += ry * (saddle * 0.52 + under * (waist * 0.19 - t * 0.092))
			rr.append(p + Vector3(0, cy, 0))
			var c := col.lerp(belly, under)
			c = c.lerp(col_b, clampf(sin(a) - 0.6, 0.0, 1.0) * 0.6)
			match pat:
				"rosetas", "pintas":
					# Faixas deslocadas de pintas, com borda mais escura nas rosetas.
					var stripe := a * 1.44 + 0.105 * sin(14.0 * t + a * 1.43)
					var u := t * 7.0 + 0.54 * floorf(stripe) + 0.092 * sin(a * 5.0 + t * 16.0)
					var radius := Vector2(fposmod(u, 1.0) - 0.5, fposmod(stripe, 1.0) - 0.5).length()
					if sin(a) > -0.38 and (pat == "rosetas" or sin(a) < 0.77):
						if pat == "rosetas":
							var dot := smoothstep(0.083, 0.174, radius) * (1.0 - smoothstep(0.31, 0.392, radius))
							c = col.lerp(col_b, dot)
						elif radius < 0.247:
							c = col_b
				"tigrado":
					if cos(48.0 * t + 2.4 * sin(a)) > 0.41 and sin(a) > -0.27:
						c = col_b
				"colar":
					if absf(t - 0.746 - sin(a) * 0.108) < 0.057:
						c = belly
				"faixa":
					var line := t + sin(a) * 0.268 - 0.637
					if absf(line) < 0.164:
						c = col_b if absf(line) < 0.096 else belly
				"manchas":
					if _h(Vector3(floor(p.x / rx * 1.7), floor(p.y / ry * 1.7), floor(t * 6.0)), 7) > 0.55:
						c = col_b
				"placas":
					c = c.darkened(0.25 * float(k % 2))
			cc.append(c.darkened(0.026 * _h(p, 17) + (0.081 * _h(p, 61) if wool else 0.0)))
		rings.append(rr)
		cols.append(cc)
	b.loft(rings, m, true, true, col, cols)
	if s.get("cupim", false):
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy + ry * 0.85, rz * 0.55)), Vector3(rx * 0.45, ry * 0.42, rz * 0.2), m, col.darkened(0.08), 6, 10)
	if s.get("crina", false):
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy + ry * 0.92, rz * 0.2)), Vector3(rx * 0.18, ry * 0.25, rz * 0.7), m, col_b, 5, 8)
	out["corpo"] = b.commit()
	# Pescoço largo na cernelha, afinando até a mandíbula.
	var pesc: float = s.get("pescoco", 0.15)
	var horse: bool = s.get("casco", "") == "inteiro"
	var felino: bool = s.get("felino", false)
	var cab := float(s.get("cabeca", 0.25)) * (1.315 if horse else (1.26 if felino else 1.082))
	var foc: float = s.get("focinho", 0.12)
	var neck0 := Vector3(0, cy + ry * 0.214, rz * 0.644)
	var hb := MeshBatch.new()
	var horned := s.has("chifre")
	var long_nose := pat == "faixa"
	var snout := String(s.get("focinho_tipo", ""))
	var mane: bool = s.get("crina", false)
	var droop := 0.47 if horned or long_nose else 0.235
	var head_c := Vector3(0, pesc * 0.927 + cab * 0.18, pesc * 0.42 + cab * 0.539 + rz * 0.237)
	if felino:
		head_c.y *= 0.90
		head_c.z *= 0.675
	if horse:
		head_c.z *= 0.897
		droop = 0.98
	if long_nose:
		head_c.y *= 0.36
	var tilt := Basis(Vector3.RIGHT, -atan2(head_c.y, head_c.z))
	var reach := head_c.length()
	var neck_w := minf(ry * 0.56, cab * 0.365 if felino else cab * 0.41)
	var throat := belly.lerp(col, 0.49)
	_profile(hb, m, Vector3.ZERO, [
		[-reach * 0.339, -ry * 0.074, ry * 0.386, ry * 0.466, col, throat],
		[0.0, -ry * 0.12, ry * 0.59, ry * 0.708, col, throat],
		[reach * 0.249, -ry * 0.142, neck_w * 1.413, neck_w * 1.495, col, throat],
		[reach * 0.46, -ry * 0.048, neck_w * 1.115, neck_w * 1.258, col, throat],
		[reach * 0.7, 0.0, neck_w, neck_w * 1.18, col, throat],
		[reach, 0.0, neck_w * 0.75, neck_w, col, throat]
	], 12, tilt)
	if mane:
		hb.tube(PackedVector3Array([tilt * Vector3(0, ry * 0.54, -reach * 0.17),
			tilt * Vector3(0, neck_w * 1.25, reach * 0.35), head_c + Vector3(0, cab * 0.21, -cab * 0.24)]),
			PackedFloat32Array([neck_w * 0.36, neck_w * 0.24, neck_w * 0.18]), m, col_b, 7)
	var ink := Color(0.105, 0.079, 0.077, 0.22)
	var brow := col.lerp(col_b, 0.27)
	var face := col.lerp(col_b, 0.59) if s.get("la", false) else col
	var muzzle := face.lerp(throat, 0.51 if felino else 0.21)
	if s.get("meias", false) or long_nose or s.get("cauda", "") == "crina":
		muzzle = col_b
	var cheek := cab * (0.444 if felino else 0.377)
	var bridge := cab * (0.32 if felino else 0.39)
	var end := bridge + foc
	var drop := foc * droop + cab * (0.16 if horned else 0.094)
	if snout == "tromba":
		drop += cab * 0.321
	var width := cab * (0.245 if felino or horned or s.get("presa_dente", false) else 0.18)
	if long_nose:
		width = cab * 0.078
	elif snout == "largo":
		width = cab * 0.273
	elif snout == "tromba":
		width = cab * 0.139
	var depth := width * (0.85 if felino else 0.93)
	var chin := throat.lerp(muzzle, 0.48)
	_profile(hb, m, head_c, [
		[-cab * 0.47, 0.0, cheek * 0.43, cab * 0.21, face],
		[-cab * 0.28, cab * 0.034, cheek * 0.91, cab * 0.361, face, throat],
		[-cab * 0.045, 0.0, cheek, cab * 0.424, face, throat],
		[cab * 0.163, 0.0, cheek * 0.96, cab * 0.386, face, throat],
		[bridge * 0.82, -cab * 0.052, cheek * 0.79, cab * 0.318, face, chin],
		[bridge + foc * 0.22, -drop * 0.58, lerpf(cheek, width, 0.77), lerpf(cab * 0.27, depth, 0.42), muzzle, chin],
		[end - foc * 0.185, -drop * 0.91, width * 1.065, depth * 1.08, muzzle, chin],
		[end, -drop, width * 0.836, depth * 0.84, muzzle, chin]
	], 14)
	var nose := head_c + Vector3(0, -drop + depth * 0.21, end)
	var tip_size := Vector3(width * 0.821, depth * 0.531, width * 0.47)
	var leather := ink
	if not snout.is_empty():
		tip_size = Vector3(width, depth * (1.04 if snout == "disco" else 0.795), width * 0.394)
		leather = Color(ink.lerp(col_b, 0.69 if snout == "disco" else 0.348), 0.37)
		for side: float in [-1.0, 1.0]:
			var hole := nose + Vector3(side * width * 0.464, depth * 0.032, width * 0.31)
			hb.sphere(Transform3D(Basis(Vector3.FORWARD, side * 0.37), hole), Vector3(0.161, 0.238, 0.107) * width, m, ink, 4, 7)
	hb.sphere(Transform3D(Basis(Vector3.RIGHT, droop), nose), tip_size, m, leather, 6, 10)
	if s.get("barba", false):
		var jaw := head_c + Vector3(0, -cab * 0.286, bridge)
		hb.tube(PackedVector3Array([jaw, jaw + Vector3(0, -cab * 0.273, -cab * 0.042), jaw + Vector3(0, -cab * 0.691, -cab * 0.153)]),
			PackedFloat32Array([cab * 0.157, cab * 0.131, cab * 0.014]), m, col_b, 7)
	for sx: float in [-1.0, 1.0]:
		var eye_dir := Vector3(sx * (0.61 if felino else 0.879), 0, 0.541).normalized()
		var eye := head_c + Vector3(sx * cheek * (0.683 if felino else 0.861), cab * 0.093, cab * (0.279 if felino else 0.213))
		if pat == "rosetas":
			for i in 4:
				var spot := head_c + Vector3(sx * cheek * (0.958 - 0.062 * (i % 2)), cab * (-0.067 + 0.127 * (i % 2)), cab * (0.018 - 0.159 * (i / 2)))
				hb.sphere(Transform3D(Basis.IDENTITY, spot), Vector3.ONE * cab * 0.051, m, col_b, 3, 6)
		var iris := Color("b6a059") if felino else Color("885331")
		_eye(hb, m, eye, eye_dir, cab * (0.084 if felino else 0.066), iris, 0.248 if horned else 0.63)
		var brow_pos := eye + Vector3(-sx * cab * 0.027, cab * 0.084, -cab * 0.018)
		hb.sphere(Transform3D(Basis(Vector3.UP, sx * 0.83), brow_pos), Vector3(0.13, 0.046, 0.059) * cab, m, brow, 4, 7)
		var lip := head_c + Vector3(sx * width, -drop * 0.91 - depth * 0.317, end - foc * 0.185)
		hb.tube(PackedVector3Array([lip + Vector3(sx * width * 0.08, depth * 0.196, -foc * 0.153),
			lip, nose + Vector3(sx * width * 0.75, -depth * 0.651, 0.0), nose + Vector3(0, -depth * 0.661, width * 0.035)]),
			_radii([0.009, 0.041, 0.051, 0.036], width), m, ink, 4)
		if s.get("presa_dente", false):
			hb.tube(PackedVector3Array([lip, lip + Vector3(sx * width * 0.341, depth * 0.422, width * 0.092),
				lip + Vector3(sx * width * 0.39, depth * 0.863, -width * 0.198)]),
				_radii([0.173, 0.117, 0.008], width), m, Color("eee8d8"), 6)
		var ear := float(s.get("orelha", 0.06)) * (1.32 if felino else 1.112)
		var base := head_c + Vector3(sx * cheek * 0.722, cab * 0.291, -cab * 0.128)
		var style: String = s.get("estilo_orelha", "")
		var pointed := style == "ponta"
		var hanging := style == "caida"
		var angle := 2.13 if hanging else (1.247 if horned else 0.358)
		var ear_axis := Basis(Vector3.FORWARD, sx * angle) * Basis(Vector3.RIGHT, -1.78) * Basis(Vector3.BACK, sx * 0.709)
		var ew := ear * (0.257 if s.get("salta", false) else 0.393)
		var inner := Color("a87263").lerp(belly, 0.482)
		var rim := col.lerp(col_b, 0.637)
		_profile(hb, m, base, [
			[-ear * 0.129, 0.0, ew * 0.72, ew * 0.52, col],
			[ear * 0.266, 0.0, ew, ew * 0.512, rim, inner],
			[ear * 0.62, ew * 0.12, ew * (0.637 if pointed else 1.031), ew * 0.413, rim, inner],
			[ear * 0.87, ew * 0.229, ew * (0.347 if pointed else 0.811), ew * 0.27, rim, inner],
			[ear, ew * 0.34, ew * (0.036 if pointed else 0.339), ew * 0.092, rim]
		], 8, ear_axis)
		if horned:
			var ch: float = s["chifre"]
			var start := head_c + Vector3(sx * cab * 0.184, cab * 0.293, -cab * 0.1)
			var wide: bool = s.get("cauda", "") == "pincel"
			var bend := Vector3(sx * (0.884 if wide else 0.316), 0.27 if wide else 0.676, -0.236)
			var tip := Vector3(sx * (0.934 if wide else 0.427), 0.831, -0.45 if wide else -0.621)
			var bone := Color("d9cfb8") if wide else Color("92785d")
			hb.tube(PackedVector3Array([start, start + bend * ch * 0.595, start + bend * ch,
				start + bend.lerp(tip, 0.534) * ch + Vector3.UP * ch * 0.053, start + tip * ch]),
				_radii([0.184, 0.156, 0.113, 0.069, 0.011], ch),
				m, bone, 8, PackedColorArray([bone.darkened(0.51), bone.darkened(0.2), bone, bone, bone.darkened(0.48)]))
	out["cabeca"] = [neck0, hb.commit()]
	# rabo (pivô na garupa)
	var rab: float = s.get("rabo", 0.2)
	var tb := MeshBatch.new()
	var tp := PackedVector3Array()
	var tr := PackedFloat32Array()
	var tc := PackedColorArray()
	var tail_kind := String(s.get("cauda", ""))
	for k in 9:
		var t := k / 8.0
		var point := Vector3(0, -minf(cy * 0.91, rab * 0.693) * t * t, -rab * t)
		var radius := lerpf(maxf(ry * 0.14, 0.019), 0.011, t)
		var tint := col
		if pat == "rabo_listrado" or tail_kind == "erguida":
			point = rab * Vector3(0, t * 0.9, -sin(t * PI * 0.72) * 0.37)
		if pat in ["rabo_listrado", "tigrado", "rosetas"] and k % 2 == 1:
			tint = col_b
		match tail_kind:
			"pluma", "bandeira":
				radius += sin(t * PI) * ry * (0.668 if tail_kind == "bandeira" else 0.359)
				tint = col_b if tail_kind == "bandeira" else (belly if t >= 0.79 else col)
			"forte":
				radius = lerpf(ry * 0.54, 0.009, t)
			"pincel":
				point = rab * Vector3(0, -t, -0.243 * sin(t * 1.818))
				radius = ry * (0.042 + 0.045 * (1.0 - t) + 0.079 * exp(-pow(14.0 * (t - 0.872), 2)))
				tint = col_b if t >= 0.72 else col
			"crina":
				point = Vector3(0, -rab * t, -sin(t * 2.1) * rab * 0.361)
				tint = col_b
				radius = ry * (0.124 + sin(t * PI) * 0.126)
		tp.append(point)
		tr.append(radius)
		tc.append(tint)
	if rab > 0.03:
		tr[-1] *= 0.22
		tb.tube(tp, tr, m, col, 10, tc)
		if tail_kind == "bandeira":
			# Pelos longos da cauda do tamanduá pendem em mechas.
			for k in range(1, 8):
				var start := tp[k]
				var lock := Vector3(0, -minf(ry * 1.11, cy + start.y + ry * 0.187), -rab * 0.185)
				tb.tube(PackedVector3Array([start, start + lock * 0.524, start + lock]),
					_radii([0.411, 0.325, 0.047], tr[k]), m, col_b.lightened(0.029 * (k % 3)), 6)
	else:
		tb.sphere(Transform3D.IDENTITY, Vector3(0.03, 0.03, 0.03), m, col, 3, 6)
	out["rabo"] = [Vector3(0, cy + ry * 0.35, -rz * 0.95), tb.commit()]
	# O ombro envolve o peito e o quadril envolve a garupa. A diferença
	# entre cotovelo e jarrete aparece até na contraluz.
	var legs: Array = []
	for front: bool in [true, false]:
		var height := cy + ry * (0.01 if front else 0.12)
		var joint_z := rz * (0.59 if front else -0.61)
		var limb := _limb(s, m, height, ry, front)
		for side: float in [-1.0, 1.0]:
			legs.append([Vector3(side * rx * 0.59, height, joint_z), limb])
	out["pernas"] = legs
	return out


static func _limb(s: Dictionary, m: Material, height: float, ry: float, front: bool) -> ArrayMesh:
	var b := MeshBatch.new()
	var col := _c(s, "cor")
	var dark := _c(s, "cor_b")
	var socks := dark if s.get("meias", false) or s.get("la", false) else col.darkened(0.13)
	var hoof := String(s.get("casco", ""))
	var hooves := not hoof.is_empty()
	var width := minf(ry * (0.35 if front else 0.4), height * 0.245)
	var ankle := (0.36 if hooves else 0.43) * width
	var foot := minf(width * 0.64, height * 0.145)
	var h := height - foot
	var bend := minf(h * 0.154, width * 1.42)
	var elbow := bend * (-0.43 if front else 0.8)
	var hock := bend * (0.12 if front else -0.77)
	var sole := socks.darkened(0.2)
	# A seção é transversal ao eixo vertical da pata. Os dois membros
	# de cada par reutilizam a mesma malha, cada um com sua própria fase.
	_profile(b, m, Vector3.ZERO, [
		[-ry * 0.59, 0.0, width * 0.22, width * 0.26, col],
		[-ry * 0.33, 0.0, width * 0.87, width * 1.23, col],
		[0.0, 0.0, width, width * 1.54, col],
		[h * 0.19, elbow * 0.4, width * 0.92, width * 1.39, col],
		[h * 0.38, elbow, width * 0.73, width * 1.09, col],
		[h * 0.54, lerpf(elbow, hock, 0.53), width * 0.53, width * 0.78, col.lerp(socks, 0.46)],
		[h * 0.67, hock, ankle * 1.2, ankle * 1.53, socks],
		[h * 0.79, hock * 0.61, ankle * 0.85, ankle, socks],
		[h * 0.93, -ankle * 0.24, ankle * 1.11, ankle * 1.29, socks],
		[h + foot * 0.5, ankle * 0.25, foot * 0.79, foot, sole]
	], 9, Basis(Vector3.RIGHT, PI * 0.5))
	var toes := 2 if hooves else 3
	if hoof == "inteiro":
		toes = 1
	elif hoof == "tres_dedos":
		toes = 4 if front else 3
	var tip := Color("322923").lerp(sole, 0.16) if hooves else sole
	var spread := (0.95 if hooves else 1.07) * foot
	for i in toes:
		var x := spread * (float(i * 2 + 1) / toes - 1.0)
		var toe := Vector3(x, -height, foot * 0.38)
		var reach := foot * (1.18 if hooves else 1.47 - 0.28 * absf(x) / foot)
		var radius := spread / toes
		_profile(b, m, toe, [
			[-foot * 0.87, foot * 0.42, radius * 0.72, foot * 0.34, tip],
			[0.0, foot * 0.52, radius, foot * 0.52, tip],
			[reach * 0.7, foot * 0.42, radius * 0.99, foot * 0.42, tip],
			[reach, foot * 0.26, radius * 0.66, foot * 0.25, tip.darkened(0.09)]
		], 6)
	return b.commit()


# ------------------------------------------------------------------ jacaré

static func _croc(s: Dictionary) -> Dictionary:
	var m := _skin("jacare")
	var comp: float = s.get("comp", 2.2)
	var alt: float = s.get("alt", 0.3)
	var col := _c(s, "cor")
	var col_b := _c(s, "cor_b")
	var belly := _c(s, "ventre")
	var rz := comp * 0.28
	var rx := alt * 0.95
	var ry := alt * 0.42
	var cy := alt * 0.55
	var b := MeshBatch.new()
	var rings: Array = []
	var cols: Array = []
	for k in 9:
		var t := float(k) / 8.0
		var z := lerpf(-rz, rz, t)
		var prof := 0.75 + 0.25 * sin(t * PI)
		var rr := PackedVector3Array()
		var cc := PackedColorArray()
		for i in 10:
			var a := TAU * i / 10
			rr.append(Vector3(cos(a) * rx * prof, sin(a) * ry * prof + cy, z))
			cc.append(col.lerp(belly, clampf(-sin(a) * 1.5, 0.0, 1.0)).darkened(0.15 * float((k + i) % 2)))
		rings.append(rr)
		cols.append(cc)
	b.loft(rings, m, true, true, col, cols)
	# Osteodermos em fileiras no dorso, mais altos nas duas cristas.
	for k in 10:
		var t := (k + 0.5) / 10.0
		var thickness := 0.75 + 0.25 * sin(t * PI)
		for j in range(-2, 3):
			var u := j * 0.255
			var top := Vector3(rx * u, cy + ry * sqrt(thickness * thickness - u * u) * 0.922, lerpf(-rz, rz, t))
			var size := Vector3(rx * 0.128, ry * (0.22 if abs(j) == 1 else 0.14), rz * 0.107)
			b.sphere(Transform3D(Basis(Vector3.RIGHT, 0.116), top), size, m, col_b.lerp(col, 0.16 * ((k + j) % 3)), 3, 6)
	var out := {"corpo": b.commit(), "altura": alt, "raio": comp * 0.5}
	var cab: float = s.get("cabeca", 0.45)
	var hb := MeshBatch.new()
	# Maxila e mandíbula planas, com narinas na ponta do focinho.
	_profile(hb, m, Vector3.ZERO, [
		[-cab * 0.24, 0.0, rx * 0.684, ry * 0.72, col, belly],
		[cab * 0.21, 0.012, rx * 0.671, ry * 0.67, col, belly],
		[cab * 0.392, ry * 0.16, rx * 0.561, ry * 0.561, col],
		[cab * 0.642, ry * 0.043, rx * 0.386, ry * 0.341, col],
		[cab * 0.922, ry * 0.012, rx * 0.315, ry * 0.296, col],
		[cab * 1.15, ry * 0.016, rx * 0.321, ry * 0.303, col],
		[cab * 1.24, ry * 0.04, rx * 0.152, ry * 0.206, col]
	], 14)
	_profile(hb, m, Vector3.DOWN * ry * 0.387, [
		[0.0, 0.0, rx * 0.601, ry * 0.4, col_b, belly],
		[cab * 0.34, 0.0, rx * 0.534, ry * 0.271, col_b, belly],
		[cab * 0.721, 0.0, rx * 0.354, ry * 0.193, col_b, belly],
		[cab * 1.1, 0.0, rx * 0.311, ry * 0.175, col_b, belly],
		[cab * 1.218, ry * 0.073, rx * 0.126, ry * 0.084, col_b, belly]
	], 12)
	for sx: float in [-1.0, 1.0]:
		var ridge := Vector3(sx * rx * 0.292, ry * 0.577, cab * 0.351)
		hb.sphere(Transform3D(Basis.IDENTITY, ridge), Vector3(rx * 0.211, ry * 0.369, cab * 0.227), m, col_b, 5, 8)
		var eye := ridge + Vector3(sx * rx * 0.139, ry * 0.149, cab * 0.076)
		_eye(hb, m, eye, Vector3(sx * 0.911, 0.0, 0.41), ry * 0.155, Color("cfb755"))
		var nostril := Vector3(sx * rx * 0.149, ry * 0.264, cab * 1.114)
		hb.sphere(Transform3D(Basis.IDENTITY, nostril), Vector3(rx * 0.065, ry * 0.063, cab * 0.065), m, col_b.darkened(0.52), 4, 6)
		for i in 7:
			var tooth := Vector3(sx * rx * (0.303 + 0.074 * exp(-float(i) * 0.641)), -ry * 0.153, cab * (0.629 + i * 0.084))
			hb.tube(PackedVector3Array([tooth, tooth - Vector3.UP * ry * (0.263 + 0.107 * (i % 2))]),
				_radii([0.054, 0.006], ry), m, Color("ddd4ae"), 5)
	out["cabeca"] = [Vector3(0, cy, rz * 0.938), hb.commit()]
	var rab: float = s.get("rabo", 1.0)
	var tb := MeshBatch.new()
	var sections: Array = []
	for k in 14:
		var t := k / 13.0
		var depth := lerpf(ry * 0.936, ry * 0.064, t)
		var width := lerpf(rx * 0.812, rx * 0.021, sqrt(t))
		var y := -cy * 0.601 * t
		sections.append([-rab * t, y, width, depth, col, belly])
		for side: float in [-1.0, 1.0]:
			var top := Vector3(side * width * 0.276, y + depth * 0.913, -rab * t)
			tb.sphere(Transform3D(Basis(Vector3.RIGHT, 0.37), top), Vector3(width * 0.186, depth * 0.289, rab * 0.042), m, col_b, 3, 5)
	_profile(tb, m, Vector3.ZERO, sections, 10)
	out["rabo"] = [Vector3(0, cy, -rz * 0.95), tb.commit()]
	var legs: Array = []
	for zi: float in [1.0, -1.0]:
		for xi: float in [-1.0, 1.0]:
			var lb := MeshBatch.new()
			var foot := Vector3(xi * rx * 0.733, -cy + ry * 0.128, 0.06 * zi)
			var elbow := Vector3(xi * rx * 0.601, -cy * 0.31, -zi * cy * 0.583)
			lb.tube(PackedVector3Array([Vector3.ZERO, elbow, foot]), _radii([0.489, 0.391, 0.248], ry), m, col, 8)
			lb.sphere(Transform3D(Basis.IDENTITY, foot), Vector3(0.461, 0.128, 0.601) * ry, m, col, 4, 7)
			for toe in range(-2, 3):
				var tip := foot + Vector3(toe * ry * 0.297, -ry * 0.082, ry * (0.886 - 0.091 * abs(toe)))
				lb.tube(PackedVector3Array([foot, foot.lerp(tip, 0.691), tip]), _radii([0.132, 0.078, 0.009], ry), m, col_b, 5)
			legs.append([Vector3(xi * rx * 0.753, cy, zi * rz * 0.589), lb.commit()])
	out["pernas"] = legs
	return out


# ------------------------------------------------------------------ ave

static func _bird(s: Dictionary) -> Dictionary:
	var m := _skin("ave")
	var comp: float = s.get("comp", 0.4)
	var alt: float = s.get("alt", 0.4)
	var col := _c(s, "cor")
	var col_b := _c(s, "cor_b")
	var belly := _c(s, "ventre")
	var beak := _c(s, "bico", "#e0b040")
	var perna: float = s.get("perna", alt * 0.35)
	var pesc: float = s.get("pescoco", alt * 0.2)
	var span: float = s.get("envergadura", comp * 1.6)
	var rz := comp * 0.419
	var ry := comp * 0.239
	var rx := comp * 0.203
	var cy := perna + ry * 0.855
	var b := MeshBatch.new()
	var beak_style: String = s.get("formato_bico", "")
	var toucan := beak_style == "tucano"
	var macaw: bool = s.get("face_nua", false)
	var wader := pesc > comp * 0.415
	var hen: bool = s.get("crista", false)
	var chest := col if toucan else belly
	_profile(b, m, Vector3(0, cy, 0), [
		[-rz, 0.0, rx * 0.24, ry * 0.18, col_b, col],
		[-rz * 0.75, -ry * 0.16, rx * 0.626, ry * 0.46, col, chest],
		[-rz * 0.38, -ry * 0.09, rx * 0.887, ry * 0.793, col, chest],
		[0.0, 0.0, rx, ry * 0.94, col, chest],
		[rz * 0.35, ry * 0.144, rx * 0.986, ry, col, chest],
		[rz * 0.66, ry * 0.346, rx * 0.813, ry * 0.847, chest, chest],
		[rz * 0.896, ry * 0.481, rx * 0.466, ry * 0.527, chest],
		[rz * 0.96, ry * 0.5, rx * 0.264, ry * 0.276, chest]
	], 16)
	# Retrizes em leque. As centrais da arara passam bem além das laterais.
	var tail: float = s.get("rabo", comp * 0.3)
	var base_tail := Vector3(0, cy + ry * 0.016, -rz * 0.668)
	for i in range(-3, 4):
		var u := i / 3.0
		var tip := Vector3(u * rx * (0.465 if macaw else 0.717), ry * (0.135 - 0.119 * absf(u)), -rz + tail * (-1.0 + absf(u) * (0.431 if macaw else 0.119)))
		tip.y += cy + tail * (0.976 if hen else -0.218)
		_feather(b, m, base_tail + Vector3.RIGHT * rx * 0.261 * u, tip, rx * 0.342, col, col_b if not hen else col.darkened(0.28))
	var out := {"corpo": b.commit(), "altura": alt, "raio": comp * 0.5}
	var hb := MeshBatch.new()
	var head := Vector3(0, pesc * 0.93, pesc * 0.26 + rz * 0.187)
	var hr := rx * (0.519 if wader else 0.733)
	var neck := rx * (0.316 if wader else 0.57)
	var throat := belly if macaw or toucan else col
	hb.tube(PackedVector3Array([Vector3(0, -ry * 0.26, -rz * 0.103),
		Vector3(0, pesc * 0.216, head.z * 0.257), Vector3(0, pesc * 0.321, head.z * 0.31),
		Vector3(0, pesc * 0.543, head.z * (-0.059 if wader else 0.516)),
		Vector3(0, pesc * 0.684, head.z * (0.003 if wader else 0.636)),
		Vector3(0, pesc * 0.795, head.z * (0.226 if wader else 0.793)),
		head - Vector3(0, hr * 0.231, hr * 0.428), head]),
		_radii([1.4, 1.114, 1.0, 0.89, 0.858, 0.831, 0.868, 0.786], neck), m, col, 10)
	var crown := _c(s, "coroa") if s.has("coroa") else col
	_profile(hb, m, head, [
		[-hr * 1.1, -hr * 0.15, hr * 0.381, hr * 0.521, col],
		[-hr * 0.64, 0.0, hr * 0.83, hr * 0.891, crown, col],
		[-hr * 0.19, 0.0, hr * 0.968, hr * 1.035, crown, throat],
		[hr * 0.34, 0.0, hr * 0.931, hr * 0.938, crown, throat],
		[hr * 0.815, -hr * 0.079, hr * 0.587, hr * 0.616, col, throat]
	], 14)
	if macaw or toucan:
		_profile(hb, m, head, [
			[-hr * 0.231, hr * 0.129, hr * 0.717, hr * 0.634, throat],
			[hr * 0.32, hr * 0.124, hr * 0.889, hr * 0.76, throat],
			[hr * 0.717, hr * 0.082, hr * 0.822, hr * 0.715, throat],
			[hr * 1.176, -hr * 0.094, hr * 0.75, hr * 0.613, throat],
			[hr * 1.682, -hr * 0.269, hr * 0.621, hr * 0.424, throat]
		], 12, Basis(Vector3.RIGHT, PI * 0.5))
	if s.get("penacho", false) or hen:
		for i in 4:
			var root := head + Vector3(0, hr * 0.831, hr * (0.36 - i * 0.242))
			var tip := root + Vector3(0, hr * (0.58 + sin(float(i)) * 0.192), -hr * (0.112 if hen else 0.92))
			hb.tube(PackedVector3Array([root, root.lerp(tip, 0.61), tip]), _radii([0.141, 0.16, 0.027], hr), m, col_b if hen else crown, 6)
	if hen:
		hb.sphere(Transform3D(Basis.IDENTITY, head + Vector3(0, -hr * 0.836, hr * 0.566)), Vector3(0.216, 0.421, 0.3) * hr, m, col_b, 5, 7)
	var start := head + Vector3(0, -hr * 0.053, hr * 0.637)
	var ink := Color(0.08, 0.069, 0.09, 0.32)
	if toucan or beak_style == "curvo":
		var length := comp * (0.496 if toucan else 0.161)
		var height := hr * (0.741 if toucan else 0.561)
		var end := ink if toucan else beak.darkened(0.278)
		_profile(hb, m, start, [
			[0.0, 0.0, hr * 0.57, height * 0.746, ink],
			[length * 0.087, 0.0, hr * 0.59, height, beak, beak.darkened(0.261)],
			[length * 0.411, height * 0.1, hr * 0.521, height * 0.988, beak.lightened(0.097), beak.darkened(0.327)],
			[length * 0.723, 0.0, hr * 0.428, height * 0.793, beak, beak.darkened(0.323)],
			[length * 0.869, -height * 0.233, hr * 0.281, height * 0.597, end],
			[length, -height * 0.72, hr * 0.13, height * 0.302, end],
			[length * 0.949, -height * 1.246, hr * 0.031, height * 0.076, end]
		], 12)
		for side: float in [-1.0, 1.0]:
			hb.tube(PackedVector3Array([start + Vector3(side * hr * 0.572, -height * 0.225, length * 0.047),
				start + Vector3(side * hr * 0.508, -height * 0.115, length * 0.426),
				start + Vector3(side * hr * 0.416, -height * 0.172, length * 0.721),
				start + Vector3(side * hr * 0.174, -height * 0.614, length * 0.955)]), _radii([0.025, 0.048, 0.042, 0.017], hr), m, ink, 4)
	elif beak_style == "chato":
		hb.sphere(Transform3D(Basis(Vector3.RIGHT, 0.163), start + Vector3(0, -hr * 0.147, hr * 0.653)), Vector3(0.55, 0.171, 0.916) * hr, m, beak, 5, 10)
	else:
		var long_bill := beak_style in ["longo", "colher"]
		var length := comp * (0.394 if long_bill or pesc > 0.41 else 0.152)
		var tip := start + Vector3(0, -hr * (1.121 if long_bill else 0.346), length)
		hb.tube(PackedVector3Array([start, start + Vector3(0, -hr * 0.082, length * 0.646), tip]),
			_radii([0.32, 0.157, 0.018], hr), m, beak, 8)
		if beak_style == "colher":
			hb.sphere(Transform3D(Basis(Vector3.RIGHT, 0.316), tip), Vector3(0.46, 0.096, 0.861) * hr, m, beak, 4, 8)
	for sx: float in [-1.0, 1.0]:
		var eye := head + Vector3(sx * 0.889, 0.114, 0.339) * hr
		var normal := Vector3(sx * 0.951, 0, 0.31)
		if macaw or toucan:
			var patch := Color("f1eae0") if macaw else Color("ee9b29")
			hb.sphere(Transform3D(Basis(Vector3.UP, sx * -0.259), eye - normal * hr * 0.069), Vector3(0.133, 0.448, 0.498) * hr, m, patch, 6, 10)
			eye += normal * hr * 0.075
		_eye(hb, m, eye, normal, hr * 0.175, Color("3f7182") if toucan else Color("e0ac52"))
	out["cabeca"] = [Vector3(0, cy + ry * 0.615, rz * 0.597), hb.commit()]
	for nm: String in ["asa_e", "asa_d"]:
		var sx := 1.0 if nm == "asa_e" else -1.0
		var wb := MeshBatch.new()
		var half := span * 0.5 - rx * 0.788
		var wing := col_b if s.has("envergadura") else col.darkened(0.08)
		var tips := _c(s, "ponta_asa") if s.has("ponta_asa") else wing.darkened(0.182)
		_profile(wb, m, Vector3.ZERO, [
			[-half * 0.163, 0.0, rz * 0.056, ry * 0.069, col],
			[-half * 0.071, 0.0, rz * 0.306, ry * 0.228, col],
			[half * 0.134, 0.0, rz * 0.472, ry * 0.249, col],
			[half * 0.389, 0.0, rz * 0.531, ry * 0.191, col.lerp(wing, 0.46)],
			[half * 0.646, 0.0, rz * 0.394, ry * 0.106, wing],
			[half * 0.825, 0.0, rz * 0.079, ry * 0.054, tips]
		], 12, Basis(Vector3.UP, sx * PI * 0.5))
		for i in 9:
			var u := i / 8.0
			var base := Vector3(sx * half * (0.536 - 0.422 * u), -ry * (0.081 + u * 0.083), rz * (0.348 - 0.621 * u))
			var tip := Vector3(sx * half * (1.0 - 0.686 * u * u), ry * (0.043 - u * 0.249), rz * (0.224 - 0.936 * sin(u * 1.576)))
			_feather(wb, m, base, tip, rz * (0.139 + 0.04 * u), wing, tips.lerp(wing, u * 0.582))
		out[nm] = [Vector3(sx * rx * 0.788, cy + ry * 0.226, rz * 0.412), wb.commit()]
	var legs: Array = []
	var size := minf(comp * 0.018, perna * 0.089)
	var shank := beak.darkened(0.217)
	for sx: float in [-1.0, 1.0]:
		var lb := MeshBatch.new()
		var ankle := Vector3(0, size - perna, comp * 0.021)
		var knee := Vector3(0, -perna * 0.469, -perna * 0.168)
		lb.tube(PackedVector3Array([Vector3.UP * ry * 0.414, Vector3.ZERO, knee, ankle]),
			_radii([2.341, 1.46, 0.814, 0.734], size), m, shank, 6, PackedColorArray([chest, chest, shank, shank]))
		if s.get("palmipes", false):
			_profile(lb, m, ankle, [
				[0.0, 0.0, size * 0.559, size * 0.419, shank],
				[size * 4.537, -size * 0.454, size * 2.116, size * 0.279, shank],
				[size * 6.563, -size * 0.571, size * 2.684, size * 0.159, shank],
			], 6)
		for k in range(-1, 3):
			var claw := Vector3(k * size * 2.89, -size * 0.674, size * (7.916 - absf(k) * 1.163)) if k != 2 else Vector3(0, -size * 0.649, -size * 3.279)
			lb.tube(PackedVector3Array([ankle, ankle + claw * 0.758, ankle + claw]), _radii([0.566, 0.338, 0.097], size), m, shank, 5)
		legs.append([Vector3(sx * rx * 0.364, perna, 0), lb.commit()])
	out["pernas"] = legs
	return out


# Penas achatadas, com curvatura no eixo e barbas que afunilam na ponta.
static func _feather(b: MeshBatch, m: Material, start: Vector3, tip: Vector3, width: float, base: Color, end: Color) -> void:
	var axis := (tip - start).normalized()
	var side := Vector3.UP.cross(axis).normalized()
	var frame := Basis(side, axis.cross(side), axis)
	var length := start.distance_to(tip)
	_profile(b, m, start, [
		[0.0, 0.0, width * 0.63, width * 0.23, base],
		[length * 0.38, width * 0.19, width, width * 0.222, base.lerp(end, 0.553)],
		[length * 0.783, width * 0.122, width * 0.744, width * 0.117, end],
		[length, 0.0, width * 0.157, width * 0.052, end.darkened(0.108)]
	], 6, frame)
