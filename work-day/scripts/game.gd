extends Node
## O jogo: tela de escolha da empresa e do chefe, depois o escritório em 3D com a simulação
## rodando, a câmera, os corpos e o HUD. Clique numa pessoa para ver a ficha e agir; clique no
## chão para andar com o chefe.

const HomeFlow := preload("res://scripts/home/home_reconstruction_flow.gd")
const SPEEDS := [0.0, 1.0, 3.0, 8.0, 20.0]
const MIN_PER_SEC := 1.0 / 1.5      # em 1x, 1 minuto de jogo dura 1,5 s

var sim: OfficeSim
var builder: OfficeBuilder
var rig: CameraRig
var lift: OfficeLift
var hud: Hud
var workers: Dictionary = {}        # id -> Worker
var boss_w: Worker
var speed := 1.0
var selected := ""
var _menu: Control
var _boss_sex := "m"
const CampaignReader = preload("res://scripts/sim/office_agency_checkpoint.gd")
var _campaign_buttons: Dictionary = {}
var _video_choice: OptionButton
var _view_note: Label
var _view_note_timer: Timer
const HrView = preload("res://scripts/ui/workplace_hr_view.gd")
var _rh_overlay: HrView
var _light_t := 0.0
var _lights_on := false
var desk_state := DeskInteractions.new()
var desk_targets: Array = []
var screen_focus: DeskScreenFocus
var _desk_overlay: DeskOverlay
var _chat_overlay: OfficeChatOverlay
var _chat_speed := 1
var _desk_speed := 1
var _home: HomeFlow
var _home_error := ""
const Departure = preload("res://scripts/ui/office_departure.gd")
var _departure: Departure
var _departure_retry := 0.0
var _home_enabled := true # desligado só na regressão isolada de operações, sem tocar um save com casa


func _ready() -> void:
	GraphicsQuality.load_preference()
	GraphicsQuality.apply(get_viewport())
	_make_view_notice()
	_show_menu()


# ------------------------------------------------------------------ menu

func _show_menu() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0.06, 0.07, 0.09)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(_menu)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.add_theme_constant_override("separation", 18)
	_menu.add_child(vb)
	var t := Label.new()
	t.text = "WORK DAY"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := Label.new()
	sub.text = "Você manda. Eles lembram.   (+18)"
	sub.add_theme_font_size_override("font_size", 20)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var sx := HBoxContainer.new()
	sx.alignment = BoxContainer.ALIGNMENT_CENTER
	var lb := Label.new()
	lb.text = "Você é:"
	sx.add_child(lb)
	var bm := Button.new()
	bm.text = "o chefe"
	bm.toggle_mode = true
	bm.button_pressed = true
	var bf := Button.new()
	bf.text = "a chefe"
	bf.toggle_mode = true
	bm.pressed.connect(func() -> void: _boss_sex = "m"; bm.button_pressed = true; bf.button_pressed = false; _refresh_campaign_labels())
	bf.pressed.connect(func() -> void: _boss_sex = "f"; bf.button_pressed = true; bm.button_pressed = false; _refresh_campaign_labels())
	sx.add_child(bm)
	sx.add_child(bf)
	vb.add_child(sx)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	vb.add_child(cards)
	for c: Dictionary in DB.companies.values():
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(340, 300)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.13, 0.17)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		p.add_theme_stylebox_override("panel", sb)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		p.add_child(cv)
		var n := Label.new()
		n.text = str(c["nome"])
		n.add_theme_font_size_override("font_size", 22)
		n.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(n)
		var ty := Label.new()
		ty.text = "%s · %d pessoas" % [c["tipo"], int(c["total_funcionarios"])]
		ty.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
		cv.add_child(ty)
		var rs := Label.new()
		rs.text = str(c["resumo"])
		rs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(rs)
		var go := Button.new()
		go.text = "Assumir esta empresa"
		var cid := str(c["id"])
		go.name = "Campanha_" + cid
		_campaign_buttons[cid] = go
		go.pressed.connect(func() -> void: _start(cid))
		cv.add_child(go)
		var ed := Button.new()
		ed.text = "Criar e editar funcionários"
		ed.pressed.connect(func() -> void: _open_cast_editor(cid))
		cv.add_child(ed)
		cards.add_child(p)
	var help := Label.new()
	help.text = "Clique em alguém para ver a ficha e agir · clique no chão para andar · botão direito gira · roda aproxima · WASD move a câmera · E usa mesa · H abre RH · C/O câmeras · espaço pausa"
	help.add_theme_color_override("font_color", Color(0.6, 0.63, 0.68))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(help)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	var g := Label.new()
	g.text = "Gráficos  [F8]"
	row.add_child(g)
	_video_choice = OptionButton.new()
	for id in GraphicsQuality.ORDER:
		_video_choice.add_item(GraphicsQuality.label(id))
	_video_choice.select(GraphicsQuality.ORDER.find(GraphicsQuality.current_id()))
	_video_choice.item_selected.connect(func(i: int) -> void:
		_change_video(GraphicsQuality.ORDER[i]))
	row.add_child(_video_choice)
	_refresh_campaign_labels()
	# atalho para testes: -- --empresa=agencia começa direto
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			_start.call_deferred(a.substr(10))


