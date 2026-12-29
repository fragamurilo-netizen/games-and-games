extends Node
## Tira da passagem de barreira (Cena.barreirista): --alt=1.067 --alto=1.88 --esq=0 --vista=lado|frente --out=/tmp/x.jpg
func _ready() -> void:
	var a := {"alt": "1.067", "h": "1.86", "esq": "0", "out": "/tmp/barreira.jpg", "sexo": "m", "vista": "lado"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var spec := {"sexo": a["sexo"], "altura": float(a["h"]), "musculo": 0.8, "gordura": 0.25, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.1, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var zs := [-2.1, -1.6, -1.1, -0.7, -0.35, -0.05, 0.25, 0.6, 1.0, 1.4]
	var frente: bool = a["vista"] == "frente"
	for k in zs.size():
		var q := Athlete.create(spec, kit, built)
		q.set_process(false)
		w.add_child(q)
		q.set_rig(preload("res://scripts/venue/props_fundo.gd").barreirista(zs[k], 2.1, 1.45, q.hip_h, float(a["alt"]), a["esq"] == "1"), 0.0)
		q.advance(0.02)
		q.position = Vector3((k % 5 - 2) * (1.7 if frente else 2.5), -2.4 * int(k / 5.0), 0)
		q.rotation_degrees.y = 12.0 if frente else 90.0
		var b := PropsPista.hurdle(float(a["alt"]))
		w.add_child(b)
		b.transform = q.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -zs[k]))
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.0 if frente else 6.8
	cam.position = Vector3(0, -0.1, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(a["out"], 0.88)
	OS.kill(OS.get_process_id())
