extends Node
## Compara o mesmo elenco e chefes na versão candidata e na versão base.
## Godot --headless --path work-day -- --tool=character_geometry_test
## Opcional: --mesh-report=/diretorio/novo (exporta posições em binário para medir deslocamentos).

var failed := 0
var models: Array = []
var dump_dir := ""
var baseline := false

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func _ready() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--mesh-report="):
			dump_dir = arg.substr(14)
	if not dump_dir.is_empty():
		_check(DirAccess.dir_exists_absolute(dump_dir), "Diretório de saída deve existir")
	var saves := JSON.stringify(NpcStore.load_all())
	for shader_name: String in ["character", "character_wear"]:
		var shader := load("res://assets/shaders/%s.gdshader" % shader_name) as Shader
		_check(shader.get_shader_uniform_list().size() >= 9, "material no compilador: " + shader_name)
	HumanBuilder.warm_up()
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		DB.use_company(cid)
		var layout := OfficeLayout.new()
		layout.build(DB.office)
		var cast := NpcStore.base_cast(DB.company, layout)
		_check(cast.size() == int(DB.company["total_funcionarios"]), "elenco " + cid)
		for d: Dictionary in cast:
			var p: Dictionary = (d["aparencia"] as Dictionary).duplicate(true)
			p["nome"] = d["nome"]
			p["sexo"] = d["sexo"]
			p["idade"] = d["idade"]
			_build_one(cid, str(d["id"]), p)
		# Uma instância adulta do protagonista por empresa, cobrindo ambos os perfis.
		var sex := "f" if cid == "advocacia" else "m"
		_build_one(cid, "_boss_" + sex, DB.cfg("chefe." + sex, {}))
	_check(models.size() == 75, "72 funcionários e 3 protagonistas")
	_check(JSON.stringify(NpcStore.load_all()) == saves, "nenhum save alterado")
	print("CHARACTER_GEOMETRY_REPORT=", JSON.stringify({"models": models, "failed": failed, "renderer": DisplayServer.get_name()}))
	get_tree().quit(0 if failed == 0 else 1)

func _build_one(cid: String, id: String, p: Dictionary) -> void:
	var start := Time.get_ticks_usec()
	var info := HumanBuilder.build_arrays(p)
	var elapsed := Time.get_ticks_usec() - start
	var model := {"company": cid, "id": id, "build_us": elapsed, "surfaces": []}
	var surface_index := 0
	for surf: Dictionary in info["surfaces"]:
		var a: Array = surf["arrays"]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bad := 0
		var hand_indices := PackedInt32Array()
		var face_indices := PackedInt32Array()
		var shell_indices := PackedInt32Array()
		for i in v.size():
			var total := 0.0
			var finger := false
			for k in range(i * 4, i * 4 + 4):
				total += weights[k]
				if weights[k] < 0.0 or not is_finite(weights[k]) or bones[k] < 0 or bones[k] >= 60:
					bad += 1
				finger = finger or (bones[k] >= 30 and weights[k] > 0.0)
			if not v[i].is_finite() or not norms[i].is_finite() or absf(total - 1.0) > 0.001:
				bad += 1
			if (int(uv[i].y) & 512) != 0:
				shell_indices.append(i)
			elif int(uv[i].x) == 10:
				face_indices.append(i)
			elif finger:
				hand_indices.append(i)
		_check(bad == 0, cid + "/" + id + " posições/normais e pesos finitos")
		var lod_count: Array = []
		var bad_lod := 0
		for arr: PackedInt32Array in surf["lods"].values():
			lod_count.append(arr.size() / 3)
			_check(arr.size() < indices.size(), cid + "/" + id + " LOD menor que cheio")
			for i in arr:
				if i < 0 or i >= v.size():
					bad_lod += 1
		_check(baseline or bad_lod == 0, cid + "/" + id + " LOD sem índices inválidos")
		var sig := {"verts": v.size(), "tris": indices.size() / 3, "lod_tris": lod_count, "bad_lod": bad_lod,
			"weights": hash(weights), "skin_bones": hash(bones), "uv2": hash(a[Mesh.ARRAY_TEX_UV2]),
			"positions": hash(v), "normals": hash(norms)}
		if not dump_dir.is_empty():
			var dest := "%s/%s-%s-%d.bin" % [dump_dir, cid, id, surface_index]
			var f := FileAccess.open(dest, FileAccess.WRITE)
			if f == null:
				_check(false, "não escreveu geometria de evidência")
			else:
				f.store_buffer(v.to_byte_array())
				f.close()
			sig["subset"] = {"face": Array(face_indices), "fingers": Array(hand_indices), "shell": Array(shell_indices)}
		model["surfaces"].append(sig)
		surface_index += 1
	var build := HumanBuilder.finish(info)
	var sk: Skeleton3D = build["skeleton"]
	_check(sk.get_bone_count() == 60, cid + "/" + id + " 60 ossos")
	var binding: Array = []
	for i in sk.get_bone_count():
		binding.append([sk.get_bone_name(i), sk.get_bone_parent(i), sk.get_bone_rest(i)])
	model["rig"] = hash(binding)
	models.append(model)
	sk.free()
