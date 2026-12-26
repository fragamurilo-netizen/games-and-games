extends Node
## Posturas de espera do Mover lado a lado, de frente: --out=/tmp/stance.jpg [--t=1.0] segundos de vida antes da foto
func _ready() -> void:
	var args := {"out": "/tmp/stance.jpg", "t": "1.0", "yaw": "0"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var spec := {"sexo": "m", "altura": 1.82, "musculo": 0.8, "gordura": 0.3, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var names: Array = Mover.STANCE.keys()
	var M: Array = []
	for i in names.size():
		var a := Athlete.create(spec, kit, built)
		a.set_process(false)
		w.add_child(a)
		var m := Mover.new(a, Vector3((i - (names.size() - 1) * 0.5) * 1.3, 0, 0), deg_to_rad(float(args["yaw"])))
		m.stance = names[i]
		m.face = m.p + Vector3(sin(m.yaw), 0, cos(m.yaw)) * 5.0
		M.append(m)
	for f in int(float(args["t"]) * 60):
		for m: Mover in M:
			m.step(1.0 / 60.0)
			m.a.advance(1.0 / 60.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.0, 7.5)
	cam.fov = 40
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.88)
	get_tree().quit()
