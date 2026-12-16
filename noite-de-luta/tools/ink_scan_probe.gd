extends SceneTree
## Tatuagens pela foto de corpo inteiro (3.27): mostra as regiões achadas e o que cada uma tem.
## godot --headless --path . --script res://tools/ink_scan_probe.gd -- --fotos=/tmp/fotos [--out=/tmp/regioes]
func _initialize() -> void:
	var folder := "/tmp/fotos"
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			folder = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	InkScan.debug = false
	var dirs := DirAccess.get_directories_at(folder)
	dirs.sort()
	for key: String in dirs:
		for file: String in DirAccess.get_files_at(folder.path_join(key)):
			if not file.contains("stance"):
				continue
			var img := Image.load_from_file(folder.path_join(key).path_join(file))
			if img == null:
				continue
			var t := Time.get_ticks_msec()
			var report := {}
			var ink := InkScan.ink_from(img, 1234, 28, false, {}, report)
			var line := ""
			for slot: String in report:
				var r: Dictionary = report[slot]
				if slot == "corpo":
					line = " CORPO %.3f" % r.frac + line
					continue
				line += " %s[c%.2f a%.2f t%.2f%s]" % [slot, r.get("cerco", 0.0), r.get("area", 0.0), r.tinta, (" " + String(r.m)) if r.has("m") else ""]
			print("%s (%d ms): %s\n   %s" % [key, Time.get_ticks_msec() - t, JSON.stringify(ink), line])
			if out != "":
				var zones := InkScan.zones(img)
				var dbg := img.duplicate() as Image
				dbg.convert(Image.FORMAT_RGBA8)
				for slot: String in zones:
					var z: Rect2 = zones[slot]
					var r := Rect2i(Rect2(z.position * Vector2(img.get_size()), z.size * Vector2(img.get_size())))
					var col := Color.GREEN if ink.has(slot) or (slot.begins_with("pec") and ink.has("chest")) else Color.RED
					for x in range(r.position.x, r.end.x):
						for d in 3:
							dbg.set_pixel(clampi(x, 0, img.get_width() - 1), clampi(r.position.y + d, 0, img.get_height() - 1), col)
							dbg.set_pixel(clampi(x, 0, img.get_width() - 1), clampi(r.end.y - d, 0, img.get_height() - 1), col)
					for y in range(r.position.y, r.end.y):
						for d in 3:
							dbg.set_pixel(clampi(r.position.x + d, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1), col)
							dbg.set_pixel(clampi(r.end.x - d, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1), col)
				dbg.save_png(out.path_join(key + ".png"))
	quit()
