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


static func mesh_for(obj_id: String, variant := 0, far := false) -> ArrayMesh:
	## far = malha simples de árvore e palmeira, para ver de longe e para a sombra.
	var def: Dictionary = DB.objects.get(obj_id, {})
	if def.is_empty():
		push_warning("objeto desconhecido: " + obj_id)
		return null
	var nv := variant_count(def)
	var vi := variant % nv
	var key := "%s#%d%s" % [obj_id, vi, "#longe" if far else ""]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var b := MeshBatch.new()
	add_parts(b, Transform3D.IDENTITY, def, vi, far)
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


static func add_parts(b: MeshBatch, xf: Transform3D, def: Dictionary, vi: int, far := false) -> void:
	for p in def.get("partes", []):
		_part(b, xf, def, p, vi, far)


## De longe (far) a peça miúda sai, as quinas ficam vivas e os cilindros têm metade dos lados.
const TINY := 0.13
const FAR_MAT := {"p": "liso", "a": "#ffffff", "r": 0.75, "v": 0.5}


static func _reach(p: Dictionary) -> float:
	## Maior medida da peça, para saber se ainda aparece de longe.
	var out := 0.0
	match p.get("f", "box"):
		"cyl", "emit_cyl":
			return maxf(float(p.get("h", 1.0)), 2.0 * maxf(float(p.get("r", 0.1)), float(p.get("r2", 0.0))))
		"sph":
			for v: float in p.get("s", [0.2]):
				out = maxf(out, v * 2.0)
			return out
		"txt":
			return 0.0
		"box", "rbox", "glass", "emit":
			for v: float in p.get("s", [1.0]):
				out = maxf(out, v)
			return out
		"tube":
			var pts: Array = p.get("pts", [])
			for q: Array in pts:
				out = maxf(out, DB.v3(q).distance_to(DB.v3(pts[0])))
			return out if float((p.get("rs", [0.05]) as Array)[0]) > 0.009 else 0.0
		"ext":
			for q: Array in p.get("poly", []):
				out = maxf(out, 2.0 * maxf(absf(q[0]), absf(q[1])))
			return maxf(out, float(p.get("d", 0.1)))
	return 99.0


static func _seg(p: Dictionary, key: String, normal: int, far: bool) -> int:
	var n := int(p.get(key, normal))
	return maxi(mini(n, 4), n / 2) if far else n


static func _part(b: MeshBatch, xf: Transform3D, def: Dictionary, p: Dictionary, vi: int, far: bool) -> void:
	if far and _reach(p) < minf(TINY, float((def.get("tam", [1.0]) as Array).max()) * 0.3):
		return
	var f: String = p.get("f", "box")
	var t := DB.v3(p.get("t", [0, 0, 0]))
	var rot: Vector3 = DB.v3(p.get("rot", [0, 0, 0])) * (PI / 180.0)
	var basis := Basis.from_euler(rot)
	var pxf := xf * Transform3D(basis, t)
	var col := DB.col(p.get("c", "#ffffff"))
	var m: Variant = resolve_mat(def, p.get("m", "#cccccc"), vi)
	var mat: Material
	if not f in ["glass", "emit", "emit_cyl", "copa", "palma", "ref"]:
		var spec: Dictionary = Mats._resolve(m)
		if far and not spec.has("e") and spec.get("p", "") != "casca":
			# De longe todas as peças dividem um material só, com a cor no vértice: um lote por objeto.
			mat = Mats.surface(FAR_MAT)
			col *= DB.col(spec.get("a", "#cccccc")).srgb_to_linear()
		else:
			mat = Mats.surface(m)
	match f:
		"box":
			b.box(pxf, DB.v3(p.get("s", [1, 1, 1])), mat, col)
		"rbox":
			if far:
				b.box(pxf, DB.v3(p.get("s", [1, 1, 1])), mat, col)
			else:
				b.rbox(pxf, DB.v3(p.get("s", [1, 1, 1])), float(p.get("r", 0.03)), mat, col, int(p.get("seg", 2)))
		"cyl":
			b.cyl(pxf, float(p.get("r", 0.1)), float(p.get("r2", p.get("r", 0.1))), float(p.get("h", 1.0)), mat, col, _seg(p, "seg", 14, far))
		"sph":
			var rr := DB.v3(p.get("s", [0.2, 0.2, 0.2]))
			b.sphere(pxf, rr, mat, col, _seg(p, "anel", 8, far), _seg(p, "seg", 14, far), float(p.get("y0", -1.0)), float(p.get("y1", 1.0)), bool(p.get("dentro", false)))
		"prisma":
			# perfil [x, z] que afina para cima: "topo" = quanto sobra da largura e do fundo no alto
			var top: Array = p.get("topo", [1.0, 1.0])
			b.taper(pxf, _points(p.get("poly", [])), Vector2(top[0], top[1]), float(p.get("h", 1.0)), mat, col)
		"txt":
			# letras de verdade, viradas para +z; "alt" = altura da letra em metros
			_text(b, pxf, p, mat)
		"pedra":
			var rng := RandomNumberGenerator.new()
			rng.seed = int(p.get("semente", 5))
			var stone := MeshBatch.new()
			TreeMesh.rock(stone, mat, Vector3.ZERO, DB.v3(p.get("s", [0.2, 0.2, 0.2])), rng, 4 if far else 6, 6 if far else 9)
			# TreeMesh.rock guarda o musgo na cor do vértice, que aqui é tinta
			for part: Dictionary in stone._surfs.values():
				var tint := PackedColorArray()
				tint.resize((part["c"] as PackedColorArray).size())
				tint.fill(col)
				part["c"] = tint
			b.append_mesh(pxf, stone.commit())
		"glass":
			b.box(pxf, DB.v3(p.get("s", [1, 1, 0.02])), Mats.glass(DB.col(p.get("tint", "#8fb6c4")), float(p.get("op", 0.35))), col)
		"emit":
			b.rbox(pxf, DB.v3(p.get("s", [0.2, 0.05, 0.2])), float(p.get("r", 0.01)), Mats.emissive(DB.col(p.get("cor", "#fff1d6")), float(p.get("e", 3.0))), col)
		"emit_cyl":
			b.cyl(pxf, float(p.get("r", 0.1)), float(p.get("r2", p.get("r", 0.1))), float(p.get("h", 0.05)), Mats.emissive(DB.col(p.get("cor", "#fff1d6")), float(p.get("e", 3.0))), col)
		"ext":
			b.extrude(pxf, _points(p.get("poly", [])), float(p.get("d", 0.1)), mat, col, 0.0 if far else float(p.get("bevel", 0.0)))
		"tube":
			var pts := PackedVector3Array()
			var rs := PackedFloat32Array()
			for q in p.get("pts", []):
				pts.append(pxf * DB.v3(q))
			for q in p.get("rs", []):
				rs.append(float(q))
			while rs.size() < pts.size():
				rs.append(rs[rs.size() - 1] if rs.size() > 0 else 0.05)
			b.tube(pts, rs, mat, col, _seg(p, "seg", 10, far))
		"copa":
			_canopy(b, pxf, p, far)
		"palma":
			_palm_fronds(b, pxf, p, far)
		"ref":
			# Outro objeto inteiro como parte (ex.: cadeira repetida em volta da mesa).
			var sub: Dictionary = DB.objects.get(p.get("obj", ""), {})
			if not sub.is_empty():
				add_parts(b, pxf, sub, int(p.get("var", vi)), far)


