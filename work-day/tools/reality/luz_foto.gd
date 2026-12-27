extends Node
## Folha de luz: as mesmas câmeras em várias horas, com a casa montada uma vez só.
## --tool=reality/luz_foto --out=DIR [--so=sala_leste,piscina_b] [--horas=6.2,9,15,18.2,21,3] [--q=alta] [--res=640x360] [--quadros=6]
## Câmera livre: --livre="nome:x,y,z,olha_x,olha_y,olha_z,fov;outro:..." entra na lista junto das de --so.
## --var="nome:propriedade=valor,propriedade=valor;outro:..." compara ajustes do Environment na mesma foto.

const Leave = preload("res://scripts/reality/leave.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
const House := preload("res://scripts/reality/view/house.gd")
const Tv := preload("res://scripts/reality/view/tv_camera.gd")


func _ready() -> void:
	var a := {"out": "user://luz_foto", "so": "sala_leste,cozinha_geral,areia_porta,banheiro_pias,jardim_c,piscina_b", "horas": "6.2,9,15,18.2,21,3",
		"q": "alta", "res": "640x360", "quadros": "6", "var": "", "clima": "", "festa": "", "evento": "", "livre": ""}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and s.contains("="):
			a[s.substr(2).get_slice("=", 0)] = s.substr(s.find("=") + 1)
	DirAccess.make_dir_recursive_absolute(a.out)
	get_window().size = Vector2i(int((a.res as String).get_slice("x", 0)), int((a.res as String).get_slice("x", 1)))
	var h := House.new()
	add_child(h)
	h.build(Plan.load_layout())
	GraphicsQuality.apply(get_viewport(), h, GraphicsQuality.levels()[a.q])
	h.set_people(PackedVector3Array([Vector3(-90, 0, -90)]))
	h.set_cutaway(false)
	if a.festa != "":
		h.set_party({"nome": "x", "cores": ["#ff2f8f", "#29c8ff", "#8a3cff", "#ffb02e"]}, true)
	if a.evento != "":
		h.set_event_light(a.evento)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	var at := CameraAttributesPractical.new()
	Tv.iris(at)
	at.auto_exposure_speed = 60.0
	cam.attributes = at
	add_child(cam)
	cam.make_current()
	var pts := {}
	for c: Dictionary in h.camera_points():
		pts[c.id] = c
	for q: String in (a.livre as String).split(";", false):
		var n := q.get_slice(":", 1).split_floats(",")
		pts[q.get_slice(":", 0)] = {"pos": Vector3(n[0], n[1], n[2]), "look": Vector3(n[3], n[4], n[5]), "fov": n[6]}
		a.so = str(a.so) + "," + q.get_slice(":", 0)
	var variantes: Array = [""] if a.var == "" else Array((a.var as String).split(";"))
	for id: String in (a.so as String).split(","):
		if not pts.has(id):
			print("câmera desconhecida: ", id)
			continue
		cam.fov = pts[id].fov
		cam.position = pts[id].pos
		cam.look_at(pts[id].look)
		h.set_focus(pts[id].look)
		for hora: String in (a.horas as String).split(","):
			h.set_daylight(float(hora))
			var w: Dictionary = {"tipo": "sol", "chuva": 0.0, "nuvem": 0.1, "nevoa": 0.0}
			match a.clima:
				"chuva": w = {"tipo": "chuva", "chuva": 0.8, "nuvem": 0.95, "nevoa": 0.0}
				"nublado": w = {"tipo": "nublado", "chuva": 0.0, "nuvem": 0.85, "nevoa": 0.0}
			h.set_weather(w, 10.0)
			for v: String in variantes:
				var antes := {}
				for par: String in v.get_slice(":", 1).split(",", false) if v.contains(":") else PackedStringArray():
					var k := par.get_slice("=", 0)
					antes[k] = h.env.get(k)
					h.env.set(k, str_to_var(par.get_slice("=", 1)))
				for i in int(a.quadros):
					await get_tree().process_frame
				var nome := "%s_h%s%s" % [id, hora.pad_zeros(2), "_" + v.get_slice(":", 0) if v != "" else ""]
				get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a.out, nome], 0.93)
				print("foto ", nome)
				for k: String in antes:
					h.env.set(k, antes[k])
	Leave.close(get_tree())
