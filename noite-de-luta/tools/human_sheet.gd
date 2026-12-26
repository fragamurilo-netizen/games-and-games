extends SceneTree
## Corpos da luta 3D na pose de montagem, de frente, de lado e de costas.
## xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --resolution 1600x900 --script res://tools/human_sheet.gd -- --out=/tmp/humanos.png [--rosto] [--seed=21]
## --pele=#F0C8A8,#C8946A,#8D5524,#4A2C1A troca o tom de pele de cada um, para conferir a luz em peles diferentes.

func _initialize() -> void:
	var out := "/tmp/humanos.png"
	var face := false
	var ink := ""
	var fats := []
	var seed := 21
	var divs := ["M61", "M77", "M120", "F57"]
	var nats := ["BRA", "USA", "NGA", "JPN"]
	var skins := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--rosto":
			face = true
		elif a.begins_with("--ink="):
			ink = a.substr(6)
		elif a.begins_with("--gordura="):
			fats = Array(a.substr(10).split(","))
		elif a.begins_with("--seed="):
			seed = int(a.substr(7))
		elif a.begins_with("--div="):
			divs = Array(a.substr(6).split(","))
		elif a.begins_with("--nat="):
			nats = Array(a.substr(6).split(","))
		elif a.begins_with("--pele="):
			skins = a.substr(7).split(",")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#23262E")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	for l: Array in [[Vector3(-52, 35, 0), 1.0, Color(1, 0.96, 0.9)], [Vector3(-20, -140, 0), 0.7, Color(0.7, 0.82, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1] * 0.8
		sun.light_color = l[2]
		sun.shadow_enabled = false
		root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 20.0
	cam.position = Vector3(0, 0.0, 26.0)
	root.add_child(cam)
	# A mesma luz da arena, para conferir a pele como ela aparece na luta.
	we.environment = ArenaLight.environment(2, Color("#23262E"), Color("#617C91"))
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#23262E")
	var w := GameWorld.new()
	w.rng.seed = seed
	var angs := [-90.0, -40.0, 90.0] if not face else [-90.0, -35.0, 0.0]
	if "--lado" in OS.get_cmdline_user_args():
		angs = [-90.0, 0.0, 90.0]
	var x := -7.0
	if face:
		cam.fov = 9.0 if divs.size() > 1 else 4.2
		x = -3.3 if divs.size() > 1 else -0.55
	for i in divs.size():
		var f := FighterGenerator.make(w, String(divs[i]), 72.0, 28, false, String(nats[i % nats.size()]))
		if ink != "":
			# --ink=belly:rose,chest:wings
			var set_ := {}
			for part in ink.split(","):
				set_[part.get_slice(":", 0)] = {"m": part.get_slice(":", 1)}
			f.look.merge({"tt": 0, "ink": set_}, true)
		var r := Rig2D.from_fighter(w, f, 1.0)
		if not skins.is_empty():
			r.skin = Color(skins[i % skins.size()])
			r.face["skin"] = r.skin
		print("%s pele %s" % [divs[i], r.skin.to_html(false)])
		if not fats.is_empty():
			r.face["body_fat"] = float(fats[i % fats.size()])
		var t0 := Time.get_ticks_usec()
		var rows: Array = [[0, x]]
		for k in angs.size():
			var holder := Node3D.new()
			root.add_child(holder)
			var b := Human3D.make(r, holder)
			var head: Vector3 = b.rest_pos[Body3D.B_HEAD]
			if face:
				var col := i % 4
				holder.position = Vector3(x + float(k) * 0.55 * 1.0 + col * 1.7 * 1.0, -head.y + 0.05, 0)
			else:
				holder.position = Vector3(x + float(k) * 1.25 + i * 4.0 + (0.0 if k == 0 else 0.0), 0.2 - 0.3 * (head.y - 3.0), 0)
			holder.rotation_degrees.y = angs[k]
		print("%s montagem %.0f ms" % [divs[i], (Time.get_ticks_usec() - t0) / 3000.0])
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
