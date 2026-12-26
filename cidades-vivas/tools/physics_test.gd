extends Node
## Física (GDD cap. 1.6 e 7.2). Roda no CI, sem tela:
##   1. todo objeto do catálogo tem "fisica" válida; a cidade monta objetos soltos;
##   2. num pátio de teste, um carro a 50 km/h arremessa uma lixeira (leve), empurra um vaso
##      de calçada (médio) perdendo velocidade, e bate num muro (fixo) parando e se amassando;
##   3. o carro mais leve se machuca mais batendo no mesmo muro, na mesma velocidade;
##   4. a lataria amassa onde bateu e o para-choque solta; suspensão inclina no meio-fio;
##      pneus derrapam no limite; areia e lama freiam e patinam;
##   5. vitrine, cerca e hidrante quebram com batida forte (hidrante esguicha) e não com leve;
##   6. pegar só o que é "pegavel"; encostar não empurra, empurrar de propósito sim;
##   7. o carro devagar empurra um adulto e não encosta numa criança;
##   8. o ragdoll volta à animação sem pular e a pessoa levanta animada.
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
		if not String(f.get("tipo", "")) in ["fixo", "medio", "leve", "quebravel"]:
			_fail("objeto %s sem tipo físico válido" % oid)
		if float(f.get("massa", 0.0)) <= 0.0:
			_fail("objeto %s sem massa" % oid)
	for vid in DB.vehicles:
		if float(DB.vehicles[vid].get("massa", 0.0)) <= 0.0:
			_fail("veículo %s sem massa" % vid)
	# a cidade monta objetos soltos
	var sim: SimWorld = null
	for cid in DB.cities:
		var holder := Node3D.new()
		add_child(holder)
		var res := CityBuilder.build(DB.cities[cid], holder)
		var n := _count_props(holder)
		print("cidade %s: %d objetos soltos" % [cid, n])
		if n == 0:
			_fail("%s: nenhum objeto solto na cidade" % cid)
		if sim == null:
			var nav := Nav.new()
			nav.build(res)
			sim = SimWorld.new()
			add_child(sim)
			Clock.paused = true
			sim.setup(res, nav)
		holder.visible = false
		holder.position = Vector3(0, -500, 0)   # a cidade sai do caminho do pátio de teste
	await get_tree().physics_frame
	await _yard_test()
	if sim:
		await _ragdoll_test(sim)
		await _getup_test(sim)
		await _car_push_test(sim)
	await _vehicle_test()
	await _breakable_test()
	await _foot_test()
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
	print("muro: %d amassados na lataria, peças soltas %s" % [c3.damage.dents, c3.damage.dropped])
	if c3.damage.dents == 0:
		_fail("a lataria não amassou batendo no muro")
	if not "para_choque" in c3.damage.dropped:
		_fail("o para-choque da frente não soltou a 50 km/h no muro")
	if c1.damage.dents > 0 and c1.damage.dropped.size() > 0:
		_fail("a lixeira soltou peças do carro")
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


