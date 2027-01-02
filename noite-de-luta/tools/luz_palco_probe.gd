## Sem janela testa a geometria e a troca de iluminação.
## Com -- --optica mede a absorção pela geometria opaca nos dois renderizadores.
extends SceneTree

var _fails := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, goal: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FALHA ", goal)


func _run() -> void:
	for at: Vector3 in [Vector3(3, 15, -7), Vector3(0, 50, 0), Vector3(14, 32, 7)]:
		for mark: Vector3 in [Vector3.ZERO, Vector3(4, 1, 4), Vector3(-88, 0, 2)]:
			var tr := ArenaSet.aim_beam(at, mark)
			_check((tr * (Vector3.UP * .5)).is_equal_approx(at), "lente")
			_check((tr * (Vector3.DOWN * .5)).is_equal_approx(mark), "piso")
			_check(is_equal_approx(tr.basis.x.length(), 1.) and is_equal_approx(tr.basis.z.length(), 1.), "seção")
	if "--optica" in OS.get_cmdline_user_args():
		_check(DisplayServer.get_name() != "headless", "a prova óptica requer rasterização")
		if not _fails:
			await _optics()
	else:
		for quality in 3:
			await _ceremony(quality)
			await _tv_opening(quality)
	print("Luz de palco — %d verificações, %d falhas." % [_checks, _fails])
	quit(int(_fails > 0))


func _optics() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	camera.position = Vector3(0, 4, 10)
	root.add_child(camera)
	var shaft := MeshInstance3D.new()
	var section := Vector2(.3, 3.5)
	shaft.mesh = ArenaSet.beam_mesh(section, true)
	shaft.transform = ArenaSet.aim_beam(Vector3.UP * 8., Vector3.ZERO)
	var mat := ArenaSet.beam_material(Color.WHITE, section, true)
	mat.set_shader_parameter(&"power", .95)
	shaft.material_override = mat
	root.add_child(shaft)
	var stop := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(6,6,.02)
	stop.mesh = block
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	stop.material_override = black
	root.add_child(stop)
	var luma := PackedFloat32Array()
	for z: float in [4., 0., -4., -7.]:
		stop.position = Vector3(0, 4, z)
		stop.visible = z > -6.
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var at := img.get_size() / 2
		luma.append(img.get_pixelv(at).get_luminance())
	print("Centro do facho com obstáculo à frente, no meio, atrás e sem obstáculo ", luma)
	_check(luma[0] < .012, "sem vazamento através do obstáculo")
	_check(luma[1] > luma[0] + .018, "ar entre a lente e o obstáculo")
	_check(luma[2] > luma[1] + .018, "segundo trecho do facho")
	_check(absf(luma[3]-luma[2]) < .012, "obstáculo ao fundo não apaga a luz")


func _ceremony(quality: int) -> void:
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = quality
	var world := GameWorld.new()
	world.rng.seed = 81
	var st := FightStage2D.new()
	st.setup(world, FighterGenerator.make(world, "M77", 70., 18), FighterGenerator.make(world, "M77", 72., 16))
	st.intro = true
	st.walkout = false
	st.production = 2
	# Na velocidade rápida a apresentação é a curta, desenhada, com o canhão do palco. A de TV tem a prova dela embaixo.
	st.time_scale = 2.0
	st.size = Vector2(960, 540)
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1. / 60.
	st.add_beat({"type":"round","side":-1,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,"n":1,"t":0.,"r":1})
	st._process(dt)
	st._act.pre = 1.2
	st._process(dt)
	view._process(dt)
	var rig := view._show_lights
	if quality > 0:
		_check(rig.cue == "locutor", "o refletor acompanha o anúncio no centro")
	st._act.pre = 0.
	for p: float in [.16, .37, .72]:
		st._act.p = p
		st._process(dt)
		view._process(dt)
		if quality == 0:
			_check(rig.spot == null and rig.shaft == null, "desempenho não cria o canhão")
			continue
		_check(not rig.cue.is_empty() and rig.cue == view._scene, "deixa da transmissão")
		if rig.spot == null:
			continue
		_check(rig.spot.visible and rig.shaft.visible, "luz e volume juntos")
		_check(rig._volume == (quality >= 2), "volume por qualidade")
		var bottom := rig.shaft.transform * (Vector3.DOWN * .5)
		_check(is_zero_approx(bottom.y), "centro do facho toca a lona")
		_check(rig.spot.position.is_equal_approx(rig.shaft.transform * (Vector3.UP * .5)), "luz parte da lente")
		_check((bottom - rig.spot.position).normalized().dot(-rig.spot.basis.z) > .99999, "alvo do refletor coincide com facho")
		var shape := rig.shaft.mesh as CylinderMesh
		_check(is_equal_approx(shape.bottom_radius * rig.shaft.basis.x.length(), rig.spot.position.distance_to(bottom) * tan(deg_to_rad(rig.spot.spot_angle))), "abertura do facho")
	AppSettings.reduce_motion = true
	rig.step(view, dt)
	_check(rig.cue.is_empty(), "reduzir movimento")
	AppSettings.reduce_motion = false
	AppSettings.cinema = false
	rig.step(view, dt)
	_check(rig.cue.is_empty(), "cinema desligado")
	AppSettings.cinema = true
	rig.step(view, dt)
	st.skip_ceremony()
	st._process(dt)
	view._process(dt)
	_check(rig.cue.is_empty() and (rig.spot == null or not rig.spot.visible and not rig.shaft.visible), "pular desliga o foco")
	_check(is_equal_approx(view._sun.light_energy, view.KEY * view._g_key), "luz principal de jogo")
	_check(is_equal_approx(view._rim.light_energy, view.RIM * view._g_rim), "contraluz de jogo")
	_check(is_equal_approx(view._fans.get_shader_parameter(&"house"), view.HOUSE), "arquibancadas de jogo")
	for sp in view._lamps:
		_check(is_equal_approx(sp.light_energy, view.LAMPS * view._g_lamps), "laterais de jogo")
	view.queue_free()
	await process_frame


