extends Node
var g:Node
var s:OfficeSim
var pc:ComputerSystem
var e:Employee
var company:="agencia"
var phase:="write"
var baseline:=false
var shot:=""
var checks:=0
var failed:=0
func ck(ok:bool, label:String)->bool:
	checks+=1
	if not ok:failed+=1;printerr("REPORT_FAIL ",label)
	return ok
func _ready()->void:
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):company=a.trim_prefix("--empresa=")
		if a.begins_with("--phase="):phase=a.trim_prefix("--phase=")
		if a=="--baseline":baseline=true
		if a.begins_with("--shot="):shot=a.trim_prefix("--shot=")
	_run.call_deferred()
func send(text:String)->String:
	g._chat_overlay._input_line.text_submitted.emit(text)
	return g._chat_overlay._list.get_child(-1).get_child(-1).text
func _run()->void:
	g=load("res://scripts/game.gd").new();g.set_process(false);add_child(g)
	await get_tree().process_frame
	g._start(company);g.hud.set_speed(0);s=g.sim;pc=g.desk_state.pc
	s.hour=10;s.abs_min=600;s._next_check=INF
	for person:Employee in s.staff:
		if person.status=="presente" and s.layout.room_at(person.pos)!="" and not OfficePerception._private_room(s.layout,s.layout.room_at(person.pos)):
			e=person;break
	if not ck(e!=null,"personagem real no escritório"):return done()
	e.estado.merge({"simpatia":90.,"estresse":12.},true);e.talking=false;e.ocupado_chefe=false;e.chegada_h=8;e.saida_h=18
	s.boss.pos=e.pos+Vector3(.3,0,0)
	g.hud.chat_request.emit(e.id)
	if not ck(g._chat_overlay!=null,"janela real aberta"):return done()
	var p:Dictionary=s.projects[0]
	if phase=="reopen":
		var receipt:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://project-report-receipt.json"))
		ck(receipt.company==company,"perfil isolado correto")
		var found:=false
		for m:Dictionary in pc.store.data.messages:
			if m.id==receipt.id:
				found=true;ck(m.body==receipt.body and m.project==receipt.project and m.state=="confirmed","devolutiva completa persistida sem corte")
		ck(found,"mensagem reencontrada após novo processo")
		var snapshot:=JSON.stringify(pc.store.data)
		var resume:=send("retomar")
		ck(resume.begins_with("Falávamos do projeto"),"seleção lembrada do chat")
		ck(resume=="Falávamos do projeto. "+pc.project_brief(receipt.project),"retomar consulta estado atual do ID original, sem inventar substituto")
		ck(not resume.contains("Responsável pela validação: QASupervisor"),"sem atribuição obsoleta após recarga")
		ck(JSON.stringify(pc.store.data)==snapshot,"retomar não envia relatório duplicado")
		g._chat_overlay._finish();return done()
	# Fixture controlada para separar progresso/etapa/memória, sem simular assinatura física.
	p.feito=float(p.pontos)*.04
	var other:Employee=s.staff[-1]
	other.apelido="QASupervisor"
	s.agency_flow.leases[p.id]={"actor":other.id,"stage":s.agency_flow.phase(p).id,"slot":-2,"expires":900.}
	var base_store:=JSON.stringify(pc.store.data)
	var base_task:Dictionary=s.boss.task.duplicate(true)
	var selected: String=g._chat_overlay._chat._project
	for line:String in ["não atualize projeto 1", "se terminar atualize projeto 1", "atualize projeto 1 amanhã", "atualize projeto 1 e projeto 2", "atualize projeto 1 ou 2", "atualize projeto 0", "atualize projeto 999", "atualize projeto 1 e vá ao RH"]:
		send(line)
		ck(JSON.stringify(pc.store.data)==base_store and s.boss.task==base_task,"sem efeito: "+line)
		ck(g._chat_overlay._chat._project==selected,"não troca contexto: "+line)
	var reply:=send("Atualize o projeto 1 agora, por favor")
	if baseline:
		ck(reply.contains("Etapa"),"pedido direto traz etapa real")
		send("projeto 1");reply=send("atualize")
		ck(reply.contains("Etapa") and reply.contains("4%"),"devolutiva contém andamento real")
		g._chat_overlay._finish();return done()
	ck(reply.contains("devolutiva do painel") and reply.contains("dia 1, 10:00"),"resposta datada, não afirma trabalho próprio")
	ck(reply.contains(p.nome) and reply.contains("4%") and reply.contains(s.agency_flow.phase(p).label),"nome/progresso/etapa verdadeiros")
	ck(reply.contains("QASupervisor"),"responsável é o outro ator, não interlocutor")
	ck(pc.store.data.messages.size()==2,"uma solicitação e uma resposta")
	ck(pc.store.data.messages[1].body==reply,"mensagem inteira, sem truncar etapa")
	if not shot.is_empty():
		for i in 8:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	ck(pc.store.data.messages[1].state=="confirmed" and pc.store.data.messages[1].project==p.id,"vínculo estável")
	var committed:=JSON.stringify(pc.store.data)
	ck(send("atualize projeto 1").contains("recente"),"pedido repetido respeita cooldown")
	ck(JSON.stringify(pc.store.data)==committed,"sem duplicação")
	var f:=FileAccess.open("user://project-report-receipt.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"company":company,"body":reply,"id":pc.store.data.messages[1].id,"project":p.id}));f.close()
	# Nova etapa e trabalho atribuídos no modelo: status atual muda, snapshot não.
	var first:Dictionary=s.agency_flow.phase(p)
	p.agency_flow.signoffs=[{"stage":first.id,"actor":other.id}];p.agency_flow.pending={};p.feito=float(p.pontos)*float(first.fraction)
	s.agency_flow.leases.clear()
	var current:=send("retomar")
	ck(current.contains(s.agency_flow.phase(p).label) and current.contains("Sem responsável reservado"),"retomar mostra transição sem responsável fictício")
	if company == "atendimento":
		var receipt_text := str(s.agency_flow.pc_row(p,s.by_id).get("last_handoff",""))
		ck(receipt_text.begins_with("Última validação:") and receipt_text.contains("QASupervisor") and not receipt_text.contains("· dia "), "assinatura antiga sem data não inventa dia")
	ck(JSON.stringify(pc.store.data)==committed,"snapshot antigo não reescrito")
	# Falha IO não cria pedido, resposta ou cooldown.
	var p2:Dictionary=s.projects[1]
	var oldpath:=pc.store._path;pc.store._path="user://missing-dir/report.json"
	var before:=JSON.stringify(pc.store.data)
	var bad:=send("atualize projeto 2")
	ck(bad.contains("Não foi possível salvar"),"erro IO explicado")
	ck(before==JSON.stringify(pc.store.data) and e.vezes("atualizar_projeto_"+p2.id,s.abs_min,60)==0,"rollback e cooldown intactos")
	pc.store._path=oldpath
	ck(send("atualize projeto 2").contains("devolutiva"),"repetição após IO funciona")
	# Recusa/deferimento nunca fingem relatório concluído.
	s.abs_min+=61;e.estado.estresse=90.
	ck(send("atualize projeto 2").contains("mais tarde") and pc.store.data.messages[-1].state=="deferred","estresse adia, não confirma")
	e.estado.estresse=12.;e.estado.simpatia=1.;s.abs_min+=61
	ck(send("atualize projeto 2").contains("recusou") and pc.store.data.messages[-1].state=="refused","recusa preservada")
	e.estado.simpatia=90.
	# Persistir a seleção do projeto original para a fase nova.
	send("projeto 1");s.save_social()
	g._chat_overlay._finish()
	ck(g._chat_overlay==null,"chat devolve controle")
	done()
func done()->void:
	print("PROJECT_REPORT_RESULT ",JSON.stringify({"company":company,"phase":phase,"checks":checks,"failed":failed}))
	if g!=null:g.free()
	get_tree().quit(1 if failed else 0)
