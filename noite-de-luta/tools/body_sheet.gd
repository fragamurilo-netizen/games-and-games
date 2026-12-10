extends SceneTree
## Corpos inteiros gerados como no jogo, uma categoria por coluna (mosca → pesado).
## xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --resolution 1500x900 --script res://tools/body_sheet.gd -- --out=/tmp/corpos.png [--fem] [--nations=BRA,RUS] [--h=380] [--divs=M57,M77]
## `--tt=3` põe tatuagem em todos (0 a 3 peças, como `look.tt`); `--seed=N` sorteia outros lutadores.

func _initialize() -> void:
	var out := "/tmp/corpos.png"
	var fem := false
	var nations := ["BRA", "USA"]
	var h := 380
	var only: Array = []
	var outfits: Array = []
	var tt := -1
	var seed_value := 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--fem":
			fem = true
		elif a.begins_with("--nations="):
			nations = Array(a.substr(10).split(","))
		elif a.begins_with("--h="):
			h = int(a.substr(4))
		elif a.begins_with("--divs="):
			only = Array(a.substr(7).split(","))
		elif a.begins_with("--tt="):
			tt = int(a.substr(5))
		elif a.begins_with("--seed="):
			seed_value = int(a.substr(7))
		elif a.begins_with("--outfits="):
			# A mesma pessoa com cada roupa de apresentação (Wardrobe.NAMES), uma por coluna.
			for o in a.substr(10).split(","):
				outfits.append(int(o))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#1A1B20")
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	var w := GameWorld.new()
	w.rng.seed = seed_value
	var divs := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"] if not fem else ["F52", "F57", "F61", "F66"]
	if not only.is_empty():
		divs = only
	var colw := int(h * 0.42)
	var cols := divs.size() if outfits.is_empty() else outfits.size()
	for r in nations.size():
		var first: Fighter = null
		for k in cols:
			var f: Fighter = first
			if f == null or outfits.is_empty():
				f = FighterGenerator.make(w, divs[k % divs.size()], w.rng.randf_range(58.0, 80.0), 0, false, String(nations[r]))
				first = f
			var v := BodyView.new()
			v.position = Vector2(6 + k * (colw + 6), 6 + r * (h + 40))
			v.size = Vector2(colw, h)
			v.face_seed = f.face_seed
			v.eth = f.eth
			v.age = w.age_of(f)
			v.look = f.look.duplicate()
			if not outfits.is_empty():
				v.look["outfit"] = int(outfits[k])
			if tt >= 0:
				v.look["tt"] = tt
			v.height_cm = f.height_cm
			v.reach_cm = f.reach_cm
			v.shorts = Color.from_hsv(w.rng.randf(), 0.7, 0.55)
			v.trim = Color("#F1F0EC")
			root.add_child(v)
			var l := Label.new()
			l.text = "%s %s %dcm\n%s ms%.1f bf%.2f tr%.1f" % [divs[k % divs.size()], f.short_name(), f.height_cm, Styles.short(f.base), float(f.look.get("ms", 0)), float(f.look.get("bf", 0)), float(f.look.get("tr", 0))]
			l.position = v.position + Vector2(0, h)
			l.add_theme_font_size_override(&"font_size", 10)
			root.add_child(l)
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