## A apresentação com cenas de TV: o foco da casa fica em quem está no quadro, e a luz da luta volta inteira no pulo.
func _tv_opening(quality: int) -> void:
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = quality
	var world := GameWorld.new()
	world.rng.seed = 81
	var st := FightStage2D.new()
	st.setup(world, FighterGenerator.make(world, "M77", 70., 18), FighterGenerator.make(world, "M77", 72., 16))
	st.intro = true
	st.walkout = false
	st.production = 2
	st.time_scale = 1.0
	st.size = Vector2(960, 540)
	var view := FightView3D.new()
	view.setup(st)
	view.size = st.size
	root.add_child(view)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var dt := 1. / 60.
	st.add_beat({"type":"round","side":-1,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,"n":1,"t":0.,"r":1})
	st._process(dt)
	_check(st.tv_opens(), "apresentação com cenas de TV")
	var lit := quality > 0
	st._loc_t = 1.0
	for i in 40:
		st._process(dt)
		view._process(dt)
	_check(view._tv.on == "abertura", "cena da abertura no ar")
	_check((view.cues.plan == "focus") == lit, "foco no locutor")
	if lit:
		_check(view.cues.level > 0.99 and view._sun.light_energy < view.KEY * view._g_key * 0.999, "a casa baixa no foco")
		_check(Vector2(view.cues._spot.get_meta(&"mark").x, view.cues._spot.get_meta(&"mark").z).length() < 3.0, "foco no centro")
	st._act.pre = 0.0
	for who in 2:
		st._act.p = 0.02 if who == 0 else 0.24
		for i in 70:
			st._process(dt)
			view._process(dt)
		if lit:
			var mark: Vector3 = view.cues._spot.get_meta(&"mark")
			var stands: Vector3 = view._figs[1 - who].spots[0][0]
			_check(view.cues.plan in ["focus", "belt"] and Vector2(mark.x - stands.x, mark.z - stands.z).length() < 2.5, "foco em quem foi chamado")
	_check(view._show_lights.cue.is_empty(), "um canhão só")
	st.skip_ceremony()
	for i in 45:
		st._process(dt)
		view._process(dt)
	_check(view.cues.plan == "" and (view.cues._spot == null or not view.cues._spot.visible), "pular apaga o foco")
	_check(is_equal_approx(view._sun.light_energy, view.KEY * view._g_key), "luz principal de jogo")
	_check(is_equal_approx(view._rim.light_energy, view.RIM * view._g_rim), "contraluz de jogo")
	_check(is_equal_approx(view._fans.get_shader_parameter(&"house"), view.HOUSE), "arquibancadas de jogo")
	for sp in view._lamps:
		_check(is_equal_approx(sp.light_energy, view.LAMPS * view._g_lamps), "laterais de jogo")
	view.queue_free()
	await process_frame
