class_name Vegetation
extends RefCounted
## Malhas das plantas do mapa (uma por espécie, feitas uma vez) e a tabela do que nasce em cada
## bioma. Espécies e cores vêm de data/world/vegetacao.json; aqui só moram as formas: copa de
## mata, embaúba, palmeira, araucária, pinheiro, eucalipto, árvore torta do cerrado, mangue,
## bananeira, arbusto, capim, touceira (cana, soja) e rocha.

var species: Dictionary = {}      # id -> def
var meshes: Dictionary = {}       # id -> ArrayMesh
var biomes: Dictionary = {}       # nome do bioma -> def
var street: Dictionary = {}


func load_defs() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/vegetacao.json"))
	for s: Dictionary in d["especies"]:
		species[s["id"]] = s
	biomes = d["biomas"]
	street = d.get("rua", {})


func build_meshes() -> void:
	for id in species:
		meshes[id] = _build(species[id])


func _build(s: Dictionary) -> ArrayMesh:
	var b := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(s["id"])
	var h: float = s.get("altura", 6.0)
	var r: float = s.get("raio", 2.0)
	var ca := DB.col(s.get("a", "#2c5a24"))
	var cb := DB.col(s.get("b", "#6e9a35"))
	var shape: String = s.get("forma", "copa")
	if shape == "capim":
		var grass := ShaderMaterial.new()
		grass.shader = preload("res://assets/shaders/grass_blade.gdshader")
		grass.set_shader_parameter("leaf_a", ca)
		grass.set_shader_parameter("leaf_b", cb)
		_grass(b, grass, rng, s, h, r)
		return b.commit()
	var leaf := Mats.foliage(ca, cb, 1 if shape in ["palmeira", "samambaia"] else 0)
	var trunk_col := DB.col(s.get("tronco_cor", "#6e5039"))
	var trunk := Mats.surface({"p": "madeira", "a": trunk_col.to_html(), "b": trunk_col.darkened(0.3).to_html(), "s": 2.0})
	var tr: float = s.get("tronco", 0.25)
	match shape:
		"copa":
			var top := h * 0.58
			var bend := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, top * 0.4, 0) + bend * 0.3, Vector3(0, top * 0.8, 0) + bend, Vector3(0, top, 0) + bend * 0.8]),
				PackedFloat32Array([tr * 1.25, tr, tr * 0.8, tr * 0.6]), trunk, Color(1, 1, 1, 0), 8)
			for k in 3:
				var a := TAU * k / 3.0 + rng.randf()
				var dv := Vector3(cos(a), 0, sin(a))
				b.tube(PackedVector3Array([Vector3(0, top * 0.75, 0) + bend, Vector3(0, top * 0.95, 0) + dv * r * 0.4, Vector3(0, top * 1.1, 0) + dv * r * 0.7]),
					PackedFloat32Array([tr * 0.55, tr * 0.35, tr * 0.2]), trunk, Color(1, 1, 1, 0.3), 6)
			_canopy(b, Vector3(0, top + r * 0.55, 0), r, int(s.get("copas", 8)), leaf, rng, 0.82)
			var roots := int(s.get("sapopemas", 0))
			for i in roots:
				# Raízes tabulares das grandes árvores amazônicas.
				var a := TAU * i / roots + rng.randf_range(-0.15, 0.15)
				var along := Vector3(cos(a), 0, sin(a))
				var across := along.cross(Vector3.UP)
				var foot := along * rng.randf_range(2.4, 3.4) * tr - Vector3.UP * 0.4
				var root := along * tr * 0.7 + Vector3.UP * rng.randf_range(3.7, 5.0)
				for side: float in [-1.0, 1.0]:
					var base := along * tr * 0.8 + across * side * tr * 0.58 - Vector3.UP * 0.4
					var notch := along * tr * 1.5 + Vector3.UP * 1.09
					b.tri(root, notch, base, across * side, trunk)
					b.tri(notch, foot, base, across * side, trunk)
		"embauba":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.2, h * 0.5, 0), Vector3(0, h * 0.85, 0.1)]), PackedFloat32Array([tr, tr * 0.8, tr * 0.6]), trunk, Color(1, 1, 1, 0), 7)
			for k in 5:
				var a := TAU * k / 5.0 + rng.randf() * 0.5
				var dv := Vector3(cos(a), 0, sin(a))
				var p := Vector3(0, h * 0.85, 0) + dv * r * 0.55 + Vector3(0, rng.randf_range(-0.3, 0.4), 0)
				b.tube(PackedVector3Array([Vector3(0, h * 0.8, 0), p]), PackedFloat32Array([tr * 0.4, tr * 0.2]), trunk, Color(1, 1, 1, 0.3), 5)
				_crown(b, p + Vector3.UP * 0.2, Vector3(r * 0.5, r * 0.16, r * 0.5), leaf, rng, 0.9)
		"palmeira":
			var n_tr: int = s.get("touceira", 1)
			for t in n_tr:
				var off := Vector3.ZERO if t == 0 else Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
				var hh := h * (1.0 if t == 0 else rng.randf_range(0.55, 0.9))
				var curve: float = s.get("curva", 0.3) * rng.randf_range(0.6, 1.2)
				var dirc := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				var pts := PackedVector3Array()
				var rs := PackedFloat32Array()
				for k in 7:
					var u := k / 6.0
					pts.append(off + Vector3(0, hh * u, 0) + dirc * curve * u * u)
					rs.append(tr * lerpf(1.3, 0.85, u))
				b.tube(pts, rs, trunk, Color(1, 1, 1, 0), 8)
				var head := pts[6]
				var n := int(s.get("folhas", 10))
				for i in n:
					var angle := i * 2.39996 + rng.randf_range(-0.12, 0.12)
					var age := float(i) / n
					var length := r * lerpf(0.48, 1.06, age) * rng.randf_range(0.9, 1.08)
					var rise := r * (0.64 - age * 0.58)
					var droop := r * lerpf(0.20, 0.65, age)
					_frond(b, head, angle, length, rise, droop, r * 0.145, leaf, 6, 0.84 - age * 0.53)
		"araucaria":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, h * 0.5, 0), Vector3(0, h * 0.95, 0)]), PackedFloat32Array([tr * 1.2, tr, tr * 0.6]), trunk, Color(1, 1, 1, 0), 8)
			# candelabro: galhos que sobem e terminam em tufos achatados, formando uma taça
			for ring in 3:
				var y := h * (0.72 + ring * 0.1)
				var n := 6 + ring * 2
				var rr := r * (0.55 + ring * 0.22)
				for k in n:
					var a := TAU * k / n + ring * 0.4
					var dv := Vector3(cos(a), 0, sin(a))
					var tip := Vector3(0, y + rr * 0.35, 0) + dv * rr
					b.tube(PackedVector3Array([Vector3(0, y, 0), Vector3(0, y + rr * 0.1, 0) + dv * rr * 0.5, tip]), PackedFloat32Array([tr * 0.3, tr * 0.22, tr * 0.12]), trunk, Color(1, 1, 1, 0.4), 5)
					_crown(b, tip + Vector3.UP * 0.25, Vector3(1.2, 0.42, 1.2), leaf, rng, 0.74 + ring * 0.1)
		"conifera":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, h, 0)]), PackedFloat32Array([tr, tr * 0.3]), trunk, Color(1, 1, 1, 0), 7)
			for k in 6:
				var u := 0.3 + k * 0.12
				var rr := r * (1.0 - (u - 0.3) / 0.85)
				_crown(b, Vector3(0, h * u, 0), Vector3(rr, h * 0.12, rr), leaf, rng, 0.6 + k * 0.07, true)
		"eucalipto":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.1, h * 0.5, 0), Vector3(0, h * 0.9, 0.1)]), PackedFloat32Array([tr, tr * 0.7, tr * 0.35]), trunk, Color(1, 1, 1, 0), 7)
			for k in 5:
				var p := Vector3(rng.randf_range(-0.7, 0.7), h * rng.randf_range(0.62, 0.95), rng.randf_range(-0.7, 0.7))
				_crown(b, p, Vector3(r * 0.6, r * 1.1, r * 0.6), leaf, rng, 0.7 + p.y / h * 0.3)
		"torta":
			var p := Vector3.ZERO
			var pts := PackedVector3Array([p])
			var rs := PackedFloat32Array([tr])
			for k in 4:
				p += Vector3(rng.randf_range(-0.6, 0.6), h * 0.17, rng.randf_range(-0.6, 0.6))
				pts.append(p)
				rs.append(tr * (0.85 - k * 0.15))
			b.tube(pts, rs, trunk, Color(1, 1, 1, 0), 7)
			for k in 4:
				var a := rng.randf() * TAU
				var dv := Vector3(cos(a), 0, sin(a))
				var st := pts[2 + k % 3]
				var tip := st + dv * r * rng.randf_range(0.5, 0.9) + Vector3(0, rng.randf_range(0.2, 1.0), 0)
				b.tube(PackedVector3Array([st, (st + tip) * 0.5 + Vector3(0, 0.3, 0), tip]), PackedFloat32Array([tr * 0.4, tr * 0.25, tr * 0.12]), trunk, Color(1, 1, 1, 0.3), 5)
				_crown(b, tip + Vector3.UP * 0.3, Vector3(r * 0.42, r * 0.28, r * 0.42), leaf, rng, 0.8)
		"mangue":
			for k in 6:
				var a := TAU * k / 6.0 + rng.randf() * 0.4
				var dv := Vector3(cos(a), 0, sin(a))
				b.tube(PackedVector3Array([dv * 1.3, dv * 0.9 + Vector3(0, 0.9, 0), Vector3(0, 1.3, 0)]), PackedFloat32Array([0.05, 0.06, 0.08]), trunk, Color(1, 1, 1, 0), 5)
			b.tube(PackedVector3Array([Vector3(0, 1.2, 0), Vector3(0, h * 0.6, 0)]), PackedFloat32Array([tr, tr * 0.7]), trunk, Color(1, 1, 1, 0), 6)
			_canopy(b, Vector3(0, h * 0.72, 0), r, 7, leaf, rng, 0.7)
		"bananeira":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, h * 0.55, 0)]), PackedFloat32Array([tr, tr * 0.8]), Mats.surface({"p": "madeira", "a": "#6f7a3a", "b": "#4d5428", "s": 3.0}), Color(1, 1, 1, 0), 7)
			for i in 8:
				var age := i / 8.0
				_frond(b, Vector3.UP * (h * 0.53), i * 2.39996, r * (0.45 + age * 0.66),
					h * (0.57 - age * 0.23), h * (0.12 + age * 0.41), 0.44, leaf, 5, 0.8 - age * 0.6, true)
		"arbusto":
			_canopy(b, Vector3(0, h * 0.45, 0), r, 5, leaf, rng, 0.75)
		"touceira":
			var n := int(s.get("folhas", 10))
			var rosette := bool(s.get("roseta", false))
			for i in n:
				var angle := i * 2.39996 + rng.randf_range(-0.3, 0.3)
				var age := float(i) / n
				var start := Vector3(cos(angle), 0, sin(angle)) * r * age * (0.03 if rosette else 0.46)
				var hh := h * rng.randf_range(0.82, 1.10)
				var span := r * lerpf(0.14, 0.9 if rosette else 0.62, age)
				var width := float(s.get("largura", 0.055))
				_frond(b, start, angle, span, hh, hh * age * (0.76 if rosette else 0.27), width,
					leaf, 3, age if rosette else rng.randf(), true)
		"samambaia":
			# Frondes de idades diversas. A nervura e os folíolos usam as UV da palmeira.
			var n := int(s.get("folhas", 9))
			for i in n:
				var age := float(i) / n
				_frond(b, Vector3.ZERO, i * 2.39996, r * (0.4 + age * 0.58),
					h * (1.35 - age * 0.31), h * (0.55 + age * 0.40), r * 0.22, leaf, 5, rng.randf())
		"tronco_caido":
			# tronco deitado, meio enterrado, com musgo por cima e galhos quebrados
			var L := h
			var moss := Mats.foliage(ca, cb, 0)
			b.tube(PackedVector3Array([Vector3(0, tr * 0.6, -L * 0.5), Vector3(0.1, tr * 0.7, 0), Vector3(-0.05, tr * 0.55, L * 0.5)]),
				PackedFloat32Array([tr * 1.15, tr, tr * 0.8]), trunk, Color(1, 1, 1, 0), 9)
			b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, tr * 1.25, -L * 0.15)), Vector3(tr * 0.9, tr * 0.25, L * 0.3), moss, Color(0.5, 0.7, 0, 1), 4, 8)
			for k in 3:
				var z := rng.randf_range(-0.4, 0.4) * L
				var a := rng.randf_range(-1.0, 1.0)
				b.tube(PackedVector3Array([Vector3(0, tr, z), Vector3(sin(a) * 0.8, tr + 0.6, z + cos(a) * 0.3)]), PackedFloat32Array([tr * 0.3, tr * 0.12]), trunk, Color(1, 1, 1, 0.3), 5)
			# raiz arrancada numa ponta
			for k in 6:
				var a := TAU * k / 6.0
				b.tube(PackedVector3Array([Vector3(0, tr * 0.6, -L * 0.5), Vector3(cos(a) * tr * 2.2, tr * 0.6 + sin(a) * tr * 2.2, -L * 0.5 - 0.3)]), PackedFloat32Array([tr * 0.35, tr * 0.1]), trunk, Color(1, 1, 1, 0.2), 5)
		"toco":
			b.tube(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, h * 0.6, 0), Vector3(0, h, 0)]), PackedFloat32Array([tr * 1.35, tr * 1.05, tr]), trunk, Color(1, 1, 1, 0), 10)
			var cut := Mats.surface({"p": "madeira", "a": "#c8a878", "b": "#9c7c52", "s": 4.0})
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), tr * 0.95, tr * 0.95, 0.02, cut, Color.WHITE, 10)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				b.tube(PackedVector3Array([Vector3(0, 0.15, 0), Vector3(cos(a) * tr * 2.0, -0.05, sin(a) * tr * 2.0)]), PackedFloat32Array([tr * 0.45, tr * 0.15]), trunk, Color(1, 1, 1, 0), 5)
		"rocha":
			var rock := Mats.surface({"p": "concreto", "a": s.get("b", "#a19b90"), "b": s.get("a", "#7a756c"), "s": 0.6, "r": 0.95})
			for k in 3:
				var p := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * r
				var sz := Vector3(r * rng.randf_range(0.5, 0.9), h * rng.randf_range(0.5, 1.0), r * rng.randf_range(0.5, 0.9))
				b.sphere(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), sz, rock, Color.WHITE, 5, 8, -0.3, 1.0)
	return b.commit()


