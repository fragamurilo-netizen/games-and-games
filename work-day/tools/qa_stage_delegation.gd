extends "res://tools/qa_cohesive_shift.gd"
## Regressão da Agência via Game real: física do chefe, chat, rotina não forçada,
## fechamento do dia, primeira casa e dois processos novos.
var project_id := "agencia_601_2"
var assigned_id := ""
var informed_id := ""
var saved_operation := {}
var refused_id := ""

func _run() -> void:
	if phase=="prepare":
		await super._run()
		return
	game=(load("res://scripts/game.gd") as Script).new()
	game._boss_sex=profile
	game.set_process(false)
	add_child(game)
	await _frames(2)
	sim=game.sim
	if not _ck(sim!=null and game._home!=null and game._home_error.is_empty(),"real_game"):
		_done();return
	game.hud.set_speed(0)
	game._home.set_process(false)
	if phase=="guards":
		_guards()
		_done()
		return
	if phase=="night":
		if _ck(await _night(),"full_shift_and_home"):
			var data:=_json(receipt)
			data.merge({"diagnostic":diagnostic,"choice":path_choice,"operation":saved_operation,"responsible":assigned_id,"informed":informed_id},true)
			var out:=FileAccess.open(receipt,FileAccess.WRITE)
			out.store_string(JSON.stringify(data,"",true,true));out.close()
			print("DELEGATION ",JSON.stringify(data))
	elif phase in ["resume","morning"]:
		var data:=_json(receipt)
		_ck(_same_projects([_assignment(sim.project_by_id(project_id))],[data.operation]),"same_assignment_and_knowledge_after_reload")
		_ck(await _resume(data) if phase=="resume" else _morning(data),"home_and_office_process_boundary")
		if phase=="morning" and data.choice=="delegate":
			while sim.hour<9.25:
				if not await _advance_one():_done();return
			var witness:Employee=sim.by_id[data.informed]
			if _ck(await _open(witness),"walk_to_original_witness_next_morning"):
				_ck(_send("quem assumiu?")==sim.by_id[data.responsible].apelido+" me contou que assumiu esta etapa.","witness_remembers_across_processes")
	_done()

func _assignment(project:Dictionary)->Dictionary:
	var flow:Dictionary=sim.agency_flow.state(project)
	var live:Dictionary=flow.get("delegation",{})
	if not live.is_empty():return live
	for row:Dictionary in flow.get("signoffs",[]):
		if row.has("delegation"):return row["delegation"]
	return {}

func _open(person:Employee)->bool:
	if not await _reach(person):return false
	game.hud.chat_request.emit(person.id)
	if game._chat_overlay==null:return false
	_send("projeto 2")
	return game._chat_overlay._chat._project==project_id