func _ragdoll_test(sim: SimWorld) -> void:
	## Ragdoll: um adulto atingido por uma lixeira arremessada cai de verdade; uma criança
	## atingida pela mesma lixeira não se machuca nem cai (ActionGate).
	var yard := _yard()
	yard.position = Vector3(2000, 0, 0)
	await get_tree().physics_frame
	var adult: Person = null
	var child: Person = null
	for p: Person in sim.people:
		if adult == null and p.is_adult() and p.alive():
			adult = p
		elif child == null and p.age <= ActionGate.CHILD_MAX:
			child = p
	var thrower := Node.new()
	add_child(thrower)
	var results := {}
	for who: Person in [adult, child]:
		if who == null:
			continue
		var local := Vector3(0.0 if who == adult else 20.0, 0, 10)
		var at := yard.position + local
		who.pos = at
		who.state = Person.IDLE
		var nb := NpcBody.new()
		yard.add_child(nb)
		nb.setup(who, sim)
		nb.set_process(false)
		nb.global_position = at
		await get_tree().physics_frame
		var h0 := who.health
		var bin := _prop(yard, "lixeira", local + Vector3(0, 0.6, -4))
		await get_tree().physics_frame
		bin.knock(Vector3.ZERO)
		bin.linear_velocity = Vector3(0, 1.5, 13)
		bin.thrown_by(thrower)
		var p0 := Vector3.ZERO
		for i in 240:
			await get_tree().physics_frame
			if nb.ragdoll and nb.ragdoll.active:
				if p0 == Vector3.ZERO:
					p0 = nb.ragdoll.pelvis_position()
				nb._ragdoll_tick(1.0 / 60.0)
		var fell := nb.ragdoll != null
		var pel := nb.ragdoll.pelvis_position() if fell else Vector3.ZERO
		results[who.id] = [h0 - who.health, fell, pel]
		print("%s (%d anos): perdeu %.0f de vida, ragdoll=%s, quadril em y=%.2f, andou %.1f m" % [
			who.first, who.age, h0 - who.health, fell, pel.y, Vector2(pel.x - at.x, pel.z - at.z).length() if fell else 0.0])
		if who == adult:
			if not fell:
				_fail("o adulto atingido não caiu em ragdoll")
			elif pel.y > 0.5 or pel.y < -0.5:
				_fail("o ragdoll não ficou no chão (quadril em y=%.2f)" % pel.y)
			elif Vector2(pel.x - at.x, pel.z - at.z).length() > 8.0:
				_fail("o ragdoll voou longe demais")
			if who.health >= h0:
				_fail("o adulto atingido não perdeu vida")
		else:
			if who.health < h0 or fell:
				_fail("a criança foi ferida ou derrubada pelo objeto")
		nb.queue_free()


# ------------------------------------------------------------------ testes novos

func _npc(sim: SimWorld, yard: Node3D, who: Person, local: Vector3) -> NpcBody:
	who.pos = yard.position + local
	who.state = Person.IDLE
	who.goal = {}
	who.yaw = 0.0
	var nb := NpcBody.new()
	yard.add_child(nb)
	nb.setup(who, sim)
	nb.set_process(false)
	nb.global_position = who.pos
	return nb


func _pelvis_world(nb: NpcBody) -> Vector3:
	var sk: Skeleton3D = nb.body.get_node("esqueleto")
	return sk.global_transform * sk.get_bone_global_pose(0).origin


