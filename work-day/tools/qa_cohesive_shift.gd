extends "res://tools/qa_home_operacoes_777.gd"
## A/B from byte-identical synthetic save. No actor relocation, project progress fixture,
## lease fixture or forced social event. Only clock acceleration and existing UI signals.
var path_choice := "keep"
var report_id := ""
var report_body := ""
var report_project := ""
var choice_actor := ""
var decision := {}
var diagnostic := {}
var max_boss_step := 0.0
var steps := 0
var selected_employee: Employee
var scenario_ran := false
var shot := ""

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--choice="): path_choice = arg.trim_prefix("--choice=")
		if arg.begins_with("--shot="): shot = arg.trim_prefix("--shot=")
	super._ready()

func _run() -> void:
	if phase == "prepare":
		_ck(not FileAccess.file_exists(checkpoint_path),"new_synthetic_seed_only")
		var seed_sim := OfficeSim.new()
		seed_sim.setup("agencia", "m", 601, true, true)
		seed_sim.save_agency_boundary("morning")
		_ck(FileAccess.file_exists(checkpoint_path),"shared_morning_seed_written")
		_done()
		return
	game = (load("res://scripts/game.gd") as Script).new()
	game._boss_sex = profile
	game.set_process(false) # deterministic harness owns clock; production Game and child UI still instantiated
	add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	sim = game.sim
	_ck(sim!=null and game._home!=null and game._home_error.is_empty(),"canonical_game_integration")
	game.hud.set_speed(0)
	game._home.set_process(false)
	if phase=="night":
		if not _ck(await _night(),"cohesive_night_completed"):
			_done();return
		var old := _json(receipt)
		old.merge({"report":sim.report.duplicate(true),"report_id":report_id,"report_body":report_body,
			"report_project":report_project,"choice":path_choice,"decision":decision,
			"boss_max_step":max_boss_step,"tick_steps":steps,"social_completed":sim.social.completed,
			"source_save_sha":diagnostic.get("initial_sha","")},true)
		var f:=FileAccess.open(receipt,FileAccess.WRITE);f.store_string(JSON.stringify(old,"",true,true));f.close()
		print("COHESIVE_OUTCOME ",JSON.stringify(old))
	elif phase=="resume":
		var old:=_json(receipt)
		_ck(_same_projects([sim.report],[old.report]),"closed_report_not_recomputed")
		var pc:ComputerSystem=game.desk_state.pc
		var matches:=0
		for m:Dictionary in pc.store.data.messages:
			if m.id==old.report_id:
				matches+=1
				_ck(m.body==old.report_body and m.project==old.report_project,"dated_project_report_survived_same_company")
		_ck(matches==1,"one_report_after_process_reload")
		_ck(await _resume(old),"cohesive_morning_after_home")
	elif phase=="morning":
		var old:=_json(receipt)
		_ck(_morning(old),"cohesive_new_process_morning")
		var matches:=0
		for m:Dictionary in game.desk_state.pc.store.data.messages:
			if m.id==old.report_id and m.body==old.report_body:matches+=1
		_ck(matches==1,"dated_report_once_after_shift_rollover")
	_done()

func _advance_one() -> bool:
	if not sim.pending_event.is_empty():
		await get_tree().process_frame
		var answered:=false
		for node:Node in game.hud._modal_box.get_children():
			if node is Button and not node.is_queued_for_deletion():
				node.pressed.emit();answered=true;break
		if not answered:return _ck(false,"existing_event_ui_answer")
	var before:Vector3=sim.boss.pos
	sim.tick(0.1)
	game.desk_state.tick()
	max_boss_step=maxf(max_boss_step,before.distance_to(sim.boss.pos))
	steps+=1
	if steps%30==0:await get_tree().process_frame
	return true

func _reach(person:Employee) -> bool:
	var attempts:=0
	while attempts<900 and not sim.day_over:
		if game.desk_state.pc.talkable(person.id) and not person.moving:
			return true
		if attempts%30==0:
			sim.boss_walk_to(sim._spot_near(person))
		if not await _advance_one():return false
		attempts+=1
	return false

func _send(line:String)->String:
	game._chat_overlay._input_line.text_submitted.emit(line)
	return game._chat_overlay._list.get_child(-1).get_child(-1).text

