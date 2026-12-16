class_name AnimalBuilder
extends RefCounted
## Corpo dos bichos do mapa (data/animais.json), montado com MeshBatch a partir das medidas da
## espécie: quadrúpede (capivara, veado, tatu, quati, onça, anta, javali, boi, cachorro...), jacaré
## e ave (galinha, garça, urubu, arara). Cada parte que mexe é um nó próprio, com o pivô na junta:
## pernas (no quadril e no ombro), cabeça com pescoço, rabo e asas. A animação (Animal) só gira
## esses nós. Cor por vértice: pelagem, ventre mais claro, pintas, rosetas, manchas e placas.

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
	var s := d.duplicate()
	var vars: Array = d.get("variantes", [])
	if not vars.is_empty():
		s.merge(vars[variant % vars.size()], true)
	var key := "%s|%d" % [sp_id, variant % maxi(vars.size(), 1)]
	if not _cache.has(key):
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


# ------------------------------------------------------------------ quadrúpede

static func _quad(s: Dictionary) -> Dictionary:
	var m := material()
	var comp: float = s.get("comp", 1.0)
	var alt: float = s.get("alt", 0.6)
	var perna: float = s.get("perna", alt * 0.45)
	var gordo: float = s.get("gordo", 1.0)
	var col := _c(s, "cor")
	var col_b := _c(s, "cor_b")
	var belly := _c(s, "ventre")
	var pat := String(s.get("padrao", "liso"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(s.get("nome", "")) + col.to_html())
	var ry := maxf(alt - perna, alt * 0.3) * 0.5 * gordo
	var rx := ry * 0.92
	var rz := comp * 0.5
	var cy := alt - ry * 0.95
	var out := {"altura": alt, "raio": maxf(rz, rx)}
	# corpo: tronco em seções (mais fino na cintura), ventre claro por baixo
	var b := MeshBatch.new()
	var rings: Array = []
	var cols: Array = []
	var ns := 12
	for k in 9:
		var t := float(k) / 8.0
		var z := lerpf(-rz, rz, t)
		var prof := sin(lerpf(0.12, PI - 0.12, t)) * (0.9 + 0.1 * cos(t * TAU * 1.5))
		var rr := PackedVector3Array()
		var cc := PackedColorArray()
		for i in ns:
			var a := TAU * i / ns
			var p := Vector3(cos(a) * rx * prof, sin(a) * ry * prof * (1.0 + 0.08 * t), z)
			rr.append(p + Vector3(0, cy, 0))
			var under := clampf(-sin(a) * 1.4, 0.0, 1.0)
			var c := col.lerp(belly, under)
			c = c.lerp(col_b, clampf(sin(a) - 0.6, 0.0, 1.0) * 0.6)
			match pat:
				"manchas":
					if _h(Vector3(floor(p.x * 3.0), floor(p.y * 3.0), floor(z * 2.5)), 7) > 0.55:
						c = col_b
				"placas":
					c = c.darkened(0.25 * float(k % 2))
			cc.append(c)
		rings.append(rr)
		cols.append(cc)
	b.loft(rings, m, true, true, col, cols)
	if s.get("cupim", false):
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy + ry * 0.85, rz * 0.55)), Vector3(rx * 0.45, ry * 0.42, rz * 0.2), m, col.darkened(0.08), 6, 10)
	if s.get("crina", false):
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy + ry * 0.92, rz * 0.2)), Vector3(rx * 0.18, ry * 0.25, rz * 0.7), m, col_b, 5, 8)
	if pat == "rosetas":
		for k in 70:
			var a := rng.randf_range(-0.2, PI + 0.2)
			var z := rng.randf_range(-rz * 0.85, rz * 0.85)
			var prof := sin(lerpf(0.12, PI - 0.12, (z + rz) / (2.0 * rz)))
			var p := Vector3(cos(a) * rx * prof * 1.01, sin(a) * ry * prof * 1.01 + cy, z)
			var nrm := Vector3(cos(a) * ry, sin(a) * rx, 0).normalized()
			var bas := Basis(Quaternion(Vector3.UP, nrm))
			b.sphere(Transform3D(bas, p), Vector3(0.045, 0.008, 0.045) * rng.randf_range(0.8, 1.4), m, col_b, 3, 6)
	elif pat == "placas":
		# carapaça do tatu: faixas
		for k in 7:
			var z := lerpf(-rz * 0.6, rz * 0.6, k / 6.0)
			b.tube(PackedVector3Array([Vector3(-rx * 1.0, cy - ry * 0.3, z), Vector3(0, cy + ry * 1.02, z), Vector3(rx * 1.0, cy - ry * 0.3, z)]), PackedFloat32Array([0.012, 0.015, 0.012]), m, col_b, 4)
	out["corpo"] = b.commit()
	# cabeça e pescoço (pivô na base do pescoço)
	var pesc: float = s.get("pescoco", 0.15)
	var cab: float = s.get("cabeca", 0.25)
	var foc: float = s.get("focinho", 0.12)
	var neck0 := Vector3(0, cy + ry * 0.35, rz * 0.78)
	var hb := MeshBatch.new()
	var head_c := Vector3(0, pesc * 0.85 + cab * 0.15, pesc * 0.55 + cab * 0.4 + rz * 0.12)
	if pesc > 0.04:
		hb.tube(PackedVector3Array([Vector3(0, -ry * 0.15, -rz * 0.1), Vector3(0, pesc * 0.4, pesc * 0.25 + rz * 0.05), head_c - Vector3(0, cab * 0.1, cab * 0.25)]),
			PackedFloat32Array([ry * 0.62, ry * 0.42, cab * 0.32]), m, col, 10)
	var felino: bool = s.get("felino", false)
	hb.sphere(Transform3D(Basis.IDENTITY, head_c), Vector3(cab * 0.4, cab * (0.44 if felino else 0.38), cab * (0.45 if felino else 0.55)), m, col, 7, 12)
	hb.sphere(Transform3D(Basis(Vector3.RIGHT, 0.2), head_c + Vector3(0, -cab * 0.1, cab * 0.42 + foc * 0.4)), Vector3(cab * 0.24, cab * 0.2, foc * 0.6 + 0.02), m, belly.lerp(col, 0.4), 6, 10)
	hb.sphere(Transform3D(Basis.IDENTITY, head_c + Vector3(0, -cab * 0.06, cab * 0.42 + foc * 0.95)), Vector3(cab * 0.12, cab * 0.08, 0.02), m, Color(0.1, 0.08, 0.07), 4, 8)
	for sx: float in [-1.0, 1.0]:
		hb.sphere(Transform3D(Basis.IDENTITY, head_c + Vector3(sx * cab * 0.3, cab * 0.12, cab * 0.28)), Vector3(0.018, 0.018, 0.018) * (1.0 + cab), m, Color(0.05, 0.04, 0.03), 4, 6)
		var ear: float = s.get("orelha", 0.06)
		hb.sphere(Transform3D(Basis(Vector3.FORWARD, sx * 0.5), head_c + Vector3(sx * cab * 0.3, cab * 0.38, -cab * 0.05)), Vector3(ear * 0.45, ear, ear * 0.25), m, col.darkened(0.1), 4, 8)
		if s.has("chifre"):
			var ch: float = s["chifre"]
			hb.tube(PackedVector3Array([head_c + Vector3(sx * cab * 0.18, cab * 0.32, -cab * 0.1), head_c + Vector3(sx * (cab * 0.3 + ch * 0.4), cab * 0.32 + ch * 0.8, -cab * 0.15 - ch * 0.2)]),
				PackedFloat32Array([0.02 + ch * 0.1, 0.006]), m, Color("#d9cfb8") if s.has("cupim") else Color("#6a5238"), 5)
		if s.get("presa_dente", false):
			hb.tube(PackedVector3Array([head_c + Vector3(sx * cab * 0.16, -cab * 0.15, cab * 0.6), head_c + Vector3(sx * cab * 0.22, -cab * 0.02, cab * 0.72)]), PackedFloat32Array([0.012, 0.004]), m, Color("#eee8d8"), 4)
	out["cabeca"] = [neck0, hb.commit()]
	# rabo (pivô na garupa)
	var rab: float = s.get("rabo", 0.2)
	var tb := MeshBatch.new()
	var tp := PackedVector3Array()
	var tr := PackedFloat32Array()
	var tc := PackedColorArray()
	for k in 7:
		var t := k / 6.0
		tp.append(Vector3(0, -rab * 0.6 * t * t - rab * 0.1 * t, -rab * t))
		tr.append(lerpf(maxf(ry * 0.14, 0.02), 0.012, t))
		tc.append(col_b if (pat == "rabo_listrado" and k % 2 == 1) else (col_b if k == 6 else col))
	if rab > 0.03:
		tb.tube(tp, tr, m, col, 6, tc)
	else:
		tb.sphere(Transform3D.IDENTITY, Vector3(0.03, 0.03, 0.03), m, col, 3, 6)
	out["rabo"] = [Vector3(0, cy + ry * 0.35, -rz * 0.95), tb.commit()]
	# pernas (pivô no quadril / ombro); casco ou pata mais escuro
	var legs: Array = []
	var lr := maxf(ry * 0.2, 0.025)
	for zi: float in [1.0, -1.0]:
		for xi: float in [-1.0, 1.0]:
			var hip := Vector3(xi * rx * 0.6, cy - ry * 0.35, zi * rz * 0.62)
			var L := hip.y
			var lb := MeshBatch.new()
			var knee := Vector3(0, -L * 0.5, (-0.06 if zi > 0 else 0.07) * L)
			lb.tube(PackedVector3Array([Vector3(0, ry * 0.25, 0), Vector3(0, -L * 0.15, 0), knee, Vector3(0, -L + lr * 0.6, 0)]),
				PackedFloat32Array([lr * 1.7, lr * 1.25, lr * 0.85, lr * 0.75]), m, col, 7)
			lb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -L + lr * 0.5, lr * 0.3)), Vector3(lr * 0.95, lr * 0.6, lr * 1.25), m, col_b.darkened(0.35), 4, 8)
			legs.append([hip, lb.commit()])
	out["pernas"] = legs
	return out


