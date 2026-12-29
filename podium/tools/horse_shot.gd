extends Node
## Fotos do cavalo: --gait=trote --v=3.6 (várias fases numa imagem) ou --salto. Destino opcional em --out=caminho.jpg.
func _ready() -> void:
	var out := ""
	var gt := "parado"
	var v := 0.0
	var jump := false
	var coat := "castanho"
	var nr := false
	var az := 90.0
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--out="):
			out = q.substr(6)
		if q.begins_with("--gait="):
			gt = q.substr(7)
		if q.begins_with("--v="):
			v = float(q.substr(4))
		if q == "--salto":
			jump = true
		if q.begins_with("--pelo="):
			coat = q.substr(7)
		if q.begins_with("--az="):
			az = float(q.substr(5))
		if q == "--so":
			nr = true
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 40.0)
	Stage.ground(w, "areia", Vector2(80, 80))
	var ev := Roster.event("100m").duplicate()
	var n := 6
	for i in n:
		var h := Horse.create(coat, 3, Color("#f2f2ee"), Color("#1c3a78"))
		w.add_child(h)
		h.position = Vector3(((i % 3) - 1) * 3.0, 0, -(i / 3) * 3.6)
		h.rotation_degrees.y = az
		h.gait_to(gt, 0.0)
		h.v = v
		if gt in ["passage", "piaffe"]:
			h.coll = 1.0
		h.step(0.001)
		h.ph = i / float(n)
		var mode := 1.0 if gt.begins_with("galope") or jump else 0.0
		var fold := 0.0
		if jump:
			h.ph = 0.4
			h.ju = [-0.08, 0.12, 0.38, 0.62, 0.86, 1.05][i]
			h.jh = maxf(0.0, 4.0 * 1.0 * h.ju * (1.0 - h.ju))
			fold = sin(PI * clampf(h.ju, 0, 1))
		h.step(0.0)
		if not nr:
			var a := Cast.make(Roster.make(ev, ["BRA", "GBR", "GER"][i % 3], i + 3)[0], "hipismo")
			h.add_child(a)
			Gear.helmet(a, "hipismo", Color("#15151c"))
			for k in 3:
				h.ride(a, mode, fold)
				a.advance(0.05)
			h.ride(a, mode, fold)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 3.2, 9.5)
	cam.fov = 44
	cam.look_at(Vector3(0, 1.1, -1.2))
	for i in 10:
		await get_tree().process_frame
	if out.is_empty():
		out = "/tmp/cavalo_%s.jpg" % ("salto" if jump else gt)
	var err := get_viewport().get_texture().get_image().save_jpg(out, 0.95)
	get_tree().quit(0 if err == OK else 1)
