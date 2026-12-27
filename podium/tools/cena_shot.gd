extends Node
## Fotos do cenário de uma prova, de câmeras livres (para conferir a mobília e a geometria de perto).
## bash tools/run.sh --foto cena_shot --ev=skeet --t=3 --cams="x,y,z,ax,ay,az,fov;..." --out=/tmp/cena
## --t = segundos de jogo (com o robô) antes das fotos. Saem em OUT_0.jpg, OUT_1.jpg...
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))      # 0 a 4: Baixa a Cinematográfica
	var ev := Roster.event(str(a.get("ev", "skeet")))
	Sport.draw_anim = true
	Cast.stub = false
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	hud.visible = false
	var ps := Roster.make(ev, "BRA", int(a.get("sd", 1)))
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var tt := float(a.get("t", 1.0))
	var n := 0
	while (s.phase == "intro" or s.t < tt) and n < 60 * 600 and s.phase != "fim":
		Sport.draw_anim = s.t > tt - 1.5
		Ctl.poll()
		s.step(1.0 / 60.0)
		n += 1
	Sport.draw_anim = true
	if OS.has_environment("SEM_TORCIDA"):
		for mi in s.find_children("*", "MultiMeshInstance3D", true, false):
			var cm := (mi as MultiMeshInstance3D).material_override as ShaderMaterial
			if cm != null and cm.shader != null and "crowd" in cm.shader.resource_path:
				(mi as Node3D).visible = false
	print("montou em %d ms" % Time.get_ticks_msec())
	var c := Camera3D.new()
	add_child(c)
	c.far = 2000.0
	c.make_current()
	var k := 0
	for q in str(a.get("cams", "0,3,10,0,1,0,50")).split(";", false):
		var v := q.split_floats(",")
		c.global_position = Vector3(v[0], v[1], v[2])
		c.look_at(Vector3(v[3], v[4], v[5]))
		c.fov = v[6] if v.size() > 6 else 50.0
		for i in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [a.get("out", "/tmp/cena"), k], 0.9)
		k += 1
	print("OK ", k, " fotos")
	OS.kill(OS.get_process_id())
