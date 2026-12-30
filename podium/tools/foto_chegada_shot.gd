extends Node
## Roda o fim de uma prova de pista e fotografa a foto de chegada: bash tools/run.sh --foto foto_chegada_shot --ev=100m --out=/tmp/fc
## A tela principal fica desligada durante a gravação da fita, para caber no tempo de uma máquina sem placa de vídeo.
func _ready() -> void:
	var a := {"ev": "100m", "sd": "1", "out": "/tmp/fc"}
	for q in OS.get_cmdline_user_args():
		if "=" in q:
			a[q.get_slice("=", 0).trim_prefix("--")] = q.get_slice("=", 1)
	Gfx.apply(2)
	var ev := Roster.event(str(a["ev"]))
	Sport.draw_anim = true
	Cast.stub = false
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	s.setup(ev, Roster.make(ev, "BRA", int(a["sd"])), hud, int(a["sd"]) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	get_viewport().disable_3d = true
	var n := 0
	var f: FotoChegada = s.get("foto")
	while f != null and not f.pronta and n < 60 * 300:
		var perto := f.gravando
		if not perto and s.get("run") != null:
			for r: Dictionary in s.get("run"):
				perto = perto or float(r["s"]) > float(s.get("dist")) - 2.0
		Sport.draw_anim = perto
		Ctl.poll()
		s.step(1.0 / 60.0)
		n += 1
		if perto:
			await get_tree().process_frame
	print("fita ", f != null and f.pronta, " passos ", n)
	while s.phase != "fim" or s.pt < 1.2:
		Ctl.poll()
		s.step(1.0 / 60.0)
	get_viewport().disable_3d = false
	hud.al = 1.0
	for i in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(str(a["out"]) + ".jpg", 0.92)
	(f.get("_fita") as SubViewport).get_texture().get_image().save_png(str(a["out"]) + "_fita.png")
	print("OK")
	OS.kill(OS.get_process_id())
