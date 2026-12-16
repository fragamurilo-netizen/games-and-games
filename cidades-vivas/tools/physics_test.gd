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
		await _nudge_test(sim)
	await _tire_test()
	await _breakable_test()
	await _ground_test()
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
	# lataria: o carro do muro amassou na frente e o para-choque caiu; o do vaso não perdeu peça
	var dm: BodyDamage = c3.damage
	print("lataria no muro: %d amassados, frente %.0f, peças soltas %s" % [dm.dents if dm else 0, dm.region["frente"] if dm else 0.0, dm.dropped.keys() if dm else []])
	if dm == null or dm.dents == 0 or float(dm.region["frente"]) <= 0.0:
		_fail("o carro bateu no muro e a frente não amassou")
	elif not dm.dropped.has("para_choque_frente"):
		_fail("o para-choque da frente não soltou a 50 km/h no muro")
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
			if fell and who.alive():
				await _getup_test(nb, who)
		else:
			if who.health < h0 or fell:
				_fail("a criança foi ferida ou derrubada pelo objeto")
		nb.queue_free()


## Depois do ragdoll o corpo fica na pose de caído (de costas ou de bruços) sem sair do lugar
## e, quando a pessoa volta a andar, levanta em quadros-chave antes de seguir.
func _getup_test(nb: NpcBody, who: Person) -> void:
	for i in 600:
		if not nb.ragdoll.active:
			break
		nb._ragdoll_tick(1.0 / 60.0)
		await get_tree().physics_frame
	if nb.ragdoll.active:
		_fail("o ragdoll não soltou o corpo")
		return
	var lying := nb.anim.pose
	if lying not in ["caido", "caido_brucos"]:
		_fail("depois do ragdoll a pose deveria ser de caído, veio %s" % lying)
	var at := nb.global_position
	who.state = Person.IDLE
	who.pose = "em_pe"
	who.goal = {}
	nb._process(1.0 / 60.0)
	var getting := nb.anim.pose
	var expect := "levantar_brucos" if lying == "caido_brucos" else "levantar_costas"
	if getting != expect:
		_fail("ao voltar a andar deveria %s, veio %s" % [expect, getting])
	var t := 0.0
	while t < HumanAnimator.GETUP_TIME + 0.5:
		nb._process(1.0 / 30.0)
		t += 1.0 / 30.0
	if nb.anim.pose != "em_pe":
		_fail("terminou de levantar mas a pose é %s" % nb.anim.pose)
	if (nb.global_position - at).length() > 0.05:
		_fail("o corpo andou enquanto levantava")
	print("levantar: caído %s -> %s -> %s" % [lying, getting, nb.anim.pose])


## Carro devagar: a 3 km/h empurra o adulto para o lado sem dano; a 8 km/h (abaixo do
## atropelamento) derruba com pouco dano; criança nunca é empurrada nem derrubada.
func _nudge_test(sim: SimWorld) -> void:
	var yard := _yard()
	yard.position = Vector3(3000, 0, 0)
	await get_tree().physics_frame
	var adults: Array = []
	var child: Person = null
	for p: Person in sim.people:
		if adults.size() < 2 and p.is_adult() and p.alive() and p.goal.get("act", "") not in ["caido_chao", "nocaute"]:
			adults.append(p)
		elif child == null and p.age <= ActionGate.CHILD_MAX and p.alive():
			child = p
	if adults.size() < 2 or child == null:
		_fail("faltou gente para o teste do carro devagar")
		return
	var cases := [[adults[0], 3.0, 0.0], [adults[1], 8.0, 10.0], [child, 3.0, 20.0]]
	var out := []
	for c: Array in cases:
		var who: Person = c[0]
		var at := yard.position + Vector3(c[2], 0, 4.5)
		who.pos = at
		who.state = Person.IDLE
		who.goal = {}
		var nb := NpcBody.new()
		yard.add_child(nb)
		nb.setup(who, sim)
		nb.set_process(false)
		nb.global_position = at
		var v := _car(yard, "sedan", yard.position + Vector3(c[2], 0, 0))
		var gate := Node.new()
		add_child(gate)
		v.nudged.connect(func(o: Object, push: Vector3, spd: float) -> void:
			var n := o as NpcBody
			if n and ActionGate.allows("atropelamento", gate, n.person):
				n.car_nudge(push, spd, v.global_position, 1.0 / 60.0))
		await get_tree().physics_frame
		var h0 := who.health
		for i in 240:
			v.speed = float(c[1]) / 3.6
			v.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
			await get_tree().physics_frame
		var moved := Vector2(nb.global_position.x - at.x, nb.global_position.z - at.z).length()
		var fell := nb.ragdoll != null
		print("carro a %.0f km/h em %s (%d anos): andou %.1f m, caiu=%s, perdeu %.0f de vida" % [
			c[1], who.first, who.age, moved, fell, h0 - who.health])
		out.append([moved, fell, h0 - who.health, v.global_position.z - yard.position.z])
	if out[0][0] < 0.5 or out[0][1] or out[0][2] > 0.0:
		_fail("a 3 km/h o adulto deveria ser empurrado, sem cair nem perder vida")
	if not out[1][1] or out[1][2] <= 0.0 or out[1][2] > 20.0:
		_fail("a 8 km/h o adulto deveria cair com pouco dano")
	if out[2][0] > 0.05 or out[2][1] or out[2][2] > 0.0:
		_fail("a criança foi empurrada ou derrubada pelo carro")
	if out[2][3] > 3.0:
		_fail("o carro passou por dentro da criança")


