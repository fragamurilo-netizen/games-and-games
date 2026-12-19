extends Node
var checks:=0
var failed:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed+=1;printerr("CONTEXT_FAIL ",label)
func _ready()->void:
	var s:=OfficeSim.new();s.setup("agencia","m",601,false,true)
	var e:Employee=s.staff[0]
	# Unit fixture only; full Game A/B uses no relocation or fabricated state.
	e.pos=s.layout.room_center("O");e.status="presente";e.ocupado_chefe=false;e.talking=false
	e.estado.estresse=10.;e.estado.simpatia=80.;e.chegada_h=8.;e.saida_h=18.
	s.hour=10.;s.boss.pos=e.pos+Vector3(.3,0,0)
	var guard:=DeskInteractions.new();guard.setup(s,[],true)
	var pc:ComputerSystem=guard.pc
	var chat:=OfficeGameChat.new();chat.setup(pc,e.id)
	var before:=JSON.stringify(pc.store.data)
	ck(chat.respond("Como está o material do cliente?").reply.begins_with("Qual projeto?"),"client_ambiguous_no_assumption")
	chat.respond("projeto 1");var selected:=chat._project
	for line:String in ["projeto 2 ou 1","não projeto 2","se puder projeto 2","projeto 1 e projeto 2","projeto 2 amanhã"]:
		chat.respond(line);ck(chat._project==selected,"stable_context "+line)
		ck(JSON.stringify(pc.store.data)==before,"no_operation "+line)
	chat.respond("projeto 1")
	var response:=chat.respond("me manda um resumo")
	ck(response.reply.contains(pc.project_brief(selected)),"summary_uses_selected_id")
	ck(pc.store.data.messages.size()==2,"one_real_request_and_reply")
	print("CHAT_CONTEXT ",checks," ",failed)
	get_tree().quit(1 if failed else 0)
