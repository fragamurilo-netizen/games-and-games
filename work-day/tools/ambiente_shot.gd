extends Node
## Fotos rápidas do escritório vazio de gente, para conferir luz e cidade:
##   --tool=ambiente_shot --empresa=agencia --out=DIR [--horas=9,18]
func _ready() -> void:
	var opt := {"empresa": "agencia", "out": "user://", "horas": "9.5,14,18.3,20"}
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opt.out)
	var l := OfficeLayout.load_file("res://data/escritorios/%s.json" % opt.empresa)
	var b := OfficeBuilder.new()
	add_child(b)
	b.build(l, {"empresa_nome": "Meridiano"})
	b.apply_quality(GraphicsQuality.current())
	GraphicsQuality.apply(get_viewport(), b)
	var cam := Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.make_current()
	for h: String in str(opt.horas).split(","):
		for v: Array in [["alto", Vector3(l.W * 0.5 - 11, 26, l.D * 0.5 + 24), Vector3(l.W * 0.5, 0, l.D * 0.5)], ["dentro", Vector3(23, 1.75, 17.2), Vector3(6, 0.9, 7)], ["janela", Vector3(4, 1.7, 12), Vector3(-9, -3.5, 15)]]:
			cam.global_position = v[1]
			cam.look_at(v[2])
			CameraRig.cutaway_enabled = v[0] == "alto"
			b.set_daylight(float(h))
			for i in 9:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [opt.out, opt.empresa, v[0], h])
	get_tree().quit()
