extends Node
## Tira de quadros da locomoção com o atleta andando de verdade pelo chão (a trava do pé precisa do deslocamento):
## --v=1.4,4,8 --n=8 --out=/tmp/loco.jpg [--sem] (sem a trava do pé) [--para] (corre e para no fim)
## [--clip=guarda] (toca esse movimento enquanto o corpo é levado na velocidade v)
func _ready() -> void:
	var args := {"v": "1.4,4,8", "n": "8", "out": "/tmp/loco.jpg"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			args[a.trim_prefix("--")] = "1"
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var vs: PackedStringArray = str(args["v"]).split(",")
	var n := int(args["n"])
	var spec := {"sexo": "m", "altura": 1.82, "musculo": 0.8, "gordura": 0.3, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var gap := 1.6
	var all: Array = []
	for r in vs.size():
		var v := float(vs[r])
		var chao := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(n * gap + 2.0, 0.02, 0.6)
		chao.mesh = bm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.25, 0.25, 0.28)
		chao.material_override = mt
		chao.position = Vector3(0, -r * 2.3 - 0.011, 0)
		w.add_child(chao)
		for k in n:
			var a := Athlete.create(spec, kit, built)
			a.set_process(false)
			a.foot_lock = not args.has("sem")
			w.add_child(a)
			a.rotation_degrees.y = 90
			if args.has("clip"):
				a.play(str(args["clip"]), {"loop": true, "blend": 0.0})
			else:
				a.run_at(v)
			# cada um começa numa fase do ciclo
			a.advance(Clips.length(a.clip) / maxf(a.speed, 0.01) * k / float(n))
			all.append({"a": a, "v": v, "x0": (k - (n - 1) * 0.5) * gap, "y": -r * 2.3})
	var T := 2.0
	var steps := int(T * 60)
	for i in steps:
		var t := (i + 1) / 60.0
		for e: Dictionary in all:
			var a: Athlete = e["a"]
			var v := float(e["v"])
			if args.has("para") and t > T - 0.9:
				v = maxf(0.0, v - (t - (T - 0.9)) * 9.0)
			e["d"] = float(e.get("d", 0.0)) + v / 60.0
			if not args.has("clip"):
				a.run_at(v)
			a.position = Vector3(float(e["x0"]) + float(e["d"]) - T * float(e["v"]) * 0.5, float(e["y"]), 0)
			a.advance(1.0 / 60.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(vs.size() * 2.3 + 0.2, n * gap * 9.0 / 16.0)
	var cx := 0.0
	for e: Dictionary in all:
		cx += (e["a"] as Athlete).position.x / all.size()
	cam.position = Vector3(cx, 1.1 - (vs.size() - 1) * 1.15, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.88)
	get_tree().quit()
