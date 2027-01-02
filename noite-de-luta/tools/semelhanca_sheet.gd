extends SceneTree
## O atleta real ao lado do boneco 3D dele, na luz da jaula e no enquadramento da própria foto: foto, frente, três quartos
## e perfil. As fotos ficam fora do projeto.
## xvfb-run -a -s "-screen 0 1700x1700x24" godot --audio-driver Dummy --path . --resolution 400x400 --script res://tools/semelhanca_sheet.gd -- \
##   --fotos=PASTA --out=/tmp/s.png --nomes=alex-pereira,... [--cell=400] [--qualidade=2] [--luz=arena|estudio] [--antes] [--sem-foto] [--suor=0]
##   [--tons] [--fios]: como a luz devolve a cor da pele e a do fio (as contas de HumanDress saem daqui)
##   [--giros=0,0.7,1.45] [--ponto=0.62,7.25,0 --perto=2.5]: as vistas, e um ponto do molde visto de perto no lugar do rosto
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")

var side := 400


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	RenderingServer.render_loop_enabled = false
	side = int(_arg("cell", "400"))
	root.size = Vector2i.ONE * side
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	RealWorld.pending = true
	# O mundo sorteado leva 20 s: `MUNDO` guarda uma cópia fora do projeto para as próximas pranchas.
	var kept := OS.get_environment("MUNDO")
	var w: GameWorld
	if kept != "" and FileAccess.file_exists(kept):
		w = GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes(kept)))
	else:
		w = WorldGenerator.generate(2027)
		if kept != "":
			FileAccess.open(kept, FileAccess.WRITE).store_buffer(var_to_bytes(w.to_dict(false)))
	var by := {}
	for f: Fighter in w.fighters.values():
		if RealPhotos.eligible(f, w):
			by[RealPhotos.slug(f.first, f.last)] = f
	var names := _arg("nomes", "").split(",", false)
	var people: Array[Fighter] = []
	for key in names:
		if by.has(key):
			people.append(by[key])
		else:
			print("sem atleta ", key)
	var stage: Node = root
	var cam: Camera3D
	if _arg("luz", "arena") == "arena":
		var st := FightStage2D.new()
		st.setup(w, people[0], people[1 % people.size()])
		st.size = Vector2.ONE * side
		st.intro = false
		var view := FightView3D.new()
		view.setup(st)
		view.size = Vector2.ONE * side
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
		_lights()
		cam = Camera3D.new()
		root.add_child(cam)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var turns := Array(_arg("giros", "0,0.7,1.45").split_floats(","))
	var spot := _arg("ponto", "0.62,7.25,0").split_floats(",")
	var closer := float(_arg("perto", "0"))
	var sheet := Image.create((turns.size() + 1) * side, side * people.size(), false, Image.FORMAT_RGB8)
	for i in people.size():
		var f := people[i]
		var key := HumanPortrait.key_of(f, w)
		var photo := Image.load_from_file(_arg("fotos", "").path_join(key + ".png"))
		var pack: Dictionary = await _pack(w, f, key, photo)
		if not pack.is_empty():
			HumanPortrait.store(key, pack)
		var rig := Studio._studio_rig(w, f, 0)
		rig.sheen = float(_arg("suor", "0"))
		var holder := Node3D.new()
		stage.add_child(holder)
		if stage != root:
			holder.rotation.y = -PI * 0.5 + 0.35
		var t0 := Time.get_ticks_msec()
		var body := Human3D.make(rig, holder)
		var locks := HumanLocks.make(rig, holder)
		Studio._stand(body, rig, locks)
		body.damage([], 0)
		print(key, " corpo ", Time.get_ticks_msec() - t0, " ms, corte ", rig.face.get("style"), " barba ", rig.beard_kind, " careca ", rig.bald)
		await process_frame
		var pose := body.skel.global_transform * body.skel.get_bone_global_pose(Human3D.B_HEAD)
		var rest: Vector3 = body.rest_pos[Human3D.B_HEAD]
		var eye: Vector3 = (body.rest_pos[Human3D.B_EYE] + body.rest_pos[Human3D.B_EYE + 1]) * 0.5
		# A câmera da foto: a conta que veste a malha nela, com a pupila no mesmo lugar da imagem.
		var px := 512.0 / side
		var iod := 66.0 / px
		var want := Vector2(0.5, 0.42) * side
		var v := PackedFloat64Array([0.0, 0.0, 0.0, HumanPortrait.CAMERA / 0.6, 0.0, 0.0])
		if pack.has("pontos"):
			var on := HumanScan._on(HumanScan._load_mesh(), body.shape_pos)
			for k in on.size():
				on[k] /= body.unit
			v = HumanPortrait.pose_in(on, eye / body.unit, pack.pontos)
		if pack.has("olhos"):
			iod = (pack.olhos[1] as Vector2).distance_to(pack.olhos[0]) / px
			want = (pack.olhos[0] + pack.olhos[1]) * 0.5 / px
		# Recorte de 70% da foto: o rosto do mesmo tamanho nas quatro imagens.
		var zoom := 1.0 / 0.70
		want = Vector2((want.x - side * 0.15) * zoom, want.y * zoom)
		iod *= zoom
		var back := HumanPortrait._turn(v).inverse()
		var focal := v[3] * iod
		var near := 0.5
		var mid: Vector3 = pose * (eye - rest)
		var ray: Vector3 = (pose.basis * (back * Vector3.RIGHT)).normalized()
		var up_axis: Vector3 = (pose.basis * (back * Vector3.UP)).normalized()
		var bg := Image.create(photo.get_width(), photo.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color("#33363C"))
		photo.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(photo, Rect2i(Vector2i.ZERO, photo.get_size()), Vector2i.ZERO)
		bg = bg.get_region(Rect2i(int(photo.get_width() * 0.15), 0, int(photo.get_width() * 0.70), int(photo.get_height() * 0.70)))
		bg.resize(side, side, Image.INTERPOLATE_LANCZOS)
		bg.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(bg, Rect2i(0, 0, side, side), Vector2i(0, side * i))
		for k in turns.size():
			if turns[k] == 0.0 and closer == 0.0:
				cam.look_at_from_position(mid + ray * HumanPortrait.CAMERA * body.unit, mid, up_axis)
				cam.set_frustum(near * side / focal, Vector2(side * 0.5 - want.x, want.y - side * 0.5) * near / focal, near, 60.0 if stage == root else 500.0)
			else:
				var axis: Vector3 = (pose.basis * Vector3.UP).normalized()
				var core: Vector3 = pose * (Vector3(spot[0], spot[1], spot[2]) * body.unit - rest)
				var ahead: Vector3 = (pose.basis * Vector3.RIGHT).normalized()
				cam.look_at_from_position(core + ahead.rotated(axis, turns[k]) * HumanPortrait.CAMERA * body.unit, core, axis)
				cam.set_perspective(rad_to_deg(2.0 * atan(side * 0.58 / focal / maxf(1.0, closer))), near, 60.0 if stage == root else 500.0)
			RenderingServer.render_loop_enabled = true
			for n in 3 if k == 0 else 2:
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, side, side), Vector2i(side * (k + 1), side * i))
			if k == 0 and "--tons" in OS.get_cmdline_user_args():
				await _tones(key, body, pack, want, iod)
			if k == 1 and "--fios" in OS.get_cmdline_user_args():
				await _hairs(key, body, locks)
		holder.queue_free()
		await process_frame
	sheet.save_png(_arg("out", "/tmp/semelhanca.png"))
	quit()


