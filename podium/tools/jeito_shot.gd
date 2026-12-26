extends Node
## O mesmo quadro de corrida, caminhada ou espera em atletas de traços e portes diferentes; a última linha está exausta.
## --c=corrida,andar,parado  --t=1.0  --out=/tmp/jeito.jpg
func _ready() -> void:
	var g := {"c": "corrida,parado", "t": "1.0", "out": "/tmp/jeito.jpg"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var tr: Array = Manner.TRAIT.keys()
	var cs: PackedStringArray = str(g["c"]).split(",")
	var rows := cs.size() * 2
	for i in tr.size():
		var spec := {"sexo": "m" if i % 2 == 0 else "f", "altura": 1.80, "musculo": 0.55 + 0.06 * i, "gordura": 0.2 + 0.05 * (i % 4), "cabelo": "curto2"}
		var built := AthleteBody.build(spec)
		for r in rows:
			var a := Athlete.create(spec, {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}, built)
			w.add_child(a)
			a.set_process(false)
			a.info = {"traco": tr[i], "semente": 40 + i}
			a.position = Vector3((i - 3.5) * 1.5, -r * 2.15, 0)
			a.rotation.y = 1.1
			a.foot_lock = false
			a.play(cs[r / 2], {"from": 0.0, "blend": 0.0})
			a.manner._br = 0.0
			for k in int(float(g["t"]) * 60.0):
				a.cansaco = 1.0 if r % 2 == 1 else 0.0
				a.advance(1.0 / 60.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * 2.15 + 0.1
	cam.position = Vector3(0, 1.0 - (rows - 1) * 1.075, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.9)
	get_tree().quit()
