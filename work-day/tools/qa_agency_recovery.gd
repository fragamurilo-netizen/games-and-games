extends Node
var phase := "natural"
var company_id := "agencia"
var other_company := "agencia"
var test_seed := 0
var path_file := ""
var receipt := ""
var checks := 0
var failed := 0
var g: Node
var s: OfficeSim
var max_route_step := 0.0
var delivered := 0
var delivered_ids: Dictionary = {}
var popups := 0
var data_log := {}

func _ready() -> void:
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="):phase=arg.trim_prefix("--phase=")
		if arg.begins_with("--empresa="):company_id=arg.trim_prefix("--empresa=")
		if arg.begins_with("--seed="):test_seed=int(arg.trim_prefix("--seed="))
		if arg.begins_with("--other="):other_company=arg.trim_prefix("--other=")
	path_file=_path(company_id,"m")
	receipt="user://qa_ops_resume_"+company_id+".json"
	_run.call_deferred()

func _path(c:String,sex:String)->String:
	return "user://work_day_agency_boundary_v1_%s_%s.json"%[c,sex]

func ck(ok:bool,title:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		printerr("AGENCY_FAIL ",phase," ",title)
	return ok

func _run()->void:
	var continuing:=phase in ["reopen","morning","backup","continue"]
	if not ck(FileAccess.file_exists(path_file)==continuing,"perfil adequado"):
		_done()
		return
	if test_seed!=0 and not continuing:
		var fixture:=OfficeSim.new()
		fixture.setup(company_id,"m",test_seed,true,true)
		fixture.save_agency_boundary("morning")
		if not ck(FileAccess.file_exists(path_file),"seed fixo inicia pelo checkpoint real"):return _done()
	g=load("res://scripts/game.gd").new()
	# Regressão isolada da operação; a integração residencial tem seu próprio gate.
	g._home_enabled=false
	add_child(g)
	await get_tree().process_frame
	await get_tree().process_frame
	s=g.sim
	if not ck(s!=null and s.agency_flow.enabled and s.agency_checkpoint.enabled,"Game aberto com operação e checkpoint"):
		_done()
		return
	g.hud.set_speed(0)
	if not ck(str(s.company["id"])==company_id and (test_seed==0 or s.rng.seed==test_seed),"empresa/seed corretos"):return _done()
	if phase=="mechanics":
		if company_id=="agencia":_mechanics()
		else:_role_mechanics()
	elif phase=="isolation":
		_isolation()
	elif phase=="validation":
		_restore_validation()
	elif phase=="write":
		await _record()
	elif continuing:
		await _resume()
	else:
		await _natural()
	_done()

func _mechanics()->void:
	s.hour=10.0
	s.abs_min=610.0
	s.projects.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a["prazo_dia"])<int(b["prazo_dia"]))
	var p:Dictionary=s.projects[0]
	var cash:=s.money
	var office:=s.workstation_slot(DeskInteractions.OWN_DESK,"chefe")
	s.boss["pos"]=office["approach"]
	var rows:=g.desk_state.pc.read(ComputerSystem.BOSS,DeskInteractions.OWN_DESK,"projects") as Array
	ck(not rows.is_empty() and rows[0]["id"]==p.id and rows[0]["workflow"]["stage"]==1,"PC autorizado lê a primeira etapa por ID")
	ck((g.desk_state.pc.read("_nobody",DeskInteractions.OWN_DESK,"projects") as Array).is_empty(),"PC não contorna a portaria")
	s._progress(3000.0)
	ck(is_equal_approx(float(p.feito),s.agency_flow.cap(p)) and cash==s.money and s.project_by_id(p.id)==p,"pontos sozinhos não aprovam nem pagam")
	var a:Employee=s.staff[0]
	var b:Employee=s.staff[1]
	s._release(a)
	s._release(b)
	for c:Employee in [a,b]:
		c.moving=false
		c.estado.merge({"energia":85.0,"motivacao":90.0,"fome":12.0,"bexiga":9.0,"estresse":13.0},true)
		c.pos=s.layout.room_center("O")
	s.agency_flow.opened_at[p.id]=s.abs_min-40.0
	a.estado["estresse"]=95.0
	ck(not s._offer_agency_phase(a) and s.agency_flow.counters.refused==1,"contexto gera recusa")
	a.estado["estresse"]=13.0
	s.agency_flow.retry_at.clear()
	var slot:=s.workstation_slot(a.mesa,"trabalhar")
	s.reserved[slot["i"]]="fixture_occupancy"
	ck(not s._offer_agency_phase(a) and s.reserved[slot["i"]]=="fixture_occupancy","vaga de outro autor não é tomada")
	s.reserved.erase(slot["i"])
	s.agency_flow.retry_at.clear()
	if not ck(s._offer_agency_phase(a) and s.reserved[slot["i"]]==a.id,"primeiro autor ocupa posto real"):return
	var d:=s.agency_flow.pc_row(p,s.by_id)
	ck(d["assignee"]==a.apelido,"PC registra o autor da tarefa, não só sua função")
	var blocked:=s.layout.to_cell(a.path[0])
	if not s.layout.nav.is_point_solid(blocked) and a.path.size()>2:
		s.layout.nav.set_point_solid(blocked,true)
		ck(not s._agency_valid(a),"obstrução invalida movimento")
		s.layout.nav.set_point_solid(blocked,false)
	else:
		ck(false,"fixture de obstrução existe")
	s._release(a)
	a.moving=false
	ck(s.agency_flow.state(p).signoffs.is_empty() and s.agency_flow.leases.is_empty(),"cancelamento não assina etapa")
	if not ck(s._offer_agency_phase(b),"outro funcionário aceita a etapa"):return
	for _i in 200:
		var from:=b.pos
		s.abs_min+=.25
		s._update(b,.25)
		if b.moving:max_route_step=maxf(max_route_step,from.distance_to(b.pos))
		if not b.doing("agency_phase"):break
	var approvals:Array=s.agency_flow.state(p).signoffs
	ck(approvals.size()==1 and approvals[0]["actor"]==b.id and max_route_step<=.501,"reatribuição caminha e aprova sem teleporte")
	ck(s.money==cash and s.projects.has(p),"uma etapa não repete receita")

