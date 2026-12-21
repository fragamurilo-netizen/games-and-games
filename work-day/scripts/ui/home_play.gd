extends Control
## Visão livre da casa. A planta e a agenda continuam acessíveis pelo Tab.
const UI := preload("res://scripts/ui/office_theme.gd")
var panel: CanvasLayer
var home: HomeSim
var view: SubViewportContainer
var dock: Control
var _header := Label.new()
var _prompt := Label.new()
var _message := Label.new()
var _menu := PanelContainer.new()
var _choices := VBoxContainer.new()
var _fade := 0.0
var _resume := false
var _saved_pos := Vector3.INF
var _saved_log := -1
var _saved_day := -1
var _mouse := false


func setup(host: CanvasLayer) -> void:
	panel = host
	view = host.view
	home = host.home
	dock = view.get_parent()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.create()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.position = Vector2(28,26)
	_stamp(_header,UI.GOLD,26)
	_stamp(_prompt,UI.PAPER,22)
	_stamp(_message,UI.MINT,24)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.clip_text = true
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.hide()
	resized.connect(_position_message)
	var keys := Label.new()
	_stamp(keys,UI.SOFT,19)
	keys.text = "WASD  Andar     Shift  Correr     V  Câmera     Tab  Casa"
	keys.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	keys.position += Vector2(-28,26)
	add_child(_menu)
	_menu.add_theme_stylebox_override("panel", UI.housing(22,18))
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size.x = 510
	_menu.position.x -= 34
	_menu.hide()
	var scroll := ScrollContainer.new()
	_menu.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", 9)
	scroll.add_child(_choices)
	var ret: Button = panel._button(dock.get_child(0), "Tab   Voltar a pé", resume)
	UI.primary(ret)
	view.drive_finished.connect(_finish_drive)
	hide()


func _stamp(label: Label, color: Color, px: int) -> void:
	add_child(label)
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_override("font",UI.FACE)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_stylebox_override("normal",UI.housing(18,10))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _capture(value: bool) -> void:
	if value:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse = value


func _place_view(parent: Control, index: int) -> void:
	view.moving_view = true
	view.reparent(parent,false)
	parent.move_child(view,index)
	view.moving_view = false


func start(first: bool) -> void:
	_resume = true
	view.walk.first = first
	view.walk.reset()
	if is_instance_valid(view.car):
		view.car.depart(0.0)
	_saved_pos = Vector3.INF
	resume()
	tell("Chegou em casa. Use E perto de alguém ou de um objeto.")


func resume() -> void:
	if not _resume or visible:
		return
	_place_view(self,0)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel._bg.hide()
	show()
	if _saved_pos.is_finite() and _saved_day == home.day and _saved_log == home.log.size():
		view._actors.boss.node.position = _saved_pos
	else:
		view.update_scene(true)
		view.walk.reset()
	view.set_walk(true,view.walk.first)
	_close()
	_capture(true)


func planner() -> void:
	_close()
	_capture(false)
	view.walk.release(view._actors.boss.node)
	_saved_pos = view._actors.boss.node.position
	_saved_log = home.log.size()
	_saved_day = home.day
	view.set_walk(false)
	_place_view(dock,1)
	view.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hide()
	panel._bg.show()
	panel.refresh()


func stop() -> void:
	if visible:
		planner()
	_resume = false
	_capture(false)


