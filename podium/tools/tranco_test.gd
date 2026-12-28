extends Node
## Mede a qualidade do movimento numa prova jogada pelo robô, sem tela, com a animação ligada:
##  * trancos: giro de um osso que muda mais de LIM rad/s de um quadro para o outro (por atleta e minuto);
##  * patinada: velocidade média do pé apoiado no chão ou relativa à madeira
##    no skate (m/s). A remada fica em uma medição separada sobre a pista;
##  * custo: µs por atleta e quadro.
## bash tools/run.sh tranco_test --ev=fut_m,volei_m [--sd=1] [--max=40] [--quem=1|pernas] (lista cada tranco de braço ou de perna)
const LIM := 25.0
const B := [2, 4, 6, 7, 10, 11, 13, 14, 16, 17]

## Ponto de apoio do calçado no referencial do shape, incluindo a
## inclinação da madeira sobre os eixos na curva. O osso é o que foi
## desenhado depois da inércia e da IK, não o alvo da pose.
static func deck_contact(shape: Transform3D, ankle: Transform3D, height: float, scale_k: float) -> Vector3:
	var sole := shape.affine_inverse() * (ankle * Vector3(0, -height, 0.048 * scale_k))
	if absf(sole.x) > 0.103 or sole.z < -0.406 or sole.z > 0.419:
		return Vector3.INF
	# Mesma concavidade e elevação de nose e tail de SkateRun._deck.
	var edge := absf(sole.z) - (0.013 if sole.z > 0.0 else 0.0)
	var bend := clampf((edge - 0.239) / 0.167, 0.0, 1.0)
	var top := 0.103 + bend * bend * (0.064 if sole.z > 0.0 else 0.055)
	top += 0.009 * pow(sole.x / 0.103, 2.0)
	return sole if absf(sole.y - top) < 0.035 else Vector3.INF


## Dois pés na tábua e, no terceiro canal, o pé de trás na pista
## durante a remada. Não mistura voo, queda e troca de apoio.
static func skate_feet(s: SkateRun, at: Athlete) -> Array:
	var out := [Vector3.INF, Vector3.INF, Vector3.INF]
	if s.phase != "play" or not s.acting or s.mode not in ["chao", "trilho", "fim"]:
		return out
	var shape := (s.board.get_node("Shape") as Node3D).global_transform
	for i in 2:
		var b := Athlete.Bn.PE_E if i == 0 else Athlete.Bn.PE_D
		var ankle := at.bone_xf(b)
		var height := (at.gp[b] as Vector3).y
		var scale_k := at.hip_h / 0.95
		if i == 0 and s.corpo.rema >= 0.0:
			var p := s.to_local(ankle * Vector3(0, -height, 0.048 * scale_k))
			if absf(p.y - s.H(p.x, p.z)) < 0.035:
				out[2] = p
		else:
			out[i] = deck_contact(shape, ankle, height, scale_k)
	return out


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
	# O acervo de passos tem um gerador próprio. Reinicie os dois
	# por prova, inclusive quando o mesmo ID aparece duas vezes.
	Athlete.rv.seed = int(a.get("sd", 1))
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
	var deck := s is SkateRun and not (s as SkateRun).bmx
	var push_speed := 0.0
	var pushes := 0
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
			var ft: Array = skate_feet(s as SkateRun, at) if deck else [at.bone_pos(28), at.bone_pos(29)]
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
				for f in ft.size():
					if deck:
						if ft[f] == Vector3.INF or m.f[f] == Vector3.INF:
							continue
						var move := (ft[f] as Vector3) - (m.f[f] as Vector3)
						if f == 2:
							push_speed += move.slide((s as SkateRun).n.normalized()).length() / dt
							pushes += 1
						else:
							var speed := Vector2(move.x, move.z).length() / dt
							var side := "trás" if f == 0 else "frente"
							pat[side] = (pat.get(side, Vector2.ZERO) as Vector2) + Vector2(speed, 1)
							slip += speed
							sn += 1
						continue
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
	if deck:
		var rem := "%.3f m/s em %d amostras" % [push_speed / pushes, pushes] if pushes > 0 else "sem contato registrado"
		print("   apoio relativo ao shape: %d amostras · remada na pista: %s" % [sn, rem])
	var speed_text := "%.3f m/s" % (slip / maxi(sn, 1)) if sn > 0 or not deck else "sem amostra"
	print("%-14s %5.1f s  trancos %6.1f/min  pior %5.0f rad/s  patina %s  custo %.0f µs |%s" % [id, tt, jolts / mins, worst, speed_text, float(us) / maxi(n, 1), tx])
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
