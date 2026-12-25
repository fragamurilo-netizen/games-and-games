extends Node
## Tiras de quadros de movimentos: --clips=a,b,c --n=8 --out=/tmp/c.jpg
func _ready() -> void:
	var args := {"clips": "corrida", "n": "8", "out": "/tmp/clip.jpg", "yaw": "70", "mirror": "0"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var clips: PackedStringArray = str(args["clips"]).split(",")
	var n := int(args["n"])
	var spec := {"sexo": "m", "altura": 1.82, "musculo": 0.8, "gordura": 0.3, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var total := 0
	for r in clips.size():
		for k in n:
			var a := Athlete.create(spec, kit, built)
			a.set_process(false)
			w.add_child(a)
			a.play(clips[r], {"blend": 0.0, "from": Clips.length(clips[r]) * k / float(maxi(n - 1, 1)), "mirror": args["mirror"] == "1"})
			a.advance(0.0)
			a.position = Vector3((k - (n - 1) * 0.5) * 1.5, 0, -r * 2.6)
			a.position = Vector3((k - (n - 1) * 0.5) * 1.45, -r * 2.3, 0)
			a.rotation_degrees.y = float(args["yaw"])
			total += 1
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var hh := clips.size() * 2.3
	cam.size = maxf(hh + 0.2, n * 1.45 * 9.0 / 16.0)
	cam.position = Vector3(0, 1.1 - (clips.size() - 1) * 1.15, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.88)
	get_tree().quit()
