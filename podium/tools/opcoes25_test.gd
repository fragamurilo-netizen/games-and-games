extends Node
## bash tools/run.sh opcoes25_test
const Game := preload("res://scripts/core/game.gd")
const UHD := Vector2i(3840,2160)
var checks := 0
var bad := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", label)


func _ready() -> void:
	Save.dry = true
	var opt: Dictionary = Save.d.opcoes
	var keys := {}
	for entry: Array in Game.OPTS:
		if entry[4] not in ["Tela","Imagem"]:
			continue
		var key: String = entry[1]
		check(opt.has(key) and not keys.has(key) and not Game.opt_text(entry).is_empty(),"opção única e legível " + key)
		if entry[2] == "l":
			check(entry[3].size() > int(Save.padrao[key]),"padrão válido de " + key)
		keys[key] = true
	check(Gfx.FPS_NAMES.size() == Gfx.FPS.size() and Gfx.FPS[3] == 120, "metas de versões anteriores")
	check(Gfx.fit_window(6,UHD) == UHD and Gfx.oversample(UHD) == 1.0,"saída 4K e teto de SSAA")
	check(Gfx.oversample(Vector2(1920,1080)) == 2.0,"superamostragem em 1080p")
	var old := opt.duplicate()
	old.erase("nitidez_fsr")
	old.erase("escala_min")
	Gfx.configure(old)
	check(Gfx.min_option == 0 and Gfx.sharp_option == 0,"perfil antigo sem as novas chaves")
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	opt.quality = Gfx.ALTA
	opt.fps = 2
	opt.msaa = Gfx.FXAA
	Save.apply()
	check(Gfx.msaa_mode() == Viewport.MSAA_DISABLED and Gfx.screen_aa() == Viewport.SCREEN_SPACE_AA_FXAA,"FXAA isolado")
	opt.msaa = Gfx.SMAA
	Save.apply()
	check(Gfx.aa_label() == ("SMAA" if forward else "FXAA") and Gfx.msaa_mode() == Viewport.MSAA_DISABLED, "SMAA e alternativa compatível")
	if forward:
		opt.reconstrucao = Gfx.FSR_FAST
		Save.apply()
		check(Gfx.scene_size(UHD) == Vector2i(1920,1080) and Gfx.target == 0, "FSR 2 desempenho a 4K")
		check(Gfx.screen_aa() == Viewport.SCREEN_SPACE_AA_DISABLED and Gfx.aa_label() == "FSR 2", "sem AA duplo")
		check(not TelasInicio.option_note("msaa").is_empty() and opt.msaa == Gfx.SMAA,"preserva a escolha de AA espacial")
		opt.reconstrucao = Gfx.FSR_NATIVE
		Save.apply()
		check(Gfx.scene_size(UHD) == UHD and Gfx.target == 0, "FSR 2 nativo sem reduzir escala")
		opt.reconstrucao = Gfx.FSR_CUSTOM
		opt.nitidez_fsr = 1
		Save.apply()
		var soft := Gfx.sharpness_value()
		opt.nitidez_fsr = 4
		Save.apply()
		check(Gfx.sharpness_value() == 0.0 and soft > 0.0,"orientação do filtro de nitidez")
	opt.reconstrucao = 0
	opt.escala_min = 3
	Save.apply()
	check(Gfx.target == 60 and Gfx.aa_label() == ("SMAA" if forward else "FXAA"),"restaura meta e AA espaciais")
	var monitor := Gfx.new()
	for i in 360:
		Gfx.scale = monitor.adapt(1.0 / 60.0,38.0)
	check(is_equal_approx(Gfx.scale,0.75) and Gfx.scene_size(UHD) == Vector2i(2880,1620),"piso de resolução sob carga")
	for i in 480:
		Gfx.scale = monitor.adapt(1.0 / 60.0,4.0)
	check(is_equal_approx(Gfx.scale,1.0),"recupera resolução nativa")
	opt.escala_3d = 7
	Save.apply()
	check(Gfx.min_scale(Gfx.max_scale()) == 0.5,"escala mínima respeita teto inferior")
	opt.limite = 1
	check(TelasInicio.option_note("fps").contains("30 fps"),"aviso de limite inferior à meta")
	monitor.free()
	print("Opções de vídeo · %d verificações · %d falhas" % [checks,bad])
	get_tree().quit(int(bad > 0))
