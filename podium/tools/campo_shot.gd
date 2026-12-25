extends Node
## Tira do deslocamento em campo com o Mover de verdade: arranca, corre, vira, freia e marca de lado.
## --r=arranca|vira|freia|lado|costas  --n=10 quadros  --dt=0.12  --out=/tmp/campo.jpg
func _ready() -> void:
	var g := {"r": "arranca,vira,freia,lado", "n": "9", "dt": "0.14", "out": "/tmp/campo.jpg"}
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
	var gap := 1.75
	for r in rows.size():
		var y := -r * 2.3
		var bm := BoxMesh.new()
		bm.size = Vector3(n * gap + 2.0, 0.02, 1.4)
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
			var m := Mover.new(a, Vector3.ZERO)
			m.inert = true
			m._ph = 0.2
			m._life = 1.0
			m._who = 0.5
			_run(m, a, rows[r], 0.2 + k * float(g["dt"]))
			# cada quadro na sua coluna, visto de lado; o corpo anda para a direita da foto
			var back := a.position
			hold.rotation.y = PI / 2.0
			hold.position = Vector3((k - (n - 1) * 0.5) * gap, y, 0) - hold.basis * Vector3(back.x, 0, back.z)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(rows.size() * 2.3 + 0.2, n * gap * 9.0 / 16.0)
	cam.position = Vector3(0, 1.1 - (rows.size() - 1) * 1.15, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.9)
	get_tree().quit()


func _run(m: Mover, a: Athlete, r: String, t: float) -> void:
	var T := 0.0
	var pre := {"arranca": 0.3, "vira": 1.0, "freia": 1.0, "lado": 0.4, "costas": 0.4}.get(r, 0.3) as float
	m.face = Vector3(0, 0, 60)
	while T < t + pre:
		match r:
			"arranca":
				if T > pre:
					m.go(Vector3(0, 0, 30), 6.0)
			"vira":
				m.go(Vector3(0, 0, 30) if T < pre else Vector3(0, 0, -30), 5.5)
				m.face = Vector3(0, 0, 60 if T < pre else -60)
			"freia":
				m.go(Vector3(0, 0, 30) if T < pre else m.p + m.v * 0.12, 6.0)
			"lado":
				m.stance = "marca"
				m.slide = true
				m.go(Vector3(8 if fmod(T, 1.6) < 0.8 else -8, 0, 0), 3.2)
			"costas":
				m.slide = true
				m.go(Vector3(0, 0, -20), 2.6)
		m.step(1.0 / 60.0)
		a.advance(1.0 / 60.0)
		T += 1.0 / 60.0