func _getup_test(sim: SimWorld) -> void:
	## O ragdoll desliga e o corpo animado continua de onde ele parou (sem pular); quando a
	## simulação libera, a pessoa levanta com animação (de costas ou de bruços) e fica de pé.
	var yard := _yard()
	yard.position = Vector3(2600, 0, 0)
	await get_tree().physics_frame
	var adult: Person = null
	for p: Person in sim.people:
		if p.is_adult() and p.alive() and p.goal.get("act", "") == "":
			adult = p
			break
	if adult == null:
		for p: Person in sim.people:
			if p.is_adult() and p.alive():
				adult = p
				break
	for dir: Vector3 in [Vector3(0, 0, -1), Vector3(0, 0, 1)]:
		adult.health = 100.0
		var nb := _npc(sim, yard, adult, Vector3(0, 0, 0))
		await get_tree().physics_frame
		nb.knock_down((dir * 2.0 + Vector3.UP * 0.4) * 60.0)
		var before := Vector3.ZERO
		var ended := false
		for i in 480:
			await get_tree().physics_frame
			if nb.ragdoll.active:
				before = nb.ragdoll.pelvis_position()
				nb._ragdoll_tick(1.0 / 60.0)
				if not nb.ragdoll.active:
					ended = true
					break
		if not ended:
			_fail("o ragdoll não terminou")
			nb.queue_free()
			continue
		var after := _pelvis_world(nb)
		var jump := before.distance_to(after)
		var down := nb._down_pose
		# a pessoa fica no chão até a simulação liberar
		for i in 30:
			nb._process(1.0 / 30.0)
		adult.state = Person.IDLE
		adult.goal = {}
		var t := 0.0
		var saw_getup := false
		while t < 3.0:
			nb._process(1.0 / 30.0)
			t += 1.0 / 30.0
			if nb.anim.pose.begins_with("levantar"):
				saw_getup = true
		var stand := _pelvis_world(nb).y - nb.global_position.y
		print("levantar (empurrão %s): caiu %s, salto ao sair do ragdoll %.2f m, animação de levantar=%s, quadril final %.2f m, pose %s" % [
			"para trás" if dir.z < 0 else "para a frente", "de costas" if down == "caido" else "de bruços", jump, saw_getup, stand, nb.anim.pose])
		if jump > 0.3:
			_fail("o corpo pulou %.2f m ao sair do ragdoll" % jump)
		if not saw_getup:
			_fail("a pessoa não fez a animação de levantar")
		if nb.anim.pose != "em_pe" or stand < 0.6:
			_fail("a pessoa não terminou de pé (pose %s, quadril %.2f)" % [nb.anim.pose, stand])
		nb.queue_free()
		await get_tree().physics_frame


func _car_push_test(sim: SimWorld) -> void:
	## Carro a 7 km/h encosta num adulto: ele vai para a frente, cambaleia ou cai, e não morre.
	## Numa criança: ela sai da frente, não perde vida e não cai.
	var yard := _yard()
	yard.position = Vector3(3200, 0, 0)
	sim.process_mode = Node.PROCESS_MODE_DISABLED   # ninguém sai andando no meio do teste
	await get_tree().physics_frame
	var adult: Person = null
	var child: Person = null
	for p: Person in sim.people:
		if adult == null and p.is_adult() and p.alive():
			adult = p
		elif child == null and p.age <= ActionGate.CHILD_MAX and p.alive():
			child = p
	for who: Person in [adult, child]:
		if who == null:
			continue
		who.health = 100.0
		var lx := 0.0 if who == adult else 12.0
		var nb := _npc(sim, yard, who, Vector3(lx, 0, 6))
		var car := _car(yard, "sedan", yard.position + Vector3(lx, 0, 0))
		car.driver_id = -2
		await get_tree().physics_frame
		var start := who.pos
		car.speed = 2.0
		for i in 150:
			# pé leve no acelerador para manter os 7 km/h: solto, o carro perde velocidade e, conforme
			# o acerto do modelo, nem chega na pessoa dentro do tempo do teste
			car.drive(1.0 / 60.0, 0.6 if car.speed < 1.95 else 0.1, 0.0, 0.0, false)
			car.speed = minf(car.speed, 2.0)
			await get_tree().physics_frame
			if nb.ragdoll and nb.ragdoll.active:
				nb._ragdoll_tick(1.0 / 60.0)
		var moved := Vector2(who.pos.x - start.x, who.pos.z - start.z).length()
		print("carro a 7 km/h em %s (%d anos): andou %.1f m, vida %.0f, caiu=%s" % [who.first, who.age, moved, who.health, nb.ragdoll != null])
		if who == adult:
			if moved < 0.5 and nb.ragdoll == null:
				_fail("o carro devagar não empurrou nem derrubou o adulto")
			if moved > 8.0:
				_fail("o adulto foi arrastado longe demais (%.1f m)" % moved)
			if not who.alive():
				_fail("o empurrão devagar matou o adulto")
		else:
			if who.health < 100.0 or nb.ragdoll != null:
				_fail("o carro devagar machucou ou derrubou a criança")
		nb.queue_free()
		car.queue_free()
		await get_tree().physics_frame
	sim.process_mode = Node.PROCESS_MODE_INHERIT


