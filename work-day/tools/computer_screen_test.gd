extends Node

const View = preload("res://scripts/computer/workstation.gd").View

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
		# A visão é da câmera. Somente os comandos dependem da posição
		# da chefia e do consentimento do funcionário.
		var cam: Camera3D = g.rig.cam
		cam.global_position = a.position + a.basis.z * 0.94
		cam.look_at(a.position)
		s.boss.pos = Vector3(-100,0,-100)
		var remote := desk.pc.screen_snapshot(workstation)
		assert(remote.actor == person.id and remote.frame.mode == View.PROJECT)
		assert(remote.app != "" and remote.label.contains(remote.app))
		assert(not desk.access(workstation) and not desk.pc.may_use(ComputerSystem.BOSS,workstation))
		focus.tick(0.3,desk,[a],g.rig)
		assert(focus._tag.visible and focus._tag.text == remote.label and focus.document(workstation) != null)
		assert(focus.document(workstation).frame == remote.frame)
		s.boss.pos = person.pos
		assert(not desk.access(workstation) and desk.pc.screen_snapshot(workstation) == remote)
		assert(desk.pc.read(ComputerSystem.BOSS, workstation,"projects").is_empty())
		assert(desk.request(workstation).begins_with("Autorizado"))
		assert(desk.pc.screen_snapshot(workstation) == remote)
		assert(not desk.pc.read(ComputerSystem.BOSS, workstation,"projects").is_empty())
		person.act = DB.activities.enrolar
		focus.tick(0.3,desk,[a],g.rig,false)
		assert(not focus._tag.visible and focus.document(workstation).frame.mode == View.BREAK)
		person.status = "fora"
		assert(desk.pc.screen_snapshot(workstation).label == "Estação desocupada")
		assert(not desk.access(workstation))
		focus.tick(0.3,desk,[a],g.rig)
		assert(not focus._tag.visible and focus.document(workstation) == null)
		assert(focus.get_child_count() == 1)
		var shader: Shader = load("res://scripts/computer/live_screen.gdshader")
		var uniforms: Array = shader.get_shader_uniform_list()
		assert(not uniforms.any(func(u: Dictionary) -> bool: return u.name == "authorized"))
		s.boss["pos"] = s.layout.slot_of_owner(DeskInteractions.OWN_DESK,"chefe")["pos"]
		g._open_desk(DeskInteractions.OWN_DESK)
		assert(g._desk_overlay != null)
		for tab: String in ["Agenda","Projetos","Mensagens","Chamados","Bloco de notas"]:
			g._desk_overlay._tab = tab
			g._desk_overlay._refresh()
			assert(g._desk_overlay._body.get_child_count() >= 2)
		g._desk_overlay._finish()
		assert(g._desk_overlay == null)
		print("SCREEN_PASS ",cid," câmera remota, acesso para operar, pausa, saída e cinco aplicativos")
		g.free()
	get_tree().quit()
