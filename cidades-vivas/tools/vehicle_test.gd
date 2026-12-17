extends Node
## Veículos com gente dentro: abre a partida e confere que todo veículo do trânsito leva
## motorista de verdade (pessoa da simulação), que criança nunca dirige nem vai no banco da
## frente, que viatura, ambulância e coleta de lixo levam a equipe fardada, que todo modelo do
## catálogo tem cabine com lugares, e o que acontece quando o jogador toma um carro (quem estava
## dentro desce e foge) e quando o veículo sai do mapa (quem estava nele segue a vida fora).
##   godot --headless --path . -- --tool=vehicle_test
##   xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=vehicle_test --out=/tmp/veiculos

var _out := ""
var g: Node
var fails: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	## n quadros e pelo menos n * 0,05 s de relógio (a tripulação confere a cada 0,1 s)
	var t0 := Time.get_ticks_msec()
	for i in n:
		await get_tree().process_frame
	while Time.get_ticks_msec() - t0 < n * 50:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(4)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	fails.append(msg)
	push_error(msg)


func _check_car(v: Vehicle, occupants: Array, plates: Dictionary) -> void:
	if plates.has(v.plate) or v.plate.length() != 7:
		_fail("%s: placa inválida ou repetida" % v.kind)
	plates[v.plate] = true
	for region in ["frente", "tras"]:
		var bumper: Node3D = v.parts.loose[region][0]
		var label := bumper.get_node_or_null("placa") as Label3D
		if not label or label.text != v.plate:
			_fail("%s: placa ausente ou diferente em %s" % [v.kind, region])
	if not is_equal_approx(v.chassis.wheelbase(), float(v.def.entre_eixos)):
		_fail("%s: distância entre eixos divergente" % v.kind)
	for st: Dictionary in v.parts.seats:
		for anim: HumanAnimator in occupants:
			anim.sit_in_car(st)
			anim.update(0.1)
			var sk := anim.sk
			var head := sk.get_bone_global_pose(HumanBuilder.CABECA)
			var crown := head * (Vector3.UP * (anim.H - sk.get_bone_global_rest(HumanBuilder.CABECA).origin.y))
			if crown.y > float(st.ceiling) + 0.035:
				_fail("%s: cabeça acima do teto em %s (%.2f m, excesso %.3f)" % [v.kind, st.p, anim.H, crown.y - float(st.ceiling)])
			var foot := sk.get_bone_global_pose(HumanBuilder.PE_E).origin
			var knee := sk.get_bone_global_pose(HumanBuilder.CANELA_E).origin
			if foot.y < 0.0 or knee.z > float(st.foot_z) + 0.05:
				_fail("%s: perna fora do espaço do banco" % v.kind)


## Sorteio real, não só enumeração dos JSONs. A semente deste ensaio não mexe na partida.
func _check_traffic() -> void:
	var traffic := Traffic.new()
	traffic.rng.seed = 17022026
	var seen := {}
	for i in 18000:
		seen[traffic._pick_kind()] = true
	for vd: Dictionary in DB.vehicles.values():
		if vd.get("classe") in ["carro", "moto"] and float(vd.get("transito", 0.0)) >= 0.003 and not seen.has(vd.id):
			_fail("%s: não apareceu no sorteio de trânsito" % vd.id)
	print("Modelos sorteados no trânsito: ", seen.size())
	traffic.free()


func _check_moto(v: Vehicle) -> void:
	var p := v.parts
	if p.wheels.size() != 2 or p.front_wheels.size() != 1:
		_fail("%s: montagem das rodas incorreta" % v.kind)
		return
	if not is_equal_approx(v.chassis.wheelbase(), float(v.def.get("entre_eixos", v.length * 0.65))):
		_fail("%s: entre-eixos não confere com a suspensão" % v.kind)
	if p.seats.size() != int(v.def.assentos) or not is_equal_approx(float(p.seats[0].h), p.seat_driver.y):
		_fail("%s: selim divergente dos ocupantes" % v.kind)
	for w: Node3D in p.wheels:
		var hub: Vector3 = w.get_parent().position
		if not is_zero_approx(hub.x) or not is_equal_approx(hub.y, p.wheel_r) or absf(hub.z) + p.wheel_r > v.length * 0.5 + 0.001:
			_fail("%s: eixo descentrado ou pneu fora da carroceria" % v.kind)
	for zone: String in BodyDamage.REGIONS:
		if not p.loose.has(zone):
			_fail("%s: faltou peça solta em %s" % [v.kind, zone])
	var fork: Node3D = p.front_wheels[0].get_node_or_null("garfo")
	v.steer = 0.35
	v.spin_wheels(0.6)
	if not fork or is_zero_approx(p.front_wheels[0].rotation.y) or not fork.rotation.is_zero_approx():
		_fail("%s: garfo não acompanha o esterço" % v.kind)
	# A cor alternativa precisa reutilizar o molde e o pneu, mas não os faróis.
	var built_before: int = VehicleCache.stats.built
	var twin := Vehicle.new()
	twin.setup(v.def, Color("#d68c55"))
	if VehicleCache.enabled:
		if VehicleCache.stats.built != built_before or p.wheels[0].get_child(0).mesh != twin.parts.wheels[0].get_child(0).mesh:
			_fail("%s: outra cor recriou o molde ou o pneu" % v.kind)
		if twin.parts.body.mesh == p.body.mesh or twin.parts.head_mat == p.head_mat or twin.parts.brake_mat == p.brake_mat:
			_fail("%s: pintura ou luz presa à outra moto" % v.kind)
		if not p.siren.is_empty() and p.siren[0].material_override == twin.parts.siren[0].material_override:
			_fail("%s: sinalização compartilhada indevidamente" % v.kind)
	twin.set_brake(true)
	twin.set_lights(true)
	if p.brake_mat.emission_energy_multiplier > 1.0 or p.head_mat.emission_energy_multiplier > 0.0:
		_fail("%s: a moto vizinha acendeu as luzes desta" % v.kind)
	twin.free()


