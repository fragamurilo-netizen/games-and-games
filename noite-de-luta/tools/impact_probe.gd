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


# Confere o intervalo entre contato e retorno da mão, inclusive nos
# quadros em que a mola do braço ainda está avançando.
func _guard(rate: int, side: int) -> void:
	var world := GameWorld.new()
	world.rng.seed = 11
	var stage := FightStage2D.new()
	var a := FighterGenerator.make(world, "M77", 74, 28, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 74, 28, false, "USA")
	a.base = "boxe"
	b.base = "kickboxing"
	stage.setup(world, a, b)
	stage.intro = false
	var dt := 1.0 / rate
	var beat := strike("head", false)
	beat.merge({"def": "cover", "k": "jab", "side": side, "t": 12.3}, true)
	for i in rate:
		stage._process(dt)
	stage.add_beat(beat)
	var samples := 0
	var closest := INF
	for i in rate:
		stage._process(dt)
		if stage._act.is_empty():
			break
		var p := float(stage._act.p)
		if p < FightStage2D._contact_time("jab") or p > 0.78:
			continue
		var defender: Rig2D = stage.rigs[1 - side]
		var joints := defender.joints(0.0, 0.0, 1.0)
		var tip := stage._strike_tip(side, "jab")
		closest = minf(closest, tip.distance_to(joints[defender.lead() + "a_wr"]))
		var gap := (tip.x - float(joints.head.x)) * defender.dir
		check(gap > 0.25, "Luva atravessou a guarda a %d Hz, lado %d, fase %.2f" % [rate, side, p])
		samples += 1
	check(samples >= 2 and closest < 0.8, "Contato com a guarda a %d Hz, lado %d" % [rate, side])
	stage.free()


func _clean_strikes() -> void:
	var world := GameWorld.new()
	world.rng.seed = 11
	var a := FighterGenerator.make(world, "M77", 74, 28, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 74, 28, false, "USA")
	a.base = "boxe"
	b.base = "kickboxing"
	for side in 2:
		for key in ["jab", "direto", "direto_cruzado", "gancho", "uppercut", "jab_passo", "overhand", "chute_alto", "chute_frontal_rosto",
			"jab_angulo", "direto_alto", "gancho_retorno", "gancho_interno", "uppercut_saida", "cruzado_salto", "chute_alto_troca", "cotovelada_interna", "cotovelada_recuo"]:
			var stage := FightStage2D.new()
			stage.setup(world, a, b)
			stage.intro = false
			stage.time_scale = AppSettings.FIGHT_MOTION[0]
			var dt := 1.0 / 60.0
			var beat := strike("head", true)
			beat.merge({"k": key, "side": side, "t": 12.3}, true)
			for i in 25:
				stage._process(dt)
			stage.add_beat(beat)
			var distance := INF
			var at := FightStage2D._contact_time(key)
			var worst := 20.0
			for i in 78:
				stage._process(dt)
				if stage._act.is_empty():
					break
				var p := float(stage._act.p)
				if p < at-0.001 or p > 0.84:
					continue
				var defender: Rig2D = stage.rigs[1-side]
				var joints := defender.joints(0,0,1)
				var tip := stage._strike_tip(side, key)
				var gap := (tip.x - float(joints.head.x)) * defender.dir
				if absf(tip.y - joints.head.y) < 0.52:
					worst = minf(worst,gap)
				if absf(p-at) < 0.0001:
					distance = tip.distance_to(joints.head)
			check(distance < 0.93, "Contato distante em %s do lado %d" % [key, side])
			check(worst > 0.025, "Recolhimento atravessou a cabeça em %s do lado %d" % [key, side])
			stage.free()


# Um corte que continua escorrendo deve pingar por gravidade, mesmo
# sem impacto novo. A gota só deixa uma marca quando toca a lona.
func _dripping(hz: int) -> void:
	var world := GameWorld.new()
	world.rng.seed = 814
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "M70", 73, 30), FighterGenerator.make(world, "M70", 76, 30))
	var r: Rig2D = stage.rigs[0]
	r.pose = r.stance()
	r.cut = 0.44
	r.bleed = 0.27
	var air := false
	var wet := false
	for step in 7 * hz:
		stage._tick_fx(1.0 / hz)
		if not stage._fx.is_empty() and stage.stains.is_empty():
			air = true
		if not stage.stains.is_empty() and stage.stains[0].get("drop", false):
			wet = true
			break
	check(air and wet, "Gota livre e mancha ao pousar a %d Hz" % hz)
	var x1 := FightStage2D._landing_x(Vector2(1.1, 0.64), 5.8, 0.0, 1.0, 0.83)
	var x2 := INF
	for step in hz:
		x2 = FightStage2D._landing_x(Vector2(1.1, 0.64), 5.8, float(step) / hz, float(step+1) / hz, 0.83)
		if is_finite(x2):
			break
	check(is_finite(x1) and absf(x1-x2) < 0.00035, "Queda independente da taxa de quadros")
	stage.free()