func _make_view_notice() -> void:
	var notice_layer := CanvasLayer.new()
	notice_layer.layer = 34
	add_child(notice_layer)
	_view_note = Label.new()
	notice_layer.add_child(_view_note)
	_view_note.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_view_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_view_note.offset_top = 12
	_view_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view_note.add_theme_font_size_override("font_size", 22)
	_view_note.add_theme_constant_override("outline_size", 7)
	_view_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_note.hide()
	_view_note_timer = Timer.new()
	_view_note_timer.one_shot = true
	_view_note_timer.timeout.connect(func():
		if is_instance_valid(rig) and rig.is_show():
			_view_note.text = "Só visualização · C Cinema · O Observar · Esc voltar"
		else:
			_view_note.hide())
	notice_layer.add_child(_view_note_timer)


func _view_notice(value: String) -> void:
	_view_note.text = value
	_view_note.show()
	_view_note_timer.start(2.6)


func _change_video(id: String) -> void:
	if GraphicsQuality.select(id):
		GraphicsQuality.apply(get_viewport(), builder)
		if _domestic_visible() and is_instance_valid(_home._view):
			GraphicsQuality.apply(_home._view, null, true)
		_view_notice("Gráficos: " + GraphicsQuality.label(id))
	else:
		_view_notice("Não foi possível salvar essa preferência. Perfil anterior mantido.")
	if is_instance_valid(_video_choice):
		_video_choice.select(GraphicsQuality.ORDER.find(GraphicsQuality.current_id()))


func _input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or ev.keycode != KEY_F8:
		return
	if _desk_overlay != null or _chat_overlay != null or _editor != null or _rh_overlay != null:
		return
	if (is_instance_valid(hud) and hud.modal_open()) or (sim != null and not sim.pending_event.is_empty()):
		return
	if _domestic_visible() and (is_instance_valid(_home._broker) or _home._exit_pending or _home._switching_house):
		return
	_change_video(GraphicsQuality.next_id(GraphicsQuality.current_id()))
	get_viewport().set_input_as_handled()


func _may_show_office() -> bool:
	if not is_instance_valid(lift) or lift.is_offsite() or lift.blocks_world() or _departure != null or _domestic_visible():
		return false
	if sim.day_over or hud.modal_open() or not sim.pending_event.is_empty() or _desk_overlay != null or _chat_overlay != null or _editor != null:
		return false
	if (sim.boss["task"] as Dictionary).has("service") or _rh_overlay != null:
		return false
	var room := sim.layout.room_at(boss_w.global_position)
	return room == sim.layout.room_at(sim.boss.pos) and room in ["C","O","M","R","L","K"] and not OfficePerception._private_room(sim.layout, room)


