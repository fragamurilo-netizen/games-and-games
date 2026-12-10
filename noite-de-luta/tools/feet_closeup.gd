extends SceneTree
## Pés de perto (Rig2D): lutador 0 e 1 em base (um virado para cada lado), 2 com a perna de trás
## esticada. Use --sel=N para desenhar só um, centralizado, e recorte a parte de baixo.
## xvfb-run -a -s "-screen 0 1900x1000x24" godot --path . --resolution 1800x900 --script res://tools/feet_closeup.gd -- \
##   --out=/tmp/pes.png --u=380 --sel=0 [--seed=2]

class Sheet extends Control:
	var rigs: Array = []
	var U := 200.0
	var sel := -1
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#3A3D45"))
		draw_rect(Rect2(0, size.y * 0.86, size.x, size.y * 0.14), Color("#D9D4C8"))
		for i in rigs.size():
			if sel >= 0 and i != sel:
				continue
			var g: Rig2D = rigs[i]
			var x := size.x * 0.5 if sel >= 0 else size.x * (float(i) + 0.5) / float(rigs.size())
			g.draw(self, x, size.y * 0.86, U)


func _initialize() -> void:
	var out := "/tmp/feet.png"
	var seed_v := 2
	var u := 200.0
	var sh_sel := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--sel="):
			sh_sel = int(a.substr(6))
		elif a.begins_with("--u="):
			u = float(a.substr(4))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var sh := Sheet.new()
	sh.U = u
	sh.sel = sh_sel
	sh.size = Vector2(root.get_visible_rect().size)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var nats := ["BRA", "NGA", "JPN", "RUS"]
	for i in 3:
		var f := FighterGenerator.make(w, "M77", 70.0, 0, false, String(nats[(i + seed_v) % nats.size()]))
		var g := Rig2D.from_fighter(w, f, 1.0 if i != 1 else -1.0)
		g.pose = g.stance()
		g.pose.merge({"nl_h": 18.0, "nl_k": 4.0, "fl_h": -16.0, "fl_k": 4.0, "crouch": 0.0}, true)
		if i == 2:
			g.pose.merge({"nl_h": 14.0, "nl_k": 2.0, "fl_h": -34.0, "fl_k": 4.0}, true)
		sh.rigs.append(g)
	root.add_child(sh)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
