extends SceneTree
## godot --headless --path . --script res://tools/gait_probe.gd -- [--secs=40] [--seeds=3]
## Mede a movimentação em pé de lutas de verdade do motor tocadas no palco 2D:
## passos por segundo, quanto o quadril anda sobre os pés parados (patinar),
## pé plantado que escorrega, largura da base e balanço do quadril.

const PAIRS := [["boxe", "muay_thai"], ["wrestling", "jiu_jitsu"], ["karate", "kickboxing"], ["mma", "mma"]]


func _initialize() -> void:
	var secs := 40.0
	var seeds := 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--seeds="):
			seeds = int(a.get_slice("=", 1))
	var tot := {"cx": 0.0, "frames": 0, "steps": 0, "glide": 0, "slip": 0, "slip_max": 0.0, "width": 0.0, "travel": 0.0, "bob": 0.0, "still": 0, "knee": 0.0}
	for p: Array in PAIRS:
		for s in seeds:
			var m: Dictionary = await _run(String(p[0]), String(p[1]), 11 + s * 7, secs)
			for k: String in tot.keys():
				if k == "slip_max":
					tot[k] = maxf(float(tot[k]), float(m[k]))
				elif tot.has(k):
					tot[k] += m[k]
			print("  %s x %s semente %d: espaco %.2f..%.2f centro_U/s=%.2f passos/s=%.2f quadril_U/s=%.2f orbita_max=%.2f lane_max=%.2f" % [p[0], p[1], s, m.space_min, m.space_max, float(m.cx) / maxf(1.0, float(m.frames)) * 120.0, float(m.steps) / maxf(1.0, float(m.frames)) * 120.0, float(m.travel) / maxf(1.0, float(m.frames)) * 120.0, m.orb, m.lane])
	var f := maxf(1.0, float(tot.frames))
	var sec := f / 60.0
	print("RESUMO quadros=%d s=%.0f passos/s=%.2f deslize_quadril=%.1f%% pe_escorrega=%.2f%% (max %.3f U) base/perna=%.2f quadril_U/s=%.2f centro_U/s=%.2f balanco=%.3f parado=%.1f%% joelho=%.0f" % [
		int(f), sec, float(tot.steps) / sec, 100.0 * float(tot.glide) / f, 100.0 * float(tot.slip) / f, float(tot.slip_max),
		float(tot.width) / f, float(tot.travel) / sec, float(tot.cx) / sec * 2.0, float(tot.bob) / f, 100.0 * float(tot.still) / f, float(tot.knee) / f])
	# Limites da 3.47: a dupla anda pelo octógono, o pé apoiado não
	# escorrega e o quadril quase nunca passa por cima dos dois pés parados.
	var bad := float(tot.slip) / f > 0.005 or float(tot.glide) / f > 0.06 or float(tot.cx) / sec * 2.0 < 0.2 or float(tot.steps) / sec < 2.0
	if bad:
		printerr("Movimentação fora dos limites")
	quit(1 if bad else 0)


func _run(ba: String, bb: String, seed_v: int, secs: float) -> Dictionary:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	for i in 2:
		e.plans[i]["jogo"] = 0
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(568, 384)
	root.add_child(st)
	await process_frame
	st.set_process(false)
	st.intro = false
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var real := 0.0
	e.begin_round()
	var m := {"frames": 0, "steps": 0, "glide": 0, "slip": 0, "slip_max": 0.0, "width": 0.0, "travel": 0.0, "bob": 0.0, "still": 0, "knee": 0.0, "cx": 0.0, "orb": 0.0, "lane": 0.0, "space_min": 9.0, "space_max": -9.0}
	var last := [{}, {}]
	var still_t := [0.0, 0.0]
	while real < secs and e.round_live:
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(dt)
		real += dt
		var act := String(st._act.get("type", ""))
		var sp := float(st.st.get("space", 0.0))
		m.space_min = minf(float(m.space_min), sp)
		m.space_max = maxf(float(m.space_max), sp)
		var standing: bool = String(st.st.get("pos", "")) == "solto" and act in ["", "move", "pausa", "estudo"] and real > 2.0
		if standing:
			m.orb = maxf(float(m.orb), absf(float(st.rigs[0].pose.get("orbit", 0.0))))
			m.lane = maxf(float(m.lane), absf(float(st.st.get("lane", 0.0))))
			m.cx += absf(st._cx - float(m.get("_lcx", st._cx)))
		m["_lcx"] = st._cx
		for i in 2:
			var rg: Rig2D = st.rigs[i]
			var leg := (rg.thigh_length + rg.shin_length) * rg.height_k
			var j := rg.joints(0.0, 0.0, 1.0)
			var now := {"px": rg.px + float(rg.pose.get("x", 0.0)) * rg.dir, "nl": float(rg.feet.nl), "fl": float(rg.feet.fl),
				"hy": (j.hip as Vector2).y, "sl": rg.steps_landed}
			var before: Dictionary = last[i]
			last[i] = now
			if not standing or before.is_empty() or not rg.plant:
				continue
			m.frames += 1
			var v := absf(float(now.px) - float(before.px)) / dt
			m.travel += absf(float(now.px) - float(before.px))
			var swinging := false
			for sd: String in ["nl", "fl"]:
				var air := not (rg._fstep[sd] as Dictionary).is_empty() or float(rg.feet_up[sd]) > 0.001 or float(rg._free_w[sd]) > 0.06
				if bool(before.get("air_" + sd, false)) and not air:
					m.steps += 1
				now["air_" + sd] = air
				if air:
					swinging = true
				elif not bool(before.get("air_" + sd, false)):
					var d := absf(float(now[sd]) - float(before[sd]))
					if d > 0.004:
						m.slip += 1
						if OS.get_environment("GAIT_DEBUG") != "":
							var fk: Dictionary = rg._foot_fk()
							print("slip d=%.3f reach=%.2f act=%s up=%.2f free=%.2f fk_h=%.2f other_air=%s" % [d, absf(float(fk.base) - float(now[sd])) / leg, act, float(rg.feet_up[sd]), float(rg._free_w[sd]), float(fk[sd][1]), str(swinging)])
						m.slip_max = maxf(float(m.slip_max), d)
			if v > 0.9 and not swinging:
				m.glide += 1
			if v < 0.15 and not swinging:
				still_t[i] += dt
			else:
				still_t[i] = 0.0
			if still_t[i] > 0.8:
				m.still += 1
			m.width += absf(float(now.nl) - float(now.fl)) / leg
			m.bob += absf(float(now.hy) - float(before.hy)) / dt / leg * dt
			var lead := rg.lead() + "l"
			var a: Vector2 = j.hip
			var kn: Vector2 = j[lead + "_kn"]
			var an: Vector2 = j[lead + "_an"]
			m.knee += absf(rad_to_deg((a - kn).angle_to(an - kn)))
	st.queue_free()
	await process_frame
	return m
