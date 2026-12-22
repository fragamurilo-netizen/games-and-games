class_name Vegetation
extends RefCounted
## Malhas das plantas do mapa (uma por espécie, feitas uma vez) e a tabela do que nasce em cada
## bioma. Espécies e cores vêm de data/world/vegetacao.json; aqui só moram as formas: copa de
## mata, embaúba, palmeira, araucária, pinheiro, eucalipto, árvore torta do cerrado, mangue,
## bananeira, arbusto, capim, touceira (cana, soja) e rocha.

var species: Dictionary = {}      # id -> def
var meshes: Dictionary = {}       # id -> ArrayMesh
var near: Dictionary = {}         # id -> ArrayMesh detalhada, só das espécies em LAYERED
var biomes: Dictionary = {}       # nome do bioma -> def
var street: Dictionary = {}
var turf: Dictionary = {}         # capim denso em volta da câmera (GrassField)


func load_defs() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/vegetacao.json"))
	for s: Dictionary in d["especies"]:
		species[s["id"]] = s
	biomes = d["biomas"]
	street = d.get("rua", {})
	turf = d.get("relva", {})


## Formas com duas malhas: a de perto tem cartas pequenas e galhos; a de longe, a mesma silhueta
## com um quarto dos triângulos. CostaVerde troca uma pela outra pela distância do bloco.
const LAYERED := ["copa", "embauba", "araucaria", "conifera", "eucalipto", "torta", "mangue", "arbusto", "palmeira"]


func build_meshes() -> void:
	for id in species:
		var s: Dictionary = species[id]
		meshes[id] = _build(s, true)
		if s.get("forma", "copa") in LAYERED:
			near[id] = _build(s, false)


