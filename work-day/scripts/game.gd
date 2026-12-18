extends Node
## O jogo: tela de escolha da empresa e do chefe, depois o escritório em 3D com a simulação
## rodando, a câmera, os corpos e o HUD. Clique numa pessoa para ver a ficha e agir; clique no
## chão para andar com o chefe.

const SPEEDS := [0.0, 1.0, 3.0, 8.0, 20.0]
const MIN_PER_SEC := 1.0 / 1.5      # em 1x, 1 minuto de jogo dura 1,5 s

var sim: OfficeSim
var builder: OfficeBuilder
var rig: CameraRig
var hud: Hud
var workers: Dictionary = {}        # id -> Worker
var boss_w: Worker
var speed := 1.0
var selected := ""
var _menu: Control
var _boss_sex := "m"
var _light_t := 0.0
var _lights_on := false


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
	help.text = "Clique em alguém para ver a ficha e agir · clique no chão para andar · botão direito gira · roda aproxima · WASD move a câmera · espaço pausa"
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
	sim.setup(company_id, _boss_sex)
	builder = OfficeBuilder.new()
	add_child(builder)
	var donos := {}
	for e in sim.staff:
		if e.mesa != "":
			donos[e.mesa] = e.desk_owner()
	builder.build(sim.layout, {"empresa_nome": sim.company.get("nome", ""), "andar": int(sim.layout.data.get("andar", 10)), "donos": donos})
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
	hud = Hud.new()
	add_child(hud)
	hud.bind(sim)
	hud.speed_changed.connect(func(i: int) -> void: speed = SPEEDS[i])
	hud.select_request.connect(_select)
	hud.action_request.connect(_act)
	hud.follow_request.connect(func(id: String) -> void:
		if workers.has(id):
			rig.follow = workers[id])
	hud.edit_request.connect(_open_person_editor)
	hud.boss_desk_request.connect(func() -> void: sim.boss_go_desk())
	hud.next_day_request.connect(func() -> void:
		sim.next_day()
		hud.set_speed(1))
	hud.event_choice.connect(func(i: int) -> void: sim.choose(i))
	sim.event_ready.connect(func(_e: Dictionary) -> void: pass)
	builder.set_daylight(sim.hour)


# ------------------------------------------------------------------ criador de NPCs

var _editor: NpcEditor
var _speed_before := 1


func _editor_layer() -> CanvasLayer:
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
	if e == null or _editor != null:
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
	hud.show_person(id)


func _act(id: String, action: String) -> void:
	var why := sim.boss_act(id, action)
	if why != "":
		sim._feed("Não deu: " + why, "info", id)


func _on_click(p: Vector2) -> void:
	if sim == null or hud.over_ui(p) or hud.modal_open():
		return
	var cam := rig.cam
	var best := ""
	var bd := 46.0
	for id: String in workers:
		var w: Worker = workers[id]
		if not w.visible:
			continue
		var c := w.global_position + Vector3(0, 1.0, 0)
		if cam.is_position_behind(c):
			continue
		var d := w.screen_point(cam).distance_to(p)
		if d < bd:
			bd = d
			best = id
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
	var cell := sim.layout.to_cell(hit)
	if sim.layout.nav.is_in_boundsv(cell):
		sim.boss_walk_to(hit)
		rig.follow = null
	_select("")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and hud != null:
		match (e as InputEventKey).keycode:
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
	var sp := speed if not hud.modal_open() and sim.pending_event.is_empty() else 0.0
	var dm := delta * sp * MIN_PER_SEC
	while dm > 0.0:
		var step := minf(dm, 0.5)
		sim.tick(step)
		dm -= step
	var anim_dt := delta * maxf(sp, 0.0001) if sp > 0.0 else delta * 0.35
	for w: Worker in workers.values():
		w.tick(anim_dt, delta)
	boss_w.tick(anim_dt, delta)
	_light_t -= delta
	if _light_t <= 0.0:
		_light_t = 1.0
		builder.set_daylight(sim.hour)
		var on := sim.hour > 17.3 or sim.hour < 7.8
		if on != _lights_on:
			_lights_on = on
			builder.set_lights_on(on)
