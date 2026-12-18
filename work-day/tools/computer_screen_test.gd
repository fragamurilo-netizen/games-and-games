extends Node

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var g: Node = load("res://scripts/game.gd").new()
		add_child(g)
		g._start(cid)
		var s: OfficeSim = g.sim
		var desk: DeskInteractions = g.desk_state
		var focus: DeskScreenFocus = g.screen_focus
		assert(focus.get_child_count() == 1 and focus._tag is Label3D)
		var a: Dictionary = {}
		for target: Dictionary in g.desk_targets:
			if target["item"] == "" and target["desk"] != DeskInteractions.OWN_DESK and desk.has_desk(target["desk"]):
				a = target
				break
		assert(not a.is_empty())
		var workstation: String = a["desk"]
		var person := desk.owner(workstation)
		var chair := s.workstation_slot(workstation,"trabalhar")
		assert(not chair.is_empty())
		person.pos = chair["pos"]
		person.slot = chair
		person.ocupado_chefe = false
		person.talking = false
		person.partner = null
		person.moving = false
		person.status = "presente"
		person.phase = "fazendo"
		person.act = DB.activities["trabalhar"]
		person.estado["simpatia"] = 80
		person.estado["respeito"] = 80
		person.estado["estresse"] = 20
		s.boss["pos"] = person.pos
		var locked := desk.pc.screen_snapshot(workstation)
		assert(locked["actor"] == person.id and locked["state"] == 2 and not locked.has("app"))
		assert(locked["label"].contains("Tela bloqueada"))
		focus.tick(0.3,desk,[a],g.rig)
		assert(focus._tag.visible and focus._tag.text == locked["label"])
		assert(desk.request(workstation).begins_with("Autorizado"))
		var working := desk.pc.screen_snapshot(workstation)
		assert(working["actor"] == person.id and working["state"] == 3 and working["app"] == "Projetos")
		focus.tick(0.3,desk,[a],g.rig)
		assert(focus._tag.text == working["label"])
		person.act = DB.activities["enrolar"]
		var switched := desk.pc.screen_snapshot(workstation)
		assert(switched["actor"] == person.id and switched["state"] == 1 and not switched.has("app"))
		person.status = "fora"
		assert(desk.pc.screen_snapshot(workstation)["label"] == "Estação desocupada")
		assert(not desk.access(workstation))
		s.boss["pos"] = Vector3(-100,0,-100)
		focus.tick(0.3,desk,[a],g.rig)
		assert(not focus._tag.visible and focus.get_child_count() == 1)
		var shader: Shader = load("res://assets/shaders/office_display.gdshader")
		var uniforms: Array = shader.get_shader_uniform_list()
		assert(uniforms.any(func(u: Dictionary) -> bool: return u["name"] == "focus_status"))
		s.boss["pos"] = s.layout.slot_of_owner(DeskInteractions.OWN_DESK,"chefe")["pos"]
		g._open_desk(DeskInteractions.OWN_DESK)
		assert(g._desk_overlay != null)
		for tab: String in ["Agenda","Projetos","Mensagens","Chamados","Bloco de notas"]:
			g._desk_overlay._tab = tab
			g._desk_overlay._refresh()
			assert(g._desk_overlay._body.get_child_count() >= 2)
		g._desk_overlay._finish()
		assert(g._desk_overlay == null)
		print("SCREEN_PASS ",cid," foco único, bloqueio, permissão, troca/saída do NPC e cinco superfícies de UI")
		g.free()
	get_tree().quit()
