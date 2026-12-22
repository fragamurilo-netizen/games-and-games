extends Node
## godot --headless --script res://tools/design_shots.gd -- --runner=combat_motion_runner
## Testa armações genéricas sem criar mundo, histórico ou atletas reais.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
var out_dir := "user://motion"
var checks := 0
var failures := 0


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures < 6:
			push_error(message)


func _ready() -> void:
	var stage := FightStage2D.new()
	var rig := Rig2D.new()
	var foe := Rig2D.new()
	foe.dir = -1.0
	foe.pose = foe.stance()
	stage.rigs = [rig, foe]
	stage.ref = Rig2D.new()
	AppSettings.reduce_motion = false
	for direction: float in [1.0, -1.0]:
		rig.dir = direction
		for southpaw: bool in [false, true]:
			rig.southpaw = southpaw
			rig.pose = rig.stance()
			_sweep(stage, rig)
	_takedown(stage)
	_replay(stage)
	stage.free()
	print("combat_motion checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _sweep(stage: FightStage2D, rig: Rig2D) -> void:
	var lens := Vector3(130.0, 320.0, 33.0)
	var pose := rig.pose.duplicate(true)
	var feet := rig.feet.duplicate()
	var pair := {"head":Vector3(3.6 * rig.dir, 6.1, 0.0), "chest":Vector3(3.6 * rig.dir, 4.9, 0.0),
		"hips":Vector3(3.9 * rig.dir, 3.3, 0.0), "thigh":Vector3(3.2 * rig.dir, 2.4, 0.0), "foe_u":1.0}
	for key: String in FightStage2D.CONTACT:
		if key in FightStage2D.SPINS:
			continue
		var at := FightStage2D._contact_time(key)
		var zone := "leg" if key.begins_with("chute_baixo") else "head"
		stage._act = {"type":"golpe", "side":0, "b":{"k":key, "hit":true, "z":zone}}
		for p: float in [0.0, at * 0.4, at, at + 0.14, 1.0]:
			stage._act.p = p
			var cue := stage.motion_cue()
			var j := rig.joints(0.0, 0.0, 1.0)
			var drawing := Motion.new().planar(rig, lens, 0, cue)
			var m := Motion.new()
			m.sample(rig, j, 0, cue)
			_check((Vector2(drawing.hip) - Vector2(lens.x, lens.y)).is_equal_approx(Vector2(j.hip) * lens.z), "2D e 3D divergiram: " + key)
			_check(rig.pose == pose and rig.feet == feet, "A animação alterou o estado do rig")
			if is_equal_approx(p, at):
				_check(m.drive > 0.99 and m.contact > 0.99, "Pico fora de fase: " + key)
			if p == 1.0:
				_check(is_zero_approx(m.drive + m.cover + m.windup + m.recoil), "Sem recuperação: " + key)
			var side := m.strike_side
			var sh := Vector3(0.0, 5.6, 0.64)
			var el := Vector3(0.6 * rig.dir, 4.3, 0.61)
			var wr := Vector3(2.9 * rig.dir * m.drive, 5.98, 0.04)
			var arm := m.arm(rig, pair, side, sh, el, wr, Vector3(0.0, 6.1, 0.0))
			_check(absf(arm[0].distance_to(arm[1]) - rig.upper_arm * rig.reach_k) < 0.001, "Úmero deformado: " + key)
			_check(absf(arm[1].distance_to(arm[2]) - rig.forearm * rig.reach_k) < 0.001, "Antebraço deformado: " + key)
			if m.part == "l":
				var hip := Vector3(0.0, 3.3, 0.0)
				var leg := m.leg(rig, pair, side, hip, Vector3(1.2 * rig.dir, 3.6, 0.0),
					Vector3(3.1 * rig.dir, 5.9, 0.0), Vector3(3.2 * rig.dir, 6.45, 0.0))
				_check(absf(hip.distance_to(leg[0]) - rig.thigh_length) < 0.001, "Coxa deformada: " + key)
				_check(absf(leg[0].distance_to(leg[1]) - rig.shin_length) < 0.001, "Canela deformada: " + key)


func _takedown(stage: FightStage2D) -> void:
	for technique: String in ["duas_pernas", "single"]:
		for success: bool in [false, true]:
			stage._act = {"type":"queda", "side":0, "p":0.32, "b":{"td":technique, "ok":success}}
			var cue := stage.motion_cue()
			for i in 2:
				var rig: Rig2D = stage.rigs[i]
				var m := Motion.new()
				var j := rig.joints(0.0, 0.0, 1.0)
				var base: Vector2 = j.hip
				m.sample(rig, j, i, cue)
				if i == 0:
					_check(m.shoot > 0.9 and absf(m.slip) > 0.66 and j.hip.y > base.y, "Entrada da queda")
				else:
					_check(m.sprawl > 0.69 and (j.hip.x - base.x) * rig.dir < 0.0, "Defesa de queda")


func _replay(stage: FightStage2D) -> void:
	stage._act = {"type":"golpe", "side":0, "p":0.28, "b":{"k":"jab", "hit":false, "def":"slip"}}
	var a := stage._frame(0.03)
	stage._act.p = 0.40
	var b := stage._frame(0.03)
	stage.replay = {"test":true}
	stage._apply_frame(a, b, 0.5, true, 0.0)
	var cue := stage.motion_cue()
	_check(is_equal_approx(cue.p, 0.34) and is_equal_approx(a.motion.p, 0.28), "Fase da reprise espelhada")
	var foe: Rig2D = stage.rigs[1]
	var dodge := Motion.new()
	dodge.sample(foe, foe.joints(0,0,1), 1, cue)
	_check(absf(dodge.slip) > 0.15 and not dodge.blocked, "Esquiva em profundidade")
	a.erase("motion")
	stage._apply_frame(a)
	_check(stage.motion_cue().is_empty(), "Compatibilidade de gravação")
