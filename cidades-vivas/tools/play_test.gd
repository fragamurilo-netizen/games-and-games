extends Node
## Abre a partida de verdade e passeia por ela: rua com interface, gente de perto, dentro de um
## prédio (recorte), binóculo com dossiê, dirigindo, polícia atrás e noite. Sem --out só roda
## alguns segundos e confere se nada quebrou (serve no CI).
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=play_test --out=/tmp/jogo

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


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	print("partida montada em %d ms" % (Time.get_ticks_msec() - t0))
	var pl: Player = g.player
	await _frames(40)
	await _shot("01_rua")
	if g.state_map:
		g.state_map.open()
		await _frames(5)
		await _shot("00_mapa_estado")
		assert(g.state_map.size.x > 100.0 and g.state_map.size.y > 100.0, "mapa do estado sem tamanho")
		g.state_map.close()
	# anda um pouco (entrada simulada)
	Input.action_press("mover_frente")
	await _frames(30)
	Input.action_release("mover_frente")
	# perto de gente: põe a câmera onde há mais corpos
	var best := Vector3.ZERO
	var bn := -1
	for p: Person in g.sim.people:
		var n := 0
		for o: Person in g.sim.people:
			if o.pos.distance_to(p.pos) < 10.0 and o.state != Person.AWAY and o.bid < 0:
				n += 1
		if n > bn and p.bid < 0 and p.state != Person.AWAY:
			bn = n
			best = p.pos
	pl.global_position = g.sidewalk_near(best)
	g.camera.zoom = 12.0
	g.camera.set_target(pl)
	await _frames(60)
	await _shot("02_gente")
	# binóculo em alguém
	var target: NpcBody = null
	for nb: NpcBody in g.npcs.bodies.values():
		if nb.person.is_adult() and nb.person.alive():
			target = nb
			break
	if target:
		pl.binoculars = true
		g.hud.show_person(target.person)
		await _frames(10)
		await _shot("03_binoculo")
		pl.binoculars = false
		g.hud.show_person(null)
	# dentro da padaria (recorte)
	for b: Building in g.city.buildings:
		if str(b.lot.get("predio", "")) == "padaria":
			pl.global_position = b.entrance_inside + Vector3(0, 0.2, 0)
			pl.rotation.y = 0.0
	g.camera.zoom = 16.0
	await _frames(40)
	await _shot("04_padaria")
	# dirigindo um carro estacionado
	var car: Vehicle = null
	for v: Vehicle in g.traffic.parked:
		if is_instance_valid(v) and v.kind in ["sedan", "hatch", "suv"]:
			car = v
			break
	if car:
		pl.global_position = car.exit_point()
		await _frames(5)
		pl._try_enter_vehicle()
		for frame in 180:
			if pl.mode != Player.BOARDING:
				break
			await get_tree().physics_frame
		for i in 90:
			car.drive(1.0 / 30.0, 1.0, 0.0, 0.0 if i < 60 else 0.6, false)
			pl.global_position = car.global_position
			await get_tree().process_frame
		await _shot("05_dirigindo")
		Input.action_press("freio_mao")
		for frame in 180:
			if car.can_board():
				break
			await get_tree().physics_frame
		Input.action_release("freio_mao")
		pl._exit_vehicle()
		for frame in 120:
			if pl.mode != Player.BOARDING:
				break
			await get_tree().physics_frame
		# Porta bloqueada por pedestre ou muro deixa o jogador no carro (é a regra do jogo) e o
		# resto do teste precisa dele a pé.
		if pl.mode != Player.FOOT:
			print("saída bloqueada, modo %d: tirando o jogador do carro" % pl.mode)
			pl._exit_vehicle(true)
	# crime e polícia
	await _frames(5)
	g.crime.commit("disparo", pl.global_position)
	g.crime._spawn_t = 0.0
	await _frames(150)
	await _shot("06_policia")
	print("procurado: %d estrelas, %d policiais, %d viaturas" % [g.crime.wanted, g.crime.cops.size(), g.crime.cars.size()])
	g.crime.clear()
	# mar: cai na água funda, tem de nadar e boiar na onda
	if g.city.ocean:
		var oc: Ocean = g.city.ocean
		var sp := Vector3(10, 0, g.city.terrain.water_z + 60.0)
		# se o carro parou sem espaço para abrir a porta, o jogador ainda está dentro dele
		pl.release_for_teleport()
		pl.global_position = Vector3(sp.x, g.city.terrain.height(sp.x, sp.z) + 0.1, sp.z)
		g.camera.zoom = 16.0
		g.camera.set_target(pl)
		await _frames(90)
		var surf := oc.height_at(pl.global_position.x, pl.global_position.z)
		print("mar: nadando=%s, pés %.2f, água %.2f, fôlego %.2f" % [pl.swim.state == Swimmer.SWIM, pl.global_position.y, surf, pl.swim.stamina])
		if pl.swim.state != Swimmer.SWIM:
			printerr("ERROR: jogador na água funda não está nadando")
		await _shot("08_mar")
		pl.global_position = g.sidewalk_near(Vector3(0, 0, 30))
		await _frames(10)
	# noite
	Clock.advance(fposmod(21.0 - Clock.hour_f(), 24.0) * 60.0)
	pl.global_position = g.sidewalk_near(Vector3(-35, 0, 22))
	g.camera.zoom = 26.0
	await _frames(60)
	await _shot("07_noite")
	print("corpos na tela: %d, moradores: %d, carros: %d" % [g.npcs.bodies.size(), g.sim.people.size(), g.traffic.cars.size()])
	print("teste da partida ok em %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()
