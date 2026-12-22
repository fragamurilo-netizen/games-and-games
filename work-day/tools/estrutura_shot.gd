extends Node
## Fotos da estrutura: sala do chefe com persiana aberta e fechada, painel do RH com entrevista e
## a tela da casa.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=estrutura_shot --empresa=agencia --out=/tmp/wd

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
	g.sim._next_check = INF
	for i in 120:
		g.sim.tick(0.5)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		var ready: bool = g.boss_w.ready_body()
		for w: Worker in g.workers.values():
			ready = ready and w.ready_body()
		if ready:
			break
		await get_tree().process_frame
	g.hud.set_speed(0)
	var b: StructureBridge = g.structure
	var room := b.boss_room
	var c: Vector3 = g.sim.layout.room_center(room)
	g.rig.target = c + Vector3(0, 0.6, 1.0)
	g.rig.yaw = deg_to_rad(20.0)
	g.rig.pitch = deg_to_rad(-38.0)
	g.rig.distance = 11.0
	g.rig.snap()
	await _frames(40)
	_shot("sala_aberta")
	for k: String in ["persiana", "porta", "janela"]:
		var o := b.objects.find_kind(k, room)
		b.boss_use(o["id"], "fechar")
	await _frames(90)
	_shot("sala_fechada")
	# painel: minha sala
	g.structure_panel._panel.visible = true
	g.structure_panel._tabs.current_tab = 0
	g.structure_panel.refresh()
	await _frames(20)
	_shot("painel_sala")
	# RH com uma entrevista
	var hr := b.hr
	if hr.free_desks().is_empty():
		hr.dismiss(g.sim.active_staff()[-1].id)
	var v := hr.open_vacancy(str(hr.cargos()[0]["id"]))
	for cand: Dictionary in hr.candidates.values():
		cand["chega_dia"] = g.sim.day
	hr.arrivals()
	var first: Dictionary = hr.waiting()[0]
	hr.interview(first["id"], ["experiencia", "pretensao", "futuro"], "cordial")
	g.structure_panel._tabs.current_tab = 1
	g.structure_panel._interview = str(first["id"])
	g.structure_panel.refresh()
	await _frames(20)
	_shot("painel_entrevista")
	g.structure_panel._interview = ""
	g.structure_panel.refresh()
	await _frames(10)
	_shot("painel_rh")
	g.structure_panel._panel.visible = false
	# casa
	g._go_home()
	g.home.talk("conjuge", "dia")
	await _frames(20)
	_shot("casa")
	print("estrutura_shot pronto: ", v.get("id", ""))
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/estrutura_%s_%s.png" % [out, empresa, name])
	print("foto ", name)
