extends SceneTree
## godot --headless --path . --script res://tools/ragdoll_probe.gd
const Body := preload("res://scripts/ui/fight2d/ragdoll.gd")
var failures := 0
var cases := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 4:
			push_error(what)
		failures += 1


func _run(kind: int, direction: float, wall: bool, hz: int, heavy: bool) -> Dictionary:
	var rig := Rig2D.new()
	rig.dir = direction
	rig.height_k = 1.08 if heavy else 0.94
	rig.inertia = 1.16 if heavy else 0.88
	rig.px = (13.7 if kind == 1 else -13.7) * direction if wall else 0.0
	rig.pose = Rig2D.GUARDS["thai" if heavy else "mma"].duplicate()
	rig.reset_feet()
	var body := Body.new()
	body.start(rig, {"base_loss":0.21, "impulse":1.2}, kind, 1.36, 0.72, -0.75 * direction, 15.0, 0.53)
	var previous_height := -float(rig.joints(0.0, 0.0, 1.0).hip.y)
	rig.plant = false
	var prev_rot := float(body.sample(0.0).rot)
	var midway := {}
	var frame := {}
	var rate := float(hz)
	# De peito na grade ele ainda escorrega ajoelhado antes de sentar.
	var span := 2.4 if wall and kind == 1 else 1.5
	for frame_id in range(1, roundi(hz * span) + 1):
		frame = body.sample(float(frame_id) / rate)
		if frame_id == hz / 2:
			midway = frame.duplicate()
		rig.pose = frame
		var drawn := rig.joints(0.0, 0.0, 1.0)
		var hip := -float(drawn.hip.y)
		_check(absf(hip - previous_height) < 23.0 / rate, "Salto vertical na bacia")
		_check(absf(hip - float(frame.fall_height)) < 0.45, "O pé puxou a bacia para fora da trajetória")
		# A guarda inicial do ensaio começa sobre a grade. Depois de
		# recolher a proteção, nenhuma junta pode permanecer para fora.
		if wall and float(frame_id) / rate >= 0.26:
			for key: String in ["na_el", "na_wr", "fa_el", "fa_wr", "nl_an", "fl_an"]:
				_check(absf(drawn[key].x) <= 15.0, "%s fora da grade. Queda %d, quadro %d, x %.3f" % [key, kind, frame_id, drawn[key].x])
		previous_height = hip
		for side: String in ["nl","fl"]:
			var knee: Vector2 = drawn[side + "_kn"]
			var ankle: Vector2 = drawn[side + "_an"]
			var thigh := knee - Vector2(drawn.hip)
			var shin := ankle - knee
			_check(knee.y <= 0.003 and ankle.y <= 0.003, "Perna desenhada abaixo da lona")
			_check(absf(thigh.length() - rig.thigh_length * rig.height_k) < 0.003, "Fêmur encurtado")
			_check(absf(shin.length() - rig.shin_length * rig.height_k) < 0.003, "Canela esticada")
			var angle := rad_to_deg(thigh.angle_to(shin)) * direction
			_check(angle >= -0.1 and angle <= 156.1, "Dobra inválida na projeção do joelho")
		_check(is_finite(frame.x) and absf(rig.px + frame.x * direction) < 15.0, "Quadril fora da grade")
		_check(absf(float(frame.rot) - prev_rot) <= 840.0 / rate, "Tronco invertido")
		prev_rot = frame.rot
		_check(frame.y >= 0.0 and frame.y <= 0.09, "Repique vertical")
		for k in ["na_e","fa_e","nl_k","fl_k"]:
			_check(frame[k] >= 0.0 and frame[k] < 145.0, "Dobrou ao contrário " + k)
		for j in body.joints.size():
			var p: Vector2 = body.joints[j]
			_check(p.is_finite() and p.y <= -body.radius[j] + 0.001 and p.x >= body.low - 0.001 and p.x <= body.high + 0.001, "Penetração na lona ou grade")
	_check(body.contact >= 0.25 and body.contact < (2.3 if wall and kind == 1 else 1.3), "Contato com o solo")
	_check(not wall or body.wall, "A grade não absorveu a queda")
	_check(body.hits.size() >= 1 and body.hits.size() <= 3, "Contato duplicado")
	_check(midway == body.sample(0.5), "Retrocesso no replay")
	cases += 1
	return {"a":midway, "b":frame, "collisions":body.hits}