# ------------------------------------------------------------------ jacaré

static func _croc(s: Dictionary) -> Dictionary:
	var m := material()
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
	for k in 6:
		b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, cy + ry * 0.85, lerpf(-rz * 0.8, rz * 0.8, k / 5.0))), Vector3(rx * 0.5, ry * 0.18, rz * 0.12), m, col_b, 3, 6)
	var out := {"corpo": b.commit(), "altura": alt, "raio": comp * 0.5}
	var cab: float = s.get("cabeca", 0.45)
	var hb := MeshBatch.new()
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0, cab * 0.3)), Vector3(rx * 0.55, ry * 0.55, cab * 0.4), m, col, 6, 10)
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -ry * 0.12, cab * 0.85)), Vector3(rx * 0.32, ry * 0.32, cab * 0.5), m, col.lerp(col_b, 0.3), 6, 10)
	for sx: float in [-1.0, 1.0]:
		hb.sphere(Transform3D(Basis.IDENTITY, Vector3(sx * rx * 0.3, ry * 0.4, cab * 0.4)), Vector3(0.04, 0.035, 0.04), m, Color("#b8a040"), 4, 6)
	out["cabeca"] = [Vector3(0, cy, rz * 0.95), hb.commit()]
	var rab: float = s.get("rabo", 1.0)
	var tb := MeshBatch.new()
	var tp := PackedVector3Array()
	var tr := PackedFloat32Array()
	for k in 8:
		var t := k / 7.0
		tp.append(Vector3(0, -cy * 0.4 * t, -rab * t))
		tr.append(lerpf(ry * 0.85, 0.03, t))
	tb.tube(tp, tr, m, col, 8)
	for k in 7:
		var t := k / 7.0
		tb.sphere(Transform3D(Basis.IDENTITY, tp[k] + Vector3(0, tr[k] * 0.9, 0)), Vector3(0.025, 0.05 * (1.0 - t) + 0.02, 0.06), m, col_b, 3, 5)
	out["rabo"] = [Vector3(0, cy, -rz * 0.95), tb.commit()]
	var legs: Array = []
	for zi: float in [1.0, -1.0]:
		for xi: float in [-1.0, 1.0]:
			var lb := MeshBatch.new()
			var foot := Vector3(xi * 0.22, -cy + 0.03, 0.06 * zi)
			lb.tube(PackedVector3Array([Vector3.ZERO, Vector3(xi * 0.16, -cy * 0.2, 0), foot]), PackedFloat32Array([0.06, 0.05, 0.04]), m, col, 6)
			lb.sphere(Transform3D(Basis.IDENTITY, foot + Vector3(0, -0.01, 0.04)), Vector3(0.06, 0.02, 0.08), m, col_b, 3, 6)
			legs.append([Vector3(xi * rx * 0.8, cy, zi * rz * 0.6), lb.commit()])
	out["pernas"] = legs
	return out


