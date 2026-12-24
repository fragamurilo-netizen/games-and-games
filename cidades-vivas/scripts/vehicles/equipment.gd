extends RefCounted
## Cargas de picape e acessórios de teto. Cada conjunto sai em uma única malha,
## nas coordenadas da carroceria. A origem do acessório acompanha a curva do teto.

static func build(kind: String, roof: Vector3, bed: Vector3) -> ArrayMesh:
	var b := MeshBatch.new()
	if bed.y > 0.0:
		_payload(b, kind, bed)
	else:
		_roof(b, kind, roof)
	return b.commit(null, true)


static func _cylinder(b: MeshBatch, xf: Transform3D, bottom: float, top: float, length: float, mat: Material, color := Color.WHITE, segs := 14, caps := true) -> void:
	xf.origin -= xf.basis.y * length * 0.5
	b.cyl(xf, bottom, top, length, mat, color, segs, caps)


static func _payload(b: MeshBatch, kind: String, deck: Vector3) -> void:
	var strap := Mats.painted(Color("252527"), 0.84)
	var steel := Mats.painted(Color("c4c7c2"), 0.35, 0.7)
	var paint := Mats.painted(Color("dd6a29"), 0.54)
	match kind:
		"gas", "agua":
			var water := kind == "agua"
			var tank := Mats.painted(Color("368cca") if water else Color("878c89"), 0.28, 0.14 if water else 0.58)
			for x in 3:
				for z in 3:
					var p := deck + Vector3((x - 1) * 0.361, 0, (z - 1) * 0.365)
					_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.196), 0.159, 0.159, 0.39, tank, Color.WHITE, 10)
					_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.438), 0.159, 0.08, 0.096, tank, Color.WHITE, 10)
					for y: float in [0.077, 0.28]:
						_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * y), 0.167, 0.167, 0.034, tank, Color.WHITE, 10, false)
					if not water:
						_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.504), 0.088, 0.088, 0.066, steel, Color.WHITE, 10, false)
					_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.503), 0.04, 0.04, 0.056, paint if not water else strap, Color.WHITE, 8)
			for s: float in [-1.0, 1.0]:
				b.box_at(deck + Vector3(s * 0.58, 0.33, 0), Vector3(0.038, 0.058, 1.16), steel)
				for e: float in [-1.0, 1.0]:
					b.box_at(deck + Vector3(s * 0.58, 0.18, e * 0.55), Vector3(0.055, 0.36, 0.044), steel)
					b.box_at(deck + Vector3(s * 0.273, 0.33, e * 0.565), Vector3(0.558, 0.058, 0.038), steel)
		"hortifruti", "pescado":
			var fruit := kind == "hortifruti"
			var crate := Mats.painted(Color("bc833f") if fruit else Color("d3e4e9"), 0.73)
			var filling := Mats.painted(Color("e7a637") if fruit else Color("6592a6"), 0.32)
			var second := Mats.painted(Color("8caa47") if fruit else Color("bfd4db"), 0.47)
			for x in 2:
				for z in 2:
					var pos := deck + Vector3((x - 0.5) * 0.56, 0, (z - 0.5) * 0.6)
					b.box_at(pos + Vector3.UP * 0.19, Vector3(0.54, 0.38, 0.58), crate)
					b.box_at(pos + Vector3.UP * 0.38, Vector3(0.496, 0.014, 0.54), strap)
					for s: float in [-1.0, 1.0]:
						b.box_at(pos + Vector3(0, 0.393, s * 0.276), Vector3(0.55, 0.082, 0.037), crate)
						b.box_at(pos + Vector3(s * 0.254, 0.393, 0), Vector3(0.036, 0.082, 0.54), crate)
					for k in (9 if fruit else 4):
						var offset := Vector3((k % 3 - 1) * 0.143, 0.422, (k / 3 - 1) * 0.143) if fruit else Vector3((k - 1.5) * 0.106, 0.426, 0)
						b.sphere(Transform3D(Basis.IDENTITY, pos + offset), Vector3.ONE * 0.076 if fruit else Vector3(0.049, 0.061, 0.207), filling if (x + z + k) % 3 else second, Color.WHITE, 4, 7)
		"sacaria":
			var jute := Mats.painted(Color("c4a376"), 0.9)
			for n in 6:
				var pos := deck + Vector3((n % 3 - 1) * 0.41, 0.23, -0.34 if n < 3 else 0.34)
				b.sphere(Transform3D(Basis.IDENTITY, pos), Vector3(0.223, 0.24, 0.376), jute, Color.WHITE, 7, 10)
				_cylinder(b, Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.267), 0.045, 0.109, 0.111, jute, Color.WHITE, 8)
		"obra":
			for i in 3:
				var p := deck + Vector3(-0.345, 0, (i - 1) * 0.36)
				b.box_at(p + Vector3.UP * 0.027, Vector3(0.34, 0.054, 0.34), strap)
				_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.30), 0.152, 0.042, 0.514, paint)
				_cylinder(b, Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.355), 0.103, 0.08, 0.099, steel)
			for i in 3:
				b.box_at(deck + Vector3(0.223, 0.08 + i * 0.16, 0), Vector3(0.596, 0.15, 1.21), Mats.painted(Color("865938"), 0.83))
		"mudanca", "lona":
			var covered := kind == "lona"
			var load_mat := Mats.painted(Color("5a6955") if covered else Color("bc915c"), 0.81)
			if covered:
				b.rbox(Transform3D(Basis.IDENTITY, deck + Vector3.UP * 0.35), Vector3(1.29, 0.7, 1.46), 0.163, load_mat)
			else:
				for n in 4:
					var h := [0.65, 0.46, 0.8, 0.68][n] as float
					var p := deck + Vector3(-0.306 if n % 2 else 0.306, h * 0.5, -0.327 if n < 2 else 0.327)
					b.box_at(p, Vector3(0.6, h, 0.638), load_mat)
					b.box_at(p, Vector3(0.603, h + 0.005, 0.067), Mats.painted(Color("e5c492"), 0.38))
			if covered:
				for z: float in [-0.38, 0.38]:
					b.rbox(Transform3D(Basis.IDENTITY, deck + Vector3(0, 0.35, z)), Vector3(1.301, 0.713, 0.058), 0.024, strap)


