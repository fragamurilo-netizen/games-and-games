extends SceneTree
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
func _arg(k: String, base := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return base
func _initialize() -> void:
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "7"))
	var f := FighterGenerator.make(w, _arg("div", "M77"), 78.0, 0, false, "BRA")
	var rig := Studio._studio_rig(w, f, 0)
	var holder := Node3D.new()
	root.add_child(holder)
	var b := Human3D.make(rig, holder)
	var cm := HumanFrame.centimeters(rig)
	print("cm por unidade ", cm, " H ", b.H, " unit ", b.unit, " mão ", b.rest_len[Human3D.B_HAND], " -> ", float(b.rest_len[Human3D.B_HAND]) / b.H * cm)
	for open: float in [0.0, 0.25, 1.0]:
		var s := 0
		var n := b.skel.get_bone_count()
		var m: Array[Transform3D] = []
		for i in n: m.append(b.rests[i])
		for q in 5:
			for k in 3:
				var i := s * 15 + q * 3 + k
				var id := Human3D.B_FING + i
				var up := Human3D.parent_of(id)
				var turn := b._fist[i].slerp(b._finger_rest[i], open)
				var rest := b.skel.get_bone_rest(id)
				m[id] = m[up] * Transform3D(Basis(turn), rest.origin)
		var hand := b.rests[Human3D.B_HAND + s].orthonormalized().affine_inverse()
		var k := cm / b.H
		var out := b.shape_pos.duplicate()
		for i in out.size():
			var p := Vector3.ZERO
			for c in 4:
				var wt := Human3D._skin_weights[i * 4 + c]
				if wt > 0.0:
					var bone := Human3D._skin_bones[i * 4 + c]
					p += (m[bone] * b._inv[bone] * b.shape_pos[i]) * wt
			out[i] = hand * p * k
		var g := FileAccess.open("%s_%d.bin" % [_arg("saida", OS.get_temp_dir().path_join("corpo3d/mao")), int(open * 100)], FileAccess.WRITE)
		g.store_32(out.size()); g.store_32(20 + 1)
		g.store_buffer(out.to_byte_array())
		for q in 5:
			for c in 3:
				var o: Vector3 = hand * m[Human3D.B_FING + s * 15 + q * 3 + c].origin * k
				g.store_float(o.x); g.store_float(o.y); g.store_float(o.z)
			var t: Transform3D = m[Human3D.B_FING + s * 15 + q * 3 + 2]
			var tip: Vector3 = hand * (t.origin + t.basis.y.normalized() * float(b.rest_len[Human3D.B_FING + s * 15 + q * 3 + 2])) * k
			g.store_float(tip.x); g.store_float(tip.y); g.store_float(tip.z)
		var e: Vector3 = hand * b.rest_pos[Human3D.B_ELBOW + s] * k
		g.store_float(e.x); g.store_float(e.y); g.store_float(e.z)
	# Tudo que a mão precisa para posar fora do jogo: pontos em repouso, ossos e pesos.
	var g2 := FileAccess.open(_arg("saida", OS.get_temp_dir().path_join("corpo3d/mao")) + ".maos", FileAccess.WRITE)
	var k2 := cm / b.H
	g2.store_32(b.shape_pos.size()); g2.store_32(b.skel.get_bone_count())
	g2.store_buffer(b.shape_pos.to_byte_array())
	for i in b.skel.get_bone_count():
		var t := b.rests[i]
		for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			g2.store_float(c.x); g2.store_float(c.y); g2.store_float(c.z)
	for i in b.skel.get_bone_count(): g2.store_float(float(b.rest_len[i]))
	g2.store_buffer(Human3D._skin_bones.to_byte_array()); g2.store_buffer(Human3D._skin_weights.to_byte_array())
	g2.store_float(k2)
	quit()
