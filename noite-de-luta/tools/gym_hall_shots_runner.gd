extends "res://tools/inicio_shots_runner.gd"
## Godot --resolution 390x844 --fixed-fps 30 --script res://tools/design_shots.gd -- --runner=gym_hall_shots_runner --out=DIR [--filme]
## Use uma pasta XDG_DATA_HOME de teste. O runner confirma o treino e salva.
var _film := false
var _n := 0
var hall: Variant
var issues := 0


func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		issues += 1


func _take(label: String, frames: int = 15) -> void:
	if not _film:
		await _shot(label)
		return
	for i in frames:
		await get_tree().process_frame
		if i % 2 == 1:
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			image.save_jpg(out_dir.path_join("f%04d.jpg" % _n), 0.88)
			_n += 1


func _run() -> void:
	_film = "--filme" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(7)
	var w := Career.new_career("Maré Alta", "MAR", "BRA", "Recife", Color("#C62B35"), Color("#F7EBE6"), 350000.0, 2171)
	w.user_team().facilities = {"tatame": 2, "ringue": 1, "fisico": 2, "recup": 1, "aloja": 1, "video": 1}
	for div: String in ["M70", "F57", "M70", "F57"]:
		var f := FighterGenerator.make(w, div, 60.0, 25, false, "BRA")
		f.team_id = w.user_team_id
		f.condition = 100.0
		f.potential = 92.0
		f.contract = {"cut": 0.2, "fights": 6}
		w.fighters[f.id] = f
	GameManager.world = w
	Tutorial.skip(w)
	UIManager.goto("hub")
	UIManager.push("gym")
	await _frames(12)
	hall = UIManager.current().find_child("GymHall", true, false)
	if hall == null:
		push_error("Academia ausente")
		get_tree().quit(1)
		return
	await _take("01-sala", 34)
	var initial: Vector2 = hall.room.player
	var tap := InputEventScreenTouch.new()
	tap.position = Vector2(hall.room.size.x * 0.63, hall.room.size.y * 0.9)
	tap.pressed = true
	hall.room._gui_input(tap)
	tap.pressed = false
	hall.room._gui_input(tap)
	await _take("02-caminhada", 28)
	_check(hall.room.player.distance_to(initial) > 5, "O toque não moveu o treinador")
	hall.room.move_to(1)
	if _film:
		await _take("deslocamento", 42)
	await _frames(35 if not _film else 2)
	for i in 40:
		if not hall.room.walking:
			break
		await _frames(1)
	_check(hall.room.area == 1, "Chegada ao tatame")
	await _take("03-tatame", 20)
	hall.room._tap(Vector2(hall.room.size.x * 0.39, hall.room.size.y * 0.51))
	await _frames(3)
	await _frames(6)
	await _take("04-conversa", 18)
	_check(UIManager.has_modal(), "Conversa não abriu")
	hall._answer(hall.a, "elogiar")
	await _frames(5)
	_check(Morale.talk_wait(w, hall.a) > 0, "Conversa sem efeito")
	UIManager.close_all_modals()
	hall._setup_session()
	await _frames(3)
	_check(hall.room.show_pair, "Sem plano de treino")
	await _take("05-plano", 24)
	hall._start(1)
	await _frames(8)
	_check(hall.room.spar, "Sparring não começou")
	await _take("06-sparring", 94)
	hall.room.finish_round()
	await _take("07-resultado", 18)
	_check(int(hall.a.training.get("spar_room", {}).get("n", 0)) == 1, "Não registrou o treino")
	if not _film:
		hall._home()
		for i in [2, 3]:
			hall.room.move_to(i)
			hall.room._travel(0.1, true)
			await _take("08-forca" if i == 2 else "09-banco")
		hall.room.move_to(0)
		hall.room._travel(0.1, true)
		hall._setup_session()
		hall._switch(hall.options.back())
		_check(hall.partner.id == -70, "Parceiro convidado")
		hall._set_drill("queda")
		hall._set_load("forte")
		hall._start(2)
		_check(not hall.room.spar, "Rejeitar opção de round inválida")
		hall._setup_session()
		hall._switch(hall.options.back())
		hall._set_drill("queda")
		hall._start(1)
		_check(hall.room.spar, "Treino com convidado")
		for i in 1200:
			if not hall.room.spar:
				break
			hall.room._sparring(0.06)
		_check(not hall.room.spar and hall.a.training.get("spar_room", {}).get("skill", "") == "queda", "Conclusão automática")
	print("Salão · falhas ", issues, " · quadros gravados ", _n)
	get_tree().quit(int(issues > 0))
