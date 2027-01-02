extends SceneTree
## O rosto 3D por cima do retrato da mesma pessoa, no mesmo enquadramento e com a mesma luz de estúdio. Linhas: retrato,
## 3D e os dois misturados. Imprime quanto cada parte do rosto erra, em milímetros, pelos 468 pontos que os dois têm.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --audio-driver Dummy --path . --resolution 640x640 --script res://tools/rosto_confere.gd -- --out=/tmp/rostos.png [--n=4] [--semente=7] [--div=M77] [--so=0,2] [--qualidade=3] [--luz=estudio|frente|arena] [--suor=0] [--giro=graus]
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const LANDS := ["BRA", "USA", "IRL", "NGA", "JPN", "RUS", "MEX", "SWE", "FRA", "KOR"]
const SIDE := 640
const PARTS := {
	"testa": [10, 338, 297, 332, 284, 251, 21, 54, 103, 67, 109, 151, 9],
	"sobrancelha": [70, 63, 105, 66, 107, 300, 293, 334, 296, 336],
	"olho": [33, 133, 160, 144, 158, 153, 263, 362, 387, 373, 385, 380],
	"nariz": [1, 2, 98, 327, 4, 5, 48, 278, 168, 6],
	"boca": [61, 291, 0, 17, 13, 14, 40, 270, 91, 321],
	"maçã": [234, 454, 116, 345, 123, 352, 93, 323, 50, 280],
	"mandíbula": [132, 361, 58, 288, 172, 397, 136, 365, 150, 379, 149, 378, 176, 400, 148, 377, 152],
}


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i.ONE * SIDE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	var w := GameWorld.new()
	w.rng.seed = int(_arg("semente", "7"))
	var count := int(_arg("n", "4"))
	var people: Array[Fighter] = []
	for i in count:
		people.append(FighterGenerator.make(w, _arg("div", "M77"), 78.0, 0, false, LANDS[i % LANDS.size()]))
	var only := _arg("so", "")
	if only != "":
		var few: Array[Fighter] = []
		for k in only.split(","):
			few.append(people[int(k)])
		people = few
	var named := _arg("gente", "")
	if named != "":
		# Pessoas do banco escolhidas pelo nome (g0000), cada uma vestida como o jogo faz ao criar o atleta.
		people.clear()
		var cast: Script = load("res://scripts/generation/person_cast.gd")
		cast.People.ready()
		for tag in named.split(","):
			for i in cast.People.people.size():
				var who: Dictionary = cast.People.people[i]
				if String(who.id) != tag:
					continue
				var f := FighterGenerator.make(w, "F57" if bool(who.fem) else "M77", 78.0, 0, false, String(who.nat))
				f.eth = int(who.eth)
				f.look[cast.FIELD] = cast.pack(i, false)
				cast.dress(f, FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look), i)
				people.append(f)
	# A leitura do retrato desenha numa janela escondida: só ela precisa do laço de desenho ligado.
	RenderingServer.render_loop_enabled = true
	for f in people:
		HumanPortrait.ensure(f, w)
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - since < 90000 and not people.all(func(f: Fighter) -> bool: return not HumanPortrait.pack(HumanPortrait.key_of(f, w)).is_empty()):
		await process_frame
	var studio: Script = load("res://scripts/generation/studio_portrait.gd")
	var stage: Node = root
	var cam: Camera3D
	if _arg("luz", "estudio") == "arena":
		# A luz da jaula de verdade, sem ninguém nela: é aqui que se acerta a cor da pele e do fio contra o retrato.
		var st := FightStage2D.new()
		st.setup(w, people[0], people[1 % people.size()])
		st.size = Vector2.ONE * SIDE
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view.size = Vector2.ONE * SIDE
		root.add_child(view)
		await process_frame
		st.set_process(false)
		view.set_process(false)
		st._process(1.0 / 60.0)
		view._process(1.0 / 60.0)
		view._hud.visible = false
		for fig: Dictionary in view._figs + [view._ref_fig]:
			if fig.has("root"):
				fig.root.visible = false
		if view._lens != null:
			view._lens.set_shader_parameter(&"focus_point", Vector3(0, 8, 0))
		stage = view._vp
		cam = view._cam
	else:
		_lights(_arg("luz", "estudio"))
		cam = Camera3D.new()
		root.add_child(cam)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var d := HumanData.get_one()
	var sheet := Image.create(SIDE * people.size(), SIDE * 3, false, Image.FORMAT_RGB8)
	for i in people.size():
		var f := people[i]
		var recipe: Dictionary = studio.recipe(load("res://scripts/autoload/portraits.gd").spec_of(w, f))
		recipe["ink_mask"] = studio.ink_for(recipe)
		recipe["mesh"] = studio.mesh_of(recipe)
		var photo := await _photo(studio, recipe, f)
		var mesh: PackedVector2Array = recipe.mesh
		var spot := func(id: int) -> Vector2:
			var q := mesh[id] / 1024.0
			return Vector2(0.5 + (q.x - 0.5) * studio.FRAMING.x, studio.FRAMING.y + q.y * studio.FRAMING.x) * SIDE
		var a: Vector2 = spot.call(468)
		var b: Vector2 = spot.call(473)
		var rig := Studio._studio_rig(w, f, 0)
		rig.sheen = float(_arg("suor", "0"))
		var holder := Node3D.new()
		stage.add_child(holder)
		if stage != root:
			holder.rotation.y = -PI * 0.5 + 0.35
		var body := Human3D.make(rig, holder)
		Studio._stand(body, rig, HumanLocks.make(rig, holder))
		body.damage([], 0)
		await process_frame
		var pose := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD)
		var rest: Vector3 = body.rest_pos[Human3D.B_HEAD]
		var at := func(p: Vector3) -> Vector3: return pose * (p - rest)
		# A câmera fica onde a do retrato estava: a mesma conta que o jogo usa para vestir a malha no desenho.
		var m := HumanScan._load_mesh()
		var on := HumanScan._on(m, body.shape_pos)
		for k in on.size():
			on[k] /= body.unit
		var eye: Vector3 = (body.rest_pos[Human3D.B_EYE] + body.rest_pos[Human3D.B_EYE + 1]) * 0.5 / body.unit
		var goal := HumanPortrait.ruled(mesh)
		var v := HumanPortrait.pose_in(on, eye, goal)
		var turn := HumanPortrait._turn(v)
		var iod := a.distance_to(b)
		var focal := v[3] * iod
		var near := 0.5
		var want := (a + b) * 0.5 + Vector2(v[4], v[5]) * iod
		var back := turn.inverse()
		var mid: Vector3 = at.call(eye * body.unit)
		var ray: Vector3 = (pose.basis * (back * Vector3.RIGHT)).normalized()
		cam.look_at_from_position(mid + ray * HumanPortrait.CAMERA * body.unit, mid, pose.basis * (back * Vector3.UP))
		cam.set_frustum(near * SIDE / focal, Vector2(SIDE * 0.5 - want.x, want.y - SIDE * 0.5) * near / focal, near, 60.0 if stage == root else 500.0)
		RenderingServer.render_loop_enabled = true
		for k in 3:
			await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		img.convert(Image.FORMAT_RGB8)
		var seen := photo.duplicate() as Image
		seen.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(seen, Rect2i(0, 0, SIDE, SIDE), Vector2i(SIDE * i, 0))
		sheet.blit_rect(img, Rect2i(0, 0, SIDE, SIDE), Vector2i(SIDE * i, SIDE))
		var third := _mix(seen, img)
		var around := deg_to_rad(float(_arg("giro", "0")))
		if around != 0.0:
			# Em vez da mistura, a mesma cabeça vista de lado: é onde o cabelo e a orelha se entregam.
			var core: Vector3 = at.call(Vector3(0.45, 7.35, 0.0) * body.unit)
			var up_axis: Vector3 = (pose.basis * Vector3.UP).normalized()
			cam.look_at_from_position(core + ray.rotated(up_axis, around) * HumanPortrait.CAMERA * body.unit, core, up_axis)
			cam.set_perspective(rad_to_deg(2.0 * atan(SIDE * 0.5 / focal)), near, 60.0 if stage == root else 500.0)
			RenderingServer.render_loop_enabled = true
			for k in 2:
				await RenderingServer.frame_post_draw
			third = root.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			third.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(third, Rect2i(0, 0, SIDE, SIDE), Vector2i(SIDE * i, SIDE * 2))
		# Os mesmos pontos nos dois: o do retrato está no desenho, o do 3D sai da malha já na forma do atleta.
		var to_mm := 100.0 * HumanPortrait.CAMERA / v[3]
		var text := "%d %s | giro %.0f %.0f %.0f |" % [i, f.display_name(), rad_to_deg(v[0]), rad_to_deg(v[1]), rad_to_deg(v[2])]
		for part: String in PARTS:
			var sum := Vector2.ZERO
			var size := 0.0
			for id: int in PARTS[part]:
				var gap: Vector2 = HumanPortrait._seen(on[id] - eye, turn, v) - goal[id]
				sum += gap
				size += gap.length()
			var n: int = PARTS[part].size()
			text += " %s %.1f (%.1f %.1f)" % [part, size / n * to_mm, sum.x / n * to_mm, sum.y / n * to_mm]
		# Alto da cabeça: o recorte do retrato contra o da malha com o fio.
		want = (a + b) * 0.5
		var high := _top(photo, want, iod)
		var high_3d := INF
		for q in d.tris["head"]:
			high_3d = minf(high_3d, want.y + HumanPortrait._seen(body.shape_pos[d.rpos[q]] / body.unit - eye, turn, v).y * iod)
		print(text, " | alto %.0f, crânio 3D %.0f pontos acima do olho, IOD %.0f, corte %.2f %s" % [want.y - high, want.y - high_3d, iod, float(rig.hair_shape.get("top", 0)), "careca" if rig.bald else ""])
		holder.queue_free()
		await process_frame
	sheet.save_png(_arg("out", "/tmp/rostos.png"))
	quit()