func _camera_notice(mode: int) -> void:
	if mode in [CameraRig.Mode.CINEMA, CameraRig.Mode.OBSERVAR]:
		hud.hide()
		_view_notice("Cinema · só visualização. Esc volta." if mode == CameraRig.Mode.CINEMA else "Observar o chefe · só visualização. Esc volta.")
	elif _departure == null and not _domestic_visible():
		hud.show()
		_view_note.hide()


func _refresh_campaign_labels() -> void:
	for cid: String in _campaign_buttons:
		var button: Button = _campaign_buttons[cid]
		var checkpoint := CampaignReader.new()
		var payload: Dictionary = checkpoint.open(cid, _boss_sex, true)
		button.tooltip_text = ""
		if checkpoint.load_issue:
			button.text = "Verificar campanha"
		elif payload.is_empty():
			button.text = "Assumir esta empresa"
		else:
			var domestic: Dictionary = payload.get("home", {})
			var zone := "Escritório"
			if domestic.get("phase") in ["evening", "morning_ready"]:
				zone = "Casa"
			elif payload.phase == "closed":
				zone = str({"office":"Escritório", "lobby":"Portaria", "street":"Rua", "parking":"Estacionamento"}.get(
					payload.get("commute", ""), "Fim do expediente"))
			button.text = "Continuar campanha"
			button.tooltip_text = "Dia %d · %s" % [int(payload.day), zone]


func _start(company_id: String) -> void:
	if sim != null:
		return # já começou (o atalho de linha de comando e quem chamou direto)
	if _menu:
		_menu.get_parent().queue_free()
		_menu = null
	_campaign_buttons.clear()
	sim = OfficeSim.new()
	sim.setup(company_id, _boss_sex, 0, true, true)
	builder = OfficeBuilder.new()
	add_child(builder)
	var donos := {}
	for e in sim.staff:
		if not e.gone() and e.mesa != "":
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
	for e in sim.staff:
		if e.gone(): continue
		var w := Worker.new()
		add_child(w)
		w.setup_employee(e, sim)
		w.position = e.pos
		workers[e.id] = w
	sim.hr.hired.connect(_add_hired_worker)
	boss_w = Worker.new()
	add_child(boss_w)
	boss_w.setup_boss(sim)
	boss_w.position = sim.boss["pos"]
	rig.configure_player(boss_w, sim.layout)
	Worker.view_cam = rig.cam
	GraphicsQuality.apply(get_viewport(), builder)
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
	rig.bind_show_policy(_may_show_office)
	rig.mode_changed.connect(_camera_notice)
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
	hud.boss_desk_request.connect(func() -> void: sim.boss_go_desk())
	hud.hr_request.connect(_open_hr)
	hud.next_day_request.connect(_advance_from_report)
	hud.event_choice.connect(func(i: int) -> void:
		sim.choose(i)
		if sim.day_over and sim.pending_event.is_empty(): sim.save_agency_boundary("closed"))
	sim.event_ready.connect(func(_e: Dictionary) -> void: pass)
	_prepare_home()
	if sim.day_over and not _domestic_visible() and _departure == null:
		hud.show_report(sim.report, _home_error)
	elif not _home_error.is_empty():
		hud.show_checkpoint_block(_home_error)
	builder.set_daylight(sim.hour)


# ------------------------------------------------------------------ saída e retorno do expediente

func _add_hired_worker(e: Employee) -> void:
	if workers.has(e.id):
		return
	var w := Worker.new()
	add_child(w)
	w.setup_employee(e, sim)
	w.position = e.pos
	w.visible = false
	workers[e.id] = w


