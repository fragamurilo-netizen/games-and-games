extends "res://tools/inicio_shots_runner.gd"
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=round_tv_runner
var _fail := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		_fail += 1


func _world(fight_seed: int) -> GameWorld:
	var w := GameWorld.new()
	w.rng.seed = fight_seed
	w.seed = fight_seed
	var team := Team.new()
	team.name = "Nova Era"
	team.id = 4
	team.is_user = true
	w.teams[4] = team
	w.user_team_id = 4
	var ev := FightEvent.new()
	ev.id = 10
	ev.name = "Prime Combat 87"
	ev.nation = "BRA"
	ev.city = "Recife"
	ev.tier = 1
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = 1
	b.event_id = ev.id
	b.rounds = 3
	for i in 2:
		var f := FighterGenerator.make(w, b.division, 72)
		f.bout_id = b.id
		w.fighters[f.id] = f
		if i == 0:
			b.a = f.id
			f.team_id = 4
		else:
			b.b = f.id
	ev.bouts.append(b.id)
	w.bouts[b.id] = b
	return w


## Momento decisivo aberto (4.23): esta prova é da transmissão, então deixa correr.
func _let_run(fs: FightScreen) -> void:
	if is_instance_valid(fs._moment_card):
		fs._moment_card.leave()


func _seek(stoppage: bool) -> int:
	for i in range(200, 260):
		var w := _world(i)
		var res := Career.engine_for(w, w.bout(1), true).run_all()
		if (int(res.round) == 1) == stoppage:
			return i
	return 200


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(6)
	# A prova precisa de uma luta que acaba no primeiro round e de outra que chega ao gongo. Procura a
	# semente no motor de agora, para não depender da calibragem de uma versão.
	var stoppage := "--stoppage" in OS.get_cmdline_user_args()
	var fight_seed := _seek(stoppage)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			fight_seed = int(a.substr(7))
	var w := _world(fight_seed)
	GameManager.world = w
	Tutorial.skip(w)
	AppSettings.fight_view = "2d"
	AppSettings.reduce_motion = false
	UIManager.push("fight", {"bout": 1, "spectator": "--spectator" in OS.get_cmdline_user_args()})
	var fs := UIManager.current() as FightScreen
	if fs == null or fs._stage == null:
		get_tree().quit(1)
		return
	fs.set_process(false)
	var stage := fs._stage
	stage.intro = false
	stage.walkout = false
	stage.set_process(false)
	fs._speed = 2 if "--fast" in OS.get_cmdline_user_args() else 1
	if "--normal" in OS.get_cmdline_user_args():
		fs._speed = 0
	await _frames(5)
	for tick in 9900:
		if fs._state != "round":
			break
		_let_run(fs)
		fs._process(1.0 / 30)
		stage._process(1.0 / 30)
		if tick % 250 == 0:
			await _frames(1)
	fs.set_process(false)
	print("Gongo ",fs._state," | ",stage.clips.size()," cortes | ",stage._rec_clock," s | ",fs._e.round_no)
	if stoppage:
		# A luta que acaba antes do gongo mostra os melhores momentos e só então o resultado.
		_check(fs._state == "recap" and fs._e.finished and fs._e.round_no == 1, "Melhores momentos na interrupção")
		_check(stage.in_replay() and fs._b.result.is_empty(), "Resultado espera a retrospectiva")
		for tick in 1500:
			if fs._state != "recap":
				break
			stage._process(1.0 / 30)
			fs._process(1.0 / 30)
		_check(fs._state == "done" and fs._e.finished and fs._e.round_no == 1, "Interrupção no primeiro round")
		_check(not stage.in_replay() and not fs._b.result.is_empty(), "Resultado sem abrir o intervalo")
		AudioManager.crowd_stop(0.01)
		await _frames(12)
		print("CagePulse TV na interrupção · ",_fail," falhas")
		get_tree().quit(int(_fail > 0))
		return
	if fs._state != "recap":
		push_error("Sem resumo no primeiro gongo")
		get_tree().quit(1)
		return
	var rs := fs._e.round_stats.duplicate(true)
	var previous := fs._e.rng.state
	var seen := 0.0
	for clip: Dictionary in stage.clips:
		print(clip.beat.type, " ", clip.beat.t, " | ", clip.frames.size(), " amostras")
		_check(clip.beat.r == 1 and fs._e.beats.any(func(b: Dictionary) -> bool: return b.id == clip.beat.id), "Lance fora da transmissão")
		_check(clip.start >= seen and clip.finish > clip.start and clip.finish <= stage._rec_clock, "Amostras fora da ordem")
		seen = clip.finish
	_check(stage.clips.size() <= 3 - fs._speed, "A velocidade rápida deveria reduzir a montagem")
	var video := "--video" in OS.get_cmdline_user_args()
	var movie := OS.has_feature("movie")
	print("Início dos cortes ", Engine.get_process_frames())
	var captured := -1
	for tick in 500:
		if fs._state != "recap":
			break
		stage._process(1.0 / 30)
		fs._process(1.0 / 30)
		if fs._state != "recap":
			break
		var pick: Dictionary = stage.clips[fs._recap_take]
		if movie:
			await get_tree().process_frame
		elif video:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/tv%04d.png" % [out_dir, tick])
		if captured != fs._recap_take and stage.replay.t + pick.start >= pick.at:
			captured = fs._recap_take
			if DisplayServer.get_name() != "headless" and not movie:
				await _shot("reprise-%d" % captured)
			if movie:
				continue
			var pos: float = stage.replay.t
			fs._pause_recap()
			await _frames(2)
			_check(not stage.is_processing() and pos == stage.replay.t, "Pausa")
			fs._pause_recap()
			stage.set_process(false)
		if "--skip" in OS.get_cmdline_user_args() and captured == 0:
			fs._leave_recap()
			break
	_check(fs._state == "corner" and fs._e.round_no == 1 and not stage.in_replay(), "Retorno ao corner")
	_check(fs._e.rng.state == previous and fs._e.round_stats == rs and fs._b.result.is_empty(), "A TV alterou o combate")
	if movie:
		print("Volta ao vivo ", Engine.get_process_frames())
		await _frames(35)
	elif DisplayServer.get_name() != "headless":
		await _shot("intervalo")
	if fs._state == "corner":
		await _frames(2)
		fs.footer().get_child(0).pressed.emit()
		_check(fs._e.round_no == 2 and fs._state == "round" and stage.clips.is_empty(), "Início do round 2")
		fs._skip = true
		fs._clock = 99999
		fs.set_process(false)
		stage.set_process(false)
		for i in 240:
			_let_run(fs)
			fs._process(1.0 / 30)
			stage._process(1.0 / 30)
			if fs._state != "round":
				break
		_check(fs._state in ["done", "corner"] and not stage.in_replay(), "Pular o round")
	AudioManager.crowd_stop(0.01)
	await _frames(12)
	# Sair com as telas ainda compilando em segundo plano acusa erro de carga na saída.
	await UIManager.screens_ready()
	print("CagePulse TV no intervalo · ",_fail," falhas")
	get_tree().quit(int(_fail > 0))