func _shift() -> bool:
	diagnostic.initial_sha=FileAccess.get_sha256(checkpoint_path)
	_ck(sim.day==1 and sim.projects.size()==2,"two_existing_projects_shared_day_one")
	while sim.hour<9.15:
		if not await _advance_one():return false
	# Select an actually present colleague in a public room. Never change needs/position/role.
	for e:Employee in sim.staff:
		if e.present() and e.v("estresse")<.58 and e.v("simpatia")>=.25 and not OfficePerception._private_room(sim.layout,sim.layout.room_at(e.pos)):
			selected_employee=e;break
	if not _ck(selected_employee!=null,"actual_colleague_not_fixture"):return false
	if not _ck(await _reach(selected_employee),"walk_from_boss_desk_to_colleague"):return false
	game.hud.chat_request.emit(selected_employee.id)
	if not _ck(game._chat_overlay!=null,"real_chat_overlay"):return false
	var pc:ComputerSystem=game.desk_state.pc
	var before:=JSON.stringify(pc.store.data)
	var projects_before:=JSON.stringify(sim.projects)
	var task_before:Dictionary=sim.boss.task.duplicate(true)
	var response:=_send("Como está o material do cliente?")
	_ck(response.begins_with("Qual projeto?"),"ambiguous_client_asks_for_project")
	_ck(JSON.stringify(pc.store.data)==before and JSON.stringify(sim.projects)==projects_before and sim.boss.task==task_before,"ambiguous_chat_changes_no_game_operation")
	_send("projeto 1")
	var selection:String=game._chat_overlay._chat._project
	for line:String in ["projeto 2 ou 1", "não projeto 2", "se puder projeto 2", "projeto 1 e projeto 2", "me manda um resumo amanhã", "não me manda um resumo"]:
		_send(line)
		_ck(game._chat_overlay._chat._project==selection and JSON.stringify(pc.store.data)==before,"context_guard: "+line)
	var expected:=pc.project_brief(selection)
	response=_send("me manda um resumo")
	_ck(response.contains(expected) and response.contains("devolutiva"),"clarification_report_exact_live_owner_deadline_progress")
	if not response.contains("devolutiva"):print("REPORT_UNAVAILABLE ",response," employee=",selected_employee.id," stress=",selected_employee.v("estresse"))
	if pc.store.data.messages.size()>=2:
		var message:Dictionary=pc.store.data.messages[-1]
		report_id=message.id;report_body=message.body;report_project=message.project
	_ck(report_id!="" and report_project==selection,"dated_snapshot_persisted")
	before=JSON.stringify(pc.store.data)
	_send("não encaminhe ainda")
	_ck(JSON.stringify(pc.store.data)==before,"unknown_negative_cannot_forward")
	game._chat_overlay._finish()
	while sim.hour<14.1:
		if not await _advance_one():return false
	# Existing leadership decision rather than inventing a delegation. Pick same living state in A/B.
	var best:Employee
	for e:Employee in sim.staff:
		if e.present() and sim.can_act(e,"folga")=="" and not e.doing("visitar_rh"):
			if best==null or e.v("estresse")>best.v("estresse"):best=e
	if not _ck(best!=null,"present_employee_for_existing_rest_decision"):return false
	choice_actor=best.id
	if not _ck(await _reach(best),"walk_to_employee_for_leadership_choice"):return false
	decision={"actor":best.id,"name":best.apelido,"at":sim.clock_text(),"stress_before":best.estado.estresse,
		"work_before":best.trabalho_min_hoje,"points_before":best.produzido_hoje,"choice":path_choice,
		"projects_before":sim.projects.duplicate(true)}
	if path_choice=="rest":
		game._select(best.id)
		var action:=_find_button(game.hud._panel_box,"Mandar descansar mais cedo")
		if not _ck(action!=null and not action.disabled,"existing_folga_button_enabled"):return false
		action.pressed.emit()
		_ck(sim.boss.task.get("acao","")=="folga","real_button_requested_decision")
	else:
		_ck(sim.boss.task.is_empty(),"control_no_instruction")
	while not sim.day_over and steps<13000:
		if not await _advance_one():return false
	_ck(sim.day_over and steps>0,"full_day_closed_by_game_clock")
	decision["stress_end"]=best.estado.estresse
	decision["left_early"]=best.sai_cedo
	decision["work_end"]=best.trabalho_min_hoje
	decision["points_end"]=best.produzido_hoje
	_ck(max_boss_step<.31,"no_boss_test_teleport")
	_ck(sim.report.has("staff_performance") and sim.report.staff_performance.size()==sim.staff.size(),"per_employee_result_persisted_with_report")
	var disclosure:=_find_button(game.hud._modal_box,"Ver desempenho por pessoa")
	_ck(disclosure!=null,"staff_result_exposed_in_actual_report")
	if disclosure!=null:
		disclosure.button_pressed=true
		_ck(disclosure.text=="Ocultar desempenho por pessoa","report_disclosure_opens")
	if not shot.is_empty():
		game._process(0.0)
		for i in 5:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	return true

func _find_button(node:Node,label:String)->Button:
	if node is Button and node.text==label:return node
	for c:Node in node.get_children():
		var found:=_find_button(c,label)
		if found!=null:return found
	return null