## O desenho em perspectiva deve chegar exatamente na mancha mesmo que o
## operador gire a câmera no ar. A defesa reage depois de quem inicia o passo.
func _floor_and_range() -> void:
	var world := GameWorld.new()
	world.rng.seed = 814
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "M70", 73, 30), FighterGenerator.make(world, "M70", 76, 30))
	stage.intro = false
	stage._azimuth = 0.14
	var f := {"kind": "blood", "x": 1.2, "y": 5.3, "v": -1, "pw": 0.5, "seed": 20, "t": 0.0}
	stage.rigs[0].pose["orbit"] = 0.73
	stage._liquid_origin(stage.rigs[0], f)
	stage._azimuth = -0.17
	stage._yaw_c = cos(stage._azimuth)
	stage._yaw_s = sin(stage._azimuth)
	stage._fx.append(f)
	stage._tick_fx(1.21)
	check(stage.stains.size() == FightStage2D._drop_count(f), "Trajetórias de sangue em profundidade")
	for n in stage.stains.size():
		var mark: Dictionary = stage.stains[n]
		var dx := FightStage2D._landing_x(FightStage2D._drop_velocity(f, n), float(f.y), 0, 1.21, FightStage2D._drop_drag(int(f.seed), n))
		var edge := stage._liquid_pos(f, dx, 0.0, stage._spray_depth(f, n, dx))
		var point := Vector2(mark.x, mark.depth).rotated(-float(mark.yaw))
		check(edge.distance_to(stage._proj(point.x, 0.0, point.y)) < 0.001, "Pouso durante uma panorâmica")
	var first := -1
	var reply := -1
	for frame in 120:
		stage._rhythm_phase = [float(frame) / 60.0, float(frame) / 60.0]
		var beat := stage._measure_range()
		if first < 0 and absf(beat.x) > 0.01:
			first = frame
		if reply < 0 and absf(beat.y) > 0.01:
			reply = frame
	check(first >= 0 and reply > first + 4, "Defesa com atraso ao medir a distância")
	stage._rhythm_phase = [0.56, 0.56]
	stage.st.dist = 2
	check(stage._measure_range() == Vector2.ZERO, "Sem avançar sobre a outra guarda no raio curto")
	stage.st.dist = 1
	stage._eng = 1.0
	check(stage._measure_range() == Vector2.ZERO, "Sem interferência no contato")
	stage.free()


func _relative_motion() -> void:
	var path := Vector2(0.25, -0.38)
	var drift := Vector2(0.0, -0.38)
	check(FightStage2D._impact_direction(1.0, path, drift).is_equal_approx(Vector2.RIGHT), "subida conjunta")
	var rise := FightStage2D._impact_direction(-1.0, path, Vector2.ZERO)
	check(rise.y < -0.7 and rise.x < 0.0, "direção do contato na subida")
	check(FightStage2D._impact_direction(-1.0, path, path) == Vector2.LEFT, "velocidade relativa nula")
	var world := GameWorld.new()
	world.rng.seed = 123
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "F57", 72, 26), FighterGenerator.make(world, "F57", 72, 26))
	var r: Rig2D = stage.rigs[1]
	r.pose = r.stance()
	r.reset_feet()
	var planted := r.support_factor()
	r.feet_up.nl = 0.029
	var landing := r.support_factor()
	r.feet_up.nl = 0.12
	check(planted > landing and landing > r.support_factor() and r.support_factor() > 0.0, "carga parcial no pouso")
	stage.st.pos = "solto"
	stage._recoil(1, "direto", "head", 0.8, false, Vector2.RIGHT)
	var stepping := absf(stage._push_v[1])
	r.feet_up.nl = 0.0
	stage._push_v[1] = 0.0
	stage._recoil(1, "direto", "head", 0.8, false, Vector2.RIGHT)
	var linear := absf(stage._push_v[1])
	stage._push_v[1] = 0.0
	stage._recoil(1, "uppercut", "head", 0.8, false, rise)
	var rising := absf(stage._push_v[1])
	check(stepping > linear and linear > rising and rising > 0.0, "apoio e impulso horizontal")
	stage.free()


