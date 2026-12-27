extends CanvasLayer
## O convite vem da simulação. A visita só confirma uma escolha, mesmo se o
## jogador usar Esc enquanto a resposta e a despedida ainda estão na tela.
signal finished

const Room := preload("res://scripts/story/dinner_room.gd")
const Serving := preload("res://scripts/actors/meal_props.gd")
const UI := preload("res://scripts/ui/office_theme.gd")
const GOLD := Color("ffcb79")
const INK := Color("10252af7")
var sim: OfficeSim
var view: SubViewport
var camera: Camera3D
var room: Room
var actors := {}
var invitation: Dictionary
var data: Dictionary
var _service: RefCounted
var _scene: Control
var _speaker: Label
var _line: Label
var _next: Button
var _leave: Button
var _options: HBoxContainer
var _dialogue: VBoxContainer
var _beats := []
var _step := 0
var _clock := 0.0
var _elapsed := 0.0
var _duration := 0.0
var _eaten := 0.0
var _choice := -1
var _closed := false
var _deciding := false
var _host: Employee


func _source() -> RefCounted:
	return sim.ai.dinner


func _location() -> Room:
	data = DB._read("story/dinner.json", {})
	return Room.new()


func begin(office: OfficeSim) -> void:
	if sim != null or _closed:
		return
	sim = office
	layer = 33
	_service = _source()
	invitation = _service.invitation
	if not sim.day_over or invitation.get("state") != "accepted" or not _service.available():
		_close()
		return
	_host = _service.host()
	_scene = Control.new()
	view = SubViewport.new()
	camera = Camera3D.new()
	_scene.theme = UI.create()
	_scene.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scene)
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.world_3d = World3D.new()
	# Não renderiza uma textura maior que a janela da partida.
	var width := clampi(get_window().size.x,960,1680)
	view.size = Vector2i(width,roundi(width*9.0/16.0))
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var screen := TextureRect.new()
	_scene.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	room = _location()
	view.add_child(room)
	room.build(_host, data.rooms[absi(hash(_host.id)) % data.rooms.size()])
	view.add_child(camera)
	camera.near = 0.035
	camera.far = 16
	camera.current = true
	_actor("host", _host.aparencia, _host.id, _host.nome, _host.sexo, _host.idade)
	var look: Dictionary = sim.boss.aparencia
	_actor("boss", look, "boss", str(look.get("nome","Chefe")), sim.boss.sexo, int(look.get("idade",40)))
	_beats = _opening_lines()
	_interface()
	_show()
	_process(0)


func _opening_lines() -> Array:
	var jokes: Array = data.reply[sim.company.id]
	var visits := int(_host.mente.personal.dinner.get("visits",0))
	return [
		["host", "wide", invitation.welcome, "feliz"],
		["boss", "boss", str(data.thanks).format({"name":_host.apelido}), "feliz"],
		["host", "host", jokes[(absi(hash(_host.id))+visits) % jokes.size()], "entusiasmado"]
	]


func _actor(role: String, original: Dictionary, id: String, full_name: String, sex: String, age: int) -> void:
	var node := Node3D.new()
	node.name = role
	room.add_child(node)
	node.position.z = Room.DIST if role == "boss" else -Room.DIST
	node.rotation.y = PI if role == "boss" else 0.0
	var body: Node3D
	# A pele e as malhas já montadas são reaproveitadas, sem mover o Worker
	# da empresa. O esqueleto e os talheres desta cena são independentes.
	for w: Worker in get_tree().get_nodes_in_group("work_day_workers"):
		if w.sim != sim or not w.ready_body() or w.is_boss != (role == "boss"):
			continue
		if w.is_boss or (w.emp != null and w.emp.id == id):
			body = w.body.duplicate(0)
			(body.get_node("esqueleto") as Skeleton3D).reset_bone_poses()
			break
	if body == null:
		var appearance := original.duplicate(true)
		appearance.merge({"nome":full_name,"idade":age,"sexo":sex}, true)
		body = HumanBuilder.instantiate(appearance)
	node.add_child(body)
	body.transform = Transform3D.IDENTITY
	body.visible = true
	var anim := HumanAnimator.new()
	anim.setup(body.get_node("esqueleto"),body.get_meta("j"), absi(hash(id)))
	anim.seat_h = Room.SEAT
	anim.emo = NpcExpression.neutral()
	anim.meal.table_height = Room.TABLE + 0.002
	anim.meal.table_distance = 0.43
	anim.meal.dish = str(invitation.dish).to_lower()
	anim.snap_pose("comer")
	anim.pose_t = 1.15 if role == "boss" else 0.01
	anim.update(0.0)
	var props := Serving.new()
	props.sync(node, anim)
	actors[role] = {"id":id,"node":node,"anim":anim,"body":body,"face":NpcExpression.new(),"props":props,
		"height":anim.H*0.91+anim._cur_root.y}


