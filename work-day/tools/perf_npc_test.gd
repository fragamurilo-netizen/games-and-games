extends Node
## Custo de CPU da animação dos NPCs por quadro, em cada nível de gráfico, com a câmera gerencial
## sobre o andar inteiro (pior caso: todo mundo na tela). Mede só os Worker.tick (corpo, rosto,
## expressão), que é o que cresce com o elenco.
## godot --headless --path . -- --tool=perf_npc_test --empresa=atendimento

func _ready() -> void:
	var cid := "atendimento"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			cid = a.substr(10)
	var g: Node = (load("res://scripts/game.gd") as Script).new()
	g.set_process(false)
	add_child(g)
	await get_tree().process_frame
	g._start(cid)
	g.hud.set_speed(0)
	g.rig.set_process(false)
	for k in 120:
		g.sim.tick(0.5)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:
		var ready := true
		for w: Worker in g.workers.values():
			if not w.ready_body():
				ready = false
		if ready:
			break
		await get_tree().process_frame
	var present := 0
	for w: Worker in g.workers.values():
		if w.emp.present():
			present += 1
	var l: OfficeLayout = g.sim.layout
	g.rig.target = Vector3(l.W * 0.5, 0, l.D * 0.5)
	g.rig.distance = 30.0
	g.rig.snap()
	Worker.view_cam = g.rig.cam
	var budget_ok := true
	for q: String in GraphicsQuality.ORDER:
		var lv: Dictionary = GraphicsQuality.levels()[q]
		Worker.face_m = float(lv["npc_rosto_m"])
		Worker.lod_m = lv["npc_lod_m"]
		var total := 0
		var frames := 240
		for f in frames:
			if f % 22 == 0:
				g.sim.tick(0.25)
			var s := Time.get_ticks_usec()
			for w: Worker in g.workers.values():
				w.tick(1.0 / 60.0, 1.0 / 60.0)
			total += Time.get_ticks_usec() - s
		var ms := total / 1000.0 / frames
		var per := ms / maxf(present, 1)
		print("PERF %s: %d NPCs no escritório, %.2f ms por quadro (%.3f ms por NPC)" % [q, present, ms, per])
		if q == "media" and ms > 8.0:
			budget_ok = false
	# perto da câmera (pior caso de rosto ligado): a mesma conta com a câmera em cima das mesas
	print("PERF resultado: ", "dentro do orçamento (média < 8 ms por quadro só de animação)" if budget_ok else "ACIMA do orçamento")
	get_tree().quit(0 if budget_ok else 1)
