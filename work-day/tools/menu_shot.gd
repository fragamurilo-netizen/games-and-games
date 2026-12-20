extends Node
## Verifica as escolhas em tela. --all também salva cada ficha.
## --enter=agencia percorre o carregamento, a manhã e o HUD em 3D.
## --story confere o caminho de uma decisão até a conversa no escritório.
func _ready() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	var out := "user://menu.png"
	var computer := "--computer" in OS.get_cmdline_user_args()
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
		if computer:
			game.desk_state.tick()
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
	if result == OK and computer:
		game._open_desk(DeskInteractions.OWN_DESK)
		if game._desk_overlay and game.desk_state.access(DeskInteractions.OWN_DESK):
			for j in 5:
				await RenderingServer.frame_post_draw
			result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-computador.png")
			game._desk_overlay._finish()
		else:
			result = ERR_UNAVAILABLE
		print("Captura do computador ", result)
	if result == OK and "--improv" in OS.get_cmdline_user_args():
		game.improv.ticket.pressed.emit()
		if not game.improv.panel.visible:
			result = ERR_UNAVAILABLE
		else:
			for j in 5:
				await RenderingServer.frame_post_draw
			result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-improviso.png")
			game.improv._close(false)
		print("Captura do improviso ", result)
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
		if result == OK and "--bonds" in OS.get_cmdline_user_args():
			var pick: OptionButton = game.hud._panel_box.find_child("RelationshipTarget", true, false)
			if pick and pick.item_count > 1:
				pick.select(1)
				pick.item_selected.emit(1)
				for frame in 4:
					await RenderingServer.frame_post_draw
				result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-relacoes.png")
			else:
				result = ERR_UNAVAILABLE
			game.hud._profile_tabs.current_tab = 0
			for b: Button in game.hud._panel_box.find_children("*", "Button", true, false):
				if b.text == "Amizade":
					b.pressed.emit()
					break
			for frame in 4:
				await RenderingServer.frame_post_draw
			if result == OK:
				result = get_viewport().get_texture().get_image().save_png(out.get_basename() + "-vinculos.png")
			print("Captura das relações ", result)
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
	var old := {}
	for key: String in ["pos", "yaw", "status", "pose", "moving", "talking", "slot", "ocupado_chefe", "fala"]:
		old[key] = actor.get(key)
	var original_boss := sim.boss.duplicate()
	var point := Vector3(4.4, 0, 4.35) if sim.company.id == "agencia" else sim.layout.room_center("O")
	actor.pos = point + Vector3.RIGHT * 1.2
	actor.status = "presente"
	actor.slot = {}
	actor.pose = "em_pe"
	actor.moving = false
	actor.talking = false
	actor.ocupado_chefe = false
	sim.boss.merge({"pos": point, "pose": "em_pe", "moving": false, "sentado": false, "task": {}}, true)
	var pair := [game.boss_w, game.workers[actor.id]]
	for w: Worker in pair:
		w._display_ready = false
	sim.ai.dialogue.set_topic(actor, "")
	game._open_chat(actor.id)
	if game._chat_overlay == null:
		return ERR_UNAVAILABLE
	for phrase: String in ["O que você achou da reunião?", "Por quê?"]:
		game._chat_overlay._send(phrase)
		if actor.mente.conversa.ultimo_ato != "enredo":
			return ERR_INVALID_DATA
	for frame in 70:
		game._process(0.05)
		game.rig._process(0.05)
	for i in 5:
		await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(base + "-conversa.png")
	game._chat_overlay._finish()
	for key: String in old:
		actor.set(key, old[key])
	sim.boss.merge(original_boss, true)
	for w: Worker in pair:
		w._display_ready = false
	return err
