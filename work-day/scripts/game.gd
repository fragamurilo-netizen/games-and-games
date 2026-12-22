extends Node
## O jogo: tela de escolha da empresa e do chefe, depois o escritório em 3D com a simulação
## rodando, a câmera, os corpos e o HUD. Clique numa pessoa para ver a ficha e agir; clique no
## chão para andar com o chefe.

const SPEEDS := [0.0, 1.0, 3.0, 8.0, 20.0]
const MIN_PER_SEC := 1.0 / 1.5      # em 1x, 1 minuto de jogo dura 1,5 s

var sim: OfficeSim
var builder: OfficeBuilder
var rig: CameraRig
var lift: OfficeLift
var hud: Hud
var workers: Dictionary = {}        # id -> Worker
var _leaving: Array[String] = []
var boss_w: Worker
var speed := 1.0
var selected := ""
const CompanyMenu = preload("res://scripts/ui/company_menu.gd")
var _menu: CompanyMenu
const Profile := preload("res://scripts/sim/player_profile.gd")
var _boss_sex := Profile.preferred()
var _hint_t := 0.0
var _light_t := 0.0
var _lights_on := false
var desk_state := DeskInteractions.new()
var desk_targets: Array = []
var screen_focus: DeskScreenFocus
var _desk_overlay: DeskOverlay
var _chat_overlay: OfficeChatOverlay
var _chat_speed := 1
var _chat_walk := {}
var _desk_speed := 1
var _project_walk := ""
var work_signals: Control
# estrutura: sala do chefe, RH, casa, corte de cena (scripts/sim/structure_bridge.gd)
var structure: StructureBridge
var structure_panel: StructurePanel
var structure_views: StructureViews
var scene_cut: SceneCut
var home: HomeSim
var home_screen: HomeScreen
const Story = preload("res://scripts/story/story_player.gd")
var story: Story
var improv: CanvasLayer
var breaks: CanvasLayer
var agenda: CanvasLayer
var play: Control            # ações livres, metas e caos
var brawl: Control           # conflito em andamento e o que a chefia pode fazer
var peek: Control            # a tela que a chefia flagrou
var coach: Control           # tutorial, dicas e ajuda
var free_fx: Node3D
var dinner_visit: CanvasLayer
var _previous_view := false
const Team := preload("res://scripts/actors/incident_team.gd")
var incident_team: Team


func _ready() -> void:
	_show_menu()


# ------------------------------------------------------------------ menu

func _show_menu() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 18
	add_child(cl)
	_menu = CompanyMenu.new()
	cl.add_child(_menu)
	_menu.profile_changed.connect(func(sex: String) -> void: _boss_sex = sex)
	_menu.edit_requested.connect(_open_cast_editor)
	_menu.start_requested.connect(_enter_company)
	_menu.continue_requested.connect(_enter_company.bind(true))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			_start.call_deferred(a.substr(10))


func _enter_company(id: String, resume := false) -> void:
	if _menu == null or _menu.busy or _editor != null:
		return
	if DisplayServer.get_name() == "headless":
		_start(id, resume)
		return
	_menu.begin_loading(id)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	_start(id, resume)


func _finish_loading() -> void:
	_menu.get_parent().queue_free()
	_menu = null