func _canopy(b: MeshBatch, center: Vector3, rad: float, n: int, mat: Material, rng: RandomNumberGenerator, flat: float) -> void:
	# Galhos distribuídos em espiral, com miolo alto e margem pendente.
	var start := rng.randf() * TAU
	for i in n:
		var ang := start + i * 2.39996
		var t := sqrt(float(i) / n)
		var d := rad * t * rng.randf_range(0.51, 0.71)
		var y := rad * (0.35 - 0.48 * t + rng.randf_range(-0.1, 0.1))
		var off := Vector3(cos(ang) * d, y, sin(ang) * d)
		var rr := rad * rng.randf_range(0.46, 0.65)
		_crown(b, center + off, Vector3(rr, rr * flat, rr), mat, rng, 0.98 - 0.27 * t)


func _crown(b: MeshBatch, center: Vector3, size: Vector3, mat: Material, rng: RandomNumberGenerator, value: float, cone := false) -> void:
	# Volume irregular com três anéis, vértices partilhados e um único polo por ponta.
	# A sombra e o balanço diminuem na base. A conífera forma saias mais abertas embaixo.
	var surface := b._s(mat)
	var phase := rng.randf() * TAU
	var tint := rng.randf()
	var bottom := b._vert(surface, center - Vector3.UP * size.y * 0.79, Vector3.DOWN, Color(tint, value * 0.60, 0, 0.44))
	var top := b._vert(surface, center + Vector3.UP * size.y, Vector3.UP, Color(tint, value, 0, 1))
	var n := 8
	for j in 3:
		var y := (j - 1) * 0.57
		var radius := (1.06 - j * 0.32) if cone else (1.0 if j == 1 else 0.74)
		for i in n:
			var angle := phase + TAU * (i + 0.26 * j) / n
			var radial := Vector3(cos(angle), 0, sin(angle))
			var ext := radius * (1.0 + sin(angle * 3.0 + phase) * 0.12 + rng.randf_range(-0.08, 0.08))
			var unit := radial * ext + Vector3.UP * (y + rng.randf_range(-0.12, 0.12))
			var normal := ((radial * radius + Vector3.UP * (y + (0.52 if cone else 0.0))) / size).normalized()
			var color := Color(tint, value * (0.73 + 0.13 * j), 0, 0.55 + j * 0.21)
			b._vert(surface, center + unit * size, normal, color)
	for i in n:
		var a := top + 1 + i
		var d := top + 1 + (i + 1) % n
		b._tri_idx(surface, bottom, a, d, Vector3.DOWN)
		b._tri_idx(surface, top, a + 2 * n, d + 2 * n, Vector3.UP)
		for j in 2:
			var x := a + j * n
			var z := d + j * n
			var normal: Vector3 = surface["n"][x] + surface["n"][z + n]
			b._tri_idx(surface, x, z, z + n, normal)
			b._tri_idx(surface, x, z + n, x + n, normal)


