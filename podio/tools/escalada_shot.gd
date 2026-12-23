extends Node
## Foto de perto da parede de escalada (painéis, volumes, os seis tipos de agarra, costura) e do colchão:
## bash tools/run.sh --foto escalada_shot [--o=parede|agarras|colchao]   (sai em /tmp/escalada_<o>.jpg)
func _ready() -> void:
	var o := "parede"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o="):
			o = a.substr(4)
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 30.0)
	Stage.ground(w, "concreto", Vector2(30, 20))
	var cw := ClimbWall.new([[2.4, 0.0], [2.4, 18.0]], Vector3.ZERO)
	cw.build(w, -3.0, 3.0, Color("#e6e8ee"), Color("#cfd4e0"), 1.4)
	var b := Build.new()
	cw.volume(b, -1.6, 2.3, 0.7, 0.55, 0.26, Color("#3a4152"), 0.32)
	cw.volume(b, 1.9, 3.4, 0.6, 0.6, 0.3, Color("#8f6bff").darkened(0.35), 0.2)
	var cols := ["#ffc83d", "#17c3b2", "#ff5a4e", "#8f6bff", "#d6242c", "#d6242c"]
	for k in 6:
		cw.hold(b, -1.25 + 0.5 * k, 1.5, k, Color(cols[k]), 0.0, 1.15)
		cw.hold(b, -1.25 + 0.5 * k, 1.05, k, Color("#7a8294"), 0.6, 0.8)
	cw.hold(b, -1.6, 2.3, 1, Color("#ff5a4e"), 0.2, 1.15)
	PropsEscalada.quickdraw(b, cw.at(0.3, 2.1))
	PropsEscalada.tape(b, cw.at(-0.75, 1.5), Color("#101218"), 2)
	PropsEscalada.mat(b, Vector3(0, 0, 2.2), 6.0, 4.0, 0.4)
	PropsEscalada.chalk_bucket(b, Props.xf(Vector3(2.2, 0.4, 1.0)))
	PropsEscalada.brush(b, Props.xf(Vector3(2.8, 0.4, 0.45)), 2.4)
	w.add_child(b.node())
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	match o:
		"agarras":
			cam.position = Vector3(0.35, 1.45, 2.1)
			cam.look_at(Vector3(0.0, 1.3, 0))
		"colchao":
			cam.position = Vector3(3.6, 1.7, 6.4)
			cam.look_at(Vector3(0.6, 0.5, 1.4))
		_:
			cam.position = Vector3(1.4, 2.3, 6.2)
			cam.look_at(Vector3(0, 2.2, 0))
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/escalada_%s.jpg" % o, 0.92)
	OS.kill(OS.get_process_id())