func _initialize() -> void:
	_relative_motion()
	_floor_and_range()
	_clean_strikes()
	for rate in [30, 60, 120]:
		_dripping(rate)
		for side in 2:
			_guard(rate, side)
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
	var lift := FightStage2D._head_axis("uppercut",-0.7,0.0)
	var drop := FightStage2D._head_axis("chute_machado",0.7,0.0)
	check(lift.x > 1.0 and drop.x < 0.0, "inclinação conforme o sentido do golpe")
	check(FightStage2D._reaction_load({"dmg":0.2,"quality":0.1}) < FightStage2D._reaction_load(head),"reação menor ao raspão")
	var jab := {"side":0,"k":"jab","hit":true,"ci":1}
	var cross := {"side":0,"k":"direto","ci":2}
	var alternate := FightStage2D._combination_release(jab,cross,0.9)
	check(alternate < FightStage2D._combination_release(jab,jab,0.9), "alternar mãos antecipa saída")
	var calf := FightStage2D._skin_frame(attacker,joints,"calf")
	var middle := Vector2(joints[attacker.lead()+"l_kn"]).lerp(joints[attacker.lead()+"l_an"],0.5)
	check(calf.origin.is_equal_approx(middle) and not FightStage2D._touches_skin(Vector2(0.6,0.0),"calf"),"limites da panturrilha")
	var shown := []
	stage.event_shown.connect(func(beat: Dictionary): shown.append(beat))
	head.merge({"cut": [0, 0.55], "head": [0, 1.5], "bleed": [0, 0.72]})
	stage._record(1.0 / 60)
	var before: Dictionary = stage._hist.back()
	stage._start(head)
	var contact := FightStage2D._contact_time("direto")
	stage._act["p"] = contact - 0.01
	stage._impact()
	check(victim.cut == 0 and stage._fx.is_empty(), "preparação do golpe")
	check(shown.is_empty(), "placar não antecipa o contato")
	# O motor posiciona a luva antes de calcular o impacto. Uma guarda
	# imóvel pode estar fora do alcance e não pode originar partículas.
	for frame in 14:
		stage._act.p = contact * float(frame + 1) / 14.0
		stage._animate(1.0 / 60.0)
	var actual := stage._strike_tip(0, "direto")
	var target: Vector2 = victim.joints(0.0, 0.0, 1.0).head
	check(actual.is_finite() and actual.distance_to(target) < 0.93, "direto chegou à cabeça")
	stage._impact()
	check(is_equal_approx(victim.cut, 0.55) and is_equal_approx(victim.bleed, 0.72), "corte no contato")
	stage._impact()
	check(shown.size() == 1 and is_same(shown[0],head),"um único lance no placar")
	check(victim.bruise > 0 and attacker.glove_blood > 0 and stage.stains.is_empty(), "luva e lona no contato")
	check(victim.tracks[0].is_zero_approx(), "filete instantâneo no contato")
	stage._tick_fx(1.0 / 60)
	var first := victim.tracks[0].length()
	for tick in 59:
		stage._tick_fx(1.0 / 60)
	check(first > 0 and victim.tracks[0].length() > 4.0 * first, "progressão do filete")
	check(stage.stains.size() > 0 and stage.stains.size() <= FightStage2D.STAIN_LIMIT, "gotas chegando à lona")
	check(victim.traces[0].length() > 0.03, "trilha aderida à pele")
	victim.perspire(4.0, 0.86, false)
	var phase := victim.sweat_phase
	var wet := victim.sheen
	check(wet > 0.5, "acúmulo de suor")
	stage._record(1.0 / 60)
	var after: Dictionary = stage._hist.back()
	stage.replay = {"frames": [before, after], "t": 0.0, "take": 0}
	stage._restore_damage(before)
	check(stage.stains.is_empty() and victim.tracks[0].is_zero_approx() and victim.cut == 0 and attacker.glove_blood == 0, "volta ao quadro anterior")
	check(victim.traces[0].is_zero_approx() and victim.sweat_phase == 0.0, "pele no início do replay")
	stage.skip()
	check(is_equal_approx(victim.sweat_phase, phase) and victim.traces[0].length() > 0.03, "pele depois do replay")
	victim.perspire(3.0, 0.5, true)
	check(victim.sheen < wet * 0.5, "corner seca o rosto")
	check(not stage.stains.is_empty() and victim.tracks[0].length() > first and victim.cut > 0 and attacker.glove_blood > 0, "saída do replay")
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
	var old_level := AppSettings.injuries
	for level in [1, 2]:
		AppSettings.injuries = level
		stage._restore_damage(before)
		stage._fx.clear()
		stage._start(head)
		stage._act["p"] = contact
		stage._impact()
		stage._tick_fx(1.0)
		check(stage.stains.is_empty() and victim.tracks[0].is_zero_approx() and victim.cut > 0, "filtro de sangue %d" % level)
	AppSettings.injuries = old_level
	stage.free()
	print("Sonda de impacto e replay, falhas ", failures)
	quit(int(failures > 0))