func _start(company_id: String, resume := false) -> void:
	if sim != null:
		return # já começou (o atalho de linha de comando e quem chamou direto)
	if _menu and not _menu.busy:
		_finish_loading()
	sim = OfficeSim.new()
	sim.setup(company_id, _boss_sex, 0, true, Profile.load_look(_boss_sex), true)
	var saved := CampaignSave.load_for(company_id, _boss_sex) if resume else {}
	if not saved.is_empty():
		CampaignSave.restore(sim, saved)
	builder = OfficeBuilder.new()
	add_child(builder)
	var donos := {}
	for e in sim.active_staff():
		if e.mesa != "":
			donos[e.mesa] = e.desk_owner()
	builder.build(sim.layout, {"empresa_nome": sim.company.get("nome", ""), "andar": int(sim.layout.data.get("andar", 10)), "donos": donos, "desk_targets": desk_targets})
	desk_state.setup(sim, desk_targets, true)
	builder.bathroom_doors.bind(sim)
	rig = CameraRig.new()
	add_child(rig)
	rig.bounds = AABB(Vector3(-2, 0, -2), Vector3(sim.layout.W + 4, 3, sim.layout.D + 4))
	rig.look_at_point(sim.boss["pos"], 16.0)
	rig.snap()
	rig.clicked.connect(_on_click)
	for e in sim.active_staff():
		var w := Worker.new()
		add_child(w)
		w.objects = builder.objects
		w.setup_employee(e, sim)
		w.position = e.pos
		workers[e.id] = w
	boss_w = Worker.new()
	add_child(boss_w)
	boss_w.objects = builder.objects
	boss_w.setup_boss(sim)
	boss_w.position = sim.boss["pos"]
	rig.configure_player(boss_w, sim.layout)
	incident_team = Team.new()
	add_child(incident_team)
	lift = OfficeLift.new()
	add_child(lift)
	lift.bind(sim, builder, boss_w, rig)
	lift.floor_changed.connect(func(n: int) -> void:
		for employee: Worker in workers.values():
			employee.visible = n == OfficeLift.Stop.ESCRITORIO
			employee._display_ready = false)
	screen_focus = DeskScreenFocus.new()
	add_child(screen_focus)
	hud = Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.speed_changed.connect(func(i: int) -> void: speed = SPEEDS[i])
	hud.select_request.connect(_select)
	hud.action_request.connect(_act)
	hud.follow_request.connect(func(id: String) -> void:
		if workers.has(id) and not lift.is_offsite() and not lift.blocks_world():
			rig.set_mode(CameraRig.Mode.GERENCIAL)
			rig.follow = workers[id])
	hud.edit_request.connect(_open_person_editor)
	hud.desk_request.connect(_open_desk)
	hud.chat_request.connect(_open_chat)
	sim.chat_reached.connect(_open_chat)
	sim.ai.private_scene.connect(_private_scene)
	hud.boss_desk_request.connect(func() -> void: sim.boss_go_desk())
	hud.next_day_request.connect(_go_home)
	hud.event_choice.connect(func(i: int) -> void: sim.choose(i))
	# Acontecimento com escolha tira a chefia da frente do computador.
	sim.event_ready.connect(func(_e: Dictionary) -> void: _close_desk.call_deferred())
	builder.set_daylight(sim.hour)
	GraphicsQuality.apply(get_viewport(), builder)
	_apply_npc_quality()
	_setup_structure()
	story = Story.new()
	add_child(story)
	story.bind(self)
	improv = preload("res://scripts/ui/improv_panel.gd").new()
	add_child(improv)
	improv.bind(self)
	breaks = preload("res://scripts/ui/break_panel.gd").new()
	add_child(breaks)
	breaks.bind(self)
	hud.breaks = breaks
	agenda = preload("res://scripts/ui/social_agenda.gd").new()
	add_child(agenda)
	agenda.bind(self)
	hud.agenda = agenda
	free_fx = preload("res://scripts/actors/free_fx.gd").new()
	add_child(free_fx)
	free_fx.bind(self)
	play = preload("res://scripts/ui/play_panel.gd").new()
	play.bind(self)
	brawl = preload("res://scripts/ui/brawl_panel.gd").new()
	brawl.bind(self)
	peek = preload("res://scripts/ui/screen_panel.gd").new()
	peek.bind(self)
	coach = preload("res://scripts/ui/coach.gd").new()
	coach.bind(self)
	hud.play = play
	hud.coach = coach
	work_signals = preload("res://scripts/ui/work_signals.gd").new()
	work_signals.bind(self)
	hud.project_request.connect(_projects)
	if not saved.is_empty():
		_resume_campaign(saved)


## O marco da manhã abre o expediente; o da noite volta para casa, de onde o dia seguinte começa.
func _resume_campaign(saved: Dictionary) -> void:
	hud.roster_changed()
	if saved.systems.get("sistemas", {}).has("casa"):
		_open_home()
	Campanha.restore(saved.systems)
	if sim.day_over:
		_arrive_home(0.0, saved.systems.get("sistemas", {}).has("casa"))
	else:
		sim._feed("Campanha retomada no dia %d." % sim.day)


func _save_campaign(phase: String) -> void:
	if not CampaignSave.store(sim, phase):
		sim._feed("Não deu para gravar a campanha. O último marco continua valendo.", "ruim")


# ------------------------------------------------------------------ estrutura: sala, RH, casa

func _setup_structure() -> void:
	structure = StructureBridge.new()
	structure.setup(sim)
	scene_cut = SceneCut.new()
	add_child(scene_cut)
	structure_views = StructureViews.new()
	add_child(structure_views)
	structure_views.bind(structure.objects, sim.layout.height)
	structure_panel = StructurePanel.new()
	add_child(structure_panel)
	structure_panel.bind(structure, scene_cut)
	hud.bind_management(structure_panel)
	structure_panel.open_pc.connect(func() -> void: _open_desk(DeskInteractions.OWN_DESK))
	structure.hr.hired.connect(_spawn_worker)
	sim.staff_left.connect(_on_staff_left)


