extends "res://tools/qa_home_terrea_777.gd"
## Natural office production/income for 20 shifts; fast placement only for QA repeat commutes.
## The actual Jardim loop is verified with native capsule movement and real scene controls.
var profile_receipt: Dictionary

func _run() -> void:
	receipt = "user://qa_jardim_%s.json" % company
	if phase == "acquire":
		if not _ck(not FileAccess.file_exists(checkpoint_path), "isolated_empty_test_profile"):
			_done()
			return
		var setup := OfficeSim.new()
		setup.setup(company, profile, int({"agencia":601,"advocacia":713,"atendimento":777}[company]), true, true)
		setup.save_agency_boundary("morning")
	else:
		profile_receipt = _json(receipt)
		if not _ck(not profile_receipt.is_empty(), "proof_from_prior_process"):
			_done()
			return
	game = (load("res://scripts/game.gd") as Script).new()
	add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	sim = game.sim
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "game_real_in_selected_company"):
		_done()
		return
	game._home.set_process(false)
	game.hud.set_speed(0)
	match phase:
		"acquire":
			_ck(await _turns_until_jardim(), "natural_twenty_shifts_completed")
		"reopen":
			_ck(await _jardim_night(), "jardim_route_completed")
		"morning":
			_ck(_jardim_morning(), "jardim_return_reloaded")
		_:
			_ck(false, "test_phase")
	_done()

func _turns_until_jardim() -> bool:
	var flow: Node = game._home
	var prior_house_outlay := 0
	var signed_or_delivered := false
	for day in range(1, 21):
		if not await _shift():
			return false
		signed_or_delivered = signed_or_delivered or not sim.report.get("agency_deliveries", []).is_empty()
		var office := _json(checkpoint_path)
		var money_in_company := sim.money
		var button := _report_button()
		if not _ck(button != null and sim.day == day and int(office.day) == day and office.phase == "closed", "real_report_day_%d" % day):
			return false
		if not await _depart_to_house(button):
			return false
		var world: Node = flow.world
		if not _ck(world != null and int(flow.state.snapshot.paid_day) == day and int(flow.state.snapshot.cash_cents) == 1400000 + 430000 * day - prior_house_outlay,
			"real_personal_income_once_day_%d" % day):
			return false
		_ck(sim.money == money_in_company and sim.day == day and sim.day_over, "company_unchanged_at_home_day_%d" % day)
		if day == 4 or day == 19 or day == 20:
			if day == 20:
				_ck(await _route(world, [[4.32,5.66]]), "real_walk_to_second_home_broker")
			else:
				await _fixture_near(world, "broker")
			flow.attempt("broker")
			var selection: Node = flow._broker
			if not _ck(selection != null, "real_broker_day_%d" % day):
				return false
			if day == 19:
				_ck(selection.choice_buttons.jardim.disabled and selection.approve.disabled and int(flow.state.snapshot.cash_cents) == 6770000, "garden_unaffordable_at_day_19")
				selection.close_button.pressed.emit()
			elif day == 4:
				_ck(selection.choice_buttons.jardim.disabled and not selection.choice_buttons.terrea.disabled, "cannot_skip_second_home")
				selection.choice_buttons.terrea.pressed.emit()
				selection.approve.pressed.emit()
				if not _ck(int(flow.state.snapshot.tier) == 1 and int(_json(checkpoint_path).v) == 2 and flow.world != world, "second_home_still_bought_day_4"):
					return false
				prior_house_outlay = 2800000
				await _frames(42)
			else:
				_ck(signed_or_delivered, "operations_natural_deliveries_across_shifts")
				return await _acquire_jardim(flow, selection, world)
		world = flow.world
		await _fixture_near(world, "sleep")
		var arm: Dictionary = flow.attempt("sleep")
		if not _ck(arm.get("error", "") == "confirmar_sono" and flow.attempt("sleep").ok, "actual_sleep_effect_day_%d" % day):
			return false
		await _fixture_near(world, "leave")
		var gate: Dictionary = flow.attempt("leave")
		if not _ck(gate.ok and flow.world == null and sim.day == day + 1 and not sim.day_over, "valid_daily_office_callback_day_%d" % day):
			return false
		game.hud.set_speed(0)
	return false

func _fixture_near(world: Node, action: String) -> void:
	world.set_drive(Vector2.ZERO)
	world.player.position = world.target_positions[action]
	await _frames(2)

