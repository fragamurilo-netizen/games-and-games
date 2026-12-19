extends Node
## O teste usa boss_act e tick normais, não injeta transferência da xícara.
## Configura o mapa das três empresas e condições controladas para cobrir cada ramo.

func _sim(cid: String, num := 33) -> OfficeSim:
	var s := OfficeSim.new()
	s.setup(cid, "m", num)
	s._next_check = INF
	return s


func _courier(sim: OfficeSim) -> Employee:
	var e: Employee = sim.staff[0]
	sim.boss["pos"] = e.pos + Vector3(0.2, 0, 0)
	e.estado["estresse"] = 20.0
	e.estado["medo"] = 70.0
	return e


func _until(sim: OfficeSim, states: Array, timeout_ticks := 160) -> bool:
	for _i in timeout_ticks:
		if sim.coffee_order.get("state", "") in states:
			return true
		sim.tick(0.5)
	return sim.coffee_order.get("state", "") in states


func _ready() -> void:
	for c: String in ["agencia", "advocacia", "atendimento"]:
		var sim := _sim(c)
		var e := _courier(sim)
		assert(sim.boss_act(e.id,"mandar_cafe") == "")
		assert(sim.coffee_order["state"] == "aceito")
		assert(sim.boss_act(sim.staff[1].id,"mandar_cafe") != "")
		assert(_until(sim, ["retornando"]))
		assert(e.act["id"] == OfficeSim.COFFEE_CARRY)
		assert((sim.coffee_order["cup"] as Dictionary)["employee"] == e.id)
		assert((sim.boss["coffee"] as Dictionary).is_empty())
		var original_room := sim.layout.room_at(sim.boss["pos"])
		var destination := sim.layout.entrance_in
		if sim.layout.room_at(destination) == original_room:
			destination = sim.layout.slot_of_owner("mesa_chefe", "chefe")["approach"]
		assert(sim.layout.room_at(destination) != original_room)
		sim.boss_walk_to(destination)
		assert(_until(sim, ["entregue"]))
		assert(sim.layout.room_at(sim.boss["pos"]) == sim.layout.room_at(destination))
		assert(sim.layout.room_at(e.pos) == sim.layout.room_at(sim.boss["pos"]))
		assert(e.pos.distance_to(sim.boss["pos"]) <= OfficeSim.COFFEE_REACH + 0.1)
		var cup: Dictionary = sim.boss["coffee"]
		assert(cup["employee"] == e.id and cup["id"] == sim.coffee_order["id"])
		assert((sim.coffee_order["cup"] as Dictionary).is_empty())
		for _i in 10: sim.tick(0.5)
		var deliveries := 0
		for row: Dictionary in sim.log:
			if str(row["texto"]).contains(" entregou seu café."): deliveries += 1
		assert(deliveries == 1)
		assert(sim.boss_drink_coffee() and not sim.boss_drink_coffee())
		assert(sim.boss["coffee_consumed"] == 1 and sim.boss["coffee_sip_until"] > sim.abs_min)
		assert(sim.coffee_order["state"] == "consumido")
		print("COFFEE_PASS ", c, ": transfer once, moved room, consumed once")
	# Cancelamento antes da escuta.
	var queued := _sim("agencia")
	var far: Employee = queued.staff[0]
	queued.boss["pos"] = queued.layout.entrance_in
	assert((queued.boss["pos"] as Vector3).distance_to(far.pos) > 1.6)
	assert(queued.boss_act(far.id,"mandar_cafe") == "")
	assert(queued.coffee_order["state"] == "solicitado")
	queued.boss_go_desk()
	assert(queued.coffee_order["state"] == "cancelado")
	# Sem cafeteira, falha sem reserva ou efeito no alvo.
	var missing := _sim("agencia")
	var e := _courier(missing)
	var slots: Array = missing.layout.slots.duplicate(true)
	for s: Dictionary in missing.layout.slots:
		if s["tag"] == "cafe": s["tag"] = "indisponivel"
	assert(missing.boss_act(e.id,"mandar_cafe").contains("cafeteira"))
	missing.layout.slots = slots
	assert(missing.boss_act(e.id,"mandar_cafe") == "")
	# Bloqueio temporário das vagas.
	for s: Dictionary in missing.layout.slots_by_tag("cafe"):
		missing.reserved[s["i"]] = "other"
	assert(_until(missing,["aguardando"]))
	for s: Dictionary in missing.layout.slots_by_tag("cafe"):
		missing.reserved.erase(s["i"])
	assert(_until(missing,["retornando"]))
	assert(missing.boss_cancel_coffee() and not missing.boss_cancel_coffee())
	assert(missing.coffee_order["state"] == "cancelado" and (missing.coffee_order["cup"] as Dictionary).is_empty())
	assert(not missing.boss_drink_coffee())
	# Indisponibilidade depois de preparar.
	var gone := _sim("advocacia")
	var ge := _courier(gone)
	assert(gone.boss_act(ge.id,"mandar_cafe") == "")
	assert(_until(gone,["retornando"]))
	ge.status = "fora"
	ge.act_left = 40
	gone.tick(0.5)
	assert(gone.coffee_order["state"] == "falhou")
	assert((gone.coffee_order["cup"] as Dictionary).is_empty())
	assert((gone.boss["coffee"] as Dictionary).is_empty())
	# Recusa usa as reações normais; fixamos o peso para não depender do RNG.
	var refused := _sim("agencia")
	var re := _courier(refused)
	var action: Dictionary = DB.boss_actions["mandar_cafe"]
	var reactions: Array = action["reacoes"]
	action["reacoes"] = [reactions[-1]]
	assert(refused.boss_act(re.id,"mandar_cafe") == "")
	assert(refused.coffee_order["state"] == "recusado")
	action["reacoes"] = reactions
	var closing := _sim("atendimento")
	var ce := _courier(closing)
	assert(closing.boss_act(ce.id,"mandar_cafe") == "")
	assert(_until(closing,["retornando"]))
	closing.next_day()
	assert(closing.coffee_order["state"] == "falhou")
	assert((closing.boss["coffee"] as Dictionary).is_empty())
	print("COFFEE_PASS conflict, no coffee machine, delay, cancel, refusal, unavailable courier and day rollover")
	get_tree().quit()
