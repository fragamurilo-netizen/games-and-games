extends Node
## Fotos da frente "nova geração": o mesmo canto do escritório de manhã, à tarde, no fim da tarde e
## à noite; nos níveis gráficos baixo e ultra; e as câmeras de cinema e de observação.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=nova_geracao_shot --empresa=agencia --out=/tmp/wd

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
	for i in 160:
		g.sim.tick(0.5)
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
	g.hud.set_speed(0)
	for c: Node in g.hud.get_children():
		if c is CanvasItem:
			(c as CanvasItem).visible = false
	var l: OfficeLayout = g.sim.layout
	var pick: Employee = null
	for e: Employee in g.sim.staff:
		if e.present() and e.doing("trabalhar") and e.phase == "fazendo":
			pick = e
			break
	# luz do dia: manhã, tarde, fim de tarde, noite
	var view := [Vector3(l.W * 0.42, 0.6, l.D * 0.5), -28.0, -24.0, 13.0]
	var only_cams := "--so_cameras=1" in OS.get_cmdline_user_args()
	for h: float in ([] if only_cams else [8.0, 15.5, 18.6, 21.0]):
		g.sim.hour = h
		g.builder.set_daylight(h)
		g.builder.set_lights_on(h > 7.0 and h < 21.5)
		_view(g, view)
		await _frames(30)
		_save("hora_%02d%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)])
	g.sim.hour = 15.5
	g.builder.set_daylight(15.5)
	g.builder.set_lights_on(true)
	# níveis de gráfico
	for q: String in ([] if only_cams else ["baixa", "ultra"]):
		GraphicsQuality.apply(get_viewport(), g.builder, GraphicsQuality.levels()[q])
		_view(g, view)
		await _frames(30)
		_save("grafico_" + q)
	GraphicsQuality.apply(get_viewport(), g.builder)
	# câmeras novas
	if pick == null:
		for e: Employee in g.sim.staff:
			if e.present() and g.workers.has(e.id):
				pick = e
				break
	# evento ou conversa aberta pela IA trava o mundo (e a troca de câmera), como no jogo
	if not g.sim.pending_event.is_empty():
		g.sim.choose(0)
	if g._chat_overlay != null:
		g._close_chat()
	await _frames(2)
	g.set_process(false)
	g.rig.set_world_input_blocked(false)
	if pick != null and g.workers.has(pick.id):
		g._select(pick.id)
		print("observar: ", g.rig.set_mode(CameraRig.Mode.OBSERVAR))
		await _frames(50)
		_save("camera_observar")
		g.rig.subject = g.workers[pick.id]
		print("cinema: ", g.rig.set_mode(CameraRig.Mode.CINEMA))
		await _frames(60)
		_save("camera_cinema")
		g.rig.set_mode(CameraRig.Mode.GERENCIAL)
	get_tree().quit()


func _view(g: Node, v: Array) -> void:
	g.rig.target = v[0]
	g.rig.yaw = deg_to_rad(v[1])
	g.rig.pitch = deg_to_rad(v[2])
	g.rig.distance = v[3]
	g.rig.snap()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, name, empresa])
	print("foto ", name)