func _acquire_jardim(flow: Node, modal: Node, before: Node) -> bool:
	var contract := _json(checkpoint_path)
	var before_hash := FileAccess.get_sha256(checkpoint_path)
	if not _ck(not modal.choice_buttons.jardim.disabled and modal.choice_buttons.mansao.disabled and modal.approve.disabled, "only_next_garden_property_available"):
		return false
	modal.choice_buttons.jardim.pressed.emit()
	_ck(not modal.approve.disabled and int(flow.state.snapshot.cash_cents) == 7200000 and int(flow.state.snapshot.tier) == 1, "selection_only_reserves_nothing")
	if DirAccess.make_dir_absolute(checkpoint_path + ".tmp") != OK:
		return false
	modal.approve.pressed.emit()
	_ck(flow.world == before and flow._broker == modal and FileAccess.get_sha256(checkpoint_path) == before_hash
		and int(flow.state.snapshot.cash_cents) == 7200000, "io_failure_preserves_previous_house_and_wallet")
	DirAccess.remove_absolute(checkpoint_path + ".tmp")
	modal.approve.pressed.emit()
	if not _ck(flow.world != null and flow.world != before and not before.is_inside_tree()
		and int(flow.state.snapshot.tier) == 2, "commit_then_mount_new_garden_scene"):
		return false
	var world: Node = flow.world
	var current := _json(checkpoint_path)
	modal.approve.pressed.emit()
	_ck(not flow.state.buy("jardim", true).ok and not flow.state.buy("mansao", true).ok
		and int(flow.state.snapshot.cash_cents) == 300000, "no_double_purchase_and_no_unbuilt_mansion")
	_ck(world.plan.has("fence") and world.plan.walls.size() > before.plan.walls.size()
		and world.plan.openings[1][3] == "z" and world.player.position.distance_to(Vector3(4.62,.053,6.03)) < .02,
		"l_shape_open_garden_with_own_front_approach")
	_ck(int(current.v) == 3 and int(current.home.tier) == 2 and int(current.home.paid_day) == 20
		and current.campaign == contract.campaign and current.cash == contract.cash
		and _same_projects(current.projects, contract.projects), "atomic_campaign_work_wallet_persisted")
	var spoof := current.duplicate(true)
	spoof.v = 2
	_ck(not sim.agency_checkpoint._valid(spoof), "v2_cannot_silently_downgrade_bought_garden")
	var static_build := _budget(world)
	_ck(static_build.meshes <= 184 and static_build.solids <= 49, "garden_scene_structural_budget")
	print("HOME_JARDIM_STATS ", JSON.stringify(static_build))
	var saved := FileAccess.open(receipt, FileAccess.WRITE)
	if saved == null:
		return false
	var ok := saved.store_string(JSON.stringify({"campaign":current.campaign,"cash":current.cash,
		"projects":current.projects,"day":current.day,"needs":current.home.needs,"minute":current.home.minute}, "", true, true))
	saved.close()
	return ok

