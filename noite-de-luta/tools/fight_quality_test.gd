extends SceneTree
## Godot --headless --script res://tools/fight_quality_test.gd
## Com janela, adicionar -- --draw para validar texturas e carga renderizada.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
var failed := 0
var render := false
var world := GameWorld.new()
var a: Fighter
var b: Fighter


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("Qualidade · ", label)


func _initialize() -> void:
	call_deferred("_run")


func _profiles() -> void:
	check(Quality.recommend(true, 2800, 8, "GPU") == 0, "celular com memória baixa")
	check(Quality.recommend(true, 6500, 8, "GPU") == 1, "celular comum")
	check(Quality.recommend(false, 16000, 16, "GPU") == 2, "desktop")
	check(Quality.recommend(false, 32000, 32, "llvmpipe") == 0, "renderizador por software")
	for mobile in [true, false]:
		for screen: Vector2 in [Vector2(600, 412), Vector2(1280, 720), Vector2(2160, 1080), Vector2(3440, 1440), Vector2(2800,4600)]:
			var prior := 0
			for level in 4:
				var q := Quality.new(level, mobile)
				var size := q.resolution(screen, Vector2.ONE)
				var cap: int = Quality.MOBILE_PIXELS[level] if mobile else Quality.DESKTOP_PIXELS[level]
				check(size.x * size.y <= cap + size.x + size.y, "limite de memória")
				check(size.x * size.y > prior, "resolução crescente")
				prior = size.x * size.y
				check(absf(Vector2(size).aspect() - screen.aspect()) < 0.008, "proporção")
				check(q.resolution(screen * 0.5, Vector2(2,2)) == size, "DPI")
				for tick in 200:
					q.sample(1.0 / 30.0)
				check(q.factor == 1.0, "manual sem oscilações")
	var auto := Quality.new()
	for i in 40:
		auto.sample(0.09)
	check(auto.factor == 0.86, "reação a carga alta")
	for i in 200:
		auto.sample(1.0 / 58.0)
	check(auto.factor == 0.86, "recuperação gradual")
	for i in 700:
		auto.sample(1.0 / 60.0)
	check(is_equal_approx(auto.factor, 1.0), "recuperação completa")


func _framecheck() -> void:
	var raw := root.get_texture().get_image()
	if raw == null or raw.is_empty():
		check(false, "quadro vazio")
		return
	var min_lum := 1.0
	var max_lum := 0.0
	for col in range(4, 16):
		for row in range(6, 15):
			var c := raw.get_pixel(raw.get_width() * col / 20, raw.get_height() * row / 20)
			min_lum = minf(min_lum, c.get_luminance())
			max_lum = maxf(max_lum, c.get_luminance())
	check(max_lum - min_lum > 0.08, "imagem sem variação")


func _bench(level: int) -> void:
	AppSettings.fight_quality = level
	var clock := Time.get_ticks_usec()
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	check((stage._lay_dof != null) == (level >= 1), "foco 2D")
	check((stage._lay_grade != null) == (level >= 2), "cor 2D")
	var copies := 0
	for child in stage.get_children(true):
		if child is BackBufferCopy:
			copies += 1
	check(copies == mini(level, 2), "cópias de tela")
	var v := FightView3D.new()
	v.setup(stage)
	v.size = Vector2(576, 324)
	root.add_child(v)
	stage.set_process(false)
	v.set_process(false)
	var build_us := Time.get_ticks_usec() - clock
	var fans := 0
	var sections := 0
	for node in v._venue.get_children():
		# Uma placa por pessoa, com os dados de reação de cada uma.
		if node is MultiMeshInstance3D and node.material_override == v._fans:
			var count: int = node.multimesh.instance_count
			check(node.multimesh.use_custom_data and node.multimesh.mesh is QuadMesh, "torcida fotografada")
			check(sections == 0 or count == fans, "assentos com cabeça e tronco")
			fans = count
			sections += 1
	check(sections == 1, "torcida em um lote")
	# As filas mais perto são gente em 3D: uma malha por pessoa do elenco, com a quantidade do nível.
	var bodies := 0
	if v._people != null:
		for node in v._people.nodes:
			check(node.multimesh.use_custom_data and node.multimesh.mesh is ArrayMesh, "gente em 3D")
			bodies += node.multimesh.instance_count
	check((bodies > 0) == (Quality.CROWD_BODIES[level] > 0), "gente em 3D no nível certo")
	# No piso ficam as cadeiras perto do octógono; a arquibancada é outro lote, em volta delas.
	check(fans + bodies > 250, "público")
	var stands := 0
	for node in v._venue.find_children("*", "GeometryInstance3D", true, false):
		var paint := (node as GeometryInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader != null and paint.shader.resource_path.ends_with("bowl_3d.gdshader"):
			stands += 1
	check(stands > 0, "arquibancada")
	check(v._vp.msaa_3d == Quality.MSAA[level], "MSAA")
	var shadows := 0
	for node in v._vp.get_children():
		if node is DirectionalLight3D and node.shadow_enabled:
			shadows += 1
	check(shadows == int(level > 0), "sombras em tempo real")
	check(v._vp.size == v._quality.resolution(v.size,v.get_screen_transform().get_scale()), "área física")
	var before := v._vp.size
	v.size = Vector2(650, 360)
	v._resize_surface()
	check(before != v._vp.size and v._hud.size == v.size, "janela e placar independentes")
	for i in 5:
		stage._process(1.0 / 60.0)
		v._process(1.0 / 60.0)
	var tri := 0
	if render:
		for i in 3:
			await process_frame
		_framecheck()
		tri = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		check(tri > 0, "geometria enviada")
	var pixels := v._vp.size
	print("Perfil %d · %s · %d figuras e %d pessoas em 3D · cópias 2D %d · %d primitivas · montagem %.1f ms" % [level, pixels, fans, bodies, copies, tri, build_us/1000.0])
	var other := v.release()
	root.remove_child(v)
	v.free()
	check(not other.spatial_view, "retorno ao palco 2D")
	if render:
		root.add_child(other)
		other.size = Vector2(650, 360)
		other._process(1.0 / 60.0)
		for i in 3:
			await process_frame
		_framecheck()
		root.remove_child(other)
	other.free()


func _run() -> void:
	render = "--draw" in OS.get_cmdline_user_args()
	OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(650, 360)
	AppSettings.cinema = true
	_profiles()
	world.rng.seed = 4305
	a = FighterGenerator.make(world, "M77", 77.0, 26, false, "BRA")
	b = FighterGenerator.make(world, "M77", 75.0, 28, false, "ITA")
	a.first = "Nel"
	a.last = "Ferrazim"
	b.first = "Milo"
	b.last = "Valneri"
	var state := world.rng.state
	for level in 4:
		await _bench(level)
	check(state == world.rng.state, "estado da simulação")
	print("Perfis · falhas ", failed)
	quit(int(failed != 0))
