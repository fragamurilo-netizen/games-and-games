extends Node
var checks := 0
var failed := 0
const B := ComputerSystem.BOSS
const D := DeskInteractions.OWN_DESK
func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failed += 1; printerr("PC_COMPAT_FAIL ",label)

func _make(company: String, persist: bool) -> DeskInteractions:
	var sim := OfficeSim.new(); sim.setup(company,"m",1523)
	var anchors: Array = []
	for f: Dictionary in sim.layout.furniture:
		if f.id != "": anchors.append({"desk":f.id,"item":"","position":f.xf.origin})
	var desk := DeskInteractions.new(); desk.setup(sim,anchors,persist)
	return desk

func _ready() -> void:
	for company: String in ["agencia","advocacia","atendimento"]:
		var d := _make(company,false)
		var legacy := d.pc.store.data.duplicate(true)
		legacy.erase("sim_day")
		legacy.day = 8
		legacy.serial = 90
		legacy.agenda=[{"id":"agenda_90","actor":B,"title":"Legado amanhã","due_day":9,"minute":540,"notified":false}]
		var path := "user://work_day_computer_%s.json"%company
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify({"v":1,"company":company,"data":legacy})); f.close()
		var a := _make(company,true)
		ck(a.pc.day_index()==8,"legado ancora sem somar dia")
		ck(a.pc.store.data.agenda[0].id=="agenda_90" and a.pc.store.data.agenda[0].due_day==9,"conteúdo legado intacto")
		a.pc.tick()
		ck(not a.pc.store.data.agenda[0].notified,"amanhã legado não vence cedo")
		var b := _make(company,true)
		ck(b.pc.day_index()==8 and int(b.pc.store.data.sim_day)==1,"âncora convertida sem apagar v1")
		b.pc.sim.day=2; b.pc.tick()
		var next := ComputerSystem.new(); next.setup(b.pc.sim,b,true)
		ck(next.day_index()==9,"dia futuro permanece estável no legado")
		b.pc.sim.day=1
		var older := ComputerSystem.new(); older.setup(b.pc.sim,b,true)
		ck(older.day_index()==9,"checkpoint anterior não faz o relógio oscilar")
		older.tick()
		var repeated := ComputerSystem.new(); repeated.setup(b.pc.sim,b,true)
		ck(repeated.day_index()==9,"regravar checkpoint anterior mantém a mesma âncora")
		b.pc.sim.day=2
		var e: Employee = b.pc.sim.staff[0]; e.status="presente"
		ck(b.pc.send_message(B,D,e.id,"Confirmação"),"mensagem de teste criada")
		var msg: Dictionary=b.pc.store.data.messages[-1]
		var before := b.pc.store.data.duplicate(true)
		b.pc.store._path="user://absent_compat/blocked.json"
		ck(not b.pc.mark_read(e.id,e.mesa,msg.id) and b.pc.store.data==before,"marcar lida reverte falha de IO")
		var c:=_make(company,false)
		for i in ComputerStore.LIMIT: c.pc.store.data.tickets.append({"id":"full_%d"%i})
		before=c.pc.store.data.duplicate(true)
		ck(c.pc.ticket_create(B,D,"Cheio").is_empty() and c.pc.store.data==before,"capacidade cheia não consome ID")
		# Arquivo inválido permanece intacto e nunca vira falsa sessão gravável.
		f=FileAccess.open(path,FileAccess.WRITE); f.store_string("invalid fixture only"); f.close()
		var bad:=_make(company,true)
		ck(bad.pc.store.load_warning!="","erro de arquivo detectado")
		ck(bad.pc.ticket_create(B,D,"Não sobrescrever").is_empty(),"não confirma gravação sem arquivo válido")
		ck(FileAccess.get_file_as_string(path)=="invalid fixture only","arquivo desconhecido preservado")
	print("PC_COMPAT_RESULT ",JSON.stringify({"checks":checks,"failed":failed}))
	get_tree().quit(1 if failed else 0)