func _run() -> void:
	var occupants := []
	var plates := {}
	for height: float in [1.55, 1.85, 1.95]:
		var body := HumanBuilder.instantiate({"sexo": "m", "idade": 32, "altura": height})
		add_child(body)
		body.visible = false
		var anim := HumanAnimator.new()
		anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 1)
		occupants.append(anim)
	# 1) catálogo: todo modelo monta, tem lugar de motorista e cabine
	var t0 := Time.get_ticks_msec()
	var n_models := 0
	var n_motos := 0
	for id in DB.vehicles:
		var vd: Dictionary = DB.vehicles[id]
		var v := Vehicle.new()
		v.setup(vd, Color(String((vd.get("cores", ["#cccccc"]) as Array)[0])), {})
		n_models += 1
		var seats: Array = v.parts.seats
		var has_driver := false
		for s: Dictionary in seats:
			if s["papel"] == "motorista":
				has_driver = true
		if not has_driver:
			_fail("%s: sem lugar de motorista" % id)
		var want := int(vd.get("assentos", 1))
		if vd.get("classe") == "carro":
			_check_car(v, occupants, plates)
		elif vd.get("classe") == "moto":
			n_motos += 1
			_check_moto(v)
		if vd.get("classe") == "carro" and seats.size() != want:
			_fail("%s: esperava %d lugares, montou %d" % [id, want, seats.size()])
		if vd.get("classe", "") in ["carro", "caminhao", "onibus"] and seats.size() < mini(want, 2):
			_fail("%s: só %d lugares (catálogo diz %d)" % [id, seats.size(), want])
		v.free()
	print("catálogo: %d modelos montados em %d ms" % [n_models, Time.get_ticks_msec() - t0])
	print("Carros verificados: ", plates.size())
	print("Motos verificadas: ", n_motos)
	if n_motos < 20:
		_fail("meta do capítulo 17: 20 motos")
	_check_traffic()
	if "--catalogo" in OS.get_cmdline_user_args():
		get_tree().quit(0 if fails.is_empty() else 1)
		return
	# 2) partida de verdade
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var crew: VehicleCrew = g.crew
	var tr: Traffic = g.traffic
	await _frames(30)
	for k in 4:
		Clock.advance(1.0)
		await _frames(15)
	_check_crews(crew, tr)
	print("trânsito: %d veículos andando, %d pessoas dentro (%d criadas, %d reaproveitadas)" % [crew.stats["veiculos"], crew.stats["pessoas"], crew.stats["criadas"], crew.stats["reusadas"]])
	var kinds := {}
	for c: Traffic.Car in tr.cars:
		kinds[c.v.kind] = int(kinds.get(c.v.kind, 0)) + 1
	print("modelos na rua: ", kinds)
	if _out != "":
		await _photos(crew, tr)
	# 3) jogador toma um carro com gente: todos descem
	var victim: Vehicle = null
	for c: Traffic.Car in tr.cars:
		if not c.v.is_bus and not c.v.is_police and crew.riders_of(c.v).size() >= 2:
			victim = c.v
			break
	if victim == null:
		for c: Traffic.Car in tr.cars:
			if not c.v.is_bus and crew.riders_of(c.v).size() >= 1:
				victim = c.v
				break
	if victim:
		var riders := crew.riders_of(victim)
		tr.release(victim)
		victim.set_mode(Vehicle.PLAYER)
		await _frames(6)
		for p: Person in riders:
			if p.state == Person.RIDE or not p.ride.is_empty():
				_fail("%s continuou dentro do carro tomado" % p.full_name())
		print("carro tomado: %d pessoa(s) desceram (%s)" % [riders.size(), ", ".join(riders.map(func(p: Person) -> String: return "%s, %d anos, %s" % [p.full_name(), p.age, p.label]))])
		victim.queue_free()
	else:
		_fail("nenhum carro com gente para tomar")
	# 4) veículo some (saiu do mapa): quem estava nele volta a ficar fora
	var gone: Vehicle = null
	for c: Traffic.Car in tr.cars:
		if crew.riders_of(c.v).size() >= 1 and not c.v.is_bus:
			gone = c.v
			break
	if gone:
		var rs := crew.riders_of(gone)
		tr.release(gone)
		gone.queue_free()
		await _frames(6)
		for p: Person in rs:
			if p.state != Person.AWAY or not p.ride.is_empty():
				_fail("%s ficou preso num veículo que já saiu" % p.full_name())
	# 5) passa o tempo: ninguém some nem duplica
	for k in 20:
		Clock.advance(1.0)
		await _frames(6)
	_check_crews(crew, tr)
	if fails.is_empty():
		print("vehicle_test: tudo certo")
	else:
		print("vehicle_test: %d problema(s)" % fails.size())
		for f in fails.slice(0, 30):
			print("  - ", f)
	get_tree().quit(0 if fails.is_empty() else 1)


