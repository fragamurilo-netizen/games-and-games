extends "res://tools/qa_departure.gd"
## All four features use one actual campaign across four separate processes.

func _close_and_walk() -> bool:
	# Establish a real HR transaction before traveling; the HR-specific UI tests cover interviews and salary negotiation.
	game.hud.set_speed(1)
	_key(KEY_C)
	_ck(game.rig.is_show(), "C works in office before commute")
	_key(KEY_O)
	_ck(game.rig.mode == CameraRig.Mode.OBSERVAR, "O works in office before commute")
	_key(KEY_ESCAPE)
	_key(KEY_F8)
	_ck(GraphicsQuality.current_id() == "ultra","first profile selected")
	if sim.hr.free_desks().is_empty():
		var who: Employee = sim.active_staff().back()
		_ck(sim.hr.dismiss(who.id).has("custo"), "released desk paid severance")
	var vacancy := sim.hr.open_vacancy(str(sim.hr.cargos()[0].id))
	if not _ck(vacancy.has("id"), "candidates recorded before commute"):
		return false
	if not await super._close_and_walk():
		return false
	var marked := _json(checkpoint_path)
	_ck(int(marked.v) == 5 and marked.hr.vagas.size() == 1 and not marked.has("home"), "street with same HR ledger and no allowance paid")
	_key(KEY_C)
	_ck(not game.rig.is_show(), "street does not allow office cinema")
	return true

func _stop_to_home() -> bool:
	var before := _json(checkpoint_path)
	_ck(GraphicsQuality.current_id() == "ultra", "graphics persisted in street after reopen")
	if not await super._stop_to_home():
		return false
	var flow: Node = game._home
	var world: Node = flow.world
	for t in 1000:
		if world._resident_route.is_empty(): break
		await get_tree().physics_frame
	var route: Array = [[-0.55,1.37]]
	match str(flow.state.family_station()):
		"outdoors": route.append_array([[0.12,0.43],[0.19,-1.41],[0.18,-2.18],[0.21,-3.3],[0.23,-4.12]])
		"dinner": route.append_array([[0.12,0.39],[0.19,-1.37],[0.18,-1.98]])
		_: route.append_array([[-1.2,1.63]])
	if not _ck(await _route(world, route) and world.can_use("family"), "reach Lia from TV without teleport"):
		return false
	_key(KEY_F)
	var current := _json(checkpoint_path)
	_ck(current.has("home") and current.home.has("household_activity") and current.hr == before.hr and current.home.cash_cents == 1830000, "shared activity on same ledger and no second home payment")
	var mark := FileAccess.get_sha256(checkpoint_path)
	_key(KEY_F)
	_ck(FileAccess.get_sha256(checkpoint_path) == mark and not FileAccess.file_exists("user://work_day_home_%s_v1.json" % company),"no repeat write or alternate home slot")
	var saved := _json(receipt)
	saved.hour = current.home.minute
	saved.needs = current.home.needs
	saved.activity = current.home.get("household_activity", "")
	saved.vacancy = current.hr.vagas[0].id
	saved["hr_rng"] = current.hr.rng_state
	var out := FileAccess.open(receipt, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string(JSON.stringify(saved, "", true, true))
	out.close()
	return true

func _resume(saved: Dictionary) -> bool:
	var file := _json(checkpoint_path)
	_ck(file.home.household_activity == saved.activity and file.hr.rng_state == saved.hr_rng, "same family activity and HR RNG on next process")
	_ck(game._home.state.share_household_time().get("no_change", false), "cannot repeat family reward across restart")
	if not await super._resume(saved):
		return false
	file = _json(checkpoint_path)
	_ck(file.hr.vagas[0].id == saved.vacancy and int(file.hr.ultimo_dia) == int(saved.day)+1 and file.home.household_activity == saved.activity, "failed morning write and retry create one next day with HR and family")
	return true

func _morning(saved: Dictionary) -> bool:
	if not super._morning(saved):
		return false
	var file := _json(checkpoint_path)
	_ck(file.hr.vagas[0].id == saved.vacancy and file.home.household_activity == saved.activity and sim.hr.new_day().is_empty(), "real new process restores RH and household without rerun")
	return true
