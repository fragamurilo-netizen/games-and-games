extends Node
## Fotos dos efeitos de censura: o mosaico cobrindo duas pessoas juntas e o corte de cena em preto.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=fx_shot --out=/tmp/x
## Também confere que o mosaico obedece a opção (some com a censura desligada).

func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DB.use_company(args["empresa"])
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var cast := NpcStore.cast(DB.company, lay)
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
	var bodies: Array = []
	for i in 2:
		var d: Dictionary = cast[i * 3]
		var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
		p["idade"] = d["idade"]
		p["sexo"] = d["sexo"]
		p["nome"] = d["nome"]
		var jb := HumanBuilder.start(p)
		while not jb.done():
			await get_tree().process_frame
		var b := HumanBuilder.assemble(jb.take())
		# um de frente para o outro, perto
		b.position = Vector3(-0.2 if i == 0 else 0.2, 0, 0)
		b.rotation_degrees.y = 90.0 if i == 0 else -90.0
		world.add_child(b)
		var an := HumanAnimator.new()
		an.setup(b.get_node("esqueleto"), b.get_meta("j"), i)
		an.set_pose("em_pe", 0.0)
		bodies.append(an)
	for k in 20:
		for an: HumanAnimator in bodies:
			an.update(0.05)
		await get_tree().process_frame
	var anchor := Node3D.new()
	world.add_child(anchor)
	var mos := CensorMosaic.cover(anchor, Vector2(1.0, 1.3), Vector3(0, 1.3, 0))
	mos.force_visible = true
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0.6, 1.5, 3.2)
	cam.look_at(Vector3(0, 1.05, 0))
	cam.fov = 38
	cam.current = true
	for k in 6:
		await get_tree().process_frame
	_save(args["out"], "mosaico_ligado")
	# com a censura desligada e sem forçar, o cartão não aparece
	var was := GameOptions.censura()
	GameOptions._load().set_value("jogo", "censura", false)
	mos.force_visible = false
	mos._refresh()
	assert(not mos._quad.visible)
	GameOptions._load().set_value("jogo", "censura", was)
	mos.force_visible = true
	mos._refresh()
	var cut := SceneCut.play(self, "Mais tarde...", 1.0)
	await cut.dark
	await get_tree().create_timer(0.5).timeout
	_save(args["out"], "corte_de_cena")
	await cut.finished
	print("ok")
	get_tree().quit()


func _save(out: String, name: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