func _open_hr() -> void:
	if sim == null or sim.hr == null or sim.day_over or not sim.pending_event.is_empty() or lift.is_offsite() or lift.blocks_world() or rig.is_show() or hud.modal_open():
		return
	if (sim.boss["task"] as Dictionary).has("service"):
		_view_notice("Termine essa atividade antes de ir ao RH.")
		return
	var room := sim.hr.interview_room()
	var layout := sim.layout
	if layout.room_at(sim.boss.pos) != room:
		var here: Vector3 = sim.boss.pos
		var best := Vector3.INF
		var best_distance := INF
		var origin := layout.free_cell_near(layout.to_cell(here))
		for z in range(layout.nav.region.size.y):
			for x in range(layout.nav.region.size.x):
				var cell := Vector2i(x,z)
				var v := layout.cell_pos(cell)
				if layout.room_at(v) == room and not layout.nav.is_point_solid(cell) and v.distance_squared_to(here) < best_distance and not layout.nav.get_id_path(origin, cell).is_empty():
					best = v
					best_distance = v.distance_squared_to(here)
		if best != Vector3.INF:
			sim.boss_walk_to(best)
			_view_notice("A caminho do RH. Pressione H ao chegar.")
		else:
			_view_notice("Não há caminho a pé até o RH a partir daqui.")
		return
	_rh_overlay = HrView.new()
	add_child(_rh_overlay)
	_rh_overlay.closed.connect(_close_hr)
	_rh_overlay.start(sim.hr)


func _close_hr() -> void:
	if not is_instance_valid(_rh_overlay):
		return
	_rh_overlay.hide()
	_rh_overlay.queue_free()
	_rh_overlay = null


func _prepare_home() -> void:
	if sim.agency_checkpoint.load_issue:
		_home_error = "Não foi possível abrir o último marco válido desta empresa e deste perfil. Nenhum dado foi sobrescrito."
		return
	if not _home_enabled and sim.agency_checkpoint.home_snapshot.is_empty():
		return
	_home = HomeFlow.new()
	add_child(_home)
	hud.report_goes_home = true
	var looks: Dictionary = (sim.boss.get("aparencia", {}) as Dictionary).duplicate(true)
	looks["sexo"] = str(sim.boss.sexo)
	var result: Dictionary = _home.prepare_embedded(str(sim.company.id), str(sim.boss.sexo),
		sim.agency_checkpoint.campaign_id, looks, sim.agency_checkpoint.home_snapshot, _save_domestic)
	if not result.ok:
		_home_error = "O progresso de casa não corresponde a esta campanha. Nada foi alterado."
		return
	_home.morning_departure.connect(_return_from_home)
	if _home.resume():
		_hide_office_ui()
	elif sim.day_over and not sim.agency_checkpoint.commute_stage.is_empty():
		_begin_departure(true)
	elif not sim.day_over and not sim.agency_checkpoint.home_snapshot.is_empty():
		# Reabrir a manhã no mesmo ponto de chegada, não dentro de uma cabine antiga.
		lift.arrive_at_office_for_new_shift()


func _advance_from_report() -> void:
	if not sim.day_over or _domestic_visible() or _departure != null:
		return
	if not _home_error.is_empty():
		hud.show_report(sim.report, _home_error)
		return
	if not sim.pending_event.is_empty():
		hud.show_event(sim.pending_event)
		return
	if _home == null:
		sim.next_day()
		hud.set_speed(1)
		return
	var start := _departure_zone()
	if not sim.agency_checkpoint.store_commute(sim, start):
		hud.show_report(sim.report, "Não foi possível gravar a saída. O expediente não avançou.")
		return
	_begin_departure(false)


func _departure_zone() -> String:
	if lift.floor_id == OfficeLift.Stop.ESTACIONAMENTO:
		return "parking"
	if lift.floor_id == OfficeLift.Stop.PRIMEIRO:
		var z := float(lift.active_navigation().boss.pos.z)
		# Faixa de histerese na soleira: não grava repetidamente ao encostar na porta.
		return "street" if z >= 13.4 or (z > 11.25 and sim.agency_checkpoint.commute_stage == "street") else "lobby"
	return "office"


