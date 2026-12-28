extends SceneTree
## Exercita o mesmo corpo em todas as artes para separar efeitos de
## comprimento dos membros, postura, progressão do passo e câmera.

var failures := 0
var samples := 0
var steps := 0
var worst := 0.0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			printerr("Movimento · ", label)


func _gait(r: Rig2D, hz: int, school: String) -> void:
	r.style_motion.active = true
	r.plant = true
	r.pose = r.stance()
	r.reset_feet()
	var lead := r.lead() + "l"
	var rear := r.rear() + "l"
	for tick in hz * 2:
		var t := float(tick + 1) / hz
		r.px = r.dir * (2.4 * smoothstep(0.0, 0.78, t) - 3.0 * smoothstep(0.97, 1.84, t))
		var before := Vector2(r.feet.nl, r.feet.fl)
		var fixed_n: bool = r._fstep.nl.is_empty()
		var fixed_f: bool = r._fstep.fl.is_empty()
		r.step_feet(1.0 / hz)
		var j := r.joints(0.0, 0.0, 1.0)
		check((float(r.feet[lead]) - float(r.feet[rear])) * r.dir > 0.32, "cruzamento " + school)
		check(r._fstep.nl.is_empty() or r._fstep.fl.is_empty(), "dupla suspensão " + school)
		for foot: String in ["nl", "fl"]:
			if bool(fixed_n if foot == "nl" else fixed_f) and r._fstep[foot].is_empty():
				var old := before.x if foot == "nl" else before.y
				check(absf(float(r.feet[foot]) - old) < 0.002, "derrapagem " + school)
			var leg := (j[foot + "_kn"] as Vector2).distance_to(j[foot + "_an"])
			check(absf(leg - r.shin_length * j.U) < 0.002, "canela " + school)
		samples += 1
	steps += r.steps_landed


func _strike(w: GameWorld, a: Fighter, b: Fighter, school: String) -> void:
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.intro = false
	for i in 8:
		stage._process(1.0 / 30.0)
	stage.add_beat({"type":"golpe", "side":0, "pos":"solto", "g":"", "top":-1, "dist":1, "cage":false,
		"r":1, "t":12.3, "k":"jab", "z":"head", "hit":true, "dmg":0.12})
	var seen := false
	for tick in 60:
		stage._process(1.0 / 30.0)
		if not seen and stage._act.get("hit", false):
			seen = true
			var j := SubScenes.joints_of(stage.rigs[1])
			var tip := stage._strike_tip(0, "jab")
			var gap := tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, j.chin, j.head))
			worst = maxf(worst, gap)
			check(is_finite(gap) and gap < 0.93, "distância %.3f em %s" % [gap, school])
		if stage.idle():
			break
	check(seen and stage.idle(), "retorno " + school)
	var rig: Rig2D = stage.rigs[0]
	stage._between = true
	stage._animate(1.0 / 30.0)
	check(not rig.style_motion.active, "intervalo")
	stage.free()


func _feint(w: GameWorld, a: Fighter, b: Fighter) -> void:
	a.base = "muay_thai"
	a.base2 = ""
	# O jeito de cada atleta escolhe entre três fintas. Percorre as três para achar a do joelho.
	var knees := 0
	for pick in 3:
		knees += int(_knee_feint(w, a, b, 12.0 + 0.2 * pick))
	check(knees == 1, "finta e pouso sem ataque")


func _knee_feint(w: GameWorld, a: Fighter, b: Fighter, clock: float) -> bool:
	var stage := FightStage2D.new()
	stage.setup(w, a, b)
	stage.intro = false
	var r: Rig2D = stage.rigs[0]
	for i in 12:
		stage._process(1.0 / 30.0)
	stage.add_beat({"type":"estudo", "side":0, "pos":"solto", "g":"", "top":-1, "dist":1, "cage":false,
		"r":1, "t":clock})
	var lifted := false
	for tick in 40:
		stage._process(1.0 / 30.0)
		if r.free[r.lead() + "l"]:
			var ankle: Vector2 = r.joints(0.0, 0.0, 1.0)[r.lead() + "l_an"]
			lifted = lifted or ankle.y < -0.48
			check(not r.free[r.rear() + "l"], "apoio da finta")
	check(not r.free[r.lead() + "l"] and stage._stat[0].a == 0, "pouso da finta")
	stage.free()
	return lifted


