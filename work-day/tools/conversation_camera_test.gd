extends Node
## Assiste à conversa livre com os controles de produção e os dois esqueletos.
var failed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func _ready() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			path = a.substr(6)
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	game._start("agencia")
	var sim: OfficeSim = game.sim
	var rig: CameraRig = game.rig
	rig.set_process(false)
	var actor: Employee = sim.by_id.renata
	var peer: Worker = game.workers[actor.id]
	var boss: Worker = game.boss_w
	sim.hour = 10.0
	sim.boss.pos = Vector3(4.4, 0, 4.35)
	sim.boss.pose = "em_pe"
	sim.boss.moving = false
	sim.boss.sentado = false
	sim.boss.yaw = PI / 2
	actor.slot = {}
	actor.talking = false
	actor.status = "presente"
	actor.pos = Vector3(5.6, 0, 4.35)
	actor.pose = "em_pe"
	actor.yaw = -PI / 2
	actor.moving = false
	game.hud.set_speed(0)
	var until := Time.get_ticks_msec() + 130000
	while not (boss.ready_body() and peer.ready_body()):
		if Time.get_ticks_msec() > until:
			push_error("Tempo esgotado para montar a equipe")
			get_tree().quit(1)
			return
		boss.tick(0.0, 0.0)
		peer.tick(0.0, 0.0)
		await get_tree().create_timer(0.01).timeout
	var previous := rig.cam.global_transform
	var initial := sim.abs_min
	var arc: RefCounted = game.story.arc
	check(arc.choose(0, 0, arc.scene_cast(0)), "escolha")
	game._open_chat(actor.id)
	var overlay: OfficeChatOverlay = game._chat_overlay
	if not overlay:
		push_error("Conversa indisponível")
		get_tree().quit(1)
		return
	overlay._send("O que você achou da reunião?")
	overlay._send("Por quê?")
	for frame in 109:
		game._process(1.0 / 30.0)
		rig._process(1.0 / 30.0)
		if frame == 14:
			check(boss.chat_performance.speaking and not peer.chat_performance.speaking, "o chefe começa")
	check(rig.conversation.active and not CameraRig.cutaway_enabled and not game.hud.visible, "conversa em foco")
	check(peer.chat_performance.speaking and not boss.chat_performance.speaking, "a funcionária responde")
	check(sim.abs_min == initial, "relógio em pausa")
	for w: Worker in [boss, peer]:
		var head := w.global_position + Vector3.UP * w.head_h
		var pixel := rig.cam.unproject_position(head)
		var size := get_viewport().get_visible_rect().size
		check(rig._wall_clear(head, rig.cam.global_position), "linha de visão livre")
		check(pixel.x > 0.04 * size.x and pixel.x < size.x * (0.96 - overlay.cover_fraction()) and pixel.y > 0.04 * size.y, "rosto visível no espaço ao lado do chat")
	if path != "":
		for frame in 5:
			await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(path) == OK, "captura")
	overlay._finish()
	game._process(0.0)
	rig._process(0.0)
	check(not rig.conversation.active and CameraRig.cutaway_enabled and game.hud.visible, "restaura HUD e recorte")
	check(rig.cam.global_transform.is_equal_approx(previous), "restaura vista")
	check(boss.chat_performance.is_empty() and peer.chat_performance.is_empty(), "fim dos gestos")
	actor.talking = false
	actor.ocupado_chefe = false
	sim.boss.task = {}
	check(sim.boss_act(actor.id, "bond_talk").is_empty(), "abertura da interação na sala")
	game._process(0.0)
	rig._process(0.0)
	check(rig.conversation.active and rig.conversation._caption.visible, "interação enquadrada e legendada")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	rig._input(key)
	game._process(0.0)
	rig._process(0.0)
	check(not rig.conversation.active and rig.cam.global_transform.is_equal_approx(previous), "Esc libera a câmera até o fim da fala")
	check(sim.encounter("boss").other == actor.id, "sair da vista não interrompe o encontro")
	key.keycode = KEY_C
	rig._input(key)
	game._process(0.0)
	rig._process(0.0)
	check(rig.conversation.active and rig.mode == CameraRig.Mode.CINEMA, "C reenquadra o par")
	rig._buttons[CameraRig.Mode.CINEMA].pressed.emit()
	check(not rig.conversation.active and rig.is_management(), "o botão da câmera também libera o foco")
	rig._input(key)
	game._process(0.0)
	rig._process(0.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	rig._unhandled_input(click)
	check(not rig.conversation.active and not rig._world_pressed and rig.is_management(), "sair pelo clique não manda o chefe andar")
	game.queue_free()
	await get_tree().process_frame
	print("Câmera da conversa | falhas ", failed)
	get_tree().quit(0 if failed == 0 else 1)
