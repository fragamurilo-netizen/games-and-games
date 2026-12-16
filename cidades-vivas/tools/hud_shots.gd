extends Node
## Fotos da interface: abertura, HUD a pé com destino marcado e avisos, dirigindo com o
## velocímetro e a rota do GPS, roda de armas aberta e câmera inclinada. Sem --out só confere
## que nada quebra (velocímetro marca, rota existe, roda abre e fecha, câmera inclina).
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=hud_shots --out=/tmp/hud

var _out := ""
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	printerr("ERROR: " + msg)


func _run() -> void:
	# abertura sozinha
	var title := TitleScreen.new()
	add_child(title)
	await _frames(150)
	await _shot("00_abertura")
	title._sel = 2
	title._activate()
	await _frames(5)
	await _shot("00b_opcoes")
	title.queue_free()
	await _frames(2)
	# partida
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var pl: Player = g.player
	var hud: Hud = g.hud
	await _frames(40)
	# destino longe, do outro lado da cidade
	var far := Vector3.ZERO
	var bd := 0.0
	for st: Dictionary in g.city.bus_stops:
		var d: float = (st["pos"] as Vector3).distance_to(pl.global_position)
		if d > bd:
			bd = d
			far = st["pos"]
	hud.set_waypoint(far)
	hud.toast("Polícia chegando!", "crime")
	hud.toast("Aperte E perto de uma porta para entrar. Segure E para arrombar.", "info")
	hud.toast("Comprou Café coado  −R$ 6", "dinheiro")
	hud.toast("Assalto: +R$ 180", "dinheiro")
	hud.set_prompt("E  Interagir     F  Entrar no veículo     T  Chamar táxi")
	g.crime.wanted = 2
	await _frames(70)
	await _shot("01_a_pe")
	if hud.route.size() < 2 or hud.route_len <= 0.0:
		_fail("rota do GPS vazia")
	print("rota: %d pontos, %.0f m" % [hud.route.size(), hud.route_len])
	g.crime.wanted = 0
	# roda de armas
	Input.action_press("roda_armas")
	await _frames(12)
	if not hud.wheel.is_open:
		_fail("segurar Tab não abriu a roda de armas")
	hud.wheel.warp_hover(2)
	await _shot("02_roda_armas")
	hud.wheel.close(false)
	Input.action_release("roda_armas")
	await _frames(2)
	if absf(Engine.time_scale - 1.0) > 0.01:
		_fail("roda fechou e o tempo não voltou ao normal")
	# dirigindo
	var car: Vehicle = null
	for v: Vehicle in g.traffic.parked:
		if is_instance_valid(v) and v.kind in ["sedan", "hatch", "suv"]:
			car = v
			break
	if car:
		pl.global_position = car.exit_point()
		await _frames(5)
		pl._try_enter_vehicle()
		car.set_lights(true)
		# põe o carro numa faixa comprida e livre, apontado para frente (+Z é a frente)
		for e: RoadNet.Edge in g.traffic.net.edges:
			if e.kind == 0 and e.length > 90.0 and e.vehicles.is_empty():
				var a := e.pts[0]
				var b := e.pts[e.pts.size() - 1]
				var dir := (b - a).normalized()
				car.global_transform = Transform3D(Basis.looking_at(-dir), a + dir * 6.0 + Vector3(0, 0.05, 0))
				pl.global_position = car.global_position
				g.camera.set_target(pl)
				break
		await _frames(5)
		var top := 0.0
		# acelera de verdade (o Player lê a entrada e dirige o carro)
		Input.action_press("mover_frente")
		for i in 240:
			top = maxf(top, hud.speedo.kmh)
			await get_tree().process_frame
			if hud.speedo.kmh > 45.0:
				break
		await _shot("03_dirigindo")
		Input.action_release("mover_frente")
		print("velocímetro: máx %d km/h; agora %d km/h, marcha %s, giro %.2f" % [int(top), int(hud.speedo.kmh), hud.speedo.gear, hud.speedo.rpm])
		if not hud.speedo.visible or top < 5.0:
			_fail("velocímetro não apareceu ou não marcou")
		Input.action_press("freio_mao")
		for frame in 180:
			if car.can_board():
				break
			await get_tree().physics_frame
		Input.action_release("freio_mao")
		pl._exit_vehicle()
		await _frames(5)
	# câmera inclinada e girada com o mouse
	g.camera.orbit(Vector2(-160, -60))
	await _frames(40)
	await _shot("04_camera_baixa")
	print("câmera: inclinação %.1f°, giro %.1f°" % [g.camera.pitch_deg, g.camera.yaw_deg])
	if absf(g.camera.pitch_deg - CameraRig.PITCH) < 5.0:
		_fail("câmera não inclinou")
	g.camera.orbit(Vector2(0, 150))
	await _frames(40)
	await _shot("05_camera_alta")
	g.camera.reset_view()
	await _frames(30)
	if absf(g.camera.pitch_deg - CameraRig.PITCH) > 0.1:
		_fail("Home não voltou a câmera ao padrão")
	# mapa com o destino marcado
	if g.state_map:
		g.state_map.open()
		await _frames(5)
		await _shot("06_mapa_destino")
		g.state_map.close()
	print("fotos da interface ok")
	get_tree().quit()
