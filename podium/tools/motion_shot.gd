extends Node
## Roupa e cabelo em movimento: uma linha por pessoa, uma coluna por instante, na mesma imagem.
## --kits=raquete:f,futebol --cabelos=rabo_alto,curto2 --clipe=corrida --vento=0,0,-7 --giro=70 --n=6 --passo=0.1 --espera=1.0
## --foco=1.3 (altura) --campo=1.3 (metros na vertical) --vira=0 (graus por segundo, para ver a inércia) --larg=0.75 (coluna) --sem (sem física) --out=/tmp/m.jpg
## Com --quadros=/tmp/pasta grava cada instante num arquivo (a pasta precisa existir), para montar um vídeo.
func _ready() -> void:
	var a := {"kits": "raquete:f,futebol", "cabelos": "", "clipe": "corrida", "vento": "0,0,-7", "giro": "70", "n": "6", "passo": "0.1",
		"espera": "1.0", "foco": "1.3", "campo": "1.3", "vira": "0", "larg": "0.75", "out": "/tmp/m.jpg", "quadros": "", "paises": "BRA,NGA,SWE,JPN,USA,KEN"}
	for q in OS.get_cmdline_user_args():
		if "=" in q:
			a[q.trim_prefix("--").get_slice("=", 0)] = q.get_slice("=", 1)
	Cloth.on = not "--sem" in OS.get_cmdline_user_args()
	HairMotion.on = Cloth.on
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var vv := str(a["vento"]).split_floats(",")
	Cloth.wind = Vector3(vv[0], vv[1], vv[2]).rotated(Vector3.UP, deg_to_rad(float(a["giro"])))
	var kits := str(a["kits"]).split(",")
	var hairs := str(a["cabelos"]).split(",")
	var pa := str(a["paises"]).split(",")
	var ath: Array[Athlete] = []
	var cw := float(a["campo"]) * float(a["larg"])
	for i in kits.size():
		var ev := Roster.event("100m").duplicate()
		ev["sexo"] = "f" if kits[i].ends_with(":f") else "m"
		var p: Dictionary = Roster.make(ev, pa[i % pa.size()], i + 5)[0]
		if i < hairs.size() and hairs[i] != "":
			(p["spec"] as Dictionary)["cabelo"] = hairs[i]
		var t := Cast.make(p, kits[i].get_slice(":", 0))
		w.add_child(t)
		t.set_process(false)
		t.position.x = i * cw
		t.rotation_degrees.y = float(a["giro"])
		t.play(a["clipe"], {"blend": 0.0})
		ath.append(t)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = float(a["campo"])
	cam.fov = 40
	cam.position = Vector3((kits.size() - 1) * cw * 0.5, float(a["foco"]), 6)
	var n := int(a["n"])
	var vp := Vector2(get_viewport().get_texture().get_size())
	var cut := Vector2i(int(vp.y * float(a["larg"]) * kits.size()), int(vp.y))
	var out := Image.create(cut.x * (n if a["quadros"] == "" else 1), cut.y, false, Image.FORMAT_RGB8)
	var dt := 1.0 / 30.0
	var t := 0.0
	var k := 0
	# a física precisa de todos os passos; só os quadros fotografados são desenhados por inteiro
	while k < n:
		for q in ath:
			q.rotation_degrees.y += float(a["vira"]) * dt
			q.advance(dt)
		t += dt
		await get_tree().process_frame
		if t >= float(a["espera"]) + k * float(a["passo"]):
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			if a["quadros"] != "":
				img.get_region(Rect2i(int((vp.x - cut.x) * 0.5), 0, cut.x, cut.y)).save_jpg("%s/%03d.jpg" % [a["quadros"], k], 0.92)
			out.blit_rect(img, Rect2i(int((vp.x - cut.x) * 0.5), 0, cut.x, cut.y), Vector2i(k * cut.x, 0))
			k += 1
	if a["quadros"] == "":
		out.save_jpg(a["out"], 0.9)
	OS.kill(OS.get_process_id())
