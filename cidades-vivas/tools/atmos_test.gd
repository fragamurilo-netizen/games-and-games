extends Node
## Teste do céu, luz, névoa e clima (cap. 22). Sem tela confere as contas (sol na posição certa
## pela data, lua com fase, neblina fechando a visão, raio com trovão atrasado, filtro de cor).
## Com --out abre a partida e tira fotos na vista isométrica em vários horários e tempos.
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##     --resolution 1600x900 -- --tool=atmos_test --out=/tmp/atmos [--so=iso_13h_sol,...]

var _out := ""
var _only: Array = []
var _fail := false
var _variants: Array = []
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--so="):
			_only = a.substr(5).split(",")
		elif a.begins_with("--variantes="):
			# para ajustar números: --variantes=a;sol_forca=2.0;exposicao_dia=0.9|b;sol_forca=1.6
			for v in a.substr(12).split("|"):
				_variants.append(v.split(";"))
	_run.call_deferred()


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		push_error("atmosfera: " + msg)
		_fail = true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	_test_astro()
	_test_lut()
	_test_weather_fog()
	if _out != "" and DisplayServer.get_name() != "headless":
		await _photos()
	else:
		await _test_in_game()
	if _fail:
		print("atmosfera: FALHOU")
		get_tree().quit(1)
	else:
		print("atmosfera: tudo certo")
		get_tree().quit(0)


func _test_astro() -> void:
	# 2 de março, latitude -23: meio-dia com sol alto ao norte; 6h30 a leste; meia-noite abaixo
	var noon := Atmosphere.solar_dir(-23.0, 61.0, 12.0)
	var morn := Atmosphere.solar_dir(-23.0, 61.0, 6.5)
	var mid := Atmosphere.solar_dir(-23.0, 61.0, 0.0)
	var elev := rad_to_deg(asin(noon.y))
	print("sol: meio-dia %.1f° (norte %.2f), 6h30 leste %.2f alto %.2f, meia-noite %.2f" % [elev, -noon.z, morn.x, morn.y, mid.y])
	_ok(elev > 70.0 and elev < 80.0, "sol do meio-dia de março fora de 70-80°")
	_ok(-noon.z > 0.0, "sol do meio-dia não está ao norte")
	_ok(morn.x > 0.8 and morn.y > 0.0, "sol da manhã não nasce a leste")
	_ok(mid.y < -0.5, "sol da meia-noite acima do horizonte")
	# dezembro: quase a pino; junho: mais baixo
	var dec := rad_to_deg(asin(Atmosphere.solar_dir(-23.0, 355.0, 12.0).y))
	var jun := rad_to_deg(asin(Atmosphere.solar_dir(-23.0, 172.0, 12.0).y))
	print("sol do meio-dia: dezembro %.1f°, junho %.1f°" % [dec, jun])
	_ok(dec > 85.0 and jun < 47.0, "estações erradas no sol")
	# luz do sol: alaranjada no horizonte, branca no alto
	var lo := Atmosphere.transmittance(Atmosphere.solar_dir(-23.0, 61.0, 6.15), 1.4)
	var hi := Atmosphere.transmittance(noon, 1.4)
	print("cor do sol: nascer (%.2f %.2f %.2f), meio-dia (%.2f %.2f %.2f)" % [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z])
	_ok(lo.x > lo.z * 2.0, "nascer do sol não é alaranjado")
	_ok(hi.z > hi.x * 0.7, "meio-dia muito amarelo")
	var sky_noon := Atmosphere.scatter(Vector3(0, 1, 0), noon, 1.4)
	_ok(sky_noon.z > sky_noon.x, "céu do meio-dia não é azul")


func _test_lut() -> void:
	var neutral := Atmosphere.grade(Vector3(0.5, 0.5, 0.5), Vector4.ZERO)
	var gold := Atmosphere.grade(Vector3(0.7, 0.7, 0.7), Vector4(1, 0, 0, 0))
	var nt := Atmosphere.grade(Vector3(0.3, 0.3, 0.3), Vector4(0, 0, 1, 0))
	print("filtro: cinza médio %.3f %.3f %.3f | dourado r-b %.3f | noite b-r %.3f" % [neutral.x, neutral.y, neutral.z, gold.x - gold.z, nt.z - nt.x])
	_ok(absf(neutral.y - 0.5) < 0.05, "filtro mexe demais no cinza médio")
	_ok(gold.x > gold.z + 0.04, "dourado sem calor")
	_ok(nt.z > nt.x + 0.02, "noite sem azul")
	var lut := Atmosphere.make_lut(Vector4.ZERO)
	_ok(lut != null and lut.get_depth() == 17, "tabela de cor não montou")


func _test_weather_fog() -> void:
	var host := Node.new()
	add_child(host)
	var wx := Weather.build(host, 5)
	wx.force("sol")
	var clear := wx.visibility_m()
	wx.force_fog(1.0, 120.0)
	var foggy := wx.visibility_m()
	wx.force_fog(0.0)
	wx.force("temporal")
	var storm := wx.visibility_m()
	print("visibilidade: limpo %.0f m, neblina %.0f m, temporal %.0f m" % [clear, foggy, storm])
	_ok(clear > 10000.0 and foggy < 200.0 and storm < 2000.0, "visibilidade não segue o tempo")
	# garoa existe e está entre nublado e chuva
	_ok(wx.cfg.get("ordem", []).find("garoa") == 2, "garoa fora da ordem do tempo")
	# neblina da manhã: com chuva recente e sem vento, aparece em algum dia de 30
	wx.force("nublado")
	wx.wind = 2.0
	wx.wind_target = 2.0
	var seen := false
	var start := Clock.minutes
	var day0 := floorf(start / 1440.0) * 1440.0
	for d in 30:
		Clock.minutes = day0 + (d + 1) * 1440.0 + 4.2 * 60.0
		wx.last_rain_min = Clock.minutes - 120.0
		wx._fog_step(0.0)
		if wx.fog_target > 0.5:
			seen = true
			break
	Clock.minutes = start
	_ok(seen, "neblina da manhã nunca aparece")
	wx.force_fog(0.0)
	wx.force("sol")
	host.queue_free()


