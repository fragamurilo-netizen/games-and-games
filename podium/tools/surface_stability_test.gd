extends Node3D
## Linhas em movimento e seleção de amostras. Para conferir as fotos:
## RES=640x360 bash tools/run.sh --foto surface_stability_test --pasta=/tmp/pisos
## O deslocamento é de 1/8 de pixel por quadro nos dois eixos.

var checks := 0
var errors := 0
var folder := ""


func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHOU ", text)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pasta="):
			folder = arg.trim_prefix("--pasta=")
	if folder != "":
		check(DirAccess.make_dir_recursive_absolute(folder) == OK, "criar pasta das capturas")
	var vp := get_viewport()
	var draw := DisplayServer.get_name() != "headless"
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	for level in Gfx.NAMES.size():
		for method in Gfx.EDGES.size():
			Gfx.apply(level, 0, method)
			check(Gfx.reconstruction == (method if forward else 0), "método compatível")
			check(Gfx.scale >= Gfx.LOWEST and Gfx.scale <= (2.0 if method == Gfx.SUPERSAMPLE else 1.0), "escala no orçamento")
			if draw:
				var aa := Viewport.MSAA_DISABLED if Gfx.reconstruction != 0 else int(Gfx.MSAA[level])
				check(vp.msaa_3d == aa, "MSAA")
				check(vp.use_taa == (forward and method in [1, Gfx.SUPERSAMPLE]), "TAA isolado")
				if Gfx.reconstruction == Gfx.SUPERSAMPLE:
					check(vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "redução espacial")
					check(is_equal_approx(vp.scaling_3d_scale, Gfx.oversample(get_tree().root.size)), "resolução maior")
				var fxaa := Gfx.reconstruction == 0 and level == Gfx.BAIXA
				check(vp.screen_space_aa == (Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED), "filtro de tela")
				check(vp.texture_mipmap_bias >= 0.0 and vp.texture_mipmap_bias <= (0.75 if Gfx.reconstruction == Gfx.SUPERSAMPLE else 0.36), "limite de mip")
	for size: Vector2 in [Vector2(1280,720), Vector2(1920,1080), Vector2(2560,1440), Vector2(3840,2160), Vector2(5120,2880)]:
		var factor := Gfx.oversample(size)
		check(factor >= 1.0 and factor <= 2.0, "escala de superamostragem")
		check(is_equal_approx(factor, clampf(3840.0 / size.x, 1.0, 2.0)), "orçamento para %s" % size)
	Gfx.apply(Gfx.ALTA, 0, Gfx.SUPERSAMPLE if "--super" in OS.get_cmdline_user_args() else 0)
	if draw:
		if is_equal_approx(Gfx.scale, 1.0):
			check(is_zero_approx(vp.texture_mipmap_bias), "resolução nativa sem viés")
		await _capture()
	print("Estabilidade dos pisos · %d verificações · %d falhas" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


func _capture() -> void:
	Sport.draw_anim = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-26, -175, 0)
	light.light_energy = 1.65
	add_child(light)
	var cam := Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#606874")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d2e4ff")
	env.ambient_light_energy = 0.63
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	cam.environment = env
	add_child(cam)
	add_child(Gfx.broadcast_grade())
	for item: String in ["futebol", "grama", "tenis", "basquete", "skate"]:
		var ground := Node3D.new()
		add_child(ground)
		match item:
			"futebol", "grama":
				var team = preload("res://scripts/sports/team.gd").new()
				ground.add_child(team)
				var base := Stage.ground(team, "grama", Vector2(84, 116), Vector3.ZERO, Grass.cut_options(0, {}))
				CampoFutebol.gramado(base, 0)
				team.HW = 34.0
				team.HL = 52.5
				team.kind = "futebol"
				team.C = {"gw": 3.66}
				team._marks()
				CampoFutebol.linhas(team, 34, 52.5)
				cam.position = Vector3(43, 18, 17) if item == "futebol" else Vector3(0.4, 1.4, 2.4)
			"tenis":
				var court := QuadraCentral.new()
				ground.add_child(court)
				court._piso(false)
				court.quique(Vector3(1, 0, 8), Vector3(0, 0, 26))
				cam.position = Vector3(1.4, 6.1, 20)
			"basquete":
				Stage.ground(ground, "madeira", Vector2(20, 33), Vector3.ZERO, {"verniz": 0.92})
				Stage.lines(ground, [["r", -7.5, -14, 7.5, 14], ["l", -7.5, 0, 7.5, 0],
					["c", 0, 0, 1.8], ["c", 0, -12.42, 6.75, 12, 168]], 0.05)
				cam.position = Vector3(0.6, 4, 13)
			"skate":
				var track := Pista.new(Rect2(-10, -16, 20, 32))
				track.quarter(1, -7, 7, -8, -1, 3.0, 2.1)
				track.caixa(-3.2, 2.6, -0.4, 0.3, 0.5, {"mat": 2})
				track.monta(ground, Color("#9c9a93"))
				cam.position = Vector3(2.7, 2.4, 9)
		cam.look_at(Vector3(0, 0, -5) if item == "grama" else Vector3.ZERO)
		var sum := 0.0
		var count := 0
		var previous := PackedFloat32Array()
		var older := PackedFloat32Array()
		for j in range(-2, 9):
			var size := 0.1 * tan(deg_to_rad(44.0) * 0.5)
			var offset := size / float(get_viewport().size.y) * maxi(j, 0) / 8.0
			cam.set_frustum(size, Vector2(offset, offset), 0.05, 220.0)
			await RenderingServer.frame_post_draw
			if j < 0:
				continue
			var img := get_viewport().get_texture().get_image()
			if folder != "":
				check(img.save_png(folder.path_join("%s_%02d.png" % [item, j])) == OK, "gravar captura")
			if item == "basquete":
				_check_paint(cam, img)
			# Variação da luminância descontando a tendência linear do
			# movimento. Mesma câmera, luz e resolução para cada comparação.
			var sample := _luminance(img)
			if j >= 2:
				for k in sample.size():
					var delta := sample[k] - 2.0 * previous[k] + older[k]
					sum += delta * delta
				count += sample.size()
			older = previous
			previous = sample
		var rms := sqrt(sum / maxf(1.0, count))
		check(is_finite(rms) and rms > 0.0, item + " precisa renderizar em movimento")
		print("%s · RMS da segunda diferença de luminância (0–255) %.3f" % [item, rms])
		ground.queue_free()
		await get_tree().process_frame