func _spawn_worker(e: Employee) -> void:
	if workers.has(e.id):
		return
	var w := Worker.new()
	add_child(w)
	w.objects = builder.objects
	w.setup_employee(e, sim)
	w.position = e.pos
	w.visible = e.present() and not lift.is_offsite()
	workers[e.id] = w
	_refresh_desk(e.mesa, true)
	hud.roster_changed()


func _refresh_desk(desk: String, changed_owner: bool) -> void:
	if desk.is_empty():
		return
	var owner_now := desk_state.owner(desk)
	builder.set_desk_owner(desk, owner_now.desk_owner() if owner_now else {})
	desk_state.refresh_items(desk, desk_targets, changed_owner)
	if changed_owner:
		screen_focus.clear()
		if _desk_overlay and _desk_overlay._desk == desk:
			_desk_overlay._finish()


func _on_staff_left(id: String) -> void:
	var e: Employee = sim.by_id[id]
	if selected == id:
		_select("")
	if rig.follow == workers.get(id):
		rig.follow = null
	_refresh_desk(e.mesa, true)
	hud.roster_changed()
	if workers.has(id) and not id in _leaving:
		_leaving.append(id)
	_finish_departures()


func _finish_departures() -> void:
	for i in range(_leaving.size() - 1, -1, -1):
		var id := _leaving[i]
		var w: Worker = workers[id]
		if w.emp.moving and not sim.day_over:
			continue
		_leaving.remove_at(i)
		workers.erase(id)
		w.hide()
		w.queue_free()


func _go_home() -> void:
	## Fim do expediente: o relatório fecha e o jogador vai para casa; dormir e pegar o carro de
	## manhã começa o próximo dia no escritório.
	if home_screen != null and home_screen.visible:
		return
	hud.set_speed(0)
	if dinner_visit != null:
		return
	var dating := sim.bonds.dates.available()
	if dating or (sim.ai.dinner.available() and sim.ai.dinner.invitation.state == "accepted"):
		rig.set_world_input_blocked(true)
		_previous_view = get_viewport().disable_3d
		get_viewport().disable_3d = true
		dinner_visit = load("res://scripts/story/date_visit.gd" if dating else "res://scripts/story/dinner_visit.gd").new()
		add_child(dinner_visit)
		dinner_visit.finished.connect(_finish_dinner.bind(dating), CONNECT_ONE_SHOT)
		dinner_visit.begin(sim)
		return
	_arrive_home(0.0)


func _finish_dinner(dating: bool) -> void:
	get_viewport().disable_3d = _previous_view
	dinner_visit.queue_free()
	dinner_visit = null
	if dating and sim.bonds.dates.invitation.get("state") != "complete":
		_arrive_home(0.3)
		return
	Campanha.apply_effects({"fome": -0.55, "sede": -0.25, "energia": -0.06})
	_arrive_home(1.4)


func _open_home() -> void:
	if home != null:
		return
	home = HomeSim.new()
	home.setup(_boss_sex, sim.rng.randi())
	Campanha.register("casa", home)
	home_screen = HomeScreen.new()
	add_child(home_screen)
	home_screen.bind(home, scene_cut)
	home_screen.done.connect(_back_to_work)


func _arrive_home(extra: float, resumed := false) -> void:
	_open_home()
	# Retomando de casa, a noite já foi contada antes de gravar.
	if not resumed:
		home.after_work(sim)
		home.arrive_home(maxf(sim.hour, 18.0) + 0.6 + extra, sim.day)
		_save_campaign("noite")
	Campanha.set_scene("casa")
	rig.set_world_input_blocked(true)
	home_screen.visible = true
	home_screen.refresh()
	home_screen.play.start(rig.mode == CameraRig.Mode.PRIMEIRA)


func _back_to_work() -> void:
	home_screen.play.stop()
	home_screen.visible = false
	rig.set_world_input_blocked(false)
	Campanha.set_scene("escritorio")
	sim.next_day()
	structure.on_next_day() # hired cria cada corpo uma única vez
	_save_campaign("manha")
	hud.set_speed(1)


# ------------------------------------------------------------------ criador de NPCs

var _editor: NpcEditor
var _speed_before := 1


func _editor_layer() -> CanvasLayer:
	if rig != null:
		rig.set_world_input_blocked(true)
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	_editor = NpcEditor.new()
	cl.add_child(_editor)
	_editor.closed.connect(_close_editor)
	return cl


func _close_editor() -> void:
	if _editor == null:
		return
	_editor.get_parent().queue_free()
	_editor = null
	if _menu != null:
		_menu.resume()
	if hud != null:
		hud.set_speed(_speed_before)