func _begin_departure(restoring: bool) -> void:
	sim.boss["task"] = {}
	sim.boss["moving"] = false
	sim.boss["sentado"] = false
	sim.boss["talking"] = false
	sim.boss["pose"] = "em_pe"
	rig.follow = null
	lift.closed_departure = true
	if restoring:
		match sim.agency_checkpoint.commute_stage:
			"street":
				lift.restore_offsite(OfficeLift.Stop.PRIMEIRO, true)
			"lobby":
				lift.restore_offsite(OfficeLift.Stop.PRIMEIRO, false)
			"parking":
				lift.restore_offsite(OfficeLift.Stop.ESTACIONAMENTO, false)
	hud.set_speed(0)
	hud.dismiss_report()
	hud.hide()
	_departure = Departure.new()
	add_child(_departure)
	_departure.go_home.connect(_take_trip_home)
	_departure.update_zone(_departure_zone(), _near_home_stop(), sim.clock_text())


func _near_home_stop() -> bool:
	return lift.floor_id == OfficeLift.Stop.PRIMEIRO and not lift.blocks_world() and boss_w.global_position.distance_to(OfficeLiftFloor.BUS_STOP) <= 1.0


func _take_trip_home() -> void:
	if _departure == null or _home == null or not sim.day_over or not sim.pending_event.is_empty() or not _near_home_stop():
		return
	var stipend := int(_home.state.catalog.get("daily_personal_income_cents", 0))
	var result := _home.enter_after_report(sim.day, roundi(sim.hour * 60.0), stipend)
	if result.ok:
		_departure.hide()
		_departure.queue_free()
		_departure = null
		_hide_office_ui()
	else:
		_departure.show_notice("Não foi possível salvar a chegada. Seu saldo não mudou; tente novamente.")


func _update_departure(delta: float) -> void:
	var zone := _departure_zone()
	_departure.update_zone(zone, _near_home_stop(), sim.clock_text())
	_departure_retry = maxf(0.0, _departure_retry - delta)
	if _departure_retry > 0.0 or lift.blocks_world() or zone == sim.agency_checkpoint.commute_stage:
		return
	if not sim.agency_checkpoint.store_commute(sim, zone):
		_departure.show_notice("Não foi possível gravar este ponto. O último marco foi mantido.")
		_departure_retry = 2.0


func _save_domestic(proposal: Dictionary) -> bool:
	return sim.agency_checkpoint.store_home(sim, proposal)


func _return_from_home(expected_day: int) -> void:
	if not _domestic_visible() or _home.state.snapshot.phase != "morning_ready" or int(_home.state.snapshot.day) + 1 != expected_day:
		return
	var fresh := sim.day_over and sim.day == expected_day - 1 and sim.pending_event.is_empty()
	if fresh:
		# O estado proposto de casa e a nova manhã só gravam juntos no ACK.
		sim.next_day(false)
	if sim.day_over or sim.day != expected_day:
		_home.release_departure("turno_inconsistente")
		return
	var saved := _home.office_checkpoint_ack(expected_day)
	if not saved.ok:
		# Janela fica em casa. Nova tentativa regrava a mesma manhã em memória;
		# se recarregar o processo, o último arquivo ainda está na noite válida.
		return
	lift.arrive_at_office_for_new_shift()
	rig.cam.make_current()
	hud.dismiss_report()
	hud.set_speed(1)
	hud.show()
	rig.set_world_input_blocked(false)


func _hide_office_ui() -> void:
	hud.dismiss_report()
	hud.hide()
	rig.set_world_input_blocked(true)
	rig.cam.clear_current(false)
	lift.suspend_interface()


func _domestic_visible() -> bool:
	return is_instance_valid(_home) and is_instance_valid(_home.world)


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
	if hud != null:
		hud.set_speed(_speed_before)


func _open_cast_editor(cid: String) -> void:
	if _editor != null:
		return
	_editor_layer()
	_editor.open_company(cid)