## Como a luz devolve cada tom de material: a conta de `HumanDress.seen_tone` sai daqui.
func _tones(key: String, body: Human3D, pack: Dictionary, want: Vector2, iod: float) -> void:
	var mat := body.surface
	var was: Variant = mat.get_shader_parameter("tone")
	var gain: Variant = mat.get_shader_parameter("scan_gain")
	for l: float in [0.20, 0.32, 0.45, 0.60, 0.76, 0.92]:
		for warm: float in [0.35, 0.62]:
			var t := Color(l, l * (1.0 - 0.58 * warm), l * (1.0 - warm))
			mat.set_shader_parameter("tone", t)
			mat.set_shader_parameter("scan_gain", Vector3(t.r / pack.tom.r, t.g / pack.tom.g, t.b / pack.tom.b))
			RenderingServer.render_loop_enabled = true
			for n in 2:
				await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			var img := root.get_texture().get_image()
			var got := []
			for id: int in [50, 280, 101, 330, 118, 347, 205, 425, 151, 108, 337]:
				var at := want + (pack.pontos[id] as Vector2) * iod
				var sum := Vector3.ZERO
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var c := img.get_pixelv(Vector2i(at) + Vector2i(dx, dy))
						sum += Vector3(c.r, c.g, c.b) / 25.0
				got.append(sum)
			var mid := Vector3.ZERO
			for c in 3:
				var row := got.map(func(v: Vector3) -> float: return v[c])
				row.sort()
				mid[c] = row[row.size() / 2]
			print("TOM %s %.4f %.4f %.4f -> %.4f %.4f %.4f" % [key, t.r, t.g, t.b, mid.x, mid.y, mid.z])
	mat.set_shader_parameter("tone", was)
	mat.set_shader_parameter("scan_gain", gain)


