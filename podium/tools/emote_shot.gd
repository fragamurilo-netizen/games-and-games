extends Node
## Folha das reações: cada coluna é uma reação num instante. --emos=quadril,joelhos --t=1.2 (ou quadril@0.5 para um instante só dela) --yaw=25 --out=/tmp/emo.jpg
func _ready() -> void:
	var args := {"emos": "quadril,joelhos,cabeca,bracos,punho,aceno,aplauso,soltar", "t": "1.3", "out": "/tmp/emo.jpg", "yaw": "25", "arfar": "0"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var emos: PackedStringArray = str(args["emos"]).split(",")
	var n := emos.size()
	var ev := Roster.event("100m")
	var p: Dictionary = Roster.make(ev, "BRA", 3)[0]
	var spec: Dictionary = p["spec"]
	var kit := {"top_sleeve": -1.0, "top_hem": 0.1, "top_col": Color("#0a8f3c"), "bot_leg": 0.2, "bot_col": Color("#1540a0"), "sock": 0.1}
	var built := AthleteBody.build(spec)
	var tt := float(args["t"])
	for k in n:
		var a := Athlete.create(spec, kit, built)
		a.info = p
		a.set_process(false)
		w.add_child(a)
		a.play("parado", {"blend": 0.0})
		a.emote(emos[k].get_slice("@", 0))
		a.arfar = float(args["arfar"])
		a.expr = {"sorriso": 1.0, "boca": 0.4} if emos[k] in ["bracos", "aceno", "punho", "dedo", "ceu"] else {}
		var steps := int((float(emos[k].get_slice("@", 1)) if "@" in emos[k] else tt) * 30.0)
		for i in steps:
			a.advance(1.0 / 30.0)
		a.position = Vector3((k - (n - 1) * 0.5) * 1.3, 0, 0)
		a.rotation_degrees.y = float(args["yaw"])
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(2.7, n * 1.3 * 9.0 / 16.0)
	cam.position = Vector3(0, 1.15, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.9)
	OS.kill(OS.get_process_id())
