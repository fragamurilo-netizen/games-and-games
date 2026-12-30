extends SceneTree
## Retratos do mesmo atleta com iluminação constante e carga regional conhecida.
## Com --headless verifica os materiais. Com vídeo, -- --out=... grava os PNGs.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var _rig: Rig2D
var _body: Human3D
var _out := ""
var _booth: Variant
var _model: Node3D
var _errors := 0


func _initialize() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		push_error(what)


func _photo(label: String, close: bool) -> void:
	if _out.is_empty():
		return
	var vp: SubViewport = _booth._viewport
	var angle := 0.26 if close else 0.41
	_booth._lights.rotation.y = -angle
	Studio.frame(_booth._cam, _model, angle, close, not close)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var frame := vp.get_texture().get_image()
	_check(frame.save_png(_out.path_join(label + ".png")) == OK, label)


func _start() -> void:
	var seed_value := 5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			_out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(_out)
		if arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
	var world := GameWorld.new()
	world.rng.seed = seed_value
	var a := FighterGenerator.make(world, "M77", 70.0, 0, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 70.0, 0, false, "USA")
	AppSettings.fight_quality = 2
	for athlete: Fighter in [a, b]:
		print(athlete.short_name(), " · ", world.age_of(athlete), " anos")
		if world.age_of(athlete) < 18:
			_check(false, "O ensaio exige atletas adultos")
			continue
		var id := "a" if athlete == a else "b"
		_booth = load("res://scripts/ui/components/photo_studio_3d.gd").new()
		root.add_child(_booth)
		_booth._viewport = SubViewport.new()
		var vp: SubViewport = _booth._viewport
		vp.size = Vector2i(800, 800)
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		_booth.add_child(vp)
		_booth._cam = Camera3D.new()
		vp.add_child(_booth._cam)
		_booth._cam.environment = ArenaLight.environment(2, Color("#8FB4E8"), Color("#C8CCD2"))
		_booth._cam.environment.background_color = Color("#14181E")
		_booth._cam.environment.glow_enabled = false
		_booth._lighting()
		_model = Node3D.new()
		vp.add_child(_model)
		_rig = Studio._studio_rig(world, athlete)
		_body = Human3D.make(_rig, _model)
		Studio._stand(_body, _rig, HumanLocks.make(_rig, _model))
		var head := _body.at(Body3D.B_HEAD, _body.rest_pos[Body3D.B_HEAD])
		var eye := _body.at(Body3D.B_HEAD, _body.rest_pos[Human3D.B_EYE])
		_model.set_meta("eye_height", eye.y)
		_model.set_meta("hair_height", head.y + 0.71)
		await process_frame
		await _photo(id + "-corpo", false)
		await _photo(id + "-rosto", true)
		await _injuries(id)
		_body = null
		_rig = null
		_booth.queue_free()
		await process_frame
	print("Pele 3D · erros ", _errors)
	quit(int(_errors != 0))


func _injuries(id: String) -> void:
	var r := _rig
	var mat := _body.surface
	AppSettings.injuries = 0
	r.wear.mark(r.wear.TRUNK, 1.44, 0.18, 0.72)
	r.wear.tick(60.0, 0.0, false)
	r.face_marks = Vector4(0.71, 0.42, 0.13, 0.20)
	r.swelling = 0.52
	r.sheen = 0.54
	_body.damage([], 0)
	_check(mat.get_shader_parameter("sites") == Vector4.ZERO, "Contusão sem corte")
	_check(mat.get_shader_parameter("welt_count") == 1, "Marca no tronco")
	await _photo(id + "-contusao", true)
	r.cut = 0.48
	r.bleed = 0.45
	r.sites = [r.cut, 0.0, 0.0, 0.0]
	r.flows = [r.bleed, 0.0, 0.0, 0.0]
	r.tracks[0] = Vector2(0.055, -0.92)
	r.traces[0] = Vector2(-0.12, -0.55)
	r.wear.tick(14.0, r.bleed, false)
	r.wear.run_film(r.tracks, PackedFloat32Array([r.bleed, 0.0, 0.0, 0.0]), 14.0, false)
	_body.damage([], 0)
	# O filete é uma frente que anda na pele (`run_up`) e o quanto ela ainda corre (`run_live`).
	var live: Vector4 = mat.get_shader_parameter("run_live")
	var front: Vector4 = mat.get_shader_parameter("run_up")
	_check(live == Vector4(1, 0, 0, 0) and front.x > 0.5 and Vector3(front.y, front.z, front.w) == Vector3.ZERO, "Um só corte ativo")
	await _photo(id + "-corte", true)
	r.bleed = 0.0
	r.wear.tick(10.0, 0.0, true)
	r.advance_tracks(10.0, true)
	_body.damage([], 0)
	var held: Vector4 = mat.get_shader_parameter("run_live")
	var wiped: Vector4 = mat.get_shader_parameter("run_up")
	print("Filete: correndo %.3f até %.3f; no intervalo %.3f até %.3f" % [live.x, front.x, held.x, wiped.x])
	_check(held.x < live.x and wiped.x < front.x and Vector3(held.y, held.z, held.w) == Vector3.ZERO, "Fluxo contido")
	await _photo(id + "-intervalo", true)
	for level in [1, 2]:
		AppSettings.injuries = level
		_body.damage([], 0)
		_check(mat.get_shader_parameter("sites") == Vector4.ZERO and mat.get_shader_parameter("spill") == Vector4.ZERO, "Sangue oculto")
		var marks: Vector4 = mat.get_shader_parameter("face_marks")
		_check(marks.is_equal_approx(r.face_marks * AppSettings.damage_scale()), "Intensidade dos hematomas")
		await _photo(id + ("-reduzido" if level == 1 else "-oculto"), true)
	AppSettings.injuries = 0
