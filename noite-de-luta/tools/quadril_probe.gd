extends SceneTree
## godot --headless --path . --script res://tools/quadril_probe.gd -- [--secs=40] [--solto] [--csv=arquivo.csv]
## Mede a bacia na luta 3D de verdade do motor: quanto ela gira, tomba e balança por segundo enquanto
## ninguém bate, e a postura média da guarda (bacia empinada, joelho dobrado, largura da base).
## Quem luta fica com a bacia quieta entre um golpe e outro; o que gira é o golpe. A prova falha quando
## a guarda volta a rebolar. `--solto` só mostra os números.

const PAIRS := [["boxe", "muay_thai"], ["wrestling", "karate"], ["jiu_jitsu", "kickboxing"]]
## Limites da guarda parada (médias): giro, tombo e empino em graus por segundo; balanço em U por segundo.
const MAX_YAW := 36.0
const MAX_ROLL := 11.0
const MAX_PITCH := 11.0
const MAX_SLIDE := 0.40
const MAX_BOB := 0.52
## Postura: a bacia não empina mais que isto para trás (graus) e o joelho da guarda não passa disto.
const MAX_TILT := 13.0
const MAX_KNEE := 50.0
## Passos por segundo de cada atleta em pé: acima disto a guarda vira sapateado.
const MAX_STEPS := 3.5

var _fail := 0


func _initialize() -> void:
	var secs := 40.0
	var loose := false
	var csv: FileAccess = null
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a == "--solto":
			loose = true
		elif a.begins_with("--csv="):
			csv = FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var all := {}
	for n in PAIRS.size():
		var got: Dictionary = await _run(String(PAIRS[n][0]), String(PAIRS[n][1]), 11 + n * 7, secs, csv)
		for k: String in got:
			all[k] = (all.get(k, []) as Array) + (got[k] as Array)
	print("\nGUARDA PARADA, todos os pares (%d quadros)" % (all.yaw as Array).size())
	var rows := [["giro da bacia", "yaw", MAX_YAW, "°/s"], ["tombo da bacia", "roll", MAX_ROLL, "°/s"], ["empino da bacia", "pitch", MAX_PITCH, "°/s"],
		["quadril sobre os pés", "slide", MAX_SLIDE, "U/s"], ["sobe e desce", "bob", MAX_BOB, "U/s"], ["bacia empinada", "tilt", MAX_TILT, "°"], ["joelho da guarda", "knee", MAX_KNEE, "°"]]
	for row: Array in rows:
		var list: Array = all[row[1]]
		var mean := _mean(list)
		var ok: bool = mean <= float(row[2])
		print("  %-22s média %6.2f %s  p95 %6.2f  limite %5.1f  %s" % [row[0], mean, row[3], _p95(list), row[2], "ok" if ok else "FALHA"])
		if not ok and not loose:
			_fail += 1
	for row: Array in [["giro do peito", "chest", 40.0], ["balanço do tronco", "rock", 34.0]]:
		var mean := _mean(all[row[1]])
		var ok: bool = mean <= float(row[2])
		print("  %-22s média %6.2f °/s  p95 %6.2f  limite %5.1f  %s" % [row[0], mean, _p95(all[row[1]]), row[2], "ok" if ok else "FALHA"])
		if not ok and not loose:
			_fail += 1
	print("  base (pé a pé)         média %6.2f pernas" % _mean(all.base))
	var steps := _mean(all.steps)
	print("  passos por segundo     média %6.2f  limite %5.1f  %s" % [steps, MAX_STEPS, "ok" if steps <= MAX_STEPS else "FALHA"])
	if steps > MAX_STEPS and not loose:
		_fail += 1
	print("quadril_probe: %s" % ("ok" if _fail == 0 else "%d falha(s)" % _fail))
	quit(1 if _fail > 0 else 0)


static func _mean(list: Array) -> float:
	var s := 0.0
	for v: float in list:
		s += v
	return s / maxf(1.0, float(list.size()))


static func _p95(list: Array) -> float:
	if list.is_empty():
		return 0.0
	var copy := list.duplicate()
	copy.sort()
	return float(copy[mini(copy.size() - 1, int(copy.size() * 0.95))])


static func _wrap(a: float) -> float:
	return wrapf(a, -180.0, 180.0)


