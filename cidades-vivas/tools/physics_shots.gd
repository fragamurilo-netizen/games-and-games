extends Node
## Fotos da física nova na partida de verdade: levantar do chão, debruçar e encostar,
## carro amassado com o para-choque no chão, hidrante esguichando, vitrine e cerca quebradas.
##   VK_ICD_FILENAMES=... xvfb-run -a -s "-screen 0 1600x900x24" godot --path . \
##     --rendering-driver vulkan --resolution 1600x900 -- --tool=physics_shots --out=/tmp/fis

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
	await _frames(2)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	var pl: Player = g.player
	Clock.minutes = 11.0 * 60.0
	await _frames(30)
	# --- levantar: derruba um adulto e fotografa a sequência
	var target: NpcBody = null
	for i in 60:
		for nb: NpcBody in g.npcs.bodies.values():
			if nb.person.is_adult() and nb.person.alive() and nb.person.bid < 0:
				target = nb
				break
		if target:
			break
		await _frames(5)
	if target:
		var base := target.global_position
		pl.global_position = base + Vector3(-2.5, 0.0, -2.5)
		target.person.state = Person.IDLE
		target.person.path = PackedVector3Array()
		g.camera.zoom = 6.0
		g.camera.set_target(target)
		await _frames(20)
		target.knock_down(Vector3(0, 0, -1) * 140.0 + Vector3.UP * 30.0)
		var t := 0
		while target.ragdoll.active and t < 400:
			await _frames(1)
			t += 1
		await _frames(20)
		await _shot("01_no_chao")
		target.person.act_until = Clock.minutes
		var shots := 0
		for i in 160:
			await _frames(1)
			if target.getting_up() and i % 14 == 0 and shots < 4:
				shots += 1
				await _shot("02_levantando_%d" % shots)
		await _shot("03_de_pe")
	# --- debruçar num parapeito / balcão e encostar na parede
	var lean := _find_lean(pl, "debrucado")
	if not lean.is_empty():
		pl.global_position = lean["pos"]
		g.camera.zoom = 5.0
		g.camera.set_target(pl)
		await _frames(150)
		await _shot("04_debrucado")
	var wall := _find_lean(pl, "encostado")
	if not wall.is_empty():
		pl.global_position = wall["pos"]
		await _frames(150)
		await _shot("05_encostado")
	# --- carro batendo de frente no muro de um prédio: lataria amassada e peças no chão
	var car := Vehicle.new()
	car.setup(DB.vehicles["sedan"], Color(0.15, 0.35, 0.7))
	g.world.add_child(car)
	var hyd: Breakable = null
	for b: Breakable in g.city.breakables:
		if b.obj_id == "hidrante":
			hyd = b
			break
	if hyd:
		# o hidrante: o carro vem de 14 m a 50 km/h
		var fwd := Vector3(0, 0, 1)
		car.global_position = hyd.global_position - fwd * 14.0 + Vector3(0.3, 0, 0)
		car.rotation.y = 0.0
		car.set_mode(Vehicle.PLAYER)
		car.driver_id = -2
		car.speed = 50.0 / 3.6
		pl.global_position = car.global_position + Vector3(4, 0, 0)
		g.camera.zoom = 9.0
		g.camera.set_target(car)
		for i in 70:
			car.drive(1.0 / 60.0, 0.0, 0.4 if i > 30 else 0.0, 0.0, false)
			await get_tree().physics_frame
		await _frames(40)
		await _shot("06_hidrante_esguicho")
	# a vitrine mais perto e a cerca da praia
	var pane: Breakable = null
	for b: Building in g.city.buildings:
		if not b.breakables.is_empty():
			pane = b.breakables[0]
			break
	if pane:
		pane.hit(40.0, pane.global_position - pane.global_transform.basis.z * 2.0)
		pl.global_position = pane.global_position - pane.global_transform.basis.z * 2.5 + Vector3(0, -1.0, 0)
		g.camera.zoom = 6.0
		g.camera.set_target(pl)
		await _frames(60)
		await _shot("07_vitrine_quebrada")
	for b: Breakable in g.city.breakables:
		if b.obj_id == "cerca_madeira":
			b.shatter(Vector3(0, 0, 4))
			pl.global_position = b.global_position + Vector3(2.5, 0, -3.0)
			g.camera.zoom = 7.0
			g.camera.set_target(pl)
			await _frames(70)
			await _shot("08_cerca_quebrada")
			break
	# carro amassado de perto
	if is_instance_valid(car):
		car.damage.hit(car.global_transform * Vector3(0.5, 0.7, 2.2), -car.global_transform.basis.z, 14.0)
		car.damage.hit(car.global_transform * Vector3(-0.9, 0.7, 0.6), car.global_transform.basis.x, 7.0)
		pl.global_position = car.global_position + Vector3(3, 0, 3)
		g.camera.zoom = 5.0
		g.camera.set_target(car)
		await _frames(60)
		await _shot("09_carro_amassado")
	get_tree().quit(0)


func _find_lean(pl: Player, pose: String) -> Dictionary:
	## Procura, perto das portas dos prédios, um ponto onde o FootContact acha esse apoio.
	for b: Building in g.city.buildings:
		var e := b.entrance_world
		for k in 40:
			var a := k * 0.7
			var p := e + Vector3(cos(a), 0, sin(a)) * (1.0 + k * 0.15)
			pl.global_position = p + Vector3(0, 0.05, 0)
			var l := FootContact.find_lean(pl)
			if String(l.get("pose", "")) == pose:
				return {"pos": pl.global_position}
	return {}
