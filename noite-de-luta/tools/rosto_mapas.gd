extends SceneTree
## Despeja em PNG os mapas do rosto (pele, barba e cabelo) lidos do retrato de cada atleta.
## xvfb-run -a godot --audio-driver Dummy --path . --script res://tools/rosto_mapas.gd -- --semente=4 --n=2 --out=/tmp/mapas
const LANDS := ["BRA", "USA", "IRL", "NGA", "JPN", "RUS", "MEX", "SWE", "FRA", "KOR"]
func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d
func _initialize() -> void:
	OS.low_processor_usage_mode = false
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "7"))
	var out := _arg("out", OS.get_temp_dir().path_join("mapas"))
	DirAccess.make_dir_recursive_absolute(out)
	var fem := "--fem" in OS.get_cmdline_user_args()
	for i in int(_arg("n", "4")):
		var f := FighterGenerator.make(w, _arg("div", "M77"), 74.0, 0, false, LANDS[i % LANDS.size()])
		HumanPortrait.ensure(f, w)
		var t := Time.get_ticks_msec()
		while HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty() and Time.get_ticks_msec() - t < 30000:
			await process_frame
		var p := HumanPortrait.pack(HumanPortrait.key_of(f, w))
		if p.is_empty():
			print("sem retrato ", f.display_name()); continue
		print("%d %s tom %s cabelo %s barba %s fios %.3f raio %s" % [i, f.display_name(), p.tom.to_html(false), p.get("cabelo", Color.BLACK).to_html(false), p.get("barba", Color.BLACK).to_html(false), p.get("fios", 0.0), ""])
		var m: Image = (p.mapa as Texture2D).get_image()
		m.clear_mipmaps(); m.convert(Image.FORMAT_RGBA8); m.save_png(out + "/%s_%d_mapa.png" % [_arg("semente", "7"), i])
		var h: Image = (p.pelo as Texture2D).get_image()
		h.clear_mipmaps(); h.convert(Image.FORMAT_RGB8); h.save_png(out + "/%s_%d_pelo.png" % [_arg("semente", "7"), i])
		if p.has("cor_fios"):
			var c: Image = (p.cor_fios as Texture2D).get_image()
			c.clear_mipmaps(); c.convert(Image.FORMAT_RGBA8); c.save_png(out + "/%s_%d_fios.png" % [_arg("semente", "7"), i])
		print(p.keys())
		var reach: PackedFloat32Array = p.get("raio", PackedFloat32Array())
		var line := ""
		for k in range(0, reach.size(), 8): line += "%.2f " % reach[k]
		print("   raio ", line, " queda ", p.get("queda"), " franja ", (p.franja as PackedFloat32Array).slice(8, 32))
	quit()
