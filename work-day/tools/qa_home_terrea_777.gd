extends "res://tools/qa_home_operacoes_777.gd"
## Drives the Game naturally through four shifts. No money/progress injected.
var exit_day := 0

func _run() -> void:
	receipt = "user://qa_terrea_%s.json" % company
	var prior := {}
	if phase == "acquire":
		if not _ck(not FileAccess.file_exists(checkpoint_path), "isolated_profile"):
			_done()
			return
		var first := OfficeSim.new()
		var seed := int({"agencia": 601, "advocacia": 713, "atendimento": 777}[company])
		first.setup(company, profile, seed, true, true)
		first.save_agency_boundary("morning")
		_ck(int(_json(checkpoint_path).v) == 1, "open_legacy_office_checkpoint")
	else:
		prior = _json(receipt)
		if not _ck(not prior.is_empty(), "separate_purchase_process"):
			_done()
			return
	game = (load("res://scripts/game.gd") as Script).new()
	add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	sim = game.sim
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "real_game_with_active_home"):
		_done()
		return
	game._home.set_process(false)
	game.hud.set_speed(0)
	match phase:
		"acquire":
			_ck(await _earn_and_buy(), "purchase_route_complete")
		"reopen":
			_ck(await _reopen_terrea(prior), "domestic_route_and_return_complete")
		"morning":
			_ck(_reopen_after_return(prior), "morning_process_complete")
		_:
			_ck(false,"phase_exists")
	_done()

func _earn_and_buy() -> bool:
	var flow: Node = game._home
	for actual_day: int in range(1, 5):
		if not await _shift():
			return false
		var go := _report_button()
		if not _ck(go != null and sim.day == actual_day, "report_of_day_%d" % actual_day):
			return false
		if not await _depart_to_house(go):
			return false
		var world: Node = flow.world
		if not _ck(world != null and int(flow.state.snapshot.cash_cents) == 1400000 + actual_day * 430000
			and int(flow.state.snapshot.paid_day) == actual_day and int(flow.state.snapshot.tier) == 0, "real_wages_once_day_%d" % actual_day):
			return false
		_ck(int(_json(checkpoint_path).v) == 1, "compacta_continues_with_legacy_schema_day_%d" % actual_day)
		if actual_day == 1 or actual_day == 3:
			_ck(await _route(world, [[1.25,5.48]]), "compacta_broker_day_%d" % actual_day)
			flow.interact_here()
			if not _ck(flow._broker != null and flow._broker.choice_buttons.terrea.disabled and flow._broker.approve.disabled, "not_for_sale_without_enough_personal_income_day_%d" % actual_day):
				return false
			flow._broker.close_button.pressed.emit()
		if actual_day == 4:
			return await _complete_purchase(flow, world)
		if not _ck(await _route(world, [[-.52,4.15],[-.52,3.02],[-.51,1.21],[-2.27,1.21],[-2.27,-.64],[-2.26,-1.36]]), "compacta_night_route_day_%d" % actual_day):
			return false
		flow.attempt("sleep")
		if not _ck(flow.attempt("sleep").ok, "confirmed_sleep_day_%d" % actual_day):
			return false
		await _frames(74)
		if not _ck(await _route(world, [[-2.27,1.13],[-.51,1.17],[-.51,2.97],[-.51,4.26],[-.51,7.05]]), "compacta_gate_walk_day_%d" % actual_day):
			return false
		flow.attempt("leave")
		if not _ck(sim.day == actual_day + 1 and flow.world == null and not sim.day_over and game.hud.visible, "returned_to_real_work_day_%d" % actual_day):
			return false
		game.hud.set_speed(0)
	return false