func _role_mechanics()->void:
	s.hour=10.0
	s.abs_min=610.0
	s.projects.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return int(a["prazo_dia"])<int(b["prazo_dia"]))
	var p:Dictionary=s.projects[0]
	var start:=s.money
	var office:=s.workstation_slot(DeskInteractions.OWN_DESK,"chefe")
	s.boss["pos"]=office["approach"]
	ck((g.desk_state.pc.read("_sem_permissao",DeskInteractions.OWN_DESK,"projects") as Array).is_empty(),"portaria impede leitura")
	var actors:Array[Employee]=s.active_staff()
	for e:Employee in actors:
		s._release(e)
		e.moving=false
		e.status="presente"
		e.pos=s.layout.room_center("O")
		e.estado.merge({"energia":85.0,"motivacao":90.0,"fome":12.0,"bexiga":9.0,"estresse":13.0},true)
	var first:Employee=null
	var prior:Employee=null
	for i in s.agency_flow.specs.size():
		var spec:Dictionary=s.agency_flow.specs[i]
		s.agency_flow.progress(p,5000.0)
		ck(is_equal_approx(float(p["feito"]),s.agency_flow.cap(p)) and s.money==start and s.agency_flow.phase(p)["id"]==spec["id"],"pontos não assinados retêm etapa e receita")
		var rows:=g.desk_state.pc.read(ComputerSystem.BOSS,DeskInteractions.OWN_DESK,"projects") as Array
		var matching:Array=rows.filter(func(row:Dictionary)->bool:return row["id"]==p["id"])
		ck(not matching.is_empty() and matching[0]["workflow"]["stage"]==i+1,"etapa real visível por ID no PC")
		if bool(spec.get("handoff",false)):
			ck(prior!=null and not s.agency_flow.offer(p,prior,actors,s.abs_min),"prior não pode autorizar própria passagem")
		if bool(spec.get("qualified",false)):
			ck(s.agency_flow.pc_row(p,{})["note"]=="Sem funcionário habilitado para assumir esta etapa","PC identifica falta de habilitação sem inventar progresso")
			for e:Employee in actors:
				if s.agency_flow._role(e,spec):continue
				ck(not s.agency_flow.offer(p,e,actors,s.abs_min+40.0),"papel não habilitado continua bloqueado depois da espera")
				break
		var accepted:Employee=null
		for e:Employee in actors:
			if not s.agency_flow.eligible(p,e,spec):continue
			if s._offer_agency_phase(e) and e.act.get("agency_project")==p.id:
				accepted=e
				break
		if not ck(accepted!=null,"vaga física acessível para a etapa"):return
		if i==0:first=accepted
		var actor_log:=s.agency_flow.pc_row(p,s.by_id)
		ck(actor_log["assignee"]==accepted.apelido,"PC mostra quem está indo à vaga")
		for _q in 300:
			var previous:=accepted.pos
			s.abs_min+=.25
			s._update(accepted,.25)
			if accepted.moving:max_route_step=maxf(max_route_step,previous.distance_to(accepted.pos))
			if not accepted.doing("agency_phase"):break
		ck(max_route_step<=.501,"rota de trabalho sem saltos")
		if i<s.agency_flow.specs.size()-1:
			var so:Array=s.agency_flow.state(p)["signoffs"]
			if not ck(so.size()==i+1 and so.back()["actor"]==accepted.id,"ocupou posto e assinou passo correto"):return
		prior=accepted
	ck(first!=null and not s.projects.has(p) and float(s.report.receita)>0,"cadeia completa em Game gera entrega real")
	var cash:=s.money
	s._complete_project(p)
	ck(s.money==cash and s.report.get("agency_deliveries",[]).size()==1,"ID encerrado sem segundo pagamento")

