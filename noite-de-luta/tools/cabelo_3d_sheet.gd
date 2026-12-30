extends SceneTree
## Cabeças de vários atletas gerados sob a luz da luta 3D, em três ângulos, para conferir cabelo, barba,
## sobrancelha e pele no mesmo enquadramento antes e depois de uma mudança. Uma coluna por atleta.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution 360x360 --script res://tools/cabelo_3d_sheet.gd -- --out=/tmp/cabelos.png [--n=6] [--semente=7] [--div=M77] [--qualidade=3] [--cams=frente,lado,nuca] [--suor=0.35] [--longe]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "IRL", "NGA", "JPN", "RUS", "MEX", "SWE", "FRA", "KOR"]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	# Parado, o modo econômico não redesenha e a foto sairia preta.
	OS.low_processor_usage_mode = false
	var size := DisplayServer.window_get_size()
	var cams := _arg("cams", "frente,lado,nuca").split(",")
	var count := int(_arg("n", "6"))
	var div := _arg("div", "M77")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "7"))
	var people: Array[Fighter] = []
	for i in count:
		people.append(FighterGenerator.make(w, div, 78.0, 0, false, LANDS[i % LANDS.size()]))
	var since := Time.get_ticks_msec()
	for f in people:
		HumanPortrait.ensure(f, w)
	while Time.get_ticks_msec() - since < 60000:
		await process_frame
		if people.all(func(f: Fighter) -> bool: return not HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty()):
			break
	print("retratos em %d ms" % (Time.get_ticks_msec() - since))
	var st := FightStage2D.new()
	st.setup(w, people[0], people[1 % count])
	st.size = size
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	st._process(1.0 / 60.0)
	view._process(1.0 / 60.0)
	view._hud.visible = false
	for f: Dictionary in view._figs + [view._ref_fig]:
		if f.has("root"):
			f.root.visible = false
	var sheet := Image.create(size.x * count, size.y * cams.size(), false, Image.FORMAT_RGB8)
	for i in count:
		RenderingServer.render_loop_enabled = false
		var rig := Studio._studio_rig(w, people[i], i % 2)
		rig.sheen = float(_arg("suor", "0.35"))
		var holder := Node3D.new()
		view._vp.add_child(holder)
		var body := Human3D.make(rig, holder)
		Studio._stand(body, rig, HumanLocks.make(rig, holder))
		body.damage([], 0)
		holder.rotation.y = -PI * 0.5 + 0.35
		var hs := rig.hair_shape
		print("%d %s | corte %s | topo %.2f lado %.2f degradê %s máquina %s cobertura %.2f cacho %s | barba %d %.2f | cor %s" % [i, people[i].display_name(), HumanLocks._cut(rig),
			float(hs.get("top", 0)), float(hs.get("side", 0)), hs.get("fd", 0), hs.get("buzz", false), float(hs.get("op", 1)), hs.get("curly", false), rig.beard_kind, rig.beard_length, rig.hair.to_html(false)])
		await process_frame
		var face := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD).origin
		var cam := view._cam
		cam.fov = 9.0 if not "--longe" in OS.get_cmdline_user_args() else 30.0
		RenderingServer.render_loop_enabled = true
		for row in cams.size():
			var ang: float = {"frente": 0.0, "lado": 1.25, "nuca": 2.6, "outro": -1.25}[cams[row]]
			cam.look_at_from_position(face + Vector3(sin(ang + 0.3) * 9.6, 1.0, cos(ang + 0.3) * 9.6), face + Vector3(0, 0.12, 0))
			if view._lens != null:
				view._lens.set_shader_parameter(&"focus_point", face)
			for k in 3:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, size.y * row))
		holder.queue_free()
	sheet.save_png(_arg("out", "/tmp/cabelos.png"))
	print("ok")
	quit()