func _contact_response() -> void:
	var rig := Rig2D.new()
	rig.pose = Rig2D.GUARDS.mma.duplicate()
	rig.reset_feet()
	var rising := Body.new()
	var dropping := Body.new()
	var buckle := Body.new()
	var stiff := Body.new()
	rising.start(rig, {"lift":0.8, "turn":-0.9}, 0, 1.38, 0.7, 0.0, 15.0, 0.53)
	dropping.start(rig, {"lift":-0.8, "turn":0.9}, 0, 1.38, 0.7, 0.0, 15.0, 0.53)
	buckle.start(rig, {}, 2, 1.38, 0.7, 0.0, 15.0, 0.53)
	stiff.start(rig, {}, 3, 1.38, 0.7, 0.0, 15.0, 0.53)
	_check(float(rising.sample(0.35).tw) + 30.0 < float(dropping.sample(0.35).tw), "Torção indiferente ao contato")
	rising.sample(1.5)
	dropping.sample(1.5)
	_check(rising.contact > dropping.contact, "Impulso vertical perdido")
	buckle.sample(1.5)
	stiff.sample(1.5)
	_check(buckle.contact < stiff.contact, "Os joelhos soltos caíram depois do corpo duro")
	_check(_knees(rig, 2) + 0.12 < buckle.landed, "Joelho e tronco caíram juntos")
	_check(float(buckle.sample(0.4).rot) + 12.0 < float(stiff.sample(0.4).rot), "Quedas sem diferença de apoio")
	# O último quadro projetado pelo esqueleto precisa mostrar os dois
	# pés próximos do piso, inclusive quando sobrou um joelho dobrado.
	rig.plant = false
	for body in [rising, dropping, buckle, stiff]:
		rig.pose = body.sample(1.5)
		var j := rig.joints(0.0, 0.0, 1.0)
		_check(absf(j.nl_an.y) < 0.25 and absf(j.fl_an.y) < 0.25, "Perna suspensa no fim da queda")


## Quando o primeiro joelho chega à lona.
func _knees(rig: Rig2D, kind: int) -> float:
	var body := Body.new()
	body.start(rig, {}, kind, 1.38, 0.7, 0.0, 15.0, 0.53)
	for step in 150:
		body.sample(step * 0.01)
		if maxf(body.joints[Body.NK].y, body.joints[Body.FK].y) > -0.75 * rig.height_k:
			return step * 0.01
	return 9.0


func _continuation(guard: String, legacy: bool) -> void:
	var world := GameWorld.new()
	world.rng.seed = 5
	var a := FighterGenerator.make(world, "M77", 70.0)
	var b := FighterGenerator.make(world, "M77", 70.0)
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.archive_clip = true
	var kd := {"type":"kd", "side":0, "pos":"solto", "dist":1, "g":"", "top":-1, "cage":false, "r":1, "t":81.1}
	if not legacy:
		kd["next_guard"] = guard
	var original := kd.duplicate()
	stage.add_beat(kd)
	if legacy and guard != "":
		var gnp := kd.duplicate()
		gnp.merge({"type":"gnp", "top":0, "pos":"chao", "g":guard, "gk":"soco", "z":"body", "hit":false}, true)
		stage.add_beat(gnp)
	var seated := false
	var down: Rig2D = stage.rigs[1]
	for tick in 210:
		stage._process(1.0 / 60.0)
		if stage._act.get("type") != "kd":
			break
		var load := float(down.pose.get("sit", 0.0))
		seated = seated or load > 0.95
		_check(not down.ko, "Knockdown tratado como apagão")
		if guard != "" and float(stage._act.p) > 0.70:
			_check(load > 0.87 and not down.plant, "Levantou antes da perseguição")
	_check(stage._act.get("type") != "kd" and seated, "Knockdown não completou a queda")
	_check(kd == original, "A transmissão alterou o evento da luta")
	if guard == "":
		_check(stage.st.pos == "solto" and float(down.pose.sit) < 0.1, "A recuperação não voltou à base")
	else:
		_check(stage.st.pos == "chao" and stage.st.g == guard and stage.st.top == 0, "Destino errado no chão")
	stage.free()


func _impact_handoff() -> void:
	var world := GameWorld.new()
	world.rng.seed = 327
	var stage := FightStage2D.new()
	stage.setup(world, FighterGenerator.make(world, "M84", 75.0), FighterGenerator.make(world, "M84", 74.0))
	stage.archive_clip = true
	var strike := {"type":"golpe", "k":"direto", "side":0, "pos":"solto", "dist":1, "g":"", "top":-1, "cage":false, "r":1, "t":22.0,
		"hit":true, "dmg":1.4, "z":"head"}
	var result := {"type":"fim", "m":"KO", "ko":"desaba", "side":0, "pos":"solto", "dist":1, "g":"", "top":-1, "cage":false, "r":1, "t":22.0}
	var events := [strike.duplicate(), result.duplicate()]
	stage.add_beat(strike)
	stage.add_beat(result)
	var delay := 0.0
	for i in 150:
		stage._process(1.0 / 60.0)
		if stage._ended:
			break
		if stage._act.get("hit", false):
			delay += 1.0 / 60.0
	_check(stage._ended and delay > 0.0 and delay < 0.14, "Retorno à guarda antes do nocaute")
	_check(events == [strike, result], "A queda modificou o resultado")
	_check(stage._fall.has("body"), "Sem trajetória para o nocaute")
	stage.free()


func _initialize() -> void:
	_impact_handoff()
	_contact_response()
	for guard: String in ["", "guarda", "lateral"]:
		_continuation(guard, false)
		_continuation(guard, true)
	for k in [-1, 0, 1, 2, 3]:
		for side: float in [-1.0, 1.0]:
			for fence in [true,false]:
				var ref := _run(k, side, fence, 30, false)
				_check(_run(k, side, fence, 120, false) == ref, "Variação entre 30 e 120 Hz")
				_check(_run(k, side, fence, 60, true).a != ref.a, "Queda indiferente ao atleta")
	print("Quedas ", cases, ", dois lados, grade, retorno e limite articular, falhas ", failures)
	quit(int(failures > 0))
