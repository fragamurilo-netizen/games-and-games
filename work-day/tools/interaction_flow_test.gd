extends Node
## Exercita o fluxo do jogo, inclusive clique, braço articulado e cancelamento.
var failed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	var game: Node = load("res://scripts/game.gd").new()
	add_child(game)
	game._start("agencia")
	game.set_process(false)
	game.hud.set_speed(3)
	game.hud.toggle_pause()
	game.hud.toggle_pause()
	check(game.speed == 8.0, "Pausa e retomada conservam velocidade")
	game.hud.set_speed(1)
	var sim: OfficeSim = game.sim
	var rig: CameraRig = game.rig
	var objects: OfficeObjects = game.builder.objects
	var worker: Worker = game.boss_w
	while not worker.ready_body():
		worker.tick(0.0, 0.0)
		await get_tree().process_frame
	sim.reserved.clear()
	for e in sim.staff:
		e.slot = {}
	var exercised := 0
	for item in objects.targets:
		if item.recipe not in ["geladeira", "arquivo", "quadro_branco", "sinuca", "balcao_rh", "tv_parede", "estante"]:
			continue
		var xf: Transform3D = item.xf
		var name_: String = item.recipe
		if name_ == "geladeira":
			rig.cam.global_position = xf * Vector3(0, 1.4, 2.4)
			rig.cam.look_at(xf * Vector3(0, 1, 0))
			var center := rig.cam.unproject_position(xf * Vector3(0, 1, 0))
			check(objects.pick(rig, center) == item.index, "Identificar a geladeira na tela")
			game._on_click(center)
		else:
			game._use_object(item.index)
		check(sim.boss.task.get("object_index") == item.index, name_ + " iniciou")
		if not sim.boss.task.has("slot"):
			continue
		var slot: Dictionary = sim.boss.task.slot
		for j in 150:
			sim._boss_update(0.25)
			if not sim.boss.moving:
				break
		worker._display_ready = false
		for j in 87:
			objects.advance(sim, 1.0/60.0)
			worker.tick(1.0/60.0, 1.0/60.0)
			if j == 40 and name_ == "geladeira":
				check(worker.anim.hand_contacts.size() == 2, "Duas mãos nos puxadores")
				for side: int in worker.anim.hand_contacts:
					var bone := HumanBuilder.MAO_D if side == -1 else HumanBuilder.MAO_E
					var wrist := worker.anim.sk.get_bone_global_pose(bone)
					var palm := wrist * Vector3(0, -worker.anim.H * 0.052, 0)
					var gap := palm.distance_to(worker.anim.hand_contacts[side])
					check(gap < 0.12, "Contato da mão a %.3f m da porta" % gap)
		check(worker.anim.pose == item.spec.pose, name_ + " pose " + worker.anim.pose)
		for rot: Quaternion in worker.anim._cur_rot:
			check(rot.is_finite() and rot.is_normalized(), name_ + " rotação do esqueleto")
		if name_ == "balcao_rh":
			game._process(0)
			check(game.structure_panel.is_open(), "RH abre gestão")
		var esc := InputEventKey.new()
		esc.pressed = true
		esc.keycode = KEY_ESCAPE
		game._unhandled_input(esc)
		check(sim.boss.task.is_empty() and not sim.reserved.has(slot.i), name_ + " Esc libera a vaga")
		objects.advance(sim, 3.0)
		exercised += 1
	check(exercised >= 6, "Amostra de interação")
	game.free()
	print("Fluxos de interação ", exercised, " | falhas ", failed)
	get_tree().quit(1 if failed else 0)