func _label(parent: Control, label: Label, text: String, size: int, color: Color, font: Font = UI.FACE) -> Label:
	parent.add_child(label)
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.text = text
	return label


func _button(parent: Control, b: Button, text: String, cb: Callable) -> Button:
	parent.add_child(b)
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",23)
	return b


func _interface() -> void:
	_speaker = Label.new()
	_line = Label.new()
	_next = Button.new()
	_leave = Button.new()
	_options = HBoxContainer.new()
	_dialogue = VBoxContainer.new()
	var top := PanelContainer.new()
	_scene.add_child(top)
	top.position = Vector2(55,42)
	top.add_theme_stylebox_override("panel",UI.box(INK,3,Color.TRANSPARENT,23,14))
	var box := VBoxContainer.new()
	top.add_child(box)
	box.add_theme_constant_override("separation",1)
	_label(box,Label.new(),data.header,17,GOLD,UI.NUMBERS)
	_label(box,Label.new(),str(data.title).format({"name":_host.apelido}),39,UI.PAPER,UI.TITLE)
	_label(box,Label.new(),str(data.details).format(invitation),21,UI.SOFT)
	_button(_scene,_leave,data.skip,leave)
	_leave.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_leave.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_leave.offset_top = 42
	_leave.offset_right = -55
	_leave.offset_left = -334
	_leave.offset_bottom = 100
	var panel := PanelContainer.new()
	_scene.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 55
	panel.offset_right = -55
	panel.offset_bottom = -44
	panel.offset_top = -219
	var sheet := UI.box(INK,3,Color.TRANSPARENT,33,19)
	sheet.border_width_left = 6
	sheet.border_color = GOLD
	panel.add_theme_stylebox_override("panel",sheet)
	var row := HBoxContainer.new()
	panel.add_child(row)
	row.add_theme_constant_override("separation",40)
	row.add_child(_dialogue)
	_dialogue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_label(_dialogue,_speaker,"",30,GOLD,UI.TITLE)
	_label(_dialogue,_line,"",32,UI.PAPER)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(row,_next,data.advance,advance)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.custom_minimum_size = Vector2(224,61)
	UI.primary(_next)
	_dialogue.add_child(_options)
	_options.add_theme_constant_override("separation",15)
	for i in invitation.choices.size():
		var b := _button(_options,Button.new(),"%d     %s" % [i+1, invitation.choices[i]],choose.bind(i))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90,80)
	_options.hide()


func _show() -> void:
	_elapsed = 0
	_options.visible = _deciding
	_next.visible = not _deciding
	_line.visible = not _deciding
	if _deciding:
		_speaker.text = data.decision
		return
	var beat: Array = _beats[_step]
	_speaker.text = _host.apelido.to_upper() if beat[0] == "host" else str(data.you).to_upper()
	_line.text = beat[2]
	_duration = clampf(1.8+str(_line.text).length()/17.0,4.4,11.5)
	_next.text = data.finish if _choice >= 0 and _step == _beats.size()-1 else data.advance


