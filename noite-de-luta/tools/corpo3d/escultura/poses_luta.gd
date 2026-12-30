extends SceneTree
## Grava as matrizes de pele de uma luta de verdade para pesos_novo.py, uma vez por letra de a a h.
## godot --headless --path . --script res://tools/corpo3d/escultura/poses_luta.gd -- --semente=7 --div=M77 --par=boxe,jiu_jitsu --saida=$CORPO3D_DIR/ge_a
func _arg(k: String, base := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return base
func _grava(b: Human3D, g: FileAccess) -> void:
	for k in b.skel.get_bone_count():
		var t := b.skel.get_bone_global_pose(k)
		for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			g.store_float(c.x); g.store_float(c.y); g.store_float(c.z)
func _dir(theta: float, phi: float, side: float) -> Vector3:
	var a := deg_to_rad(theta)
	var b := deg_to_rad(phi)
	return Vector3(sin(a) * sin(b), -cos(a), sin(a) * cos(b) * side)
func _sinteticas(view: FightView3D, out: Array[FileAccess]) -> void:
	const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	for i in 2:
		var b: Human3D = view._figs[i].body
		var r: Rig2D = b.rig
		Studio._stand(b, r)
		_grava(b, out[i])
		var home := {}
		for k: int in b._limb: home[k] = (b._limb[k] as Array).duplicate()
		var chest: Basis = b._world[Body3D.B_CHEST].basis.orthonormalized()
		var pelvis: Basis = b._world[Body3D.B_PELVIS].basis.orthonormalized()
		for th: float in [8.0, 35.0, 62.0, 90.0, 122.0, 155.0]:
			for ph: float in [-35.0, 5.0, 45.0, 90.0, 122.0]:
				for s in 2:
					var side := 1.0 if s == 0 else -1.0
					var ua := Body3D.side_bone(s, Body3D.P_UARM)
					var th_b := Body3D.side_bone(s, Body3D.P_THIGH)
					var sh: Vector3 = home[ua][0] + chest * Vector3(0.10 * sin(deg_to_rad(th)) * sin(deg_to_rad(ph)), 0.13 * smoothstep(40.0, 150.0, th), 0.0)
					if th > 30.0 and ph > 0.0 and rnd.randf() < 0.6: sh += chest * (Human3D.SHRUG * Vector3(1.0, 1.0, side))
					var d := chest * _dir(th, ph, side)
					var el := sh + d * r.upper_arm
					var fold := rnd.randf_range(0.0, 1.0)
					var up := (chest * Vector3(0.75, 0.55, -0.25 * side)).normalized()
					var fd := (d * (1.05 - fold) + up * fold).normalized()
					b.pose_limb(ua, sh, el, up, float(home[ua][3]))
					b.pose_limb(ua + 1, el, el + fd * r.forearm, up, float(home[ua + 1][3]))
					b.pose_hand(s, fd.cross(Vector3.UP).normalized() * side + Vector3(0.01, 0.0, 0.02), 0.1)
					var lt := rnd.randf_range(0.0, 118.0)
					var lp := rnd.randf_range(-20.0, 110.0) if lt > 30.0 else rnd.randf_range(-180.0, 180.0)
					var ld := pelvis * _dir(lt, lp, side)
					var hp: Vector3 = home[th_b][0]
					var kn := hp + ld * r.thigh_length
					var front := (pelvis * Vector3(1.0, 0.0, 0.25 * side) - ld * ld.dot(pelvis * Vector3(1.0, 0.0, 0.25 * side)) + pelvis * Vector3(0.0, 0.6 * smoothstep(40.0, 100.0, lt), 0.0)).normalized()
					var bend := deg_to_rad(rnd.randf_range(4.0, 115.0))
					var axis := ld.cross(front).normalized()
					var sd := ld.rotated(axis, -bend)
					b.pose_limb(th_b, hp, kn, front, float(home[th_b][3]))
					b.pose_limb(th_b + 1, kn, kn + sd * r.shin_length, front, float(home[th_b + 1][3]))
				b.settle(Vector3.INF, Vector3(40.0, 6.0, 0.0))
				_grava(b, out[i])
	print("sinteticas 31")


func _initialize() -> void:
	AppSettings.fight_quality = 1
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "7"))
	var div := _arg("div", "M77")
	var bases := _arg("par", "boxe,jiu_jitsu").split(",")
	var fs: Array[Fighter] = []
	for i in 2:
		var f := FighterGenerator.make(w, div, 80.0, 0, false, ["BRA", "USA"][i])
		f.base = bases[i]
		fs.append(f)
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = w.rng.seed
	e.setup(fs[0], fs[1], 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fs[0], fs[1])
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(900, 600)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(900, 600)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var saida := _arg("saida", OS.get_temp_dir().path_join("corpo3d/poses"))
	var out: Array[FileAccess] = []
	for i in 2:
		var b: Human3D = view._figs[i].body
		var n := b.skel.get_bone_count()
		var g := FileAccess.open("%s_%d.pos" % [saida, i], FileAccess.WRITE)
		g.store_32(b.shape_pos.size()); g.store_32(n)
		g.store_buffer(b.shape_pos.to_byte_array())
		for k in n:
			var t := b.rests[k]
			for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
				g.store_float(c.x); g.store_float(c.y); g.store_float(c.z)
		g.store_buffer(Human3D._skin_bones.to_byte_array()); g.store_buffer(Human3D._skin_weights.to_byte_array())
		out.append(g)
	if _arg("sint", "1") == "1": _sinteticas(view, out)
	var clock := 0.0
	var bi := 0
	var now := 0.0
	var last := -9.0
	var count := 0
	var t0 := Time.get_ticks_msec()
	var step := float(_arg("passo", "0.4"))
	e.begin_round()
	while now < float(_arg("tempo", "60")) and e.round_live and Time.get_ticks_msec() - t0 < 80000:
		if not st.holding(): clock += 1.0 / 60.0
		while e.round_live and e.t <= clock: e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi]); bi += 1
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		now += 1.0 / 60.0
		if now - last < step: continue
		last = now
		count += 1
		for i in 2:
			var b: Human3D = view._figs[i].body
			for k in b.skel.get_bone_count():
				var t := b.skel.get_bone_global_pose(k)
				for c: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
					out[i].store_float(c.x); out[i].store_float(c.y); out[i].store_float(c.z)
	print("poses ", count, " tempo de luta %.1f s" % now)
	quit()
