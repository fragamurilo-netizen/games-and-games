extends SceneTree
## godot --headless --path . --script res://tools/sole_contact_probe.gd
## O jab antecede o chute. Mede a sola contra o tronco inclinado, no
## contato e nos quatro quadros seguintes, com a velocidade Normal.

var frames := 0
var errors := 0
var min_clearance := INF
var max_distance := 0.0


func _sample(stage: FightStage2D, side: int, move: String, index: int) -> void:
	var r: Rig2D = stage.rigs[side]
	var j := r.joints(0, 0, 1)
	var d := SubScenes.joints_of(stage.rigs[1 - side])
	var limb := (r.rear() if move in ["chute_frontal_tras", "chute_frontal_troca"] else r.lead()) + "l"
	# Reconstrói a malha em vez de consultar o alvo da IK.
	var ankle: Vector2 = j[limb + "_an"]
	var forward := (Vector2(j[limb + "_toe"]) - ankle).normalized()
	var shin := (Vector2(j[limb + "_kn"]) - ankle).normalized()
	var arch := Vector2(forward.y, -forward.x) * r.dir
	var unit := float(j.U) * r.foot_size * (0.95 + 0.1 * r.leg_k)
	var origin := ankle + (shin - arch) * (0.208 * unit)
	var ball := origin + forward * (0.54 * unit)
	var up := (Vector2(d.neck) - Vector2(d.hip)).normalized()
	var front := Vector2(up.y, -up.x) * r.dir
	var clearance := INF
	for i in Rig2D.SOLE_X.size():
		var pad := origin + unit * (forward * float(Rig2D.SOLE_X[i]) + arch * float(Rig2D.PLANTAR[i].x))
		clearance = minf(clearance, front.dot(pad - Vector2(d.hip)) / float(d.U))
	min_clearance = minf(min_clearance, clearance)
	var center := Geometry2D.get_closest_point_to_segment(ball, d.hip, d.neck)
	var distance := center.distance_to(ball)
	if index == 0:
		max_distance = maxf(max_distance, distance)
	if clearance < 0.22 or (index == 0 and distance > 0.78) or stage._strike_tip(side, move).distance_to(ball) > 0.002:
		printerr("%s lado %d quadro %d · sola %.3f · bola %.3f" % [move, side, index, clearance, distance])
		errors += 1
	frames += 1


func _case(w: GameWorld, a: Fighter, b: Fighter, move: String, side: int) -> void:
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.size = Vector2(888, 600)
	const DT := 1.0 / 60.0
	for i in 50:
		stage._process(DT)
	var beat := {"r": 1, "t": 12.3, "type": "golpe", "side": 1 - side, "pos": "solto", "g": "", "top": -1,
		"cage": false, "dist": 1, "k": "jab", "z": "head", "hit": true, "quality": 0.73, "dmg": 0.23, "space": 0.34}
	stage.add_beat(beat)
	for i in 180:
		stage._process(DT)
		if stage.idle():
			break
	stage.add_beat(beat.merged({"k": move, "side": side, "z": "body", "dmg": 0.44, "space": 0.31}, true))
	for i in 180:
		stage._process(DT)
		if stage._act.get("hit", false):
			for sample in 5:
				_sample(stage, side, move, sample)
				stage._process(DT)
			break
	stage.free()


## Ao corrigir a altura do ombro, a sola da passada precisa manter a
## carga. Soltar o apoio no contato erguia o cotovelo acima da cabeça.
func _step_elbow(hz: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = 16
	var a := FighterGenerator.make(w, "M120", 70.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, "M120", 70.0, 0, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.size = Vector2(568, 384)
	var dt := 1.0 / hz
	for i in roundi(hz * 0.84):
		stage._process(dt)
	stage.add_beat({"r": 1, "t": 12.3, "type": "golpe", "side": 1, "pos": "solto", "g": "", "top": -1,
		"dist": 1, "cage": false, "k": "cotovelada_passo", "z": "head", "hit": true, "dmg": 0.64})
	var gap := INF
	for i in hz * 2:
		stage._process(dt)
		if stage._act.get("hit", false):
			var d := SubScenes.joints_of(stage.rigs[0])
			var elbow := stage._strike_tip(1, "cotovelada_passo")
			gap = elbow.distance_to(Geometry2D.get_closest_point_to_segment(elbow, d.chin, d.head))
			break
	var supported := (stage.rigs[1] as Rig2D).grounded()
	if gap > 0.78 or not supported:
		errors += 1
	print("Cotovelada M120 · %d Hz · %.3f U · apoio %s" % [hz, gap, supported])
	stage.free()


func _initialize() -> void:
	_step_elbow(30)
	_step_elbow(60)
	for div: String in ["M77", "F57"]:
		var w := GameWorld.new()
		w.rng.seed = 5
		var a := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
		var b := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
		for move: String in ["chute_frontal", "chute_frontal_tras", "chute_frontal_passo", "chute_frontal_troca"]:
			for side in 2:
				_case(w, a, b, move, side)
	print("Sola · %d quadros · menor distância ao eixo %.3f · bola no contato até %.3f U · falhas %d" % [frames, min_clearance, max_distance, errors])
	quit(int(errors > 0 or frames != 80))