func _shift()->bool:
	diagnostic.initial_sha=FileAccess.get_sha256(checkpoint_path)
	while sim.hour<10.0:
		if not await _advance_one():return false
	var p:=sim.project_by_id(project_id)
	if not _ck(not p.is_empty() and sim.agency_flow.phase(p).get("id")=="entrada","natural_second_project_briefing"):
		return false
	var unsuitable:Employee
	var suitable:Employee
	for person:Employee in sim.staff:
		if not person.present() or person.moving or OfficePerception._private_room(sim.layout,sim.layout.room_at(person.pos)):continue
		var verdict:=sim.agency_flow.can_delegate(p,person,sim.abs_min)
		if unsuitable==null and verdict.contains("minha área"):unsuitable=person
		if suitable==null and verdict=="":suitable=person
	if not _ck(unsuitable!=null and suitable!=null,"present_different_roles"):return false
	if not _ck(await _open(unsuitable),"walk_to_unqualified_colleague"):return false
	var unchanged:=JSON.stringify(p)
	refused_id=unsuitable.id
	_ck(_send("assuma este projeto").contains("minha área") and JSON.stringify(p)==unchanged,"refusal_does_not_produce_reserve_or_reassign")
	game._chat_overlay._finish()
	if not _ck(await _open(suitable),"walk_to_qualified_colleague"):return false
	assigned_id=suitable.id
	unchanged=JSON.stringify(p)
	for line:String in ["não assuma este projeto","assuma este projeto amanhã","assuma este projeto ou traga café","se der assuma este projeto"]:
		_ck(_send(line).contains("Não alterei") and JSON.stringify(p)==unchanged,"ambiguous_declines "+line)
	diagnostic.before={"minute":sim.abs_min,"project":p.duplicate(true),"leader":suitable.id,"refused":refused_id}
	if path_choice=="delegate":
		var answer:=_send("assuma este projeto")
		if not _ck(answer.begins_with("Aceito"),"real_chat_accepts_stage: "+answer):return false
		var row:=sim.agency_flow.delegation(p)
		_ck(row.get("actor")==suitable.id and row["briefed"].is_empty(),"unique_owner_starts_private")
		_ck(_send("quem assumiu?")=="Eu assumi esta etapa.","owner_knows_after_direct_contact")
		var snapshot:=JSON.stringify(row)
		_ck(_send("assuma este projeto").contains("já tem") and snapshot==JSON.stringify(sim.agency_flow.delegation(p)),"duplicate_order_does_not_create_another_assignment")
	else:
		_ck(_send("quem assumiu?").contains("Não há delegação"),"control_no_assignment")
	game._chat_overlay._finish()
	if not _ck(await _open(unsuitable),"same_walk_to_not_yet_briefed_employee"):return false
	if path_choice=="delegate":
		var spontaneous:=_assignment(p)
		_ck(refused_id not in spontaneous["briefed"] and _send("quem assumiu?").contains("Não recebi"),"not_informed_cannot_claim_knowledge")
	else:
		_ck(_send("quem assumiu?").contains("Não há delegação"),"control_colleague_has_no_assignment")
	game._chat_overlay._finish()
	while not sim.day_over and steps<13000:
		if not await _advance_one():return false
		var operation:=_assignment(p)
		if path_choice=="delegate" and informed_id=="" and not operation.get("briefed",[]).is_empty():
			informed_id=operation["briefed"][0]
			diagnostic.first_handoff=sim.clock_text()
			_ck(sim.log.any(func(item:Dictionary)->bool: return item.quem==informed_id and str(item.texto).contains("ficou a par da delegação")),"witness_heard_in_real_npc_conversation")
	_ck(sim.day_over and max_boss_step<0.31,"real_clock_closes_without_player_teleport")
	saved_operation=_assignment(p).duplicate(true)
	diagnostic.after={"project":p.duplicate(true),"owner_points":suitable.produzido_hoje,"npc_chats":sim.social.completed,"boss_max_step":max_boss_step}
	if path_choice=="delegate":
		_ck(not saved_operation.is_empty() and float(saved_operation.get("points",0.0))>0.01,"responsible_produced_actual_project_points")
		_ck(informed_id!="" and informed_id in saved_operation.get("briefed",[]),"observed_handoff_persists_at_day_end")
		_ck(int(p["prazo_dia"])==int(diagnostic.before.project["prazo_dia"]),"real_customer_deadline_preserved")
		_ck(float(p["feito"])>=float(saved_operation.get("points",0.0)),"credited_progress_not_larger_than_project_progress")
		var raw:=_json(checkpoint_path)
		var duplicate:=raw.duplicate(true)
		for saved:Dictionary in duplicate.projects:
			if saved.id==project_id:
				var row:=_assignment(saved)
				row["briefed"].append(row["actor"])
		_ck(not sim.agency_checkpoint._valid(duplicate),"invalid_self_handoff_not_accepted_on_disk")
	else:
		_ck(saved_operation.is_empty(),"control_no_delegation_at_close")
	return true

func _guards()->void:
	# Esta seção é declaradamente fixture: força estado e pontos para testar
	# os limites isolados sem alegar que a assinatura ocorreu no expediente real.
	var p:=sim.project_by_id(project_id)
	var owner:Employee=sim.by_id["bruna"]
	var other:Employee=sim.by_id["renata"]
	var flow:=sim.agency_flow
	for employee:Employee in [owner,other]:
		employee.status="presente"
		employee.moving=false
		employee.talking=false
		employee.estado.merge({"energia":85.0,"motivacao":90.0,"fome":12.0,"bexiga":9.0,"estresse":13.0},true)
	sim.hour=10.0
	var original:=p.duplicate(true)
	owner.estado["estresse"]=90.0
	_ck(flow.can_delegate(p,owner,0.0).contains("Não consigo") and p==original,"overloaded_qualified_employee_can_refuse")
	owner.estado["estresse"]=13.0
	var pc:ComputerSystem=game.desk_state.pc
	sim.boss["offsite"]=true
	_ck(not pc.chat_delegate(owner.id,project_id).ok and p==original,"cannot_delegate_remotely")
	sim.boss["offsite"]=false
	_ck(sim.offer_stage_delegation(owner,project_id)=="","fixture_qualified_acceptance")
	flow.progress(p,flow.cap(p))
	_ck(flow.ready(p) and not flow.finished(p),"delegation_does_not_sign_or_deliver")
	_ck(not flow.offer(p,other,sim.staff,sim.abs_min),"other_actor_cannot_take_reserved_responsibility")
	_ck(flow.offer(p,owner,sim.staff,sim.abs_min),"delegated_owner_is_eligible_for_route")
	var invalid:=p.duplicate(true)
	invalid["agency_flow"]["delegation"]["stage"]="entrega"
	_ck(flow.state(invalid).is_empty(),"wrong_stage_payload_rejected")
	_ck(sim._open_handoff(owner,other).is_empty(),"no_private_or_offsite_handoff")
	sim.day+=2
	sim._clear_stale_delegations()
	_ck(flow.delegation(p).is_empty() and flow.ready(p),"expired_assignment_does_not_block_team")
