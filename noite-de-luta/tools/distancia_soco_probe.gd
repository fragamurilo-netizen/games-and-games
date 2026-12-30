extends SceneTree
## godot --headless --path . --script res://tools/distancia_soco_probe.gd
## Mede a distância e o braço de cada soco no instante do impacto, em luta em pé de MMA: ângulo do cotovelo,
## quanto o quadril de quem bate avançou, distância entre as cabeças em braços de quem bate e quanto cada
## um sai depois. Os limites vêm da biomecânica publicada (ver docs/MOVIMENTO_4_18_0.md).
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const CASES := ["jab", "direto", "gancho", "uppercut", "overhand", "direto_corpo", "jab:slip", "direto:back"]
const PAIRS := [["M77", "boxe", "muay_thai", 11], ["F57", "boxe", "jiu_jitsu", 5], ["M120", "kickboxing", "mma", 8]]
## Cotovelo aberto no impacto, em graus: soco reto chega quase esticado, o curvo chega dobrado.
const LIMITS := {"jab": [128.0, 176.0], "direto": [118.0, 176.0], "gancho": [70.0, 128.0], "uppercut": [60.0, 128.0], "overhand": [80.0, 160.0], "direto_corpo": [118.0, 176.0]}

var sums := {}
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _run() -> void:
	var verbose := "--tudo" in OS.get_cmdline_user_args()
	var dt := 1.0 / 60.0
	for pair: Array in PAIRS:
		var w := GameWorld.new()
		w.rng.seed = int(pair[3])
		var a := FighterGenerator.make(w, String(pair[0]), 74.0, 28, false, "BRA")
		var b := FighterGenerator.make(w, String(pair[0]), 74.0, 28, false, "USA")
		a.base = String(pair[1])
		b.base = String(pair[2])
		var stage := FightStage2D.new()
		stage.setup(w, a, b)
		stage.intro = false
		stage.time_scale = AppSettings.FIGHT_MOTION[0]
		stage.size = Vector2(480, 320)
		var view := FightView3D.new()
		view.setup(stage)
		view.size = stage.size
		root.add_child(view)
		await process_frame
		view.set_process(false)
		stage.set_process(false)
		for turn in 2:
			for side in 2:
				for case: String in CASES:
					_punch(stage, view, dt, side, case, turn, verbose)
		view.queue_free()
		stage.queue_free()
		await process_frame
	print("golpe            n  cotovelo(min med max)  cabeças(braços)  avanço(braços)  antes  depois  mão m/s")
	for case: String in CASES:
		var rows: Array = sums.get(case, [])
		if rows.is_empty():
			failures += 1
			printerr("Faltou o impacto de ", case)
			continue
		var m := []
		for col in 6:
			var list := []
			for row: Array in rows:
				list.append(row[col])
			list.sort()
			m.append(list)
		var mid := rows.size() / 2
		print("%-15s %2d  %5.0f %5.0f %5.0f       %5.2f            %5.2f        %5.2f  %5.2f   %5.1f" % [case, rows.size(), m[0][0], m[0][mid], m[0][-1], m[1][mid], m[2][mid], m[3][mid], m[4][mid], m[5][mid]])
		if LIMITS.has(case) and (float(m[0][mid]) < float(LIMITS[case][0]) or float(m[0][mid]) > float(LIMITS[case][1])):
			failures += 1
			printerr("%s chega com o cotovelo em %.0f graus" % [case, m[0][mid]])
	print("falhas %d" % failures)
	quit(int(failures > 0))


func _punch(stage: FightStage2D, view: FightView3D, dt: float, side: int, case: String, turn: int, verbose: bool) -> void:
	var key := case.get_slice(":", 0)
	var defense := case.get_slice(":", 1) if case.contains(":") else ""
	for n in 60 + turn * 23:
		stage._process(dt)
		view._process(dt)
	stage.add_beat({"type": "golpe", "side": side, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1, "t": 12.3,
		"k": key, "z": FightEngine.STRIKES[key].zone, "hit": defense.is_empty(), "def": defense, "dmg": 0.4, "mover": side, "move": "avancar"})
	var from := Vector3.INF
	var before := 0.0
	var last := Vector3.INF
	var fast := 0.0
	var row := []
	for n in 220:
		stage._process(dt)
		view._process(dt)
		var cue := stage.motion_cue()
		if cue.get("type", "") != "golpe":
			if not row.is_empty():
				break
			continue
		var figs: Array = view._figs
		var p: PackedVector3Array = figs[side].spots[0]
		var q: PackedVector3Array = figs[1 - side].spots[0]
		var u := float(figs[side].joints.U)
		var r: Rig2D = figs[side].rig
		var near := (r.lead() if String(cue.code).begins_with("L") else r.rear()) == "n"
		var s := 0 if near == (r.dir > 0) else 1
		var mine: Transform3D = (figs[side].root as Node3D).transform
		var other: Transform3D = (figs[1 - side].root as Node3D).transform
		var arm := p[J.SH + s].distance_to(p[J.EL + s]) + p[J.EL + s].distance_to(p[J.WR + s]) + 0.40 * u
		var gap := _flat(other * q[J.HEAD] - mine * p[J.HEAD]) / arm
		var hip := mine * p[J.HIP]
		var hand := mine * p[J.WR + s]
		if not from.is_finite():
			from = hip
			before = gap
		if last.is_finite():
			fast = maxf(fast, last.distance_to(hand) / dt * 0.215)
		last = hand
		if row.is_empty() and float(cue.p) >= float(cue.at) - 0.0001:
			var elbow := rad_to_deg((p[J.SH + s] - p[J.EL + s]).angle_to(p[J.WR + s] - p[J.EL + s]))
			row = [elbow, gap, _flat(hip - from) / arm, before, 0.0, fast]
		elif not row.is_empty():
			row[4] = gap
	if row.is_empty():
		return
	if verbose:
		print(case, " lado ", side, " ", row)
	if not sums.has(case):
		sums[case] = []
	(sums[case] as Array).append(row)
