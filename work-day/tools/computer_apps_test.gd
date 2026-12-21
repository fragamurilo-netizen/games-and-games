extends Node
## Rodar com HOME/XDG_DATA_HOME isolados. Não altera o arquivo de NPCs, redes ou o navegador.

const BOSS := ComputerSystem.BOSS
const DESK := DeskInteractions.OWN_DESK

func _make(cid: String, persist: bool) -> DeskInteractions:
	var sim := OfficeSim.new()
	sim.setup(cid, "m", 1523)
	var doors := []
	for f: Dictionary in sim.layout.furniture:
		if f["id"] != "":
			var origin: Vector3 = f["xf"].origin
			doors.append({"desk": f["id"], "item": "", "position": origin})
	var state := DeskInteractions.new()
	state.setup(sim, doors, persist)
	return state


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var d := _make(cid, true)
		var pc := d.pc
		var sim := pc.sim
		var e: Employee = sim.staff[0]
		assert(d.access(DESK))
		var first: String = sim.projects[0]["id"]
		var second: String = sim.projects[1]["id"]
		assert(first != second)
		var task := pc.add_task(BOSS, DESK, second, "Revisar o prazo")
		assert(not task.is_empty())
		assert(pc.update_task(BOSS,DESK,second,task["id"],"doing"))
		assert(pc.update_task(BOSS,DESK,second,task["id"],"done"))
		assert(not pc.update_task(BOSS,DESK,first,task["id"],"done"))
		e.talking = false
		e.ocupado_chefe = false
		e.estado["simpatia"] = 80
		e.estado["estresse"] = 20
		assert(pc.request_project_update(BOSS,DESK,e.id,second).contains("devolutiva do painel"))
		assert(pc.read(BOSS,DESK,"messages")[-1]["project"] == second)
		assert(pc.read(BOSS,DESK,"messages")[-1]["state"] == "confirmed")
		assert(pc.read(e.id,e.mesa,"messages").size() == 2)
		assert(pc.read(sim.staff[1].id,sim.staff[1].mesa,"messages").is_empty())
		assert(not pc.may_use(BOSS,e.mesa)) # nenhum acesso à mesa do colega
		sim.projects.reverse()
		assert(pc.read(BOSS,DESK,"projects")[1]["id"] == first)
		assert(pc.request_project_update(BOSS,DESK,e.id,first).contains("devolutiva do painel"))
		assert(pc.read(BOSS,DESK,"messages")[-1]["project"] == first)
		sim.abs_min += 61
		sim.boss["offsite"] = true
		assert(pc.read(BOSS,DESK,"projects").is_empty())
		assert(pc.add_task(BOSS,DESK,first,"Não deve gravar").is_empty())
		sim.boss["offsite"] = false
		sim.projects = sim.projects.filter(func(p: Dictionary) -> bool: return p["id"] != second)
		var before := pc.store.data.duplicate(true)
		assert(pc.request_project_update(BOSS,DESK,e.id,second).contains("não está mais ativo"))
		assert(not pc.update_task(BOSS,DESK,second,task["id"],"todo"))
		assert(pc.store.data == before)
		e.status = "casa"
		assert(pc.request_project_update(BOSS,DESK,e.id,first).contains("fora do expediente"))
		assert(pc.store.data == before)
		e.status = "presente"
		e.estado["estresse"] = 80
		assert(pc.request_project_update(BOSS,DESK,e.id,first).contains("mais tarde"))
		assert(pc.read(BOSS,DESK,"messages")[-1]["state"] == "deferred")
		sim.abs_min += 61
		e.estado["simpatia"] = 10
		assert(pc.request_project_update(BOSS,DESK,e.id,first).contains("recusou"))
		assert(pc.read(BOSS,DESK,"messages")[-1]["state"] == "refused")
		var old_log := sim.log.size()
		var minute := pc.minute_index() + 1
		var a := pc.agenda_put(BOSS,DESK,"","Primeira reunião",pc.day_index(),minute)
		assert(not a.is_empty())
		assert(not pc.agenda_put(BOSS,DESK,a["id"],"Reunião de produto",pc.day_index(),minute+1).is_empty())
		var canceled := pc.agenda_put(BOSS,DESK,"","Reunião por cancelar",pc.day_index(),minute+3)
		assert(pc.agenda_delete(BOSS,DESK,canceled["id"]))
		sim.hour = float(minute + 1 ) / 60.0 + 0.001
		pc.tick()
		pc.tick()
		assert(sim.log.size() == old_log + 1 and str(sim.log[0]["texto"]).contains("Reunião de produto"))
		assert(pc.read(BOSS,DESK,"agenda")[0]["notified"])
		var t := pc.ticket_create(BOSS,DESK,"Suporte ao monitor")
		assert(not t.is_empty() and pc.ticket_assign(BOSS,DESK,t["id"],e.id))
		assert(not pc.ticket_status(sim.staff[1].id,sim.staff[1].mesa,t["id"],"doing"))
		assert(pc.ticket_status(e.id,e.mesa,t["id"],"doing"))
		assert(pc.ticket_status(e.id,e.mesa,t["id"],"resolved"))
		assert(pc.read(BOSS,DESK,"tickets")[0]["history"].size() == 4)
		assert(pc.send_message(BOSS,DESK,e.id,"Reunião reagendada."))
		var direct: Dictionary = pc.read(e.id,e.mesa,"messages")[-1]
		assert(not pc.mark_read(BOSS,DESK,direct["id"]))
		assert(pc.mark_read(e.id,e.mesa,direct["id"]))
		assert(d.save_note(DESK,"Acompanhamento persistente"))
		var doc := pc.save_file(BOSS,DESK,"","Registro do turno","Entrega e revisão", first)
		assert(not doc.is_empty())
		var r := _make(cid,true)
		assert(r.pc.sim.projects[1]["id"] == second)
		assert(r.pc.read(BOSS,DESK,"tasks",second)[0]["state"] == "done")
		assert(r.pc.read(BOSS,DESK,"messages")[-1]["read"])
		assert(r.pc.read(BOSS,DESK,"agenda")[0]["notified"])
		assert(r.pc.read(BOSS,DESK,"tickets")[0]["status"] == "resolved")
		assert(r.pc.read(BOSS,DESK,"files")[0].body == doc.body)
		assert(r.pc.read(e.id,e.mesa,"files").is_empty())
		assert(r.note(DESK) == "Acompanhamento persistente")
		print("COMPUTER_PASS ",cid," projeto selecionado, três respostas, compromisso único, mensagens e chamado recarregados")
	var unrelated := _make("agencia",false)
	assert(unrelated.pc.read(BOSS,DESK,"messages").is_empty())
	assert(_make("advocacia",true).pc.read(BOSS,DESK,"messages")[0]["project"].begins_with("advocacia_"))
	get_tree().quit()
