extends Node
## Foto dos músculos: frente e costas, homem e mulher, com luz de lado. Sai uma foto do corpo inteiro e quatro de perto.
## bash tools/run.sh --foto musculo_shot --out=/caminho/base [--sem] [--musculo=0.9] [--gordura=0.15] [--ev=100m] [--clipe=nome] [--emo=bracos]
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.18, 0.21)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.environment.ambient_light_energy = 0.42
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, 48, 0)
	key.light_energy = 2.3
	key.light_color = Color(1, 0.95, 0.87)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 12.0
	w.add_child(key)
	var out := "/tmp/musculo"
	var mus := -1.0
	var gor := -1.0
	var ev := "100m"
	var mov := ""
	var sem := false
	var emo := ""
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--out="):
			out = q.substr(6)
		if q.begins_with("--musculo="):
			mus = float(q.substr(10))
		if q.begins_with("--gordura="):
			gor = float(q.substr(10))
		if q.begins_with("--ev="):
			ev = q.substr(5)
		if q.begins_with("--clipe="):
			mov = q.substr(8)
		if q.begins_with("--emo="):
			emo = q.substr(6)
		if q == "--sem":
			sem = true
	var ath: Array[Athlete] = []
	var x := -1.35
	for i in 4:
		var e := Roster.event(ev).duplicate()
		e["sexo"] = "m" if i < 2 else "f"
		var p: Dictionary = Roster.make(e, "BRA" if i < 2 else "FRA", 5 if i < 2 else 9)[0]
		if mus >= 0.0:
			p["musculo"] = mus
		if gor >= 0.0:
			p["gordura"] = gor
		var a := Cast.make(p, "sunga" if i < 2 else "atletismo")
		w.add_child(a)
		a.position.x = x
		a.rotation_degrees.y = 18.0 if i % 2 == 0 else 198.0
		if mov != "":
			a.play(mov, {"blend": 0.0})
		if i % 2 == 0:
			print("%s musculo %.2f gordura %.2f definicao %.2f" % [e["sexo"], float(a.spec.get("musculo", -1)), float(a.spec.get("gordura", -1)), MhBase.definition(float(a.spec.get("musculo", 0.7)), float(a.spec.get("gordura", 0.3)), i >= 2)])
		if emo != "":
			a.emote(emo)
		if sem:
			for m in a.find_children("*", "MeshInstance3D", true, false):
				for k in (m as MeshInstance3D).get_surface_override_material_count():
					var mt := (m as MeshInstance3D).get_active_material(k) as ShaderMaterial
					if mt != null:
						mt.set_shader_parameter("definicao", 0.0)
						mt.set_shader_parameter("veias", 0.0)
		ath.append(a)
		x += 0.9
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 24
	var fotos := [[Vector3(0, 0.95, 4.9), Vector3(0, 0.92, 0)], [Vector3(-0.9, 1.35, 2.5), Vector3(-0.9, 1.22, 0)], [Vector3(-0.9, 0.55, 2.5), Vector3(-0.9, 0.52, 0)]]
	for f in fotos.size():
		cam.position = fotos[f][0]
		cam.look_at(fotos[f][1])
		for i in ((24 if emo == "" else 40) if f == 0 else 4):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [out, f], 0.92)
	OS.kill(OS.get_process_id())