func _luminance(img: Image) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var step := maxi(1, floori(img.get_height() / 360.0))
	for y in range(0, img.get_height(), step):
		for x in range(0, img.get_width(), step):
			result.append(255.0 * img.get_pixel(x, y).get_luminance())
	return result


## Procura a tinta branca no canal azul, onde ela difere mais da madeira.
## Evita o círculo central e o reflexo direto do sol.
func _check_paint(cam: Camera3D, img: Image) -> void:
	var gaps := 0
	var samples := 0
	# A câmera projeta na área lógica da interface, a captura usa pixels físicos.
	var pixels := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	for side: float in [-1.0, 1.0]:
		for k in 90:
			var at := cam.unproject_position(Vector3(side * (3.9 + 0.027 * k), 0.004, 0)) * pixels
			var x := floori(at.x)
			var y := floori(at.y)
			if x < 0 or x >= img.get_width() or y < 9 or y + 9 >= img.get_height():
				continue
			samples += 1
			var paint := 0.0
			for dy in range(-3, 4):
				paint = maxf(paint, img.get_pixel(x, y + dy).b)
			var wood := (img.get_pixel(x, y - 8).b + img.get_pixel(x, y + 8).b) * 0.5
			if paint - wood < 0.09:
				gaps += 1
	check(samples >= 90 and gaps < 0.05 * samples, "linha central interrompida em %d de %d amostras" % [gaps, samples])