func _open_cast_editor(cid: String) -> void:
	if _editor != null:
		return
	_menu.hide()
	_editor_layer()
	_editor.open_company(cid)


func _open_person_editor(id: String) -> void:
	if sim and (sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]):
		return
	var e: Employee = sim.by_id.get(id)
	if e == null or e.gone() or _editor != null or _desk_overlay != null or _chat_overlay != null:
		return
	_speed_before = hud.speed_i
	hud.set_speed(0)
	_editor_layer()
	_editor.saved.connect(func(d: Dictionary) -> void:
		e.apply_data(d)
		e.mente.erase("identity")
		sim.ai.personality(e)
		_refresh_desk(e.mesa, false)
		if workers.has(id):
			(workers[id] as Worker).rebuild()
		hud.show_person(id)
		_close_editor())
	_editor.open_person(str(sim.company.get("id", "")), e.to_data(), true)


func _select(id: String) -> void:
	if id != "" and (not workers.has(id) or workers[id].emp.gone()):
		return
	if selected != "" and workers.has(selected):
		(workers[selected] as Worker).set_selected(false)
	selected = id
	if id != "" and workers.has(id):
		(workers[id] as Worker).set_selected(true)
	rig.subject = workers.get(id) if id != "" else null
	hud.show_person(id)


func _act(id: String, action: String) -> void:
	if action == "office_visit":
		var why := sim.visit.start(id)
		if not why.is_empty():
			sim._feed(why, "info", id)
		else:
			_select("")
			hud.set_speed(1)
		return
	if not sim.visit.guest.is_empty():
		return
	if action.begins_with("confrontation/"):
		var reason := sim.confrontation.start(action.trim_prefix("confrontation/"), id)
		if reason != "":
			sim._feed(reason, "info", id)
			return
		hud.set_speed(1)
		rig.set_world_input_blocked(false)
		_select("")
		rig.frame_group(sim.boss.pos)
		rig.follow = boss_w
		return
	if sim.response.serving() or sim.boss.task.get("acao") in ["confrontation","break_time"]:
		sim._feed("Aguarde o fim da ocorrência.", "info", id)
		return
	if action == "demitir":
		structure_panel.open_dismissal(id)
		return
	var why := sim.boss_act(id, action)
	if why != "":
		sim._feed("Não deu: " + why, "info", id)


func _open_chat(id: String) -> void:
	if sim and (sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]):
		return
	if sim == null or _chat_overlay != null or _desk_overlay != null or _editor != null or hud.modal_open() or lift.is_offsite() or lift.blocks_world():
		return
	var target: Employee = sim.by_id.get(id)
	if target == null or target.talking or target.ocupado_chefe or not sim.boss.task.is_empty():
		sim._feed("Aguarde o fim da interação em andamento.", "info", id)
		return
	if not desk_state.pc.talkable(id) or (sim.boss.pos as Vector3).distance_to(target.pos) > (2.05 if target.doing("office_visit") else 1.8):
		if not sim.request_chat(target):
			sim._feed("A pessoa precisa estar disponível em uma área comum.", "info", id)
		elif hud.speed_i == 0:
			sim._feed("Retome o expediente para chegar até " + target.apelido + ".", "info", id)
		return
	var to := target.pos - (sim.boss.pos as Vector3)
	sim.boss.yaw = atan2(to.x, to.z)
	if target.slot.is_empty() or target.moving:
		target.yaw = atan2(-to.x, -to.z)
	_chat_walk = {"id": id, "employee": target.moving, "boss": sim.boss.moving}
	if target.moving:
		target.moving = false
		target.pose = "em_pe_falando"
	if sim.boss.moving:
		sim.boss.moving = false
		sim.boss.pose = "em_pe_falando"
	_chat_speed = hud.speed_i
	hud.set_speed(0)
	rig.set_world_input_blocked(true)
	_chat_overlay = OfficeChatOverlay.new()
	add_child(_chat_overlay)
	_chat_overlay.closed.connect(_close_chat)
	_chat_overlay.open_chat(desk_state.pc,target)


