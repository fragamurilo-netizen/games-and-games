extends Node
## Conta quantos quadros têm braço ou mão dentro do próprio tronco ou da coxa, e em que movimento.
## bash tools/run.sh corpo_test --ev=fut_m,basq_m [--max=18] [--sd=1] [--sem]     (--sem desliga a correção, para comparar)
const Bn := preload("res://scripts/athlete/bones.gd")
const FUNDO := 0.018               # metros dentro da pele para contar


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s == "--sem":
			Athlete.desvia = false
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	for id: String in str(a.get("ev", "fut_m")).split(","):
		await _run(id, a)
	get_tree().quit()


func _run(id: String, a: Dictionary) -> void:
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(id)
	Sport.draw_anim = true
	Cast.stub = true
	Athlete.lod = false
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", int(a.get("sd", 1))), hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var end := [false]
	s.finished.connect(func(_r: Array) -> void: end[0] = true)
	var mx := float(a.get("max", 18))
	var tt := 0.0
	var n := 0
	var ruim := 0
	var pior := 0.0
	var onde := {}
	var cruz := 0                    # canelas ou pés um dentro do outro
	var pc := {}
	var pes := {}                    # último lugar da planta de cada pé: atleta -> [Vector3, Vector3]
	var ap := Vector4.ZERO           # soma do deslize do apoio, quadros, quadros patinando, quadros sem trava
	while tt < mx and not end[0]:
		Ctl.poll()
		s.step(1.0 / 60.0)
		tt += 1.0 / 60.0
		for at: Athlete in s.ath:
			# deslize do pé que sustenta o corpo ao correr em campo
			if not is_instance_valid(at) or not at.visible or at.mode != 3 or s.phase != "play":
				pes.erase(at)
				continue
			var f := [at.global_transform * at.bone_pos_local(28), at.global_transform * at.bone_pos_local(29)]
			var ant: Variant = pes.get(at)
			pes[at] = f
			if ant == null or at._nv.length() < 0.8:
				continue
			var k := 0 if (f[0] as Vector3).y < (f[1] as Vector3).y else 1
			if (f[k] as Vector3).y - at.global_position.y > (at.gp[28 + k] as Vector3).y + 0.012:
				continue
			var d := (f[k] as Vector3) - (ant[k] as Vector3)
			var v := Vector2(d.x, d.z).length() * 60.0
			ap += Vector4(v, 1, 1 if v > 0.6 else 0, 0 if at._lk_on[k] else 1)
		if int(tt * 60.0) % 3 != 0:
			continue
		for at: Athlete in s.ath:
			if not is_instance_valid(at) or not at.visible or at.mode == 4:
				continue
			n += 1
			var P := PackedVector3Array()
			var Q: Array[Quaternion] = []
			for b in 19:
				var x := at.sk.get_bone_global_pose(b)
				P.append(x.origin)
				Q.append(x.basis.get_rotation_quaternion())
			var vol: PackedFloat32Array = at.body["L"]["volume"]
			var pega := 0.0
			for lado in 2:
				if at.held[lado]:
					continue
				var k := Bn.BRACO_E if lado == 0 else Bn.BRACO_D
				for p: Vector3 in [P[k + 1], P[k + 2], P[k + 1].lerp(P[k + 2], 0.5), P[k + 2] + Q[k + 2] * at.palm_local(lado)]:
					pega = maxf(pega, Volume.push(vol, at.gp, P, Q, p, 0.0).length())
			pior = maxf(pior, pega)
			var perto := INF
			for q: Array in [[P[Bn.CANELA_E], P[Bn.PE_E], P[Bn.CANELA_D], P[Bn.PE_D]]]:
				var pts := Geometry3D.get_closest_points_between_segments(q[0], q[1], q[2], q[3])
				perto = minf(perto, (pts[0] as Vector3).distance_to(pts[1]))
			if perto < 0.070 * at.hip_h / 0.95:
				cruz += 1
				var nc := "%s/%d" % [at.clip, at.mode]
				pc[nc] = int(pc.get(nc, 0)) + 1
			if pega > FUNDO:
				ruim += 1
				var nm := "%s/%d%s%s" % [at.clip, at.mode, "+" + at.emo if at.emo != "" else "", "+ik" if not at.ik.is_empty() else ""]
				onde[nm] = int(onde.get(nm, 0)) + 1
	var tops: Array = onde.keys()
	tops.sort_custom(func(x: String, y: String) -> bool: return onde[x] > onde[y])
	var tx := ""
	for k in mini(6, tops.size()):
		tx += " %s=%d" % [tops[k], onde[tops[k]]]
	print("   pé de apoio desliza %.2f m/s em média, %.0f%% dos quadros acima de 0,6 m/s, %.0f%% sem trava" % [ap.x / maxf(ap.y, 1), 100.0 * ap.z / maxf(ap.y, 1), 100.0 * ap.w / maxf(ap.y, 1)])
	print("   pernas cruzadas %.2f%% %s" % [100.0 * cruz / maxi(n, 1), pc])
	print("%-12s %5d corpos, %5.2f%% com braço dentro, pior %.1f cm |%s" % [id, n, 100.0 * ruim / maxi(n, 1), pior * 100.0, tx])
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