func _complete_purchase(flow: Node, compact: Node) -> bool:
	var old := _json(checkpoint_path)
	var old_guid := str(old.campaign)
	if not _ck(await _route(compact, [[1.25,5.48]]), "reaches_compacta_broker_from_street"):
		return false
	flow.interact_here()
	var modal: Node = flow._broker
	if not _ck(modal != null and modal.approve.disabled and not modal.choice_buttons.terrea.disabled
		and modal.choice_buttons.jardim.disabled and modal.choice_buttons.mansao.disabled, "only_next_property_available"):
		return false
	modal.choice_buttons.terrea.pressed.emit()
	_ck(not modal.approve.disabled and int(flow.state.snapshot.tier) == 0 and int(flow.state.snapshot.cash_cents) == 3120000, "selection_costs_nothing")
	var before_hash := FileAccess.get_sha256(checkpoint_path)
	if DirAccess.make_dir_absolute(checkpoint_path + ".tmp") != OK:
		return false
	modal.approve.pressed.emit()
	_ck(flow.world == compact and flow._broker == modal and int(flow.state.snapshot.cash_cents) == 3120000
		and FileAccess.get_sha256(checkpoint_path) == before_hash, "failed_io_does_not_charge_or_change_the_house")
	DirAccess.remove_absolute(checkpoint_path + ".tmp")
	modal.approve.pressed.emit()
	if not _ck(flow.world != null and flow.world != compact and not compact.is_inside_tree(), "after_commit_spawn_in_distinct_scene"):
		return false
	var fresh: Node = flow.world
	_ck(fresh.player.position.distance_to(Vector3(2.96,0.053,5.55)) < 0.023
		and fresh.plan.walls.size() != compact.plan.walls.size() and fresh.plan.openings[2][3] == "z", "not_a_rescaled_compacta")
	modal.approve.pressed.emit()
	_ck(not flow.state.buy("terrea", true).ok and int(flow.state.snapshot.cash_cents) == 320000, "two_clicks_only_one_debit")
	_ck(not flow.state.buy("jardim", true).ok, "no_unreleased_tier_purchase")
	var bought := _json(checkpoint_path)
	var spoofed_schema := bought.duplicate(true)
	spoofed_schema.v = 1
	_ck(int(bought.v) == 2 and not sim.agency_checkpoint._valid(spoofed_schema), "version_2_prevents_downgrade_and_old_house_loss")
	_ck(bought.campaign == old_guid and bought.home.campaign == old_guid and bought.cash == old.cash
		and _same_projects(bought.projects, old.projects) and int(bought.home.tier) == 1 and int(bought.home.paid_day) == 4
		and int(bought.home.cash_cents) == 320000, "atomic_same_campaign_company_data_untouched")
	var stats := _budget(fresh)
	_ck(stats["solids"] <= 45 and stats["meshes"] <= 145, "static_geometry_budget")
	print("HOME_TERREA_STATS ", JSON.stringify(stats))
	await _frames(45)
	return _save_receipt(bought)

