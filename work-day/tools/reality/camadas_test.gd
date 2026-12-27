extends Node
## Mede se a calça, o short ou a saia aparece por cima da blusa: monta pessoas com peças diferentes, põe em várias poses
## e lança um raio de fora para dentro em cada ponto da peça de baixo que a blusa devia cobrir.
##   godot --headless --path . -- --tool=reality/camadas_test [--n=8] [--detalhe=1]
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const PECAS := [["camiseta", "short_tactel"], ["regata_treino", "bermuda_cargo"], ["oversized", "jeans"], ["baby_look", "short"], ["moletom", "calca_cargo"], ["camisa_curta", "bermuda"]]
const POSES := ["em_pe", "conversar", "ouvir", "andar", "sentado"]
const LIMITE := 0.02                  # fração de pontos cobertos que pode ficar por fora, em pé


func _ready() -> void:
	var args := {"n": "8", "detalhe": "0", "semente": "7"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	Wardrobe.data()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args["semente"])
	var bad := 0
	for i in int(args["n"]):
		var two: Array = PECAS[i % PECAS.size()]
		var p: Dictionary = Wardrobe.random_looks("f" if i % 2 == 0 else "m", int(clampf(absf(rng.randfn(0.0, 11.0)) + 21.0, 21.0, 68.0)), rng)
		p["armario"] = {"casual": [{"blusa": two[0], "calca": two[1], "cor_blusa": "#7f6aa8", "cor_calca": "#2f3a52", "estampa_blusa": "liso"}]}
		var a := Avatar.new()
		add_child(a)
		a.setup(p, int(p.get("semente", i)))
		while not a.ready_body():
			a.tick({"pos": Vector3.ZERO}, 0.0, 0.0)
			await get_tree().process_frame
		for pose: String in POSES:
			var tot := 0
			var out := 0
			var worst := 0.0
			var where := Vector3.ZERO
			for step in 3:
				for f in 20:
					a.tick({"pos": Vector3(0, 0, 0.03 * f if pose == "andar" else 0.0), "pose": pose, "warp": f == 0 and step == 0, "seat": 0.46}, 0.033, 0.033)
				var r := _measure(a)
				tot += int(r[0])
				out += int(r[1])
				if float(r[2]) > worst:
					worst = r[2]
					where = r[3]
			var k := float(out) / maxf(tot, 1.0)
			if k > LIMITE and pose != "sentado":
				bad += 1
			if args["detalhe"] == "1" or k > LIMITE:
				print("%s+%s %s: %.1f%% de %d por fora, pior %.1f mm em %s" % [two[0], two[1], pose, k * 100.0, tot, worst * 1000.0, where])
		a.queue_free()
	print("OK" if bad == 0 else "FALHOU em %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)


## [pontos cobertos, quantos por fora, pior distância, onde na pose de descanso]
func _measure(a: Node3D) -> Array:
	var sk: Skeleton3D = a.anim.sk
	var bones: Array[Transform3D] = []
	for b in sk.get_bone_count():
		bones.append(sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse())
	var parts := {}
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh as ArrayMesh
		if mesh == null:
			continue
		for k in mesh.get_surface_count():
			if mesh.surface_get_name(k).begins_with("pano:"):
				var ar := mesh.surface_get_arrays(k)
				parts[mesh.surface_get_name(k)] = [ar[Mesh.ARRAY_VERTEX], _posed(ar, bones), ar[Mesh.ARRAY_INDEX]]
	if parts.size() < 2:
		return [0, 0, 0.0, Vector3.ZERO]
	var top: Array = parts["pano:cima"]
	var low: Array = parts["pano:baixo"]
	var faces := PackedVector3Array()
	for id: int in top[2]:
		faces.append(top[1][id])
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var hi := -INF
	for v: Vector3 in low[0]:
		hi = maxf(hi, v.y)
	var axis: Vector3 = bones[0] * Vector3(0, hi - 0.06, sk.get_bone_global_rest(0).origin.z)
	var up: Vector3 = (bones[0].basis * Vector3.UP).normalized()
	var res := [0, 0, 0.0, Vector3.ZERO]
	for i in (low[0] as PackedVector3Array).size():
		if low[0][i].y < hi - 0.18:
			continue
		var q: Vector3 = low[1][i]
		var c := axis + up * (q - axis).dot(up)
		var dir := (q - c).normalized()
		var hit := tm.intersect_segment(c + dir * 0.35, c)
		if hit.is_empty():
			continue
		res[0] += 1
		var d := q.distance_to(c) - (hit["position"] as Vector3).distance_to(c)
		if d > 0.0003:
			res[1] += 1
			if d > float(res[2]):
				res[2] = d
				res[3] = low[0][i]
	return res


func _posed(ar: Array, bones: Array[Transform3D]) -> PackedVector3Array:
	var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for i in v.size():
		var q := Vector3.ZERO
		for k in 4:
			q += (bones[ar[Mesh.ARRAY_BONES][i * 4 + k]] * v[i]) * ar[Mesh.ARRAY_WEIGHTS][i * 4 + k]
		out.append(q)
	return out