# ------------------------------------------------------------------ ave

static func _bird(s: Dictionary) -> Dictionary:
	var m := material()
	var comp: float = s.get("comp", 0.4)
	var alt: float = s.get("alt", 0.4)
	var col := _c(s, "cor")
	var col_b := _c(s, "cor_b")
	var belly := _c(s, "ventre")
	var beak := _c(s, "bico", "#e0b040")
	var perna: float = s.get("perna", alt * 0.35)
	var pesc: float = s.get("pescoco", alt * 0.2)
	var span: float = s.get("envergadura", comp * 1.6)
	var rz := comp * 0.42
	var ry := comp * 0.26
	var rx := comp * 0.24
	var cy := perna + ry * 0.9
	var b := MeshBatch.new()
	b.sphere(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, cy, 0)), Vector3(rx, ry, rz), m, col, 7, 12)
	b.sphere(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, cy - ry * 0.25, rz * 0.1)), Vector3(rx * 0.85, ry * 0.75, rz * 0.8), m, belly, 6, 10)
	# cauda
	var tail: float = s.get("rabo", comp * 0.3)
	b.sphere(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, cy + ry * 0.2, -rz - tail * 0.4)), Vector3(rx * 0.6, 0.02, tail * 0.6), m, col_b if s.has("envergadura") else col, 4, 8)
	var out := {"corpo": b.commit(), "altura": alt, "raio": comp * 0.5}
	# cabeça e pescoço
	var hb := MeshBatch.new()
	var head := Vector3(0, pesc, pesc * 0.35 + rz * 0.15)
	hb.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, pesc * 0.55, pesc * 0.05), head]), PackedFloat32Array([rx * 0.55, rx * 0.35, rx * 0.4]), m, col, 7)
	var hr := maxf(rx * 0.55, 0.04)
	hb.sphere(Transform3D(Basis.IDENTITY, head), Vector3(hr, hr, hr * 1.1), m, col, 6, 10)
	hb.tube(PackedVector3Array([head + Vector3(0, 0, hr * 0.7), head + Vector3(0, -hr * 0.2, hr * 0.7 + comp * (0.35 if pesc > 0.3 else 0.18))]), PackedFloat32Array([hr * 0.35, 0.004]), m, beak, 5)
	if String(s.get("nome", "")) == "Galinha":
		hb.sphere(Transform3D(Basis.IDENTITY, head + Vector3(0, hr * 0.9, 0)), Vector3(0.015, hr * 0.45, hr * 0.6), m, Color("#d02a20"), 4, 6)
		hb.sphere(Transform3D(Basis.IDENTITY, head + Vector3(0, -hr * 0.8, hr * 0.5)), Vector3(0.012, hr * 0.3, hr * 0.25), m, Color("#d02a20"), 4, 6)
	for sx: float in [-1.0, 1.0]:
		hb.sphere(Transform3D(Basis.IDENTITY, head + Vector3(sx * hr * 0.75, hr * 0.15, hr * 0.3)), Vector3(0.012, 0.012, 0.012), m, Color(0.05, 0.04, 0.03), 3, 5)
	out["cabeca"] = [Vector3(0, cy + ry * 0.4, rz * 0.7), hb.commit()]
	# asas (pivô no ombro; abertas no eixo X)
	for nm: String in ["asa_e", "asa_d"]:
		var sx := 1.0 if nm == "asa_e" else -1.0
		var wb := MeshBatch.new()
		var half := span * 0.5
		wb.sphere(Transform3D(Basis.IDENTITY, Vector3(sx * half * 0.5, 0, -rz * 0.15)), Vector3(half * 0.52, 0.02, rz * 0.62), m, col_b if s.has("envergadura") else col.darkened(0.08), 4, 10)
		wb.sphere(Transform3D(Basis.IDENTITY, Vector3(sx * half * 0.88, 0, -rz * 0.3)), Vector3(half * 0.18, 0.015, rz * 0.4), m, col_b.darkened(0.1), 3, 8)
		out[nm] = [Vector3(sx * rx * 0.6, cy + ry * 0.4, 0), wb.commit()]
	# pernas finas
	var legs: Array = []
	for sx: float in [-1.0, 1.0]:
		var lb := MeshBatch.new()
		lb.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, -perna * 0.5, -0.01), Vector3(0, -perna + 0.01, 0.01)]), PackedFloat32Array([0.012 + comp * 0.02, 0.008 + comp * 0.01, 0.008]), m, beak.darkened(0.2), 4)
		for k in 3:
			lb.tube(PackedVector3Array([Vector3(0, -perna + 0.01, 0), Vector3((k - 1) * 0.03, -perna + 0.005, 0.05 + comp * 0.05)]), PackedFloat32Array([0.006, 0.003]), m, beak.darkened(0.2), 3)
		legs.append([Vector3(sx * rx * 0.4, perna, 0), lb.commit()])
	out["pernas"] = legs
	return out