func advance() -> void:
	if _closed or _deciding:
		return
	if _step+1 < _beats.size():
		_step += 1
	elif _choice == -1:
		_deciding = true
	else:
		_close()
		return
	_show()


func _commit(choice: int) -> String:
	_choice = choice
	return _service.complete(choice)


func choose(choice: int) -> void:
	if not _deciding or _closed or _choice != -1 or choice < 0 or choice >= invitation.choices.size():
		return
	var answer := _commit(choice)
	if answer.is_empty():
		_close()
		return
	var tone: String = invitation.tone
	_beats.append(["boss","boss",invitation.choices[choice],"concentrado"])
	_beats.append(["host","host",answer,{"boundary":"preocupado","warm":"feliz","calm":"confiante"}[tone]])
	_beats.append(["boss","wide",OfficeSim.gtext(data.farewell[tone],sim.boss_fem()),"concentrado" if tone=="boundary" else "feliz"])
	_leave.text = data.exit
	_deciding = false
	advance()


func _leave_early() -> void:
	_commit(0)


func leave() -> void:
	if _closed:
		return
	if _choice == -1:
		_leave_early()
	_close()


func _close() -> void:
	if _closed:
		return
	_closed = true
	hide()
	set_process(false)
	set_process_input(false)
	if is_instance_valid(view) and view.is_inside_tree():
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	finished.emit()


func _input(event: InputEvent) -> void:
	if _closed or sim == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE: leave()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: advance()
		KEY_1,KEY_2,KEY_3: choose(event.keycode-KEY_1)
		_: return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _closed or actors.size() != 2:
		return
	var dt := minf(delta,0.15)
	_clock += dt
	_elapsed += dt
	room.animate(_clock)
	var beat: Array = _beats[_step]
	var goal := 0.69 if _deciding else minf(1.0,0.18*(_step+1))
	_eaten = move_toward(_eaten,goal,dt/29.0)
	for role: String in actors:
		var actor: Dictionary = actors[role]
		var anim: HumanAnimator = actor.anim
		var speaking: bool = not _deciding and beat[0]==role and _elapsed<_duration-0.55 and anim.meal.lift<0.38 and anim.meal.chew<0.35
		var face: NpcExpression = actor.face
		face.forced = beat[3] if speaking else "concentrado"
		face.forced_intensity = 0.80 if speaking else 0.18
		face.update(null,0,dt)
		anim.emo = face.params
		anim.talking = speaking
		anim.social_speak = 0.56 if speaking else 0.0
		anim.social_listen = 0.24 if not speaking else 0.0
		anim.meal.progress = clampf(_eaten*(1.06 if role=="host" else 1.0),0,1)
		anim.look_pitch = -0.15 if speaking else -0.03
		anim.update(dt)
		actor.props.sync(actor.node,anim)
	# O último instante das boas-vindas mostra a mesa de perto antes
	# do contraplano. Uma pergunta sobre o prato retoma o detalhe.
	if _deciding:
		_shot("wide")
	elif (_step == 0 and _elapsed >= _duration-1.6) or (_choice == data.get("food_choice",0) and _step == 3 and _elapsed < 1.6):
		_shot("plate")
	else:
		_shot(beat[1])
	if not _deciding and _elapsed>=_duration:
		advance()


func _shot(kind: String) -> void:
	var t := smoothstep(0,5.2,_elapsed)
	var focus: Vector3
	if kind == "plate":
		camera.fov = 36.0
		camera.position = Vector3(0.68,1.39,0.14-0.12*t)
		focus = Vector3(-0.08,0.75,-0.18)
	elif kind == "wide":
		camera.fov = 35.5
		camera.position = Vector3(2.93-0.11*t,1.57,0.31-0.26*t)
		focus = Vector3(0,0.97,0)
	else:
		var side := -1.0 if kind == "host" else 1.0
		var y := float(actors[kind].height)
		camera.fov = 38.0
		camera.position = Vector3(0.77-0.055*t,y+0.14,-0.37*side)
		focus = Vector3(0,y-0.178,0.746*side)
	camera.look_at(focus)
