extends Node
## Mascotes no estúdio, um gesto por quadro: bash tools/run.sh --foto mascote_shot --out=/tmp/m.jpg [--g=assiste,festa] [--ang=20]
func _ready() -> void:
	var o := {"out": "/tmp/mascotes.jpg", "g": "assiste,festa,palmas,danca", "ang": "18", "w": "640", "dist": "4.2"}
	for x in OS.get_cmdline_user_args():
		if "=" in x:
			o[x.trim_prefix("--").get_slice("=", 0)] = x.get_slice("=", 1)
	Gfx.apply(2)
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var m := Mascote.dupla(w, Vector3.ZERO, Vector3(0, 0, 9), 3, 1.35)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34
	var an := deg_to_rad(float(o["ang"]))
	cam.look_at_from_position(Vector3(sin(an), 0.30, cos(an)) * float(o["dist"]) + Vector3(0, 0.75, 0), Vector3(0, 0.95, 0))
	cam.make_current()
	var gs: PackedStringArray = str(o["g"]).split(",")
	var lado := int(o["w"])
	var tela := Image.create(lado * gs.size(), lado, false, Image.FORMAT_RGB8)
	for i in gs.size():
		for q in m:
			q.set_process(false)
			q.faz(gs[i], 99.0)
			q._danca = i % 4
			for k in 50:
				q._passo(1.0 / 30.0)
		for k in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var f := get_viewport().get_texture().get_image()
		f.convert(Image.FORMAT_RGB8)
		var s := mini(f.get_width(), f.get_height())
		f = f.get_region(Rect2i((f.get_width() - s) / 2, (f.get_height() - s) / 2, s, s))
		f.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
		tela.blit_rect(f, Rect2i(0, 0, lado, lado), Vector2i(i * lado, 0))
	tela.save_jpg(str(o["out"]), 0.92)
	print("ok ", o["out"])
	OS.kill(OS.get_process_id())
