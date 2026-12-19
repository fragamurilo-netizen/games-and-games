extends Node
## Verifica as escolhas em tela. --all também salva cada ficha.
## --enter=agencia percorre o carregamento, a manhã e o HUD em 3D.
## --story confere o caminho de uma decisão até a conversa no escritório.
func _ready() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	var out := "user://menu.png"
	var enter := ""
	var profile := ""
	var all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--profile="):
			profile = a.substr(10)
		if a.begins_with("--enter="):
			enter = a.substr(8)
		if a == "--all":
			all = true
	var menu: Control = game._menu
	var screen := get_viewport().get_visible_rect()
	for i in menu._companies.size():
		if not all and i > 0:
			break
		menu._select(i, false)
		for frame in 4:
			await RenderingServer.frame_post_draw
		for btn: Button in menu.find_children("*", "Button", true, false):
			if btn.is_visible_in_tree() and not screen.encloses(btn.get_global_rect()):
				push_error("Controle fora da tela " + btn.text)
				get_tree().quit(1)
				return
		var path := out if i == 0 else out.get_basename() + str(i) + ".png"
		if get_viewport().get_texture().get_image().save_png(path) != OK:
			get_tree().quit(1)
			return
	if enter.is_empty():
		get_tree().quit()
		return
	for i in menu._companies.size():
		if menu._companies[i].id == enter:
			menu._names[i].pressed.emit()
			var play: Button = menu._offers[i].find_children("*", "Button", true, false)[0]
			play.pressed.emit()
			break
	while game._menu != null:
		await get_tree().process_frame
	print("Empresa carregada ", game.sim.company.id, " | equipe ", game.workers.size())
	for j in 250:
		game.sim.tick(0.5)
		if not game.sim.pending_event.is_empty():
			for control in game.hud._modal_box.get_children():
				if control is Button and not control.is_queued_for_deletion():
					control.pressed.emit()
					break
	for w: Worker in game.workers.values():
		w._display_ready = false
		w.tick(0.1, 0.1)
	game.rig.target = Vector3(9, 0.6, 11.8)
	game.rig.yaw = deg_to_rad(-28.0)
	game.rig.pitch = deg_to_rad(-30.0)
	game.rig.distance = 9.7
	game.rig.snap()
	for j in 9:
		await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(out.get_basename() + "-jogo.png")
	print("Captura do expediente ", result)
	if result == OK and "--story" in OS.get_cmdline_user_args():
		result = await _story(game, out.get_basename())
		print("Captura da história e da conversa ", result)
	if not profile.is_empty() and game.workers.has(profile):
		game.hud.set_speed(0)
		game._select(profile)
		game.hud._profile_tabs.current_tab = 2
		for frame in 16:
			await RenderingServer.frame_post_draw
			if frame >= 4 and game.hud._portrait.texture != null:
				break
		if game.hud._portrait.texture == null:
			push_error("Retrato ausente")
			result = FAILED
		elif result == OK:
			result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-perfil.png")
		game._act(profile, "demitir")
		for frame in 4:
			await RenderingServer.frame_post_draw
		if result == OK:
			result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-rh.png")
		print("Captura da gestão ", result)
	await get_tree().process_frame
	game.queue_free()
	await get_tree().process_frame
	print("Escritório liberado")
	await get_tree().process_frame
	get_tree().quit(result)

func _story(game: Node, base: String) -> Error:
	game.hud.set_speed(0)
	var story: Node = game.story
	story.auto_play = false
	story.play(0)
	if not story.active or story.stage == null:
		return ERR_UNAVAILABLE
	story.advance()
	for step in 22:
		story.step(1.0 / 30.0, false)
	for shot: String in ["reuniao", "escolha"]:
		for i in 5:
			await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(base + "-" + shot + ".png") != OK:
			return ERR_CANT_CREATE
		if not story.deciding:
			story.skip()
	story.choose(0)
	story.close()
	var sim: OfficeSim = game.sim
	var actor: Employee = sim.by_id[story.arc.history.back().cast.b.id]
	var old := [actor.pos, actor.status, sim.boss.pos]
	actor.pos = sim.layout.room_center("O")
	actor.status = "presente"
	sim.boss.pos = actor.pos + Vector3.RIGHT * 0.5
	sim.ai.dialogue.set_topic(actor, "")
	game._open_chat(actor.id)
	if game._chat_overlay == null:
		return ERR_UNAVAILABLE
	for phrase: String in ["O que você achou da reunião?", "Por quê?"]:
		game._chat_overlay._send(phrase)
		if actor.mente.conversa.ultimo_ato != "enredo":
			return ERR_INVALID_DATA
	for i in 5:
		await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(base + "-conversa.png")
	game._chat_overlay._finish()
	actor.pos = old[0]
	actor.status = old[1]
	sim.boss.pos = old[2]
	actor.fala = ""
	sim.boss.fala = ""
	return err
