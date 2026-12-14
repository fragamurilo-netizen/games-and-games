extends SceneTree
## Exercita a fila e a drenagem do palco nas três velocidades, com beats reais.
## Não mede FPS: os quadros são avançados manualmente, sem esperar o renderizador.

func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 116
	var a := FighterGenerator.make(w, "M70", 70)
	var b := FighterGenerator.make(w, "M70", 70)
	var failures := int(not is_equal_approx(AppSettings.FIGHT_SPEEDS[0], 1.0))
	for seed_value in [7, 41, 76, 2027]:
		var r := RandomNumberGenerator.new()
		r.seed = seed_value
		var e := FightEngine.new()
		e.setup(a, b, 3, false, r)
		e.begin_round()
		while e.round_live:
			e.step_round()
		var rng_before := r.state
		for speed in 3:
			var stage := FightStage2D.new()
			stage.setup(w, a, b)
			stage.intro = false # A caminhada pausa o relógio; está coberta pelo runner de tela.
			stage.size = Vector2(600, 620)
			root.add_child(stage)
			stage.set_process(false)
			stage.time_scale = AppSettings.FIGHT_MOTION[speed]
			var at := 0
			var clock := 0.0
			var wall := 0.0
			var max_queue := 0
			var fed_at := 0.0
			while wall < FightEngine.ROUND_S / AppSettings.FIGHT_SPEEDS[speed] + 20.0:
				clock += AppSettings.FIGHT_SPEEDS[speed] / 30.0
				while at < e.beats.size() and float(e.beats[at].get("cue", e.beats[at].t)) <= clock:
					stage.add_beat(e.beats[at])
					at += 1
					fed_at = wall
				max_queue = maxi(max_queue, stage._queue.size())
				stage._process(1.0 / 30.0)
				wall += 1.0 / 30.0
				if at == e.beats.size() and stage.idle():
					break
			var drain := wall - fed_at
			if at != e.beats.size() or not stage.idle() or max_queue > 14 or drain > 15.0 or r.state != rng_before:
				failures += 1
				printerr("Falha de fila/tempo/semente: ", seed_value, " / ", speed)
			# Pular deve consumir toda a fila sem acumular dicionários nem mudar o motor.
			for beat: Dictionary in e.beats:
				stage.add_beat(beat)
			stage.skip()
			if not stage._queue.is_empty() or r.state != rng_before:
				failures += 1
			print(JSON.stringify({"semente": seed_value, "velocidade": speed, "lances": e.beats.size(), "fila_max": max_queue,
				"segundos_animados": snappedf(wall, 0.01), "drenagem_final_s": snappedf(drain, 0.01)}))
			stage.free()
	print("Sonda de tempo/fila: ", failures, " falhas")
	quit(int(failures > 0))