func _vehicle_test() -> void:
	var yard := _yard()
	yard.position = Vector3(-1500, 0, 0)
	# meio-fio de 15 cm só do lado esquerdo do carro
	var curb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 0.15, 30.0)
	cs.shape = bs
	cs.position = Vector3(1.6, 0.075, 15)
	curb.add_child(cs)
	yard.add_child(curb)
	await get_tree().physics_frame
	var c := _car(yard, "sedan", Vector3(-1500, 0, 0))
	await get_tree().physics_frame
	for i in 90:
		c.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
		c.global_position = Vector3(-1500, 0, 15)
		await get_tree().physics_frame
	print("suspensão no meio-fio: rolagem %.3f rad, rodas %s" % [c.chassis.roll, str(c.chassis.offsets)])
	if c.chassis.roll < 0.03:
		_fail("a carroceria não inclinou com duas rodas no meio-fio")
	# pneus: curva rápida com freio de mão derrapa; curva calma não
	var calm := _car(yard, "sedan", Vector3(-1450, 0, -100))
	var drift := _car(yard, "sedan", Vector3(-1420, 0, -100))
	await get_tree().physics_frame
	calm.speed = 30.0 / 3.6
	drift.speed = 80.0 / 3.6
	var max_calm := 0.0
	var max_drift := 0.0
	for i in 90:
		calm.drive(1.0 / 60.0, 0.3, 0.0, 0.3, false)
		drift.drive(1.0 / 60.0, 0.0, 0.0, 1.0, i > 20)
		max_calm = maxf(max_calm, calm.chassis.sliding)
		max_drift = maxf(max_drift, drift.chassis.sliding)
		await get_tree().physics_frame
	print("pneus: curva calma deslizou %.2f, curva rápida com freio de mão %.2f (lateral %.1f m/s)" % [max_calm, max_drift, drift.chassis.v_lat])
	if max_calm > 0.3:
		_fail("a curva calma a 30 km/h derrapou")
	if max_drift < 0.5:
		_fail("a curva a 80 km/h com freio de mão não derrapou")
	# chão: frear de 50 km/h no asfalto, na areia e na lama; acelerar na areia patina
	var dist := {}
	var col := 0
	for g: String in ["pavimento", "areia", "lama"]:
		var car := _car(yard, "sedan", Vector3(-1380 + col * 8, 0, -100))
		col += 1
		car.chassis.fixed_ground = (DB.cfg("chao", {}) as Dictionary).get(g, {}).duplicate()
		car.chassis.fixed_ground["tipo"] = g
		await get_tree().physics_frame
		car.speed = 50.0 / 3.6
		var p0 := car.global_position
		for i in 400:
			car.drive(1.0 / 60.0, 0.0, 1.0, 0.0, false)
			await get_tree().physics_frame
			if car.speed <= 0.3:
				break
		dist[g] = car.global_position.distance_to(p0)
	var spin := _car(yard, "sedan", Vector3(-1340, 0, -100))
	spin.chassis.fixed_ground = {"atrito": 0.34, "rolamento": 3.4, "afunda": 0.1, "tipo": "lama"}
	await get_tree().physics_frame
	var ws := 0.0
	for i in 60:
		spin.drive(1.0 / 60.0, 1.0, 0.0, 0.0, false)
		ws = maxf(ws, spin.chassis.wheelspin)
		await get_tree().physics_frame
	print("freada de 50 km/h: asfalto %.1f m, areia %.1f m, lama %.1f m · roda patinando na lama %.2f, afundou %.2f m" % [dist["pavimento"], dist["areia"], dist["lama"], ws, spin.chassis.sink])
	if float(dist["areia"]) <= float(dist["pavimento"]) or float(dist["lama"]) <= float(dist["pavimento"]):
		_fail("frear na areia ou na lama deveria levar mais chão que no asfalto")
	if ws < 0.2:
		_fail("a roda não patinou acelerando na lama")
	if Terrain.current:
		var t := Terrain.current
		var beach := t.surface_at(0.0, (t.sand_z + t.water_z) * 0.5 - 10.0)
		var town := t.surface_at(0.0, 0.0)
		print("chão: praia=%s, centro=%s" % [beach, town])
		if not beach.begins_with("areia"):
			_fail("a praia não é areia (%s)" % beach)
		if town != "pavimento":
			_fail("o centro da cidade não é pavimento (%s)" % town)


