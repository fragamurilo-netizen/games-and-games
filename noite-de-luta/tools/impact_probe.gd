extends SceneTree
## Regressão de contato, dano por região, passagem rápida e continuidade do replay.

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


func strike(zone: String, landed: bool) -> Dictionary:
	return {"r": 1, "t": 24.3, "type": "golpe", "side": 0, "pos": "solto", "g": "", "top": -1,
		"cage": false, "dist": 1, "k": "direto", "z": zone, "hit": landed, "dmg": 0.8}


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 121
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "M70", 70, 0), FighterGenerator.make(world, "M70", 70, 0))
	var victim: Rig2D = stage.rigs[1]
	var attacker: Rig2D = stage.rigs[0]
	# As duas articulações têm origens distintas e os dois segmentos conservam o comprimento.
	attacker.pose = attacker.stance()
	attacker.pose["spine"] = 22.0
	attacker.pose["tw"] = -26.0
	var joints := attacker._joints_at(Vector2.ZERO, 1)
	check((joints["na_sh"] as Vector2).distance_to(joints["fa_sh"]) > 0.1, "rotação dos ombros")
	for arm: String in ["na", "fa"]:
		var shoulder: Vector2 = joints[arm + "_sh"]
		var elbow: Vector2 = joints[arm + "_el"]
		var wrist: Vector2 = joints[arm + "_wr"]
		check(is_equal_approx(shoulder.distance_to(elbow), attacker.upper_arm * attacker.reach_k * attacker.height_k), "comprimento do braço")
		check(is_equal_approx(elbow.distance_to(wrist), attacker.forearm * attacker.reach_k * attacker.height_k), "comprimento do antebraço")
	var posture := attacker.stance()
	stage._transfer_weight(posture, attacker, "chute_alto", 0.44, 0.44, 1.0, true)
	check(maxf(posture["nl_pivot"], posture["fl_pivot"]) > 0.9 and posture["spine"] > 8, "pivô e tronco no chute")
	check(Rig2D.physique_row({"muscle": 0.15, "body_fat": 0.36}) != Rig2D.physique_row({"muscle": 0.9, "body_fat": 0.09}), "morfologias corporais")
	var head := strike("head", true)
	head.merge({"cut": [0, 0.55], "head": [0, 1.5], "bleed": [0, 0.72]})
	stage._record(1.0 / 60)
	var before: Dictionary = stage._hist.back()
	stage._start(head)
	var contact := FightStage2D._contact_time("direto")
	stage._act["p"] = contact - 0.01
	stage._impact()
	check(victim.cut == 0 and stage._fx.is_empty(), "preparação do golpe")
	stage._act["p"] = contact
	stage._impact()
	check(is_equal_approx(victim.cut, 0.55) and is_equal_approx(victim.bleed, 0.72), "corte no contato")
	check(victim.bruise > 0 and attacker.glove_blood > 0 and stage.stains.is_empty(), "luva e lona no contato")
	for tick in 60:
		stage._tick_fx(1.0 / 60)
	check(stage.stains.size() > 0 and stage.stains.size() <= 48, "gotas chegando à lona")
	stage._record(1.0 / 60)
	var after: Dictionary = stage._hist.back()
	stage.replay = {"frames": [before, after], "t": 0.0, "take": 0}
	stage._restore_damage(before)
	check(stage.stains.is_empty() and victim.cut == 0 and attacker.glove_blood == 0, "volta ao quadro anterior")
	stage.skip()
	check(not stage.stains.is_empty() and victim.cut > 0 and attacker.glove_blood > 0, "saída do replay")
	stage._restore_damage(before)
	stage._fx.clear()
	stage._start(strike("head", false))
	stage._act["p"] = contact
	stage._impact()
	check(stage._fx.is_empty() and victim.cut == 0, "golpe que errou")
	stage._start(strike("head", true))
	stage._act["p"] = contact
	stage._impact()
	check(stage._fx.all(func(e: Dictionary) -> bool: return e["kind"] != "blood"), "pancada sem corte")
	stage._start(strike("body", true))
	stage.add_beat(strike("leg", true))
	stage.skip()
	check(victim.body_dmg > 0 and victim.leg_dmg > 0 and victim.bleed == 0, "pular golpes sem dados de lesão")
	stage.free()
	print("Sonda de impacto e replay, falhas ", failures)
	quit(int(failures > 0))
