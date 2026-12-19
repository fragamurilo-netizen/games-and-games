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
var boss_w: Worker
var speed := 1.0
var selected := ""
var _menu: Control
var _boss_sex := "m"
var _light_t := 0.0
var _lights_on := false
var desk_state := DeskInteractions.new()
var desk_targets: Array = []
var screen_focus: DeskScreenFocus
var _desk_overlay: DeskOverlay
var _chat_overlay: OfficeChatOverlay
var _chat_speed := 1
var _desk_speed := 1
# estrutura: sala do chefe, RH, casa, corte de cena (scripts/sim/structure_bridge.gd)
var structure: StructureBridge
var structure_panel: StructurePanel
var structure_views: StructureViews
var scene_cut: SceneCut
var home: HomeSim
var home_screen: HomeScreen


func _ready() -> void:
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
	bm.pressed.connect(func() -> void: _boss_sex = "m"; bm.button_pressed = true; bf.button_pressed = false)
	bf.pressed.connect(func() -> void: _boss_sex = "f"; bf.button_pressed = true; bm.button_pressed = false)
	sx.add_child(bm)
	sx.add_child(bf)
	vb.add_child(sx)
	var cens := CheckButton.new()
	cens.text = "Censura com mosaico nos momentos íntimos"
	cens.button_pressed = GameOptions.censura()
	cens.toggled.connect(func(on: bool) -> void: GameOptions.set_value("censura", on))
	var cbox := HBoxContainer.new()
	cbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cbox.add_theme_constant_override("separation", 24)
	cbox.add_child(cens)
	# qualidade gráfica: baixa, média, alta, ultra (também muda no jogo com F8)
	var ql := Label.new()
	ql.text = "Gráficos:"
	cbox.add_child(ql)
	var qo := OptionButton.new()
	qo.name = "Qualidade"
	for id: String in GraphicsQuality.ORDER:
		qo.add_item(GraphicsQuality.label(id))
	qo.selected = GraphicsQuality.ORDER.find(GraphicsQuality.current_id())
	qo.item_selected.connect(func(i: int) -> void:
		GraphicsQuality.set_level(GraphicsQuality.ORDER[i])
		GraphicsQuality.apply(get_viewport(), builder))
	cbox.add_child(qo)
	vb.add_child(cbox)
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
		go.pressed.connect(func() -> void: _start(cid))
		cv.add_child(go)
		var ed := Button.new()
		ed.text = "Criar e editar funcionários"
		ed.pressed.connect(func() -> void: _open_cast_editor(cid))
		cv.add_child(ed)
		cards.add_child(p)
	var help := Label.new()
	help.text = "Clique em alguém para ver a ficha e agir · clique no chão para andar · botão direito gira · roda aproxima · WASD move a câmera · E usa mesa próxima · espaço pausa"
	help.add_theme_color_override("font_color", Color(0.6, 0.63, 0.68))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(help)
	# atalho para testes: -- --empresa=agencia começa direto
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			_start.call_deferred(a.substr(10))


func _start(company_id: String) -> void:
	if sim != null:
		return # já começou (o atalho de linha de comando e quem chamou direto)
	if _menu:
		_menu.get_parent().queue_free()
		_menu = null
	sim = OfficeSim.new()
	sim.setup(company_id, _boss_sex, 0, true)
	builder = OfficeBuilder.new()
	add_child(builder)
	var donos := {}
	for e in sim.staff:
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
	for e in sim.staff:
		var w := Worker.new()
		add_child(w)
		w.setup_employee(e, sim)
		w.position = e.pos
		workers[e.id] = w
	boss_w = Worker.new()
	add_child(boss_w)
	boss_w.setup_boss(sim)
	boss_w.position = sim.boss["pos"]
	rig.configure_player(boss_w, sim.layout)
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
	hud.boss_desk_request.connect(func() -> void: sim.boss_go_desk())
	hud.next_day_request.connect(_go_home)
	hud.event_choice.connect(func(i: int) -> void: sim.choose(i))
	sim.event_ready.connect(func(_e: Dictionary) -> void: pass)
	builder.set_daylight(sim.hour)
	GraphicsQuality.apply(get_viewport(), builder)
	_apply_npc_quality()
	_setup_structure()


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
	structure_panel.open_pc.connect(func() -> void: _open_desk(DeskInteractions.OWN_DESK))
	structure.hr.hired.connect(_spawn_worker)


func _spawn_worker(e: Employee) -> void:
	if workers.has(e.id):
		return
	var w := Worker.new()
	add_child(w)
	w.setup_employee(e, sim)
	w.position = e.pos
	workers[e.id] = w


func _go_home() -> void:
	## Fim do expediente: o relatório fecha e o jogador vai para casa; dormir e pegar o carro de
	## manhã começa o próximo dia no escritório.
	if home_screen != null and home_screen.visible:
		return
	hud.set_speed(0)
	if home == null:
		home = HomeSim.new()
		home.setup(_boss_sex, sim.rng.randi())
		Campanha.register("casa", home)
		home_screen = HomeScreen.new()
		add_child(home_screen)
		home_screen.bind(home, scene_cut)
		home_screen.done.connect(_back_to_work)
	home.arrive_home(maxf(sim.hour, 18.0) + 0.6, sim.day)
	Campanha.set_scene("casa")
	home_screen.visible = true
	home_screen.refresh()


func _back_to_work() -> void:
	home_screen.visible = false
	Campanha.set_scene("escritorio")
	sim.next_day()
	for e: Employee in structure.on_next_day():
		_spawn_worker(e)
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
	rig.subject = workers.get(id) if id != "" else null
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
	if is_instance_valid(lift) and lift.blocks_world():
		return
	if sim == null or hud.over_ui(p) or hud.modal_open() or _desk_overlay != null or _editor != null or _chat_overlay != null:
		return
	var cam := rig.cam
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
	if _desk_overlay != null or _editor != null or _chat_overlay != null:
		return
	if e is InputEventKey and e.pressed and not e.echo and hud != null:
		match (e as InputEventKey).keycode:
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
			KEY_F8:
				var nq := GraphicsQuality.next_id(GraphicsQuality.current_id())
				GraphicsQuality.set_level(nq)
				GraphicsQuality.apply(get_viewport(), builder)
				_apply_npc_quality()
				sim._feed("Gráficos: " + GraphicsQuality.label(nq))
			KEY_SPACE:
				hud.set_speed(0 if speed > 0.0 else 1)
			KEY_1, KEY_2, KEY_3, KEY_4:
				hud.set_speed((e as InputEventKey).keycode - KEY_1 + 1)
			KEY_ESCAPE:
				_select("")
				rig.follow = null


func _process(delta: float) -> void:
	if sim == null:
		return
	var world_blocked := hud.modal_open() or (home_screen != null and home_screen.visible) or _editor != null or _desk_overlay != null or _chat_overlay != null or not sim.pending_event.is_empty()
	var sp := speed if not world_blocked else 0.0
	lift.step(delta, world_blocked)
	rig.set_world_input_blocked(world_blocked or lift.blocks_world())
	rig.step_player_navigation(lift.active_navigation(), delta, sp > 0.0 or lift.is_offsite())
	var dm := delta * sp * MIN_PER_SEC
	while dm > 0.0:
		var step := minf(dm, 0.5)
		sim.tick(step)
		dm -= step
	if sp > 0.0:
		desk_state.tick()
		Campanha.pass_time(delta * sp * MIN_PER_SEC, HomeSim.rates())
	var anim_dt := delta * maxf(sp, 0.0001) if sp > 0.0 else delta * 0.35
	Worker.view_cam = get_viewport().get_camera_3d()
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