## Beijo e momento reservado acontecem fora de quadro: a conversa fecha, a tela escurece, uma
## frase conta o que deu para perceber de fora e o expediente volta.
func _private_scene(id: String, place: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if e == null or scene_cut.busy:
		return
	_close_chat()
	var lines: Array = Heat.data.cenas["beijo" if place == "beijo" else "reservado"]
	scene_cut.play(str(lines[absi(hash(id + str(int(sim.abs_min)))) % lines.size()]).replace("{nome}", e.apelido), false, 2.6)


func _close_chat() -> void:
	if _chat_overlay == null:
		return
	var target: Employee = sim.by_id.get(_chat_walk.get("id", ""))
	if target != null and target.status == "presente" and not target.ocupado_chefe and target.phase == "indo" and _chat_walk.get("employee", false):
		target.moving = true
		target.pose = "andar"
	if sim.boss.task.is_empty() and _chat_walk.get("boss", false):
		sim.boss.moving = true
		sim.boss.pose = "andar"
	_chat_walk = {}
	_chat_overlay.queue_free()
	_chat_overlay = null
	hud.set_speed(_chat_speed)


func _projects(id := "") -> void:
	if sim == null or sim.day_over or _editor != null or _menu != null or hud.modal_open() or _chat_overlay != null or _desk_overlay != null or dinner_visit != null or story.active or lift.blocks_world() or sim.response.serving():
		return
	if lift.is_offsite():
		sim._feed("Volte ao escritório para abrir o quadro de projetos.")
		return
	if id == "":
		id = str(work_signals.priority)
	if id == "" or sim.project_by_id(id).is_empty():
		if sim.projects.is_empty():
			sim._feed("Não há projetos em andamento.")
			return
		id = sim.projects[0].id
		for p: Dictionary in sim.projects:
			if p.prazo_dia < sim.project_by_id(id).prazo_dia:
				id = p.id
	if not desk_state.access(DeskInteractions.OWN_DESK):
		var why := desk_state.approach(DeskInteractions.OWN_DESK)
		if why != "":
			sim._feed(why)
			return
		_project_walk = id
		sim.boss.task = {"project": id}
		if hud.speed_i == 0:
			hud.set_speed(1)
		return
	_open_desk(DeskInteractions.OWN_DESK)
	if _desk_overlay != null:
		_desk_overlay.open_projects(id)


func _open_desk(desk: String, item := "") -> void:
	if sim and (sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]):
		return
	if lift.is_offsite() or lift.blocks_world():
		return
	if sim == null or hud.modal_open() or _editor != null or _desk_overlay != null or _chat_overlay != null or not sim.pending_event.is_empty():
		return
	if not desk_state.has_desk(desk):
		sim._feed("Não há um computador associado a esta mesa.")
		return
	var items := PackedStringArray()
	for target: Dictionary in desk_targets:
		var name := str(target["item"])
		if target["desk"] == desk and name != "" and not items.has(name):
			items.append(name)
	_desk_speed = hud.speed_i
	hud.set_speed(0)
	rig.set_world_input_blocked(true)
	_desk_overlay = DeskOverlay.new()
	add_child(_desk_overlay)
	_desk_overlay.closed.connect(_close_desk)
	_desk_overlay.clock.connect(func(running: bool) -> void: hud.set_speed(1 if running else 0))
	_desk_overlay.open_desk(desk_state, desk, items, item)


func _close_desk() -> void:
	if _desk_overlay == null:
		return
	_desk_overlay.queue_free()
	_desk_overlay = null
	# Se a pessoa solicitou caminhar pela ficha enquanto pausado, conserva a pausa.
	hud.set_speed(_desk_speed)


func _nearest_desk() -> String:
	var p: Vector3 = sim.boss["pos"]
	var best := ""
	var distance := INF
	for target: Dictionary in desk_targets:
		var d := str(target["desk"])
		if target["item"] != "" or not desk_state.has_desk(d) or not desk_state.near(d):
			continue
		var at: Vector3 = target["position"]
		var dsq := p.distance_squared_to(Vector3(at.x, 0, at.z))
		if dsq < distance:
			distance = dsq
			best = d
	return best


func _use_object(index: int, point := Vector2.INF) -> void:
	if lift.is_offsite() or lift.blocks_world() or hud.modal_open() or not sim.pending_event.is_empty():
		return
	var item := builder.objects.targets[index]
	if item.spec.get("tipo") == "desk" and desk_state.has_desk(item.desk):
		_open_desk(item.desk)
		return
	var reason := builder.objects.use(sim, index, builder.objects.action(index, rig, point))
	if reason.is_empty():
		rig.follow = null
		_select("")
	else:
		sim._feed(reason)
	_hint_t = 0.0


