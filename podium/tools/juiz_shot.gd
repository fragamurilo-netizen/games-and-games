extends Node
## Sinais dos árbitros (GestoJuiz) em grade: um corpo de uniforme por sinal, no instante pedido.
## bash tools/run.sh --foto juiz_shot --g=lado_e,varre_d --t=0.4,0.9 --out=/tmp/juiz.jpg     (sem --g: todos)
const TODOS := "alto_d,lado_d,baixo_d,yuko_d,vence_d,varre_d,cesta_d,frente,dupla,tres,fora,desvio,tempo,cruz,conta,osae,abana,roda"


func _ready() -> void:
	var a := {"g": TODOS, "t": "0.9", "out": "/tmp/juiz.jpg", "cols": "6", "w": "300", "ang": "20"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	Sport.draw_anim = true
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var p := PropsLutas.ref_person(4)
	var jogo := Kits.make("arbitro", p)
	var r := Athlete.create(jogo[0], jogo[1])
	w.add_child(r)
	r.set_process(false)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 30
	var y := deg_to_rad(float(a["ang"]))
	cam.look_at_from_position(Vector3(sin(y) * 4.6, 1.35, cos(y) * 4.6), Vector3(0, 1.12, 0))
	cam.make_current()
	var fotos: Array[Image] = []
	var tam := int(a["w"])
	if a.has("estilos"):
		# um uniforme por modalidade, de frente e de costas
		r.visible = false
		for e in str(a["estilos"]).split(",", false):
			var q := PropsLutas.ref_person(int(a.get("sd", "4")), e.get_slice(":", 0))
			if ":" in e:
				q["juiz_cor"] = Color(e.get_slice(":", 1))
			var j := Kits.make("arbitro", q)
			var x := Athlete.create(j[0], j[1])
			w.add_child(x)
			x.set_process(false)
			var est := PropsLutas.ref_new(x, Vector3.ZERO)
			for i in 30:
				PropsLutas.ref_step(x, est, 1.0 / 60.0, Vector3.ZERO, Vector3(0, 0, 5))
				x.tick(1.0 / 60.0)
			for i in 3:
				await get_tree().process_frame
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h / 2) / 2, 0, h / 2, h))
			im.resize(tam, tam * 2, Image.INTERPOLATE_LANCZOS)
			fotos.append(im)
			x.free()
		var tira := Image.create(tam * fotos.size(), tam * 2, false, Image.FORMAT_RGB8)
		for i in fotos.size():
			tira.blit_rect(fotos[i], Rect2i(0, 0, tam, tam * 2), Vector2i(i * tam, 0))
		tira.save_jpg(str(a["out"]), 0.9)
		OS.kill(OS.get_process_id())
	for g in str(a["g"]).split(",", false):
		for t in str(a["t"]).split(",", false):
			var st := PropsLutas.ref_new(r, Vector3.ZERO)
			r.ik = {}
			PropsLutas.ref_sign(st, g, 3.0)
			for i in roundi(float(t) * 60.0):
				PropsLutas.ref_step(r, st, 1.0 / 60.0, Vector3.ZERO, Vector3(0, 0, 5))
				r.tick(1.0 / 60.0)
			for i in 2:
				await get_tree().process_frame
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var h := im.get_height()
			im = im.get_region(Rect2i((im.get_width() - h) / 2, 0, h, h))
			im.resize(tam, tam, Image.INTERPOLATE_LANCZOS)
			fotos.append(im)
	var cols := mini(int(a["cols"]), fotos.size())
	var out := Image.create(tam * cols, tam * ((fotos.size() + cols - 1) / cols), false, Image.FORMAT_RGB8)
	for i in fotos.size():
		out.blit_rect(fotos[i], Rect2i(0, 0, tam, tam), Vector2i(i % cols, i / cols) * tam)
	out.save_jpg(str(a["out"]), 0.9)
	print("OK ", fotos.size(), " sinais em ", a["out"])
	OS.kill(OS.get_process_id())
