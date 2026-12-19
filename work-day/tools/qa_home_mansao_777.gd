extends "res://tools/qa_home_jardim_777.gd"
## No injection of funds, calendar or work. Positioning only in repetitive prior-house prep.
func _run() -> void:
	receipt = "user://qa_mansao_%s.json" % company
	if phase == "acquire":
		if not _ck(not FileAccess.file_exists(checkpoint_path), "isolated_empty_test_profile"):
			_done()
			return
		var setup := OfficeSim.new()
		setup.setup(company, profile, int({"agencia":601,"advocacia":713,"atendimento":777}[company]), true, true)
		setup.save_agency_boundary("morning")
	else:
		profile_receipt = _json(receipt)
		if not _ck(not profile_receipt.is_empty(), "proof_from_independent_process"):
			_done()
			return
	game = (load("res://scripts/game.gd") as Script).new()
	add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	sim = game.sim
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "real_game_wired"):
		_done()
		return
	game._home.set_process(false)
	game.hud.set_speed(0)
	match phase:
		"acquire":
			_ck(await _turns_to_mansao(), "natural_fifty_five_shifts_completed")
		"reopen":
			_ck(await _mansion_night(), "entire_mansion_circuit_completed")
		"morning":
			_ck(_mansion_morning(), "next_day_reloaded_after_commute")
		_:
			_ck(false, "test_phase")
	_done()

func _turns_to_mansao() -> bool:
	var flow: Node = game._home
	var spending := 0
	var deliveries := 0
	for day in range(1, 56):
		if not await _shift():
			return false
		deliveries += (sim.report.get("agency_deliveries", []) as Array).size()
		var office := _json(checkpoint_path)
		var cash := sim.money
		var button := _report_button()
		if not _ck(button != null and sim.day == day and int(office.day) == day and office.phase == "closed", "real_closed_report_%d" % day):
			return false
		if not await _depart_to_house(button):
			return false
		var world: Node = flow.world
		if not _ck(world != null and int(flow.state.snapshot.paid_day) == day and int(flow.state.snapshot.cash_cents) == 1400000 + day * 430000 - spending
			and sim.money == cash and sim.day_over, "pay_once_personal_only_%d" % day):
			return false
		if day in [4, 20, 54, 55]:
			if day == 55:
				_ck(await _route(world, [[5.91,5.91]]), "walk_to_real_jardim_broker")
			else:
				await _fixture_near(world, "broker")
			flow.attempt("broker")
			var broker: Node = flow._broker
			if not _ck(broker != null, "property_catalog_from_real_broker_%d" % day):
				return false
			if day == 54:
				_ck(broker.choice_buttons.mansao.disabled and broker.approve.disabled and int(flow.state.snapshot.cash_cents) == 14920000, "mansion_cannot_be_bought_on_day_54")
				broker.close_button.pressed.emit()
			elif day == 55:
				_ck(deliveries > 0, "natural_project_deliveries_across_turns")
				return await _buy_mansao_real(flow, broker, world, office)
			else:
				var target := "terrea" if day == 4 else "jardim"
				var version := 2 if day == 4 else 3
				broker.choice_buttons[target].pressed.emit()
				broker.approve.pressed.emit()
				spending += 2800000 if day == 4 else 6900000
				if not _ck(flow.world != world and int(flow.state.snapshot.tier) == version - 1 and int(_json(checkpoint_path).v) == version,
					"previous_house_remains_buyable_on_day_%d" % day):
					return false
				await _frames(44)
		world = flow.world
		await _fixture_near(world, "sleep")
		if not _ck(flow.attempt("sleep").get("error", "") == "confirmar_sono" and flow.attempt("sleep").ok, "sleep_action_real_%d" % day):
			return false
		await _fixture_near(world, "leave")
		flow.attempt("leave")
		if not _ck(flow.world == null and sim.day == day + 1 and not sim.day_over and sim.money == cash, "same_office_return_once_%d" % day):
			return false
		game.hud.set_speed(0)
	return false