func _object_hint(blocked: bool) -> void:
	var p := get_viewport().get_mouse_position()
	if blocked or lift.is_offsite() or lift.blocks_world():
		hud.show_action(lift.street_hint() if not blocked and lift.is_offsite() and not lift.blocks_world() else "")
		return
	var task: Dictionary = sim.boss.task
	if task.get("acao") == "break_time":
		hud.show_action(str(sim.breaks.data.hint).format({"name":sim.breaks.data.items[task.kind].name,"progress":roundi(task.progress*100)}))
		return
	if task.has("project"):
		hud.show_action("A caminho do computador    /    Esc  Cancelar")
		return
	if task.get("acao") == "office_visit":
		hud.show_action("A caminho da sala    /    Esc  Cancelar" if sim.visit.phase == "walking" else "")
		return
	if task.get("acao") == "confrontation" and not sim.confrontation.active.get("hit", false):
		hud.show_action("Confronto    |    Esc  Cancelar")
		return
	if sim.response.serving():
		var eta := ceili(float(sim.response.emergency.eta) - sim.abs_min)
		hud.show_action("Polícia no andar    /    Aguardando depoimentos" if eta <= 0 else "Polícia a caminho    /    %d min" % eta)
		return
	if hud.over_ui(p) or structure_panel.over(p):
		hud.show_action("")
		return
	if task.get("acao") == "improv" and sim.improv.active.is_empty():
		hud.show_action("A caminho do improviso    |    Esc  Cancelar")
		return
	if task.has("object_index"):
		var prefix := "A caminho  ·  " if sim.boss.moving else ""
		hud.show_action(prefix + task.label + "    |    Esc  Cancelar")
		return
	if not task.is_empty():
		hud.show_action("")
		return
	var index := builder.objects.pick(rig, p)
	if index == -1:
		index = builder.objects.nearby(sim.boss.pos)
	if index == -1:
		hud.show_action("")
		return
	var item := builder.objects.targets[index]
	var label: String = builder.objects.action(index, rig, p).acao
	if item.recipe == "air_conditioner":
		label += "   ·   %s   %d °C" % [sim.layout.room_name(item.room), roundi(sim.climate.temperature(item.room))]
	if item.spec.get("tipo") == "desk" and not desk_state.has_desk(item.desk):
		label = "Sentar na mesa livre"
	hud.show_action("E    " + label)


func _on_click(p: Vector2) -> void:
	if sim and (sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]):
		return
	if story and story.blocks_click(p):
		return
	if is_instance_valid(lift) and lift.blocks_world():
		return
	if sim == null or _menu != null or hud.over_ui(p) or structure_panel.over(p) or hud.modal_open() or _desk_overlay != null or _editor != null or _chat_overlay != null:
		return
	var cam := rig.cam
	if is_instance_valid(lift) and lift.is_offsite():
		if lift.street_click(p):
			return
		var origin := cam.project_ray_origin(p)
		var direction := cam.project_ray_normal(p)
		if direction.y < -0.001:
			var floor_hit := origin - direction * origin.y / direction.y
			if rig.interaction_visible(floor_hit + Vector3.UP * 0.08):
				lift.navigate_to(floor_hit, Input.is_key_pressed(KEY_SHIFT))
		return
	var delivery: String = work_signals.hit(p)
	if delivery != "":
		_projects(delivery)
		return
	var index := builder.objects.pick(rig, p)
	if index >= 0 and Input.is_key_pressed(KEY_SHIFT):
		_use_object(index, p)
		return
	var best := ""
	var bd := 46.0
	for id: String in workers:
		var w: Worker = workers[id]
		if not w.visible or w.emp.gone():
			continue
		var c := w.global_position + Vector3(0, 1.0, 0)
		if cam.is_position_behind(c) or not rig.interaction_visible(c):
			continue
		var d := w.screen_point(cam).distance_to(p)
		if d < bd:
			bd = d
			best = id
	var object_hit: Dictionary = {}
	var screen_dist := minf(bd * 0.72, 16.0)
	for target: Dictionary in desk_targets:
		var cp: Vector3 = target["position"]
		if cam.is_position_behind(cp) or not rig.interaction_visible(cp) or not desk_state.has_desk(target["desk"]):
			continue
		var dist := cam.unproject_position(cp).distance_to(p)
		if dist < screen_dist:
			screen_dist = dist
			object_hit = target
	if not object_hit.is_empty():
		_open_desk(object_hit["desk"], object_hit["item"])
		return
	if best != "":
		_select(best)
		return
	# O tapete preserva o clique para andar. E permite examiná-lo.
	if index >= 0 and builder.objects.targets[index].recipe != "tapete":
		_use_object(index, p)
		return
	# chão: o chefe anda até lá
	var from := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	if absf(dir.y) < 0.001:
		return
	var t := -from.y / dir.y
	if t <= 0.0:
		return
	var hit := from + dir * t
	if (sim.boss["task"] as Dictionary).has("service"):
		if rig.interaction_visible(hit + Vector3.UP * 0.08):
			sim.boss_walk_to(hit, Input.is_key_pressed(KEY_SHIFT))
		return
	if rig.interaction_visible(hit + Vector3.UP * 0.08) and lift.navigate_to(hit):
		return
	var cell := sim.layout.to_cell(hit)
	if sim.layout.nav.is_in_boundsv(cell) and rig.interaction_visible(hit + Vector3.UP * 0.08):
		sim.boss_walk_to(hit, Input.is_key_pressed(KEY_SHIFT))
		rig.follow = null
	_select("")


