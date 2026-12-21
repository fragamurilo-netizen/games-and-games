extends Node
## Regressões do temporal. Roda sem partida completa ou placa de vídeo:
## godot --headless --path . -- --tool=storm_test

var _failed := false


# Sem dispositivo de áudio. O trabalho de síntese e o agendamento são os do jogo.
class ProbeAudio extends WeatherAudio:
	var plays := 0
	var bytes := 0

	func _ready() -> void:
		rng.seed = 4242

	func _play_thunder(_dist: float, data: PackedByteArray) -> void:
		plays += 1
		bytes += data.size()


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error("temporal: " + what)
		_failed = true


func _run() -> void:
	var host := Node3D.new()
	add_child(host)
	var terrain := Terrain.new()
	terrain.setup({"limites": [-65, 0, 65, 240]}, [])
	var ocean := Ocean.build(terrain, host, {"relevo": {"mar_area": [-64, 0, 64, 240]}})
	var wx := Weather.build(host, 2026)
	_test_runoff(wx)
	_test_water(ocean, wx)
	await _test_altitude(host, wx)
	await _test_thunder(host)
	host.queue_free()
	await get_tree().process_frame
	print("temporal: ", "FALHOU" if _failed else "tudo certo")
	get_tree().quit(1 if _failed else 0)


func _test_runoff(wx: Weather) -> void:
	wx.force_stable("sol")
	wx.force("temporal")
	wx.step(2.0)
	_check(wx.wet > 0.0 and wx.puddles < wx.wet, "poças encheram antes do piso molhar")
	var lo := INF
	var hi := 0.0
	for i in 120:
		wx.step(0.5)
		hi = maxf(hi, wx.gust_wind)
		lo = minf(lo, wx.gust_wind)
	_check(hi > lo * 1.2 and wx.puddles == 1.0, "temporal sem rajada ou acúmulo")
	wx.force("sol")
	wx.step(5.0)
	_check(wx.rain == 0.0 and wx.puddles > 0.8, "poças evaporaram com a última gota")
	wx.step(105.0)
	_check(wx.puddles == 0 and wx.wet > 0.0, "escoamento fora de ordem")
	wx.step(240.0)
	_check(wx.wet == 0.0, "piso nunca seca")
	print("rajadas %.2f a %.2f m/s, escoamento antes da secagem" % [lo, hi])


func _test_water(oc: Ocean, wx: Weather) -> void:
	wx.force_stable("temporal")
	_check(oc.condition in ["agitado", "ressaca"], "mar calmo no temporal")
	var total := 0.0
	var base := 0.0
	var gain := oc._squall
	# Compara a mesma onda na mesma fase, isolando a energia da ventania.
	for i in 100:
		oc.t = 0.37 * i
		oc._squall = 0.0
		base += absf(oc.eval_wave(8, 215).eta)
		oc._squall = gain
		total += absf(oc.eval_wave(8, 215).eta)
	_check(total > 1.06 * base, "chuva sem ganho de energia no mar")
	_check(is_equal_approx(float(oc.mat_near.get_shader_parameter("squall")), gain), "shader e física divergem")
	for i in 40:
		oc.add_wake(Vector3(i, 0, 115))
	oc.step(0.01)
	_check(oc._wake_count == Ocean.MAX_WAKES and oc.wakes.front().x == 8.0, "fila de rastros")
	oc.step(9.1)
	_check(oc.mat_near.get_shader_parameter("wake_count") == 0, "rastro expirado ainda desenhado")
	var sea := ShaderMaterial.new()
	sea.shader = load("res://assets/shaders/water_world.gdshader")
	oc.connect_world_sea(sea)
	for point in [Vector3.ZERO, Vector3(12000, 800, 10000), Vector3.ZERO]:
		oc.focus = point
		oc.step(0.0)
		var hole: Vector4 = sea.get_shader_parameter("hole")
		_check(oc.near.visible == (point == Vector3.ZERO), "mar local fora da baía")
		_check(hole == oc.mat_near.get_shader_parameter("window"), "janelas diferentes")
		_check(oc.near.visible == (hole.z > hole.x), "buraco na volta ao litoral")
		if oc.near.visible:
			_check(hole.x <= oc.area.position.x - 38 and hole.z >= oc.area.end.x + 38, "emenda na zona de nado")
	print("altura absoluta média ao largo %.3f m com vento, %.3f m sem rajada" % [total / 100, base / 100])


func _test_altitude(host: Node3D, wx: Weather) -> void:
	var rig := CameraRig.new()
	host.add_child(rig)
	rig.focus = Vector3(4100, 890, -15033)
	var fx := WeatherFx.build(host, null)
	fx.set_process(false)
	if DisplayServer.get_name() == "headless":
		fx._build_rain()
	else:
		await get_tree().process_frame
	wx.force_stable("chuva")
	fx.step(0.01)
	_check(fx.rain_ps.emitting and fx.rain_ps.global_position.y > 900, "chuva abaixo do morro")
	rig.indoor = true
	fx.step(0.01)
	_check(not fx.rain_ps.visible and not fx.rain_ps.emitting, "chuva dentro de casa")


func _test_thunder(host: Node3D) -> void:
	var sound := ProbeAudio.new()
	host.add_child(sound)
	var queue := [[5.0, 1715.0]]
	var limit := Time.get_ticks_msec() + 10000
	sound.step(0.016, 1.0, 15.0, queue)
	while not sound._pending.is_empty() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
		sound.step(0.016, 1.0, 15.0, queue)
	_check(sound.plays == 0, "trovão antes de chegar o som")
	for i in 60:
		queue[0][0] = -0.016 * i
		sound.step(0.016, 1.0, 15.0, queue)
	_check(sound.plays == 1 and sound.bytes > 0, "trovão repetido ou sem áudio")
	print("trovão em 60 quadros: %d reprodução, %d bytes" % [sound.plays, sound.bytes])
