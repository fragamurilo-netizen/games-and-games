extends Node
## Fotos das poses do escritório (digitar e seus gestos, celular, descansar, chorar, comer, beber,
## comer, ouvir) com a mesma pessoa, para conferir a animação.
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=anim_shot --out=/tmp/x

const POSES := [["digitar", -1], ["digitar", 0], ["digitar", 1], ["digitar", 2], ["digitar", 3], ["sentado_celular", -1],
	["relaxar", -1], ["chorar", -1], ["beber", -1], ["comer", -1], ["conversar", -1], ["em_pe", -1]]


func _ready() -> void:
	var args := {"empresa": "agencia", "out": "/tmp", "id": ""}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	DB.use_company(args["empresa"])
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var cast := NpcStore.cast(DB.company, lay)
	var d: Dictionary = cast[3]
	for c: Dictionary in cast:
		if str(c["id"]) == args["id"]:
			d = c
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.34, 0.36, 0.39)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.82)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	world.add_child(sun)
	var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
	p["idade"] = d["idade"]
	p["sexo"] = d["sexo"]
	p["nome"] = d["nome"]
	var cols := 6
	for i in POSES.size():
		var jb := HumanBuilder.start(p)
		while not jb.done():
			await get_tree().process_frame
		var w := Worker.new()
		world.add_child(w)
		var b := HumanBuilder.assemble(jb.take())
		w.body = b
		w.add_child(b)
		var x := (i % cols - (cols - 1) * 0.5) * 1.1
		var z := -(i / cols) * 2.2
		w.position = Vector3(x, 0, z)
		var an := HumanAnimator.new()
		an.setup(b.get_node("esqueleto"), b.get_meta("j"), 7)
		w.anim = an
		var pose: String = POSES[i][0]
		var want: int = POSES[i][1]
		an.energy = 0.3
		an.stress = 0.7
		an.set_pose(pose, 0.0)
		if pose in ["digitar", "sentado_celular", "relaxar", "chorar", "comer"]:
			_box(world, Vector3(x, 0.23, z - 0.02), Vector3(0.45, 0.46, 0.45), Color(0.15, 0.15, 0.17))
		if pose == "digitar":
			_box(world, Vector3(x, 0.72, z + 0.6), Vector3(0.9, 0.04, 0.5), Color(0.55, 0.42, 0.3))
		# acha um instante em que o gesto pedido está no meio
		var t0 := 1.0
		if want >= 0:
			for k in 2000:
				an.t = k * 0.25
				var f := an._fidget(13.0, 2.8, 6)
				if int(f[0]) == want and float(f[1]) > 0.95:
					t0 = an.t
					break
		an.t = t0 - 1.0
		for k in 20:
			an.update(0.05)
		w._update_prop()
		var lbl := Label3D.new()
		lbl.text = pose + ("" if want < 0 else " %d" % want)
		lbl.pixel_size = 0.002
		lbl.position = Vector3(x, 1.95, z)
		world.add_child(lbl)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(1.2, 3.4, 5.2)
	cam.look_at(Vector3(0, 0.7, -1.1))
	cam.fov = 50
	cam.current = true
	for k in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/anim_%s.png" % [args["out"], args["empresa"]])
	print("ok")
	get_tree().quit()


func _box(world: Node3D, pos: Vector3, size: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	mi.position = pos
	world.add_child(mi)