func _boxing() -> void:
	var world := GameWorld.new()
	world.rng.seed = 921
	var a := FighterGenerator.make(world, "M77", 77.0, 28, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 77.0, 28, false, "USA")
	for f in [a, b]:
		f.base = "boxe"
		f.base2 = ""
	var poses := {}
	for style: String in ["pressao", "distancia", "contra", "corpo", "equilibrado"]:
		for hz: int in [30, 60]:
			a.look["bx_style"] = style
			a.southpaw = hz == 30
			var stage := FightStage2D.new()
			stage.setup_boxing(world, a, b)
			stage.intro = false
			stage.time_scale = AppSettings.FIGHT_MOTION[0]
			var dt := 1.0 / hz
			var r: Rig2D = stage.rigs[0]
			if not a.southpaw:
				poses[hash(r.stance())] = true
			for tick in roundi(0.52 * hz):
				stage._process(dt)
			stage.add_beat({"type":"golpe", "side":0, "pos":"solto", "cage":false, "dist":1,
				"g":"", "top":-1, "r":1, "t":11.2, "k":"jab", "z":"head", "hit":true,
				"dmg":0.65, "boxing":true})
			var touched := false
			var shortest := INF
			for tick in 2 * hz:
				stage._process(dt)
				if stage._act.is_empty() or float(stage._act.p) > 0.73:
					break
				if not stage._act.has("punch_start"):
					continue
				var j := SubScenes.joints_of(r)
				var tip := stage._strike_tip(0, "jab")
				if not touched:
					var target := SubScenes.joints_of(stage.rigs[1])
					check(tip.distance_to(target.head) / float(target.U) < 0.80, "contato do jab " + style)
					touched = true
				# A luva volta ao próprio ombro sem disparar outro soco.
				var reach := tip.distance_to(j[r.lead() + "a_sh"]) / float(j.U)
				check(reach < shortest + 0.13, "segundo impulso no jab " + style)
				shortest = minf(shortest, reach)
			check(touched and shortest < 1.95, "retorno à guarda " + style)
			stage.free()
	check(poses.size() == 5, "posturas do boxe")


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 42
	var a := FighterGenerator.make(world, "M77", 74.0, 28, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 74.0, 28, false, "USA")
	var state := world.rng.state
	var profiles := {}
	var poses := {}
	a.base2 = ""
	b.base = "mma"
	b.base2 = ""
	for school: String in Styles.bases():
		a.base = school
		a.southpaw = false
		var r := Rig2D.from_fighter(world, a, 1.0)
		var mirror := Rig2D.from_fighter(world, a, -1.0)
		var posture := r.stance()
		var reflected := mirror.stance()
		r.style_motion.read_range(posture, r.lead(), 0.5, 0.4, false)
		mirror.style_motion.read_range(reflected, mirror.lead(), 0.5, 0.4, false)
		for joint: String in ["a_s", "a_e", "l_h", "l_k", "l_pivot"]:
			check(is_equal_approx(posture["n" + joint], reflected["f" + joint]), "lado " + joint + " " + school)
		check(is_equal_approx(posture.tw, reflected.tw), "ângulo " + school)
		profiles[r.style_motion.gait] = true
		poses[hash(posture)] = true
		_gait(r, 30, school)
		_gait(mirror, 60, school)
		_strike(world, a, b, school)
	check(profiles.size() == Styles.bases().size() and poses.size() == profiles.size(), "perfis repetidos")
	a.southpaw = true
	a.base = "boxe"
	var pure := Rig2D.from_fighter(world, a, 1.0)
	a.base2 = "wrestling"
	var mix := Rig2D.from_fighter(world, a, 1.0)
	check(mix.stance().crouch > pure.stance().crouch and mix.style_motion.palm > pure.style_motion.palm, "segunda arte")
	check(mix.style_motion.gait == Rig2D.from_fighter(world, a, 1.0).style_motion.gait, "repetição")
	_feint(world, a, b)
	_boxing()
	check(state == world.rng.state, "sorteio da carreira")
	print("Estilos ", profiles.size(), " · posturas ", poses.size(), " · quadros ", samples,
		" · passos ", steps, " · maior distância ", worst, " · falhas ", failures)
	quit(int(failures > 0))