func _check_crews(crew: VehicleCrew, tr: Traffic) -> void:
	var seen := {}
	for c: Traffic.Car in tr.cars:
		var v := c.v
		if not is_instance_valid(v) or v.mode != Vehicle.AI:
			continue
		var riders := crew.riders_of(v)
		if riders.is_empty():
			_fail("%s andando sem ninguém dentro" % v.kind)
			continue
		var drv: Person = null
		for p: Person in riders:
			if seen.has(p.id):
				_fail("%s está em dois veículos" % p.full_name())
			seen[p.id] = true
			var si := int(p.ride.get("seat", -1))
			var st: Dictionary = v.parts.seats[si]
			if st["papel"] == "motorista":
				drv = p
			if p.age < 13 and si <= 1 and not v.is_bus:
				_fail("%s: criança de %d anos no banco da frente" % [v.kind, p.age])
			if p.state != Person.RIDE:
				_fail("%s: %s dentro sem estar viajando" % [v.kind, p.full_name()])
		if drv == null:
			_fail("%s sem motorista" % v.kind)
		elif drv.age < 18:
			_fail("%s com motorista de %d anos" % [v.kind, drv.age])
		var tri: Dictionary = v.def.get("tripulacao", {})
		if drv and tri.has("motorista") and drv.job != String(tri["motorista"]):
			_fail("%s: motorista é %s, devia ser %s" % [v.kind, drv.job, tri["motorista"]])
		if drv and v.is_police and not drv.in_uniform:
			_fail("%s: policial sem farda" % v.kind)


func _photos(crew: VehicleCrew, tr: Traffic) -> void:
	## Fotos: ônibus e carros da rua com gente dentro, e a fila do catálogo inteiro.
	var pl: Player = g.player
	Clock.minutes = floor(Clock.minutes / 1440.0) * 1440.0 + 10.5 * 60.0
	await _frames(240)
	var shots := 0
	var done := {}
	for c: Traffic.Car in tr.cars:
		var v := c.v
		var cls := String(v.def.get("classe", ""))
		if done.has(cls) or crew.riders_of(v).size() < (3 if v.is_bus else 1):
			continue
		done[cls] = true
		pl.global_position = v.global_position + v.global_transform.basis.x * 5.0
		g.camera.set_target(v)
		g.camera.zoom = 7.0 if cls != "onibus" else 10.0
		await _frames(50)
		await _shot("rua_%s_%s" % [cls, v.kind])
		shots += 1
		if shots >= 4:
			break
	g.camera.set_target(pl)
	# fila do catálogo, parada, com quem vai em cada um
	var base: Vector3 = g.city.spawn
	var x := 0.0
	var row: Array = []
	for id in DB.vehicles:
		var vd: Dictionary = DB.vehicles[id]
		if vd.get("classe", "") in ["barco", "skate"]:
			continue
		var v: Vehicle = tr.make_vehicle(id)
		v.set_mode(Vehicle.AI)
		var w := float(vd.get("larg", 1.8))
		x += w * 0.5 + 0.8
		v.global_position = base + Vector3(x, 0, 30.0)
		v.rotation.y = PI * 0.25
		x += w * 0.5
		crew._staff(v)
		row.append(v)
	pl.global_position = base + Vector3(x * 0.5, 0.3, 24.0)
	var step := 7
	for i in range(0, row.size(), step):
		var mid: Vehicle = row[mini(i + step / 2, row.size() - 1)]
		g.camera.focus_override = mid.global_position if "focus_override" in g.camera else Vector3.ZERO
		pl.global_position = mid.global_position + Vector3(0, 0.3, -7.0)
		g.camera.zoom = 9.0
		await _frames(80)
		await _shot("catalogo_%02d" % (i / step))
	for v: Vehicle in row:
		v.queue_free()