func _open_person_editor(id: String) -> void:
	var e: Employee = sim.by_id.get(id)
	if e == null or _editor != null or _desk_overlay != null or _chat_overlay != null:
		return
	_speed_before = hud.speed_i
	hud.set_speed(0)
	_editor_layer()
	_editor.saved.connect(func(d: Dictionary) -> void:
		e.apply_data(d)
		sim.agency_checkpoint.profile_edited(e)
		if workers.has(id):
			(workers[id] as Worker).rebuild()
		hud.show_person(id)
		_close_editor())
	_editor.open_person(str(sim.company.get("id", "")), e.to_data(), true)


func _select(id: String) -> void:
	if selected != "" and workers.has(selected):
		(workers[selected] as Worker).set_selected(false)
	selected = id
	if id != "" and workers.has(id):
		(workers[id] as Worker).set_selected(true)
	hud.show_person(id)


func _act(id: String, action: String) -> void:
	var why := sim.boss_act(id, action)
	if why != "":
		sim._feed("Não deu: " + why, "info", id)


func _open_chat(id: String) -> void:
	if sim == null or _chat_overlay != null or _desk_overlay != null or _editor != null or hud.modal_open() or lift.is_offsite() or lift.blocks_world():
		return
	var target: Employee = sim.by_id.get(id)
	if target == null or not desk_state.pc.talkable(id):
		sim._feed("Aproxime-se da pessoa em uma área comum do escritório.", "info", id)
		return
	_chat_speed = hud.speed_i
	hud.set_speed(0)
	rig.set_world_input_blocked(true)
	_chat_overlay = OfficeChatOverlay.new()
	add_child(_chat_overlay)
	_chat_overlay.closed.connect(_close_chat)
	_chat_overlay.open_chat(desk_state.pc,target)


func _close_chat() -> void:
	if _chat_overlay == null:
		return
	_chat_overlay.queue_free()
	_chat_overlay = null
	hud.set_speed(_chat_speed)


func _open_desk(desk: String, item := "") -> void:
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


func _on_click(p: Vector2) -> void:
	if _domestic_visible() or not _home_error.is_empty():
		return
	if is_instance_valid(rig) and rig.is_show():
		return
	if is_instance_valid(lift) and lift.blocks_world():
		return
	if sim == null or _rh_overlay != null or (_departure == null and hud.over_ui(p)) or hud.modal_open() or _desk_overlay != null or _editor != null or _chat_overlay != null:
		return
	var cam := rig.cam
	if _departure != null:
		if _departure.covers(p):
			return
		var origin := cam.project_ray_origin(p)
		var direction := cam.project_ray_normal(p)
		if direction.y < -0.001:
			var floor_hit := origin - direction * origin.y / direction.y
			if rig.interaction_visible(floor_hit + Vector3.UP * 0.08) and not lift.navigate_to(floor_hit) and not lift.is_offsite():
				var layout := sim.layout
				if floor_hit.x >= 0.0 and floor_hit.x < layout.W and floor_hit.z >= 0.0 and floor_hit.z < layout.D and not layout.nav.is_point_solid(layout.to_cell(floor_hit)):
					sim.boss_walk_to(floor_hit)
		return
	if is_instance_valid(lift) and lift.is_offsite():
		var origin := cam.project_ray_origin(p)
		var direction := cam.project_ray_normal(p)
		if direction.y < -0.001:
			var floor_hit := origin - direction * origin.y / direction.y
			if rig.interaction_visible(floor_hit + Vector3.UP * 0.08):
				lift.navigate_to(floor_hit)
		return
	var best := ""
	var bd := 46.0
	for id: String in workers:
		var w: Worker = workers[id]
		if not w.visible:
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
			sim.boss_walk_to(hit)
		return
	if rig.interaction_visible(hit + Vector3.UP * 0.08) and lift.navigate_to(hit):
		return
	var cell := sim.layout.to_cell(hit)
	if sim.layout.nav.is_in_boundsv(cell) and rig.interaction_visible(hit + Vector3.UP * 0.08):
		sim.boss_walk_to(hit)
		rig.follow = null
	_select("")


