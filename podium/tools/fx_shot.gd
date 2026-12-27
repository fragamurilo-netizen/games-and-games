extends Node
## Fotos das partículas e dos pedaços de piso no meio do caminho, sem montar uma prova.
## bash tools/run.sh --foto fx_shot --out=/tmp/fx.jpg [--k=1.0 força] [--em=0.22 instante em segundos]


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Save.dry = true
	Sport.draw_anim = true
	Gfx.apply(Gfx.ALTA)
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	Stage.ground(w, "tartan", Vector2(30, 30))
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 32.0
	cam.look_at_from_position(Vector3(0, 1.5, 9.0), Vector3(0, 0.55, 0))
	cam.current = true
	var fx: Array = []
	for i in 4:
		var p := Fx.burst(w, ["poeira", "magnesio", "agua", "faisca"][i], 26)
		fx.append(p)
	var chao: Array = []
	for i in 4:
		var c := Impacto.new()
		w.add_child(c)
		c.monta(["grama", "terra", "areia", "quadra"][i])
		chao.append(c)
	for i in 3:
		await RenderingServer.frame_post_draw
	for i in 4:
		Fx.at(fx[i], Vector3(-3.0 + 2.0 * i, 0.05, -1.2))
		chao[i].solta(Vector3(-3.0 + 2.0 * i, 0, 1.4), Vector3(2, 0, 0), float(a.get("k", "1.0")))
	for i in roundi(float(a.get("em", "0.22")) * 60.0):
		for c: Impacto in chao:
			c._voa(1.0 / 60.0)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(str(a.get("out", "/tmp/fx.jpg")), 0.93)
	print("OK 1 foto")
	OS.kill(OS.get_process_id())
