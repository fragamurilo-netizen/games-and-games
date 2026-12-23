extends Node
## Foto dos corpos dos atletas com uniformes diferentes.
func _ready() -> void:
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.6, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.78, 0.9)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 28, 0)
	key.light_energy = 1.9
	key.light_color = Color(1, 0.95, 0.87)
	key.shadow_enabled = true
	w.add_child(key)
	var ath: Array = []
	var ks := "futebol,raquete:f,basquete,judogi,boxe:f,volei"
	var mov := ""
	var suf := ""
	var yaw := 25.0
	var foco := Vector3(-0.4, 1.45, 2.6)
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--kits="):
			ks = q.substr(7)
		if q.begins_with("--nome="):
			suf = "_" + q.substr(7)
		if q.begins_with("--extras"):
			Extras.all = true
		if q.begins_with("--tat"):
			Extras.only_tat = true
		if q.begins_with("--foco="):
			var v := q.substr(7).split_floats(",")
			foco = Vector3(v[0], v[1], v[2])
		if q.begins_with("--giro="):
			yaw = float(q.substr(7))
		if q.begins_with("--costas"):
			yaw = 205.0
		if q.begins_with("--clipe="):
			mov = q.substr(8)
			suf = "_" + mov
	var x := -2.0
	for kn in ks.split(","):
		var ev := Roster.event("100m").duplicate()
		ev["sexo"] = "f" if kn.ends_with(":f") else "m"
		var p: Dictionary = Roster.make(ev, ["BRA", "FRA", "USA", "JPN", "CUB", "ITA"][ath.size() % 6], ath.size() + 3)[0]
		var a := Cast.make(p, kn.get_slice(":", 0))
		w.add_child(a)
		a.position.x = x
		a.rotation_degrees.y = yaw
		if mov != "":
			a.play(mov, {"blend": 0.0})
		ath.append(a)
		x += 0.8
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.0, 5.2)
	cam.fov = 25
	cam.look_at(Vector3(0, 0.95, 0))
	for i in 40:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/body" + suf + ".jpg", 0.9)
	cam.position = Vector3(foco.x, foco.y + 0.15, foco.z)
	cam.look_at(Vector3(foco.x, foco.y, 0))
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/body2" + suf + ".jpg", 0.9)
	OS.kill(OS.get_process_id())
