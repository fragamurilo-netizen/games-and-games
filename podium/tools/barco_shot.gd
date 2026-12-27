extends Node
## Foto dos barcos de competição fora da água: bash tools/run.sh --foto barco_shot [--out=/tmp/barcos.jpg]
## Uma linha por barco (skiff e caiaques; com --vela: monotipo, prancha, bote de apoio, lancha e boia), de frente, de lado, de cima e a cabine de perto.
func _ready() -> void:
	var out := "/tmp/barcos.jpg"
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--out="):
			out = q.substr(6)
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia", 20.0)
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	chao.mesh = pm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("#8d929c")
	chao.material_override = cm
	chao.position.y = -1.4
	w.add_child(chao)
	var nos: Array[Node3D] = [Barcos.skiff(Color("#0a8f4a"), Color("#ffd23d"), "BRA", 4), Barcos.caiaque(Color("#c8202c"), Color("#f4f4f4"), "GER", false, 5), Barcos.caiaque(Color("#1f4fc0"), Color("#f4f4f4"), "FRA", true)]
	if "--vela" in OS.get_cmdline_user_args():
		nos = [Veleiros.dinghy(Color("#0a8f4a"), Color("#ffd23d"), "BRA"), Veleiros.prancha(Color("#c8202c"), Color("#f4f4f4")), Veleiros.inflavel(Color("#ff6b57"), 2), Veleiros.comissao(), Veleiros.boia(Color("#ff7a1f"))]
	for i in nos.size():
		w.add_child(nos[i])
		nos[i].position = Vector3(i * 12.0, 0, 0)
	for s: float in ([1.0, -1.0] if nos.size() == 3 else []):
		var r := Barcos.remo(Color("#0a8f4a"), Color("#ffd23d"), s)
		nos[0].add_child(r)
		r.position = Vector3(0.8 * s, 0.375, -0.35)
		r.rotation.y = 0.0 if s > 0.0 else PI
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.make_current()
	var fotos: Array[Image] = []
	for i in nos.size():
		var L: float = ([8.2, 5.2, 3.5] if nos.size() == 3 else [4.2, 2.2, 5.4, 11.0, 3.0])[i]
		var o := nos[i].position
		var vis := [[Vector3(L * 0.42, 1.1, L * 0.62), Vector3(0, 0.15, L * 0.12), 40.0], [Vector3(-L * 1.15, 0.5, 0), Vector3(0, 0.2, 0), 46.0], [Vector3(1.3, 1.25, 1.25), Vector3(0, 0.2, 0.0), 40.0], [Vector3(-1.0, 0.75, -1.9), Vector3(0, 0.22, -0.2), 40.0]]
		if nos.size() > 3:
			vis = [[Vector3(L * 0.55, L * 0.32, L * 0.75), Vector3(0, L * 0.06, L * 0.05), 40.0], [Vector3(-L * 1.2, L * 0.16, 0), Vector3(0, L * 0.06, 0), 46.0], [Vector3(-L * 0.45, L * 0.42, -L * 0.6), Vector3(0, L * 0.05, -L * 0.08), 40.0], [Vector3(L * 0.35, -L * 0.25 if i == 1 else L * 0.55, L * 0.45), Vector3(0, 0, 0), 46.0]]
		for v: Array in vis:
			cam.fov = v[2]
			cam.look_at_from_position(o + (v[0] as Vector3), o + (v[1] as Vector3))
			for k in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			fotos.append(im)
	var z := fotos[0].get_size()
	var g := Image.create(z.x * 4, z.y * nos.size(), false, Image.FORMAT_RGB8)
	for i in fotos.size():
		g.blit_rect(fotos[i], Rect2i(Vector2i.ZERO, z), Vector2i((i % 4) * z.x, (i / 4) * z.y))
	g.save_jpg(out, 0.92)
	OS.kill(OS.get_process_id())