## Pneus e suspensão: curva forte a 60 km/h agarra (pouca deriva); freio de mão na curva faz
## a traseira escorregar; subir com as rodas da esquerda num degrau de 12 cm inclina a
## carroceria para a direita e as rodas da esquerda sobem.
func _tire_test() -> void:
	var yard := _yard()
	yard.position = Vector3(-3000, 0, 0)
	var step := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 0.12, 30.0)
	cs.shape = bs
	cs.position = Vector3(1.5, 0.06, 25.0)
	step.add_child(cs)
	yard.add_child(step)
	await get_tree().physics_frame
	var res := {}
	for hb: bool in [false, true]:
		var v := _car(yard, "sedan", yard.position + Vector3(-60.0 if hb else -120.0, 0, 0))
		await get_tree().physics_frame
		v.speed = 60.0 / 3.6
		var mx := 0.0
		for i in 150:
			v.drive(1.0 / 60.0, 0.4, 0.0, 1.0, hb and i > 20)
			await get_tree().physics_frame
			mx = maxf(mx, v.slip)
		res[hb] = mx
		v.queue_free()
	print("pneus: deriva máx na curva %.2f m/s, com freio de mão %.2f m/s" % [res[false], res[true]])
	if res[false] > 2.0:
		_fail("o carro escorrega demais numa curva normal")
	if res[true] < res[false] * 2.0 or res[true] < 3.0:
		_fail("o freio de mão não fez a traseira escorregar")
	var c := _car(yard, "sedan", yard.position + Vector3(0.0, 0, 0))
	await get_tree().physics_frame
	for i in 150:
		c.speed = 15.0 / 3.6
		c.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
		await get_tree().physics_frame
	var lw := -INF
	var rw := INF
	for i in c._wheel_nodes.size():
		var y: float = (c._wheel_nodes[i] as Node3D).position.y - (c._wheel_rest[i] as Vector3).y
		if (c._wheel_rest[i] as Vector3).x > 0.0:
			lw = maxf(lw, y) if lw > -INF else y
		else:
			rw = minf(rw, y)
	var roll := c.parts.root.rotation.z
	print("suspensão no degrau: rodas esquerda +%.2f m, direita %+.2f m, carroceria %.3f rad" % [lw, rw, roll])
	if lw < 0.08 or absf(rw) > 0.03:
		_fail("as rodas não acompanharam o degrau")
	if roll < 0.02:
		_fail("a carroceria não inclinou com as rodas da esquerda no degrau")