func _restore_validation()->void:
	var probe:=s.agency_checkpoint
	s.save_agency_boundary("morning")
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(path_file))
	if not ck(raw is Dictionary and probe._valid(raw),"checkpoint original válido"):return
	var legacy:Dictionary=raw.duplicate(true)
	legacy.projects[0].erase("agency_flow")
	ck(probe._valid(legacy),"v1 sem campo opcional segue como projeto legado")
	var foreign:Dictionary=raw.duplicate(true)
	foreign.projects[0].id="empresa_estranha_1_1"
	ck(not probe._valid(foreign),"ID de empresa estranha invalida checkpoint")
	var malformed:Dictionary=raw.duplicate(true)
	malformed.projects[0].agency_flow.pending={"actor":"fake","stage":"etapa_estranha"}
	ck(not probe._valid(malformed),"etapa incompatível não vira projeto legado no load")
	var duplicate:Dictionary=raw.duplicate(true)
	duplicate.projects.append(raw.projects[0].duplicate(true))
	ck(not probe._valid(duplicate),"projeto duplicado não repete entrega ao carregar")

func _isolation()->void:
	ck(s.day==1 and not s.day_over and s.money==float(s.company["dinheiro_inicial"]),"empresa vizinha não herda saldo/turno")
	for p:Dictionary in s.projects:
		ck(str(p["id"]).begins_with(company_id+"_"),"ID pertence só à empresa aberta")
	var old:=_path(other_company,"m")
	ck(other_company!=company_id and FileAccess.file_exists(old),"checkpoint da vizinha está no mesmo perfil de teste")
	var file_hash:=FileAccess.get_sha256(old)
	s.save_agency_boundary("morning")
	ck(FileAccess.get_sha256(old)==file_hash,"gravar não sobrescreve outra empresa")
	var alt:=OfficeSim.new()
	alt.setup(company_id,"f",309,true,true)
	ck(alt.day==1 and alt.money==float(s.company["dinheiro_inicial"]) and alt.rng.seed==309,"outro perfil recebe carreira limpa")
	alt.save_agency_boundary("morning")
	ck(FileAccess.file_exists(_path(company_id,"f")) and FileAccess.get_sha256(old)==file_hash,"gravar outro perfil mantém save anterior")

