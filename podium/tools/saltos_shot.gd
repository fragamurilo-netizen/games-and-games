extends Node
## Fotos do cenário das provas aéreas (piscina de saltos, ginásio do trampolim e da mesa) de câmeras fixas, sem
## grafismo, para conferir as peças de PropsSaltos.
## bash tools/run.sh --foto saltos_shot --ev=plataforma --out=/tmp/v --cams="12,6,10,0,4,-9,55;..."
## cada câmera: posição x,y,z, alvo x,y,z e abertura.

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var ev := Roster.event(str(a.get("ev", "plataforma")))
	Sport.draw_anim = true
	Cast.stub = false
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	hud.visible = false
	s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	for i in 30:
		s.step(1.0 / 60.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var k := 0
	for c in str(a.get("cams", "12,6,10,0,4,-9,55")).split(";", false):
		var v := c.split_floats(",")
		cam.fov = v[6] if v.size() > 6 else 55.0
		cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		for i in 4:
			s.step(1.0 / 60.0)
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%s_%d.jpg" % [a.get("out", "/tmp/v"), ev["id"], k], 0.9)
		k += 1
	OS.kill(OS.get_process_id())
