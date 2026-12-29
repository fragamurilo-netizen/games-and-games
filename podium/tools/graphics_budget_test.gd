extends Node
## Valida o contrato das opções e as contas do perfil de desempenho.
## Com imagem, confere a seleção efetiva do renderizador, além dos valores salvos.
const Profile := preload("res://tools/frame_profile.gd")
const Game := preload("res://scripts/core/game.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func _ready() -> void:
	Save.dry = true
	var samples := []
	samples.resize(200)
	samples.fill(10.0)
	samples[3] = 30.0
	samples[52] = 50.0
	var stats := Profile.summarize(samples)
	var rate := Profile.pacing(samples, stats.media, 60)
	check(is_equal_approx(stats.media, 10.3), "média dos tempos")
	check(stats.p99 == 10.0 and stats.max == 50.0, "p99 pelo posto e máximo")
	check(is_equal_approx(rate.fps_medio, 1000.0 / 10.3), "FPS por tempo total")
	check(rate.fps_1pct_low == 25.0, "1% low pelos dois piores tempos")
	check(rate.quadros_acima_do_orcamento == 2, "quadros atrasados")
	check(Gfx.fit_window(0, Vector2i(1280, 720)) == Vector2i.ZERO, "janela livre")
	check(Gfx.fit_window(6, Vector2i(1280, 800)) == Vector2i(1280, 720), "janela limitada pela largura")
	check(Gfx.fit_window(6, Vector2i(2560, 900)) == Vector2i(1600, 900), "janela limitada pela altura")
	check(Gfx.fit_window(2, Vector2i(2560, 1440)) == Vector2i(1280, 720), "janela sem ampliação")
	var o: Dictionary = Save.d.opcoes
	for opt: Array in Game.OPTS:
		if opt[4] == "Imagem":
			check(o.has(opt[1]) and not Game.opt_text(opt).is_empty(), "padrão para " + str(opt[1]))
	o.quality = Gfx.ALTA
	o.fps = 2
	o.sombra = 1
	o.escala_3d = 2
	o.msaa = 3
	o.detalhe_3d = 1
	o.anisotropia = 2
	Save.apply()
	check(Gfx.shadows == 1 and Gfx.target == 60, "sombra e meta já na primeira aplicação")
	check(is_equal_approx(Gfx.max_scale(), 0.9), "escala manual")
	check(Gfx.msaa_mode() == Viewport.MSAA_4X, "MSAA escolhido")
	var draw := DisplayServer.get_name() != "headless"
	if draw:
		var vp := get_viewport()
		check(vp.anisotropic_filtering_level == Viewport.ANISOTROPY_4X, "filtro de textura")
		check(is_equal_approx(vp.mesh_lod_threshold, 3.35), "distância de detalhe")
		check(vp.msaa_3d == Viewport.MSAA_4X, "MSAA efetivo")
	# Simula um recuo provocado por pressão na GPU. O volume não reinicia a escala.
	Gfx.scale = 0.65
	o.fx = 0.5
	Save.apply()
	check(is_equal_approx(Gfx.scale, 0.65), "preservar o orçamento de GPU ao ajustar o som")
	o.sombra = 2
	Save.apply()
	check(Gfx.shadows == 2 and is_equal_approx(Gfx.scale, 0.9), "reconfiguração imediata da sombra")
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		for mode: int in [1, 2, 3, Gfx.SUPERSAMPLE, Gfx.FSR_CUSTOM]:
			o.reconstrucao = mode
			Save.apply()
			check(Gfx.msaa_mode() == Viewport.MSAA_DISABLED, "MSAA incompatível com " + Gfx.EDGES[mode])
			if mode in [1, Gfx.FSR_CUSTOM]:
				check(is_equal_approx(Gfx.scale, 0.9), "escala de TAA e FSR ajustável")
			elif mode in [2, 3]:
				check(is_equal_approx(Gfx.scale, 0.667 if mode == 2 else 0.588), "escala do perfil de FSR")
			if draw:
				check((get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2) == (mode in [2, 3, Gfx.FSR_CUSTOM]), "FSR 2 efetivo")
				check(get_viewport().use_taa == (mode in [1, Gfx.SUPERSAMPLE]), "uma passagem temporal")
	o.reconstrucao = 0
	Save.apply()
	check(Gfx.msaa_mode() == Viewport.MSAA_4X, "restaurar MSAA após modo temporal")
	var grade := Gfx.broadcast_grade()
	add_child(grade)
	var mat := grade.material as ShaderMaterial
	for id: int in [2, 1, 0]:
		Gfx.profile = id
		Gfx.update_grade(mat)
		if draw:
			await RenderingServer.frame_post_draw
		check(mat.get_shader_parameter("look") == id, "perfil de cor " + Gfx.GRADES[id])
		check(mat.shader.resource_path.ends_with("_cinema.gdshader") == (id == 2), "mipmaps apenas para Cinema")
	print("Imagem e desempenho · %d verificações · %d falhas" % [checks, errors])
	get_tree().quit(int(errors > 0))
