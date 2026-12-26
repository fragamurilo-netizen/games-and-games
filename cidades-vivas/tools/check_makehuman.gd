extends Node
## Teste dos personagens e exportação das referências para os dois conversores HM08.
## godot --headless --path . -- --tool=check_makehuman [--referencia=/tmp/mh.json | --molde=/tmp/molde.json | --pele=/tmp/pele.json]

const Cage = preload("res://scripts/actors/body/body_cage.gd")
const Head = preload("res://scripts/actors/body/head_mesh.gd")
const MO = preload("res://scripts/actors/body/mesh_out.gd")
const HM08 = preload("res://scripts/actors/body/hm08_skin.gd")
const Samples = preload("res://tools/preview_people.gd")


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pele="):
			# Pele pronta da pessoa de referência, para prender cabelo, cílios e dentes
			# (tools/content/makehuman_pecas.py).
			var skin_file := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if skin_file == null:
				get_tree().quit(1)
				return
			skin_file.store_string(JSON.stringify(_skin_reference()))
			skin_file.close()
			get_tree().quit()
			return
		if a.begins_with("--referencia=") or a.begins_with("--molde="):
			var file := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if file == null:
				get_tree().quit(1)
				return
			if a.begins_with("--molde="):
				file.store_string(JSON.stringify(_reference("m", 28, true)))
				file.close()
				get_tree().quit()
				return
			var refs := {}
			for stage: String in ["baby", "child", "young", "old"]:
				var age: int = {"baby": 1, "child": 10, "young": 28, "old": 72}[stage]
				for sex: String in ["m", "f"]:
					refs[sex + "_" + stage] = _reference(sex, age)
			file.store_string(JSON.stringify(refs))
			file.close()
			get_tree().quit()
			return
	_check()


func _xyz(points: PackedVector3Array) -> Array:
	var out := []
	for p in points:
		out.append([p.x, p.y, p.z])
	return out