func _breakable_test() -> void:
	var yard := _yard()
	yard.position = Vector3(-2500, 0, 0)
	var thrower := Node.new()
	add_child(thrower)
	await get_tree().physics_frame
	# vitrine: soco trinca, segundo soco quebra; carro a 30 km/h passa por ela
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.6, 0.8, 0.9, 0.4)
	var pane := Breakable.pane(Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 30)), Vector3(1.0, 2.0, 0.012), glass_mat)
	yard.add_child(pane)
	var p1 := pane.hit(12.0, Vector3(-2500, 1.3, 31), false)
	var p2 := pane.hit(12.0, Vector3(-2500, 1.3, 31), false)
	print("vitrine: primeiro soco quebrou=%s, segundo=%s" % [p1, p2])
	if p1 or not p2:
		_fail("a vitrine deveria trincar no primeiro soco e quebrar no segundo")
	var win := Breakable.pane(Transform3D(Basis.IDENTITY, Vector3(10, 1.0, 12)), Vector3(3.0, 2.0, 0.012), glass_mat)
	yard.add_child(win)
	var fence: Breakable = Breakable.make(DB.objects["cerca_madeira"], "cerca_madeira", ObjectBuilder.instantiate("cerca_madeira", 0), Transform3D(Basis.IDENTITY, Vector3(20, 0, 12)))
	yard.add_child(fence)
	var hyd_slow: Breakable = Breakable.make(DB.objects["hidrante"], "hidrante", ObjectBuilder.instantiate("hidrante", 0), Transform3D(Basis.IDENTITY, Vector3(30, 0, 12)))
	yard.add_child(hyd_slow)
	var hyd_fast: Breakable = Breakable.make(DB.objects["hidrante"], "hidrante", ObjectBuilder.instantiate("hidrante", 0), Transform3D(Basis.IDENTITY, Vector3(40, 0, 12)))
	yard.add_child(hyd_fast)
	await get_tree().physics_frame
	var runs := [[win, -2490, 30.0], [fence, -2480, 25.0], [hyd_slow, -2470, 12.0], [hyd_fast, -2460, 45.0]]
	var cars: Array = []
	for r: Array in runs:
		var car := _car(yard, "sedan", Vector3(float(r[1]), 0, 0))
		car.speed = float(r[2]) / 3.6
		cars.append(car)
	await get_tree().physics_frame
	for i in 100:
		for k in cars.size():
			var car: Vehicle = cars[k]
			car.drive(1.0 / 60.0, 0.25, 0.0, 0.0, false)
		await get_tree().physics_frame
	for k in runs.size():
		var r: Array = runs[k]
		var bk: Breakable = r[0]
		var car: Vehicle = cars[k]
		print("%s a %.0f km/h: quebrou=%s, carro ficou com %.0f km/h%s" % [bk.obj_id, float(r[2]), bk.broken, car.speed * 3.6, " (esguichando)" if bk.jetting() else ""])
	if not win.broken or (cars[0] as Vehicle).speed < 30.0 / 3.6 * 0.6:
		_fail("o carro a 30 km/h não atravessou a vitrine")
	if not fence.broken:
		_fail("o carro a 25 km/h não quebrou a cerca")
	if hyd_slow.broken:
		_fail("o hidrante quebrou a 12 km/h")
	if not hyd_fast.broken or not hyd_fast.jetting():
		_fail("o hidrante a 45 km/h não quebrou nem esguichou")
	# lixeira arremessada quebra uma vitrine
	var pane2 := Breakable.pane(Transform3D(Basis.IDENTITY, Vector3(60, 1.3, 8)), Vector3(1.0, 2.0, 0.012), glass_mat)
	yard.add_child(pane2)
	var bin := _prop(yard, "lixeira", Vector3(60, 0.8, 4))
	await get_tree().physics_frame
	bin.knock(Vector3.ZERO)
	bin.linear_velocity = Vector3(0, 1.5, 13)
	bin.thrown_by(thrower)
	for i in 90:
		await get_tree().physics_frame
	print("lixeira arremessada na vitrine: quebrou=%s" % pane2.broken)
	if not pane2.broken:
		_fail("a lixeira arremessada não quebrou a vitrine")


