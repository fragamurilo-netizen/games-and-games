extends Node
## Equipamento de proteção dos esportes de taco (Protecao) em grade, no corpo e na pose de espera do goleiro.
## Também veste coletes: --q=tkd:0,vela_f:0,slalom_k1_m:0,beisebol:0
## --bola=basquete põe a bola ao lado do pé; --sd=N troca o atleta.
## --vistas=20:1.4:1.45,200:0.6:0.3 troca --ang, --dist e --y por uma lista de enquadramentos (ângulo:distância:altura).
## bash tools/run.sh --foto protecao_shot [--q=hoq_m:1,lax_m:0] [--ang=25,120] [--out=/tmp/protecao.jpg]     (prova:1 = goleiro)
func _ready() -> void:
	var a := {"q": "hoq_m:1,hand_m:1,lax_m:0,lax_f:1,lax_f:0", "ang": "25,115", "out": "/tmp/protecao.jpg", "w": "420", "pais": "BRA", "dist": "4.2", "y": "0.92", "vistas": "", "bola": "", "sd": "3"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	AthleteBody.warm_up()
	Sport.draw_anim = true
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 30
	cam.make_current()
	var tam := int(a["w"])
	var fotos: Array[Image] = []
	var vistas := str(a["vistas"]).split(",", false)
	if vistas.is_empty():
		for g in str(a["ang"]).split(",", false):
			vistas.append("%s:%s:%s" % [g, a["dist"], a["y"]])
	if a["bola"] != "":
		var bola := Gear.ball(str(a["bola"]))
		w.add_child(bola)
		bola.position = Vector3(0.42, bola.get_aabb().size.y * 0.5, 0.20)
		bola.rotation = Vector3(0.5, 0.7, 0.3)
	for q in str(a["q"]).split(",", false):
		var ev := Roster.event(q.get_slice(":", 0))
		var gol := q.get_slice(":", 1) == "1"
		var tipo := str((ev["p"] as Dictionary).get("tipo", ""))
		var p := Roster.person(ev, str(a["pais"]), int(a["sd"]))
		p["prova_id"] = ev["id"]
		var kit := "goleiro" if gol else str({"handebol": "futebol", "hoquei": "hoquei", "lacrosse": "hoquei"}.get(tipo, ev.get("kit", "colete")))
		var r := Cast.make(p, kit, false)
		w.add_child(r)
		r.set_process(false)
		Protecao.veste(r, tipo, gol, str(ev["sexo"]) == "f")
		if kit == "beisebol":
			Gear.catcher(r, r.kit["top_col"])
		elif kit == "cricket":
			Gear.helmet(r, "cricket", r.kit["top_col"])
			Gear.leg_pads(r)
		elif tipo in ["pistola", "carabina", "skeet"]:
			Protecao.tiro(r, tipo == "skeet", r.kit["top_col"])
		elif str(ev.get("script", "")) == "archery":
			Protecao.arqueiro(r, r.kit["top_col2"])
		elif tipo not in ["hoquei", "lacrosse", "handebol"]:
			Gear.preview_kit(r, kit)
		var m := Mover.new(r, Vector3.ZERO, 0.0)
		m.stance = "goleiro" if gol else "base"
		for i in 50:
			m.step(1.0 / 60.0)
			r.tick(1.0 / 60.0)
		for v in vistas:
			var y := deg_to_rad(float(v.get_slice(":", 0)))
			var alvo := Vector3(0, float(v.get_slice(":", 2)), 0)
			cam.look_at_from_position(alvo + Vector3(sin(y), 0.12, cos(y)) * float(v.get_slice(":", 1)), alvo)
			for i in 3:
				await get_tree().process_frame
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h))
			im.resize(tam, tam, Image.INTERPOLATE_LANCZOS)
			fotos.append(im)
			print("foto ", fotos.size(), " ", Time.get_ticks_msec())
		r.free()
	var lin := vistas.size()
	var cols := fotos.size() / lin
	var out := Image.create(tam * cols, tam * lin, false, Image.FORMAT_RGB8)
	for i in fotos.size():
		out.blit_rect(fotos[i], Rect2i(0, 0, tam, tam), Vector2i(i / lin, i % lin) * tam)
	out.save_jpg(str(a["out"]), 0.9)
	print("OK ", fotos.size(), " fotos em ", a["out"])
	OS.kill(OS.get_process_id())
