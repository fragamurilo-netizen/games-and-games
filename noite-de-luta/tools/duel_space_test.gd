extends SceneTree
## Atletas fictícios. Confere os lances nas duas projeções, na leitura
## silenciosa e nas duas câmeras do replay, sem uma nova rolagem da luta.

var failed := 0
var contacts := 0
var replays := 0
var max_gap := 0.0
var min_slip := INF
var w := GameWorld.new()
var a: Fighter
var b: Fighter


func check(value: bool, label: String) -> void:
	if not value:
		failed += 1
		if failed < 20:
			printerr("Espaço · ", label)


func _beat(side: int, defense: String = "") -> Dictionary:
	return {"type":"golpe", "side":side, "pos":"solto", "g":"", "top":-1, "dist":1,
		"cage":false, "r":1, "t":12.3, "k":"jab", "z":"head", "hit":defense.is_empty(),
		"def":defense, "dmg":0.12 if defense.is_empty() else 0.0, "space":0.1,
		"move":"cortar", "mover":side, "angle":0.16, "lane":0.34, "stamina":[0.90,0.85]}


func _stage(spatial: bool) -> FightStage2D:
	var stage := FightStage2D.new()
	stage.spatial_view = spatial
	stage.setup(w, a, b)
	stage.intro = false
	return stage


func _planning() -> void:
	var stage := _stage(false)
	var plan := stage._duel
	var beat := _beat(0)
	var open := [1.0, 1.0]
	var fit := [0.0, 0.0]
	var rigs := stage.rigs
	check(plan.preferred.x > plan.preferred.y + 0.60, "disputa do alcance")
	plan.plan(beat, rigs, open, fit)
	var far := plan.goal.x
	var drive := plan.pressure
	var entry := plan.entry
	plan.plan(beat, rigs, [0.15, 1.0], fit)
	check(plan.pressure < drive * 0.8, "pressão reduzida quando cansado")
	plan.plan(beat, rigs, open, [0.9, 0.0])
	check(plan.pressure < drive, "pressão reduzida depois de balançar")
	plan.observe(_beat(1))
	plan.plan(beat, rigs, open, fit)
	check(plan.pressure < drive and plan.alert.x > 0.0, "defesa após a mão do oponente")
	plan.reset()
	beat.ctr = true
	plan.plan(beat, rigs, open, fit)
	check(plan.entry < entry - 0.18, "contra-ataque na entrada")
	beat.cage = true
	plan.plan(beat, rigs, open, fit)
	check(is_equal_approx(plan.entry, 1.0) and is_zero_approx(plan.goal.y), "grade fecha o recuo")
	beat.space = -0.91
	plan.plan(beat, rigs, open, fit)
	check(plan.entry < 0.7, "contra-ataque com as costas na grade")
	beat = _beat(1)
	beat.angle = -0.16
	plan.plan(beat, rigs, open, fit)
	check(plan.pressure < 0.0 and plan.goal.x < far - 0.15, "lutador de curta distância encurta")
	var prev := Vector3.ZERO
	for hz: int in [30, 60, 120]:
		plan.reset()
		plan.plan(beat, rigs, open, fit)
		for frame in hz:
			plan.tick(1.0 / hz, true)
		if hz > 30:
			check(prev.distance_to(plan.offset) < 0.00001, "integração do passo %d Hz" % hz)
		prev = plan.offset
	beat = _beat(0,"slip")
	plan.plan(beat, rigs, open, fit)
	var ready := plan.reaction
	var side := plan.evasion
	beat.lane = -beat.lane
	plan.plan(beat, rigs, [1.0,0.16], fit)
	check(plan.reaction > ready and side * plan.evasion < 0.0 and absf(plan.evasion) < absf(side), "fôlego e lado da esquiva")
	check(is_zero_approx(plan.lateral(0.0, 0.44)) and is_zero_approx(plan.lateral(1.0, 0.44)), "início e fim da defesa")
	beat = _beat(0,"back")
	plan.plan(beat, rigs, open, fit)
	check(plan.miss_gap > 0.3, "passo para trás")
	beat.cage = true
	plan.plan(beat, rigs, open, fit)
	check(is_zero_approx(plan.miss_gap), "sem atravessar a grade")
	beat.type = "finta"
	beat.ok = true
	beat.cage = false
	plan.plan(beat, rigs, open, fit)
	check(plan.miss_gap > 0.15, "resposta à finta")
	beat.pos = "chao"
	plan.plan(beat, rigs, open, fit)
	check(plan.goal.is_zero_approx() and plan.evasion == 0.0, "chão")
	beat.pos = "solto"
	beat.erase("mover")
	plan.plan(beat, rigs, open, fit)
	check(plan.goal.is_zero_approx() and plan.entry == 0.8, "gravação anterior")
	stage.free()


