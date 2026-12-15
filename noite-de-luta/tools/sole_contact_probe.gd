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


## O joelho dobra na preparação e outra vez durante o recolhimento.
## No alto, o pé deixa de seguir a cabeça do defensor após o impacto.
## O pivô acontece sobre os dedos, sem arrastar a base atrás do alvo.
func _kick_arc(move: String, hz: int) -> void:
	var w := GameWorld.new()
	w.rng.seed = 11
	var a := FighterGenerator.make(w, "M77", 74, 28, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74, 28, false, "USA")
	a.base = "kickboxing"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	var dt := 1.0 / hz
	var at := FightStage2D._contact_time(move)
	var r: Rig2D = stage.rigs[0]
	var front := move == "chute_frontal"
	var limb := (r.lead() if front else r.rear()) + "l"
	var brace := (r.rear() if front else r.lead()) + "l"
	for i in roundi(hz * 0.42):
		stage._process(dt)
	stage.add_beat({"r":1, "t":12.3, "type":"golpe", "pos":"solto", "side":0, "top":-1, "g":"",
		"cage":false, "dist":1, "hit":true, "dmg":0.75, "k":move, "z":FightEngine.STRIKES[move].zone})
	var planted := Vector2.INF
	var slip := 0.0
	var fold := 0.0
	var tuck := 0.0
	var hip := 0.0
	var pivot := 0.0
	var hit_x := INF
	var carry := 0.0
	for tick in 2 * hz:
		stage._process(dt)
		if stage._act.is_empty():
			break
		var p := float(stage._act.p)
		var j := r.joints(0, 0, 1)
		var toe: Vector2 = j[brace + "_toe"]
		if p >= 0.76 * at and p <= 0.75:
			if not planted.is_finite():
				planted = toe
			slip = maxf(slip, toe.distance_to(planted))
		if p <= at * 0.72:
			fold = maxf(fold, float(r.pose[limb + "_k"]))
		if is_equal_approx(p, at):
			hip = -Vector2(j.hip).y
			pivot = float(r.pose[brace + "_pivot"])
			hit_x = Vector2(j[limb + "_an"]).x
		if move == "chute_alto" and p > at and p < 0.70:
			carry = maxf(carry, Vector2(j[limb + "_an"]).x - hit_x)
		if p >= at + 0.12 and p < 0.80:
			tuck = maxf(tuck, float(r.pose[limb + "_k"]))
	var rotates := pivot > 0.80 if not front else pivot > 0.20 and pivot < 0.6
	if slip > 0.10 or fold < 37.0 or hip < 2.94 or tuck < 35.0 or not rotates or carry > 0.23:
		printerr("%s · %d Hz · apoio %.3f · flexão %.1f/%.1f · quadril %.2f · pivô %.2f · avanço %.2f" % [move, hz, slip, fold, tuck, hip, pivot, carry])
		errors += 1
	stage.free()


func _initialize() -> void:
	for move: String in ["chute_alto", "chute_corpo", "chute_frontal", "chute_baixo"]:
		for hz in [30, 60, 120]:
			_kick_arc(move, hz)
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
