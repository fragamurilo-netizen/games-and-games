extends Node
## Retratos de NPCs para conferir corpo, roupa e acessórios.
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=npc_shot --empresa=advocacia --out=/tmp/x
## --ids=a,b,c escolhe quem; sem isso pega gente com acessórios variados.

func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp", "ids": "", "perto": "1"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DB.use_company(args["empresa"])
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var cast := NpcStore.cast(DB.company, lay)
	var pick: Array = []
	if args["ids"] != "":
		for d: Dictionary in cast:
			if str(d["id"]) in str(args["ids"]).split(","):
				pick.append(d)
	else:
		var seen := {}
		for d: Dictionary in cast:
			for a: String in (d.get("aparencia", {}) as Dictionary).get("acessorios", []):
				if not seen.has(a) and pick.size() < 5 and not d in pick:
					seen[a] = true
					pick.append(d)
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.37)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.78)
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var jobs: Array = []
	for d: Dictionary in pick:
		var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
		p["idade"] = d["idade"]
		p["sexo"] = d["sexo"]
		p["nome"] = d["nome"]
		jobs.append(HumanBuilder.start(p))
		print(d["nome"], " ", p.get("acessorios", []))
	var bodies: Array = []
	for i in jobs.size():
		var jb: HumanBuilder.BuildJob = jobs[i]
		while not jb.done():
			await get_tree().process_frame
		var b := HumanBuilder.assemble(jb.take())
		b.position = Vector3((i - (jobs.size() - 1) * 0.5) * 0.75, 0, 0)
		world.add_child(b)
		var an := HumanAnimator.new()
		an.setup(b.get_node("esqueleto"), b.get_meta("j"), i)
		an.set_pose("em_pe", 0.0)
		bodies.append(an)
	for k in 20:
		for an: HumanAnimator in bodies:
			an.update(0.05)
		await get_tree().process_frame
	var cam := Camera3D.new()
	world.add_child(cam)
	var w := jobs.size() * 0.75
	if args["perto"] == "1":
		cam.position = Vector3(0, 1.4, maxf(2.0, w * 1.15))
		cam.look_at(Vector3(0, 1.25, 0))
	else:
		cam.position = Vector3(0, 1.1, maxf(2.6, w * 1.5))
		cam.look_at(Vector3(0, 0.95, 0))
	cam.fov = 40 if args["perto"] != "1" else 24
	cam.current = true
	for k in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/npcs_%s.png" % [args["out"], args["empresa"]])
	print("ok")
	get_tree().quit()
