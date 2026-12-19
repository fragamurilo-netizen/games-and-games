extends Node
var game: Node
var sim: OfficeSim
var cid := ""
var phase := ""
var checks := 0
var bad := 0
var dayfile := ""
var h := ""

func _ready() -> void:
	for bit in OS.get_cmdline_user_args():
		if bit.begins_with("--empresa="): cid = bit.trim_prefix("--empresa=")
		if bit.begins_with("--phase="): phase = bit.trim_prefix("--phase=")
	dayfile = "user://work_day_agency_boundary_v1_%s_m.json" % cid
	_run.call_deferred()

func ck(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		bad += 1
		printerr("FOUR_FAIL ", cid, " ",label)
	return ok

func _key(key: int) -> void:
	for down: bool in [true,false]:
		var v := InputEventKey.new()
		v.keycode = key
		v.physical_keycode = key
		v.pressed = down
		Input.parse_input_event(v)
		Input.flush_buffered_events()

func _button(id: String) -> bool:
	if not is_instance_valid(game._rh_overlay):
		return false
	var c: Node = game._rh_overlay.find_child(id,true,false)
	if not c is Button or c.disabled:
		return false
	c.pressed.emit()
	return true

func _wait_open() -> bool:
	game.hud.set_speed(4)
	sim._next_check = INF
	_key(KEY_H)
	for k in 950:
		game._process(0.03)
		if is_instance_valid(game._rh_overlay):
			return true
		if sim.layout.room_at(sim.boss.pos) == sim.hr.interview_room():
			_key(KEY_H)
			if is_instance_valid(game._rh_overlay):
				return true
	print("HR_QA_ROUTE target=", sim.hr.interview_room(), " pos=",sim.boss.pos, " open=",game.hud.modal_open(), " dayover=", sim.day_over," event=",sim.pending_event," path=",sim.boss.path)
	return false

func _run() -> void:
	game = load("res://scripts/game.gd").new()
	add_child(game)
	game.set_process(false)
	for k in 4: await get_tree().process_frame
	sim = game.sim
	if not ck(sim!=null and sim.hr!=null, "connected"):
		_done();return
	if phase == "view":
		await _view()
	elif phase == "hr":
		await _hr()
	elif phase == "reopen":
		_reopen()
	_done()

func _view() -> void:
	game.hud.set_speed(1)
	sim._next_check = INF
	sim.save_agency_boundary("morning")
	var hash_before := FileAccess.get_sha256(dayfile)
	var at: Vector3 = sim.boss.pos
	var path: PackedVector3Array = sim.boss.path.duplicate()
	_key(KEY_C)
	if not ck(game.rig.mode == CameraRig.Mode.CINEMA and not game.hud.visible, "C view-only"):
		return
	var t0: Vector3 = game.rig.cam.global_position
	var maximum := 0.0
	var when := sim.abs_min
	for k in 45:
		game._process(0.037)
		game.rig._process(0.037)
		maximum = maxf(maximum,t0.distance_to(game.rig.cam.global_position))
	game._on_click(Vector2(228,445))
	_key(KEY_E)
	_key(KEY_H)
	ck(sim.abs_min>when and maximum>0.05, "clock runs and camera rotates")
	ck(sim.boss.pos==at and sim.boss.path==path and game._rh_overlay==null and game._desk_overlay==null, "no click or action accidentally enters gameplay")
	ck(not game.rig.interaction_visible(at) and not CameraRig.cutaway_enabled, "walls intact in preview")
	_key(KEY_O)
	ck(game.rig.mode==CameraRig.Mode.OBSERVAR and not game.rig.interaction_visible(at), "O is also view-only")
	_key(KEY_ESCAPE)
	ck(game.rig.mode==CameraRig.Mode.GERENCIAL and game.hud.visible, "Escape returns known HUD")
	for profile in ["ultra","baixa","media","alta","ultra","baixa"]:
		_key(KEY_F8)
		ck(GraphicsQuality.current_id()==profile and is_equal_approx(get_viewport().scaling_3d_scale,float(GraphicsQuality.current().escala)), "F8 " + profile)
	var saved_video:=FileAccess.get_sha256(GraphicsQuality.SETTINGS)
	ck(FileAccess.get_sha256(dayfile)==hash_before and FileAccess.file_exists(GraphicsQuality.SETTINGS), "separate preferences never overwrite career")
	if DirAccess.make_dir_absolute(GraphicsQuality.SETTINGS + ".tmp") == OK:
		_key(KEY_F8)
		ck(GraphicsQuality.current_id()=="baixa" and FileAccess.get_sha256(GraphicsQuality.SETTINGS)==saved_video, "failed settings write leaves old value")
		DirAccess.remove_absolute(GraphicsQuality.SETTINGS + ".tmp")
	GraphicsQuality.load_preference()
	ck(GraphicsQuality.current_id()=="baixa", "preferences survive reload")
	game.hud.show_checkpoint_block("QA modal")
	_key(KEY_C)
	_key(KEY_O)
	_key(KEY_F8)
	ck(game.hud.modal_open() and not game.rig.is_show() and GraphicsQuality.current_id()=="baixa", "C/O/F8 have no effect inside a modal")
	game.hud.dismiss_report()
	# Activate the actual typed-chat layer without altering anyone's relationship or issuing dialogue.
	game._chat_overlay = OfficeChatOverlay.new()
	game.add_child(game._chat_overlay)
	game._chat_overlay.open_chat(game.desk_state.pc,sim.active_staff()[0])
	_key(KEY_C)
	_key(KEY_O)
	_key(KEY_F8)
	ck(is_instance_valid(game._chat_overlay) and not game.rig.is_show() and GraphicsQuality.current_id()=="baixa", "typing chat is never interrupted by C/O/F8")
	game._close_chat()
	await get_tree().process_frame
	# Caminhada real até recinto privado exclui C e O.
	ck(_wait_open(), "physically reach HR")
	_key(KEY_ESCAPE)
	_key(KEY_C)
	ck(not game.rig.is_show(), "no preview into private HR")
	# Um relatório recebido enquanto C/O está aberto devolve controle normal; rota testada separadamente.
	await get_tree().process_frame

func _hr() -> void:
	ck(GraphicsQuality.current_id()=="baixa", "settings restored in fresh process")
	if not ck(_wait_open(),"HR real UI from H office route"):
		return
	ck(sim.layout.room_at(sim.boss.pos)==sim.hr.interview_room(),"HR opens only in target room")
	var cash:=sim.money
	sim.money=0
	var none:=sim.hr.open_vacancy(str(sim.hr.cargos()[0].id))
	ck(none.has("why") and sim.hr.vacancies.is_empty() and sim.money==0,"unfunded vacancy has no side effects")
	sim.money=cash
	if sim.hr.free_desks().is_empty():
		_button("AbaFolha")
		var who: Employee = sim.active_staff().back()
		var price:=sim.hr.rescission_estimate(who)
		var before:=sim.money
		ck(_button("Vinculo_"+who.id) and _button("PrepararDesligamento"),"select actual roster link")
		ck(not who.gone() and sim.money==before,"preview does not fire")
		ck(_button("ConfirmarDesligamento"),"dismiss only after confirm")
		ck(who.gone() and is_equal_approx(before-sim.money,price),"single, displayed severance debit")
	var expected:=float(sim.hr.rules.anuncio_custo)
	cash=sim.money
	if not ck(_button("AbaVagas") and _button("PublicarVaga"),"approved hire post via UI"):
		return
	ck(is_equal_approx(cash-sim.money,expected),"actual ad debit")
	_button("PublicarVaga")
	ck(sim.hr.vacancies.size()==1 and is_equal_approx(cash-sim.money,expected),"duplicate post no second charges")
	_close_panel()
	# Deterministic split timeline keeping the actual HR clock/arrival/contract logic.
	for i in 3:
		if not sim.hr.waiting().is_empty(): break
		_new_day()
	var waiting:=sim.hr.waiting()
	if not ck(not waiting.is_empty(), "candidates arrive on schedule"):
		return
	if not ck(_wait_open(), "physically reach HR for interview"):
		return
	var taken := ""
	for row: Dictionary in waiting:
		if not _button("Pessoa_"+str(row.id)): continue
		if not _button("Entrevistar"): continue
		var sp: SpinBox = game._rh_overlay.find_child("SalarioProposta",true,false)
		if sp == null: continue
		sp.value = 49000.0
		_button("FazerProposta")
		if row.status=="contratado":
			taken=str(row.id)
			break
	if not ck(not taken.is_empty(), "interview and accepted offer through UI"):
		return
	var contract: Dictionary = sim.hr.candidates[taken]
	var c_before:=sim.money
	ck(int(contract.comeca_dia)>sim.day and not sim.by_id.has(contract.dados.id), "offer does not spawn/pay early")
	_close_panel()
	_new_day()
	if not ck(contract.status=="empregado" and sim.by_id.has(contract.funcionario) and game.workers.has(contract.funcionario), "join exactly after one real next day"):
		return
	ck(sim.hr.new_day().is_empty(), "repeat new-day is idempotent")
	ck(is_equal_approx(float(sim.by_id[contract.funcionario].salario),float(contract.salario)), "contract salary in payroll")
	var day_total: float = sim.hr.payroll().por_dia
	sim._end_day()
	ck(is_equal_approx(float(sim.report.salarios),float(day_total)), "single real payroll with hire")
	_new_day()
	var snap:=sim.hr.to_save()
	var check:=FileAccess.open("user://hr_qa_checkpoint.json",FileAccess.WRITE)
	check.store_string(JSON.stringify({"hire":contract.funcionario,"ledger":snap,"balance":sim.money,"day":sim.day,"people":sim.staff.size()},"",true,true))
	check.close()
	ck(FileAccess.file_exists(dayfile),"single career file")
	ck(not FileAccess.file_exists("user://work_day_save_"+cid+".json"),"no secondary career writer")
	await get_tree().process_frame

func _close_panel() -> void:
	_key(KEY_ESCAPE)

func _new_day() -> void:
	if not sim.day_over:
		sim._end_day()
	sim.next_day(true)
	game.hud.dismiss_report() # Test splits days: real commute is exercised separately.
	sim._next_check=INF

func _reopen() -> void:
	var proof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://hr_qa_checkpoint.json"))
	ck(sim.day==int(proof.day) and sim.money==float(proof.balance),"same day and balance")
	ck(sim.staff.size()==int(proof.people) and sim.by_id.has(proof.hire) and game.workers.has(proof.hire),"one restored appointment and 3D actor")
	ck(sim.hr.rng.state==int(proof.ledger.rng_state),"RNG restored without reroll")
	var a: Dictionary = JSON.parse_string(JSON.stringify(sim.hr.to_save(),"",true,true))
	ck(a==proof.ledger and sim.hr.new_day().is_empty(),"same process status no duplicate hiring")
	ck(sim.hr.payroll().linhas.any(func(r:Dictionary)->bool:return r.id==proof.hire),"hire retains salary row")

func _done() -> void:
	print("FOUR_QA ",cid," ",phase," ",checks," ",bad)
	get_tree().quit(1 if bad>0 else 0)