func _grass(b: MeshBatch, mat: Material, rng: RandomNumberGenerator, s: Dictionary, h: float, r: float) -> void:
	# Cada folha usa cinco vértices, três triângulos e uma única ponta.
	# As folhas novas crescem em pé no centro e as velhas se curvam para fora.
	var surface := b._s(mat)
	var leaves := int(s["folhas"])
	var spikes := int(s["espigas"])
	for i in leaves + spikes:
		var spike := i >= leaves
		var age := 0.26 if spike else float(i) / (leaves - 1)
		var angle := i * 2.39996 + rng.randf_range(-0.31, 0.31)
		var dir := Vector3(cos(angle), 0, sin(angle))
		var across := dir.cross(Vector3.UP)
		var start := dir * (r * age * 0.22)
		var reach := r * (0.13 + 0.63 * age) * rng.randf_range(0.72, 1.08)
		var rise := h * rng.randf_range(0.8, 1.1) * (1.22 if spike else 1.0 - 0.16 * age)
		var sag := rise * age * (0.15 if spike else 0.7)
		var width := float(s["largura"]) * rng.randf_range(0.39, 0.63)
		var seed_v := rng.randf()
		var last := 3 if spike else 2
		for k in last + 1:
			var t := k / 2.0 if not spike else float([0.0, 0.73, 0.85, 1.0][k])
			var center := start + dir * (reach * t * t) + Vector3.UP * (rise * t - sag * t * t)
			var normal := (Vector3.UP * reach * 2.0 * t - dir * (rise - 2.0 * sag * t)).normalized()
			var color := Color(seed_v, age, 1.0 if spike else 0.0, t * t)
			if k == last:
				var tip := b._vert(surface, center, normal, color, Vector2(0.5, 1.0))
				b._tri_idx(surface, tip - 2, tip - 1, tip, normal)
				continue
			var half := width * (0.83 + t * 0.34)
			if spike:
				half = width * (0.24 if k < 2 else 0.92)
			var side := (across + normal * (t * (seed_v - 0.5))).normalized() * half
			var left := b._vert(surface, center - side, normal, color, Vector2(0, t))
			var right := b._vert(surface, center + side, normal, color, Vector2(1, t))
			if k > 0:
				b._tri_idx(surface, left - 2, right - 2, right, normal)
				b._tri_idx(surface, left - 2, right, left, normal)


	# Brotos laterais baixos no mesmo lote. Um triângulo por folha,
	# sem mais instâncias, consultas de ocupação ou sorteios da célula.
	if spikes == 0:
		return
	for clump in 3:
		var angle := clump * 2.39996 + rng.randf_range(-0.38, 0.38)
		var foot := Vector3(cos(angle), 0.0, sin(angle)) * r * rng.randf_range(0.62, 1.14)
		for i in 5:
			var a := angle + i * 2.39996
			var dir := Vector3(cos(a), 0, sin(a))
			var side := dir.cross(Vector3.UP) * float(s["largura"]) * 0.66
			var normal := (Vector3.UP - dir).normalized()
			var seed_v := rng.randf()
			var tip := foot + dir * r * (0.19 + 0.27 * seed_v) + Vector3.UP * h * (0.53 - 0.29 * seed_v)
			var base_color := Color(seed_v, 0.38, 0.5, 0)
			var left := b._vert(surface, foot - side, normal, base_color, Vector2.ZERO)
			var right := b._vert(surface, foot + side, normal, base_color, Vector2.RIGHT)
			var end := b._vert(surface, tip, normal, Color(seed_v, 0.38, 0.5, 1), Vector2(0.5, 1.0))
			b._tri_idx(surface, left, right, end, normal)