static func _roof(b: MeshBatch, kind: String, roof: Vector3) -> void:
	var black := Mats.painted(Color("23252b"), 0.62)
	var steel := Mats.painted(Color("a7abad"), 0.29, 0.77)
	var ivory := Mats.painted(Color("eee9d9"), 0.43)
	var orange := Mats.painted(Color("ec702c"), 0.37)
	var y := roof + Vector3.UP * 0.103
	for sign_z: float in [-1.0, 1.0]:
		var bar := y + Vector3(0, -0.026, sign_z * 0.392)
		b.box_at(bar, Vector3(1.28, 0.052, 0.061), steel)
		for sign_x: float in [-1.0, 1.0]:
			b.box_at(bar + Vector3(sign_x * 0.489, -0.069, 0), Vector3(0.075, 0.184, 0.122), black)
	match kind:
		"caiaque", "surfe":
			var kayak := kind == "caiaque"
			var length := 1.39 if kayak else 1.113
			var h := 0.176 if kayak else 0.043
			var center := y + Vector3.UP * h
			var skin: Array = []
			for i in 19:
				var u := (i - 9.0) / 9.0
				var w := sqrt(1.0 - u * u * 0.997)
				var ring := PackedVector3Array()
				for j in 12:
					var angle := TAU * j / 12
					ring.append(center + Vector3(cos(angle) * w * 0.32, h * w * sin(angle) + 0.143 * pow(u, 4), u * length))
				skin.append(ring)
			b.loft(skin, orange if kayak else ivory, true, true)
			if kayak:
				b.sphere(Transform3D(Basis.IDENTITY, center + Vector3.UP * 0.149), Vector3(0.227, 0.053, 0.537), black, Color.WHITE, 6, 12)
			else:
				b.box_at(center + Vector3.UP * h, Vector3(0.037, 0.007, 1.55), orange)
				for x: float in [-0.096, 0.096]:
					b.sphere(Transform3D(Basis(Vector3.RIGHT, -0.38), center + Vector3(x, 0.087, -0.864)), Vector3(0.018, 0.146, 0.072), orange, Color.WHITE, 5, 8)
			for s: float in [-1.0, 1.0]:
				b.tube(PackedVector3Array([y + Vector3(-0.4, 0, s * 0.39), y + Vector3(-0.176, h * 1.91, s * 0.39), y + Vector3(0, 2 * h + 0.012, s * 0.39), y + Vector3(0.176, h * 1.91, s * 0.39), y + Vector3(0.4, 0, s * 0.39)]), PackedFloat32Array([0.023, 0.023, 0.023, 0.023, 0.023]), black, Color.WHITE, 6)
		"bagageiro":
			b.rbox(Transform3D(Basis.IDENTITY, y + Vector3.UP * 0.137), Vector3(0.942, 0.292, 1.88), 0.144, black)
			b.rbox(Transform3D(Basis.IDENTITY, y + Vector3.UP * 0.223), Vector3(0.957, 0.22, 1.86), 0.106, steel)
		"trilha", "malas":
			for i in 5:
				b.box_at(y + Vector3((i - 2) * 0.248, 0.022, 0), Vector3(0.073, 0.046, 1.282), black)
			for s: float in [-1.0, 1.0]:
				b.box_at(y + Vector3(s * 0.536, 0.083, 0), Vector3(0.038, 0.148, 1.287), steel)
				b.box_at(y + Vector3(0, 0.082, s * 0.624), Vector3(1.075, 0.148, 0.041), steel)
			if kind == "trilha":
				var tire := y + Vector3.UP * 0.149
				_cylinder(b, Transform3D(Basis.IDENTITY, tire), 0.36, 0.36, 0.217, black, Color.WHITE, 18)
				_cylinder(b, Transform3D(Basis.IDENTITY, tire), 0.206, 0.206, 0.226, steel, Color.WHITE, 12)
				_cylinder(b, Transform3D(Basis.IDENTITY, tire), 0.105, 0.105, 0.232, black, Color.WHITE, 12)
				for s: float in [-1.0, 1.0]:
					b.rbox(Transform3D(Basis.IDENTITY, tire + Vector3(0, 0, s * 0.479)), Vector3(0.72, 0.23, 0.204), 0.05, orange)
			else:
				for i in 3:
					var p := y + Vector3(0, 0.187, (i - 1) * 0.391)
					b.rbox(Transform3D(Basis.IDENTITY, p), Vector3(0.873, 0.279, 0.364), 0.082, [Mats.painted(Color("945630")), black, Mats.painted(Color("436277"))][i])
					b.box_at(p, Vector3(0.877, 0.289, 0.032), ivory)
		"escada", "canos":
			if kind == "escada":
				for s: float in [-1.0, 1.0]:
					b.box_at(y + Vector3(s * 0.27, 0.052, 0), Vector3(0.055, 0.104, 2.35), orange)
				for i in 10:
					b.box_at(y + Vector3(0, 0.053, (i - 4.5) * 0.238), Vector3(0.522, 0.054, 0.055), steel)
			else:
				for i in 6:
					var p := y + Vector3((i - 2.5) * 0.158, 0.076, 0)
					_cylinder(b, Transform3D(Basis(Vector3.RIGHT, PI/2), p), 0.074, 0.074, 3.0, ivory, Color.WHITE, 10, false)
					_cylinder(b, Transform3D(Basis(Vector3.RIGHT, PI/2), p), 0.073, 0.073, 2.98, black, Color.WHITE, 10)
			for s: float in [-1.0, 1.0]:
				b.box_at(y + Vector3(0, 0.054, s * 0.39), Vector3(0.615, 0.141, 0.064) if kind == "escada" else Vector3(0.951, 0.204, 0.063), black)
		"camping":
			b.box_at(y + Vector3.UP * 0.038, Vector3(1.226, 0.076, 1.791), steel)
			for i in 6:
				b.box_at(y + Vector3(0, 0.083, (i - 2.5) * 0.289), Vector3(1.18, 0.022, 0.276), Mats.painted(Color("233247"), 0.16))
			_cylinder(b, Transform3D(Basis(Vector3.RIGHT, PI/2), roof + Vector3(-0.637, 0.069, 0)), 0.106, 0.106, 2.858, ivory)
		"turismo", "refrigerado":
			var cooling := kind == "refrigerado"
			var shell := y + Vector3.UP * 0.119
			b.rbox(Transform3D(Basis.IDENTITY, shell), Vector3(1.246, 0.253, 1.68), 0.11, ivory)
			for i in 8:
				b.box_at(shell + Vector3(0, 0.126, (i - 3.5) * 0.068 - 0.414), Vector3(0.944, 0.015, 0.034), black)
			for s: float in [-1.0, 1.0]:
				var fan := shell + Vector3(s * 0.293, 0.127, 0.332)
				_cylinder(b, Transform3D(Basis.IDENTITY, fan), 0.25, 0.25, 0.019, black)
				for i in 4:
					b.box_at(fan + Vector3.UP * 0.011, Vector3(0.486, 0.022, 0.046), steel, Color.WHITE, i * PI / 4.0)
			if cooling:
				b.rbox(Transform3D(Basis.IDENTITY, roof + Vector3(0, 0.133, 1.225)), Vector3(1.116, 0.309, 0.639), 0.086, ivory)
				b.box_at(roof + Vector3(0, 0.14, 1.542), Vector3(0.905, 0.137, 0.034), black)