## Como a luz devolve cada cor de fio: a média dos pontos da imagem cobertos por cabelo, e a dos cobertos por barba.
## 0 cabelo, 1 barba, 3 mecha solta ou trança.
func _hairs(key: String, body: Human3D, locks: HumanLocks) -> void:
	for kind: int in [HumanStrands.Kind.HAIR, HumanStrands.Kind.BEARD, 3]:
		var at := body.strands._kinds.find(kind) if body.strands != null else -1
		var mat: ShaderMaterial = body.strands.materials[at] if at >= 0 else null
		if kind == 3 and locks != null:
			mat = (locks.loose if locks.loose != null else locks.knots[0]).material_override
		if kind != 3 and body.strands == null:
			# Nos perfis mais leves quem aparece são as camadas.
			for m: ShaderMaterial in body.hair_mats:
				if bool(m.get_shader_parameter("beard")) == (kind == HumanStrands.Kind.BEARD):
					mat = m
		if mat == null:
			continue
		var root_key := "beard_tint" if kind == HumanStrands.Kind.BEARD else ("hair_tint" if kind == HumanStrands.Kind.HAIR else "")
		var mask := PackedInt32Array()
		var ends: Array[PackedByteArray] = []
		for c: Color in [Color.BLACK, Color(0.9, 0.9, 0.9)]:
			ends.append((await _dyed(body, mat, root_key, c)).get_data())
		for i in range(0, ends[0].size(), 3):
			if ends[1][i + 1] - ends[0][i + 1] > 70:
				mask.append(i)
		for l: float in [0.03, 0.08, 0.15, 0.25, 0.40, 0.62]:
			for warm: float in [0.0, 0.4, 0.8]:
				var t := Color(l * (1.0 + 0.30 * warm), l * (1.0 - 0.06 * warm), l * (1.0 - 0.60 * warm))
				var b := (await _dyed(body, mat, root_key, t)).get_data()
				var sum := Vector3.ZERO
				for i in mask:
					sum += Vector3(b[i], b[i + 1], b[i + 2])
				sum /= maxf(1.0, mask.size()) * 255.0
				print("FIO %s %d %.4f %.4f %.4f -> %.4f %.4f %.4f n %d" % [key, kind, t.r, t.g, t.b, sum.x, sum.y, sum.z, mask.size()])


func _dyed(body: Human3D, mat: ShaderMaterial, root_key: String, c: Color) -> Image:
	mat.set_shader_parameter("tint", c)
	if root_key != "":
		body.surface.set_shader_parameter(root_key, c)
	RenderingServer.render_loop_enabled = true
	for n in 2:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## A leitura do rosto como o jogo faz. `--antes` força a de antes da 4.63.
func _pack(w: GameWorld, f: Fighter, key: String, photo: Image) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var old := "--antes" in OS.get_cmdline_user_args()
	var bare := "--sem-foto" in OS.get_cmdline_user_args()
	var p := {}
	if not old and HumanLikeness.has(key):
		if bare:
			p = HumanLikeness.build(key, null, null)
		else:
			var sheet := HumanLikeness.lay(photo, key)
			if not sheet.is_empty():
				var got: Array[Image] = []
				RenderingServer.render_loop_enabled = true
				HumanLikeness.draw(sheet, func(img: Image) -> void: got.append(img))
				while got.is_empty():
					await process_frame
				RenderingServer.render_loop_enabled = false
				p = HumanLikeness.build(key, got[0], photo)
	if p.is_empty() and not bare:
		var plain := Rig2D.from_fighter(w, f, 1.0)
		p = HumanPortrait.read(photo, PackedVector2Array(), f.is_female(), key, {"sem_barba": plain.beard_kind <= HairShape.BD_STUBBLE, "careca": plain.bald})
		HumanPortrait._level(p, 0.0, 0.0)
	print(key, " leitura ", Time.get_ticks_msec() - t0, " ms")
	return p


func _lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#33363C")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DDE4F0")
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	# Caixa de luz grande de frente e duas de contorno: a luz da foto oficial.
	for row: Array in [[Vector3(3.0, 2.2, 0.0), 1.35, true], [Vector3(-1.0, 0.8, 3.0), 0.9, false], [Vector3(-1.0, 0.8, -3.0), 0.9, false]]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.light_energy = row[1]
		light.shadow_enabled = row[2]
		light.shadow_opacity = 0.6
		light.shadow_blur = 3.0
		light.directional_shadow_max_distance = 20.0
		light.look_at_from_position(row[0], Vector3.ZERO)