func _jardim_night() -> bool:
	var flow: Node = game._home
	var world: Node = flow.world
	if not _ck(world != null and sim.day_over and sim.day == 20 and int(flow.state.snapshot.tier) == 2
		and int(flow.state.snapshot.cash_cents) == 300000, "separate_process_reopens_jardim"):
		return false
	_ck(flow.state.snapshot.campaign == profile_receipt.campaign and _same_projects(sim.projects, profile_receipt.projects)
		and sim.money == float(profile_receipt.cash) and flow.state.snapshot.needs == profile_receipt.needs
		and int(flow.state.snapshot.minute) == int(profile_receipt.minute), "relaunch_keeps_work_renda_needs_and_time")
	_ck(await _route(world, [[4.62,4.77],[4.60,3.69],[.28,3.69],[.25,2.82],[-1.64,2.73],[-1.68,.70],[-1.97,.26],[-3.77,.15],[-3.81,-1.21]]),
		"garden_loop_uses_independent_side_door_and_back_gallery")
	_ck(await _route(world, [[-1.89,-1.22],[1.45,-1.22],[2.72,-1.25],[4.66,-1.45]]),
		"gallery_to_kitchen_behind_island")
	var food := int(flow.state.snapshot.needs.fome)
	_ck(flow.attempt("eat").ok and int(flow.state.snapshot.needs.fome) > food, "garden_house_meal")
	await _frames(73)
	_ck(await _route(world, [[4.69,-2.80],[4.64,-4.08],[4.99,-4.15]]), "ensuite_entry_not_a_wall_pass")
	var hygiene := int(flow.state.snapshot.needs.higiene)
	_ck(flow.attempt("bathe").ok and int(flow.state.snapshot.needs.higiene) > hygiene, "garden_house_hygiene")
	await _frames(73)
	_ck(await _route(world, [[4.67,-3.42],[4.72,-1.58],[4.72,.33],[4.21,3.72],[1.91,3.72],[.29,3.70],[-.23,2.75],[-.23,1.15],[-.12,1.17]]),
		"reaches_tv_by_the_side_of_the_sofa")
	var freedom := int(flow.state.snapshot.needs.lazer)
	_ck(flow.attempt("tv").ok and int(flow.state.snapshot.needs.lazer) > freedom, "garden_house_tv_time_and_need")
	await _frames(73)
	_ck(await _route(world, [[.23,1.17],[.72,1.19]]), "garden_house_sofa_anchor")
	var energy := int(flow.state.snapshot.needs.energia)
	_ck(flow.attempt("sofa").ok and int(flow.state.snapshot.needs.energia) > energy, "garden_house_sofa_need")
	await _frames(73)
	match str(flow.state.family_station()):
		"living":
			_ck(await _route(world, [[-.22,1.12],[-.22,2.8],[.25,3.49],[1.31,3.67]]), "family_garden_living_station_reachable")
		"dinner":
			_ck(await _route(world, [[-.24,1.14],[-.24,-.24],[.73,-.57],[2.78,-.76],[4.65,-1.11]]), "family_garden_kitchen_station_reachable")
		_:
			_ck(await _route(world, [[-.24,1.14],[-.24,2.71],[-1.69,2.72],[-1.75,.65]]), "family_garden_path_station_reachable")
	await _frames(90)
	var conversation: Dictionary = flow.attempt("family")
	_ck(conversation.ok and ["galeria","jardim"].any(func(word: String) -> bool: return str(conversation.get("message", "")).contains(word)), "family_has_residence_specific_lines")
	await _frames(73)
	if world.player.position.x < -.67 and world.player.position.z > -.55:
		_ck(await _route(world, [[-1.95,.27],[-3.81,.14],[-3.81,-1.19]]), "garden_to_back_gallery")
	elif world.player.position.z > 1.65:
		_ck(await _route(world, [[.21,3.48],[-.24,2.81],[-1.68,2.75],[-1.7,.63],[-1.97,.27],[-3.79,.15],[-3.81,-1.2]]), "living_to_bedroom_via_covered_garden")
	else:
		_ck(await _route(world, [[2.93,-1.43],[-1.21,-1.39],[-3.83,-1.3]]), "kitchen_gallery_navigation")
	_ck(await _route(world, [[-4.51,-1.64],[-4.59,-2.81],[-4.58,-3.16]]), "independent_bedroom_door_and_mattress")
	_ck(flow.attempt("sleep").get("error", "") == "confirmar_sono" and flow.attempt("sleep").ok and int(flow.state.snapshot.needs.energia) == 100,
		"sleep_fully_works_in_garden_house")
	await _frames(73)
	_ck(await _route(world, [[-4.58,-1.51],[-3.82,-.92],[-3.81,.14],[-1.99,.24],[-1.68,.65],[-1.68,2.75],[.23,2.86],[1.8,3.22],[4.61,3.28],[4.62,4.8],[4.62,8.72]]),
		"street_and_commute_after_garden_sleep")
	var result: Dictionary = flow.attempt("leave")
	_ck(result.ok and flow.world == null and sim.day == 21 and not sim.day_over and not game.lift.is_offsite(),
		"to_actual_office_from_garden_gate")
	game.hud.next_day_request.emit()
	var next := _json(checkpoint_path)
	_ck(sim.day == 21 and int(next.day) == 21 and int(next.v) == 3 and next.home.phase == "office" and int(next.home.tier) == 2
		and int(next.home.paid_day) == 20 and int(next.home.cash_cents) == 300000 and next.cash == profile_receipt.cash,
		"one_idempotent_callback_writes_joint_morning")
	return true

func _jardim_morning() -> bool:
	var state: Dictionary = game._home.state.snapshot
	_ck(game._home.world == null and game.hud.visible and not game.lift.is_offsite() and sim.day == 21 and not sim.day_over,
		"day_21_is_the_same_on_relaunch")
	_ck(int(state.tier) == 2 and int(state.paid_day) == 20 and int(state.cash_cents) == 300000 and state.campaign == profile_receipt.campaign
		and int(state.last_family_day) == 20 and int(state.needs.energia) == 100, "new_home_family_wallet_and_needs_retained")
	_ck(not game._home.state.buy("jardim",true).ok and _same_projects(sim.projects,profile_receipt.projects)
		and sim.money == float(profile_receipt.cash), "cannot_repay_or_replace_work_after_restart")
	return true

func _done() -> void:
	print("HOME_JARDIM_777 %s %s %d %d" % [company, phase, checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