func _build(s: Dictionary, far: bool) -> ArrayMesh:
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
	var trunk_col := DB.col(s.get("tronco_cor", "#6e5039"))
	var leaf := Mats.branch(ca, cb, trunk_col.darkened(0.15))
	var trunk := Mats.bark(trunk_col, s.get("casca_lisa", false), 0.25 if s.get("casca_lisa", false) else 0.55)
	var tr: float = s.get("tronco", 0.25)
	var cells: Array = s.get("folha", ["larga"])
	var ts := 8 if far else 14
	match shape:
		"copa":
			var top := h * 0.56
			var stem := TreeMesh.trunk(b, top, Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)) * h * 0.06, tr, 0.6, trunk, rng, ts)
			TreeMesh.crown(b, leaf, trunk, cells, Vector3(0, h - r * 0.74, 0), r * 1.10, int(s.get("copas", 8)) + 2, 0.86, stem, tr, rng, far, 0.85 if r > 6.0 else 1.0)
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
					b.tri(root, notch, base, across * side, trunk, Color(1, 0.8, 0, 0))
					b.tri(notch, foot, base, across * side, trunk, Color(1, 0.8, 0, 0))
		"embauba":
			var stem := TreeMesh.trunk(b, h * 0.84, Vector3(0.2, 0, 0.1), tr, 0.6, trunk, rng, ts)
			var top := stem[stem.size() - 1]
			for k in 6:
				var a := TAU * k / 6.0 + rng.randf() * 0.5
				var dv := Vector3(cos(a), 0, sin(a))
				var tip := top + dv * r * rng.randf_range(0.35, 0.62) + Vector3.UP * rng.randf_range(0.3, 1.5)
				TreeMesh.limb(b, stem[stem.size() - 2 + k % 2], tip, tr * 0.42, tr * 0.2, trunk, rng, 4 if far else 6, 0.1, 0.5, 0.4)
				var n := 6 if far else 11
				for q in n:
					# folhas em leque na ponta do galho, quase deitadas
					var a2 := q * TreeMesh.GOLDEN
					var out := Vector3(cos(a2), rng.randf_range(-0.15, 0.55), sin(a2)).normalized()
					var side := out.cross(Vector3.UP).normalized()
					var sz := r * (0.46 if far else 0.36) * rng.randf_range(0.8, 1.15)
					TreeMesh.spray(b, leaf, TreeMesh.CELLS["embauba"], tip, out, side, sz, sz, Vector3.DOWN * sz * 0.2, tip - Vector3.UP * 0.6,
						rng.randf(), rng.randf_range(0.8, 1.0), 0.8 if rng.randf() < 0.06 else 0.0, 0.8, 1 if far else 2)
		"palmeira":
			var n_tr: int = s.get("touceira", 1)
			for t in n_tr:
				var off := Vector3.ZERO if t == 0 else Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
				var hh := h * (1.0 if t == 0 else rng.randf_range(0.55, 0.9))
				var curve: float = s.get("curva", 0.3) * rng.randf_range(0.6, 1.2)
				var dirc := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				var pts := PackedVector3Array()
				var rs := PackedFloat32Array()
				for u: float in [-0.012, 0.012, 0.05, 0.2, 0.4, 0.6, 0.8, 0.96, 1.0]:
					pts.append(off + Vector3(0, hh * u, 0) + dirc * curve * maxf(u, 0.0) * u)
					rs.append(tr * (1.0 + 0.55 * exp(-maxf(u, 0.0) * 22.0)) * lerpf(1.05, 0.85, u) * (1.35 if u > 0.9 and tr > 0.12 else 1.0))
				TreeMesh.bark(b, pts, rs, Mats.bark(trunk_col, true, 0.2), 7 if far else 12, 0.0, 0.35)
				var head := pts[pts.size() - 1]
				var n := int(s.get("folhas", 10)) + (0 if far else 3)
				for i in n:
					var angle := i * TreeMesh.GOLDEN + rng.randf_range(-0.15, 0.15)
					var age := float(i) / n
					var length := r * lerpf(0.62, 1.12, sin(age * PI * 0.62)) * rng.randf_range(0.92, 1.08)
					TreeMesh.frond(b, leaf, TreeMesh.CELLS["palmeira"], head + Vector3.UP * 0.05, angle, length, r * (0.95 - age * 1.02), r * lerpf(0.36, 0.86, age), r * 0.42,
						4 if far else 8, rng.randf(), lerpf(1.0, 0.72, age), 0.9 if age > 0.93 else rng.randf() * 0.08, 0.42, 1.0)
				if not far:
					# cachos de coco ou de fruta entre as folhas
					for i in int(s.get("cocos", 0)):
						var a := i * TreeMesh.GOLDEN
						var fruit := Mats.surface({"p": "liso", "a": "#6f7a34" if i % 3 else "#8a6a35", "r": 0.7})
						var fr := 0.12 if tr > 0.14 else 0.07
						b.sphere(Transform3D(Basis.IDENTITY, head + Vector3(cos(a) * (tr + fr), -fr * (0.9 + i % 2), sin(a) * (tr + fr))), Vector3(fr, fr * 1.2, fr), fruit, Color.WHITE, 5, 8)
		"araucaria":
			var stem := TreeMesh.trunk(b, h * 0.95, Vector3.ZERO, tr * 1.1, 0.5, trunk, rng, ts)
			# candelabro: galhos que sobem e terminam em tufos, formando uma taça
			for ring in 4:
				var y := h * (0.66 + ring * 0.085)
				var n := 6 + ring
				var rr := r * (0.62 + ring * 0.13)
				for k in n:
					var a := TAU * k / n + ring * 0.4 + rng.randf_range(-0.1, 0.1)
					var dv := Vector3(cos(a), 0, sin(a))
					var tip := Vector3(0, y + rr * 0.34, 0) + dv * rr * rng.randf_range(0.88, 1.05)
					TreeMesh.limb(b, Vector3(0, y, 0), tip, tr * 0.30, tr * 0.10, trunk, rng, 4 if far else 6, 0.1, 0.6, 0.7)
					var m := 4 if far else 9
					for q in m:
						var a2 := q * TreeMesh.GOLDEN + k
						var out := (dv * 0.55 + Vector3(cos(a2), rng.randf_range(0.15, 0.9), sin(a2)) * 0.8).normalized()
						var sz := (2.1 if far else 1.55) * rng.randf_range(0.8, 1.15)
						TreeMesh.spray(b, leaf, TreeMesh.CELLS["araucaria"], tip - dv * rng.randf() * rr * 0.28, out, out.cross(Vector3.UP).normalized(), sz * 0.5, sz,
							Vector3.UP * sz * 0.16, Vector3(0, y - 1.0, 0), rng.randf(), rng.randf_range(0.72, 1.0), 0.0, 0.7, 1 if far else 2)
		"conifera":
			TreeMesh.trunk(b, h * 0.96, Vector3.ZERO, tr, 0.2, trunk, rng, ts)
			var rings := 9 if far else 17
			for k in rings:
				var u := lerpf(0.20, 0.97, float(k) / (rings - 1))
				var rr := r * pow(1.0 - (u - 0.2) / 0.86, 0.8)
				var n := maxi(3, int((7 if far else 9) * (0.4 + rr / r)))
				for i in n:
					var a := i * TAU / n + k * 1.1 + rng.randf_range(-0.2, 0.2)
					var out := Vector3(cos(a), 0.16, sin(a)).normalized()
					var L := maxf(rr * 1.05, 0.5) * rng.randf_range(0.88, 1.12)
					TreeMesh.spray(b, leaf, TreeMesh.CELLS["agulha"], Vector3(0, h * u, 0) + out * tr * 0.4, out, out.cross(Vector3.UP).normalized().rotated(out, rng.randf_range(-0.35, 0.35)),
						L * 0.85, L, Vector3.DOWN * L * 0.30, Vector3(0, h * (u - 0.12), 0), rng.randf(), 0.62 + 0.38 * u, 0.0, 0.8, 1 if far else 2)
		"eucalipto":
			var stem := TreeMesh.trunk(b, h * 0.88, Vector3(0.2, 0, 0.1), tr * 1.1, 0.35, trunk, rng, ts)
			for k in 8:
				var u := lerpf(0.52, 0.98, k / 7.0)
				var a := k * TreeMesh.GOLDEN
				var p := Vector3(cos(a), 0, sin(a)) * r * 0.55 * (1.15 - 0.6 * u) + Vector3.UP * h * u
				TreeMesh.limb(b, stem[mini(int(u * stem.size()), stem.size() - 1)] - Vector3.UP * 0.4, p, tr * 0.3, tr * 0.08, trunk, rng, 4 if far else 5, 0.1, 0.7, 0.3)
				TreeMesh.lobe(b, leaf, cells, p, Vector3(r * 0.55, r * 0.75, r * 0.55), 6 if far else 17, r * (0.95 if far else 0.68), Vector3(0, h * 0.75, 0), Vector3(r, h * 0.3, r), rng, 1.0, 0.03, 0.4, 1 if far else 2)
		"torta":
			var p := Vector3.UP * -0.1
			var pts := PackedVector3Array([p])
			var rs := PackedFloat32Array([tr * 1.15])
			for k in 5:
				p += Vector3(rng.randf_range(-0.5, 0.5), h * 0.14, rng.randf_range(-0.5, 0.5))
				pts.append(p)
				rs.append(tr * (0.95 - k * 0.12))
			TreeMesh.bark(b, pts, rs, trunk, ts, 0.0, 0.1, 0.35)
			TreeMesh.crown(b, leaf, trunk, cells, p + Vector3.UP * r * 0.18, r, 6, 0.55, pts, tr, rng, far, 0.72)
		"mangue":
			for k in 9:
				var a := TAU * k / 9.0 + rng.randf() * 0.4
				var dv := Vector3(cos(a), 0, sin(a))
				var reach := rng.randf_range(0.8, 1.6)
				TreeMesh.bark(b, PackedVector3Array([dv * reach - Vector3.UP * 0.15, dv * reach * 0.86 + Vector3(0, 0.55, 0), dv * reach * 0.45 + Vector3(0, 1.05, 0), Vector3(0, 1.4, 0)]),
					PackedFloat32Array([0.035, 0.045, 0.055, 0.07]), trunk, 4 if far else 7)
			var stem := PackedVector3Array([Vector3(0, 1.2, 0), Vector3(0.1, h * 0.42, 0), Vector3(0, h * 0.6, 0.1)])
			TreeMesh.bark(b, stem, PackedFloat32Array([tr, tr * 0.85, tr * 0.7]), trunk, ts, 0.0, 0.1)
			TreeMesh.crown(b, leaf, trunk, cells, Vector3(0, h * 0.70, 0), r, 7, 0.62, stem, tr, rng, far, 0.85)
		"bananeira":
			TreeMesh.bark(b, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, h * 0.2, 0), Vector3(0.03, h * 0.56, 0)]), PackedFloat32Array([tr * 1.15, tr, tr * 0.75]), Mats.bark(Color("#7d8246"), true, 0.1), 9, 0.0, 0.15)
			for i in 9:
				var age := i / 9.0
				var length := r * (0.55 + age * 0.62)
				TreeMesh.frond(b, leaf, TreeMesh.CELLS["bananeira"], Vector3.UP * (h * 0.54), i * TreeMesh.GOLDEN, length,
					h * (0.60 - age * 0.24), h * (0.10 + age * 0.46), length * 0.33, 7, rng.randf(), 1.0 - age * 0.25, 0.85 if i == 8 else 0.0, 0.25, 0.8)
		"arbusto":
			for k in 5:
				var a := k * TreeMesh.GOLDEN
				TreeMesh.limb(b, Vector3(0, -0.05, 0), Vector3(cos(a) * r * 0.45, h * 0.5, sin(a) * r * 0.45), 0.035, 0.012, trunk, rng, 4, 0.0, 0.4, 0.1)
			TreeMesh.crown(b, leaf, trunk, cells, Vector3(0, h * 0.48, 0), r * 0.92, 6, clampf(h / r * 0.62, 0.5, 1.0), PackedVector3Array(), 0.0, rng, far, 0.62, 0.7)
		"moita":
			# planta baixa de horta e lavoura: ramos abertos do mesmo pé, em alturas diferentes
			var n := int(s.get("ramos", 8))
			var w: float = s.get("largura", 0.4)
			for plant in (3 if r > 1.0 else 1):
				var pa := plant * TreeMesh.GOLDEN
				var foot := Vector3(cos(pa), 0, sin(pa)) * r * (0.52 if r > 1.0 else 0.0)
				for i in n:
					var a := i * TreeMesh.GOLDEN + rng.randf()
					var age := float(i) / n
					var out := Vector3(cos(a) * lerpf(0.25, 1.0, age), lerpf(1.0, 0.42, age), sin(a) * lerpf(0.25, 1.0, age)).normalized()
					var L := h * rng.randf_range(0.75, 1.1)
					TreeMesh.spray(b, leaf, TreeMesh.CELLS[cells[0]], foot - Vector3.UP * 0.02, out, out.cross(Vector3.UP).normalized(), w * 1.25, L,
						Vector3.DOWN * L * 0.12, foot - Vector3.UP * h * 0.3, rng.randf(), 0.98 - age * 0.2, 0.0, 0.35, 1)
		"touceira":
			var n := int(s.get("folhas", 10))
			var rosette := bool(s.get("roseta", false))
			var blade := Mats.foliage(ca, cb, 3)
			for i in n:
				var angle := i * 2.39996 + rng.randf_range(-0.3, 0.3)
				var age := float(i) / n
				var start := Vector3(cos(angle), 0, sin(angle)) * r * age * (0.03 if rosette else 0.46)
				var hh := h * rng.randf_range(0.82, 1.10)
				var span := r * lerpf(0.14, 0.9 if rosette else 0.62, age)
				var width := float(s.get("largura", 0.055))
				_frond(b, start, angle, span, hh, hh * age * (0.76 if rosette else 0.27), width,
					blade, 4, age if rosette else rng.randf(), true)
		"samambaia":
			var n := int(s.get("folhas", 9))
			for i in n:
				var age := float(i) / n
				var length := r * (0.5 + age * 0.55)
				TreeMesh.frond(b, leaf, TreeMesh.CELLS["samambaia"], Vector3.ZERO, i * TreeMesh.GOLDEN, length,
					h * (1.35 - age * 0.31), h * (0.55 + age * 0.55), length * 0.26, 5, rng.randf(), rng.randf_range(0.75, 1.0), 0.4 if i == n - 1 else 0.0, 0.2, 0.5)
		"tronco_caido":
			# tronco deitado, meio enterrado, com samambaias novas por cima e galhos quebrados
			var L := h
			TreeMesh.bark(b, PackedVector3Array([Vector3(0, tr * 0.6, -L * 0.5), Vector3(0.1, tr * 0.7, 0), Vector3(-0.05, tr * 0.55, L * 0.5)]),
				PackedFloat32Array([tr * 1.15, tr, tr * 0.8]), Mats.bark(trunk_col, false, 1.0), 12)
			for side: float in [-1.0, 1.0]:
				b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, tr * 0.6, side * L * 0.5)), tr, tr, 0.02, Mats.surface({"p": "madeira", "a": "#8a6c48", "b": "#5c452e", "s": 3.0}), Color.WHITE, 12)
			for k in 7:
				var fz := rng.randf_range(-0.42, 0.42) * L
				for q in 4:
					TreeMesh.frond(b, leaf, TreeMesh.CELLS["samambaia"], Vector3(rng.randf_range(-0.1, 0.1), tr * 1.6, fz), q * 1.57 + rng.randf(), 0.42, 0.34, 0.24, 0.13, 3, rng.randf(), 0.95, 0.0, 0.2, 0.3)
			for k in 3:
				var z := rng.randf_range(-0.4, 0.4) * L
				var a := rng.randf_range(-1.0, 1.0)
				TreeMesh.bark(b, PackedVector3Array([Vector3(0, tr, z), Vector3(sin(a) * 0.4, tr + 0.35, z + cos(a) * 0.1), Vector3(sin(a) * 0.8, tr + 0.6, z + cos(a) * 0.3)]), PackedFloat32Array([tr * 0.3, tr * 0.2, tr * 0.1]), trunk, 6)
			# raiz arrancada numa ponta
			for k in 9:
				var a := TAU * k / 9.0
				var rl := rng.randf_range(1.4, 2.5)
				TreeMesh.bark(b, PackedVector3Array([Vector3(0, tr * 0.6, -L * 0.5), Vector3(cos(a) * tr * rl * 0.6, tr * 0.6 + sin(a) * tr * rl * 0.5, -L * 0.5 - 0.22), Vector3(cos(a) * tr * rl, tr * 0.6 + sin(a) * tr * rl, -L * 0.5 - 0.15)]), PackedFloat32Array([tr * 0.35, tr * 0.18, tr * 0.06]), trunk, 5)
		"toco":
			TreeMesh.bark(b, PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, h * 0.15, 0), Vector3(0, h * 0.6, 0), Vector3(0, h, 0)]), PackedFloat32Array([tr * 1.2, tr * 1.1, tr * 1.03, tr]), Mats.bark(trunk_col, false, 0.9), 14, 0.0, 0.0, 0.5)
			var cut := Mats.surface({"p": "madeira", "a": "#c8a878", "b": "#9c7c52", "s": 4.0})
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, h - 0.01, 0)), tr * 0.99, tr * 0.97, 0.02, cut, Color.WHITE, 14)
		"rocha":
			var stone := Mats.rock(DB.col(s.get("b", "#a19b90")).lerp(DB.col(s.get("a", "#7a756c")), 0.5), 0.45)
			for k in 4:
				var big := k == 0
				var p := Vector3.ZERO if big else Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * r * rng.randf_range(0.55, 0.95)
				var k2 := rng.randf_range(0.75, 0.95) if big else rng.randf_range(0.2, 0.45)
				TreeMesh.rock(b, stone, p + Vector3.UP * h * k2 * 0.12, Vector3(r * k2 * rng.randf_range(0.7, 0.95), h * k2 * rng.randf_range(0.7, 1.0), r * k2 * rng.randf_range(0.7, 0.95)), rng, 11 if big else 6, 18 if big else 9)
	return b.commit()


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
