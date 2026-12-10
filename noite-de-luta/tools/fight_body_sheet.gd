extends SceneTree
## Folha de lutadores da luta 2D (Rig2D.from_fighter) em pé, grandes, lado a lado: para conferir
## cabelo, pele, sombras, calção e pés de perto. Países variados, homens ou mulheres.
## xvfb-run -a godot --path . --resolution 1800x900 --script res://tools/fight_body_sheet.gd -- --out=/tmp/bs.png [--n=6] [--seed=1] [--fem] [--head]
## --head: só do peito para cima, bem perto (cabelo e rosto). --feet: das canelas para baixo, bem perto
## (pé de base, pé de trás na ponta, pé no ar).

class Sheet extends Control:
	var rigs: Array = []
	var head := false
	var feet := false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#24262D"))
		var n := rigs.size()
		var U := size.y / (3.2 if head else (4.5 if feet else 10.5))
		for i in n:
			var g: Rig2D = rigs[i]
			var x := size.x * (float(i) + 0.5) / float(n)
			var y := size.y * 0.95 + (U * 4.9 if head else 0.0)
			if feet:
				draw_rect(Rect2(0, size.y * 0.9, size.x, size.y * 0.1), Color("#C9C6BE"))
				y = size.y * 0.9
			g.draw(self, x, y, U)


func _initialize() -> void:
	var out := "/tmp/bs.png"
	var n := 6
	var seed_v := 1
	var fem := false
	var head := false
	var feet := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a == "--fem":
			fem = true
		elif a == "--head":
			head = true
		elif a == "--feet":
			feet = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var sh := Sheet.new()
	sh.head = head
	sh.feet = feet
	sh.size = Vector2(root.get_visible_rect().size)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var nats := ["BRA", "USA", "NGA", "RUS", "JPN", "MEX", "IRL", "DAG", "KOR", "SWE"]
	for i in n:
		var f := FighterGenerator.make(w, "F57" if fem else "M77", 70.0, 0, false, String(nats[(i + seed_v) % nats.size()]))
		var g := Rig2D.from_fighter(w, f, 1.0 if i % 2 == 0 else -1.0)
		if feet:
			# Base, ponta de pé atrás (calcanhar no ar), pé no ar, pé na ponta esticado (chute).
			g.pose = g.stance()
			match i % 3:
				1:
					g.pose.merge({"nl_h": -40.0, "nl_k": 25.0, "fl_h": 20.0, "fl_k": 10.0}, true)
				2:
					g.pose.merge({"nl_h": 60.0, "nl_k": 70.0, "y": 0.6}, true)
		sh.rigs.append(g)
	root.add_child(sh)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("ok ", out)
	quit()
