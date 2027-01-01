extends SceneTree
## Cabeças de vários atletas gerados sob a luz da luta 3D, em três ângulos, para conferir cabelo, barba,
## sobrancelha e pele no mesmo enquadramento antes e depois de uma mudança. Uma coluna por atleta.
## xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution 360x360 --script res://tools/cabelo_3d_sheet.gd -- --out=/tmp/cabelos.png [--n=6] [--semente=7] [--div=M77] [--qualidade=3] [--cams=frente,lado,nuca] [--suor=0.35] [--reais=a,b] [--longe] [--retrato] [--reto] [--zoom=1 --abaixo=0.1]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "IRL", "NGA", "JPN", "RUS", "MEX", "SWE", "FRA", "KOR"]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _hex(p: Dictionary, key: String) -> String:
	return (p[key] as Color).to_html(false) if p.has(key) else "-"


func _portrait(f: Fighter, w: GameWorld, size: Vector2i) -> Image:
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var recipe: Dictionary = studio.recipe(load("res://scripts/autoload/portraits.gd").spec_of(w, f))
	recipe["ink_mask"] = studio.ink_for(recipe)
	recipe["mesh"] = studio.mesh_of(recipe)
	var vp := SubViewport.new()
	vp.size = Vector2i.ONE * 640
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(studio.draw_at(640, recipe, studio.load_pages(f.is_female(), recipe, 640)))
	for k in 3:
		await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	out.convert(Image.FORMAT_RGB8)
	out.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return out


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
	var real := _arg("reais", "").split(",", false)
	if real.is_empty():
		for i in count:
			people.append(FighterGenerator.make(w, div, 78.0, 0, false, LANDS[i % LANDS.size()]))
	else:
		# Atletas do elenco real pelo apelido da ficha: `--reais=islam-makhachev,ilia-topuria`.
		RealWorld.pending = true
		w = WorldGenerator.generate(2027)
		for slug in real:
			for f: Fighter in w.fighters.values():
				if RealPhotos.eligible(f, w) and RealPhotos.slug(f.first, f.last) == slug:
					people.append(f)
					break
		count = people.size()
	var since := Time.get_ticks_msec()
	for f in people:
		HumanPortrait.ensure(f, w)
	while Time.get_ticks_msec() - since < (60000 if real.is_empty() else 2500):
		await process_frame
		if people.all(func(f: Fighter) -> bool: return not HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty()):
			break
	print("retratos em %d ms" % (Time.get_ticks_msec() - since))
	var faces: Array[Image] = []
	if "--retrato" in OS.get_cmdline_user_args():
		# O retrato da mesma pessoa na primeira linha: é contra ele que cabelo, barba e pele são conferidos.
		for f in people:
			faces.append(await _portrait(f, w, size))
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
	var head_row := int(not faces.is_empty())
	var sheet := Image.create(size.x * count, size.y * (cams.size() + head_row), false, Image.FORMAT_RGB8)
	for i in faces.size():
		sheet.blit_rect(faces[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, 0))
	for i in count:
		RenderingServer.render_loop_enabled = false
		var rig := Studio._studio_rig(w, people[i], i % 2)
		rig.sheen = float(_arg("suor", "0.35"))
		var holder := Node3D.new()
		view._vp.add_child(holder)
		var body := Human3D.make(rig, holder)
		Studio._stand(body, rig, HumanLocks.make(rig, holder))
		body.damage([], 0)
		var paint := _arg("tinta", "").split(",", false)
		if not paint.is_empty():
			# Cor de prova no lugar da cor do atleta: mede quanto a luz da arena muda o tom do fio.
			for m: ShaderMaterial in body.hair_mats:
				m.set_shader_parameter("tint", Color(paint[i % paint.size()]))
				m.set_shader_parameter("photo_root", 0.0)
		holder.rotation.y = -PI * 0.5 + 0.35
		var hs := rig.hair_shape
		print("%d %s | corte %s | topo %.2f lado %.2f degradê %s máquina %s cobertura %.2f cacho %s | barba %d %.2f | cor %s" % [i, people[i].display_name(), HumanLocks._cut(rig),
			float(hs.get("top", 0)), float(hs.get("side", 0)), hs.get("fd", 0), hs.get("buzz", false), float(hs.get("op", 1)), hs.get("curly", false), rig.beard_kind, rig.beard_length, rig.hair.to_html(false)])
		var seen := HumanPortrait.pack(String(rig.face.get("portrait_key", "")))
		print("   corte da foto %s | cabelo %s claro %s barba %s clara %s | fio no 3D %s" % [Rig2D.PhotoHair.cut(people[i]), _hex(seen, "cabelo"), _hex(seen, "fio_claro"), _hex(seen, "barba"), _hex(seen, "barba_clara"),
			body.hair_mats.map(func(m: ShaderMaterial) -> String: return (m.get_shader_parameter("tint") as Color).to_html(false))])
		await process_frame
		var pose := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD)
		var face := pose.origin
		var straight := "--reto" in OS.get_cmdline_user_args()
		var cam := view._cam
		cam.fov = (9.0 if not "--longe" in OS.get_cmdline_user_args() else 30.0) / float(_arg("zoom", "1"))
		RenderingServer.render_loop_enabled = true
		for row in cams.size():
			var ang: float = {"frente": 0.0, "lado": 1.25, "nuca": 2.6, "outro": -1.25}[cams[row]]
			if straight:
				# Na altura dos olhos e no eixo da cabeça, como na foto do retrato: é o quadro em que o rosto se compara.
				var b := pose.basis.orthonormalized()
				var eyes := face + b.y * 0.36
				cam.look_at_from_position(eyes + (b.x * cos(ang) + b.z * sin(ang)) * 9.6, eyes - b.y * float(_arg("abaixo", "0.10")), b.y)
			else:
				cam.look_at_from_position(face + Vector3(sin(ang + 0.3) * 9.6, 1.0, cos(ang + 0.3) * 9.6), face + Vector3(0, 0.12, 0))
			if view._lens != null:
				view._lens.set_shader_parameter(&"focus_point", face)
			for k in 3:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i(size.x * i, size.y * (row + head_row)))
		holder.queue_free()
	sheet.save_png(_arg("out", "/tmp/cabelos.png"))
	print("ok")
	quit()