func _resolve()->bool:
	await get_tree().process_frame
	for child in g.hud._modal_box.get_children():
		if child is Button and not child.is_queued_for_deletion():
			child.pressed.emit()
			popups+=1
			return s.pending_event.is_empty()
	return false

func _shift()->bool:
	var iterations:=0
	while not s.day_over and iterations<1800:
		if not s.pending_event.is_empty() and not await _resolve():
			return ck(false,"modal se resolve pelo Game")
		var origins:Dictionary={}
		for l:Dictionary in s.agency_flow.leases.values():
			var actor:Employee=s.by_id[l["actor"]]
			if actor.moving:origins[actor.id]=actor.pos
		s.tick(.5)
		for id:String in origins:
			var actor:Employee=s.by_id[id]
			if actor.moving:max_route_step=maxf(max_route_step,actor.pos.distance_to(origins[id]))
		iterations+=1
		if iterations%120==0:await get_tree().process_frame
	if not ck(s.day_over and iterations>0 and s.pending_event.is_empty(),"turno fecha pelo relógio"):return false
	for d:Dictionary in s.report.get("agency_deliveries",[]):
		var steps:Array=d["signoffs"]
		var order:=steps.size()==s.agency_flow.specs.size()
		if order:
			for k in steps.size():
				var spec:Dictionary=s.agency_flow.specs[k]
				order=order and steps[k]["stage"]==spec["id"] and s.by_id.has(steps[k]["actor"])
				if spec["room"]!="":order=order and steps[k]["room"]==spec["room"]
				if k>0 and bool(spec.get("handoff",false)):order=order and steps[k]["actor"]!=steps[k-1]["actor"]
				if bool(spec.get("qualified",false)):order=order and s.agency_flow._role(s.by_id[steps[k]["actor"]],spec)
		ck(order and float(d["revenue"])>0,"etapas, papel, passagem de responsabilidade e sala corretos antes da receita")
		delivered+=1
		delivered_ids[d["id"]]=true
	return true

func _natural(wanted := "")->void:
	var start:=s.money
	for _day in 12:
		if not await _shift():return
		if (delivered>0 and wanted.is_empty()) or delivered_ids.has(wanted):
			ck((not wanted.is_empty() or s.agency_flow.counters.signed>=s.agency_flow.specs.size()) and s.social.completed>0,"produção real entrega e convivência continua")
			ck(max_route_step<=1.001 and s.money!=start and float(s.report.receita)>0.0,"limite de caminho e receita do motor")
			return
		var next:=_next_button()
		if not ck(next!=null,"botão original avança só o próximo dia"):return
		next.pressed.emit()
		g.hud.set_speed(0)
	ck(false,"entrega observada em 12 turnos")

func _next_button()->Button:
	for child in g.hud._modal_box.get_children():
		if child is Button and not child.is_queued_for_deletion() and child.text.begins_with("Começar o dia"):
			return child
	return null

