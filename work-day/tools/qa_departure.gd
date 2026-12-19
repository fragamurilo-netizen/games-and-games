extends "res://tools/qa_home_operacoes_777.gd"
## Work Day actual Game, report, ordinary keyboard and mouse. Camera framing is
## deterministic, never forces movement. Separate processes exercise persisted marcos.
var max_walk_step := 0.0
var max_cross_step := 0.0
var crossed_front := false
var street_steps := 0
var screenshot := ""

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			screenshot = arg.trim_prefix("--shot=")
	super._ready()

func _run() -> void:
	game = load("res://scripts/game.gd").new()
	game.set_process(false)
	add_child(game)
	await _frames(4)
	sim = game.sim
	print("VIEW ",get_window().size," / ",get_viewport().get_visible_rect()," map=",get_viewport().get_final_transform())
	game.rig.clicked.connect(func(q: Vector2) -> void: pass)
	if not _ck(sim != null and game._home != null and game._home_error.is_empty(), "canonical_game_and_home"):
		_done(); return
	game._home.set_process(false)
	if phase == "close":
		_ck(await _close_and_walk(), "close_and_walk")
	elif phase == "stop":
		_ck(await _stop_to_home(), "street_restore_and_board")
	elif phase == "sleep":
		_ck(await _resume(_json(receipt)), "sleep_and_morning")
	elif phase == "morning":
		_ck(_morning(_json(receipt)), "morning_reopens")
	_done()

func _key(key: int) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func _tap(view_position: Vector2) -> void:
	var at := get_viewport().get_final_transform() * view_position
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)
	for down: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.position = at
		mb.global_position = at
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		Input.parse_input_event(mb)
		Input.flush_buffered_events()

func _tick() -> void:
	var a: Vector3 = game.lift.active_navigation().boss.pos
	var prev_floor: int = game.lift.floor_id
	var mode: int = game.lift.phase
	game._process(0.04)
	var b: Vector3 = game.lift.active_navigation().boss.pos
	if prev_floor != game.lift.floor_id or mode != OfficeLift.Phase.LIVRE:
		return
	max_walk_step = maxf(max_walk_step, a.distance_to(b))
	if prev_floor == OfficeLift.Stop.PRIMEIRO:
		street_steps += 1
		if a.z < 12.0 and b.z >= 12.0:
			crossed_front = true
			max_cross_step = maxf(max_cross_step, a.distance_to(b))
			_ck(b.x > 11.11 and b.x < 12.81, "physical_front_door_not_glass")

func _wait_phase(value: int) -> bool:
	for i in 500:
		_tick()
		if game.lift.phase == value:
			await _frames(2)
			return true
	return false

func _wait_near(p: Vector3, limit := 0.25) -> bool:
	for i in 1450:
		_tick()
		var d: float = game.boss_w.global_position.distance_to(p)
		if d <= limit:
			return true
		if i%60==0:
			await get_tree().process_frame
	return false

func _click_walk(at: Vector3) -> bool:
	game.rig.look_at_point(at + Vector3(1.6, 0.0, 1.2), 13.9)
	game.rig.snap()
	await _frames(2)
	_tap(game.rig.cam.unproject_position(at))
	var ok := await _wait_near(at)
	if not ok:
		print("WAYPOINT_FAIL ",at," from ",game.boss_w.global_position," at ",game.rig.cam.unproject_position(at)," nav ",game.lift.active_navigation().boss.path)
	return ok

func _ride(stop: int) -> bool:
	if not game.lift._near_call():
		_key(KEY_L)
		if not await _wait_near(game.lift.hall_point(), 0.80):
			return false
	_key(KEY_L)
	if not await _wait_phase(OfficeLift.Phase.PAINEL):
		return false
	game.lift._destinations[stop].pressed.emit()
	return await _wait_phase(OfficeLift.Phase.LIVRE) and game.lift.floor_id == stop

