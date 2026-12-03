extends SceneTree
## Identidades fictícias persistidas. Cada página junta dez retratos às respectivas pesagens.
## DISPLAY=:17 godot --resolution 1800x1000 --script tools/identity_gallery.gd -- --out=build/galeria --catalog
var directory := "build/galeria"
var catalog := false
var roster_path := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			directory = a.substr(6)
		catalog = catalog or a == "--catalog"
		if a.begins_with("--roster="):
			roster_path = a.substr(9)
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 267317
	var roster: Array = []
	var nations := ["BRA", "USA", "NGA", "JPN", "THA", "IND", "RUS", "MEX", "CHN", "GBR", "FRA", "KOR"]
	var male := ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120"]
	var female := ["F52", "F57", "F61", "F66"]
	for i in (60 if roster_path.is_empty() else 0):
		var divs: Array = male if i < 30 else female
		var f := FighterGenerator.make(w, divs[i % divs.size()], 65.0, 18 + (i * 7) % 49, false, nations[i % nations.size()])
		if catalog:
			var styles := [11, 0, 236, 4, 237, 238, 239, 17, 26, 16, 19, 8, 5, 6, 7, 13, 9, 21, 15, 20, 22, 23, 24, 25, 27, 29, 30, 32, 35, 37]
			var women := [142, 20, 8, 19, 5, 6, 7, 13, 29, 9, 22, 66, 21, 32, 27]
			f.look["hs"] = styles[i % styles.size()] if i < 30 else women[(i - 30) % women.size()]
			if i < 30:
				f.look["bd"] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 26, 36, 78, 112][i % 15]
			f.look["an_volume"] = (i % 5 - 2) / 2.0
		w.fighters[f.id] = f
		roster.append(f.to_dict())
	if not roster_path.is_empty():
		roster = JSON.parse_string(FileAccess.get_file_as_string(roster_path))
	FileAccess.open(directory + "/roster.json", FileAccess.WRITE).store_string(JSON.stringify(roster, "\t"))
	for page in ceili(roster.size()/10.0):
		var canvas := Control.new()
		root.add_child(canvas)
		var bg := ColorRect.new()
		bg.color = Color("101116")
		bg.size = Vector2(1800, 1000)
		canvas.add_child(bg)
		for slot in 10:
			var idx := page * 10 + slot
			if idx>=roster.size():
				break
			var f := Fighter.from_dict(roster[idx])
			var origin := Vector2((slot % 5) * 360, (slot / 5) * 500)
			var v := PortraitView.new()
			v.position = origin + Vector2(4, 46)
			v.size = Vector2(220, 220)
			var kit := Wardrobe.fight_kit(w,f)
			v.gear_color = kit.color
			v.gear_trim = kit.trim
			v.set_face(f.face_seed, f.eth, w.age_of(f), f.look)
			canvas.add_child(v)
			var body := BodyView.new()
			body.position = origin + Vector2(208, 44)
			body.size = Vector2(152, 416)
			body.set_fighter(w, f)
			body.ref_cm = 208
			canvas.add_child(body)
			var label := Label.new()
			label.position = origin + Vector2(8, 12)
			label.text = "%02d  %s" % [int(roster[idx].get("reference",idx+1)), f.short_name()]
			label.add_theme_font_size_override("font_size", 18)
			canvas.add_child(label)
			var meta := Label.new()
			meta.position = origin + Vector2(8, 280)
			meta.text = "%s · %s\n%d anos · %d cm\n%d cm envergadura\n%.1f kg habitual" % [f.nation, f.division, w.age_of(f), f.height_cm, f.reach_cm, f.natural_kg]
			meta.add_theme_font_size_override("font_size", 15)
			meta.modulate = Color("c4c5cc")
			canvas.add_child(meta)
		await process_frame
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png(directory + "/%02d.png" % (page + 1))
		canvas.queue_free()
		await process_frame
	print("GALERIA ",roster.size()," — ", directory)
	quit()