func _run(ba: String, bb: String, seed_v: int, secs: float, csv: FileAccess) -> Dictionary:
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
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	var dt := 1.0 / 60.0
	var clock := 0.0
	var bi := 0
	var real := 0.0
	var out := {"yaw": [], "roll": [], "pitch": [], "slide": [], "bob": [], "tilt": [], "knee": [], "chest": [], "base": [], "rock": []}
	var last := [{}, {}]
	var calm := [0, 0]
	var planted := [[true, true], [true, true]]
	var lifts := 0
	var stood := 0.0
	e.begin_round()
	while real < secs and e.round_live:
		if not st.holding():
			clock += dt
		while e.round_live and e.t <= clock:
			e.step_round()
		while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
			st.add_beat(e.beats[bi])
			bi += 1
		st._process(dt)
		view._process(dt)
		real += dt
		var kind := String(st._act.get("type", "-"))
		var quiet: bool = kind in ["-", "estudo", "pausa", "move"] and String(st.st.get("pos", "")) == "solto"
		for i in 2:
			var fig: Dictionary = view._figs[i]
			var rig: Rig2D = st.rigs[i]
			var spots: Array = fig.get("spots", [])
			if spots.is_empty() or rig.ko or not rig.plant:
				last[i] = {}
				calm[i] = 0
				continue
			if String(st.st.get("pos", "")) == "solto" and float(view._capture._firm[i]) > 0.5:
				stood += dt
				for n in 2:
					var down: bool = view._capture._walk[i]._held[n]
					if planted[i][n] and not down:
						lifts += 1
					planted[i][n] = down
			var body: Human3D = fig.body
			var at: Transform3D = (fig.root as Node3D).transform
			var bp := at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_PELVIS))
			var bc := at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_CHEST))
			var p: PackedVector3Array = spots[0]
			var hip: Vector3 = at * p[0]
			# O ponto da lona embaixo do atleta, que a luta conduz: o que sobra é o balanço do quadril.
			var feet: Vector3 = view._capture._walk[i]._root
			if feet.is_finite():
				# Mais a espera e a ida de cada passo: o corpo anda com os pés, e o que sobra disso é que é rebolado. Nas gravações
				# de gente lutando o quadril foge de 0,9 a 1,9 U/s de um ponto que desliza liso.
				feet += view._capture._walk[i].ride
			else:
				feet = at * ((p[13] + p[14]) * 0.5)
			var legs := (rig.thigh_length + rig.shin_length) * float(fig.joints.U)
			var now := {
				"yaw": rad_to_deg(atan2(-bp.x.z, bp.x.x)), "roll": rad_to_deg(asin(clampf(bp.z.y, -1.0, 1.0))),
				"pitch": rad_to_deg(asin(clampf(bp.x.y, -1.0, 1.0))), "chest": rad_to_deg(atan2(-bc.x.z, bc.x.x)),
				"rel": _flat(view.on_canvas(hip) - view.on_canvas(feet)), "y": hip.y, "spine": (at * p[1] - hip).normalized()}
			# Empino: quanto o alto da bacia pende para a frente do atleta (o glúteo vai para trás).
			var ahead := Vector3(bp.x.x, 0.0, bp.x.z).normalized()
			var tilt := rad_to_deg(atan2(bp.y.dot(ahead), bp.y.y))
			# O joelho da guarda é o da perna apoiada: a que está no meio de um passo dobra mais, e deve.
			var knee := 0.0
			var grounded := 0
			for s in 2:
				if (at * p[15 + s]).y > 0.012 * legs:
					continue
				grounded += 1
				var a: Vector3 = p[9 + s] - p[11 + s]
				var b: Vector3 = p[13 + s] - p[11 + s]
				knee = maxf(knee, 180.0 - rad_to_deg(a.angle_to(b)))
			if grounded == 0:
				knee = -1.0
			var base := Vector2(p[13].x - p[14].x, p[13].z - p[14].z).length() / legs
			if csv != null:
				csv.store_line("%s-%s,%.4f,%d,%s,%.2f,%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.2f,%.2f,%.3f" % [ba, bb, real, i, kind, now.yaw, now.roll, now.pitch, now.chest, hip.x, hip.y, hip.z, tilt, knee, base])
			calm[i] = int(calm[i]) + 1 if quiet else 0
			# Meio segundo depois do último lance: o que sobra do golpe não conta como guarda.
			if int(calm[i]) > 30 and not (last[i] as Dictionary).is_empty():
				var was: Dictionary = last[i]
				(out.yaw as Array).append(absf(_wrap(float(now.yaw) - float(was.yaw))) / dt)
				(out.roll as Array).append(absf(float(now.roll) - float(was.roll)) / dt)
				(out.pitch as Array).append(absf(float(now.pitch) - float(was.pitch)) / dt)
				(out.chest as Array).append(absf(_wrap(float(now.chest) - float(was.chest))) / dt)
				(out.slide as Array).append(((now.rel as Vector2) - (was.rel as Vector2)).length() / dt)
				(out.bob as Array).append(absf(float(now.y) - float(was.y)) / dt)
				(out.rock as Array).append(rad_to_deg((now.spine as Vector3).angle_to(was.spine)) / dt)
				(out.tilt as Array).append(tilt)
				if knee >= 0.0:
					(out.knee as Array).append(knee)
				(out.base as Array).append(base)
			last[i] = now
	print("%s x %s: giro %.1f°/s, tombo %.1f, empino %.1f, quadril %.2f U/s, sobe-desce %.2f, bacia empinada %.1f°, joelho %.1f°, base %.2f (%d quadros)" % [ba, bb,
		_mean(out.yaw), _mean(out.roll), _mean(out.pitch), _mean(out.slide), _mean(out.bob), _mean(out.tilt), _mean(out.knee), _mean(out.base), (out.yaw as Array).size()])
	out["steps"] = [lifts / maxf(1.0, stood)]
	print("   passos por segundo e atleta: %.2f" % float(out.steps[0]))
	view.queue_free()
	st.queue_free()
	await process_frame
	return out


## No chão da arena: o octógono gira embaixo da dupla, e o giro não é o quadril escorregando sobre os pés.
static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
