extends Node
## The real Game, actual report button and native physics. All writes go to a disposable profile.
var company := "agencia"
var source := ""
var profile := "m"
var phase := "night"
var checks := 0
var fails := 0
var game: Node
var sim: OfficeSim
var checkpoint_path := ""
var receipt := ""

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="): company = arg.trim_prefix("--empresa=")
		if arg.begins_with("--source="): source = arg.trim_prefix("--source=")
		if arg.begins_with("--perfil="): profile = arg.trim_prefix("--perfil=")
		if arg.begins_with("--phase="): phase = arg.trim_prefix("--phase=")
	checkpoint_path = _path(company, profile)
	receipt = "user://qa_home_ops_%s_m.json" % (source if not source.is_empty() else company)
	_run.call_deferred()

func _run() -> void:
	if phase == "night":
		if FileAccess.file_exists(checkpoint_path):
			_ck(false, "fresh_disposable_profile")
			_done()
			return
		var setup := OfficeSim.new()
		var seed := int({"agencia": 601, "advocacia": 713, "atendimento": 777}[company])
		setup.setup(company, profile, seed, true, true)
		setup.save_agency_boundary("morning")
	var trusted: Dictionary = _json(receipt) if phase != "night" else {}
	var blocked_src := ""
	if phase == "isolation":
		blocked_src = FileAccess.get_sha256(_path(source, "m"))
	game = (load("res://scripts/game.gd") as Script).new()
	game._boss_sex = profile
	add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	sim = game.sim
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "real_game_home_wired"):
		_done()
		return
	game.hud.set_speed(0)
	game._home.set_process(false) # fixture uses real physics loop with deterministic input directions
	if phase == "night":
		_ck(await _night(), "night_completed")
	elif phase == "resume":
		_ck(await _resume(trusted), "resume_completed")
	elif phase == "morning":
		_ck(_morning(trusted), "morning_completed")
	elif phase == "isolation":
		_ck(_isolate(trusted, blocked_src), "isolation_completed")
	_done()