func _unhandled_input(e: InputEvent) -> void:
	if _domestic_visible() or not _home_error.is_empty():
		return
	if is_instance_valid(_rh_overlay):
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_H]:
			_close_hr()
			get_viewport().set_input_as_handled()
		return
	if _desk_overlay != null or _editor != null or _chat_overlay != null:
		return
	if e is InputEventKey and e.pressed and not e.echo and hud != null:
		if _departure != null:
			match (e as InputEventKey).keycode:
				KEY_E:
					_take_trip_home()
				KEY_L:
					lift.request_access()
				_:
					return
			get_viewport().set_input_as_handled()
			return
		var key := (e as InputEventKey).keycode
		if key == KEY_C or key == KEY_O:
			var mode := CameraRig.Mode.CINEMA if key == KEY_C else CameraRig.Mode.OBSERVAR
			if rig.mode == mode:
				rig.leave_show()
			elif not rig.set_mode(mode):
				_view_notice("A câmera de exibição só funciona nas áreas de trabalho.")
			get_viewport().set_input_as_handled()
			return
		if rig.is_show():
			return
		match key:
			KEY_H:
				_open_hr()
				get_viewport().set_input_as_handled()
			KEY_E:
				if not hud.modal_open() and sim.pending_event.is_empty():
					var desk := _nearest_desk()
					if desk != "":
						_open_desk(desk)
						get_viewport().set_input_as_handled()
			KEY_L:
				if not hud.modal_open() and _desk_overlay == null and not is_instance_valid(_editor):
					if not (sim.boss["task"] as Dictionary).has("service"):
						lift.request_access()
					else:
						sim._feed("Saia da cabine ou pia antes de chamar o elevador.")
			KEY_SPACE:
				hud.set_speed(0 if speed > 0.0 else 1)
			KEY_1, KEY_2, KEY_3, KEY_4:
				hud.set_speed((e as InputEventKey).keycode - KEY_1 + 1)
			KEY_ESCAPE:
				_select("")
				rig.follow = null


func _process(delta: float) -> void:
	if sim == null or _domestic_visible() or not _home_error.is_empty():
		return
	if rig.is_show() and not _may_show_office():
		rig.leave_show()
	var world_blocked := hud.modal_open() or _rh_overlay != null or _editor != null or _desk_overlay != null or _chat_overlay != null or not sim.pending_event.is_empty()
	var sp := speed if not world_blocked else 0.0
	lift.step(delta, world_blocked)
	rig.set_world_input_blocked(world_blocked or lift.blocks_world())
	rig.step_player_navigation(lift.active_navigation(), delta, sp > 0.0 or lift.is_offsite() or _departure != null)
	if _departure != null:
		_update_departure(delta)
		boss_w.tick(delta, delta)
		return # Seu personagem anda, mas a produção, relógio e equipe não trabalham fora do turno.
	var dm := delta * sp * MIN_PER_SEC
	while dm > 0.0:
		var step := minf(dm, 0.5)
		sim.tick(step)
		dm -= step
	if sp > 0.0:
		desk_state.tick()
	var anim_dt := delta * maxf(sp, 0.0001) if sp > 0.0 else delta * 0.35
	if not lift.is_offsite():
		for w: Worker in workers.values():
			w.tick(anim_dt, delta)
	boss_w.tick(anim_dt, delta)
	if screen_focus != null:
		screen_focus.tick(delta, desk_state, desk_targets, rig)
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 1.0
		builder.set_daylight(sim.hour)
		var on := sim.hour > 17.3 or sim.hour < 7.8
		if on != _lights_on:
			_lights_on = on
			builder.set_lights_on(on)


func _exit_tree() -> void:
	# O fechamento do turno já gravou a memória. Não adiante o social se a manhã ainda não foi confirmada.
	if sim != null and not _domestic_visible() and _home_error.is_empty():
		sim.save_social()
