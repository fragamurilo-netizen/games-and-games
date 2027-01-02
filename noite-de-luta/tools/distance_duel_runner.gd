extends "res://tools/menus_navegacao_runner.gd"
## godot --script res://tools/design_shots.gd -- --runner=distance_duel_runner --out=/tmp/duelo
## Em um diretório de dados vazio. Fotografa o jogo, nunca um resultado pré-escolhido.
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Scale := preload("res://scripts/ui/scale_kit.gd")
const NightScreen := preload("res://scripts/ui/screens/fight_night_screen.gd")

func _snap(label: String) -> void:
	print("TELA ", label)
	if DisplayServer.get_name() == "headless":
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir,label])


func _run() -> void:
	if FileAccess.file_exists(Night.FILE) or GameManager.any_save():
		printerr("A demonstração automatizada exige um perfil vazio.")
		get_tree().quit(2)
		return
	var old := "--antes" in OS.get_cmdline_user_args()
	AppSettings.sound = false
	AppSettings.music = false
	AppSettings.fight_theater = false
	AppSettings.fight_panels = true
	AppSettings.fight_speed = 0
	AppSettings.fight_quality = 0
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	UIManager.goto("menu")
	await _frames(5)
	var w := Duel.create()
	Night.save(w)
	UIManager.push("fight_night")
	await _frames(4)
	var screen := UIManager.current() as NightScreen
	var b: Bout = w.bouts.values()[0]
	screen._world = w
	screen._resume()
	screen._side = "-1"
	screen._view = "2d"
	screen.refresh()
	await _shot("01-card")
	Scale.show(w,b)
	await _shot("02-pesagem")
	UIManager.close_modal()
	await _frames(5)
	if old:
		UIManager.push("fight",{"exhibition":w,"bout":b.id,"spectator":true,"control":-1,"view":"2d"})
	else:
		screen.call("_demo")
	var live := UIManager.current() as FightScreen
	live.set_process(false)
	if old:
		Duel.prepare(live._e)
	await _frames(2)
	w = live.world()
	b = live._b
	var stage := live._stage
	stage.set_process(false)
	await _snap("03-abertura")
	# Segue os controles e o relógio da tela no começo do primeiro round.
	stage.walkout = false
	stage.skip()
	var swapped := false
	var stand := false
	# A primeira entrada pode vir depois de uma longa disputa em pé.
	# Percorre o assalto a 30 Hz sem forçar ação, relógio ou resultado.
	var ground := false
	for i in ceili((FightEngine.ROUND_S + 5.0) * 30.0):
		if live._state != "round" or live._e.round_no != 1:
			break
		stage._process(1.0/30.0)
		live._process(1.0/30.0)
		if stage._act.get("type") == "golpe" and not swapped and not stand and i % 8 == 0:
			stand = true
			await _snap("04-em-pe")
		if stage._act.get("type") == "queda" and not swapped:
			var saved := [live._clock,live._e.rng.state,live._bi,stage._act_n,stage._act.p]
			swapped = true
			live._view_mode = "octagon3d"
			live._mount_view()
			live._view3d.set_process(false)
			live._view3d._process(1.0/30.0)
			live._notification(NOTIFICATION_APPLICATION_PAUSED)
			if not old:
				live._process(0.25)
			_check(live._stage == stage and saved == [live._clock,live._e.rng.state,live._bi,stage._act_n,stage._act.p],"Troca e suspensão na queda")
			await _snap("05-queda")
			live._notification(NOTIFICATION_APPLICATION_RESUMED)
			live._view_mode = "2d"
			live._mount_view()
			stage.set_process(false)
			_check(live._stage == stage and saved == [live._clock,live._e.rng.state,live._bi,stage._act_n,stage._act.p],"2D preserva a queda")
		if swapped and stage._act.get("type") in ["gnp", "disputa"]:
			ground = true
			await _snap("06-chao")
			break
	_check(swapped, "Abriu a primeira queda")
	_check(ground, "Chegou à disputa no chão depois da troca de vista")
	for i in 80:
		if live._state == "done":
			break
		if live._state == "corner":
			if live._e.round_no == 1:
				await _snap("07-intervalo")
			live._start_round()
		if live._state == "recap":
			live._leave_recap()
			continue
		live._clock = 99999.0
		live._skip = true
		live._process(1.0/30.0)
		stage._process(0.15)
		live.set_process(false)
	_check(b.status == "feita", "Chegou ao resultado")
	live._end_reveal()
	await _frames(8)
	await _snap("08-resultado")
	var expected := Night.engine(w,b)
	Duel.prepare(expected)
	var score := expected.run_all()
	_check(score == live._e.result and expected.cards == live._e.cards and expected.round_stats == live._e.round_stats, "Resultado, cartões e rounds")
	_check(expected.beats == live._e.beats, "Mesmos lances em todas as vistas")
	if not b.reel.is_empty():
		UIManager.push("replay",{"bout":b.id,"tv_world":w,"exhibition":true,"view":"2d"})
		await _frames(6)
		var tv: Variant = UIManager.current()
		await _snap("09-reprise")
		if not old:
			tv.call("_review")
			await _frames(3)
			await _snap("10-leitura")
			if UIManager.has_modal():
				var viewer: Variant = _find_viewer(UIManager._modals.back())
				_check(viewer != null, "Seletor da transmissão")
				if viewer != null:
					viewer._slider.value = 6
					viewer._watch()
					await _frames(3)
					_check(tv._seeking, "Abre o lance escolhido")
			else:
				_check(false, "Abre o diagnóstico")
			_check(expected.beats == live._e.beats and expected.rng.state == live._e.rng.state,"Rever não altera a luta")
	print("DUELO ",[old,live._e.beats.size(),live._e.cards,b.result.method,fails])
	UIManager.goto("menu")
	await _frames(4)
	get_tree().quit(int(fails != 0))


func _find_viewer(n: Node) -> Node:
	if n.has_method("_show_read"):
		return n
	for child in n.get_children():
		var viewer := _find_viewer(child)
		if viewer != null:
			return viewer
	return null
