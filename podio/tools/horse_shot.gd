extends Node
## Fotos do cavalo. --modo=corpo (quatro vistas) ou --modo=passo,trote,... (tira de quadros) --out=/tmp/h.jpg
func _ready() -> void:
	var args := {"modo": "corpo", "n": "6", "out": "/tmp/h.jpg", "yaw": "90", "pelagem": "castanho", "estilo": "salto", "cav": "1"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 30.0)
	Stage.ground(w, "terra", Vector2(200, 200), Vector3.ZERO, {"col": Color("#b79a72"), "col2": Color("#a78a64")})
	var cam := Camera3D.new()
	w.add_child(cam)
	var ev := Roster.event("skpark_m").duplicate()
	var p: Dictionary = Roster.make(ev, "BRA", 3)[0]
	var mk := func(pel: String) -> Array:
		var h := Horse.create({"pelagem": pel, "estilo": args["estilo"], "vivo": Color("#0a8f3c"), "marcas": 2})
		w.add_child(h)
		var a: Athlete = null
		if args["cav"] == "1":
			a = Cast.make(p, "hipismo")
			w.add_child(a)
			Gear.helmet(a, "hipismo", Color("#17191f"))
			a.set_process(false)
		return [h, a]
	if args["modo"] == "corpo":
		cam.position = Vector3(0, 1.5, 9.0)
		cam.fov = 36
		cam.look_at(Vector3(0, 1.15, 0))
		var i := 0
		for yaw: float in [90.0, 35.0, 200.0]:
			var q: Array = mk.call(["castanho", "tordilho", "alazão"][i])
			var h: Horse = q[0]
			h.position = Vector3([-3.1, 0.2, 2.9][i], 0, 0)
			h.rotation_degrees.y = yaw
			for k in 40:
				h.step(0.03, 0.0)
			if q[1] != null:
				h.seat(q[1])
				q[1].advance(0.0)
			i += 1
	else:
		var n := int(args["n"])
		var ms: PackedStringArray = str(args["modo"]).split(",")
		var V := {"passo": 1.7, "trote": 3.8, "galope": 6.0, "corrida": 13.0, "passage": 1.6, "piaffe": 0.0, "salto": 6.0, "freia": 0.5}
		for r in ms.size():
			for k in n:
				var q: Array = mk.call(["castanho", "tordilho", "castanho escuro", "alazão"][r % 4])
				var h: Horse = q[0]
				var m := ms[r]
				h.position = Vector3((k - (n - 1) * 0.5) * 3.0, -r * 3.1, 0)
				h.rotation_degrees.y = float(args["yaw"])
				h.collect = 1.0 if args["estilo"] == "adestramento" else 0.25
				h.set_gait(m if m not in ["salto", "freia"] else "galope")
				for j in 60:
					h.step(0.03, V[m])
				if m == "salto":
					h.jump = k / float(n - 1)
					h.jump_pitch = lerpf(26.0, -24.0, h.jump)
					h.position.y += 1.1 * sin(PI * h.jump)
				if m == "freia":
					h.refuse = 1.0
				h.phase = k / float(n)
				h.step(0.0, V[m])
				if q[1] != null:
					var js := sin(PI * maxf(h.jump, 0.0))
					h.seat(q[1], (0.35 if m in ["galope", "salto", "corrida"] else 0.0) + js * 0.6, (0.25 if m in ["galope", "salto", "corrida"] else 0.0) + js * 0.6, js)
					q[1].advance(0.0)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 3.1 * ms.size()
		cam.position = Vector3(0, 1.45 - (ms.size() - 1) * 1.55, 30)
		cam.size = maxf(3.1 * ms.size(), n * 3.0 * 9.0 / 16.0)
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.92)
	OS.kill(OS.get_process_id())