func _test_in_game() -> void:
	## Sem tela: monta a partida, confere que a atmosfera assumiu e que raio vira trovão.
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(5)
	var at := Atmosphere.current
	_ok(at != null and g.sky.atmos == at, "atmosfera não ligada na partida")
	if at == null:
		return
	_ok(g.sky.env.sky.sky_material is ShaderMaterial, "céu não é o shader físico")
	var wx := Weather.current
	wx.force("sol")
	g.sky.fixed_hour = 12.0
	await _frames(3)
	var sun_noon: float = g.sky.sun.light_energy
	_ok(g.sky.sun.visible and sun_noon > 1.0, "sol fraco ao meio-dia (%.2f)" % sun_noon)
	g.sky.fixed_hour = 23.0
	await _frames(3)
	_ok(not g.sky.sun.visible and at.night > 0.9, "noite sem cair")
	g.sky.fixed_hour = 10.0
	wx.force("temporal")
	at.cloud = 1.0
	await _frames(3)
	_ok(g.sky.sun.light_energy < sun_noon * 0.4, "temporal não apaga o sol")
	var n0 := at.thunders.size()
	at.strike(1715.0)
	_ok(at.thunders.size() == n0 + 1 and absf(float(at.thunders[-1][0]) - 5.0) < 0.01, "trovão sem atraso de 5 s a 1715 m")
	var lit := false
	for i in 3:
		await _frames(1)
		lit = lit or at.flash > 0.0
	_ok(lit, "raio sem clarão")
	# O nevoeiro precisa afetar a distância visível sem mudar de projeção.
	wx.force("sol")
	at.cloud = 0.1
	wx.force_fog(0.0)
	await _frames(3)
	var d_clear: float = g.sky.env.fog_density
	var lens: ShaderMaterial = g.camera.outline.material_override
	var clear_haze: Vector4 = lens.get_shader_parameter("haze")
	_ok(is_equal_approx(clear_haze.w, d_clear), "lente sem a densidade do céu limpo")
	wx.force_fog(1.0, 120.0)
	await _frames(3)
	var d_fog: float = g.sky.env.fog_density
	var fog_haze: Vector4 = lens.get_shader_parameter("haze")
	_ok(is_equal_approx(fog_haze.w, d_fog) and not g.sky.env.fog_enabled, "neblina duplicada ou ausente da lente")
	print("névoa isométrica · limpo %.5f, neblina %.5f" % [d_clear, d_fog])
	_ok(d_fog > d_clear and g.sky.env.fog_mode == Environment.FOG_MODE_DEPTH, "neblina sem efeito em profundidade")
	_ok(g.camera.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "projeção alterada pelo clima")
	wx.force_fog(0.0)
	await _frames(3)
	_ok(g.sky.env.fog_density < d_fog, "neblina permanente depois de voltar ao sol")


# ------------------------------------------------------------------ fotos

func _photos() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(30)
	g.hud.visible = false
	var at := Atmosphere.current
	var wx := Weather.current
	var shots := [
		["iso_07h_sol", 45, 7.0, "sol", 0.0, 26.0],
		["iso_13h_sol", 45, 13.0, "sol", 0.0, 26.0],
		["iso_13h_nublado", 45, 13.0, "nublado", 0.0, 26.0],
		["iso_17h40_sol", 45, 17.7, "sol", 0.0, 40.0],
		["iso_21h_noite", 45, 21.0, "sol", 0.0, 26.0],
		["iso_15h_temporal", 45, 15.0, "temporal", 0.0, 26.0],
		["iso_06h30_neblina", 45, 6.5, "nublado", 1.0, 40.0],
		["iso_18h20_hora_azul", 200, 18.35, "sol", 0.0, 30.0],
		["iso_16h_garoa", 200, 16.0, "garoa", 0.0, 30.0],
		["iso_zoom_longe", 200, 9.0, "sol", 0.0, 70.0],
	]
	var base_cfg: Dictionary = at.cfg.duplicate(true)
	if _variants.is_empty():
		_variants = [[""]]
	for vr: Array in _variants:
		at.cfg = base_cfg.duplicate(true)
		for kv: String in vr.slice(1):
			var p := kv.split("=")
			at.cfg[p[0]] = float(p[1])
		var tag := "" if String(vr[0]) == "" else "_" + String(vr[0])
		await _shots(shots, at, wx, tag)


func _shots(shots: Array, at: Atmosphere, wx: Weather, tag: String) -> void:
	for s: Array in shots:
		var nm: String = s[0]
		if not _only.is_empty() and not _only.has(nm):
			continue
		g.camera.zoom = float(s[5])
		g.camera.yaw_deg = float(s[1])
		g.camera._apply(true)
		g.sky.fixed_hour = float(s[2])
		wx.force(String(s[3]))
		wx.force_fog(float(s[4]), 110.0)
		at.cloud = at._target_cloud()
		at._slow_t = 0.0
		at._lut_t = 0.0
		if String(s[3]) == "temporal":
			at.strike(2500.0)
		await _frames(12)
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s%s.png" % [_out, nm, tag])
		print("foto: ", nm, tag)