func _skin_reference() -> Dictionary:
	var p := {"sexo": "m", "idade": 28, "altura": 1.7, "corpo": {"gordura": 0.3, "musculo": 0.44, "postura": 0.0},
			"rosto": {}, "blusa": "nenhuma", "calca": "nenhuma", "calcado": "descalco", "cabelo": "careca"}
	for key: String in Anatomy.BODY_GENES:
		p["corpo"][key] = 0.0
	for key: String in Anatomy.FACE_GENES:
		p["rosto"][key] = 0.0
	var looks := HumanBuilder.build_arrays(p)
	var verts: PackedVector3Array = looks["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
	var j: Dictionary = looks["j"]
	var origin := Vector3(0, float(j["chin"]), -0.004 * float(j["H"]))
	return {"xyz": _xyz(verts.slice(0, HM08.BASE)), "height": j["H"], "hh": j["head_h"], "chin": j["chin"],
			"origin": [origin.x, origin.y, origin.z], "joints": _xyz(PackedVector3Array(looks["joints"]))}


func _reference(sex: String, age: int, binding := false) -> Dictionary:
	var p := {"sexo": sex, "idade": age, "altura": 0.75 if age == 1 else (1.35 if age == 10 else 1.7), "corpo": {"gordura": 0.3,
			"musculo": 0.44 if sex == "m" else 0.3, "postura": 0.0}, "rosto": {}}
	for key: String in Anatomy.BODY_GENES:
		p["corpo"][key] = 0.0
	for key: String in Anatomy.FACE_GENES:
		p["rosto"][key] = 0.0
	var j := HumanBuilder.proportions(p)
	j["reference"] = not binding
	var g := HumanBuilder.joint_positions(j)
	var v: PackedVector3Array = Cage.surface(j, g, {})["pos"]
	var o := MO.new()
	var topo := Cage.topo()
	o.add_bulk(v, Cage.normals(v), topo["bones"], topo["weights"], Color.WHITE, 0)
	var head := Head.build(o, j, HumanBuilder._look(p, j), Cage.row(Cage.FAM_T, 0, 12.0), v)
	if binding:
		var n := v.size() + (head["grid"] as PackedVector3Array).size()
		return {"xyz": _xyz(o.verts.slice(0, n)), "joints": _xyz(PackedVector3Array(HumanBuilder.all_joints(j))),
				"weights": o.weights.slice(0, 4 * n), "bones": o.bones.slice(0, 4 * n), "torso": v.size(),
				"height": j["H"], "hh": j["head_h"], "chin": j["chin"]}
	var ids: Dictionary = topo["ids"]
	var q: Dictionary = head["q"]
	return {"body": _xyz(Cage.targets(j, g, {})), "head": _xyz(head["grid"]), "height": j["H"],
			"landmarks": [0, q["y_st"], q["y_sn"], q["y_tip"], q["ey"], 1],
			"joints": _xyz(PackedVector3Array(g)), "T": ids["T"], "L": ids["L"], "A": ids["A"]}


func _check() -> void:
	var count := 0
	var examples: Array = []
	for k in [0, 1, 3, 4, 5, 6, 7, 9]:
		examples.append(Samples.PEOPLE[k])
	for age in [1, 14, 19, 90]:
		var extra: Dictionary = Samples.PEOPLE[0].duplicate(true)
		extra.merge({"idade": age, "altura": 0.73 if age == 1 else 1.65}, true)
		examples.append(extra)
	for i in examples.size():
		var sample: Dictionary = examples[i]
		var looks := HumanBuilder.build_arrays(sample)
		var j: Dictionary = looks["j"]
		var g := HumanBuilder.joint_positions(j)
		var adjusted := Cage.targets(j, g, {})
		var reference: Dictionary = j.duplicate()
		reference["reference"] = true
		reference.erase("_hm08")
		var base := Cage.targets(reference, g, {})
		var changed := 0
		for k in base.size():
			if base[k].distance_to(adjusted[k]) > 0.00001:
				changed += 1
		if changed <= 100:
			push_error("Deslocamento inesperado na amostra %d" % i)
			get_tree().quit(1)
			return
		var surfaces: Array = looks["surfaces"]
		if surfaces.size() != 2 or not surfaces[1]["wear"]:
			push_error("Faltou a superfície de roupa na amostra %d" % i)
			get_tree().quit(1)
			return
		if not _is_hm08(surfaces[0]):
			push_error("Topologia HM08 ou cobertura dos 60 ossos inválida na amostra %d" % i)
			get_tree().quit(1)
			return
		for surface: Dictionary in surfaces:
			if not _valid_surface(surface):
				push_error("Malha ou pesos inválidos na amostra %d" % i)
				get_tree().quit(1)
				return
		var node := HumanBuilder.assemble(HumanBuilder.finish(looks))
		var sk := node.get_node("esqueleto") as Skeleton3D
		var anim := HumanAnimator.new()
		anim.setup(sk, j, i + 1)
		anim.set_pose("andar", 0.01)
		anim.update(0.033)
		if sk.get_bone_count() != 60 or not sk.get_bone_global_pose(HumanBuilder.CABECA).is_finite():
			push_error("Esqueleto inválido na amostra %d" % i)
			node.free()
			get_tree().quit(1)
			return
		node.free()
		count += 1
	print("MakeHuman: %d moradores vestidos, 60 ossos, animação e dois níveis de detalhe válidos." % count)
	get_tree().quit()


## Os índices fixos do rosto e das mãos abrem cada nível de detalhe. Confere
## o vínculo real da malha à cena e os pesos de todos os ossos, incluindo os olhos.
func _is_hm08(surface: Dictionary) -> bool:
	var arrays: Array = surface["arrays"]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if vertices.size() < HM08.SIZE:
		return false
	var present := {}
	for i in bones.size():
		if weights[i] > 0.001:
			present[bones[i]] = true
	if present.size() != 60:
		return false
	var levels: Array = [arrays[Mesh.ARRAY_INDEX]]
	levels.append_array((surface["lods"] as Dictionary).values())
	if levels.size() != 3:
		return false
	for i in 3:
		var indices: PackedInt32Array = levels[i]
		var fixed: PackedInt32Array = HM08.SKIN.get_meta("fixed%d" % i)
		if fixed.is_empty() or indices.slice(0, fixed.size()) != fixed:
			return false
		var all_tris := fixed.size() + (HM08.SKIN.get_meta("feet%d" % i) as PackedInt32Array).size() + (HM08.SKIN.get_meta("body%d" % i) as PackedInt32Array).size()
		if i == 0 and all_tris != 26756 * 3:
			return false
		for idx in indices:
			if idx < 0 or idx >= vertices.size():
				return false
	return true


func _valid_surface(surface: Dictionary) -> bool:
	var arrays: Array = surface["arrays"]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	for k in verts.size():
		if not verts[k].is_finite() or not normals[k].is_finite():
			return false
		var total := 0.0
		for slot in 4:
			var index := k * 4 + slot
			if bones[index] < 0 or bones[index] >= 60:
				return false
			total += weights[index]
		if not is_equal_approx(total, 1.0):
			return false
	var levels: Dictionary = surface["lods"]
	var prev: int = arrays[Mesh.ARRAY_INDEX].size()
	for indices: PackedInt32Array in levels.values():
		if indices.is_empty() or indices.size() > prev or indices.size() % 3 != 0:
			return false
		for idx in indices:
			if idx < 0 or idx >= verts.size():
				return false
		prev = indices.size()
	return levels.size() == 2