func _foot_test() -> void:
	## Só dá para pegar o que é "pegavel"; encostar não empurra; empurrar de propósito
	## desliza o objeto devagar (mais devagar se for pesado) sem tombar.
	for oid in DB.objects:
		var f: Dictionary = DB.objects[oid].get("fisica", {})
		if f.get("pegavel", false) and float(f.get("massa", 0)) > Player.CARRY_MAX_KG:
			_fail("%s é pegável mas pesa mais que o limite" % oid)
	# (soltos fora da árvore: libera na hora, senão o Jolt acusa corpo vazado na saída)
	var probe_bin := PhysProp.make(DB.objects["lixeira"], "lixeira", Node3D.new(), Transform3D.IDENTITY)
	var probe_chair := PhysProp.make(DB.objects["poltrona"], "poltrona", Node3D.new(), Transform3D.IDENTITY)
	if not probe_bin.pickable:
		_fail("a lixeira deveria ser pegável")
	if probe_chair.pickable:
		_fail("a poltrona não deveria ser pegável")
	probe_bin.free()
	probe_chair.free()
	var yard := _yard()
	yard.position = Vector3(-3500, 0, 0)
	await get_tree().physics_frame
	var light := _prop(yard, "lixeira", Vector3(0, 0, 2))
	var heavy := _prop(yard, "vaso_calcada", Vector3(10, 0, 2))
	var touch := _prop(yard, "lixeira", Vector3(20, 0, 2))
	await get_tree().physics_frame
	var fc_l := FootContact.new()
	var fc_h := FootContact.new()
	var fc_t := FootContact.new()
	var dt := 1.0 / 60.0
	for i in 90:
		fc_l.touch_prop(light, Vector3(0, 0, -1), light.global_position, Vector3(0, 0, 1.5), dt)
		fc_l.end_frame()
		fc_h.touch_prop(heavy, Vector3(0, 0, -1), heavy.global_position, Vector3(0, 0, 1.5), dt)
		fc_h.end_frame()
		# encosta de raspão e por pouco tempo: nada acontece
		if i < 15:
			fc_t.touch_prop(touch, Vector3(0, 0, -1), touch.global_position, Vector3(1.5, 0, 0.3), dt)
		fc_t.end_frame()
		await get_tree().physics_frame
	await _settle(30)
	print("empurrar 1,5 s: lixeira andou %.2f m (em pé=%s), floreira de 70 kg andou %.2f m, encostar de raspão moveu %.2f m" % [
		light.moved_from_home(), light.upright(), heavy.moved_from_home(), touch.moved_from_home()])
	if light.moved_from_home() < 0.6:
		_fail("empurrar de propósito não moveu a lixeira")
	if not light.upright():
		_fail("a lixeira tombou ao ser empurrada devagar")
	if heavy.moved_from_home() >= light.moved_from_home() * 0.7:
		_fail("a floreira pesada deveria andar bem menos que a lixeira")
	if touch.moved_from_home() > 0.05:
		_fail("encostar de raspão empurrou o objeto")
