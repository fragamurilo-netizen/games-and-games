extends Node
## Fotos de perto das mesas: cada uma com as coisas do dono (e uma vaga, vazia).
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=desk_shot --empresa=agencia --out=/tmp/ds

func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp", "n": "4"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args["out"])
	var g: Node = (load("res://scripts/game.gd") as Script).new()
	add_child(g)
	await get_tree().process_frame
	g._start(args["empresa"])
	# esconde as pessoas: a foto é da mesa
	for w: Node3D in g.workers.values():
		w.visible = false
	g.boss_w.visible = false
	g.hud.visible = false
	var l: OfficeLayout = g.sim.layout
	var staff: Array = g.sim.staff.duplicate()
	staff.sort_custom(func(a: Employee, b: Employee) -> bool: return a.desk_items().size() > b.desk_items().size())
	var used := {}
	for e: Employee in staff:
		used[e.mesa] = true
	var picks: Array = []
	for e: Employee in staff:
		if picks.size() >= int(args["n"]):
			break
		for f: Dictionary in l.furniture:
			if str(f.get("id", "")) == e.mesa and f["forma"] in ["estacao", "baia"]:
				picks.append([e.apelido + " " + str(e.desk_items()), f])
				break
	for f: Dictionary in l.furniture:
		if f["forma"] in ["estacao", "baia"] and not used.has(str(f.get("id", ""))):
			picks.append(["vaga", f])
			break
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.make_current()
	var k := 0
	for p: Array in picks:
		var xf: Transform3D = (p[1] as Dictionary)["xf"]
		var eye := xf * Vector3(0.35, 1.45, 1.15)
		cam.look_at_from_position(eye, xf * Vector3(0, 0.8, -0.1), Vector3.UP)
		for i in 6:
			await get_tree().process_frame
		var path := "%s/mesa_%s_%d.png" % [args["out"], args["empresa"], k]
		get_viewport().get_texture().get_image().save_png(path)
		print(path, " ", p[0])
		k += 1
	get_tree().quit()
