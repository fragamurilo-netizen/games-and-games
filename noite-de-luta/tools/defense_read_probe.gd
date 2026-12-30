extends SceneTree
## godot --headless --path . -s res://tools/defense_read_probe.gd -- --n=48
const Defense := preload("res://scripts/systems/defense_read.gd")
const Patterns := preload("res://scripts/systems/tape_patterns.gd")
const Recording := preload("res://scripts/systems/bout_recording.gd")
const PICKS := 2048
var failures := 0
var observations := {}
var choices := 0
var corners := 0
var replayed := 0
var replies := 0
var attempts := 0


func _check(ok: bool, reason: String) -> void:
	if not ok:
		if failures < 8:
			printerr("Erro · ", reason)
		failures += 1


func _make(a: Fighter, b: Fighter, number: int, live: bool) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(a, b, 3, false, rng, {"adjustments":true, "narrate":live, "diagnostics":live, "capture":live})
	for i in 2:
		e.set_plan(i, FightPlan.DEFAULT)
	return e


func _distribution(e: FightEngine) -> Vector3i:
	e.rng.seed = 8720
	var lines := Vector3i.ZERO
	for k in PICKS:
		var kind := e._pick_strike(0, 1)
		var zone: String = FightEngine.STRIKES[kind].zone
		lines[FightEngine.Adjustment.line(zone)] += 1
	return lines


func _paired_choices(a: Fighter, b: Fighter) -> void:
	var e := _make(a, b, 12, false)
	e.begin_round()
	e.t = 21.0
	var book: Defense = e.weapons[0].habits
	var baseline := _distribution(e)
	var random_state := e.rng.state
	var normal := e._response_weights(0)
	for k in 3:
		book.observe("head", "block", 2.0)
	_check(book.key.is_empty(), "Uma única série ainda não define um hábito")
	book.observe("head", "block", 13.0)
	_check(book.key == "shell" and normal == Vector3.ONE, "Guarda alta reconhecida")
	var good := book.confidence(e.t, 0.8, 0.0)
	_check(good > book.confidence(e.t, 0.8, 0.8) and good > book.confidence(e.t, 0.3, 0.0), "Fadiga e leitura")
	_check(e.rng.state == random_state and e.weapons[1].habits.key.is_empty(), "Independência")
	var high := _distribution(e)
	var call := FightStudy.review(e, 0)
	_check(call.evidence == "shell" and call.plan.alvo == 2, "O córner pede o tronco")
	_check(high.y > baseline.y and high.x < baseline.x, "Muda o alvo quando pode")
	e.set_plan(0, FightPlan.DEFAULT.merged({"alvo":1}, true))
	_check(e._response_weights(0) == Vector3.ONE, "Respeita a ordem explícita")
	e.set_plan(0, FightPlan.DEFAULT)
	book.observe("head", "", 14.0)
	book.observe("head", "", 15.0)
	_check(book.key == "", "Abandona a leitura desmentida")
	book.observe("legs", "check", 15.0)
	book.observe("legs", "check", 20.0)
	var low := _distribution(e)
	_check(low.z < baseline.z and low.x > baseline.x, "Evita repetir o choque de canelas")
	e.set_control(0)
	_check(e._response_weights(0) == Vector3.ONE, "Não escolhe pelo jogador")
	book.refresh(e.t + Defense.AGE + 1)
	_check(book.key.is_empty(), "Apaga dados vencidos")
	book.observe("body", "cover", 120.0)
	book.observe("body", "cover", 127.0)
	_check(book.key == "cover", "Reconhece costelas protegidas")
	e.begin_round()
	_check(book.key.is_empty(), "Sinais não vazam entre rounds")
	print("Mesmas %d escolhas, distância média. Cabeça, corpo e pernas" % PICKS)
	print("Sem padrão ",baseline," · guarda alta ",high," · canela levantada ",low)


func _verify_tape(e: FightEngine) -> void:
	var index := Patterns.new(e.beats)
	choices += index.decisions.size()
	for j: int in index.insights:
		var signal_info: Dictionary = index.insights[j]
		var source: int = signal_info.origin
		var d: Dictionary = e.beats[j]
		var before: Dictionary = e.beats[source]
		var key: String = signal_info.key
		_check(source < j and d.r == before.r and d.side == before.side, "Amostra fora do tempo ou do lado")
		if key == "stuffed":
			_check(before.type == "queda" and not before.ok, "Exemplo de queda")
		else:
			_check(Defense.response(before.z, before.get("def", "")) == key, "Exemplo de defesa")
		observations[key] = int(observations.get(key, 0)) + 1
		var end := int(signal_info.get("reply", source))
		var clip := Recording.clip(e.beats, end)
		if end != source:
			var reply: Dictionary = e.beats[end]
			_check(end < j and end > source and reply.ctr and reply.hit and reply.side != d.side, "Resposta sem relação")
			replies += 1
		_check(clip.back().id == e.beats[end].id and clip.front().r == d.r and before in clip, "Recorte sem o lance de origem")
		replayed += 1
	for j in e.beats.size():
		var d: Dictionary = e.beats[j]
		if not d.has("read"):
			continue
		attempts += 1
		if d.read.has("reaction"):
			_check(index.insights.has(j) and index.insights[j].applied, "Decisão da IA perdida")
	if index.decisions.is_empty():
		return
	# O prefixo dá a mesma leitura ainda que não exista o restante da luta.
	var end_idx: int = index.decisions.front()
	var past := e.beats.slice(0, end_idx + 1, 1, true)
	var prefix := Patterns.new(past)
	_check(prefix.insights[end_idx] == index.insights[end_idx] and prefix.totals[end_idx] == index.totals[end_idx], "Vazamento do futuro")
	for d: Dictionary in past:
		if d.has("read"):
			d.read.erase("reaction")
	var legacy := Patterns.new(past)
	_check(legacy.decisions.is_empty() and legacy.insights.has(end_idx), "Fita sem metadados ganhou decisão inventada")


func _initialize() -> void:
	var count := 48
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			count = int(a.substr(4))
	var world := GameWorld.new()
	world.rng.seed = 450
	var t0 := Time.get_ticks_msec()
	for k in count:
		var a := FighterGenerator.make(world, "M77", 74)
		var b := FighterGenerator.make(world, "M77", 74)
		if k == 0:
			_paired_choices(a, b)
		var e := _make(a, b, k + 40450, true)
		while not e.is_over():
			e.run_round()
			if e.finished or e.round_no >= e.rounds:
				break
			e.between_rounds()
			if e.finished:
				break
			for side in 2:
				var call := e.apply_corner(side)
				if Defense.LINE.has(call.evidence):
					corners += 1
					_check(not FightStudy.examples(e, side, call.evidence).is_empty(), "Conselho sem trecho")
					_check(e.plans[side].alvo == Defense.TARGET[call.evidence], "Ajuste do córner")
		e.finalize()
		var fast := _make(a, b, k + 40450, false)
		var outcome := fast.run_all()
		_check(e.result == outcome and e.rng.state == fast.rng.state and e.cards == fast.cards, "Simulação rápida divergiu")
		_verify_tape(e)
	print("%d pares · %d lances · %d leituras aplicadas na seleção · %d instruções nos intervalos · %d trechos" % [count,attempts,choices,corners,replayed])
	print("Padrões no estudo ", observations, " · trechos com contragolpe após a defesa ", replies)
	_check(count < 16 or (choices > 0 and corners > 0), "Ausência de adaptações")
	print("Falhas %d · %.1f s" % [failures, (Time.get_ticks_msec()-t0)/1000.0])
	quit(int(failures > 0))