func _unhandled_input(e: InputEvent) -> void:
	if dinner_visit != null or (story and story.active):
		return
	if coach != null and coach.sheet.visible and e is InputEventKey and e.pressed and e.keycode in [KEY_F1, KEY_ESCAPE]:
		coach.toggle_help()
		get_viewport().set_input_as_handled()
		return
	if _menu != null or (hud != null and hud.modal_open()) or _desk_overlay != null or _editor != null or _chat_overlay != null or (home_screen != null and home_screen.visible):
		return
	if e is InputEventKey and e.pressed and not e.echo and hud != null:
		if (e as InputEventKey).keycode == KEY_F1:
			coach.toggle_help()
			get_viewport().set_input_as_handled()
			return
		if brawl.key((e as InputEventKey).keycode) or peek.key((e as InputEventKey).keycode) or play.key((e as InputEventKey).keycode):
			get_viewport().set_input_as_handled()
			return
		match (e as InputEventKey).keycode:
			KEY_E:
				if lift.is_offsite() and not lift.blocks_world() and lift.use_street():
					get_viewport().set_input_as_handled()
					return
				if sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]:
					return
				if not hud.modal_open() and sim.pending_event.is_empty() and not lift.is_offsite() and not lift.blocks_world():
					var p := get_viewport().get_mouse_position()
					var index := -1 if hud.over_ui(p) or structure_panel.over(p) else builder.objects.pick(rig, p)
					if index < 0:
						index = builder.objects.nearby(sim.boss.pos)
					if index >= 0:
						_use_object(index, p)
					else:
						var desk := _nearest_desk()
						if desk != "":
							_open_desk(desk)
					get_viewport().set_input_as_handled()
			KEY_T:
				if not lift.is_offsite() and not lift.blocks_world() and not agenda.page.visible:
					var result := sim.climate.remote(sim)
					if not result.is_empty():
						sim._feed(result)
					get_viewport().set_input_as_handled()
			KEY_L:
				if sim.response.serving() or not sim.visit.guest.is_empty() or sim.boss.task.get("acao") in ["confrontation","break_time"]:
					return
				if not hud.modal_open() and _desk_overlay == null and not is_instance_valid(_editor):
					if not (sim.boss["task"] as Dictionary).has("service"):
						lift.request_access()
					else:
						sim._feed("Saia da cabine ou pia antes de chamar o elevador.")
			KEY_X:
				breaks.open()
				get_viewport().set_input_as_handled()
			KEY_P:
				_projects()
				get_viewport().set_input_as_handled()
			KEY_F8:
				var nq := GraphicsQuality.next_id(GraphicsQuality.current_id())
				GraphicsQuality.set_level(nq)
				GraphicsQuality.apply(get_viewport(), builder)
				_apply_npc_quality()
				sim._feed("Gráficos: " + GraphicsQuality.label(nq))
			KEY_SPACE:
				hud.toggle_pause()
			KEY_1, KEY_2, KEY_3, KEY_4:
				hud.set_speed((e as InputEventKey).keycode - KEY_1 + 1)
			KEY_ESCAPE:
				sim.breaks.cancel()
				if sim.boss.task.has("project"):
					sim.boss.task = {}
					sim.boss.moving = false
					sim.boss.pose = "em_pe"
					_project_walk = ""
				if not sim.visit.guest.is_empty():
					sim.visit.finish()
				if sim.boss.task.get("acao") == "confrontation":
					sim.confrontation.cancel()
					_hint_t = 0.0
				if sim.boss.task.get("acao") == "improv" and sim.improv.active.is_empty():
					sim.boss_walk_to(sim.boss.pos)
					_hint_t = 0.0
				if sim.boss.task.has("object_index"):
					sim._boss_release_service()
					_hint_t = 0.0
				_select("")
				rig.follow = null


