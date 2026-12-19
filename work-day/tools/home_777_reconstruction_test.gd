extends Node
const Flow = preload("res://scripts/home/home_reconstruction_flow.gd")
const State = preload("res://scripts/home/home_reconstruction.gd")
var passed := 0
var failed := 0
var company := "agencia"
var expected_office := 0
var departure_count := 0
var wrong_use := {}
var made_checkpoint := {}
var variant := "full"

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--company="):
			company = arg.trim_prefix("--company=")
		if arg == "--verify-reopen":
			variant = "reload"
	_go.call_deferred()

func _go() -> void:
	await get_tree().process_frame
	if variant == "full":
		_check(await _full_cycle(), "cycle_completed")
		_check(_file_fail_closed(), "fault_completed")
	else:
		_check(_verify_reopen(), "reload_completed")
	print("HOME_777_CHECKS %s %s %d %d" % [company, variant, passed, failed])
	get_tree().quit(1 if failed else 0)

func _full_cycle() -> bool:
	var sim := OfficeSim.new()
	sim.setup(company, "f", 2301, false)
	var initial_company_cash := sim.money
	var report_count := [0]
	sim.day_ended.connect(func(_report: Dictionary) -> void: report_count[0] += 1)
	sim._end_day()
	var closed_company_cash := sim.money
	_check(report_count[0] == 1 and sim.day_over and not is_equal_approx(initial_company_cash, closed_company_cash), "actual_report_and_costs")
	var statepath := _path("_cycle")
	_clear(statepath)
	var flow := Flow.new()
	get_tree().root.add_child(flow)
	flow.set_process(false)
	var appearance: Dictionary = (sim.boss.aparencia as Dictionary).duplicate(true)
	appearance["sexo"] = sim.boss.sexo
	_check(flow.prepare(company, appearance, statepath).ok, "prepare")
	flow.morning_departure.connect(func(next: int) -> void:
		departure_count += 1
		expected_office = next
		if sim.day_over and sim.day + 1 == next:
			sim.next_day()
			made_checkpoint = flow.office_checkpoint_ack(sim.day))
	_check(flow.enter_after_report(sim.day, 1160, 430000).ok, "physical_house_from_completed_shift")
	var world := flow.world
	if world == null:
		return false
	_check(world.get_world_3d() != get_tree().root.get_world_3d() and world.camera.current, "separate_world_and_camera")
	_check(world._player_anim != null and world._resident_anim != null, "player_and_resident_existing_rigs")
	_check(world.geometry.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D).size() >= 20, "architectural_and_furniture_solids")
	_check(flow.state.begin_evening(sim.day, 1160, 430000).get("already", false) and int(flow.state.snapshot.cash_cents) == 1830000, "pay_crossing_once")
	_check(not flow.attempt("tv").ok, "far_appliance_no_action")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(await _path_points(world, [[-0.50,7.06]]), "street_access")
	_check(flow.attempt("leave").get("error", "") == "precisa_dormir", "no_commute_without_night")
	_check(await _path_points(world, [[1.25,5.49]]), "broker_from_street")
	var listings := flow.attempt("broker")
	_check(listings.ok and listings.properties.size() == 4 and listings.properties[1].available and not listings.properties[1].affordable and not listings.properties[2].available, "only_complete_plans_listed_available")
	_check(not flow.state.buy("jardim", true).ok and not flow.state.buy("terrea", true).ok, "no_skip_and_no_purchase_without_income")
	flow._broker.close_button.pressed.emit()
	_check(await _path_points(world, [[1.08,5.08],[1.08,4.05]]), "reach_wall_test_start")
	world.set_drive(Vector2(0, -1))
	await _physics_frames(40)
	world.set_drive(Vector2.ZERO)
	_check(world.player.position.z > 3.76 and world.player.position.z < 3.95, "capsule_cannot_cross_solid_front_wall")
	_check(await _path_points(world, [[-0.55,5.3],[-0.5,4.02],[-0.5,2.78]]), "walk_through_front_door")
	_check(await _path_points(world, [[-0.51,1.34],[-2.77,1.38]]), "walk_to_tv")
	var before_lazer := int(flow.state.snapshot.needs.lazer)
	var before_minute := int(flow.state.snapshot.minute)
	_check(flow.attempt("tv").ok and int(flow.state.snapshot.needs.lazer) > before_lazer and int(flow.state.snapshot.minute) == before_minute + 30, "tv_changes_lazer_and_clock")
	await _physics_frames(74)
	_check(await _path_points(world, [[-2.68,1.65]]), "walk_to_sofa")
	var energy := int(flow.state.snapshot.needs.energia)
	_check(flow.attempt("sofa").ok and int(flow.state.snapshot.needs.energia) > energy, "sofa_restores_energy")
	await _physics_frames(74)
	_check(await _path_points(world, [[-0.54,1.29],[2.52,1.1],[2.55,-0.25],[2.55,-1.57],[3.19,-1.87]]), "bathroom_opening_and_shower")
	_check(flow.attempt("bathe").ok and int(flow.state.snapshot.needs.higiene) >= 90, "bath_restores_hygiene")
	await _physics_frames(74)
	_check(await _path_points(world, [[2.55,-1.47],[2.55,1.05],[0.29,1.05],[0.18,-0.36],[0.18,-1.89],[0.33,-2.15]]), "cooking_surface_reachable")
	_check(flow.attempt("eat").ok and int(flow.state.snapshot.needs.fome) >= 90, "real_meal_changes_need")
	await _physics_frames(74)
	# Lia walks to the back lawn after clock passes the threshold, not a replacement model.
	var same_resident := world.resident
	_check(await _path_points(world, [[0.29,-3.03],[0.18,-4.08],[0.25,-4.15]]), "walk_back_door_into_open_yard")
	await _physics_frames(100)
	_check(same_resident == world.resident and world.resident.position.z < -4.1, "resident_walked_the_schedule")
	var ties := int(flow.state.snapshot.needs.vinculo)
	var dialogue := flow.attempt("family")
	_check(dialogue.ok and str(dialogue.message).contains("quintal") and int(flow.state.snapshot.needs.vinculo) > ties, "contextual_family_conversation")
	_check(flow.attempt("family").get("no_change", false), "cannot_farm_dialogue")
	await _physics_frames(74)
	_check(await _path_points(world, [[0.0,-3.1],[0.13,-1.95],[0.26,-1.00],[0.25,1.08],[-2.27,1.08],[-2.29,-0.64],[-2.27,-1.36]]), "return_to_bedroom")
	before_minute = int(flow.state.snapshot.minute)
	_check(flow.attempt("sleep").get("error", "") == "confirmar_sono" and int(flow.state.snapshot.minute) == before_minute, "sleep_consent_before_time_jump")
	_check(flow.attempt("sleep").ok and flow.state.snapshot.phase == "morning_ready" and int(flow.state.snapshot.minute) == 450 and int(flow.state.snapshot.needs.energia) == 100, "sleep_sets_morning_and_rest")
	_check(is_equal_approx(sim.money, closed_company_cash) and sim.day == 1 and sim.day_over, "domestic_did_not_touch_company_or_clock")
	var reopen := State.new()
	_check(reopen.open(company, statepath).ok and reopen.snapshot.phase == "morning_ready" and int(reopen.snapshot.last_family_day) == 1, "resume_pending_morning")
	await _physics_frames(74)
	_check(await _path_points(world, [[-2.28,0.99],[-0.52,1.16],[-0.51,2.98],[-0.5,4.24],[-0.5,7.05]]), "work_commute_from_bedroom")
	_check(flow.attempt("leave").ok and made_checkpoint.get("ok", false) and expected_office == 2 and sim.day == 2 and departure_count == 1, "exclusive_return_acknowledged_by_actual_office")
	_check(not flow.attempt("leave").ok and departure_count == 1 and flow.world == null, "no_double_leave")
	_check(flow.state.snapshot.phase == "office", "home_phase_persisted_after_ack")
	flow.queue_free()
	await get_tree().process_frame
	return true

