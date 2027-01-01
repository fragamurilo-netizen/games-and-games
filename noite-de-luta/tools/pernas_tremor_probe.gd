extends SceneTree
## Mede a tremedeira das pernas na luta 3D: quantas vezes por segundo joelho, tornozelo e ponta do pé
## invertem o sentido do movimento (vai e volta em quadros seguidos) e de quantos centímetros.
## Gente parada na guarda inverte poucas vezes por segundo, e devagar. Tremedeira é inversão a cada 1 ou 2 quadros.
## godot --headless --path . --script res://tools/pernas_tremor_probe.gd -- [--par=alex-pereira,magomed-ankalaev]
##   [--escolas=boxe:muay_thai] [--semente=5] [--de=0] [--ate=60] [--piores=8] [--teto=0]
## Com `--par` usa dois atletas do Mundo real (com o estilo próprio); com `--escolas`, dois gerados.
## `--teto=N` reprova se cada atleta der mais de N passos por segundo na guarda ou se mais de 35% deles forem curtos.
## `--raiz`, `--curtos` e `--tremidas` mostram de onde vem cada passo, os passos curtos e as tremidas que sobram.
## Chaves para separar a causa: NDL_SEM_GUARDA_PROPRIA=1 (guarda da escola), CAGEPULSE_SEM_FIRMAR=1 (sem o passo que firma).

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0
const CM := 21.5
## Abaixo disto o ponto está parado (ruído de conta).
const QUIET := 0.12
const PARTS := ["joelho", "tornozelo", "ponta"]
## Ponta do pé acima disto, em cm, está no ar.
const AIR := 1.2
## Passo com até estes quadros no ar (a 60 por segundo) é curto demais para gente: um passo de luta leva de 0,2 a 0,4 s.
const SHORT := 7
## Pé apoiado andando mais rápido que isto, em cm por segundo, escorrega à vista.
const SLIDE := 30.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var pair := PackedStringArray()
	var schools := PackedStringArray(["boxe", "muay_thai"])
	var seed_v := 5
	var from := 0.0
	var to := 60.0
	var worst_n := 8
	var cap := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--par="):
			pair = a.substr(6).split(",")
		elif a.begins_with("--escolas="):
			schools = a.substr(10).split(":")
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
		elif a.begins_with("--de="):
			from = float(a.substr(5))
		elif a.begins_with("--ate="):
			to = float(a.substr(6))
		elif a.begins_with("--piores="):
			worst_n = int(a.substr(9))
		elif a.begins_with("--teto="):
			cap = float(a.substr(7))
	var w: GameWorld
	var fa: Fighter
	var fb: Fighter
	if pair.size() == 2:
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		var cast := {}
		for f: Fighter in w.fighters.values():
			if RealWorld.is_real_fighter(f) and not f.retired:
				cast[OwnStyle.key(f)] = f
		if not cast.has(pair[0]) or not cast.has(pair[1]):
			print("par desconhecido")
			quit(1)
			return
		fa = cast[pair[0]]
		fb = cast[pair[1]]
	else:
		w = GameWorld.new()
		w.rng.seed = seed_v
		fa = FighterGenerator.make(w, "M77", 74.0, 0, false, "BRA")
		fb = FighterGenerator.make(w, "M77", 74.0, 0, false, "USA")
		fa.base = schools[0]
		fb.base = schools[1]
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var clock := 0.0
	var bi := 0
	var real := 0.0
	# Por atleta e por ponto (6 pontos: joelho, tornozelo e ponta de cada perna): posição e passo anteriores.
	var was: Array = [[], []]
	var step: Array = [[], []]
	# A ponta de cada pé na lona de verdade: o octógono gira embaixo da dupla.
	var soles: Array = [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
	# Quadros desde a última inversão de cada ponto: duas inversões em até 3 quadros é tremida (acima de 10 por segundo).
	var since: Array = [[99, 99, 99, 99, 99, 99], [99, 99, 99, 99, 99, 99]]
	# Passos: pé no ar (ponta acima de AIR cm), quantos pés saíram da lona e por quantos quadros ficaram no ar.
	var air: Array = [[0, 0], [0, 0]]
	var steps := 0
	var air_frames := 0
	var short_steps := 0
	var guard_frames := 0
	var shakes := {}
	var shake_list: Array = []
	var planted := 0
	var slides := 0
	var base_sum := 0.0
	var base_max := 0.0
	# Contagem por situação ("guarda", "golpe") e parte: [quadros, inversões, soma dos cm das inversões].
	var tally := {}
	# Janelas de 1 s: inversões somadas dos dois atletas, para achar os piores trechos.
	var windows := {}
	e.begin_round()
	while real < to and e.round_live:
		if not st.holding():
			clock += DT
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(DT)
		view._process(DT)
		real += DT
		if "--raiz" in OS.get_cmdline_user_args() and real >= from and real < from + 8.0:
			# De onde vem o passo: o ponto da lona embaixo do atleta A e a velocidade dele, em pernas por segundo.
			var wk = view._capture._walk[0]
			if wk._root.is_finite():
				print("raiz %.3f x %.3f z %.3f vel %.2f pé no ar %d fase %.2f ato %s" % [real, wk._root.x, wk._root.z, wk._speed.length(), wk._swing, wk._phase, String(st._act.get("type", "-"))])
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var p: PackedVector3Array = PackedVector3Array() if bool(fig.walking) else Steady.points(fig)
			var standing := String(st.st.get("pos", "")) == "solto" and not st.in_replay()
			if p.size() < 17 or not standing or real < from:
				was[i] = []
				step[i] = []
				air[i] = [0, 0]
				since[i] = [99, 99, 99, 99, 99, 99]
				continue
			var u := float(fig.joints.U)
			# Joelho em relação à bacia (o corpo inteiro andando não é tremedeira); pé em relação ao chão.
			var now: Array = []
			for s in 2:
				now.append((p[KN + s] - p[HIP]) / u * CM)
				now.append(p[AN + s] / u * CM)
				now.append(p[TO + s] / u * CM)
			var act: Dictionary = st._act
			var ctx := "golpe" if String(act.get("type", "")) in ["golpe", "queda"] else "guarda"
			if ctx == "guarda":
				guard_frames += 1
				var base_now := (now[2] as Vector3).distance_to(now[5] as Vector3)
				base_sum += base_now
				base_max = maxf(base_max, base_now)
				for leg in 2:
					var up := (now[leg * 3 + 2] as Vector3).y > AIR
					if not up and (was[i] as Array).size() == 6 and ((was[i] as Array)[leg * 3 + 2] as Vector3).y <= AIR:
						# Pé na lona que anda: escorregão, em cm por segundo.
						var slid := (view.on_canvas(p[TO + leg]) / u * CM - (soles[i][leg] as Vector3)) * Vector3(1, 0, 1)
						planted += 1
						if slid.length() / DT > SLIDE:
							slides += 1
					if up:
						air[i][leg] = int(air[i][leg]) + 1
					elif int(air[i][leg]) > 0:
						steps += 1
						air_frames += int(air[i][leg])
						if int(air[i][leg]) <= SHORT:
							short_steps += 1
							if "--curtos" in OS.get_cmdline_user_args():
								var wk = view._capture._walk[i]
								print("curto %.2f %s perna %d quadros %d ato %s próprio %s gesto %s firme %.2f" % [real, "AB"[i], leg, int(air[i][leg]), String(act.get("type", "-")), str(wk._own), str(view._capture._gesture[i]).left(40), float(view._capture._firm[i])])
						air[i][leg] = 0
			else:
				air[i] = [0, 0]
			var old: Array = was[i]
			var moved: Array = []
			if old.size() == 6:
				for n in 6:
					moved.append((now[n] as Vector3) - (old[n] as Vector3))
				var before: Array = step[i]
				for n in 6:
					var key := "%s/%s" % [ctx, PARTS[n % 3]]
					var row: Array = tally.get(key, [0, 0, 0.0])
					row[0] = int(row[0]) + 1
					if before.size() == 6:
						var a: Vector3 = before[n]
						var b: Vector3 = moved[n]
						since[i][n] = int(since[i][n]) + 1
						if a.length() > QUIET and b.length() > QUIET and a.dot(b) < -0.3 * a.length() * b.length():
							if int(since[i][n]) <= 3:
								shakes[key] = int(shakes.get(key, 0)) + 1
								if ctx == "guarda":
									shake_list.append([minf(a.length(), b.length()), real, i, PARTS[n % 3], String(act.get("type", "-")), float(view._capture._firm[i]), int(view._capture._walk[i]._swing), float(view._capture._walk[i]._phase), float(view._capture._walk[i]._idle), n])
							since[i][n] = 0
							row[1] = int(row[1]) + 1
							row[2] = float(row[2]) + minf(a.length(), b.length())
							if ctx == "guarda":
								var slot := int(real)
								var wrow: Array = windows.get(slot, [0, 0.0, i, PARTS[n % 3]])
								wrow[0] = int(wrow[0]) + 1
								if minf(a.length(), b.length()) > float(wrow[1]):
									wrow[1] = minf(a.length(), b.length())
									wrow[2] = i
									wrow[3] = PARTS[n % 3]
								windows[slot] = wrow
					tally[key] = row
			was[i] = now
			step[i] = moved
			soles[i] = [view.on_canvas(p[TO]) / u * CM, view.on_canvas(p[TO + 1]) / u * CM]
	print("TREMEDEIRA DAS PERNAS · %s x %s · semente %d · %.0f a %.0f s" % [fa.display_name(), fb.display_name(), seed_v, from, real])
	var guard_s := maxf(float(guard_frames) * DT, 0.001)
	print("  passos na guarda: %.2f por segundo por atleta, %.2f s no ar em média, %.0f%% com até %d quadros no ar" % [
		float(steps) / guard_s, float(air_frames) * DT / maxf(float(steps), 1.0), 100.0 * float(short_steps) / maxf(float(steps), 1.0), SHORT])
	print("  pé na lona escorregando a mais de %.0f cm/s: %.1f%% dos quadros · base média %.0f cm, máxima %.0f cm" % [
		SLIDE, 100.0 * float(slides) / maxf(float(planted), 1.0), base_sum / maxf(float(guard_frames), 1.0), base_max])
	print("  situação/ponto        quadros  inversões/s  cm por inversão  tremidas/s")
	var fails := 0
	var keys := tally.keys()
	keys.sort()
	for key: String in keys:
		var row: Array = tally[key]
		# Cada quadro conta duas pernas de um atleta: segundos de perna = quadros / 60.
		var per_s := float(row[1]) / maxf(float(row[0]) * DT, 0.001)
		var size := float(row[2]) / maxf(float(row[1]), 1.0)
		var shake_s := float(int(shakes.get(key, 0))) / maxf(float(row[0]) * DT, 0.001)
		print("  %-20s %8d %11.2f %14.2f %11.2f" % [key, int(row[0]), per_s, size, shake_s])

	# Teto: passos por segundo por atleta na guarda, e no máximo 35% deles curtos.
	if cap > 0.0 and (float(steps) / guard_s > cap or float(short_steps) > 0.35 * float(steps)):
		fails += 1
	var slots := windows.keys()
	slots.sort_custom(func(x: int, y: int) -> bool: return int((windows[x] as Array)[0]) > int((windows[y] as Array)[0]))
	print("  piores segundos na guarda (tempo de tela, inversões, maior vai e volta em cm, quem, ponto)")
	for slot: int in slots.slice(0, worst_n):
		var wrow: Array = windows[slot]
		print("   %4d s  %3d  %.1f cm  %s  %s" % [slot, int(wrow[0]), float(wrow[1]), "A" if int(wrow[2]) == 0 else "B", String(wrow[3])])
	if "--tremidas" in OS.get_cmdline_user_args():
		shake_list.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		var by_act := {}
		for row: Array in shake_list:
			by_act[row[4]] = int(by_act.get(row[4], 0)) + 1
		print("  tremidas na guarda por ato: ", by_act)
		# Onde a tremida acontece: com um pé no ar (e se é na perna do passo), logo depois do pouso ou parado.
		var fly := 0
		var land := 0
		var still := 0
		var same := 0
		for row: Array in shake_list:
			if int(row[6]) >= 0:
				fly += 1
				if int(row[9]) / 3 == int(row[6]):
					same += 1
			elif float(row[8]) < 0.12:
				land += 1
			else:
				still += 1
		print("  tremidas: %d com um pé no ar (%d na perna do passo), %d até 0,12 s depois do pouso, %d parado" % [fly, same, land, still])
		for row: Array in shake_list.slice(0, 14):
			print("   %.1f cm  %.2f s  %s  %s  ato %s  firme %.2f" % [float(row[0]), float(row[1]), "AB"[int(row[2])], String(row[3]), String(row[4]), float(row[5])])
	print("pernas_tremor_probe: %s" % ("ok" if fails == 0 else "passos acima do teto"))
	quit(1 if fails > 0 else 0)
