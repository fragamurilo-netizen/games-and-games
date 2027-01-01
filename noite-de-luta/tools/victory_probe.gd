extends SceneTree
## Exercita os dois cantos, as assinaturas do editor e os apoios na grade/lona.
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha na comemoração ", label)


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 26
	var a := FighterGenerator.make(world, "M77", 74, 27, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 76, 25, false, "CAN")
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	var state := world.rng.state
	stage._ended = true
	stage._method = "DEC"
	stage._ann_from = [-2.1, 2.1]
	stage._ann_c = 0.0
	for w in 2:
		stage._winner = w
		var f: Fighter = stage._fgt[w]
		var r: Rig2D = stage.rigs[w]
		stage.ring = false
		stage._pick_victory()
		var sig := stage._signature
		stage._pick_victory()
		check(stage._signature == sig and sig > 0, "automática")
		var gestures := {}
		for k in range(1, RosterLook.VICTORIES.size()):
			f.look["victory"] = RosterLook._controls({"victory": k}).victory
			stage._pick_victory()
			check(stage._signature == k, RosterLook.VICTORIES[k])
			var t := stage._climb_start + 1.72 if k == 1 else 0.9
			if k == stage.Victory.FLIP:
				t = stage.Victory.JUMP + stage.Victory.AIR * .5
			stage._ann = FightStage2D.GESTURE_AT + t * stage._cele_rhythm
			check(stage._victory_end > stage._ann, "tempo para a entrevista")
			var poses := stage._end_pose(stage.st)
			r.pose = poses[0][w]
			r.px = poses[1][w]
			r.dir = poses[2][w]
			r.plant = false
			stage._victory_support()
			var j := r.joints(0.0, 0.0, 1.0)
			gestures[Vector4(r.pose.na_s, r.pose.na_e, r.pose.fa_s, r.pose.fa_e)] = true
			if k == 1:
				var rail := Vector2(r.dir * FightStage2D.OCT_R, -FightStage2D.FENCE_H)
				check(rail.distance_to(j.fa_wr) < 0.6, "mão na barra")
				check(j.fl_an.y < -1.8 and j.nl_an.y < -2.7, "pés na grade")
			if k == 2:
				check(absf(j.fl_kn.y) < 0.39 and absf(j.nl_an.y) < 0.26, "joelho na lona")
			if k == 4:
				check(r.pose.y > 0.8, "salto")
			if k == stage.Victory.FLIP:
				check(j.head.y > j.hip.y + 1.5 and j.head.y < -1., "mortal invertido na vista lateral")
				check(j.nl_an.y < j.hip.y and j.fl_an.y < j.hip.y, "pés acima do quadril")
				check(is_zero_approx(float(r.pose.sole_load)), "sem apoio no ar")
		check(gestures.size() == RosterLook.VICTORIES.size() - 1, "gestos distintos")
		f.look["victory"] = 1
		stage.ring = true
		stage._pick_victory()
		check(stage._signature == 7, "ringue sem grade")
	stage._winner = -1
	stage._pick_victory()
	check(stage._signature == 0, "empate")
	check(world.rng.state == state, "não altera a simulação")
	stage.free()
	print("Comemorações em dois cantos, falhas ", failures)
	quit(int(failures > 0))