func _process(delta: float) -> void:
	if sim == null or (home_screen != null and home_screen.visible):
		return
	if _menu != null and _menu.busy:
		rig.set_world_input_blocked(true)
		var ready_count := 0
		for w: Worker in workers.values():
			w.tick(0.0, 0.0)
			ready_count += int(w.ready_body())
		boss_w.tick(0.0, 0.0)
		ready_count += int(boss_w.ready_body())
		_menu.update_progress(ready_count, workers.size() + 1)
		if ready_count == workers.size() + 1:
			_finish_loading()
		return
	if dinner_visit != null:
		return
	var world_blocked: bool = hud.modal_open() or (home_screen != null and home_screen.visible) or _editor != null or _desk_overlay != null or _chat_overlay != null or not sim.pending_event.is_empty()
	agenda.step(world_blocked)
	world_blocked = world_blocked or agenda.page.visible
	improv.step()
	if story and story.step(delta, world_blocked):
		screen_focus.clear()
		return
	var sp := speed if not world_blocked else 0.0
	lift.step(delta, world_blocked)
	rig.set_world_input_blocked(world_blocked or lift.blocks_world())
	rig.step_player_navigation(lift.active_navigation(), delta, (sp > 0.0 or lift.is_offsite()) and not sim.response.serving() and sim.visit.guest.is_empty() and sim.boss.task.get("acao") not in ["confrontation","break_time"])
	var dm := delta * sp * MIN_PER_SEC
	while dm > 0.0 and sim.visit.phase != "choose":
		var step := minf(dm, 0.5)
		sim.tick(step)
		dm -= step
	if _project_walk != "":
		if sim.day_over or sim.boss.task.get("project") != _project_walk:
			_project_walk = ""
		elif not world_blocked and not sim.boss.moving and sim.pending_event.is_empty():
			var project := _project_walk
			_project_walk = ""
			sim.boss.task = {}
			if desk_state.access(DeskInteractions.OWN_DESK):
				_projects(project)
			else:
				sim._feed("Não foi possível chegar ao computador.")
	if not _leaving.is_empty():
		_finish_departures()
	if sp > 0.0:
		desk_state.tick()
		Campanha.pass_time(delta * sp * MIN_PER_SEC, HomeSim.rates())
	var task: Dictionary = sim.boss.task
	if task.has("object_index") and task.service_stage == "using" and not task.has("opened"):
		if builder.objects.targets[task.object_index].recipe == "balcao_rh":
			structure_panel.open_hr()
			task.opened = true
	builder.objects.advance(sim, delta * sp)
	_hint_t -= delta
	if _hint_t <= 0.0:
		_hint_t = 0.09
		_object_hint(world_blocked)
	var anim_dt := delta * sp
	Worker.view_cam = get_viewport().get_camera_3d()
	incident_team.tick(sim, anim_dt, rig)
	if _chat_overlay != null:
		_chat_overlay.stage(self, delta)
	if not lift.is_offsite():
		for w: Worker in workers.values():
			w.tick(anim_dt if w.chat_performance.is_empty() else delta, delta)
	play.step(delta)
	brawl.step(delta)
	peek.step(delta)
	coach.step(delta)
	boss_w.tick(delta if lift.is_offsite() or not boss_w.chat_performance.is_empty() else anim_dt, delta)
	free_fx.sync(delta)
	rig.conversation.prepare(rig, self, world_blocked or lift.blocks_world() or lift.is_offsite())
	if _chat_overlay != null or rig.conversation.active:
		for w: Worker in workers.values() + [boss_w]:
			w._bubble.hide()
			w._ring.hide()
			w._tag.hide()
	elif not lift.is_offsite():
		Worker.arrange_speech(workers, boss_w)
	if screen_focus != null:
		if lift.is_offsite():
			screen_focus.clear()
		else:
			var show_tag := not rig.conversation.active and _chat_overlay == null and sim.improv.active.is_empty() and not sim.response.serving() and sim.confrontation.active.is_empty()
			screen_focus.tick(delta, desk_state, desk_targets, rig, show_tag)
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 1.0
		builder.set_daylight(sim.hour)
		# luz acesa no expediente e enquanto ainda tem gente; de dia ela fica mais fraca (graficos.json)
		var on := sim.hour > 7.0 and sim.hour < 21.5
		if on != _lights_on:
			_lights_on = on
			builder.set_lights_on(on)


func _exit_tree() -> void:
	if sim != null:
		sim.save_social()


## Distâncias de detalhe dos NPCs do nível de qualidade (rosto animado, animação que pula quadro).
func _apply_npc_quality() -> void:
	var q := GraphicsQuality.current()
	Worker.face_m = float(q.get("npc_rosto_m", 16.0))
	Worker.lod_m = q.get("npc_lod_m", [16.0, 26.0, 40.0, 60.0])