func _shot(hz: int, side: int, defense: String, spatial: bool) -> Vector2:
	var stage := _stage(spatial)
	var dt := 1.0 / hz
	var beat := _beat(side, defense)
	var original := beat.duplicate(true)
	var frame := {}
	var line := Vector2.ZERO
	var label := "%d Hz · lado %d · %s · 3D %s" % [hz, side, defense, spatial]
	for i in roundi(hz * 0.27):
		stage._process(dt)
	stage.add_beat(beat)
	for tick in 2 * hz:
		stage._process(dt)
		if frame.is_empty() and stage._act.get("hit", false):
			contacts += 1
			frame = stage._frame(dt)
			line = stage.footwork_line()
			check(line.is_finite() and line.x > 1.0, "ordem " + label)
			if defense == "slip":
				min_slip = minf(min_slip, absf(line.y))
				check(absf(line.y) > 0.25, "esquiva " + label)
			elif defense in ["", "block"]:
				check(absf(line.y) < 0.001, "contato no eixo " + label)
			if defense.is_empty():
				var joints := SubScenes.joints_of(stage.rigs[1 - side])
				var tip := stage._strike_tip(side, "jab")
				var gap := tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, joints.chin, joints.head))
				max_gap = maxf(max_gap, gap)
				check(gap < 0.93, "contato %.3f " % gap + label)
		if stage.idle():
			break
	check(not frame.is_empty() and stage.idle(), "conclusão " + label)
	check(beat == original, "dados de entrada " + label)
	check(stage._stat[side].a == 1 and stage._stat[side].g == int(beat.hit), "tentativa única " + label)
	var silent := _stage(false)
	silent._apply_state(original, true)
	check(silent._stat == stage._stat and silent._duel.alert.is_equal_approx(stage._duel.alert) and silent._duel.goal.is_equal_approx(stage._duel.goal), "leitura silenciosa " + label)
	silent.free()
	if not frame.is_empty():
		stage._apply_frame(frame)
		check(stage.footwork_line().is_equal_approx(line), "replay " + label)
		stage._apply_frame(frame, {}, 0.0, true, 0.0)
		check(stage.footwork_line().is_equal_approx(-line), "câmera oposta " + label)
		replays += 2
	stage.free()
	return line


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	AppSettings.reduce_motion = false
	w.rng.seed = 552
	a = FighterGenerator.make(w, "M77", 78.0, 27, false, "BRA")
	b = FighterGenerator.make(w, "M77", 76.0, 27, false, "USA")
	a.first = "Téo"
	a.last = "Vilarim"
	b.first = "Noam"
	b.last = "Ornelin"
	a.base = "karate"
	b.base = "wrestling"
	a.base2 = ""
	b.base2 = ""
	a.reach_cm = 202
	a.height_cm = 187
	b.reach_cm = 174
	b.height_cm = 176
	var state := w.rng.state
	_planning()
	for hz: int in [30, 60, 120]:
		for side in 2:
			var landed := 0.0
			for defense: String in ["", "slip", "block", "back"]:
				var flat := _shot(hz, side, defense, false)
				var spatial := _shot(hz, side, defense, true)
				check(flat.is_equal_approx(spatial), "equivalência 2D/3D")
				if defense.is_empty():
					landed = flat.x
				elif defense == "back":
					check(flat.x > landed + 0.12, "saída de alcance")
	check(state == w.rng.state, "semente de simulação")
	print("Espaço · %d lances · %d replays · distância máxima até o alvo %.3f · esquiva mínima %.3f · falhas %d" % [contacts, replays, max_gap, min_slip, failed])
	quit(int(failed > 0))
