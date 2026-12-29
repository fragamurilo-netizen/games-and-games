extends Node
## Fotos do céu em várias horas: --horas=6.4,9,13,18.2,20 --nuvens= --chuva= --rumo=graus --out=
func _ready() -> void:
	var a := {"pico": "pipeline", "out": "/tmp/v/ceu", "horas": "7,13,18", "rumo": "0", "incl": "14", "fov": "75", "nuvens": "", "chuva": "0"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var m := Mundo.new(); add_child(m)
	var c := {"chuva": float(a["chuva"])}
	if a["nuvens"] != "": c["nuvens"] = float(a["nuvens"])
	m.montar(Dados.pico(a["pico"]), c)
	for i in 100: m.mar.avancar(0.25)
	DirAccess.make_dir_recursive_absolute(a["out"])
	var cam := Camera3D.new(); add_child(cam); cam.far = 9000; cam.current = true; cam.fov = float(a["fov"])
	cam.position = Vector3(0, 2.5, -40)
	for h: String in str(a["horas"]).split(","):
		m.luz(float(h))
		for r: String in str(a["rumo"]).split(","):
			cam.rotation = Vector3(deg_to_rad(float(a["incl"])), deg_to_rad(float(r)), 0)
			for k in 10: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/h%s_r%s.jpg" % [a["out"], h, r], 0.92)
	print("ok")
	get_tree().quit()