func _record()->void:
	# Nos novos escritórios mantenha os papéis raros disponíveis no cenário de teste.
	var promoted:Employee=s.staff[0]
	var candidates:Array=s.staff.filter(func(e:Employee)->bool:
		if e==promoted:return false
		for spec:Dictionary in s.agency_flow.specs:
			if spec.get("qualified",false) and s.agency_flow._role(e,spec):return false
		return true)
	if not ck(candidates.size()>=2,"elenco de teste preserva papéis críticos"):return
	var fired:Employee=candidates[0]
	var voluntary:Employee=candidates[1]
	var base_salary:=promoted.salario
	var original_role:=promoted.cargo
	s.boss["pos"]=promoted.pos+Vector3(.20,0,0)
	g.hud.action_request.emit(promoted.id,"promover")
	ck(promoted.salario>base_salary and promoted.cargo!=original_role,"promoção real pelo HUD")
	s.tick(6.25)
	s.boss["pos"]=fired.pos+Vector3(.20,0,0)
	g.hud.action_request.emit(fired.id,"demitir")
	s._quit(voluntary,"QA: pedido voluntário")
	if not ck(fired.status=="demitido" and voluntary.status=="demissionario","saídas contratuais sem editar ficha"):return
	if not await _shift():return
	var checkpoints:=s.projects.filter(func(p:Dictionary)->bool:
		var flow:=s.agency_flow.state(p)
		return not flow.is_empty() and not (flow["signoffs"] as Array).is_empty())
	if not ck(not checkpoints.is_empty() and FileAccess.file_exists(path_file),"checkpoint contém projeto iniciado"):return
	var p:Dictionary=checkpoints[0]
	var before:=FileAccess.get_sha256(path_file)
	var balance:=s.money
	s._end_day()
	ck(s.money==balance and FileAccess.get_sha256(path_file)==before,"fechamento duplicado não cobra nem grava o turno")
	var e:={"fired":fired.id,"voluntary":voluntary.id,"promoted":promoted.id,"salary":promoted.salario,"role":promoted.cargo,
		"cash":s.money,"day":s.day,"minute":s.abs_min,"project":p.id,"progress":p.feito,"flow":p.agency_flow}
	var out:=FileAccess.open(receipt,FileAccess.WRITE)
	if not ck(out!=null,"recibo privado do teste"):return
	out.store_string(JSON.stringify(e,"",true,true))
	out.close()

func _resume()->void:
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(receipt))
	if not ck(raw is Dictionary,"marco do processo anterior"):return
	var fired:Employee=s.by_id.get(raw.fired)
	var voluntary:Employee=s.by_id.get(raw.voluntary)
	var promoted:Employee=s.by_id.get(raw.promoted)
	var p:=s.project_by_id(str(raw.project))
	ck(fired!=null and voluntary!=null and fired.status=="demitido" and voluntary.status=="demissionario" and not g.workers.has(fired.id) and not g.workers.has(voluntary.id),"elenco encerrado não reaparece nem reserva vaga")
	ck(promoted!=null and promoted.salario==float(raw.salary) and promoted.cargo==raw.role,"cargo e aumento preservados")
	ck(not p.is_empty() and is_equal_approx(float(p.feito),float(raw.progress)) and p.agency_flow==raw.flow,"mesmo ID e etapas persistem")
	ck(is_equal_approx(s.money,float(raw.cash)) and s.agency_flow.leases.is_empty(),"caixa não replica rescisão e nenhuma rota volta")
	if phase in ["morning","continue"]:
		if ck(s.day==int(raw.day)+1 and not s.day_over and not g.hud.modal_open(),"manhã reabre sem repetir a noite") and phase=="continue":
			await _natural(str(raw.project))
		return
	if not ck(s.day_over and s.day==int(raw.day) and is_equal_approx(s.abs_min,float(raw.minute)) and g.hud.modal_open(),"outro processo abre o relatório original"):return
	var backup_before:=FileAccess.get_sha256(path_file+".bak") if phase=="backup" else ""
	await get_tree().process_frame
	var button:=_next_button()
	if not ck(button!=null,"controle do relatório antigo ainda funciona"):return
	button.pressed.emit()
	g.hud.next_day_request.emit()
	ck(s.day==int(raw.day)+1 and not s.day_over and s.money==float(raw.cash),"próximo turno idempotente sem taxa duplicada")
	if phase=="backup":
		ck(not backup_before.is_empty() and FileAccess.get_sha256(path_file+".bak")==backup_before,"nova escrita preserva o último backup válido")

func _done()->void:
	print("AGENCY_RECOVERY ",JSON.stringify({"phase":phase,"company":company_id,"seed":0 if s==null else s.rng.seed,"checks":checks,"failed":failed,"day":0 if s==null else s.day,
		"delivered":delivered,"popups":popups,"social":0 if s==null else s.social.completed,"route_peak":max_route_step}))
	get_tree().quit(1 if failed>0 else 0)
