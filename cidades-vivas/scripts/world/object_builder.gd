class_name ObjectBuilder
extends RefCounted
## Monta a malha de um objeto (móvel, poste, árvore, balcão) a partir da receita em
## data/objects.json. Cada objeto pode trocar materiais por variante ("cores"), o que deixa os
## interiores diferentes entre si sem criar objeto novo. Se a receita tiver "modelo" (um .glb ou
## .tscn), o modelo é usado no lugar das partes.

static var _mesh_cache: Dictionary = {}


static func variant_count(def: Dictionary) -> int:
	var n := 1
	for k in def.get("cores", {}):
		n = max(n, (def["cores"][k] as Array).size())
	return n


static func mesh_for(obj_id: String, variant := 0) -> ArrayMesh:
	var def: Dictionary = DB.objects.get(obj_id, {})
	if def.is_empty():
		push_warning("objeto desconhecido: " + obj_id)
		return null
	var nv := variant_count(def)
	var vi := variant % nv
	var key := "%s#%d" % [obj_id, vi]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var b := MeshBatch.new()
	add_parts(b, Transform3D.IDENTITY, def, vi)
	var mesh := b.commit()
	_mesh_cache[key] = mesh
	return mesh


static func resolve_mat(def: Dictionary, m: Variant, vi: int) -> Variant:
	if m is String and (m as String).begins_with("$"):
		var opts: Array = def.get("cores", {}).get(m, [])
		if opts.is_empty():
			return "#ff00ff"
		return opts[vi % opts.size()]
	return m


static func add_parts(b: MeshBatch, xf: Transform3D, def: Dictionary, vi: int) -> void:
	for p in def.get("partes", []):
		_part(b, xf, def, p, vi)


static func _part(b: MeshBatch, xf: Transform3D, def: Dictionary, p: Dictionary, vi: int) -> void:
	var f: String = p.get("f", "box")
	var t := DB.v3(p.get("t", [0, 0, 0]))
	var rot: Vector3 = DB.v3(p.get("rot", [0, 0, 0])) * (PI / 180.0)
	var basis := Basis.from_euler(rot)
	var pxf := xf * Transform3D(basis, t)
	var col := DB.col(p.get("c", "#ffffff"))
	var m: Variant = resolve_mat(def, p.get("m", "#cccccc"), vi)
	match f:
		"box":
			b.box(pxf, DB.v3(p.get("s", [1, 1, 1])), Mats.surface(m), col)
		"rbox":
			b.rbox(pxf, DB.v3(p.get("s", [1, 1, 1])), float(p.get("r", 0.03)), Mats.surface(m), col, int(p.get("seg", 2)))
		"cyl":
			b.cyl(pxf, float(p.get("r", 0.1)), float(p.get("r2", p.get("r", 0.1))), float(p.get("h", 1.0)), Mats.surface(m), col, int(p.get("seg", 14)))
		"sph":
			var rr := DB.v3(p.get("s", [0.2, 0.2, 0.2]))
			b.sphere(pxf, rr, Mats.surface(m), col, int(p.get("anel", 8)), int(p.get("seg", 14)), float(p.get("y0", -1.0)), float(p.get("y1", 1.0)))
		"glass":
			b.box(pxf, DB.v3(p.get("s", [1, 1, 0.02])), Mats.glass(DB.col(p.get("tint", "#8fb6c4")), float(p.get("op", 0.35))), col)
		"emit":
			b.rbox(pxf, DB.v3(p.get("s", [0.2, 0.05, 0.2])), float(p.get("r", 0.01)), Mats.emissive(DB.col(p.get("cor", "#fff1d6")), float(p.get("e", 3.0))), col)
		"emit_cyl":
			b.cyl(pxf, float(p.get("r", 0.1)), float(p.get("r2", p.get("r", 0.1))), float(p.get("h", 0.05)), Mats.emissive(DB.col(p.get("cor", "#fff1d6")), float(p.get("e", 3.0))), col)
		"ext":
			var poly := PackedVector2Array()
			for q in p.get("poly", []):
				poly.append(Vector2(q[0], q[1]))
			b.extrude(pxf, poly, float(p.get("d", 0.1)), Mats.surface(m), col, float(p.get("bevel", 0.0)))
		"tube":
			var pts := PackedVector3Array()
			var rs := PackedFloat32Array()
			for q in p.get("pts", []):
				pts.append(pxf * DB.v3(q))
			for q in p.get("rs", []):
				rs.append(float(q))
			while rs.size() < pts.size():
				rs.append(rs[rs.size() - 1] if rs.size() > 0 else 0.05)
			b.tube(pts, rs, Mats.surface(m), col, int(p.get("seg", 10)))
		"copa":
			_canopy(b, pxf, p)
		"palma":
			_palm_fronds(b, pxf, p)
		"ref":
			# Outro objeto inteiro como parte (ex.: cadeira repetida em volta da mesa).
			var sub: Dictionary = DB.objects.get(p.get("obj", ""), {})
			if not sub.is_empty():
				add_parts(b, pxf, sub, int(p.get("var", vi)))


