extends Node
## Tira de músculos em movimento: o atleta sem camisa faz o movimento em tempo real e cada quadro mostra um instante.
## bash tools/run.sh --foto contracao_shot --clipe=agachar_saltar --t=0.2,0.5,0.8,1.0,1.2 --out=/caminho.jpg [--giro=60] [--v=9] [--perto=0.9,1.6]
func _ready() -> void:
	var args := {"clipe": "agachar_saltar", "t": "0.2,0.5,0.8,1.0,1.2", "out": "/tmp/contracao.jpg", "giro": "60", "v": "0", "perto": "", "gordura": "0.2"}
	for q in OS.get_cmdline_user_args():
		if "=" in q:
			args[q.trim_prefix("--").get_slice("=", 0)] = q.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.18, 0.21)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.environment.ambient_light_energy = 0.45
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46, 48, 0)
	key.light_energy = 2.3
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 14.0
	w.add_child(key)
	# a câmera fica no lugar antes de tudo: a contração só é calculada em quem está perto dela
	var ts := str(args["t"]).split_floats(",")
	var cam := Camera3D.new()
	w.add_child(cam)
	var passo := 1.15
	cam.fov = 20
	cam.position = Vector3(0, 1.05, 3.05 * ts.size() * passo / 2.0 + 0.4)
	cam.look_at(Vector3(0, 0.98, 0))
	if str(args["perto"]) != "":
		var p := str(args["perto"]).split_floats(",")
		cam.position.y = p[0] + 0.05
		cam.look_at(Vector3(0, p[0], 0))
		cam.fov = 20.0 / p[1]
	cam.current = true
	var p0: Dictionary = Roster.make(Roster.event("100m").duplicate(), "BRA", 5)[0]
	p0["gordura"] = float(args["gordura"])
	var ath: Array[Athlete] = []
	for k in ts.size():
		var a := Cast.make(p0.duplicate(true), "sunga")
		w.add_child(a)
		a.set_process(false)
		a.position.x = (k - (ts.size() - 1) * 0.5) * passo
		a.rotation_degrees.y = float(args["giro"])
		ath.append(a)
	await get_tree().process_frame
	var v := float(args["v"])
	for k in ts.size():
		var a := ath[k]
		if v > 0.0:
			# corre no lugar: o mundo é que andaria
			a.run_at(v)
			for i in 90:
				a.advance(1.0 / 60.0)
		elif Clips.has(str(args["clipe"])):
			a.play(str(args["clipe"]), {"blend": 0.0})
		else:
			a.emote(str(args["clipe"]))
		for i in roundi(ts[k] * 60.0):
			a.advance(1.0 / 60.0)
		a.esforco = 0.7
		print("t=%.2f  %s" % [ts[k], " ".join((a._flex.slice(0, 4) if a._flex.size() > 3 else []).map(func(q: Vector4) -> String: return "(%.2f %.2f %.2f %.2f)" % [q.x, q.y, q.z, q.w]))], "  balanço mm ", (a._limb_off * 1000.0).snappedf(0.1))
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(str(args["out"]), 0.92)
	OS.kill(OS.get_process_id())
