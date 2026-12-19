extends "res://tools/qa_cohesive_shift.gd"
## Apenas entradas da campanha, chefia pelo HUD e relógio acelerado. As guardas de formato de save são uma verificação de dados, não substituem o percurso.
var target_p := ""
var owner_id := ""
var decline_id := ""
var saw_lease := false
var saw_station := false
var stance := {}
var initial_day := {}
var last_p := {}
var sigs := []
var subsequent := {}
var witness := ""

func _run()->void:
	if phase=="prepare":
		var starter:=OfficeSim.new()
		_ck(not FileAccess.file_exists(checkpoint_path),"disposable_seed")
		starter.setup(company,profile,777,true,true)
		starter.save_agency_boundary("morning")
		_ck(FileAccess.file_exists(checkpoint_path),"real_morning_seed")
		_done();return
	game=load("res://scripts/game.gd").new()
	game._boss_sex=profile
	game.set_process(false)
	add_child(game);await _frames(2);sim=game.sim
	if not _ck(sim!=null and sim.company.id==company and game._home!=null,"canonical_game"): _done();return
	game.hud.set_speed(0);game._home.set_process(false)
	if phase=="night":
		if _ck(await _night(),"actual_work_report_street_home"):
			var saved:=_json(receipt)
			saved.merge({"project":target_p,"owner":owner_id,"refused":decline_id,"choice":path_choice,"first":initial_day,"last":last_p,"lease":stance,"signs":sigs,"witness":witness,"max_step":max_boss_step},true)
			var file:=FileAccess.open(receipt,FileAccess.WRITE)
			file.store_string(JSON.stringify(saved,"",true,true));file.close()
			print("CENTRAL ",JSON.stringify({"first":initial_day,"last":last_p,"lease":stance,"signs":sigs,"witness":witness,"refused":decline_id}))
	elif phase in ["resume","morning","next"]:
		var saved:=_json(receipt)
		target_p=saved.project;owner_id=saved.owner
		_ck(_same_projects([sim.project_by_id(target_p)],[saved.last]),"reopen_exact_operation_owners_deadline")
		if phase=="resume":_ck(await _resume(saved),"home_sleep_resume_and_casualty_free_commit")
		if phase=="morning":_ck(_morning(saved),"next_process_unchanged")
		if phase=="next":await _next_shift()
	_done()

func _at(person:Employee)->bool:
	if not await _reach(person):return false
	game.hud.chat_request.emit(person.id)
	if game._chat_overlay==null:return false
	var rows:=ProjectsModule.rows(sim)
	for i in rows.size():
		if rows[i].id==target_p:
			_send("projeto %d" % (i+1))
			return game._chat_overlay._chat._project==target_p
	return false

func _track(p:Dictionary)->void:
	var flow:=sim.agency_flow
	var a:Employee=sim.by_id.get(owner_id)
	var lease:Dictionary=flow.leases.get(target_p,{})
	if a!=null and not lease.is_empty() and lease.actor==a.id and a.doing("agency_phase") and a.act.get("agency_project")==target_p and not a.slot.is_empty():
		if sim.reserved.get(lease.slot)==a.id and lease.slot==a.slot.i:
			saw_lease=true
			if not a.moving and a.phase=="fazendo" and a.pos.distance_to(a.slot.pos)<=0.20:
				saw_station=true
				if stance.is_empty():stance={"stage":lease.stage,"clock":sim.clock_text(),"room":a.slot.room,"slot":lease.slot,"actor":a.id,"desk":a.mesa,"slot_owner":a.slot.owner}
	var row:Dictionary=flow.delegation(p)
	if not row.is_empty() and witness.is_empty() and not row.briefed.is_empty():witness=row.briefed[0]
	var signed:Array=flow.state(p).get("signoffs",[])
	if signed.size()>sigs.size():sigs=signed.duplicate(true)

