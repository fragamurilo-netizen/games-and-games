extends Node
## Corpo parado em sequência: em cima, a troca da perna de apoio; embaixo, o olhar que vira para o lado e puxa o tronco.
## bash tools/run.sh --foto apoio_shot --s=3 --out=/tmp/apoio.jpg
func _ready() -> void:
	var g := {"out": "/tmp/apoio.jpg", "s": "3", "ev": "800m", "pais": "KEN", "yaw": "25"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var p: Dictionary = Roster.make(Roster.event(g["ev"]), g["pais"], int(g["s"]))[0]
	var kit := {"top_sleeve": -1.0, "top_hem": 0.1, "top_col": Color("#0a8f3c"), "bot_leg": 0.2, "bot_col": Color("#1540a0"), "sock": 0.1}
	var built := AthleteBody.build(p["spec"])
	var n := 9
	for linha in 2:
		for k in n:
			var a := Athlete.create(p["spec"], kit, built)
			a.info = p
			a.set_process(false)
			w.add_child(a)
			a.position = Vector3((k - (n - 1) * 0.5) * 0.95, 2.3 * (1 - linha), 0)
			a.rotation_degrees.y = float(g["yaw"])
			a.play("parado", {"blend": 0.0})
			a.clip_t = 0.0
			var sem := int(p.get("visual", p["semente"]))
			var dura := 7.5 + float((sem / 3) % 9) * 1.1
			if linha == 0:
				a.clip_t = dura - 1.6
				for i in int(roundf((0.25 + 1.35 * k / (n - 1)) * 60.0)):
					a.advance(1.0 / 60.0)
			else:
				for i in 30:
					a.advance(1.0 / 60.0)
				a.look = a.global_position + a.global_basis * Vector3(5.0, 1.2, 1.6)
				for i in int([0, 3, 6, 10, 15, 22, 32, 50, 90][k]):
					a.advance(1.0 / 60.0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.7
	cam.position = Vector3(0, 2.15, 12)
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.92)
	OS.kill(OS.get_process_id())
