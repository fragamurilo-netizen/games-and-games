extends Node
## Confere o morador que vai de carro (Commuters): anda até o carro dele parado na rua, entra,
## sai dirigindo pelo trânsito com o jeito dele, encosta perto do destino, desce e segue a pé; o
## carro fica estacionado lá. De manhã cedo vários saem de casa de carro sozinhos.
##   godot --headless --path . -- --tool=commute_test

var g: Node
var tr: RegionTraffic
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _secs(s: float) -> void:
	# segundos de jogo: pelo relógio de parede, a máquina lenta simulava menos e o resultado mudava
	var played := 0.0
	while played < s:
		await get_tree().physics_frame
		played += get_physics_process_delta_time()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	tr = g.region_traffic
	if tr == null or tr.commuters == null:
		print("FALHA: sem RegionTraffic ou sem Commuters")
		get_tree().quit(1)
		return
	Clock.advance(maxf(10.0 * 60.0 - Clock.minute_of_day(), 0.0))
	await _secs(6.0)
	var cm: Commuters = tr.commuters
	var reg: RegionSim = g.region
	var focus: Vector3 = reg.focus
	# 1) uma viagem forçada: adulto com carro, destino a 500-800 m pelas ruas
	var p: Person = null
	for attempt in 40:         # a rua enche aos poucos: dá até 40 s de jogo para aparecer alguém
		for q: Person in reg.people:
			if q.is_adult() and q.alive() and q.state != Person.AWAY and q.ride.is_empty() and q.bid < 0 and cm.owns_car(q) and q.pos.distance_to(focus) < 120.0 and not cm.trips.has(q.id):
				p = q
				break
		if p:
			break
		await _secs(1.0)
	if p == null:
		_fail("ninguém com carro na rua perto do jogador")
		get_tree().quit(1)
		return
	var dest := Vector3.INF
	var gr: StreetGraph = tr._graph
	for n: int in gr.car_nodes:
		var d := gr.pos[n].distance_to(p.pos)
		if d > 260.0 and d < 380.0:
			dest = gr.pos[n] + Vector3(6, 0, 0)
			break
	var place := {"pos": dest, "nome": "comércio", "dentro": true}
	cm.cfg["a_pe_ate_m"] = 200.0             # a viagem do teste é curta para não depender de fila
	if not cm.try_drive(p, place, Clock.minutes + 300.0, dest):
		_fail("a viagem de carro não começou")
		get_tree().quit(1)
		return
	var v: Vehicle = cm.cars[p.id]
	print("viagem: %s (%d anos, id %d) vai de %s até %.0f m dali" % [p.full_name(), p.age, p.id, v.kind, p.pos.distance_to(dest)])
	var boarded := false
	var drove := false
	var prof := ""
	var off := false
	var t := Time.get_ticks_msec()
	# Conta o tempo do jogo: numa máquina lenta o relógio de parede acabava no meio da viagem.
	var played := 0.0
	var told := 0.0
	while played < 420.0 and Time.get_ticks_msec() - t < 900000:
		await get_tree().physics_frame
		played += get_physics_process_delta_time()
		if played - told >= 15.0 and is_instance_valid(v):
			told = played
			var now := tr.car_of(v)
			print("        %3.0f s de jogo: a %.0f m do destino, %.1f m/s, %s" % [played, v.global_position.distance_to(dest), absf(v.speed), "na rua, à frente %.0f m, parado há %.0f s" % [minf(minf(now.gap, now.stop_gap), 999.0), maxf(now.wait, now.blocked)] if now else "fora do trânsito"])
		if p.state == Person.RIDE:
			boarded = true
			# o jogador vai atrás (o foco acompanha, senão o carro some de vista e a agenda resolve)
			if is_instance_valid(v):
				var side := v.global_position + v.global_transform.basis.x * 22.0
				g.player.global_position = Vector3(side.x, reg._ground(side + Vector3(0, 1, 0), true), side.z)
			var c := tr.car_of(v)
			if c:
				prof = c.prof_id
				if c.spd > 3.0:
					drove = true
				if c.resident != p.id:
					_fail("o carro do morador não sabe quem dirige")
		if boarded and not cm.trips.has(p.id):
			off = true
			break
	await _secs(1.0)
	print("        entrou %s, dirigiu %s (perfil %s), desceu %s; agora \"%s\" a %.0f m do destino; carro %s a %.0f m do destino" % [boarded, drove, prof, off, p.label, p.pos.distance_to(dest), "estacionado" if is_instance_valid(v) and v.mode == Vehicle.PARKED else "?", v.global_position.distance_to(dest) if is_instance_valid(v) else -1.0])
	if not boarded:
		_fail("a pessoa não entrou no carro")
	if not drove:
		_fail("o carro do morador não andou no trânsito")
	if not is_instance_valid(v):
		_fail("a viagem acabou pela agenda (o carro sumiu ou desistiu), não estacionando")
	if not off or p.state == Person.RIDE:
		_fail("a pessoa não desceu do carro no destino")
	if is_instance_valid(v) and v.global_position.distance_to(dest) > 70.0:
		_fail("o carro parou longe do destino (%.0f m)" % v.global_position.distance_to(dest))
	if is_instance_valid(v) and (v.mode != Vehicle.PARKED or tr.car_of(v) != null):
		_fail("o carro não ficou estacionado no destino")
	cm.cfg["a_pe_ate_m"] = 450.0
	# 2) de manhã cedo: gente saindo de casa de carro sozinha
	Clock.advance(fposmod(6.6 * 60.0 - Clock.minute_of_day(), 1440.0))
	await _secs(1.0)
	var s0 := int(cm.stats["saidas"])
	await _secs(40.0)
	var riding := 0
	for c: RegionTraffic.RCar in tr.cars:
		if c.resident >= RegionSim.ID0:
			riding += 1
	print("manhã %s: %d saíram de carro em 40 s, %d dirigindo agora; %s" % [Clock.hhmm(), int(cm.stats["saidas"]) - s0, riding, cm.stats])
	# o teto (carro_proprio.max) pode já estar cheio: conta quem saiu e quem está dirigindo
	if int(cm.stats["saidas"]) - s0 + riding == 0:
		_fail("ninguém saiu de casa de carro de manhã")
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)
