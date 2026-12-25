extends Node
## Folha de expressões do rosto (FaceRig): uma emoção por coluna, uma pessoa por linha.
## --emos=feliz,dor --paises=BRA,JPN --out=/tmp/feel.jpg   "olha:x:y" vira os olhos para x, y graus; "fala:a" mostra a vogal
func _ready() -> void:
	var g := {"emos": "sereno,concentrado,esforco,dor,feliz,euforia,garra,exausto,triste,frustrado,surpresa,olha:28:0,olha:0:-20,piscar", "paises": "BRA,NGR", "out": "/tmp/feel.jpg"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var emos: PackedStringArray = str(g["emos"]).split(",")
	var cs: PackedStringArray = str(g["paises"]).split(",")
	var per := int(ceil(emos.size() / 2.0)) if emos.size() > 7 else emos.size()
	var rows := cs.size() * int(ceil(float(emos.size()) / per))
	for r in cs.size():
		var p: Dictionary = Roster.make(Roster.event("100m" if r % 2 == 0 else "volei_f"), cs[r], 1 + r)[0]
		var built := AthleteBody.build(p["spec"])
		for k in emos.size():
			var a := Athlete.create(p["spec"], {"top_sleeve": -1.0, "top_hem": 0.1}, built)
			a.set_process(false)
			a.breathe = false
			w.add_child(a)
			a.set_process(false)       # ao entrar na cena o Godot liga de novo
			a.set_rig({}, 0.0)
			var q := emos[k].split(":")
			for i in 60:
				a.face._micro_t = 9.0
				a.face._blink = 9.0
				if q[0] in FaceRig.FEEL:
					a.feel(q[0], 1.0, 1.0)
				a.advance(1.0 / 60.0)
				if q[0] == "piscar":
					a.face.val[0] = 1.0
					a.face.val[1] = 1.0
				a.face._eye = Vector2(float(q[1]), float(q[2])) if q[0] == "olha" else Vector2.ZERO
				a.face.apply(a.sk)
			var hd := a.sk.get_bone_global_pose(4).origin
			var row := r * (rows / cs.size()) + k / per
			a.position = Vector3((k % per - (per - 1) * 0.5) * 0.30, 1.6 - row * 0.34, row * 0.9) - hd
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * 0.34
	cam.position = Vector3(0, 1.6 + 0.07 - (rows - 1) * 0.17, 8.0)
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(g["out"], 0.92)
	OS.kill(OS.get_process_id())