func _close_and_walk() -> bool:
	if not await _shift():
		return false
	var closed := _json(checkpoint_path)
	var balance: float = sim.money
	var projects_before := sim.projects.duplicate(true)
	var clock: float = sim.abs_min
	var avatar: Worker = game.boss_w
	_key(KEY_L)
	_ck(not sim.boss.moving or not game.lift.closed_departure, "closed_lift_locked_before_ack")
	var button := _report_button()
	if not _ck(button != null, "finish_report_button"):
		return false
	button.pressed.emit()
	_ck(not game.hud.visible and game._departure != null and game.lift.closed_departure and _json(checkpoint_path).commute == "office", "ack_persists_office_but_no_home")
	_key(KEY_E)
	_ck(game._home.world == null and not _json(checkpoint_path).has("home"), "cannot_board_transit_from_office")
	if not _ck(await _ride(OfficeLift.Stop.PRIMEIRO), "lobby_reached_on_actual_lift"):
		return false
	var origin: Vector3 = game.boss_w.global_position
	if not _ck(await _click_walk(OfficeLiftFloor.STREET_MARK), "projected_mouse_click_walks_from_lobby_to_street"):
		return false
	if not _ck(crossed_front and max_cross_step < 0.10 and origin.distance_to(game.boss_w.global_position) > 7.0, "same_avatar_crossed_front_without_jump"):
		return false
	_ck(_json(checkpoint_path).commute == "street" and not _json(checkpoint_path).has("home"), "street_is_a_durable_checkpoint_before_payment")
	_ck(await _click_walk(Vector3(11.85, 0.0, 24.65)), "crosswalk_reaches_opposite_side")
	_ck(await _click_walk(OfficeLiftFloor.STREET_MARK), "crosswalk_back_to_building_side")
	_ck(await _click_walk(Vector3(11.7, 0.0, 10.4)), "street_to_portaria_works_both_directions")
	_ck(_json(checkpoint_path).commute == "lobby", "return_marks_lobby")
	if not _ck(await _ride(OfficeLift.Stop.ESCRITORIO), "lobby_to_original_office_in_same_shift"):
		return false
	_ck(_json(checkpoint_path).commute == "office" and not sim.boss.offsite, "return_keeps_day_closed_at_office")
	if not _ck(await _ride(OfficeLift.Stop.PRIMEIRO), "second_lift_ride_uses_same_lobby"):
		return false
	if not _ck(await _click_walk(OfficeLiftFloor.STREET_MARK), "return_to_street"):
		return false
	_key(KEY_SPACE)
	_key(KEY_4)
	_ck(game.boss_w == avatar and sim.money == balance and sim.abs_min == clock and sim.day == int(closed.day)
		and game.speed == 0.0 and _same_projects(projects_before, sim.projects), "controls_do_not_advance_closed_clock_payroll_or_projects")
	var b := _json(checkpoint_path)
	var marker := b.duplicate(true)
	marker.commute = "nowhere"
	_ck(not sim.agency_checkpoint._valid(marker), "invalid_resume_marker_rejected")
	if not screenshot.is_empty() and DisplayServer.get_name() != "headless":
		game.rig.look_at_point(Vector3(8, 0, 16), 21.0)
		game.rig.snap()
		await _frames(25)
		if get_viewport().get_texture().get_image().save_png(screenshot) != OK:
			_ck(false, "capture")
	print("ROUTE_STATS ",company," street_steps=",street_steps," max_walk=",max_walk_step," threshold=",max_cross_step)
	return true

func _stop_to_home() -> bool:
	var before := _json(checkpoint_path)
	if not _ck(before.commute=="street" and game._departure != null and game.lift.floor_id == OfficeLift.Stop.PRIMEIRO
		and game.boss_w.global_position.distance_to(OfficeLiftFloor.STREET_MARK)<0.10, "new_process_restores_at_safe_street_point"):
		return false
	_ck(game._home.world == null and not before.has("home"), "reload_do_not_double_or_make_payment")
	if not _ck(await _click_walk(OfficeLiftFloor.BUS_STOP), "walk_from_street_to_covered_stop"):
		return false
	# A failed home commit must leave the player at the same stop, no allowance granted.
	var tmp := checkpoint_path+".tmp"
	var initial_hash := FileAccess.get_sha256(checkpoint_path)
	if DirAccess.make_dir_absolute(tmp) != OK:
		return false
	_key(KEY_E)
	_ck(FileAccess.get_sha256(checkpoint_path)==initial_hash and game._departure != null and game._home.world==null, "failure_retains_street_and_refuses_allowance")
	DirAccess.remove_absolute(tmp)
	_key(KEY_E)
	var flow: Node = game._home
	if not _ck(flow.world != null and game._departure == null and not _json(checkpoint_path).has("commute"), "real_home_loaded_once_and_travel_cleared"):
		return false
	var world: Node = flow.world
	_ck(world.player.position.distance_to(Vector3(-0.5, 0.0, 5.65))<0.1 and int(flow.state.snapshot.cash_cents)==1830000, "house_walkway_spawn_and_single_daily_allowance")
	var h := FileAccess.get_sha256(checkpoint_path)
	game.hud.next_day_request.emit()
	_ck(h==FileAccess.get_sha256(checkpoint_path), "duplicate_close_action_no_write")
	_ck(await _route(world, [[-0.52,4.04],[-0.52,1.28],[-2.77,1.37]]), "house_front_door_and_tv_still_walkable")
	_key(KEY_E)
	_ck(flow.state.snapshot.last_action=="tv", "tv_needs_effect_via_keyboard")
	var data := {"company":company, "campaign":before.campaign, "cash":sim.money, "day":sim.day,
		"projects":_json(checkpoint_path).projects, "needs":flow.state.snapshot.needs,
		"hour":flow.state.snapshot.minute,"personal": flow.state.snapshot.cash_cents}
	var out := FileAccess.open(receipt, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string(JSON.stringify(data, "", true, true))
	out.close()
	return true
