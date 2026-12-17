class_name Vegetation
extends RefCounted
## Malhas das plantas do mapa (uma por espécie, feitas uma vez) e a tabela do que nasce em cada
## bioma. Espécies e cores vêm de data/world/vegetacao.json; aqui só moram as formas: copa de
## mata, embaúba, palmeira, araucária, pinheiro, eucalipto, árvore torta do cerrado, mangue,
## bananeira, arbusto, touceira (capim, cana, soja) e rocha.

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
	var leaf := Mats.foliage(ca, cb, 0)
	var trunk_col := DB.col(s.get("tronco_cor", "#6e5039"))
	var trunk := Mats.surface({"p": "madeira", "a": trunk_col.to_html(), "b": trunk_col.darkened(0.3).to_html(), "s": 2.0})
	var tr: float = s.get("tronco", 0.25)
	match String(s.get("forma", "copa")):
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
		"embauba":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.2, h * 0.5, 0), Vector3(0, h * 0.85, 0.1)]), PackedFloat32Array([tr, tr * 0.8, tr * 0.6]), trunk, Color(1, 1, 1, 0), 7)
			for k in 5:
				var a := TAU * k / 5.0 + rng.randf() * 0.5
				var dv := Vector3(cos(a), 0, sin(a))
				var p := Vector3(0, h * 0.85, 0) + dv * r * 0.55 + Vector3(0, rng.randf_range(-0.3, 0.4), 0)
				b.tube(PackedVector3Array([Vector3(0, h * 0.8, 0), p]), PackedFloat32Array([tr * 0.4, tr * 0.2]), trunk, Color(1, 1, 1, 0.3), 5)
				b.sphere(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.2, 0)), Vector3(r * 0.5, r * 0.16, r * 0.5), leaf, Color(rng.randf(), 0.9, 0, 1), 5, 10)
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
				ObjectBuilder._palm_fronds(b, Transform3D(Basis.IDENTITY, head), {"a": s.get("a"), "b": s.get("b"), "n": int(s.get("folhas", 10)), "comp": r, "semente": rng.randi() % 1000})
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
					b.sphere(Transform3D(Basis.IDENTITY, tip + Vector3(0, 0.25, 0)), Vector3(1.2, 0.42, 1.2), leaf, Color(rng.randf(), 0.75 + ring * 0.1, 0, 1), 4, 8)
		"conifera":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, h, 0)]), PackedFloat32Array([tr, tr * 0.3]), trunk, Color(1, 1, 1, 0), 7)
			for k in 6:
				var u := 0.3 + k * 0.12
				var rr := r * (1.0 - (u - 0.3) / 0.85)
				b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, h * u, 0)), Vector3(rr, h * 0.09, rr), leaf, Color(rng.randf(), 0.6 + k * 0.07, 0, 1), 5, 10)
		"eucalipto":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.1, h * 0.5, 0), Vector3(0, h * 0.9, 0.1)]), PackedFloat32Array([tr, tr * 0.7, tr * 0.35]), trunk, Color(1, 1, 1, 0), 7)
			for k in 5:
				var p := Vector3(rng.randf_range(-0.7, 0.7), h * rng.randf_range(0.62, 0.95), rng.randf_range(-0.7, 0.7))
				b.sphere(Transform3D(Basis.IDENTITY, p), Vector3(r * 0.6, r * 1.1, r * 0.6), leaf, Color(rng.randf(), 0.7 + p.y / h * 0.3, 0, 1), 5, 9)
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
				b.sphere(Transform3D(Basis.IDENTITY, tip + Vector3(0, 0.3, 0)), Vector3(r * 0.42, r * 0.28, r * 0.42), leaf, Color(rng.randf(), 0.8, 0, 1), 5, 9)
		"mangue":
			for k in 6:
				var a := TAU * k / 6.0 + rng.randf() * 0.4
				var dv := Vector3(cos(a), 0, sin(a))
				b.tube(PackedVector3Array([dv * 1.3, dv * 0.9 + Vector3(0, 0.9, 0), Vector3(0, 1.3, 0)]), PackedFloat32Array([0.05, 0.06, 0.08]), trunk, Color(1, 1, 1, 0), 5)
			b.tube(PackedVector3Array([Vector3(0, 1.2, 0), Vector3(0, h * 0.6, 0)]), PackedFloat32Array([tr, tr * 0.7]), trunk, Color(1, 1, 1, 0), 6)
			_canopy(b, Vector3(0, h * 0.72, 0), r, 7, leaf, rng, 0.7)
		"bananeira":
			b.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, h * 0.55, 0)]), PackedFloat32Array([tr, tr * 0.8]), Mats.surface({"p": "madeira", "a": "#6f7a3a", "b": "#4d5428", "s": 3.0}), Color(1, 1, 1, 0), 7)
			var n := 8
			for k in n:
				var a := TAU * k / n + rng.randf() * 0.3
				var dv := Vector3(cos(a), 0, sin(a))
				var side := dv.cross(Vector3.UP)
				var base := Vector3(0, h * 0.5, 0)
				var lift := rng.randf_range(0.6, 1.2)
				var prev_l := base
				var prev_r := base
				for seg in 5:
					var t := (seg + 1) / 5.0
					var c := base + dv * r * t + Vector3(0, lift * t * 1.4 - t * t * 1.3, 0)
					var wd := 0.42 * sin(t * PI) + 0.05
					var l := c - side * wd
					var rr := c + side * wd
					b.quad(prev_l, prev_r, rr, l, Vector3.UP, leaf, Color(rng.randf(), 0.8, 0, t))
					prev_l = l
					prev_r = rr
		"arbusto":
			_canopy(b, Vector3(0, h * 0.45, 0), r, 5, leaf, rng, 0.75)
		"touceira":
			var n: int = s.get("folhas", 10)
			for k in n:
				var a := rng.randf() * TAU
				var dv := Vector3(cos(a), 0, sin(a))
				var side := dv.cross(Vector3.UP)
				var start := dv * r * rng.randf_range(0.0, 0.5)
				var hh := h * rng.randf_range(0.7, 1.15)
				var lean := r * rng.randf_range(0.3, 0.7)
				var prev_l := start - side * 0.05
				var prev_r := start + side * 0.05
				for seg in 3:
					var t := (seg + 1) / 3.0
					var c := start + dv * lean * t * t + Vector3(0, hh * t, 0)
					var wd := 0.05 * (1.0 - t) + 0.008
					var l := c - side * wd
					var rr := c + side * wd
					b.quad(prev_l, prev_r, rr, l, dv, leaf, Color(rng.randf(), 0.55 + t * 0.45, 0, t))
					prev_l = l
					prev_r = rr
		"samambaia":
			# frondes arqueadas saindo do centro, com folíolos
			var n: int = s.get("folhas", 9)
			for k in n:
				var a := TAU * k / n + rng.randf() * 0.4
				var dv := Vector3(cos(a), 0, sin(a))
				var side := dv.cross(Vector3.UP)
				var lift := rng.randf_range(0.5, 0.9)
				var prev_l := Vector3(0, 0.05, 0)
				var prev_r := prev_l
				for seg in 5:
					var t := (seg + 1) / 5.0
					var c := dv * r * t + Vector3(0, h * (lift * t * 1.6 - t * t * 1.1), 0)
					var wd := r * 0.22 * sin(t * PI * 0.92) + 0.02
					var l := c - side * wd
					var rr := c + side * wd
					b.quad(prev_l, prev_r, rr, l, Vector3.UP, leaf, Color(rng.randf(), 0.6 + t * 0.4, 0, t))
					prev_l = l
					prev_r = rr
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
	for i in n:
		var ang := rng.randf() * TAU
		var d := rng.randf_range(0.0, rad * 0.6)
		var off := Vector3(cos(ang) * d, rng.randf_range(-rad * 0.25, rad * 0.3), sin(ang) * d)
		var rr := rad * rng.randf_range(0.42, 0.68)
		var shade := Color(rng.randf(), 0.55 + 0.45 * clampf(off.y / rad + 0.5, 0.0, 1.0), 0.0, 1.0)
		b.sphere(Transform3D(Basis.IDENTITY, center + off), Vector3(rr, rr * flat, rr), mat, shade, 6, 11)


func collision_radius(id: String) -> float:
	return float(species.get(id, {}).get("colisao", 0.0))
