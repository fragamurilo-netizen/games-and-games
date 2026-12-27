extends Node
## Fotos do entorno sozinho, sem prova nem atletas (um minuto em vez de cinco):
## bash tools/run.sh --foto paisagem_shot --cena=praia --ceu=dia --cams="x,y,z,ax,ay,az,fov;..." --out=/tmp/pai
## --cena=praia | estadio | ginasio. --espera=N quadros antes da primeira foto (a água precisa andar).
func _ready() -> void:
	var a := {"out": "/tmp/pai", "ceu": "dia", "cena": "praia", "sol": "40", "espera": "6", "cams": "0,7,19,0,0.5,-3,42"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.substr(s.find("=") + 1)
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))
	Sport.draw_anim = true
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, str(a["ceu"]), float(a["sol"]))
	match str(a["cena"]):
		"praia":
			Praia.make(w)
		"estadio":
			Venues.athletics(w, str(a["ceu"]))
		"ginasio":
			Stage.arena(w, 14, 18, 16)
	var c := Camera3D.new()
	add_child(c)
	c.far = 4000.0
	c.make_current()
	var k := 0
	for q in str(a["cams"]).split(";", false):
		var v := q.split_floats(",")
		c.global_position = Vector3(v[0], v[1], v[2])
		c.look_at(Vector3(v[3], v[4], v[5]))
		c.fov = v[6] if v.size() > 6 else 50.0
		for i in (int(a["espera"]) if k == 0 else 3):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [a["out"], k], 0.92)
		k += 1
	print("OK ", k, " fotos · ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " triângulos · ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " desenhos")
	OS.kill(OS.get_process_id())
