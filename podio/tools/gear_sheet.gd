extends Node
## Folha de equipamentos de perto: bolas, raquetes e tacos, para conferir os detalhes. Salva /tmp/equip.jpg (--out=).
func _ready() -> void:
	var out := "/tmp/equip.jpg"
	var only := ""
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--out="):
			out = q.substr(6)
		if q.begins_with("--so="):
			only = q.substr(5)
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 20.0)
	var items: Array = []
	for k: String in Gear.BALLS:
		items.append([Gear.ball(k), float(Gear.BALLS[k][0]), k])
	items.append([Gear.oval(false), 0.14, "rugbi"])
	items.append([Gear.oval(true), 0.14, "flag"])
	if only == "pecas":
		items = []
		for g: String in ["pistola", "carabina", "skeet"]:
			var n0 := Gear.gun(g)
			n0.rotation_degrees = Vector3(0, -90, 0)
			n0.position = Vector3(0.10 if g == "pistola" else 0.25, 0, 0)
			items.append([n0, 0.19 if g == "pistola" else 0.50, g])
		for k in 3:
			var n1 := Gear.club(k)
			n1.rotation_degrees = Vector3(0, -90, 0)
			n1.position = Vector3(0.9, 0, 0)
			items.append([n1, 0.16, "taco%d" % k])
		for r: String in ["tenis", "badminton", "squash"]:
			var n2 := Gear.racket(r, Color("#ff5a4e"))
			n2.position = Vector3(0, -0.3, 0)
			items.append([n2, 0.36, r])
		items.append([Gear.boxing_glove(Color("#d8303a"), 1.0), 0.13, "luva_e"])
		items.append([Gear.boxing_glove(Color("#2a5ad0"), -1.0), 0.13, "luva_d"])
		only = ""
	if only != "":
		items = items.filter(func(e: Array) -> bool: return str(e[2]) in only.split(","))
	var n := items.size()
	var cols := mini(n, 6)
	var rows := int(ceil(n / float(cols)))
	for i in n:
		var holder := Node3D.new()
		w.add_child(holder)
		var nd: Node3D = items[i][0]
		holder.add_child(nd)
		var sc := 0.11 / float(items[i][1])
		holder.scale = Vector3.ONE * sc
		holder.position = Vector3((i % cols - (cols - 1) * 0.5) * 0.30, 1.0 + (rows - 1) * 0.15 - (i / cols) * 0.30, 0)
		holder.rotation_degrees = Vector3(-18, 28, 0) if items[i][2] in Gear.BALLS or str(items[i][2]) in ["rugbi", "flag"] else Vector3(-8, 20, 0)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.0, 3.2)
	cam.fov = 2.0 * rad_to_deg(atan(maxf(rows * 0.30 * 0.5 + 0.03, cols * 0.30 * 0.5 * 9.0 / 16.0 + 0.02) / 3.2))
	for i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(out, 0.92)
	OS.kill(OS.get_process_id())