func _reopen_terrea(prior: Dictionary) -> bool:
	var flow: Node = game._home
	var world: Node = flow.world
	if not _ck(world != null and sim.day_over and sim.day == 4 and int(flow.state.snapshot.tier) == 1
		and int(flow.state.snapshot.cash_cents) == 320000 and world.plan.has("fence"), "save_reopens_terrea_not_compacta"):
		return false
	var bought := _json(checkpoint_path)
	_ck(bought.campaign == prior.campaign and bought.cash == prior.cash and _same_projects(bought.projects, prior.projects), "bought_tier_reuses_work_progress")
	_ck(await _route(world, [[2.95,4.64],[2.95,3.05],[3.66,2.93],[3.73,1.58],[3.78,-.74],[3.8,-1.84]]), "front_veranda_to_patios_dining_entrance")
	_ck(await _route(world, [[3.22,-1.85],[2.58,-1.88],[1.53,-1.81],[.93,-2.17],[.95,-3.21]]), "second_patio_opening_rejoins_kitchen")
	var hunger := int(flow.state.snapshot.needs.fome)
	_ck(flow.attempt("eat").ok and int(flow.state.snapshot.needs.fome) > hunger, "kitchen_effect_in_terrea")
	await _frames(74)
	_ck(await _route(world, [[.95,-2.16],[.86,-.65],[.89,.79],[-3.47,.81],[-4.16,1.21]]), "kitchen_to_recessed_living_room")
	var leisure := int(flow.state.snapshot.needs.lazer)
	_ck(flow.attempt("tv").ok and int(flow.state.snapshot.needs.lazer) > leisure, "tv_effect_in_terrea")
	await _frames(74)
	_ck(await _route(world, [[-3.48,1.47]]), "distinct_sofa_approach")
	var energy := int(flow.state.snapshot.needs.energia)
	_ck(flow.attempt("sofa").ok and int(flow.state.snapshot.needs.energia) > energy, "sofa_effect_in_terrea")
	await _frames(74)
	_ck(await _route(world, [[-3.46,.85],[-1.04,.86],[-1.05,-.97],[-2.29,-1.02],[-4.16,-.98]]), "hall_bathroom_side_door")
	var hygiene := int(flow.state.snapshot.needs.higiene)
	_ck(flow.attempt("bathe").ok and int(flow.state.snapshot.needs.higiene) > hygiene, "bath_effect_in_terrea")
	await _frames(74)
	_ck(await _route(world, [[-2.25,-.97],[-1.05,-.97],[-1.06,1.03]]), "return_from_intimate_rooms")
	match str(flow.state.family_station()):
		"outdoors":
			_ck(await _route(world, [[-1.03,.68],[3.71,.68],[3.75,-.65],[3.73,-2.0]]), "family_in_patios_authored_station")
		"dinner":
			_ck(await _route(world, [[.84,-1.13],[.95,-2.92]]), "family_in_kitchen_authored_station")
		_:
			_ck(await _route(world, [[.75,1.03]]), "family_in_living_authored_station")
	await _frames(90)
	var conversation: Dictionary = flow.attempt("family")
	_ck(conversation.ok and ["varanda", "pátio"].any(func(word: String) -> bool: return str(conversation.get("message", "")).contains(word)), "regional_family_dialogue_uses_new_space")
	await _frames(74)
	if world.player.position.x > 2.17 and world.player.position.z < .2:
		_ck(await _route(world, [[3.71,-.33],[3.72,.68],[-1.04,.68]]), "return_through_second_patio_route")
	if world.player.position.z < .28:
		_ck(await _route(world, [[.88,-.69],[.80,1.06]]), "return_via_kitchen")
	_ck(await _route(world, [[-1.04,1.06],[-1.03,-1.48],[-1.04,-3.36],[-2.83,-3.45]]), "bedroom_independent_side_door")
	_ck(flow.attempt("sleep").get("error", "") == "confirmar_sono" and flow.attempt("sleep").ok and int(flow.state.snapshot.needs.energia) == 100, "sleep_applies_in_new_home")
	await _frames(74)
	_ck(await _route(world, [[-1.04,-3.36],[-1.04,.69],[2.91,.69],[3.72,.82],[3.7,2.90],[2.96,3.33],[2.96,4.52],[2.96,7.57]]), "bedroom_to_front_veranda_then_street")
	var result: Dictionary = flow.attempt("leave")
	_ck(result.ok and sim.day == 5 and not sim.day_over and flow.world == null and not game.lift.is_offsite(), "tier_two_returns_to_actual_office")
	var morning := _json(checkpoint_path)
	_ck(int(morning.v) == 2 and morning.phase == "morning" and morning.home.phase == "office"
		and int(morning.home.tier) == 1 and morning.cash == prior.cash
		and int(morning.home.cash_cents) == 320000, "morning_checkpoint_contains_paid_home_and_company_cash")
	return true

func _reopen_after_return(prior: Dictionary) -> bool:
	var flow: Node = game._home
	var state: Dictionary = flow.state.snapshot
	_ck(flow.world == null and sim.day == 5 and not sim.day_over and game.hud.visible, "office_restored_morning_after_purchase")
	_ck(int(state.tier) == 1 and int(state.paid_day) == 4 and state.campaign == prior.campaign
		and int(state.cash_cents) == 320000 and int(state.last_family_day) == 4 and int(state.needs.energia) == 100, "home_tier_wallet_family_needs_reopen")
	_ck(not flow.state.buy("terrea", true).ok and _same_projects(sim.projects, prior.projects) and sim.money == float(prior.cash), "no_double_charge_or_work_reset")
	return true

func _save_receipt(bought: Dictionary) -> bool:
	var out := FileAccess.open(receipt, FileAccess.WRITE)
	if out == null:
		return false
	var ok := out.store_string(JSON.stringify({"campaign": bought.campaign, "cash": bought.cash, "projects": bought.projects}, "", true, true))
	out.close()
	return ok

func _budget(world: Node) -> Dictionary:
	var stats := {"meshes":0,"solids":0,"triangles":0}
	for node: Node in world.geometry.get_children():
		if node is MeshInstance3D:
			stats.meshes += 1
			stats.triangles += node.mesh.get_faces().size() / 3
		elif node is StaticBody3D:
			stats.solids += 1
	return stats

func _done() -> void:
	print("HOME_TERREA_777 %s %s %d %d" % [company, phase, checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