func _buy_mansao_real(flow: Node, broker: Node, old_world: Node, office: Dictionary) -> bool:
	if not _ck(not broker.choice_buttons.mansao.disabled and broker.approve.disabled, "fourth_offer_is_eligible"):
		return false
	broker.choice_buttons.mansao.pressed.emit()
	_ck(not broker.approve.disabled and int(flow.state.snapshot.cash_cents) == 15350000 and int(flow.state.snapshot.tier) == 2, "choose_does_not_charge")
	var start_hash := FileAccess.get_sha256(checkpoint_path)
	if DirAccess.make_dir_absolute(checkpoint_path + ".tmp") != OK:
		return false
	broker.approve.pressed.emit()
	_ck(flow.world == old_world and flow._broker == broker and int(flow.state.snapshot.cash_cents) == 15350000
		and FileAccess.get_sha256(checkpoint_path) == start_hash, "purchase_write_failure_preserves_house_wallet_and_save")
	DirAccess.remove_absolute(checkpoint_path + ".tmp")
	broker.approve.pressed.emit()
	if not _ck(flow.world != null and flow.world != old_world and not old_world.is_inside_tree() and int(flow.state.snapshot.tier) == 3, "commit_mounts_only_one_new_world"):
		return false
	var world: Node = flow.world
	var now := _json(checkpoint_path)
	broker.approve.pressed.emit()
	_ck(not flow.state.buy("mansao",true).ok and int(flow.state.snapshot.cash_cents) == 250000 and now.home.cash_cents == flow.state.snapshot.cash_cents,
		"double_confirmation_does_not_repeat_charge")
	_ck(int(now.v) == 4 and now.company == company and now.campaign == office.campaign and int(now.home.tier) == 3
		and now.cash == office.cash and _same_projects(now.projects, office.projects) and int(now.day) == 55 and int(now.home.paid_day) == 55,
		"one_atomic_checkpoint_persists_entire_boundary")
	var spoof := now.duplicate(true)
	spoof.v = 3
	_ck(not sim.agency_checkpoint._valid(spoof), "new_tier_cannot_masquerade_as_jardim_schema")
	_ck(world.plan.walls.size() > old_world.plan.walls.size() and world.plan.openings[0][3] == "z" and world.plan.openings[1][3] == "z"
		and world.plan.openings[2].size() == 3 and world.player.position.distance_to(Vector3(.05,.053,7.28)) < .02,
		"u_shape_has_court_and_three_independent_passages")
	var metrics := _budget(world)
	_ck(metrics.meshes <= 205 and metrics.solids <= 54, "bounded_static_scene_geometry")
	print("HOME_MANSAO_STATS ", JSON.stringify(metrics))
	var output := FileAccess.open(receipt, FileAccess.WRITE)
	if output == null:
		return false
	var saved := output.store_string(JSON.stringify({"campaign":now.campaign,"cash":now.cash,"projects":now.projects,"day":now.day,"needs":now.home.needs,"minute":now.home.minute}, "", true, true))
	output.close()
	return saved

