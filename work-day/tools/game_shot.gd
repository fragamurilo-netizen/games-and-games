extends Node
## Fotos do jogo rodando: o expediente com gente, uma ficha aberta e o chefe falando com alguém.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=game_shot --empresa=agencia --out=/tmp/wd

var out := "user://shots"
var empresa := "agencia"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--empresa="):
			empresa = a.substr(10)
	DirAccess.make_dir_recursive_absolute(out)
	var g: Node = (load("res://scripts/game.gd") as Script).new()
	add_child(g)
	await get_tree().process_frame
	g._start(empresa)
	# deixa a manhã andar (sem esperar a tela: avança a simulação direto)
	for i in 160:
		g.sim.tick(0.5)
		_settle(g)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		var ready := true
		for w: Worker in g.workers.values():
			if not w.ready_body():
				ready = false
				break
		if ready and g.boss_w.ready_body():
			break
		await get_tree().process_frame
	print("corpos prontos em ", Time.get_ticks_msec() - t0, " ms")
	g.hud.set_speed(1)
	var l: OfficeLayout = g.sim.layout
	# alguém trabalhando para a ficha
	var pick: Employee = null
	for e: Employee in g.sim.staff:
		if e.present() and e.doing("trabalhar") and e.phase == "fazendo" and not e.gerado:
			pick = e
			break
	if pick == null:
		for e: Employee in g.sim.staff:
			if e.present():
				pick = e
				break
	var views := [
		["geral", Vector3(l.W * 0.5, 0, l.D * 0.5), -35.0, -55.0, 33.0, ""],
		["openspace", Vector3(10.5, 0.6, 12.0), -25.0, -32.0, 11.0, ""],
		["perto", pick.pos + Vector3(0, 0.8, 0), 200.0, -22.0, 4.2, pick.id],
	]
	for v: Array in views:
		g.rig.target = v[1]
		g.rig.yaw = deg_to_rad(v[2])
		g.rig.pitch = deg_to_rad(v[3])
		g.rig.distance = v[4]
		g.rig.snap()
		if v[5] != "":
			g._select(v[5])
		for i in 40:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/jogo_%s_%s.png" % [out, empresa, v[0]])
		print("foto ", v[0])
	# o chefe vai até a pessoa e dá um elogio
	g.sim.boss_act(pick.id, "elogiar")
	var t1 := Time.get_ticks_msec()
	while not g.sim.boss["task"].has("ate") and Time.get_ticks_msec() - t1 < 60000:
		g.sim.tick(0.25)
		_settle(g)
		await get_tree().process_frame
	for i in 6:
		g.sim.tick(0.2)
		await get_tree().process_frame
	g.rig.target = (g.sim.boss["pos"] as Vector3).lerp(pick.pos, 0.5) + Vector3(0, 0.9, 0)
	g.rig.yaw = deg_to_rad(150.0)
	g.rig.pitch = deg_to_rad(-20.0)
	g.rig.distance = 4.8
	g.rig.snap()
	g.hud.set_speed(0)
	for i in 40:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/jogo_%s_chefe.png" % [out, empresa])
	print("foto chefe")
	get_tree().quit()


## evento aberto trava o relógio: nas fotos, escolhe a primeira opção e fecha a janela
func _settle(g: Node) -> void:
	if not g.sim.pending_event.is_empty():
		g.sim.choose(0)
		g.hud._modal.visible = false
