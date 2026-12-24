extends Node
## Direção e batidas (GDD cap. 12.2). Roda no CI, sem tela:
##   1. pátio: subir o meio-fio na diagonal não é batida; rampa de 15% sobe sem raspar; cair de
##      uma beirada de 2 m cai com gravidade e aterrissa; raspar de lado no muro tira pouco e
##      não solta peça; bater num carro estacionado o empurra e amassa os dois; carro do
##      trânsito batido sai do trânsito e desliza;
##   2. a fatia de Porto Aurora: piloto automático seguindo as faixas não bate em nada;
##   3. Costa Verde: ruas, avenidas e rodovias sorteadas, mais as que têm ponte e túnel,
##      percorridas de ponta a ponta sem bater, sem perder lataria e sem cair da via.
##   godot --headless --path . -- --tool=drive_test [--vias=14] [--so=patio|fatia|costa] [--verbose]

var g: Node
var _fails := 0
var _n_roads := 14
var _verbose := false
var _only := ""          # --so=patio|fatia|costa
var _ids: Array[int] = []  # --ids=451,2170: só estas vias da costa (para repetir as que falharam)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vias="):
			_n_roads = int(a.substr(7))
		elif a.begins_with("--ids="):
			for t in a.substr(6).split(",", false):
				_ids.append(int(t))
		elif a == "--verbose":
			_verbose = true
		elif a.begins_with("--so="):
			_only = a.substr(5)
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	if _only in ["", "patio"]:
		await _yard_tests()
	if _only == "patio":
		get_tree().quit(1 if _fails > 0 else 0)
		return
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(20)
	g.player.global_position = Vector3(0, -200, 0)
	g.player.set_physics_process(false)
	# sem os carros do mapa gerado (RegionTraffic): o teste é o mundo, não o trânsito
	if g.region_traffic:
		g.region_traffic.set_physics_process(false)
		for v: Vehicle in g.region_traffic.vehicles():
			v.queue_free()
		g.region_traffic.cars.clear()
	# nem os moradores do mapa gerado (o piloto automático do teste não freia para pedestre)
	if g.region:
		g.region.set_process(false)
		if g.region.holder:
			for c in g.region.holder.get_children():
				c.queue_free()
	if _only in ["", "fatia"]:
		await _slice_test()
	if _only == "fatia":
		pass
	elif g.costa:
		await _costa_test()
	else:
		_fail("Costa Verde não carregou")
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("direção ok")
		get_tree().quit(0)


# ------------------------------------------------------------------ pátio