func _mansion_night() -> bool:
	var flow: Node = game._home
	var world: Node = flow.world
	if not _ck(world != null and sim.day_over and sim.day == 55 and int(flow.state.snapshot.tier) == 3 and int(flow.state.snapshot.cash_cents) == 250000,
		"restart_reopens_paid_mansion_not_previous_tier"):
		return false
	_ck(flow.state.snapshot.campaign == profile_receipt.campaign and sim.money == float(profile_receipt.cash)
		and _same_projects(sim.projects, profile_receipt.projects) and flow.state.snapshot.needs == profile_receipt.needs
		and int(flow.state.snapshot.minute) == int(profile_receipt.minute), "same_work_needs_time_and_personal_balance")
	_ck(await _route(world, [[.05,5.67],[.05,3.10],[.02,-2.76],[.05,-4.83],[-2.48,-4.83],[-4.13,-4.83],[-4.46,-3.30],[-4.58,-1.39],[-6.14,-1.41],[-7.52,-1.38]]),
		"walk_from_gate_through_arcade_gallery_and_suite")
	var hygiene := int(flow.state.snapshot.needs.higiene)
	_ck(flow.attempt("bathe").ok and int(flow.state.snapshot.needs.higiene) > hygiene, "physical_shower_in_mansion")
	await _frames(74)
	_ck(await _route(world, [[-6.10,-1.40],[-4.60,-1.44],[-4.17,1.03],[-6.24,1.15],[-6.70,1.35],[-6.70,2.37],[-7.44,2.36]]), "bath_to_distinct_living_room")
	var leisure := int(flow.state.snapshot.needs.lazer)
	_ck(flow.attempt("tv").ok and int(flow.state.snapshot.needs.lazer) > leisure, "tv_at_authored_anchor")
	await _frames(74)
	_ck(await _route(world, [[-6.20,2.52],[-6.19,2.63]]), "sofa_anchor_has_clear_approach")
	var energy := int(flow.state.snapshot.needs.energia)
	_ck(flow.attempt("sofa").ok and int(flow.state.snapshot.needs.energia) > energy, "mansion_sofa_changes_energy")
	await _frames(74)
	_ck(await _route(world, [[-6.20,1.34],[-4.37,1.15],[-2.69,1.13],[-1.17,1.61],[-.68,2.94],[2.78,2.94],[3.84,2.85],[4.21,1.66],[6.83,1.59],[7.18,.86],[7.12,-.48]]),
		"two_side_portals_make_real_court_loop_to_kitchen")
	var food := int(flow.state.snapshot.needs.fome)
	_ck(flow.attempt("eat").ok and int(flow.state.snapshot.needs.fome) > food, "kitchen_has_real_meal_effect")
	await _frames(73)
	var station := str(flow.state.family_station())
	if station != "dinner":
		_ck(await _route(world, [[7.16,.89],[6.83,1.60],[4.22,1.66],[3.84,2.80],[2.83,2.96]]), "route_to_family_from_kitchen")
		if station == "living":
			_ck(await _route(world, [[-.73,2.93],[-1.21,1.59],[-2.62,1.19],[-3.85,1.12],[-4.67,1.24],[-4.64,1.60]]), "family_reachable_in_west_wing")
		else:
			_ck(await _route(world, [[2.22,2.63]]), "family_reachable_in_patio")
	await _frames(89)
	var conversation: Dictionary = flow.attempt("family")
	_ck(conversation.ok and ["pátio","galeria"].any(func(q: String) -> bool: return str(conversation.get("message", "")).contains(q)),
		"family_lines_depend_on_mansion_room")
	await _frames(74)
	if station == "living":
		_ck(await _route(world, [[-4.69,1.03],[-2.53,1.15],[-1.16,1.58],[-.31,2.82]]), "west_wing_opens_back_to_central_court")
	elif station == "dinner":
		_ck(await _route(world, [[7.18,.88],[6.83,1.59],[4.21,1.63],[3.84,2.75],[2.76,2.95],[-.30,2.98]]), "east_wing_opens_back_to_central_court")
	else:
		_ck(await _route(world, [[2.20,2.96],[-.31,2.96]]), "move_around_family_in_garden")
	_ck(await _route(world, [[.03,1.32],[.03,-2.83],[.02,-4.85],[-2.48,-4.83],[-4.35,-4.83],[-5.19,-4.59],[-6.15,-4.60]]),
		"third_door_and_rear_gallery_connect_to_bedroom")
	_ck(flow.attempt("sleep").get("error","") == "confirmar_sono" and flow.attempt("sleep").ok and int(flow.state.snapshot.needs.energia) == 100,
		"sleep_transitions_to_next_morning")
	await _frames(74)
	_ck(await _route(world, [[-5.13,-4.54],[-4.38,-4.84],[-2.47,-4.83],[.05,-4.83],[.04,-2.74],[.05,1.80],[.05,5.59],[.05,8.42],[.05,11.23]]),
		"walk_from_suite_to_commute_gate")
	var h := FileAccess.get_sha256(checkpoint_path)
	if DirAccess.make_dir_absolute(checkpoint_path + ".tmp") != OK:
		return false
	flow.attempt("leave")
	_ck(flow.world == world and sim.day == 56 and not game.hud.visible and flow.state.snapshot.phase == "morning_ready"
		and FileAccess.get_sha256(checkpoint_path) == h, "failed_departure_keeps_last_night_and_house_active")
	DirAccess.remove_absolute(checkpoint_path + ".tmp")
	var left: Dictionary = flow.attempt("leave")
	game.hud.next_day_request.emit()
	var saved := _json(checkpoint_path)
	_ck(left.ok and flow.world == null and sim.day == 56 and not sim.day_over and not game.lift.is_offsite(), "retry_advances_once_and_restores_office")
	_ck(int(saved.v) == 4 and int(saved.day) == 56 and int(saved.home.paid_day) == 55 and int(saved.home.cash_cents) == 250000
		and saved.home.phase == "office" and saved.cash == profile_receipt.cash and _same_projects(saved.projects,profile_receipt.projects),
		"entire_company_and_mansion_morning_checkpoint")
	return true

func _mansion_morning() -> bool:
	var flow: Node = game._home
	var state: Dictionary = flow.state.snapshot
	_ck(flow.world == null and sim.day == 56 and not sim.day_over and not game.lift.is_offsite(), "restart_reopens_day_56_only")
	_ck(int(state.tier) == 3 and int(state.paid_day) == 55 and int(state.cash_cents) == 250000 and state.campaign == profile_receipt.campaign
		and int(state.last_family_day) == 55 and int(state.needs.energia) == 100, "mansion_family_wallet_and_needs_survive_relaunch")
	_ck(not flow.state.buy("mansao", true).ok and _same_projects(sim.projects,profile_receipt.projects) and sim.money == float(profile_receipt.cash),
		"purchase_never_repeats_and_work_never_resets")
	return true

func _done() -> void:
	print("HOME_MANSAO_777 %s %s %d %d" % [company, phase, checks, fails])
	get_tree().quit(1 if fails else 0)