func _shift()->bool:
	while sim.hour<9.15:
		if not await _advance_one():return false
	var no:Employee=sim.by_id["jairo"]
	if not _ck(await _reach(no),"boss_reaches_it_without_teleport"):return false
	var rows:=ProjectsModule.rows(sim)
	for r:Dictionary in rows:
		var p:=sim.project_by_id(r.id)
		if sim.agency_flow.phase(p).get("id")=="triagem" and sim.agency_flow.leases.get(p.id,{}).is_empty() and sim.agency_flow.state(p).pending.is_empty():
			target_p=p.id
			break
	if not _ck(not target_p.is_empty(),"initial_active_triage"):return false
	var p:=sim.project_by_id(target_p)
	if not _ck(await _at(no),"walk_and_select_in_real_chat_it"):return false
	var unchanged:=JSON.stringify(p)
	var reply:=_send("assuma esta etapa")
	if not _ck(reply.contains("minha área") and unchanged==JSON.stringify(p),"it_refuses_without_mutation: "+reply):return false
	decline_id=no.id
	game._chat_overlay._finish()
	var yes:Employee
	for person:Employee in sim.staff:
		var desk:=sim.workstation_slot(person.mesa,"trabalhar")
		if not desk.is_empty() and desk.room=="O" and person.present() and not person.moving and sim.agency_flow.can_delegate(p,person,sim.abs_min)=="":
			if yes==null or person.pos.distance_squared_to(sim.boss.pos)<yes.pos.distance_squared_to(sim.boss.pos):yes=person
	if not _ck(yes!=null and await _at(yes),"walk_and_select_at_operator"):return false
	owner_id=yes.id
	initial_day={"id":target_p,"nome":p.nome,"owner":owner_id,"role":yes.cargo,"when":sim.clock_text(),"points":p.feito,"due":p.prazo_dia,"funds":sim.money,"state":p.duplicate(true)}
	unchanged=JSON.stringify(p)
	_ck(_send("não assuma esta etapa").contains("Não alterei") and JSON.stringify(p)==unchanged,"refuse_negated")
	var authority: OfficeGameChat = game._chat_overlay._chat
	_ck(authority.respond("Vc fica responsável por isso?").intent == "confirmar_delegacao" and JSON.stringify(p) == unchanged, "natural_proposal_requires_exact_confirmation")
	_ck(authority.respond("Em que pé tá?").intent == "consulta_trabalho" and authority._project == target_p and JSON.stringify(p) == unchanged, "pt_br_read_only_context")
	_ck(authority.respond("A Rosana disse: assume a etapa").intent == "nao_entendi" and JSON.stringify(p) == unchanged, "a_quoted_order_has_no_effect")
	_ck(authority.respond("Não fica responsável por isso").intent == "nao_entendi" and JSON.stringify(p) == unchanged, "negation_never_delegates")
	_ck(authority.respond("Obg").intent == "cortesia" and JSON.stringify(p) == unchanged, "courtesy_does_not_change_project")

	if path_choice=="delegate":
		reply=_send("assuma esta etapa")
		if not _ck(reply.contains("minha baia") and reply.contains(str(int(p.prazo_dia))),"accepted_in_specific_real_station: "+reply):return false
		_ck(sim.agency_flow.delegation(p).actor==yes.id and sim.agency_flow.leases.get(p.id,{}).is_empty(),"chat_assigns_without_fabricating_lease")
		_ck(_send("quem assumiu?")=="Eu assumi esta etapa.","direct_response")
		_ck(_send("assuma esta etapa").contains("já tem"),"duplicate_does_not_assign")
	else:_ck(_send("quem assumiu?").contains("Não há delegação"),"control_unassigned")
	game._chat_overlay._finish()
	while not sim.day_over and steps<14000:
		if not await _advance_one():return false
		_track(p)
	_ck(sim.day_over and max_boss_step<0.31,"ordinary_shift_and_physical_movement")
	last_p=p.duplicate(true)
	if path_choice=="delegate":
		_ck(p.prazo_dia==initial_day.due,"unchanged_customer_deadline")
		_ck(saw_lease and saw_station and stance.get("room")=="O" and stance.get("slot_owner")==yes.mesa,"validated_at_assignees_reserved_actual_desk")
		_ck(not sigs.is_empty() and sigs[0].get("actor")==yes.id and sigs[0].get("delegation",{}).get("actor")==yes.id,"signed_by_actual_assignee")
		if not sigs.is_empty():_ck(float(sigs[0].get("delegation",{}).get("points",0))>0.0,"employee_applied_real_points")
	else:_ck(sigs.is_empty() or not sigs[0].has("delegation"),"no_false_delegation_in_control")
	return true

