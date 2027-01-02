extends SceneTree
## Mede o boneco pronto de cada atleta real contra a ficha.
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d

func _initialize() -> void:
	RealWorld.pending = true
	var w := GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes("/root/work/mundo.bin")))
	var by := {}
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w):
			by[RealPhotos.slug(f.first, f.last)] = f
	var names := _arg("nomes", "").split(",", false)
	if names.is_empty():
		names = PackedStringArray(by.keys())
		names.sort()
		var part := _arg("parte", "0/1").split("/")
		var some := PackedStringArray()
		for i in names.size():
			if i % int(part[1]) == int(part[0]):
				some.append(names[i])
		names = some
	var d := HumanData.get_one()
	var out := FileAccess.open(_arg("out", "/root/work/tmp/corpo.csv"), FileAccess.WRITE)
	out.store_line("slug,div,fem,altura,env,kg,kg_nat,cresce,topo,sola,vao,ombro,cm_u,malha_kg,ms,bf,ombro_got,ombro_want,peito_got,peito_want,cint_got,cint_want,quad_got,quad_want,braco_got,braco_want,ante_got,ante_want,coxa_got,coxa_want,pant_got,pant_want,pesc_got,pesc_want,entreperna,medida,perna,ob_y,cot_y,pun_y,sup,ant,mao,ska_h,rig_sup,rig_ant,rig_vao")
	for key in names:
		if not by.has(key):
			print("sem ", key)
			continue
		var f: Fighter = by[key]
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.outfit = ""
		var holder := Node3D.new()
		var b := Human3D.make(r, holder)
		var p := b.shape_pos
		var top := -INF
		var low := INF
		for part: String in ["body", "head"]:
			for q in d.tris[part]:
				var y := p[d.rpos[q]].y
				top = maxf(top, y)
				low = minf(low, y)
		# Envergadura com os braços abertos: juntas, mais a mão até a ponta do dedo médio.
		var sh: Vector3 = b.joint_pos["l-shoulder"]
		var arm: float = sh.distance_to(b.joint_pos["l-elbow"]) + b.joint_pos["l-elbow"].distance_to(b.joint_pos["l-hand"])
		var tip := 0.0
		var wr: Vector3 = b.joint_pos["l-hand"]
		var mid: Vector3 = b.joint_pos["l-finger-3-1"]
		var way: Vector3 = (mid - wr).normalized()
		for q in d.tris["body"]:
			var i := d.rpos[q]
			if p[i].z > wr.z * 0.5 and (p[i] - wr).length() < 1.4 * b.H:
				tip = maxf(tip, (p[i] - wr).dot(way))
		var reach: float = 2.0 * (absf(sh.z) + arm + tip)
		var got := HumanFrame.read(r, d, p, b.shape_joints, b.H)
		var want := HumanFrame.goal(r)
		var cm := HumanFrame.centimeters(r)
		var kg := HumanFrame.kilos(r, d, p, b.H)
		var row := [key, f.division, int(f.is_female()), f.height_cm, f.reach_cm, "%.1f" % float(r.face.weight_kg), "%.1f" % f.natural_kg, "%.4f" % r.height_k, "%.4f" % top, "%.4f" % low, "%.4f" % reach, "%.4f" % absf(sh.z), "%.4f" % cm, "%.1f" % kg, "%.2f" % float(r.face.muscle), "%.3f" % AthleteAnatomy.fight_fat(r.face)]
		for k: String in ["shoulder", "chest", "waist", "hips", "arm", "forearm", "thigh", "calf", "neck"]:
			row.append("%.1f" % float(got[k]))
			row.append("%.1f" % float(want[k]))
		row.append("%.4f" % (b.joint_pos["l-upper-leg"].y - low))
		row.append(int(r.face.anatomy.has("medida")))
		row.append("%.3f" % float(r.face.anatomy.get("perna", 0.0)))
		var el: Vector3 = b.joint_pos["l-elbow"]
		var sk := AthleteAnatomy.measure(r.face, f.height_cm, f.reach_cm)
		for v: float in [sh.y - low, el.y - low, wr.y - low, sh.distance_to(el), el.distance_to(wr), tip, (r.thigh_length + r.shin_length + r.torso_length + r.neck_length + 1.0) * b.H, r.upper_arm * b.H, r.forearm * b.H, sk.socket_span * b.H]:
			row.append("%.4f" % v)
		out.store_line(",".join(row.map(func(x: Variant) -> String: return str(x))))
		holder.free()
	print("fim ", names.size())
	quit()