## Quebráveis: vidro quebra com soco e com carro devagar; cerca aguenta soco e carro a
## 10 km/h, quebra a 35 km/h (o carro passa); hidrante quebra a 45 km/h e esguicha água.
func _breakable_test() -> void:
	var yard := _yard()
	yard.position = Vector3(0, 0, 3000)
	await get_tree().physics_frame
	var mk := func(obj: String, at: Vector3) -> Breakable:
		var b := Breakable.make(DB.objects[obj], obj, ObjectBuilder.instantiate(obj, 0), Transform3D(Basis.IDENTITY, at))
		yard.add_child(b)
		return b
	var glass: Breakable = mk.call("painel_vidro", Vector3(-20, 0, 0))
	var fence: Breakable = mk.call("cerca_madeira", Vector3(0, 0, 0))
	glass.hit(12.0, glass.global_position + Vector3(0, 1, -1))
	fence.hit(12.0, fence.global_position + Vector3(0, 1, -1))
	print("soco: vidro quebrou=%s, cerca quebrou=%s" % [glass.broken_flag, fence.broken_flag])
	if not glass.broken_flag or fence.broken_flag:
		_fail("soco deveria quebrar vidro e não a cerca")
	var cases := [["cerca_madeira", 10.0, false], ["cerca_madeira", 35.0, true], ["painel_vidro", 12.0, true], ["hidrante", 45.0, true]]
	var x := 20.0
	for c: Array in cases:
		var b: Breakable = mk.call(c[0], Vector3(x, 0, 4))
		var v := _car(yard, "sedan", yard.position + Vector3(x, 0, 0))
		await get_tree().physics_frame
		var v0 := float(c[1]) / 3.6
		v.speed = v0
		var min_after := v0
		for i in 90:
			if not b.broken_flag and i < 60:
				v.speed = maxf(v.speed, v0 * 0.95)    # mantém a velocidade até chegar
			v.drive(1.0 / 60.0, 0.0, 0.0, 0.0, false)
			await get_tree().physics_frame
			if b.broken_flag:
				min_after = minf(min_after, v.speed)
		print("%s a %.0f km/h: quebrou=%s, carro ficou com %.0f%% da velocidade, passou=%s" % [
			c[0], c[1], b.broken_flag, (v.speed / v0) * 100.0, v.global_position.z - yard.position.z > 2.4])
		if b.broken_flag != c[2]:
			_fail("%s a %.0f km/h: quebrou=%s, esperado %s" % [c[0], c[1], b.broken_flag, c[2]])
		if c[2] and v.global_position.z - yard.position.z < 2.4:
			_fail("o carro não passou depois de quebrar %s" % c[0])
		if c[0] == "hidrante" and not b.is_spraying():
			_fail("o hidrante quebrado não está esguichando")
		x += 12.0


## Piso: acelerando 3 s, o carro no asfalto vai mais longe que na terra, e na terra mais que
## na lama; o passo a pé na lama é mais curto.
func _ground_test() -> void:
	var prev := Terrain.current
	var t := Terrain.new()
	t.setup({"limites": [5900, 5900, 6100, 6100], "praia": {"z_areia": 99999.0, "z_agua": 99999.0}, "lama": [{"c": [6040, 6000], "r": 30}]}, [Rect2(5985, 5900, 10, 200)])
	var yard := _yard()
	yard.position = Vector3(6000, 0, 5960)
	await get_tree().physics_frame
	var lanes := {"asfalto": 5990.0, "terra": 6080.0, "lama": 6040.0}
	var dist := {}
	for k: String in lanes:
		var v := _car(yard, "sedan", Vector3(lanes[k], 0, 5975))
		await get_tree().physics_frame
		var z0 := v.global_position.z
		for i in 180:
			v.drive(1.0 / 60.0, 1.0, 0.0, 0.0, false)
			await get_tree().physics_frame
		print("  %s: %.0f km/h" % [k, v.speed * 3.6])
		dist[k] = v.global_position.z - z0
		v.queue_free()
	print("piso: em 3 s o carro andou %.0f m no asfalto, %.0f m na terra, %.0f m na lama (piso %s / %s / %s)" % [
		dist["asfalto"], dist["terra"], dist["lama"], t.surface_at(5990, 6000), t.surface_at(6080, 6000), t.surface_at(6040, 6000)])
	if not (dist["asfalto"] > dist["terra"] and dist["terra"] > dist["lama"] * 1.3 and dist["lama"] > 3.0):
		_fail("o piso não mudou o carro como esperado")
	if float(Terrain.ground(6040, 6000)["anda"]) >= 0.8:
		_fail("andar na lama deveria ser mais lento")
	Terrain.current = prev