func _path_points(world: Node, route: Array) -> bool:
	for row: Array in route:
		var point := Vector2(row[0], row[1])
		if not await _walk(world, point):
			print("HOME_777_ROUTE_BLOCKED goal=%s player=%s" % [point, world.player.position])
			return false
	return true

func _walk(world: Node, point: Vector2) -> bool:
	for _frame in range(210):
		var from := Vector2(world.player.position.x, world.player.position.z)
		var delta := point - from
		if delta.length() < 0.087:
			world.set_drive(Vector2.ZERO)
			await get_tree().physics_frame
			return true
		world.set_drive(delta.normalized() * minf(1.0, delta.length() / 0.09))
		await get_tree().physics_frame
	world.set_drive(Vector2.ZERO)
	return false

func _physics_frames(count: int) -> void:
	for _i in count:
		await get_tree().physics_frame

func _file_fail_closed() -> bool:
	var path := _path("_fault")
	_clear(path)
	var state := State.new()
	_check(state.open(company, path).ok, "fault_prepare")
	_check(state.begin_evening(1, 1200, 430000).ok, "fault_valid_v1_primary")
	_check(state.action("bathe").ok, "fault_makes_backup")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string('{"version": 1,')
	f.close()
	var safe := State.new()
	_check(safe.open(company, path).get("recuperado", false) and safe.snapshot.last_action == "", "recover_last_valid_backup")
	_check(safe.action("eat").ok and FileAccess.get_file_as_string(path + ".bak").contains('"phase":"evening"'), "known_corrupt_primary_did_not_replace_backup")
	f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string('{"version": 2}')
	f.close()
	var future := State.new()
	_check(future.open(company, path).get("error", "") == "versao_nova" and future.snapshot.is_empty(), "future_save_not_rolled_back")
	var blocked := State.new()
	_check(blocked.open(company, "user://missing_home_qa_dir/" + company + ".json").ok, "new_state_can_be_previewed_before_write")
	_check(not blocked.begin_evening(1, 1145, 430000).ok and int(blocked.snapshot.cash_cents) == 1400000 and blocked.snapshot.phase == "office", "write_failure_no_partial_state")
	return true

func _verify_reopen() -> bool:
	var snapshot := State.new()
	var result := snapshot.open(company, _path("_cycle"))
	_check(result.ok and snapshot.snapshot.phase == "office" and int(snapshot.snapshot.day) == 1, "different_process_reads_checkpoint")
	_check(int(snapshot.snapshot.cash_cents) == 1830000 and int(snapshot.snapshot.needs.energia) == 100 and int(snapshot.snapshot.last_family_day) == 1, "property_and_effects_reloaded")
	_check(not snapshot.begin_evening(1, 1160, 430000).ok, "different_process_rejects_double_pay")
	return true

func _path(tag: String) -> String:
	return "user://qa_home_777_" + company + tag + ".json"

func _clear(path: String) -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)

func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("HOME_777_FAIL ", label)
