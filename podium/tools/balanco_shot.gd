extends Node
## Cabelo e roupa em movimento, de verdade: cada coluna é o mesmo atleta alguns instantes depois. Linhas = penteados.
## --cabelos=rabo_alto,tranca,longo --mov=corre|arranca|freia|vira|gira|pula --v=8 --n=8 --dt=0.05 --t0=1 --giro=100 (90 = perfil)
## --foco=cabeca|manga|quadril|corpo --kit=volei --sexo=f --cam=0 (0 = de lado) --rigido (sem física de cabelo) --out=/tmp/balanco.jpg
func _ready() -> void:
	var g := {"cabelos": "rabo_alto,tranca,longo", "mov": "corre", "v": "8", "n": "8", "dt": "0.05", "t0": "1", "giro": "100", "foco": "cabeca", "kit": "",
		"sexo": "f", "clipe": "", "lento": "1", "q": "2", "sd": "3", "out": "/tmp/balanco.jpg"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	Gfx.level = int(g["q"])
	Stage.quality = mini(Gfx.level, 2)
	AthleteBody.warm_up()
	Athlete.lod = false
	HairSim.on = not OS.get_cmdline_user_args().has("--rigido")
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var hs: PackedStringArray = str(g["cabelos"]).split(",")
	var n := int(g["n"])
	var foco := str(g["foco"])
	var gx: float = {"cabeca": 0.62, "corpo": 1.5, "quadril": 0.8, "manga": 0.75}[foco]
	var gy: float = {"cabeca": 0.72, "corpo": 2.1, "quadril": 0.95, "manga": 0.7}[foco]
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = n * gx * 9.0 / 16.0
	cam.position = Vector3(0, 0, 8)
	cam.make_current()
	var cost := 0.0
	var many := 0
	var rows: Array = []
	for r in hs.size():
		rows.append([])
		var ev := Roster.event("100m").duplicate()
		ev["sexo"] = g["sexo"]
		var pr: Dictionary = Roster.make(ev, ["BRA", "FRA", "USA", "JPN", "CUB", "ITA"][r % 6], int(g["sd"]) + r)[0]
		pr = pr.duplicate(true)
		if hs[r] != "-":
			pr["spec"]["cabelo"] = hs[r]
		for k in n:
			var a: Athlete
			if str(g["kit"]) != "":
				a = Cast.make(pr, str(g["kit"]))
			else:
				a = Athlete.create(pr["spec"], {"top_sleeve": -1.0, "top_hem": 0.1, "top_col": Color("#0a8f3c"), "bot_leg": 0.1, "bot_col": Color("#1540a0")})
			a.set_process(false)
			w.add_child(a)
			rows[r].append(a)
			a.set_process(false)
			seed(7)
			if a.hair != null:
				a.hair.force_me = true
			var h := 1.0 / 60.0
			var slow := float(g["lento"])
			var v := float(g["v"])
			var p := Vector3.ZERO
			var yaw := 0.0
			var t := 0.0
			var t1 := float(g["t0"]) + k * float(g["dt"])
			while t < t1 - 1e-5:
				var d := minf(h * (slow if t >= float(g["t0"]) - 0.001 else 1.0), t1 - t)
				t += d
				var u := v
				match str(g["mov"]):
					"arranca": u = v * smoothstep(float(g["t0"]), float(g["t0"]) + 0.8, t)
					"freia": u = v * smoothstep(float(g["t0"]) + 0.4, float(g["t0"]), t)
					"vira": yaw = PI * 0.8 * smoothstep(float(g["t0"]), float(g["t0"]) + 0.35, t)
					"gira": yaw = maxf(t - float(g["t0"]), 0.0) * TAU * 2.0
				if str(g["mov"]) in ["gira", "parado", "pula"]:
					u = 0.0
				if str(g["clipe"]) != "":
					if a.clip != str(g["clipe"]):
						a.play(str(g["clipe"]), {"blend": 0.0})
				elif u > 0.6:
					a.run_at(u)
				elif a.clip != "parado":
					a.play("parado", {"blend": 0.2})
				p += Vector3(sin(yaw), 0, cos(yaw)) * u * d
				if str(g["mov"]) == "pula":
					p.y = maxf(0.0, 4.0 * (t - float(g["t0"])) - 4.9 * pow(t - float(g["t0"]), 2.0)) if t > float(g["t0"]) else 0.0
				a.rotation.y = yaw
				a.position = p
				cam.position = p + Vector3(0, 0, 8)
				a.advance(d)
				Cloth.tick()
				cost += float(HairSim.cost_us)
				many += 1
			# para no lugar da foto; sem tempo novo, a física fica como está
			a.rotation.y = deg_to_rad(float(g["giro"]))
			var b := a.sk.get_bone_global_pose({"cabeca": 4, "manga": 2}[foco]).origin if foco in ["cabeca", "manga"] else a.sk.get_bone_global_pose(0).origin
			a.position = Vector3((k - (n - 1) * 0.5) * gx, (0.05 if foco == "cabeca" else 0.0), 0) - a.basis * Vector3(b.x, b.y if foco != "corpo" else 0.95, b.z)
	cam.position = Vector3(0, 0, 8)
	print("cabelo %.0f us por passo e atleta" % (cost / maxf(many, 1.0)))
	# uma linha por vez, sem as outras na frente
	var vp := get_viewport()
	var W := vp.get_visible_rect().size.x
	var hh := int(W * gy / (n * gx))
	var all := Image.create(int(W), hh * hs.size(), false, Image.FORMAT_RGB8)
	for r in hs.size():
		for q in hs.size():
			for a: Athlete in rows[q]:
				a.visible = q == r
		for i in 3:
			await get_tree().process_frame
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		all.blit_rect(im, Rect2i(0, (im.get_height() - hh) / 2, int(W), hh), Vector2i(0, r * hh))
	all.save_jpg(g["out"], 0.92)
	OS.kill(OS.get_process_id())