static func _canopy(b: MeshBatch, xf: Transform3D, p: Dictionary) -> void:
	## Copa de árvore: vários blocos de folhagem irregulares (esferas deformadas).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("semente", 7))
	var a := DB.col(p.get("a", "#2f5d27"))
	var c2 := DB.col(p.get("b", "#6c8f2e"))
	var mat := Mats.foliage(a, c2, 0)
	var rad: float = p.get("raio", 1.6)
	var n: int = p.get("n", 7)
	for i in n:
		var ang := rng.randf() * TAU
		var d := rng.randf_range(0.0, rad * 0.55)
		var off := Vector3(cos(ang) * d, rng.randf_range(-rad * 0.25, rad * 0.35), sin(ang) * d)
		var r := rad * rng.randf_range(0.45, 0.7)
		var shade := Color(rng.randf(), 0.6 + 0.4 * (off.y / rad + 0.5), 0.0, 1.0)
		b.sphere(xf * Transform3D(Basis.IDENTITY, off), Vector3(r, r * 0.8, r), mat, shade, 7, 12)


static func _palm_fronds(b: MeshBatch, xf: Transform3D, p: Dictionary) -> void:
	## Folhas de palmeira: tiras arqueadas com recorte de folíolos no shader.
	var mat := Mats.foliage(DB.col(p.get("a", "#3f6b2a")), DB.col(p.get("b", "#8aa43a")), 1)
	var n: int = p.get("n", 9)
	var length: float = p.get("comp", 2.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("semente", 3))
	for i in n:
		var yaw := TAU * i / n + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(yaw), 0, sin(yaw))
		var side := dir.cross(Vector3.UP).normalized()
		var lift := rng.randf_range(0.25, 0.6)
		var segs := 6
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for k in segs + 1:
			var t := float(k) / segs
			var along := dir * t * length
			var y := lift * t * length * 0.5 - t * t * length * 0.55
			var w := 0.35 * (1.0 - t * 0.7)
			var c := along + Vector3(0, y, 0)
			var l := c - side * w
			var r := c + side * w
			if k > 0:
				var nrm := Vector3.UP
				var col0 := Color(0.5, 0.7, 0, t - 1.0 / segs)
				b.quad(xf * prev_l, xf * prev_r, xf * r, xf * l, (xf.basis * nrm).normalized(), mat, Color(col0.r, col0.g, 0, t),
					PackedVector2Array([Vector2(0, t - 1.0 / segs), Vector2(1, t - 1.0 / segs), Vector2(1, t), Vector2(0, t)]))
			prev_l = l
			prev_r = r


static func instantiate(obj_id: String, variant := 0) -> Node3D:
	## Nó visual do objeto (sem colisão nem lógica). Modelo externo tem prioridade.
	var def: Dictionary = DB.objects.get(obj_id, {})
	var model: String = def.get("modelo", "")
	if model != "" and ResourceLoader.exists(model):
		var res: Resource = load(model)
		if res is PackedScene:
			var inst: Node3D = (res as PackedScene).instantiate()
			if def.has("escala_modelo"):
				inst.scale = Vector3.ONE * float(def["escala_modelo"])
			return inst
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_for(obj_id, variant)
	mi.name = obj_id
	return mi
