extends SceneTree
## Uma fileira por atleta: a foto de referência (se houver), o retrato 2D que as telas mostram e a cabeça 3D de
## frente, em três quartos e de perfil, na luz do estúdio da ficha. Serve para comparar antes e depois.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --path . --resolution 1600x1600 \
##   --script res://tools/retratos_2d_3d_sheet.gd -- --out=/tmp/r.png --nomes=alex-pereira,jon-jones [--cell=400] \
##   [--ficticio] [--fotos=PASTA] [--qualidade=1]
## `MUNDO=/caminho.bin` guarda o mundo sorteado para as próximas pranchas. As fotos ficam fora do projeto.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const ArenaLight := preload("res://scripts/ui/fight2d/arena_light.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")


class Catcher extends Control:
	var tex: Texture2D
	func _on_texture(t: Texture2D, _a: Variant = null, _b: Variant = null) -> void:
		tex = t


func _arg(name: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return other


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "1"))
	AppSettings.portrait_style = "realista"
	var fake := "--ficticio" in OS.get_cmdline_user_args() or Edition.store
	if fake:
		MirrorWorld.pending = true
	else:
		RealWorld.pending = true
	var kept := OS.get_environment("MUNDO")
	if kept != "" and fake:
		kept = kept.get_basename() + "_f.bin"
	var w: GameWorld
	if kept != "" and FileAccess.file_exists(kept):
		w = GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept)))
	else:
		w = WorldGenerator.generate(2027)
		if kept != "":
			FileAccess.open(kept, FileAccess.WRITE).store_buffer(var_to_bytes(w.to_dict(false)))
	var by := {}
	for f: Fighter in w.fighters.values():
		by[OwnStyle.key(f)] = f
	var names := _arg("nomes").split(",", false)
	var cell := int(_arg("cell", "400"))
	var photos := _arg("fotos")
	var cols := 5 if photos != "" else 4
	var sheet := Image.create(cols * cell, names.size() * cell, false, Image.FORMAT_RGB8)
	var portraits := root.get_node("Portraits")
	for n in names.size():
		var f: Fighter = by.get(names[n])
		if f == null:
			print("sem atleta ", names[n])
			continue
		var row: Array[Image] = []
		if photos != "":
			var path := photos.path_join(names[n] + ".png")
			row.append(Image.load_from_file(path) if FileAccess.file_exists(path) else Image.create(8, 8, false, Image.FORMAT_RGBA8))
		var spec: Dictionary = portraits.spec_of(w, f)
		var wait := Catcher.new()
		root.add_child(wait)
		var key: int = portraits.want(spec, 440, wait)
		var limit := Time.get_ticks_msec() + 60000
		while portraits.texture(key) == null and Time.get_ticks_msec() < limit:
			await process_frame
		var flat: Texture2D = portraits.texture(key)
		row.append(flat.get_image() if flat != null else Image.create(8, 8, false, Image.FORMAT_RGBA8))
		wait.queue_free()
		HumanPortrait.ensure(f, w)
		limit = Time.get_ticks_msec() + 60000
		while HumanPortrait.usable(f, w) and HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty() and Time.get_ticks_msec() < limit:
			await process_frame
		for angle: float in [0.0, 0.75, 1.5]:
			row.append(await _head(w, f, angle, cell))
		for i in row.size():
			var img := row[i]
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
			var back := Image.create(cell, cell, false, Image.FORMAT_RGBA8)
			back.fill(Color("#33373E"))
			back.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i.ZERO)
			back.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(back, Rect2i(0, 0, cell, cell), Vector2i(i * cell, n * cell))
		print(names[n], " · ", f.display_name(), " · 2D ", flat != null, " scan ", spec.get("scan", ""))
	sheet.save_png(_arg("out", "/tmp/r.png"))
	quit()


func _head(w: GameWorld, f: Fighter, angle: float, cell: int) -> Image:
	var level := Quality.current()
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(cell, cell) * 2
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var actor := Studio.build(w, f, vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	Studio.frame(cam, actor, angle, true)
	var env := ArenaLight.environment(level, Color("#8FB4E8"), Color("#C8CCD2"))
	env.ambient_light_energy = 0.23
	env.tonemap_exposure = 1.08
	env.glow_enabled = false
	cam.environment = env
	for l: Array in [[Vector3(3.6, 2.9, 0.38), "#FFF3E8", 1.68], [Vector3(0.3, 0.8, -3.0), "#DBEAFF", 0.49],
			[Vector3(-3.4, 1.2, 0.58), "#FFFFFF", 1.54], [Vector3(-1.5, 2.7, 3.1), "#F1F5FF", 1.12]]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.light_color = Color(String(l[1]))
		light.light_energy = l[2]
		light.look_at_from_position(l[0], Vector3.ZERO)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
