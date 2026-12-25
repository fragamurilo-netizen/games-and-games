extends Node
## Tira da queda com física e da levantada: --r=tras,frente,lado,soco  --n=10 --dt=0.2 --out=/tmp/queda.jpg
func _ready() -> void:
	var g := {"r": "tras,frente,lado,soco", "n": "11", "dt": "0.16", "out": "/tmp/queda.jpg"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var spec := {"sexo": "m", "altura": 1.82, "musculo": 0.8, "gordura": 0.3, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var rows: PackedStringArray = str(g["r"]).split(",")
	var n := int(g["n"])
	var gap := 1.9
	for r in rows.size():
		var y := -r * 2.2
		var bm := BoxMesh.new()
		bm.size = Vector3(n * gap + 2.0, 0.02, 2.4)
		var chao := MeshInstance3D.new()
		chao.mesh = bm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.25, 0.25, 0.28)
		chao.material_override = mt
		chao.position = Vector3(0, y - 0.011, 0)
		w.add_child(chao)
		for k in n:
			seed(5)
			var hold := Node3D.new()
			w.add_child(hold)
			var a := Athlete.create(spec, kit, built)
			a.set_process(false)
			hold.add_child(a)
			a.set_process(false)
			a.play("guarda" if rows[r] == "soco" else "corrida_leve", {"blend": 0.0})
			for i in 30:
				a.advance(1.0 / 60.0)
			var push: Vector3 = {"tras": Vector3(0, 0, -2.6), "frente": Vector3(0, 0, 2.6), "lado": Vector3(2.4, 0, 0.3), "soco": Vector3(0.4, 0, -2.0)}[rows[r]]
			var T := 0.05 + k * float(g["dt"])
			if rows[r] == "soco":
				a.shove(push, 1.2, 1.0, 0.6)
			else:
				a.tumble(push)
			for i in int(T * 60.0):
				if rows[r] != "soco" and i == 90:
					a.rise(1.3)
				a.advance(1.0 / 60.0)
			hold.rotation.y = PI / 2.0
			hold.position = Vector3((k - (n - 1) * 0.5) * gap, y, 0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows.size() * 2.2 + 0.3, n * gap * 9.0 / 16.0)
	cam.position = Vector3(0, 1.1 - (rows.size() - 1) * 1.1 + 3.0, 12)
	cam.look_at(Vector3(0, 1.0 - (rows.size() - 1) * 1.1, 0))
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.9)
	OS.kill(OS.get_process_id())
