extends Node
var g:Node
var s:OfficeSim
var e:Employee
var p:Dictionary
var checks:=0
var failed:=0
var company:="agencia"
var baseline:=false
var shot:=""
func ck(ok:bool,title:String)->bool:
	checks+=1
	if not ok:failed+=1;printerr("STATION_FAIL ",title)
	return ok
func _ready()->void:
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--empresa="):company=arg.trim_prefix("--empresa=")
		if arg=="--baseline":baseline=true
		if arg.begins_with("--shot="):shot=arg.trim_prefix("--shot=")
	_run.call_deferred()
func step()->void:
	s.abs_min+=0.05
	s._update(e,0.05)
func _run()->void:
	g=load("res://scripts/game.gd").new();g.set_process(false);add_child(g)
	await get_tree().process_frame
	g._start(company);g.hud.set_speed(0);s=g.sim
	s.hour=10;s.abs_min=600;s._next_check=INF
	p=s.projects[0]
	# Fixture starts at a desk-based stage; all dispatch/movement/completion stays native.
	if company=="advocacia":
		p.agency_flow.signoffs=[{"stage":"protocolo","actor":"qa_prior","room":"R","day":1,"minute":580}]
	s.agency_flow.progress(p,5000)
	for actor:Employee in s.staff:
		s._release(actor);actor.moving=false;actor.ocupado_chefe=false;actor.talking=false;actor.partner=null
		actor.status="presente";actor.estado.merge({"energia":85.,"motivacao":90.,"fome":12.,"bexiga":9.,"estresse":13.,"simpatia":90.,"respeito":90.},true)
		actor.chegada_h=8;actor.saida_h=18
		if e==null and s.agency_flow._role(actor,s.agency_flow.phase(p)) and g.desk_state.has_desk(actor.mesa):e=actor
	if not ck(e!=null,"responsável habilitado real"):return done()
	e.pos=s.layout.room_center("O")
	if not ck(s._offer_agency_phase(e),"despacho de etapa nativo"):return done()
	var desk: String=e.mesa
	var a:Dictionary={}
	for target:Dictionary in g.desk_targets:
		if target.desk==desk and target.item=="":a=target;break
	if not ck(not a.is_empty(),"monitor físico real"):return done()
	s.boss.pos=e.slot.approach
	ck(not g.desk_state.pc.screen_snapshot(desk).has("project_id"),"trajeto não finge execução")
	var largest:=0.0
	for i in 1600:
		var old:=e.pos
		step();largest=maxf(largest,old.distance_to(e.pos))
		if e.phase=="fazendo" and not e.moving:break
	if not ck(e.doing("agency_phase") and e.phase=="fazendo" and not e.moving,"chegada real à estação"):return done()
	ck(largest<=0.51,"nenhum teleporte de chegada")
	var pc:ComputerSystem=g.desk_state.pc
	ck(pc.screen_snapshot(desk).state==2 and not pc.screen_snapshot(desk).has("project_id"),"sem permissão não expõe projeto")
	ck(g.desk_state.request(desk).begins_with("Autorizado"),"permissão explícita nativa")
	var before:=JSON.stringify(pc.store.data)
	var row:=pc.screen_snapshot(desk)
	ck(row.get("activity","")=="agency_phase" and row.state==3,"etapa física aparece como trabalho")
	ck(row.get("project_id","")==p.id,"ID do projeto atribuído, não primeiro por suposição")
	if baseline:return done()
	ck(row.project_title==p.nome and row.stage==s.agency_flow.phase(p).label,"nome e etapa da fonte real")
	g.screen_focus.tick(.3,g.desk_state,[a],g.rig)
	ck(g.screen_focus._tag.visible and g.screen_focus._tag.text==row.label,"monitor 3D mostra etapa real")
	g.hud.desk_request.emit(desk)
	await get_tree().process_frame
	if not ck(g._desk_overlay!=null,"HUD abre estação verdadeira"):return done()
	var ui:DeskOverlay=g._desk_overlay
	ck(ui._live_title.text==row.label and ui._live_detail.text.contains(p.nome),"resumo físico exibido na UI")
	if not shot.is_empty():
		for i in 8:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	var edit:=ui._body.find_children("*","LineEdit",true,false)
	if not edit.is_empty():edit[0].text="fixture que não deve sumir"
	var child_count:=ui._body.get_child_count()
	ui._process(.3)
	ck(ui._body.get_child_count()==child_count and (edit.is_empty() or edit[0].text=="fixture que não deve sumir"),"atualização não reconstrói formulário")
	# Side-effect-free snapshots do not mutate persistence.
	for i in 20:pc.screen_snapshot(desk)
	ck(before==JSON.stringify(pc.store.data),"resumo não escreve tarefas/mensagens/save")
	e.ocupado_chefe=true
	ck(not pc.screen_snapshot(desk).has("project_id") and pc.screen_snapshot(desk).label.contains("conversa"),"conversa interrompe display de trabalho")
	e.ocupado_chefe=false
	var pos:=e.pos;e.pos+=Vector3(4,0,0)
	ck(not pc.screen_snapshot(desk).has("project_id"),"posição deslocada não finge presença")
	e.pos=pos
	var lease:Dictionary=s.agency_flow.leases[p.id].duplicate(true)
	s.agency_flow.leases.erase(p.id)
	ck(not pc.screen_snapshot(desk).has("project_id"),"lease expirado não mostra execução")
	s.agency_flow.leases[p.id]=lease
	g.desk_state._grants.clear();ui._process(.3)
	ck(ui._live_detail.text=="" and ui._live_title.text.contains("bloqueada"),"revogação limpa informação ao vivo")
	g.desk_state._grants[desk]={"id":e.id,"day":s.day}
	ui._process(.3)
	ck(ui._live_detail.text.contains(p.nome),"permissão restaurada atualiza sem reabrir")
	for i in 1600:
		step()
		if not e.doing("agency_phase"):break
	ui._process(.3)
	ck(s.agency_flow.state(p).signoffs.size()==(2 if company=="advocacia" else 1),"tarefa assinada fisicamente uma única vez")
	ck(not pc.screen_snapshot(desk).has("project_id") and not ui._live_detail.text.contains(p.nome),"conclusão não mantém projeto antigo no monitor")
	g._desk_overlay._finish()
	ck(g._desk_overlay==null,"fechar devolve controle")
	# Legacy generic work is explicitly unassigned, never falsely tied to projects[0].
	s._release(e);e.slot=s.workstation_slot(desk,"trabalhar");e.pos=e.slot.pos;e.phase="fazendo";e.moving=false;e.act=DB.activities.trabalhar
	row=pc.screen_snapshot(desk)
	ck(row.get("activity","")=="trabalhar" and not row.has("project_id"),"produção genérica sem projeto falso")
	e.act=DB.activities.enrolar
	ck(pc.screen_snapshot(desk).state==1,"pausa/enrolação não aparece produzindo")
	e.status="fora"
	ck(pc.screen_snapshot(desk).label=="Estação desocupada","saída atualiza estação")
	done()
func done()->void:
	print("STATION_RESULT ",company," checks=",checks," failed=",failed)
	if g!=null:g.free()
	get_tree().quit(1 if failed else 0)