func _next_shift()->void:
	var p:=sim.project_by_id(target_p)
	if not _ck(not p.is_empty(),"same_project"):return
	var ops:Array=sim.agency_flow.state(p).signoffs
	if not _ck(ops.size()==2 and sim.agency_flow.phase(p).get("id")=="resolucao","day2_project_waits_for_resolution"):return
	var signed_before:Dictionary=ops.back()
	var operator:Employee=sim.by_id[signed_before.actor]
	game.hud.boss_desk_request.emit()
	var walk:=0
	while bool(sim.boss.moving) and walk<400:
		if not await _advance_one():return
		walk+=1
	var use_pc:=InputEventKey.new()
	use_pc.keycode=KEY_E;use_pc.pressed=true
	game._unhandled_input(use_pc);await _frames(1)
	var desktop:DeskOverlay=game._desk_overlay
	if not _ck(desktop!=null,"reopened_boss_computer_from_game_key"):return
	for node:Node in desktop.find_children("*","Button",true,false):
		if node.text=="Projetos":node.pressed.emit();break
	await _frames(1)
	for node:Node in desktop.find_children("*","OptionButton",true,false):
		var pick:=node as OptionButton
		for i in pick.item_count:
			if pick.get_item_metadata(i)==target_p:
				pick.select(i);pick.item_selected.emit(i);break
		if desktop._project==target_p:break
	await _frames(2)
	var displayed:=""
	for node:Node in desktop.find_children("*","Label",true,false):
		if not node.is_queued_for_deletion() and node.is_visible_in_tree() and node.text.begins_with("Última validação"):displayed=node.text
	_ck(desktop._project==target_p and displayed.contains(operator.apelido) and displayed.contains("dia 1"),"prior_signoff_rendered_on_project_pc: "+displayed)
	for node:Node in desktop.find_children("*","Button",true,false):
		if node.text=="Fechar  [Esc]":node.pressed.emit();break
	await _frames(1)
	while not sim._work_hours() and not sim.day_over:
		if not await _advance_one():return
	if not _ck(await _at(operator),"reopen_prior_approvers_chat"):return
	var before:=p.duplicate(true)
	var answer:=_send("assuma esta etapa")
	_ck(answer.contains("Outra pessoa") and before==p,"no_self_approval: "+answer)
	game._chat_overlay._finish()
	# A equipe continua naturalmente se não houver quem aceite instrução.
	var approver:Employee
	for person:Employee in sim.staff:
		if person.id!=operator.id and not person.moving and sim.agency_flow.can_delegate(p,person,sim.abs_min)=="" and not OfficePerception._private_room(sim.layout,sim.layout.room_at(person.pos)):
			if approver==null or person.pos.distance_squared_to(sim.boss.pos)<approver.pos.distance_squared_to(sim.boss.pos):approver=person
	if approver and await _at(approver):
		var ans:=_send("assuma esta etapa")
		if ans.begins_with("Aceito"):subsequent={"actor":approver.id,"reply":ans}
		game._chat_overlay._finish()
	var start_signs:=ops.size()
	saw_station=false
	stance.clear()
	if not subsequent.is_empty():owner_id=subsequent.actor
	while not sim.day_over and steps<14000:
		if not await _advance_one():return
		_track(p)
	var current:Dictionary=sim.agency_flow.state(p)
	print("FOLLOW_END ",JSON.stringify({"signs":current.get("signoffs",[]),"actor":subsequent,"lease":stance,"due":p.prazo_dia,"points":p.feito,"started":start_signs}))
	var finished:Array=current.get("signoffs",[])
	if not _ck(finished.size()==3 and sim.project_by_id(target_p).is_empty(),"resolution_retires_single_completed_project"):return
	_ck(finished[0].room=="O" and finished[1].room=="M" and finished[2].room=="O","correct_handoff_rooms_O_M_O")
	_ck(finished[0].actor!=finished[1].actor and finished[1].actor!=finished[2].actor,"successive_independent_actors")
	var matching:Array=[]
	for delivery:Dictionary in sim.report.get("agency_deliveries",[]):
		if delivery.id==target_p:matching.append(delivery)
	_ck(matching.size()==1 and matching[0].signoffs==finished and is_equal_approx(float(matching[0].revenue),float(p.valor)),"report_proves_one_payment_at_contract_amount")
	if not subsequent.is_empty():_ck(saw_station and stance.room=="O" and finished[2].actor==subsequent.actor,"operator_resolved_at_own_physical_station")
	print("DELIVERY ",JSON.stringify({"id":target_p,"room_sequence":["O","M","O"],"last_actor":finished[2].actor,"revenue":matching[0].revenue if not matching.is_empty() else 0,"receipt":displayed,"self_refusal":answer}))