func _photo(studio: Script, recipe: Dictionary, f: Fighter) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i.ONE * SIDE
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(studio.draw_at(SIDE, recipe, studio.load_pages(f.is_female(), recipe, SIDE)))
	RenderingServer.render_loop_enabled = true
	for k in 2:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var out := vp.get_texture().get_image()
	vp.queue_free()
	return out


func _top(photo: Image, eye: Vector2, iod: float) -> float:
	for y in SIDE:
		var n := 0
		for x in range(int(eye.x - iod * 0.35), int(eye.x + iod * 0.35), 3):
			n += int(photo.get_pixel(clampi(x, 0, SIDE - 1), y).a > 0.5)
		if n > 4:
			return y
	return 0.0


func _mix(a: Image, b: Image) -> Image:
	var x := a.get_data()
	var y := b.get_data()
	for i in x.size():
		x[i] = (x[i] + y[i]) >> 1
	return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGB8, x)


func _lights(kind: String) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0B0B0D")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DDE4F0")
	env.ambient_light_energy = 0.16
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	# Chave alta e de lado, contraluz do outro: o desenho de luz dos retratos do jogo.
	var rows := [[Vector3(-34, 62, 0), 1.35, true], [Vector3(-8, 118, 0), 0.22, false], [Vector3(-20, -52, 0), 0.9, false]]
	if kind == "frente":
		rows = [[Vector3(-14, 90, 0), 1.25, false]]
	for row: Array in rows:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = row[0]
		light.light_energy = row[1]
		light.shadow_enabled = row[2]
		light.shadow_opacity = 0.7
		light.shadow_blur = 2.0
		light.directional_shadow_max_distance = 20.0
		root.add_child(light)
