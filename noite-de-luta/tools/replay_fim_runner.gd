extends "res://tools/play_pad_runner.gd"
## Os replays do fim e os melhores momentos, com o relógio e o palco andando de verdade.
## XDG_DATA_HOME isolado. `--final=FIN` termina em finalização, sem ele em nocaute.
## godot --headless --fixed-fps 30 --path . --script res://tools/design_shots.gd -- --runner=replay_fim_runner


## O laço de desenho fica desligado entre as capturas. Precisa de --fixed-fps, e teria de
## sair daqui se o jogo passasse a usar partículas de GPU.
func _photo(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	_still = false
	if not await _enter():
		get_tree().quit(1)
		return
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	# `--passo=N` guarda uma imagem a cada N quadros da reprise, para ver a câmera andar.
	var step := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--passo="):
			step = int(a.trim_prefix("--passo="))
	# `--golpes=a,b` escolhe os golpes que enchem o álbum.
	var moves := ["direto", "chute_corpo", "gancho", "chute_alto"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--golpes="):
			moves = Array(a.trim_prefix("--golpes=").split(","))
	var by_tap := "--final=FIN" in OS.get_cmdline_user_args()
	var e := _s._e
	var mine := e.control_side
	if _s._stage.holding():
		_s._stage.skip_intro()
	for i in 20:
		await get_tree().process_frame
	# Alguns golpes de verdade enchem a fita e o álbum.
	for k in 7:
		_stand()
		for tries in 6:
			e.direct_step(DT, Vector2.ZERO, moves[k % moves.size()])
			if bool(e.beats.back().get("hit", false)):
				break
			_stand()
		for i in 50:
			await get_tree().process_frame
	if e.finished:
		by_tap = false
	elif by_tap:
		_force_ring(mine, mine, "costas", "mata_leao")
		for i in 60:
			await get_tree().process_frame
		if e.direct_duel != null:
			e.direct_duel.meter = 1.0
			e.direct_duel.at[0] = e.direct_duel.at[1]
	else:
		_stand()
		e.direct_step(DT, Vector2.ZERO, "direto")
		e._finish(mine, "KO", "nocaute (direto)", {"k": "direto"})
	var seen := {}
	var states: Array[String] = []
	var age := 0
	var last := ""
	for i in 3600:
		await get_tree().process_frame
		if not is_instance_valid(_s) or _s._state == "done":
			break
		var stage := _s._stage
		if states.is_empty() or states.back() != _s._state:
			states.append(_s._state)
		if not stage.in_replay() or float(stage.replay.get("hold", 0.0)) > 0.0:
			last = ""
			continue
		var key := "%s-%d-%s" % [_s._state, stage.replay_take() + 1, stage.replay_shot()]
		age = age + 1 if key == last else 0
		last = key
		if not seen.has(key):
			seen[key] = 0
		seen[key] += 1
		if step > 0 and age % step == 0:
			await _photo("%s-%03d" % [key, age])
		elif step == 0 and age == 45:
			await _photo(key)
		if key.begins_with("round-3-") and age == 30:
			# Da terceira tomada, que muda de luta para luta, o corte leva direto ao ao vivo.
			_key(KEY_J, true)
			_key(KEY_J, false)
	print("Tomadas: ", seen)
	print("Fases: ", states)
	_check(e.finished, "Luta terminou")
	_check(seen.keys().any(func(k: String): return k in ["round-1-aberta", "round-1-alta"]), "Replay do fim abre no plano aberto")
	_check(seen.keys().any(func(k: String): return k in ["round-2-batida", "round-2-rosto", "round-2-impacto", "round-2-rasteira", "round-2-solo"]), "Segunda tomada de perto")
	_check(seen.keys().any(func(k: String): return k.begins_with("recap-1")), "Melhores momentos antes do resultado")
	_check(_s._state == "done", "Resultado depois da retrospectiva")
	RenderingServer.render_loop_enabled = true
	GameManager.close_career()
	GameManager.delete_save()
	print("Reprises · %d falhas" % fails)
	get_tree().quit(int(fails > 0))
