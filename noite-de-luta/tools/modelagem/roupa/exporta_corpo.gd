extends SceneTree
# exporta_corpo.gd : corpo de repouso de um homem e de uma mulher médios, para desenhar a camiseta (unidades da malha, já na escala)
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
func _initialize() -> void:
	var w := GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(OS.get_environment("MUNDO"))))
	var best := {0: [INF, null], 1: [INF, null]}
	for f: Fighter in w.fighters.values():
		var g := int(f.is_female())
		var d := absf(f.height_cm - (165.0 if g else 178.0)) + absf(Rig2D.from_fighter(w, f, 1.0).belly) * 30.0 + absf(float(f.reach_cm - f.height_cm) - 3.0) * 0.3
		if d < best[g][0]:
			best[g] = [d, f]
	var d := HumanData.get_one()
	var root := Node3D.new()
	get_root().add_child(root)
	for g in 2:
		var f: Fighter = best[g][1]
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.outfit = "walk"
		var b := Human3D.make(r, root)
		var out := {"nome": f.first + " " + f.last, "altura": f.height_cm, "unit": b.unit, "sole": b.sole, "hw": b.hw, "sw": b.sw, "U": float(r.joints(0.0, 0.0, 1.0).U), "height_k": r.height_k,
			"torso": r.torso_length, "braco": r.upper_arm, "ante": r.forearm, "coxa": r.thigh_length, "canela": r.shin_length,
			"juntas": {}, "rest": []}
		for k: String in b.joint_pos:
			var v: Vector3 = b.joint_pos[k]
			out.juntas[k] = [v.x, v.y, v.z]
		for t: Transform3D in b.rests:
			out.rest.append([t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z])
		FileAccess.open(OS.get_environment("PANO") + "/corpo_%d.json" % g, FileAccess.WRITE).store_string(JSON.stringify(out))
		FileAccess.open(OS.get_environment("PANO") + "/corpo_%d_pos.f32" % g, FileAccess.WRITE).store_buffer(b.shape_pos.to_byte_array())
		print(out.nome, " ", out.altura, " unit ", b.unit, " U ", out.U)
	FileAccess.open(OS.get_environment("PANO") + "/molde_pos.f32", FileAccess.WRITE).store_buffer(d.pos.to_byte_array())
	FileAccess.open(OS.get_environment("PANO") + "/bones.i32", FileAccess.WRITE).store_buffer(Human3D._skin_bones.to_byte_array())
	FileAccess.open(OS.get_environment("PANO") + "/weights.f32", FileAccess.WRITE).store_buffer(Human3D._skin_weights.to_byte_array())
	for k: String in ["body", "cloth", "head"]:
		var t := PackedInt32Array()
		for i: int in d.tris[k]:
			t.append(d.rpos[i])
		FileAccess.open(OS.get_environment("PANO") + "/tris_%s.i32" % k, FileAccess.WRITE).store_buffer(t.to_byte_array())
	FileAccess.open(OS.get_environment("PANO") + "/cloth.f32", FileAccess.WRITE).store_buffer(d.cloth.to_byte_array() if d.cloth is PackedVector4Array else PackedByteArray())
	FileAccess.open(OS.get_environment("PANO") + "/bones.json", FileAccess.WRITE).store_string(JSON.stringify(d.info.bones))
	quit()
