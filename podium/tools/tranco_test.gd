extends Node
## Mede a qualidade do movimento numa prova jogada pelo robô, sem tela, com a animação ligada:
##  * trancos: giro de um osso que muda mais de LIM rad/s de um quadro para o outro (por atleta e minuto);
##  * patinada: velocidade média do pé que está apoiado no chão (m/s);
##  * custo: µs por atleta e quadro.
## bash tools/run.sh tranco_test --ev=fut_m,volei_m [--sd=1] [--max=40] [--quem=1|pernas] (lista cada tranco de braço ou de perna)
const LIM := 25.0
const B := [2, 4, 6, 7, 10, 11, 13, 14, 16, 17]

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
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
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	Athlete.lod = OS.has_environment("LOD")      # LOD=1: como no jogo; sem ele mede todos os quadros
	hud.set_process(false)
	var ps := Roster.make(ev, "BRA", int(a.get("sd", 1)))
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var end := [false]
	s.finished.connect(func(_r: Array) -> void: end[0] = true)
	var mx := float(a.get("max", 40))
	var dt := 1.0 / 60.0
	var mem := {}
	var jolts := 0
	var worst := 0.0
	var n := 0
	var slip := 0.0
	var sn := 0
	var us := 0
	var tt := 0.0
	var who := {}
	var boia := 0
	var osso := {}
	var pat := {}
	while tt < mx and not end[0]:
		Ctl.poll()
		s.visible = true
		var t0 := Time.get_ticks_usec()
		s.step(dt)
		us += Time.get_ticks_usec() - t0
		tt += dt
		if s.phase == "intro":
			continue
		for i in s.ath.size():
			var at: Athlete = s.ath[i]
			if not is_instance_valid(at) or not at.visible:
				mem.erase(i)
				continue
			n += 1
			# corpo deitado sem nada perto do chão: alguém boiando (só faz sentido nos esportes de chão)
			var low := INF
			for b in 19:
				low = minf(low, (at.global_transform * at.sk.get_bone_global_pose(b)).origin.y)
			if low > 0.28 and absf(at.sk.get_bone_global_pose(1).basis.y.y) < 0.6:
				boia += 1
				if boia % 5 == 1 and OS.has_environment("RASTRO"):
					print("  boiando t=%.2f atleta %d %s/%d altura %.2f no %.2f quadril %.2f off %.2f dip %.2f emo %s %.2f" % [s.t, i, at.clip, at.mode, low, at.global_position.y, at.pose.hip.y, at.hip_offset.y, at.dip.y, at.emo, at._emo_lift])
			var q: Array = []
			for b: int in B:
				q.append(at.sk.get_bone_pose_rotation(b))
			var ft: Array = [at.bone_pos(28), at.bone_pos(29)]
			var m: Dictionary = mem.get(i, {})
			var w: Array = []
			var far := not m.is_empty() and (at.global_position - (m["p"] as Vector3)).length() > 1.0
			if not m.is_empty() and not far:
				var hit := false
				for k in B.size():
					var d := (m["q"][k] as Quaternion).inverse() * (q[k] as Quaternion)
					var sg := -1.0 if d.w < 0.0 else 1.0
					w.append(Vector3(d.x, d.y, d.z) * 2.0 * sg / dt)
					if not (m["w"] as Array).is_empty():
						var j := ((w[k] as Vector3) - (m["w"][k] as Vector3)).length()
						worst = maxf(worst, j)
						if j > LIM:
							hit = true
							osso[B[k]] = int(osso.get(B[k], 0)) + 1
							if str(a.get("quem", "")) == "pernas" and B[k] in [13, 14, 16, 17]:
								print("t=%.3f atl %2d %-10s %5.0f rad/s  %s" % [tt, i, Athlete.Bn.NAMES[B[k]], j, "/".join([at.clip, str(at.mode), at.emo])])
							if str(a.get("quem", "")) == "1" and B[k] in [6, 7, 10, 11]:
								var lado := "mao_e" if B[k] < 9 else "mao_d"
								var g: Dictionary = at.ik.get(lado, {})
								print("t=%.3f atl %2d %-12s %5.0f rad/s  %s  w %.2f reach %.2f polo %s idade %.2f held %s dt_alvo %.3f" % [tt, i, Athlete.Bn.NAMES[B[k]], j, "/".join([at.clip, str(at.mode), at.emo]), float(g.get("w", -1.0)), at._reach[0 if B[k] < 9 else 1], str(g.get("polo", "-")).left(24), at.acabamento._idade[0 if B[k] < 9 else 3], at.held[0 if B[k] < 9 else 1], ((g.get("pos", Vector3.ZERO) as Vector3) - (m.get("alvo", {}).get(lado, Vector3.ZERO) as Vector3)).length()])
				if hit:
					jolts += 1
					var nm := "%s/%d%s%s%s" % [at.clip, at.mode, "+ik" if not at.ik.is_empty() else "", "+" + at.emo if at.emo != "" else "", "~" if at.inertia.on else ""]
					who[nm] = int(who.get(nm, 0)) + 1
				for f in 2:
					var y: float = (ft[f] as Vector3).y - at.global_position.y
					var y0: float = (m["f"][f] as Vector3).y - at.global_position.y
					if y < 0.035 and y0 < 0.035:
						var d := (ft[f] as Vector3) - (m["f"][f] as Vector3)
						var sl := Vector2(d.x, d.z).length() / dt
						slip += sl
						var pk := "%s/%d" % [at.clip if at.mode == 0 else "rig", at.mode]
						var pv: Vector2 = pat.get(pk, Vector2.ZERO)
						pat[pk] = pv + Vector2(sl, 1)
						sn += 1
			var alvo := {}
			for k: String in ["mao_e", "mao_d"]:
				if at.ik.has(k):
					alvo[k] = at.ik[k].get("pos", Vector3.ZERO)
			mem[i] = {"q": q, "w": w, "f": ft, "p": at.global_position, "alvo": alvo}
	var mins := maxf(n * dt / 60.0, 0.001)
	var tops: Array = who.keys()
	tops.sort_custom(func(x: String, y: String) -> bool: return who[x] > who[y])
	var tx := ""
	for k in mini(9, tops.size()):
		tx += " %s=%d" % [tops[k], who[tops[k]]]
	var bx := ""
	for b: int in osso:
		bx += " %s=%d" % [Athlete.Bn.NAMES[b], osso[b]]
	var px := ""
	for k2: String in pat:
		px += " %s=%.2f(%d)" % [k2, pat[k2].x / pat[k2].y, int(pat[k2].y)]
	print("   ossos:", bx, "\n   patina:", px, "  quadros boiando: ", boia)
	print("%-14s %5.1f s  trancos %6.1f/min  pior %5.0f rad/s  patina %.3f m/s  custo %.0f µs |%s" % [id, tt, jolts / mins, worst, slip / maxi(sn, 1), float(us) / maxi(n, 1), tx])
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
