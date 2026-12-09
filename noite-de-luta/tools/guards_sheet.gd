extends SceneTree
## Uma guarda de cada escola lado a lado (Rig2D), parada e com a vida do palco desligada, para
## comparar as silhuetas: cada estilo precisa ser reconhecível só pela postura.
## xvfb-run -a -s "-screen 0 1700x1000x24" godot --path . --resolution 1600x900 --script res://tools/guards_sheet.gd -- --out=/tmp/guardas.png [--fem]

const BASES := ["mma", "boxe", "muay_thai", "kickboxing", "dutch_kb", "kyokushin", "karate", "taekwondo", "capoeira", "wrestling", "greco", "judo", "sambo", "bjj"]


class Sheet extends Control:
	var rigs: Array = []
	var labels: Array = []
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1600, 900), Color("#5E6168"))
		for row in 2:
			draw_rect(Rect2(0, 420 + row * 440, 1600, 20), Color("#C9C6BE"))
		for it: Array in rigs:
			(it[0] as Rig2D).draw(self, float(it[1]), float(it[2]), float(it[3]))
		for l: Array in labels:
			draw_string(ThemeDB.fallback_font, l[0], l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _initialize() -> void:
	var out := "/tmp/guardas.png"
	var fem := false
	var bases: Array = BASES
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--fem":
			fem = true
		elif a == "--novas":
			# As escolas da 1.26.0.
			bases = ["lethwei", "kudo", "kenpo", "shootfighting", "shuai_jiao", "kushti", "bokh", "sumo"]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 33
	var sh := Sheet.new()
	sh.size = Vector2(1600, 900)
	for i in bases.size():
		var f := FighterGenerator.make(w, "F57" if fem else "M77", 72.0, 27, false, "BRA")
		f.base = String(bases[i])
		f.base2 = String(bases[i])
		f.southpaw = false
		var r := Rig2D.from_fighter(w, f, 1.0)
		var col := i % 7
		var row := i / 7
		var x := 110.0 + col * 225.0
		var y := 425.0 + row * 440.0
		sh.rigs.append([r, x, y, 26.0])
		sh.labels.append([Vector2(x - 70.0, y - 370.0), "%s (%s)" % [bases[i], r.guard]])
	root.add_child(sh)
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
