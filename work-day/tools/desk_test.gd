extends Node
## Exercita anchors reais, autorização, adiamento, objetos e o modo de volta do overlay.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var g: Node = load("res://scripts/game.gd").new()
		add_child(g)
		g._start(cid)
		var sim: OfficeSim = g.sim
		var state: DeskInteractions = g.desk_state
		assert(state.has_desk(DeskInteractions.OWN_DESK), cid)
		assert(state.access(DeskInteractions.OWN_DESK), cid)
		assert(not state.project_rows().is_empty())
		assert(state.save_note(DeskInteractions.OWN_DESK, "Acompanhar prazo"))
		assert(state.note(DeskInteractions.OWN_DESK) == "Acompanhar prazo")
		var e: Employee
		var desk := ""
		var item := ""
		for a: Dictionary in g.desk_targets:
			if a["item"] != "" and state.has_desk(a["desk"]):
				e = state.owner(a["desk"])
				desk = a["desk"]
				item = a["item"]
				break
		assert(e != null and e.mesa == desk and item in e.desk_items())
		assert(not state.access(desk))
		assert(state.approach(desk) == "" and sim.boss["moving"])
		var p: Vector3 = state._positions[desk]
		sim.boss["pos"] = p
		sim.boss["moving"] = false
		e.pos = p + Vector3(0.2, 0, 0)
		e.talking = false
		e.ocupado_chefe = false
		e.partner = null
		e.status = "fora"
		assert(not state.request(desk).is_empty() and not state.access(desk))
		assert(state.schedule(desk).begins_with("Lembrete"))
		assert(state.schedule(desk).begins_with("Já há"))
		assert(state.agenda(DeskInteractions.OWN_DESK)[-1].contains(e.apelido))
		sim.abs_min += 15.0
		state.tick()
		assert(str(sim.log[0]["texto"]).begins_with("Lembrete"))
		var size_after := sim.log.size()
		state.tick()
		assert(sim.log.size() == size_after)
		e.status = "presente"
		e.estado["estresse"] = 25.0
		e.estado["simpatia"] = 0.0
		e.estado["respeito"] = 0.0
		assert(state.request(desk).contains("não compartilhar") and not state.access(desk))
		e.estado["simpatia"] = 80.0
		e.estado["respeito"] = 80.0
		assert(state.request(desk).contains("Aguarde"))
		sim.abs_min += 20.5
		assert(state.request(desk).begins_with("Autorizado") and state.access(desk))
		var stress := e.v("estresse")
		assert(state.request_update(desk, str(sim.projects[0]["id"])).contains("devolutiva do painel"))
		assert(e.v("estresse") > stress)
		assert(state.request_update(desk, str(sim.projects[0]["id"])).contains("recente"))
		var sympathy := e.v("simpatia")
		assert(not state.ask_item(desk, item).is_empty())
		assert(e.v("simpatia") > sympathy)
		assert(state.ask_item(desk, item).contains("já conversaram"))
		assert(state.note(desk) == "")
		g.hud.set_speed(2)
		g._open_desk(desk, item)
		assert(g._desk_overlay != null and g.speed == 0.0)
		var instant := sim.abs_min
		g._process(1.0)
		assert(sim.abs_min == instant)
		g._desk_overlay._finish()
		assert(g._desk_overlay == null and g.hud.speed_i == 2)
		sim.day += 1
		assert(not state.access(desk))
		print("DESK_PASS ", cid, " staff=",sim.staff.size(), " targets=",g.desk_targets.size(), " selected=",desk, " item=",item)
		g.free()
	get_tree().quit()