func _box(parent: Node3D, size: Vector3, xf: Transform3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	parent.add_child(b)
	b.global_transform = xf
	return b


func _car(parent: Node3D, kind: String, at: Vector3, yaw := 0.0, mode := Vehicle.PLAYER) -> Vehicle:
	var v := Vehicle.new()
	v.setup(DB.vehicles[kind], Color(0.2, 0.3, 0.7))
	parent.add_child(v)
	v.global_position = at
	v.rotation.y = yaw
	v.set_mode(mode)
	if mode == Vehicle.PLAYER:
		v.driver_id = -2
	return v


## Dirige com o pé no acelerador até `kmh` e o volante parado, contando batidas.
func _run_car(v: Vehicle, kmh: float, frames: int, steer := 0.0) -> Array:
	var hits: Array = []
	var cb := func(imp: float, other: Object) -> void: hits.append([imp, other])
	v.crashed.connect(cb)
	for i in frames:
		var thr := 1.0 if v.speed < kmh / 3.6 else 0.0
		v.drive(1.0 / 60.0, thr, 0.0, steer, false)
		await get_tree().physics_frame
	v.crashed.disconnect(cb)
	return hits


func _door_and_damage_test(yard: Node3D) -> void:
	var at := Vector3(5050, 0, 5000)
	var car := _car(yard, "fastback_turbo", at, PI * 0.5, Vehicle.PARKED)
	var pl := Player.new()
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	pl.collision_mask = 1 | Vehicle.LAYER_VEHICLE
	pl._walk_shape = CapsuleShape3D.new()
	pl._walk_shape.radius = 0.3
	pl._walk_shape.height = 1.75
	yard.add_child(pl)
	pl.global_position = car.exit_point()
	await _frames(2)
	if pl._door_distance(car) >= 1.0 or pl._car_exit(car).distance_to(pl.global_position) > 0.12:
		_fail("porta livre do motorista não reconhecida")
	car.speed = 5.0
	if is_finite(pl._door_distance(car)):
		_fail("aceitou entrada em movimento")
	car.speed = 0.0
	for side: float in [1.0, -1.0]:
		var wall := car.to_global(Vector3(side * (car.width * 0.5 + 0.25), 1, 0))
		_box(yard, Vector3(4, 2, 0.1), Transform3D(Basis.IDENTITY, wall))
		await _frames(2)
		var exit := pl._car_exit(car)
		if side > 0 and (not exit.is_finite() or car.to_local(exit).x >= 0 or is_finite(pl._door_distance(car))):
			_fail("parede na porta do motorista não desviou a saída para o outro lado")
		if side < 0 and exit.is_finite():
			_fail("aceitou saída com as duas portas bloqueadas")
	var point := car.to_global(Vector3(car.width * 0.49, 0.65, 0))
	var original := car.parts.body.mesh
	for i in 3:
		car.damage_at(point, -car.global_basis.x, 4.0)
	if car.damage.dents != 1 or float(car.damage.region.esquerda) != 4.0 or original == car.parts.body.mesh:
		_fail("contato contínuo deve amassar só uma vez e preservar o molde")
	car.damage_at(car.to_global(Vector3(0, 0.55, car.length * 0.49)), -car.global_basis.z, 6.0)
	if car.damage.dents != 2:
		_fail("impacto frontal ignorado após batida lateral")
	var bumper: Node3D = car.parts.loose.frente[0]
	var twin := _car(yard, car.kind, at + Vector3(10, 0, 0), 0.0, Vehicle.PARKED)
	if twin.plate == car.plate or twin.parts.body.mesh == car.parts.body.mesh:
		_fail("o mesmo modelo deve ter placa e danos independentes")
	car.damage_at(car.to_global(Vector3(0, 0.55, car.length * 0.49)), -car.global_basis.z, 18.0)
	if not bumper.get_parent() is RigidBody3D or (bumper.get_node("placa") as Label3D).text != car.plate:
		_fail("a placa não acompanhou o para-choque solto")
	twin.queue_free()
	pl.queue_free()
	car.queue_free()


func _yard_tests() -> void:
	var yard := Node3D.new()
	add_child(yard)
	yard.position = Vector3(5000, 0, 5000)
	_box(yard, Vector3(600, 1, 600), Transform3D(Basis.IDENTITY, Vector3(5000, -0.5, 5000)))
	await _door_and_damage_test(yard)
	# meio-fio de 15 cm com calçada larga, atravessado em diagonal a 25 km/h
	_box(yard, Vector3(40, 0.15, 8), Transform3D(Basis.IDENTITY, Vector3(5000, 0.075, 5020)))
	var c1 := _car(yard, "sedan", Vector3(4990, 0, 5005), deg_to_rad(35.0))
	await _frames(2)
	c1.speed = 25.0 / 3.6
	var h1 := await _run_car(c1, 25.0, 130)
	print("meio-fio na diagonal a 25 km/h: batidas %d, lataria %.0f, altura no fim %.2f m, velocidade %.0f km/h" % [h1.size(), c1.health, c1.global_position.y, c1.speed * 3.6])
	if h1.size() > 0 or c1.health < 100.0:
		_fail("subir o meio-fio virou batida")
	if c1.global_position.z > 5017.0 and c1.global_position.z < 5023.0 and absf(c1.global_position.y - 0.15) > 0.05:
		_fail("o carro não ficou em cima da calçada (y=%.2f)" % c1.global_position.y)
	if c1.speed < 15.0 / 3.6:
		_fail("o meio-fio segurou o carro como um muro")
	# rampa de 15% (8,5°) de 30 m e um platô no alto; o carro sobe a 40 km/h sem raspar
	var ang := atan(0.15)
	var rb := Basis(Vector3.RIGHT, -ang)
	_box(yard, Vector3(8, 1, 30.0 / cos(ang)), Transform3D(rb, Vector3(5060, 2.25, 5015) + rb * Vector3(0, -0.5, 0)))
	_box(yard, Vector3(8, 1, 20), Transform3D(Basis.IDENTITY, Vector3(5060, 4.0, 5040)))
	var c2 := _car(yard, "hatch", Vector3(5060, 0, 4985))
	await _frames(2)
	c2.speed = 40.0 / 3.6
	var h2 := await _run_car(c2, 40.0, 260)
	print("rampa de 15%% a 40 km/h: batidas %d, lataria %.0f, altura %.2f m (platô a 4,5 m)" % [h2.size(), c2.health, c2.global_position.y])
	if h2.size() > 0 or c2.health < 100.0:
		_fail("a rampa virou batida")
	if c2.global_position.z > 5032.0 and absf(c2.global_position.y - 4.5) > 0.1:
		_fail("o carro não subiu a rampa (y=%.2f)" % c2.global_position.y)
	# beirada: platô de 2 m que acaba; o carro cai com gravidade
	_box(yard, Vector3(8, 2, 30), Transform3D(Basis.IDENTITY, Vector3(5100, 1.0, 5000)))
	var c3 := _car(yard, "sedan", Vector3(5100, 2.0, 4995))
	await _frames(2)
	c3.speed = 30.0 / 3.6
	var low := 99.0
	var air_frames := 0
	for i in 220:
		c3.drive(1.0 / 60.0, 1.0 if c3.speed < 30.0 / 3.6 else 0.0, 0.0, 0.0, false)
		await get_tree().physics_frame
		if c3.global_position.z > 5016.0 and c3.global_position.y > 0.05:
			air_frames += 1
		low = minf(low, c3.global_position.y)
	print("beirada de 2 m a 30 km/h: %d quadros no ar, chegou ao chão (y=%.2f), lataria %.0f" % [air_frames, low, c3.health])
	if air_frames < 15:
		_fail("o carro desceu a beirada flutuando, sem cair (%d quadros)" % air_frames)
	if low > 0.05:
		_fail("o carro não chegou ao chão depois da beirada")
	# raspada: muro comprido, carro a 40 km/h entrando 15° contra ele
	_box(yard, Vector3(0.4, 2.0, 60), Transform3D(Basis.IDENTITY, Vector3(5140, 1.0, 5030)))
	var c4 := _car(yard, "sedan", Vector3(5137.6, 0, 5000), deg_to_rad(15.0))
	await _frames(2)
	c4.speed = 40.0 / 3.6
	var h4 := await _run_car(c4, 40.0, 120)
	print("raspada no muro a 40 km/h e 15°: lataria %.0f, peças soltas %s, velocidade no fim %.0f km/h" % [c4.health, c4.damage.dropped, c4.speed * 3.6])
	if c4.health < 92.0:
		_fail("raspar de lado tirou lataria demais (%.0f)" % c4.health)
	if not c4.damage.dropped.is_empty():
		_fail("raspar de lado soltou peças")
	if c4.speed < 20.0 / 3.6:
		_fail("raspar de lado parou o carro")
	# carro estacionado: batida de frente a 40 km/h empurra e amassa os dois
	var parked := _car(yard, "sedan", Vector3(5180, 0, 5020), PI * 0.5, Vehicle.PARKED)
	var c5 := _car(yard, "sedan", Vector3(5180, 0, 5000))
	await _frames(2)
	var p0 := parked.global_position
	c5.speed = 40.0 / 3.6
	var h5 := await _run_car(c5, 40.0, 100)
	for i in 120:
		c5.drive(1.0 / 60.0, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	var pushed := parked.global_position.distance_to(p0)
	print("batida num estacionado a 40 km/h: ele andou %.1f m, lataria %.0f / %.0f, batidas %d" % [pushed, c5.health, parked.health, h5.size()])
	if pushed < 1.0:
		_fail("o carro estacionado não foi empurrado")
	if c5.health >= 100.0 or parked.health >= 100.0:
		_fail("a batida entre carros não amassou os dois")
	if c5.health < 60.0:
		_fail("bater num carro a 40 km/h tirou lataria demais (%.0f)" % c5.health)
	# carro do trânsito (sem Traffic aqui): levou a batida, sai deslizando
	var ai := _car(yard, "hatch", Vector3(5220, 0, 5020), PI * 0.5, Vehicle.AI)
	var c6 := _car(yard, "suv", Vector3(5220, 0, 5000))
	await _frames(2)
	var a0 := ai.global_position
	c6.speed = 30.0 / 3.6
	await _run_car(c6, 30.0, 140)
	print("batida num carro do trânsito: modo %d, andou %.1f m" % [ai.mode, ai.global_position.distance_to(a0)])
	if ai.mode == Vehicle.AI or ai.global_position.distance_to(a0) < 0.5:
		_fail("o carro do trânsito não reagiu à batida")
	# moto sobe o meio-fio também
	var m := _car(yard, "moto", Vector3(5010, 0, 5005), deg_to_rad(20.0))
	await _frames(2)
	m.speed = 20.0 / 3.6
	var hm := await _run_car(m, 20.0, 100)
	print("moto no meio-fio: batidas %d, lataria %.0f" % [hm.size(), m.health])
	if hm.size() > 0:
		_fail("a moto bateu no meio-fio")
	yard.queue_free()
	await _frames(2)


# ------------------------------------------------------------------ fatia

func _slice_test() -> void:
	var tr: Traffic = g.traffic
	var net: RoadNet = tr.net
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# sem trânsito: aqui o teste é o mundo (o piloto automático não freia para outro carro)
	tr.set_physics_process(false)
	for c: Traffic.Car in tr.cars:
		if is_instance_valid(c.v):
			c.v.queue_free()
	tr.cars.clear()
	await _frames(2)
	var v: Vehicle = tr.make_vehicle("sedan")
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	g.camera.set_target(v)
	var hits := [0]
	var where := [0, 0.0]
	var against := {}          # no que bateu, para a falha dizer
	v.crashed.connect(func(_i: float, o: Object) -> void:
		hits[0] += 1
		var what := String((o as Node).name) if o is Node else str(o)
		if o is NpcBody:
			var who := (o as NpcBody).person
			what = "pessoa %d, %d anos, estado %d, %s, saindo do assento %.1f s, em %s" % [who.id, who.age, who.state, (o as NpcBody).anim.pose, who.rising, who.pos.snapped(Vector3.ONE * 0.1)]
		against[what] = int(against.get(what, 0)) + 1
		if _verbose:
			var ee: RoadNet.Edge = net.edges[where[0]]
			var q := ee.point_at(where[1])
			print("  batida na fatia contra %s em %s; aresta %d (tipo %d, %s), %.1f m da linha, vel %.1f" % [o, v.global_position, ee.id, ee.kind, ee.turn, Vector2(q.x - v.global_position.x, q.z - v.global_position.z).length(), v.speed]))
	var starts: Array = []
	for e: RoadNet.Edge in net.edges:
		if e.kind == 0 and e.length > 30.0:
			starts.append(e.id)
	var dist := 0.0
	var t := 0.0
	var edge: int = starts[0]
	var s := 0.0
	_place_on(v, net.edges[edge], 3.0)
	var last := v.global_position
	var hops := 0
	var plan := _pick_next(net, edge, rng)
	while t < 60.0:
		var e: RoadNet.Edge = net.edges[edge]
		s = _nearest_s(e, v.global_position, s)
		if s > e.length - 1.0 and hops < 6:
			hops += 1
			if plan < 0:
				edge = starts[rng.randi() % starts.size()]
				s = 3.0
				_place_on(v, net.edges[edge], s)
				last = v.global_position
				plan = _pick_next(net, edge, rng)
				continue
			edge = plan
			plan = _pick_next(net, edge, rng)
			s = 0.0
			continue
		var look := 4.0 + absf(v.speed) * 0.45
		var aim: Vector3
		if s + look <= e.length or plan < 0:
			aim = e.point_at(s + look)
		else:
			aim = (net.edges[plan] as RoadNet.Edge).point_at(s + look - e.length)
		# como gente: devagar na conversão e antes dela
		var vt := minf(e.speed, 12.0)
		if e.kind == 1 and e.turn != "reto":
			vt = 5.5
		elif plan >= 0 and (net.edges[plan] as RoadNet.Edge).kind == 1 and (net.edges[plan] as RoadNet.Edge).turn != "reto" and e.length - s < 22.0:
			vt = 5.5
		where[0] = edge
		where[1] = s
		if _verbose:
			var qq := e.point_at(s)
			var off := Vector2(qq.x - v.global_position.x, qq.z - v.global_position.z).length()
			if off > 1.5:
				print("    t=%.2f aresta %d tipo %d s=%.1f/%.1f fora %.1f m vel %.1f lat %.2f giro %.2f yaw %.2f" % [t, edge, e.kind, s, e.length, off, v.speed, v.chassis.v_lat, v.chassis.yaw_rate, v.rotation.y])
		_steer_to(v, aim, vt)
		hops = 0
		await get_tree().physics_frame
		dist += (v.global_position - last).length()
		last = v.global_position
		t += 1.0 / 60.0
	print("fatia: %.0f m pelas faixas em 60 s, batidas %d, lataria %.0f" % [dist, hits[0], v.health])
	if hits[0] > 0 or v.health < 100.0:
		_fail("dirigindo pelas faixas da fatia o carro bateu (%d) ou perdeu lataria (%.0f): %s" % [hits[0], v.health, against])
	if dist < 300.0:
		_fail("o carro mal andou na fatia (%.0f m)" % dist)
	v.queue_free()


func _pick_next(net: RoadNet, edge: int, rng: RandomNumberGenerator) -> int:
	var e: RoadNet.Edge = net.edges[edge]
	if e.next.is_empty():
		return -1
	return e.next[rng.randi() % e.next.size()]


func _place_on(v: Vehicle, e: RoadNet.Edge, s: float) -> void:
	var p := e.point_at(s)
	var t := e.tangent_at(s)
	v.global_position = Vector3(p.x, 0.0, p.z)
	v.rotation = Vector3(0, atan2(t.x, t.z), 0)
	v.speed = 0.0
	v.velocity = Vector3.ZERO


func _nearest_s(e: RoadNet.Edge, p: Vector3, s0: float) -> float:
	var best := s0
	var bd := INF
	var k := maxf(s0 - 4.0, 0.0)
	while k < minf(s0 + 12.0, e.length + 0.5):
		var q := e.point_at(k)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < bd:
			bd = d
			best = k
		k += 0.5
	return best


func _steer_to(v: Vehicle, aim: Vector3, vt: float) -> void:
	var loc := v.global_transform.basis.inverse() * (aim - v.global_position)
	var st := clampf(atan2(loc.x, loc.z) * 2.5, -1.0, 1.0)
	var thr := 1.0 if v.speed < vt else 0.0
	var brk := 1.0 if v.speed > vt + 2.0 else 0.0
	v.drive(1.0 / 60.0, thr, brk, st, false)


# ------------------------------------------------------------------ Costa Verde

func _costa_test() -> void:
	var costa: CostaVerde = g.costa
	var data: WorldData = costa.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var plain: Array = []
	var special: Array = []    # com ponte ou túnel
	var seen := {}
	for cz in range(-20, 10):
		for cx in range(-20, 20):
			for rd: Dictionary in data.roads_in_cell(cx, cz):
				var id := int(rd["id"])
				if seen.has(id):
					continue
				seen[id] = true
				var cls := int(rd["cls"])
				if not cls in [WorldData.RUA, WorldData.AVENIDA, WorldData.RODOVIA, WorldData.RODOVIA_DUPLA, WorldData.VICINAL, WorldData.ESTRADA_TERRA]:
					continue
				var pts: PackedVector3Array = rd["pts"]
				if pts.size() < 3 or data.pa_rect.grow(20.0).has_point(Vector2(pts[0].x, pts[0].z)):
					continue
				var fl := 0
				for f in (rd["flags"] as PackedByteArray):
					fl |= f
				if fl & (WorldData.V_BRIDGE | WorldData.V_TUNNEL):
					special.append(rd)
				else:
					plain.append(rd)
	# túneis ficam nas serras, longe da fatia: procura no mapa todo (só os dados, sem montar)
	var tunnels: Array = []
	for cz in range(-160, 0, 2):
		for cx in range(-70, 30, 2):
			for rd: Dictionary in data.roads_in_cell(cx, cz):
				var id := int(rd["id"])
				if seen.has(id) or tunnels.size() >= 4:
					continue
				seen[id] = true
				if int(rd["cls"]) == WorldData.FERROVIA or int(rd["cls"]) == WorldData.PASSARELA:
					continue
				for f in (rd["flags"] as PackedByteArray):
					if f & WorldData.V_TUNNEL:
						tunnels.append(rd)
						break
	special.append_array(tunnels)
	print("Costa Verde: %d vias comuns e %d com ponte/túnel" % [plain.size(), special.size()])
	var pick: Array = []
	var n_b := 0
	var n_t := 0
	seed(11)
	special.shuffle()
	for rd: Dictionary in special:
		var fl := 0
		for f in (rd["flags"] as PackedByteArray):
			fl |= f
		if fl & WorldData.V_TUNNEL and n_t < 4:
			n_t += 1
			pick.append(rd)
		elif fl & WorldData.V_BRIDGE and not fl & WorldData.V_TUNNEL and n_b < 3:
			n_b += 1
			pick.append(rd)
	while pick.size() < _n_roads + n_b + n_t and not plain.is_empty():
		pick.append(plain[rng.randi() % plain.size()])
	if not _ids.is_empty():
		pick.clear()
		for id in _ids:
			pick.append(data.road(id))
	var v: Vehicle = g.traffic.make_vehicle("sedan")
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	g.camera.set_target(v)
	var bad := 0
	var total_d := 0.0
	for rd: Dictionary in pick:
		var r := await _drive_road(v, costa, rd)
		total_d += float(r["dist"])
		var fl := 0
		for f in (rd["flags"] as PackedByteArray):
			fl |= f
		var tag := ("túnel " if fl & WorldData.V_TUNNEL else "") + ("ponte " if fl & WorldData.V_BRIDGE else "")
		var line := "  via %d (classe %d) %s: %.0f/%.0f m, batidas %d, lataria perdida %.0f, preso %s, fora da via %.1f m" % [int(rd["id"]), int(rd["cls"]), tag, r["dist"], r["len"], r["hits"], r["dmg"], r["stuck"], r["off_y"]]
		var ok: bool = int(r["hits"]) == 0 and float(r["dmg"]) <= 0.0 and not r["stuck"] and float(r["off_y"]) < 1.5
		if not ok:
			bad += 1
			printerr(line)
		else:
			print(line)
	print("Costa Verde: %d vias, %.1f km dirigidos, %d com problema" % [pick.size(), total_d / 1000.0, bad])
	if bad > 0:
		_fail("%d via(s) de Costa Verde com batida, dano, carro preso ou fora da via" % bad)
	if n_t == 0:
		_fail("nenhuma via com túnel perto da fatia para testar")
	v.queue_free()


## Percorre a via inteira pela mão direita. Devolve distância, batidas, dano e o maior desvio de
## altura em relação à via nos trechos com perfil (ponte, túnel, rodovia).
func _drive_road(v: Vehicle, costa: CostaVerde, rd: Dictionary) -> Dictionary:
	var pts: PackedVector3Array = rd["pts"]
	var hw: float = rd["hw"]
	var cls := int(rd["cls"])
	var profiled := cls in WorldData.PROFILED
	if not profiled:
		pts = costa.data.anchor_bridges(pts, rd["flags"])   # a mesma altura que a célula monta
	var L := 0.0
	for i in pts.size() - 1:
		L += Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length()
	var lane := minf(hw * 0.45, hw - 1.2) if hw > 2.5 else 0.0
	# O mesmo carro é transferido de uma via para outra. Como no teleporte
	# da partida, a câmera precisa acompanhar a transferência antes de
	# liberar o primeiro quadro. Senão o streaming descarta a pista nova
	# e o raio de partida pode colocar o carro por baixo da ponte.
	v.global_position = pts[0]
	if g:
		g.camera.set_target(v)
	costa.preload_around(pts[0], 1)
	await _frames(2)
	var d0 := pts[1] - pts[0]
	d0.y = 0.0
	d0 = d0.normalized()
	var right0 := Vector3(-d0.z, 0, d0.x)
	var start := pts[0] + right0 * lane
	var space := v.get_world_3d().direct_space_state
	# começa na altura da via (pode começar dentro de um túnel ou em cima de uma ponte)
	var from_h := 2.0 if profiled or ((rd["flags"] as PackedByteArray)[0] & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0 else 40.0
	var q := PhysicsRayQueryParameters3D.create(start + Vector3(0, from_h, 0), start + Vector3(0, -80, 0), 1)
	q.exclude = [v.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_fail("via %d sem colisão no ponto de partida" % rd.id)
	start.y = (hit["position"] as Vector3).y if hit else pts[0].y
	v.global_position = start
	v.rotation = Vector3(0, atan2(d0.x, d0.z), 0)
	v.speed = 0.0
	v.velocity = Vector3.ZERO
	v.health = 100.0
	v._vy = 0.0
	v._spin = 0.0
	v._tilt = Vector2.ZERO
	v.chassis.v_lat = 0.0
	v.chassis.yaw_rate = 0.0
	v.chassis.sample(0.0)
	var hits := [0]
	var cb := func(_i: float, o: Object) -> void:
		hits[0] += 1
		if _verbose:
			print("    batida contra %s em %s" % [o, v.global_position])
			_dump_near(v)
	v.crashed.connect(cb)
	var vt := 16.0 if cls in [WorldData.RODOVIA, WorldData.RODOVIA_DUPLA] else 10.0
	var seg := 0
	var t := 0.0
	var stuck := 0.0
	var dist := 0.0
	var last := v.global_position
	var off_y := 0.0
	var loaded_at := v.global_position
	var fl: PackedByteArray = rd["flags"]
	while seg < pts.size() - 1 and t < 150.0:
		var a := pts[seg]
		var b := pts[seg + 1]
		var d := Vector3(b.x - a.x, 0, b.z - a.z)
		var dl := d.length()
		if dl < 0.01:
			seg += 1
			continue
		var dn := d / dl
		var rgt := Vector3(-dn.z, 0, dn.x)
		var proj := Vector3(v.global_position.x - a.x, 0, v.global_position.z - a.z).dot(dn)
		if proj > dl - 2.0:
			seg += 1
			continue
		if v.global_position.distance_to(loaded_at) > 120.0:
			loaded_at = v.global_position
			costa.preload_around(v.global_position, 1)
		costa.focus = v.global_position
		var la := proj + 7.0 + absf(v.speed) * 0.5
		var aim: Vector3
		if la <= dl or seg + 2 >= pts.size():
			aim = a + dn * minf(la, dl) + rgt * lane
		else:
			var c := pts[seg + 2]
			var d2 := Vector3(c.x - b.x, 0, c.z - b.z).normalized()
			aim = b + d2 * (la - dl) + Vector3(-d2.z, 0, d2.x) * lane
		# fecha a curva: devagar onde o próximo trecho vira muito
		var slow := vt
		if seg + 2 < pts.size():
			var c2 := pts[seg + 2]
			var dn2 := Vector3(c2.x - b.x, 0, c2.z - b.z).normalized()
			if dn.dot(dn2) < 0.8 and dl - proj < 20.0:
				slow = minf(vt, 7.0)
		_steer_to(v, aim, slow)
		await get_tree().physics_frame
		t += 1.0 / 60.0
		dist += Vector2(v.global_position.x - last.x, v.global_position.z - last.z).length()
		last = v.global_position
		if profiled or ((fl[seg] & fl[seg + 1]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
			var k := clampf(proj / dl, 0.0, 1.0)
			off_y = maxf(off_y, absf(v.global_position.y - lerpf(a.y, b.y, k)))
		if absf(v.speed) < 0.5:
			stuck += 1.0 / 60.0
			if stuck > 5.0:
				if _verbose:
					print("    imobilizado em %s, velocidade %.2f, queda %.2f, rodas no chão %s, chão %.2f (%s), inclinação %.3f, célula %s carregada %s, foco %s" % [v.global_position, v.speed, v._vy, v.chassis.has_ground, v.chassis.ground_y, v.chassis.surface, v.chassis.ground_pitch, CostaVerde.cell_of(v.global_position), costa.cells.has(CostaVerde.cell_of(v.global_position)), costa.focus])
				break
		else:
			stuck = 0.0
	v.crashed.disconnect(cb)
	return {"dist": dist, "len": L, "hits": hits[0], "dmg": 100.0 - v.health, "stuck": stuck > 5.0, "off_y": off_y}


## (--verbose) o que tem de colisão em volta do carro na hora da batida
func _dump_near(v: Vehicle) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(3.0, 1.6, 6.0)
	q.shape = sh
	q.transform = Transform3D(v.global_transform.basis, v.global_position + Vector3(0, 1.0, 0))
	q.exclude = [v.get_rid()]
	for r: Dictionary in v.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var o := r["collider"] as CollisionObject3D
		if o == null:
			continue
		var own := o.shape_find_owner(int(r["shape"]))
		var s: Shape3D = o.shape_owner_get_shape(own, 0)
		var gx := o.global_transform * o.shape_owner_get_transform(own)
		print("      %s %s %s em %s" % [o.name, s.get_class(), (s as BoxShape3D).size if s is BoxShape3D else "", gx.origin])