func _frond(b: MeshBatch, start: Vector3, angle: float, length: float, rise: float, sag: float, width: float,
		mat: Material, segments: int, tint: float, broad := false) -> void:
	# Uma fita indexada da base até a ponta. Cada junta tem um só peso de vento,
	# evitando frestas entre segmentos na rajada. A normal segue a curvatura da folha.
	var surface := b._s(mat)
	var dir := Vector3(cos(angle), 0, sin(angle))
	var across := dir.cross(Vector3.UP)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start + dir * (length * t) + Vector3.UP * (rise * t - sag * t * t)
		var normal := (Vector3.UP * length - dir * (rise - 2.0 * sag * t)).normalized()
		var half := width * (0.08 + 0.92 * sin(PI * (0.13 + 0.87 * t)) if broad else 0.58 + 0.42 * sin(PI * t))
		var side := (across + normal * sin(angle + 2.1 * t) * (0.34 * t)).normalized() * half
		var color := Color(tint, 0.53 + 0.46 * t, 0, t * t)
		var left := b._vert(surface, center - side, normal, color, Vector2(0, t))
		var right := b._vert(surface, center + side, normal, color, Vector2(1, t))
		if i > 0:
			b._tri_idx(surface, left - 2, right - 2, right, normal)
			b._tri_idx(surface, left - 2, right, left, normal)


func collision_radius(id: String) -> float:
	return float(species.get(id, {}).get("colisao", 0.0))