static func _points(list: Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for q in list:
		poly.append(Vector2(q[0], q[1]))
	return poly


static func _text(b: MeshBatch, xf: Transform3D, p: Dictionary, mat: Material) -> void:
	var tm := TextMesh.new()
	tm.font = load("res://assets/fonts/%s.ttf" % p.get("fonte", "BarlowCondensed-SemiBold"))
	tm.font_size = 64
	# a maiúscula da Barlow tem 0,7 do corpo
	tm.pixel_size = float(p.get("alt", 0.1)) / (64.0 * 0.7)
	tm.depth = 0.0
	tm.curve_step = 6.0
	tm.text = str(p.get("txt", ""))
	var arr := tm.get_mesh_arrays()
	if arr.is_empty() or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, mat)
	b.append_mesh(xf, am)


static func _canopy(b: MeshBatch, xf: Transform3D, p: Dictionary, far: bool) -> void:
	## Copa de árvore: tufos de ramos do atlas de folhagem ("folha" escolhe os ramos).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("semente", 7))
	var rad: float = p.get("raio", 1.6)
	var n: int = p.get("n", 7)
	var wood := DB.col(p.get("galho", "#6e5039"))
	# vaso e jardineira pedem menos ramos que uma árvore da calçada
	var dense := clampf(rad / 1.6, 0.4, 1.0) * float(p.get("densidade", 1.0))
	var c := MeshBatch.new()
	var stem := PackedVector3Array([Vector3.DOWN * rad * 0.95, Vector3.DOWN * rad * 0.55, Vector3.DOWN * rad * 0.2])
	TreeMesh.crown(c, Mats.branch(DB.col(p.get("a", "#2f5d27")), DB.col(p.get("b", "#6c8f2e")), wood.darkened(0.15)), Mats.bark(wood),
		p.get("folha", ["redonda", "larga"]), Vector3.ZERO, rad * 1.12, maxi(n, 6), 0.8, stem if rad > 0.9 else PackedVector3Array(), rad * 0.10, rng, far, dense)
	b.append_mesh(xf, c.commit())


static func _palm_fronds(b: MeshBatch, xf: Transform3D, p: Dictionary, far: bool) -> void:
	## Coroa de folhas de palmeira, das novas em pé às velhas caídas.
	var mat := Mats.branch(DB.col(p.get("a", "#3f6b2a")), DB.col(p.get("b", "#8aa43a")), DB.col("#8a8048"))
	var n: int = int(p.get("n", 9)) + 4
	var length: float = p.get("comp", 2.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("semente", 3))
	var c := MeshBatch.new()
	for i in n:
		var age := float(i) / n
		var L := length * lerpf(0.66, 1.12, sin(age * PI * 0.62)) * rng.randf_range(0.93, 1.07)
		TreeMesh.frond(c, mat, TreeMesh.CELLS["palmeira"], Vector3.ZERO, i * TreeMesh.GOLDEN + rng.randf_range(-0.15, 0.15), L,
			length * (0.95 - age * 1.02), length * lerpf(0.36, 0.86, age), length * 0.42, 3 if far else 7, rng.randf(), lerpf(1.0, 0.72, age), 0.9 if age > 0.94 else 0.0, 0.42)
	b.append_mesh(xf, c.commit())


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