func _night() -> bool:
	if not await _shift():
		return false
	var original := _json(checkpoint_path)
	var balance := sim.money
	_ck(original.phase == "closed" and not original.has("home") and game.hud.modal_open(), "office_report_persisted_before_commute")
	var active := sim.projects.filter(func(p: Dictionary) -> bool: return not sim.agency_flow.state(p).is_empty())
	_ck(not active.is_empty(), "operation_projects_exist")
	_ck(active.any(func(p: Dictionary) -> bool: return not sim.agency_flow.state(p).get("signoffs", []).is_empty())
		or not sim.report.get("agency_deliveries", []).is_empty(), "at_least_one_operational_step_run")
	var button := _report_button()
	if not _ck(button != null and game.hud.next_day_request.get_connections().size() == 1, "one_real_report_action"):
		return false
	if not await _depart_to_house(button):
		return false
	var flow: Node = game._home
	var world: Node = flow.world
	if not _ck(world != null and not game.hud.visible and sim.day_over and sim.day == int(original.day), "report_to_real_street_same_day"):
		return false
	sim.boss["moving"] = false
	var captured := FileAccess.get_sha256(checkpoint_path)
	game.hud.next_day_request.emit()
	_ck(FileAccess.get_sha256(checkpoint_path) == captured and int(flow.state.snapshot.cash_cents) == 1830000, "duplicate_report_no_duplicate_payout")
	await _frames(2)
	_ck(await _route(world, [[-0.5,4.03],[-0.5,1.28],[-2.77,1.37]]), "street_to_real_tv")
	var old_need := int(flow.state.snapshot.needs.lazer)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.keycode = KEY_E
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame
	_ck(int(flow.state.snapshot.needs.lazer) > old_need and flow.state.snapshot.last_action == "tv", "overlay_keyboard_uses_real_tv_and_need")
	await _frames(75)
	_ck(await _route(world, [[-0.55,1.25],[2.52,1.1],[2.55,-0.33],[2.55,-1.58],[3.16,-1.87]]), "walk_to_shower")
	_ck(flow.interact_here().ok and int(flow.state.snapshot.needs.higiene) >= 95, "shower_affects_save")
	var store := _json(checkpoint_path)
	_ck(store.phase == "closed" and store.home.phase == "evening" and store.home.last_action == "bathe", "one_shared_office_and_home_checkpoint")
	_ck(str(store.campaign).length() == 32 and store.campaign == store.home.campaign and store.company == store.home.company and store.profile == store.home.profile, "same_campaign_across_envelope_and_home")
	_ck(_same_projects(store.projects, original.projects) and sim.money == balance and int(store.day) == int(original.day), "house_action_never_changes_projects_cash_or_work_day")
	var operations := PackedStringArray()
	for project: Dictionary in store.projects: operations.append(str(project.id))
	var data := {"company": company,"campaign": store.campaign,"cash": balance,"day": store.day,
		"project_ids": Array(operations),"projects":store.projects,"needs":store.home.needs,"hour":store.home.minute,
		"personal":store.home.cash_cents}
	var out := FileAccess.open(receipt, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string(JSON.stringify(data, "", true, true))
	out.close()
	return true

func _resume(private_receipt: Dictionary) -> bool:
	var flow: Node = game._home
	var world: Node = flow.world
	if not _ck(world != null and not private_receipt.is_empty() and sim.day_over and not game.hud.visible, "reopen_inside_active_home_not_report"):
		return false
	_ck(int(flow.state.snapshot.minute) == int(private_receipt.hour) and flow.state.snapshot.needs == private_receipt.needs and int(flow.state.snapshot.cash_cents) == int(private_receipt.personal), "needs_time_wallet_persist_across_processes")
	_ck(sim.money == float(private_receipt.cash) and _same_projects(sim.projects, private_receipt.projects), "works_in_progress_and_cash_remain")
	var raw := _json(checkpoint_path)
	var malformed := raw.duplicate(true)
	malformed.home.campaign = "0123456789abcdef0123456789abcdef"
	_ck(not sim.agency_checkpoint._valid(malformed), "foreign_campaign_rejected")
	malformed = raw.duplicate(true)
	malformed.home.company = "other"
	_ck(not sim.agency_checkpoint._valid(malformed), "foreign_company_rejected")
	malformed = raw.duplicate(true)
	malformed.home.profile = "f"
	_ck(not sim.agency_checkpoint._valid(malformed), "foreign_avatar_rejected")
	malformed = raw.duplicate(true)
	malformed.projects.append(raw.projects[0].duplicate(true))
	_ck(not sim.agency_checkpoint._valid(malformed), "duplicate_operational_id_rejected")
	malformed = raw.duplicate(true)
	malformed.home.day += 1
	malformed.home.paid_day += 1
	_ck(not sim.agency_checkpoint._valid(malformed), "wrong_domestic_day_rejected")
	_ck(await _route(world, [[-0.5,4.08],[-0.51,1.37]]), "front_door_after_reopen")
	match str(flow.state.family_station()):
		"outdoors":
			_ck(await _route(world, [[0.12,0.43],[0.19,-1.41],[0.18,-2.18],[0.21,-3.3],[0.23,-4.12]]), "resumed_family_in_yard")
		"dinner":
			_ck(await _route(world, [[0.12,0.39],[0.19,-1.37],[0.18,-1.98]]), "resumed_family_in_kitchen")
		_:
			_ck(await _route(world, [[-1.20,1.63]]), "resumed_family_in_living_room")
	var ties := int(flow.state.snapshot.needs.vinculo)
	var talk: Dictionary = flow.attempt("family")
	_ck(talk.ok and not str(talk.get("message", "")).is_empty() and int(flow.state.snapshot.needs.vinculo) > ties, "family_conversation_applied")
	_ck(flow.attempt("family").get("no_change", false), "family_effect_not_repeated")
	await _frames(75)
	if world.player.position.z < -3.5:
		_ck(await _route(world, [[0.21,-3.04]]), "return_from_open_yard")
	if world.player.position.z < 0.41:
		_ck(await _route(world, [[0.2,-1.25],[0.15,1.09]]), "return_from_kitchen")
	_ck(await _route(world, [[-2.27,1.08],[-2.28,-0.62],[-2.26,-1.38]]), "bedroom_reachable")
	_ck(flow.attempt("sleep").get("error", "") == "confirmar_sono", "require_confirmation_before_sleep")
	_ck(flow.attempt("sleep").ok and flow.state.snapshot.phase == "morning_ready" and int(flow.state.snapshot.needs.energia) == 100, "sleep_until_morning")
	await _frames(75)
	_ck(await _route(world, [[-2.28,1.09],[-0.52,1.14],[-0.51,2.8],[-0.5,4.4],[-0.5,7.05]]), "safely_commute_to_gate")
	var last_night := FileAccess.get_sha256(checkpoint_path)
	var tmp := checkpoint_path + ".tmp"
	# Simulate no writable temp target. Never change the last committed data.
	if DirAccess.make_dir_absolute(tmp) != OK:
		return false
	flow.attempt("leave")
	_ck(world == flow.world and not game.hud.visible and int(sim.day) == int(private_receipt.day) + 1
		and FileAccess.get_sha256(checkpoint_path) == last_night
		and str(flow.state.snapshot.phase) == "morning_ready", "checkpoint_write_failure_keeps_house_and_last_good_night")
	game.hud.next_day_request.emit()
	_ck(int(sim.day) == int(private_receipt.day) + 1, "report_cannot_advance_during_retry")
	DirAccess.remove_absolute(tmp)
	flow.attempt("leave")
	_ck(flow.world == null and game.hud.visible and not sim.day_over and int(sim.day) == int(private_receipt.day) + 1
		and not game.lift.is_offsite(), "retry_returns_once_to_proper_office_floor")
	var morning := _json(checkpoint_path)
	_ck(morning.phase == "morning" and morning.home.phase == "office" and int(morning.day) == int(private_receipt.day) + 1, "atomic_morning_commit")
	_ck(morning.campaign == private_receipt.campaign and int(morning.home.cash_cents) == int(private_receipt.personal)
		and morning.cash == private_receipt.cash and _same_projects(morning.projects, private_receipt.projects), "small_personal_needs_did_not_change_company_operations")
	return true

func _morning(private_receipt: Dictionary) -> bool:
	if not _ck(not private_receipt.is_empty() and not sim.day_over and int(sim.day) == int(private_receipt.day) + 1, "new_process_reopens_exact_morning"):
		return false
	_ck(game._home.world == null and game.hud.visible and not game.hud.modal_open() and not game.lift.is_offsite(), "no_stale_house_elevator_or_report")
	_ck(sim.money == float(private_receipt.cash) and _same_projects(sim.projects, private_receipt.projects), "active_company_work_survives_morning_reload")
	var snapshot: Dictionary = game._home.state.snapshot
	_ck(int(snapshot.paid_day) == int(private_receipt.day) and int(snapshot.cash_cents) == int(private_receipt.personal)
		and int(snapshot.needs.energia) == 100 and int(snapshot.last_family_day) == int(private_receipt.day), "payment_conversation_and_needs_reopen")
	game.hud.next_day_request.emit()
	_ck(sim.day == int(private_receipt.day) + 1
		and not FileAccess.file_exists("user://work_day_home_%s_v1.json" % company), "no_second_day_or_separate_home_file")
	return true

func _isolate(private_receipt: Dictionary, blocked_src: String) -> bool:
	if not _ck(not private_receipt.is_empty() and not blocked_src.is_empty() and (company != source or profile != "m"), "different_valid_slot"):
		return false
	_ck(sim.day == 1 and not sim.day_over and sim.money == float(sim.company.dinheiro_inicial)
		and int(game._home.state.snapshot.cash_cents) == 1400000, "independent_company_or_avatar")
	_ck(game._home.state.snapshot.campaign != private_receipt.campaign and game._home.world == null, "cannot_load_foreign_house")
	sim.save_agency_boundary("morning")
	_ck(FileAccess.get_sha256(_path(source, "m")) == blocked_src and FileAccess.file_exists(checkpoint_path), "separate_write_preserves_original")
	return true

func _shift() -> bool:
	var tick := 0
	while not sim.day_over and tick < 1800:
		if not sim.pending_event.is_empty():
			await get_tree().process_frame
			var resolved := false
			for node: Node in game.hud._modal_box.get_children():
				if node is Button and not node.is_queued_for_deletion():
					node.pressed.emit()
					resolved = true
					break
			if not resolved:
				return _ck(false, "real_office_event_resolves")
		sim.tick(0.5)
		tick += 1
		if tick % 120 == 0:
			await get_tree().process_frame
	return _ck(sim.day_over and tick > 0 and sim.pending_event.is_empty(), "clock_closed_real_workday")

# Reuse actual lift controls and path updates in the long property campaigns.
# The separate qa_departure probe also validates projected mouse/keyboard input.
func _depart_to_house(button: Button) -> bool:
	button.pressed.emit()
	if game._departure == null:
		return false
	var lift: OfficeLift = game.lift
	if lift.floor_id != OfficeLift.Stop.PRIMEIRO:
		if not lift.request_access():
			return false
		for frame in 750:
			if lift._near_call():
				break
			game._process(0.05)
		if lift.phase == OfficeLift.Phase.LIVRE and not lift.request_board():
			return false
		for frame in 250:
			if lift.phase == OfficeLift.Phase.PAINEL:
				break
			game._process(0.05)
		if not lift.request_destination(OfficeLift.Stop.PRIMEIRO):
			return false
		for frame in 250:
			if lift.phase == OfficeLift.Phase.LIVRE:
				break
			game._process(0.05)
	if lift.floor_id != OfficeLift.Stop.PRIMEIRO or lift.blocks_world():
		return false
	lift.navigate_to(OfficeLiftFloor.BUS_STOP)
	for frame in 850:
		game._process(0.05)
		if game._near_home_stop():
			break
	if not game._near_home_stop():
		return false
	game._departure._exit.pressed.emit()
	await get_tree().process_frame
	return game._home.world != null


func _report_button() -> Button:
	for child: Node in game.hud._modal_box.get_children():
		if child is Button and not child.is_queued_for_deletion() and child.text == "Sair do expediente":
			return child
	return null

func _route(world: Node, route: Array) -> bool:
	for row: Array in route:
		if not await _walk(world, Vector2(row[0], row[1])):
			print("HOME_OPS_PATH blocked goal=", row, " at=", world.player.position)
			return false
	return true

func _walk(world: Node, point: Vector2) -> bool:
	for _i in range(210):
		var delta := point - Vector2(world.player.position.x, world.player.position.z)
		if delta.length() < 0.087:
			world.set_drive(Vector2.ZERO)
			await get_tree().physics_frame
			return true
		world.set_drive(delta.normalized() * minf(1.0, delta.length() / 0.09))
		await get_tree().physics_frame
	world.set_drive(Vector2.ZERO)
	return false

func _frames(n: int) -> void:
	for _frame in n:
		await get_tree().physics_frame

func _path(selected_company: String, selected_profile: String) -> String:
	return "user://work_day_agency_boundary_v1_%s_%s.json" % [selected_company, selected_profile]

func _json(path: String) -> Dictionary:
	var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return result if result is Dictionary else {}

func _same_projects(a: Array, b: Array) -> bool:
	return JSON.stringify(a, "", true, true) == JSON.stringify(b, "", true, true)

func _ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		fails += 1
		printerr("HOME_OPS_FAIL ", phase, " ", label)
	return ok

func _done() -> void:
	print("HOME_OPS_777 %s %s %s %d %d" % [company, profile, phase, checks, fails])
	get_tree().quit(1 if fails else 0)
