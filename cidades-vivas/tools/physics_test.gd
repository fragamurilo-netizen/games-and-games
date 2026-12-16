extends Node
## Física (GDD cap. 1.6 e 7.2). Roda no CI, sem tela:
##   1. todo objeto do catálogo tem "fisica" válida; a cidade monta objetos soltos;
##   2. num pátio de teste, um carro a 50 km/h arremessa uma lixeira (leve), empurra um vaso
##      de calçada (médio) perdendo velocidade, e bate num muro (fixo) parando e se amassando;
##   3. o carro mais leve se machuca mais batendo no mesmo muro, na mesma velocidade.
##   godot --headless --path . -- --tool=physics_test

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _run() -> void:
	print("motor de física: ", ProjectSettings.get_setting("physics/3d/physics_engine"))
	if String(ProjectSettings.get_setting("physics/3d/physics_engine")) != "Jolt Physics":
		_fail("o motor de física tem de ser o Jolt")
	for oid in DB.objects:
		var f: Dictionary = DB.objects[oid].get("fisica", {})
		if not String(f.get("tipo", "")) in ["fixo", "medio", "leve"]:
			_fail("objeto %s sem tipo físico válido" % oid)
		if float(f.get("massa", 0.0)) <= 0.0:
			_fail("objeto %s sem massa" % oid)
	for vid in DB.vehicles:
		if float(DB.vehicles[vid].get("massa", 0.0)) <= 0.0:
			_fail("veículo %s sem massa" % vid)
	# a cidade monta objetos soltos
	for cid in DB.cities:
		var holder := Node3D.new()
		add_child(holder)
		var res := CityBuilder.build(DB.cities[cid], holder)
		var n := _count_props(holder)
		print("cidade %s: %d objetos soltos" % [cid, n])
		if n == 0:
			_fail("%s: nenhum objeto solto na cidade" % cid)
		holder.queue_free()
		res = null
	await get_tree().physics_frame
	await _yard_test()
	if _fails > 0:
		printerr("%d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("física ok")
		get_tree().quit(0)


func _count_props(n: Node) -> int:
	var c := 1 if n is PhysProp else 0
	for ch in n.get_children():
		c += _count_props(ch)
	return c


func _yard() -> Node3D:
	## Pátio plano e vazio longe de tudo.
	var yard := Node3D.new()
	yard.position = Vector3(0, 0, 0)
	add_child(yard)
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	ground.add_child(cs)
	yard.add_child(ground)
	return yard


func _wall(yard: Node3D, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(8, 2.5, 0.4)
	cs.shape = bs
	cs.position = at + Vector3(0, 1.25, 0)
	wall.add_child(cs)
	yard.add_child(wall)


func _prop(yard: Node3D, obj: String, at: Vector3) -> PhysProp:
	var p := PhysProp.make(DB.objects[obj], obj, ObjectBuilder.instantiate(obj, 0), Transform3D(Basis.IDENTITY, at))
	yard.add_child(p)
	return p


func _car(yard: Node3D, kind: String, at: Vector3) -> Vehicle:
	var v := Vehicle.new()
	v.setup(DB.vehicles[kind], Color(0.7, 0.1, 0.1))
	yard.add_child(v)
	v.global_position = at
	v.set_mode(Vehicle.PLAYER)
	return v


## Dirige reto (+Z) a uma velocidade fixa até passar do ponto ou acabar o tempo.
func _drive(v: Vehicle, kmh: float, seconds: float) -> Array:
	v.speed = kmh / 3.6
	var crashes: Array = []
	v.crashed.connect(func(imp: float, other: Object) -> void: crashes.append([imp, other]))
	var dt := 1.0 / 60.0
	for i in int(seconds * 60.0):
		v.drive(dt, 0.35, 0.0, 0.0, false)
		await get_tree().physics_frame
	return crashes


func _yard_test() -> void:
	var yard := _yard()
	# lixeira (leve) e vaso de calçada (médio) em faixas separadas; muro no fim de outra faixa
	var bin := _prop(yard, "lixeira", Vector3(-12, 0, 20))
	var pot := _prop(yard, "vaso_calcada", Vector3(0, 0, 20))
	_wall(yard, Vector3(12, 0, 20))
	await get_tree().physics_frame
	var c1 := _car(yard, "sedan", Vector3(-12, 0, 0))
	var c2 := _car(yard, "sedan", Vector3(0, 0, 0))
	var c3 := _car(yard, "sedan", Vector3(12, 0, 0))
	var c0 := _car(yard, "sedan", Vector3(24, 0, 0))   # faixa livre, para comparar
	await get_tree().physics_frame
	var v0 := 50.0 / 3.6
	var v_start := v0
	# os três ao mesmo tempo, cada um na sua faixa
	for c: Vehicle in [c0, c1, c2, c3]:
		c.speed = v0
	var hit3 := [false]
	c3.crashed.connect(func(_i: float, _o: Object) -> void: hit3[0] = true)
	var s_after := [0.0, 0.0, 0.0]
	var free := 0.0
	for i in 150:
		for c: Vehicle in [c0, c1, c2, c3]:
			c.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
		await get_tree().physics_frame
		if i == 100:
			s_after = [c1.speed, c2.speed, c3.speed]
			free = c0.speed
	v0 = free   # velocidade de referência: a do carro que não bateu em nada
	await _settle(60)
	print("lixeira: andou %.1f m, subiu até %.1f m · carro manteve %.0f%%" % [bin.moved_from_home(), bin.global_position.y, s_after[0] / v0 * 100.0])
	print("vaso: andou %.1f m · carro manteve %.0f%%" % [pot.moved_from_home(), s_after[1] / v0 * 100.0])
	print("muro: carro manteve %.0f%%, lataria %.0f" % [s_after[2] / v0 * 100.0, c3.health])
	if bin.moved_from_home() < 3.0:
		_fail("a lixeira não foi arremessada pelo carro (%.1f m)" % bin.moved_from_home())
	if s_after[0] < v0 * 0.85:
		_fail("o carro perdeu velocidade demais na lixeira")
	if pot.moved_from_home() < 1.0:
		_fail("o vaso de calçada não foi empurrado (%.1f m)" % pot.moved_from_home())
	if s_after[1] >= s_after[0] - 0.05:
		_fail("bater no vaso (médio) deveria frear mais que na lixeira (leve)")
	if not hit3[0] or c3.speed > v0 * 0.3:
		_fail("o carro não parou no muro")
	if c3.health >= 100.0 or c3.health < 40.0:
		_fail("dano no muro a 50 km/h fora do esperado (%.0f)" % c3.health)
	if c1.health < 95.0:
		_fail("a lixeira amassou o carro demais (%.0f)" % c1.health)
	# moto se machuca mais que o sedã no mesmo muro
	var yard2 := _yard()
	yard2.position = Vector3(1000, 0, 0)
	_wall(yard2, Vector3(0, 0, 12))
	var moto := _car(yard2, "moto", Vector3(1000, 0, 0))
	await get_tree().physics_frame
	moto.speed = v_start
	for i in 80:
		moto.drive(1.0 / 60.0, 0.35, 0.0, 0.0, false)
		await get_tree().physics_frame
	print("moto no muro: lataria %.0f" % moto.health)
	if moto.health > c3.health:
		_fail("a moto deveria sofrer mais que o sedã no mesmo muro")
	# balanço da carroceria: frear joga a frente para baixo
	var c4 := _car(yard2, "sedan", Vector3(1010, 0, -40))
	await get_tree().physics_frame
	c4.speed = v_start
	for i in 20:
		c4.drive(1.0 / 60.0, 0.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	print("freada: carroceria %.3f rad" % c4.parts.root.rotation.x)
	if c4.parts.root.rotation.x <= 0.005:
		_fail("a carroceria não balançou ao frear")


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame
