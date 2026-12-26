extends Node
## Fotos de luz e piso sem prova (rápidas): bash tools/run.sh --foto luz_shot --o=ginasio --q=2 --out=/tmp/luz
## --o=ginasio (quadra coberta com bonecos), sol (quadra ao ar livre), areia (caixa de areia de perto), grama (gramado
## de perto e de longe). --cam=0|1|2 (0 alta de TV, 1 baixa de perto, 2 de cima, só no ginásio), --q=0..2, --decal (mancha
## de contato solta para conferir). Imprime ms por quadro e salva <out>_<o><cam>.jpg.
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var what := str(a.get("o", "ginasio"))
	var ci := int(a.get("cam", 0))
	Stage.quality = int(a.get("q", 2))
	Sport.draw_anim = true
	print("SOMBRA atlas ", get_viewport().positional_shadow_atlas_size)
	var w := Node3D.new()
	add_child(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 50
	var hw := 14.0
	var hd := 8.0
	match what:
		"ginasio", "sol":
			if what == "ginasio":
				Stage.sky(w, "interno", 40.0)
				Stage.ground(w, "madeira", Vector2(hw * 2 + 6, hd * 2 + 6))
				Stage.arena(w, hw + 3, hd + 3, 15, {"seat": Color("#2f6fd0"), "seat2": Color("#ff5a4e")})
			else:
				Stage.sky(w, str(a.get("ceu", "dia")), 35.0)
				Stage.ground(w, "mato", Vector2(300, 300), Vector3(0, -0.03, 0))
				Stage.ground(w, "quadra_azul", Vector2(hw * 2 + 6, hd * 2 + 6))
				Stage.stand(w, Vector3(hw + 3, 0, -hd - 4), Vector3(-hw - 3, 0, -hd - 4), 12, {"seed": 4})
			Stage.lines(w, [["l", -hw, -hd, hw, -hd], ["l", hw, -hd, hw, hd], ["l", hw, hd, -hw, hd], ["l", -hw, hd, -hw, -hd], ["l", 0.0, -hd, 0.0, hd], ["c", 0.0, 0.0, 1.8, 0.0, 360.0]], 0.05)
			_dummies(w)
			cam.position = [Vector3(0, 9.0, 21.0), Vector3(3.5, 1.4, 6.5), Vector3(1.6, 4.2, 3.4)][ci]
			cam.look_at([Vector3(0, 0, -1.0), Vector3(0, 0.9, 0.0), Vector3(0, 0, 0)][ci])
		"areia":
			Stage.sky(w, "dia", 35.0)
			Sand.make(w, Rect2(-4, -3, 8, 6), 0.0, 40.0, 120)
			_dummies(w, 0.4)
			cam.position = [Vector3(0, 3.2, 6.0), Vector3(1.2, 0.7, 2.2)][ci]
			cam.look_at([Vector3(0, 0, -0.5), Vector3(0, 0.0, 0.0)][ci])
		"grama":
			Stage.sky(w, "dia", 35.0)
			Stage.ground(w, "mato", Vector2(400, 400), Vector3(0, -0.03, 0))
			Stage.ground(w, "grama", Vector2(68, 105), Vector3.ZERO, {"gasto": [Vector4(0, -46, 9, 5), Vector4(0, 0, 8, 8)]})
			Stage.lines(w, [["l", -34.0, 0.0, 34.0, 0.0], ["c", 0.0, 0.0, 9.15, 0.0, 360.0], ["l", -9.0, -47.0, 9.0, -47.0]], 0.12, Color.WHITE, 0.014)
			_dummies(w, 0.6)
			cam.position = [Vector3(30, 18.0, 30.0), Vector3(2.0, 1.0, 4.0)][ci]
			cam.look_at([Vector3(0, 0, -12.0), Vector3(0, 0.1, -2.0)][ci])
	if a.has("decal"):
		var dc := Decal.new()
		dc.texture_albedo = Lights.blob()
		dc.texture_orm = Lights.blob_orm()
		dc.size = Vector3(1.2, 0.4, 1.2)
		w.add_child(dc)
		dc.position = Vector3(0.6, 0.02, 0.6)
	for i in int(a.get("espera", 6)):
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 4:
		await RenderingServer.frame_post_draw
	print("%s q%d cam%d: %.0f ms por quadro" % [what, Stage.quality, ci, (Time.get_ticks_usec() - t0) / 4000.0])
	get_viewport().get_texture().get_image().save_jpg("%s_%s%d.jpg" % [str(a.get("out", "/tmp/luz")), what, ci], 0.9)
	OS.kill(OS.get_process_id())


## Bonecos (cilindro de corpo, esfera de cabeça, pés) espalhados: mostram as sombras e o contato com o chão.
func _dummies(w: Node3D, s := 1.0) -> void:
	var b := Build.new()
	var pts := [Vector3(0, 0, 0), Vector3(-4, 0, -2), Vector3(5, 0, 2), Vector3(-9, 0, 3), Vector3(9, 0, -4), Vector3(2, 0, -5)]
	for p: Vector3 in pts:
		p *= s
		b.color(Color("#f2c400"), 0.6)
		b.cyl(p + Vector3(0, 0.85, 0), p + Vector3(0, 1.5, 0), 0.19, 12)
		b.color(Color("#1d2c5a"), 0.6)
		b.cyl(p + Vector3(-0.1, 0.08, 0), p + Vector3(-0.1, 0.85, 0), 0.07, 10)
		b.cyl(p + Vector3(0.1, 0.08, 0), p + Vector3(0.1, 0.85, 0), 0.07, 10)
		b.color(Color("#f4f4f4"), 0.5)
		b.box(p + Vector3(-0.1, 0.04, 0.05), Vector3(0.1, 0.08, 0.27))
		b.box(p + Vector3(0.1, 0.04, 0.05), Vector3(0.1, 0.08, 0.27))
		b.color(Color("#8a5a3c"), 0.6)
		b.ball(p + Vector3(0, 1.68, 0), 0.12, 12)
	b.color(Color("#d8602c"), 0.5)
	b.ball(Vector3(1.0, 0.12, 1.0) * s, 0.12, 16)
	w.add_child(b.node())