func _exit_tree() -> void:
	_capture(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _mouse:
		_capture(false)


func _input(event: InputEvent) -> void:
	if not _resume or not panel.visible or (panel.cut != null and panel.cut.busy) or view.driving:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB or (not visible and event.keycode == KEY_ESCAPE):
			if visible:
				if view.walk.action != "banho":
					planner()
			else:
				resume()
			get_viewport().set_input_as_handled()
			return
		if not visible:
			return
		if event.keycode in [KEY_ESCAPE, KEY_E, KEY_V]:
			if _menu.visible:
				_close()
			elif view.walk.action == "banho":
				if event.keycode == KEY_ESCAPE:
					view.walk.action_time = 0.0
			elif event.keycode == KEY_V:
				view.walk.first = not view.walk.first
				view.walk.camera(view.eye, view._actors.boss, 0.0)
			elif event.keycode == KEY_E:
				_interact()
			else:
				planner()
			get_viewport().set_input_as_handled()
			return
	if not visible or _menu.visible or view.walk.action == "banho":
		return
	if event is InputEventMouseMotion and _mouse:
		view.walk.look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _mouse:
				_interact()
			else:
				_capture(true)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := 0.25 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.25
			view.walk.distance = clampf(view.walk.distance + step, 0.95, 3.8)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _open(title: String) -> void:
	StructurePanel._clear(_choices)
	_capture(false)
	view.walk.paused = true
	_menu.show()
	panel._label(_choices,title,34,UI.GOLD,UI.TITLE,true)


func _layout() -> void:
	panel._button(_choices,"Voltar    ·    Esc",_close)
	var rows := _choices.get_child_count()
	_menu.custom_minimum_size.y = minf(size.y-150, 36 + 58*rows)
	_menu.reset_size()
	_menu.position = Vector2(size.x-36-_menu.size.x,(size.y-_menu.size.y)*0.5)
	for btn in _choices.get_children():
		if btn is Button and not btn.disabled:
			btn.grab_focus()
			break


func _close() -> void:
	_menu.hide()
	view.walk.paused = false
	_capture(visible and _resume)


func _interact() -> void:
	var target: Dictionary = view.walk.target(view._actors)
	if target.is_empty():
		tell("Chegue mais perto e olhe para a pessoa ou o objeto.")
		return
	_open(target.label)
	match target.kind:
		"wait":
			panel._button(_choices,"Esperar o banheiro ficar livre",_wait)
		"family":
			var m := home.member(target.id)
			for topic: Dictionary in m.conversas:
				var why := "Precisa de mais afeto" if m.afeto < topic.get("precisa_afeto",0) else ""
				_choice(topic,_talk.bind(target,topic.id),why)
		"object":
			for verb: Dictionary in home.objects.verbs(target.id):
				var reason: String = home.unavailable(verb) if verb.ok else verb.why
				_choice(verb,_use.bind(target,verb.id),reason)
	_layout()


func _choice(option: Dictionary, action: Callable, reason: String) -> void:
	var title := str(option.nome).replace(" (corte de cena)","").replace(" (corte de câmera)","")
	if option.get("min",0) > 0:
		title += "    ·    %d min" % option.min
	var b: Button = panel._button(_choices,title,action,reason)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not reason.is_empty():
		panel._label(_choices,reason,17,UI.RED,UI.FACE,true)


func _wait() -> void:
	_close()
	if home.wait_for_bathroom():
		tell("O banheiro está livre.")


func _talk(target: Dictionary, topic: String) -> void:
	_close()
	var result := home.talk(target.id, topic)
	if result.ok:
		view.walk.release(view._actors.boss.node)
		view.walk.action = "conversa"
		view.walk.action_time = 4.0
		view.walk.look_target = target.at
	tell(panel._msg if result.ok else result.why)


func _use(target: Dictionary, action: String, confirmed := false) -> void:
	if action == "dormir" and not confirmed:
		_open("Dormir até amanhã?")
		if not home.promises.is_empty():
			panel._label(_choices,"Combinados pendentes em casa    %d" % home.promises.size(),20,UI.PAPER)
		panel._button(_choices,"Confirmar descanso",_use.bind(target,action,true))
		_layout()
		return
	_close()
	panel._use(target.id,action)


func performed(result: Dictionary, action: String) -> void:
	if result.fim_do_dia:
		view.walk.reset()
		tell("Bom dia! O carro está na garagem.")
	elif action == "banho" or not result.cut:
		view.walk.perform(view._actors.boss.node,action)
		tell("%s    ·    %d min" % [result.name,result.minutes])


func _finish_drive() -> void:
	panel.done.emit()


func tell(text: String) -> void:
	_message.text = text
	_fade = 4.0 if text.length() < 75 else 6.7
	_position_message()
	_message.show()


func _position_message() -> void:
	# Medir com a largura definitiva desde o primeiro quadro. Uma largura
	# nula faz o rótulo crescer uma linha por letra e cobrir a casa.
	var body := _message.text
	var width := minf(UI.FACE.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x + 6.0, minf(814.0,size.x-116.0))
	var lines := UI.FACE.get_multiline_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,width,24)
	_message.size = Vector2(width+36,ceilf(lines.y*1.12)+20)
	_message.position = Vector2((size.x-_message.size.x)*0.5,size.y-155-_message.size.y)


func _process(dt: float) -> void:
	if not visible or not panel.visible:
		return
	var here: String = home.layout.room_at(view._actors.boss.node.position)
	_header.text = "%s     %s" % [home.clock_text(), home.layout.room_name(here)]
	_fade -= dt
	_message.visible = _fade > 0.0 and not _menu.visible and not view.driving
	_prompt.visible = not _menu.visible
	if view.driving:
		_prompt.text = "A caminho do trabalho"
	elif view.walk.action == "banho":
		_prompt.text = "Chuveiro    ·    Esc  Terminar"
	else:
		var target: Dictionary = view.walk.target(view._actors)
		_prompt.text = "E    " + str(target.label) if not target.is_empty() else ""
		_prompt.visible = not _menu.visible and not target.is_empty()
	_prompt.reset_size()
	_prompt.position = Vector2((size.x-_prompt.size.x)*0.5,size.y-104)
