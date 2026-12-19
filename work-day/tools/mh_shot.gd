extends Node
## Fotos dos corpos MakeHuman: uma fila de gente do elenco de corpo inteiro e os rostos de perto.
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=mh_shot --empresa=agencia --out=/tmp/x
## --n=6 quantos, --pose=em_pe (ou digitar, andar, sentado...), --procedural=1 compara com o corpo antigo.

func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp", "n": "6", "pose": "em_pe", "procedural": "0", "ids": "", "rot": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DB.use_company(args["empresa"])
	HumanBuilder.warm_up()
	print("makehuman: ", MhBody.available())
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var cast := NpcStore.cast(DB.company, lay)
	var pick: Array = []
	if args["ids"] != "":
		for d: Dictionary in cast:
			if str(d["id"]) in str(args["ids"]).split(","):
				pick.append(d)
	else:
		var step := maxi(1, cast.size() / int(args["n"]))
		for i in range(0, cast.size(), step):
			if pick.size() < int(args["n"]):
				pick.append(cast[i])
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.32, 0.35)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.76, 0.8)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment.ssao_enabled = true
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 28, 0)
	key.light_energy = 1.6
	key.shadow_enabled = true
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -60, 0)
	fill.light_energy = 0.5
	world.add_child(fill)
	var t0 := Time.get_ticks_msec()
	var jobs: Array = []
	for d: Dictionary in pick:
		var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
		p["idade"] = d["idade"]
		p["sexo"] = d["sexo"]
		p["nome"] = d["nome"]
		if args["procedural"] == "1":
			p["corpo_procedural"] = true
		jobs.append(HumanBuilder.start(p))
		print(d["id"], " ", d["nome"], " ", d["idade"], " ", d["sexo"], " ", p.get("cabelo", ""), " ", p.get("blusa", ""), " ", p.get("calca", ""))
	var anims: Array = []
	var gap := 0.72
	for i in jobs.size():
		var jb: HumanBuilder.BuildJob = jobs[i]
		while not jb.done():
			await get_tree().process_frame
		var b := HumanBuilder.assemble(jb.take())
		b.position = Vector3((i - (jobs.size() - 1) * 0.5) * gap, 0, 0)
		b.rotation_degrees.y = float(args["rot"])
		world.add_child(b)
		var an := HumanAnimator.new()
		an.setup(b.get_node("esqueleto"), b.get_meta("j"), i * 13)
		an.snap_pose(args["pose"])
		an.speed = 1.2 if args["pose"] == "andar" else 0.0
		anims.append(an)
	print("corpos em ", Time.get_ticks_msec() - t0, " ms")
	for k in 12:
		for an: HumanAnimator in anims:
			an.update(0.05)
		await get_tree().process_frame
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var w := jobs.size() * gap
	cam.position = Vector3(0, 1.0, maxf(2.4, w * 1.25))
	cam.look_at(Vector3(0, 0.9, 0))
	cam.fov = 38
	for k in 6:
		await get_tree().process_frame
	var tag := "procedural" if args["procedural"] == "1" else "mh"
	get_viewport().get_texture().get_image().save_png("%s/%s_corpo_%s.png" % [args["out"], tag, args["pose"]])
	cam.position = Vector3(0, 1.6, maxf(0.9, w * 1.05))
	cam.look_at(Vector3(0, 1.55, 0))
	cam.fov = 30
	for k in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s_rostos_%s.png" % [args["out"], tag, args["pose"]])
	print("ok")
	get_tree().quit()
