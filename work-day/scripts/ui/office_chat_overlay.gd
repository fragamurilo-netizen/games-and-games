class_name OfficeChatOverlay
extends CanvasLayer

signal closed

const UI = preload("res://scripts/ui/office_theme.gd")

var _chat: OfficeGameChat
var _list: VBoxContainer
var _scroll: ScrollContainer
var _input_line: LineEdit
var _suggestions: VBoxContainer
var _before_focus: Control
var _ended := false
var _name := ""

var _panel: PanelContainer
var _turn_time := 0.0
var _turn_length := 0.0
var _hud: Hud
var _chief: Worker
var _peer: Worker
var _employee: Employee
var _data: Dictionary = DB._read("ia/chat_panel.json", {})
var _readings: Array[ProgressBar] = []
var _mood: Label
var _task: Label
var _delivery: Label
var _empty: Label
var _archive: Button
var _tabs := HBoxContainer.new()
var _entry := VBoxContainer.new()
var _submit: Button
var _tip: Label
var _back: Button
var _mode := 0
var _sent: Array[String] = []
var _index := 0
var _draft := ""
var _tone := "friendly"
var _opening := false
var _loading := true
var _stick := true
var _saved := ""
var _marks := {}
var _emo := ""            # emoção da última fala, para o rosto e para a etiqueta
var _antic := {}          # gesto em cena: {kind, start, dur}
var _reveal := {}         # fala aparecendo: {label, dots, wait, time}


func cover_fraction() -> float:
	var width := get_viewport().get_visible_rect().size.x
	return maxf(0.365, _panel.size.x / width)


## A simulação continua em pausa. Só os dois esqueletos em cena usam o
## relógio de leitura, sem mudar turnos, destino ou orientação da equipe.
func stage(game: Node, dt: float) -> void:
	if _hud == null:
		_hud = game.hud
		_chief = game.boss_w
		_peer = game.workers.get(_chat._target)
		_hud.hide()
	if not _ended and not _available():
		_end(true)
	if not is_instance_valid(_peer):
		return
	_turn_time += minf(dt, 0.1)
	var speaking := _turn_time < _turn_length
	var leading := not _opening and _turn_time < _turn_length * 0.4
	for w: Worker in [_chief, _peer]:
		var mark: Control = _marks.get(w.is_boss)
		if is_instance_valid(mark):
			mark.visible = speaking and w.is_boss == leading
			if mark.visible:
				mark.queue_redraw()
		var other: Worker = _peer if w.is_boss else _chief
		var delta := other.global_position - w.global_position
		w.chat_performance = {
			"other": "boss" if other.is_boss else other.emp.id, "position": other.global_position,
			"yaw": atan2(delta.x, delta.z), "kind": "chat", "mood": _tone if speaking else "neutral",
			"speaking": speaking and w.is_boss == leading,
			"elapsed": _turn_time / 1.5, "duration": maxf(_turn_time + 1.0, _turn_length) / 1.5,
			"role": "lead" if w.is_boss else "reply", "since": 0.0}
		var t: float = _turn_time - float(_antic.get("start", 0.0))
		if not _antic.is_empty() and t >= 0.0 and t < _antic.dur and (not w.is_boss or _antic.kind in _data.pair):
			w.chat_performance.antic = {"kind": _antic.kind, "time": t, "dur": _antic.dur, "style": 0, "at": other.global_position, "holding": "", "from": 0.0}
	if _peer.expr != null:
		var face: Array = _data.faces.get(_emo, []) if _turn_time >= float(_reveal.get("wait", 0.0)) * 0.5 else []
		_peer.expr.forced = str(face[0]) if not face.is_empty() else ""
		_peer.expr.forced_intensity = float(face[1]) if not face.is_empty() else 1.0


## A pessoa pensa por um instante ("..."), depois a fala aparece no ritmo de quem conversa.
func _process(dt: float) -> void:
	if _reveal.is_empty():
		return
	var line: Label = _reveal.label if is_instance_valid(_reveal.label) else null
	if line == null:
		_reveal = {}
		return
	_reveal.time += dt
	var t: float = _reveal.time - _reveal.wait
	var dots: Label = _reveal.dots
	if t < 0.0:
		dots.text = ".".repeat(1 + int(_reveal.time * 3.4) % 3)
		return
	dots.hide()
	line.show()
	line.visible_ratio = minf(1.0, t * 62.0 / maxf(1.0, line.text.length()))
	if line.visible_ratio >= 1.0:
		_finish_line()


func _finish_line() -> void:
	if _reveal.is_empty():
		return
	if is_instance_valid(_reveal.label):
		_reveal.label.visible_ratio = 1.0
		_reveal.label.show()
	if is_instance_valid(_reveal.dots):
		_reveal.dots.queue_free()
	for extra: Control in _reveal.get("after", []):
		if is_instance_valid(extra):
			extra.show()
	_reveal = {}
	if _stick:
		_to_bottom()


# A mesma alternância dos gestos acende o nome de quem está com a palavra.
func _pulse(mark: Control, tint: Color) -> void:
	for i in 6:
		var h := 3.0 + 13.0 * absf(sin(_turn_time * 8.0 + i * 0.79) * sin(_turn_time * 3.6 - i * 0.28))
		mark.draw_rect(Rect2(5*i, (mark.size.y-h)*0.5, 3.0, h),tint)


func _clear_stage() -> void:
	if is_instance_valid(_hud):
		_hud.show()
	for w: Worker in [_chief, _peer]:
		if is_instance_valid(w):
			w.chat_performance.clear()
			if w.expr != null:
				w.expr.forced = ""
	_hud = null
	_chief = null
	_peer = null


func _exit_tree() -> void:
	_clear_stage()


func open_chat(pc: ComputerSystem, employee: Employee) -> void:
	_before_focus = get_viewport().gui_get_focus_owner()
	_employee = employee
	_name = employee.apelido
	_chat = OfficeGameChat.new()
	_chat.setup(pc, employee.id)
	layer = 18
	var curtain := ColorRect.new()
	curtain.theme = UI.create()
	curtain.color = Color(0.02,0.04,0.045,0.035)
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	curtain.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.set_anchor_and_offset(SIDE_LEFT,0.635,0)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var skin := UI.box(UI.WELL,0,Color.TRANSPARENT,27,23)
	skin.border_width_left = 5
	skin.border_color = UI.GOLD
	skin.shadow_size = 18
	skin.shadow_color = Color(0,0,0,0.35)
	_panel.add_theme_stylebox_override("panel",skin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	_panel.add_child(body)
	_header(body,pc.sim)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",15)
	_list.alignment = BoxContainer.ALIGNMENT_END
	_scroll.add_child(_list)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll)
	_composer(body)
	_history()
	_status()
	_refresh_suggestions()
	_loading = false
	_input_line.grab_focus()
	_to_bottom()


func _header(body: Control, sim: OfficeSim) -> void:
	var row := HBoxContainer.new()
	body.add_child(row)
	var stamp := _label(_data.day % [sim.day,sim.clock_text()],18,UI.GOLD,UI.NUMBERS)
	stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stamp)
	_button(row,_data.close,_finish)
	var title := _label(_employee.nome.to_upper(),46,UI.PAPER,UI.TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)
	var nearby := sim.perception.gather(sim.layout,sim.staff,_employee.pos,_employee.id)
	var setting: String = _data.alone if nearby.is_empty() else _data.near
	body.add_child(_label(_employee.cargo + "    /    " + setting,21,UI.SOFT))
	var meters := HBoxContainer.new()
	body.add_child(meters)
	meters.add_theme_constant_override("separation",14)
	for key: String in _data.states:
		var cell := HBoxContainer.new()
		meters.add_child(cell)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(_label(key,18,UI.SOFT))
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size = Vector2(54,8)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(meter)
		_readings.append(meter)
	_mood = _label("",20,UI.MINT,UI.TITLE)
	meters.add_child(_mood)
	_task = _label("",20,UI.GOLD)
	body.add_child(_task)
	_delivery = _label("",20,UI.GOLD)
	_delivery.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_delivery)
	body.add_child(HSeparator.new())
	_archive = _button(body,_data.archive,_toggle_scroll)
	_archive.add_theme_font_size_override("font_size",18)
	_archive.tooltip_text = "Page Up  /  Page Down"


func _status() -> void:
	var warn := _employee.v("estresse") > 0.7 or _employee.v("energia") < 0.25
	_mood.text = _employee.g(_employee.feeling_word()).to_upper()
	_mood.add_theme_color_override("font_color",UI.RED if warn else UI.MINT)
	for i in _readings.size():
		var meter := _readings[i]
		meter.value = _employee.estado["estresse" if i else "energia"]
		meter.tooltip_text = "%s  %d / 100" % [_data.states[i],roundi(meter.value)]
		var color := UI.GOLD if i else UI.MINT
		if (i == 1 and meter.value>70) or (i == 0 and meter.value<25):
			color = UI.RED
		meter.add_theme_stylebox_override("fill",UI.box(color,0,Color.TRANSPARENT,0,0))
	_delivery.hide()
	for job: Dictionary in _chat._pc.chat_deliveries(_chat._target):
		if job.status in ["canceled","approved"]:
			continue
		var project := _chat._pc.sim.project_by_id(job.project)
		var detail: String = _chat._pc.work.STATUS[job.status]
		if project.has("prazo_dia"):
			detail += "   /   " + (_data.deadline % int(project.prazo_dia))
		_delivery.text = "%s    ·    %s" % [detail,job.title]
		_delivery.show()
		break
	var task: Dictionary = _employee.mente.get("tarefa",{})
	_task.visible = not task.is_empty()
	if _task.visible:
		var due := float(task.prazo_h) - 24 * (_chat._pc.sim.day - int(task.dia))
		var tag: String = _data.due % Dialogue._fmt_h(due)
		if task.get("feita",false):
			tag = _data.finished
		elif task.get("atrasada",false) or due < _chat._pc.sim.hour:
			tag = _data.late
		_task.text = "%s   ·   %d%%   ·   %s" % [tag,clampi(roundi(100.0*float(task.feito)/maxf(0.001,task.pontos)),0,100),task.desc]
		_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_task.max_lines_visible = 2
		_task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_task.tooltip_text = _task.text


func _history() -> void:
	var old := _chat.history()
	var last := ""
	for h: Dictionary in old:
		var stamp := str(_data.when % int(h.get("day",0))) + "   " + str(h.get("clock",""))
		var player := str(h.get("player",""))
		if not player.is_empty():
			_add_line(_data.you,player,true,stamp)
			_sent.append(player)
		else:
			var topic: String = _data.labels.get(h.get("intent",""),"")
			if not topic.is_empty():
				stamp += "   /   " + topic.to_upper()
		last = str(h.reply)
		_add_line(_name,last,false,stamp,h.get("effect",""))
	_index = _sent.size()
	var opener := _chat.opening()
	if opener != "" and last != opener:
		_opening = true
		_add_line(_name,opener,false,_chat._pc.sim.clock_text())
		_turn_length = clampf(opener.length()/19.0,2.5,7.5)
	if _list.get_child_count()==0:
		_empty = _label(_data.intro,22,UI.SOFT)
		_list.add_child(_empty)


func _composer(body: Control) -> void:
	body.add_child(HSeparator.new())
	body.add_child(_entry)
	_entry.add_child(_tabs)
	for i in _data.tabs.size():
		var tab := _button(_tabs,_data.tabs[i],_topic.bind(i))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.add_theme_font_override("font",UI.TITLE)
		tab.add_theme_font_size_override("font_size",23)
	_suggestions = VBoxContainer.new()
	_suggestions.add_theme_constant_override("separation",4)
	_entry.add_child(_suggestions)
	_back = _button(_entry,_data.choice,_return_choices)
	_tip = _label(_data.shortcut,17,UI.SOFT)
	_entry.add_child(_tip)
	var form := HBoxContainer.new()
	_entry.add_child(form)
	_input_line = LineEdit.new()
	_input_line.max_length = 220
	_input_line.placeholder_text = str(_data.placeholder).format({"name":_name})
	_input_line.tooltip_text = _data.hint
	_input_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_line.add_theme_font_size_override("font_size",23)
	_input_line.custom_minimum_size.y = 58
	_input_line.text_submitted.connect(_send)
	_input_line.text_changed.connect(_typing)
	form.add_child(_input_line)
	_submit = _button(form,_data.send,func() -> void: _send(_input_line.text))
	UI.primary(_submit)
	_submit.add_theme_font_size_override("font_size",23)


func _available() -> bool:
	return _chat._pc.talkable(_chat._target) and not _chat._pc.sim.response.serving() and not _employee.mente.has("casualty")


func _send(typed: String) -> void:
	var phrase := typed.left(220).strip_edges()
	if _ended or not visible or phrase.is_empty():
		return
	if not _available():
		_end(true)
		return
	_input_line.clear()
	if is_instance_valid(_empty):
		_empty.queue_free()
		_empty = null
	_sent.append(phrase)
	if _sent.size() > 38:
		_sent.pop_front()
	_index = _sent.size()
	_draft = ""
	_saved = ""
	var stamp := _chat._pc.sim.clock_text()
	_finish_line()
	_add_line(_data.you,phrase,true,stamp)
	var turn := _chat.respond(phrase)
	var effect := str(turn.get("effect",""))
	_emo = str(turn.get("emo",""))
	_add_line(_name,str(turn.reply),false,stamp,effect,clampf(0.3 + str(turn.reply).length()/170.0,0.4,1.25))
	var gesture := str(turn.get("gesture",""))
	_antic = {"kind":gesture,"start":float(_reveal.get("wait",0.0)),"dur":float(_data.gestures[gesture])} if _data.gestures.has(gesture) else {}
	_turn_time = 0.0
	_opening = false
	_turn_length = clampf((phrase.length()+str(turn.reply).length())/21.0,2.7,8.0)
	_tone = str(turn.get("mood","friendly"))
	for mood: String in _data.tone:
		if turn.intent in _data.tone[mood]:
			_tone = mood
			break
	if str(turn.intent).contains("recus"):
		_tone = "boundary"
	elif _tone == "friendly" and _employee.v("estresse") > 0.78:
		_tone = "tense"
	_status()
	if turn.end or not _available():
		_end(not turn.end)
	else:
		_topic(0)
	_to_bottom()


func _topic(index: int) -> void:
	if _ended:
		return
	_mode = index
	_refresh_suggestions()
	_input_line.grab_focus()


func _refresh_suggestions() -> void:
	for child in _suggestions.get_children():
		_suggestions.remove_child(child)
		child.queue_free()
	for i in _tabs.get_child_count():
		_tabs.get_child(i).set_pressed_no_signal(i==_mode)
	var choices: Array = _chat.suggestions() if _mode==0 else _data.topics[_mode].duplicate()
	if _mode == 4:
		choices = _chat.personal_suggestions(choices)
	if choices.is_empty():
		choices = _data.topics[4].slice(0,2)
	for phrase: String in choices:
		var index := _suggestions.get_child_count()
		var option := _button(_suggestions,phrase,_select.bind(phrase))
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		option.add_theme_font_size_override("font_size",21)
		option.tooltip_text = _data.pickup
		if index < 9:
			var number := _label(str(index+1),18,UI.GOLD,UI.NUMBERS)
			number.mouse_filter = Control.MOUSE_FILTER_IGNORE
			option.add_child(number)
			number.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
			number.offset_left = 13
			number.offset_right = 38
			number.offset_top = -13
			number.offset_bottom = 13
			for state: String in ["normal","hover","pressed"]:
				var style := option.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				style.content_margin_left = 45
				option.add_theme_stylebox_override(state,style)
	_typing(_input_line.text)


func _typing(value: String) -> void:
	_suggestions.visible = not _ended and value.is_empty()
	_back.visible = not _ended and (not value.is_empty() or not _saved.is_empty())
	_back.text = _data.restore if value.is_empty() else _data.choice
	_tabs.visible = _suggestions.visible
	_submit.disabled = _ended or value.strip_edges().is_empty()
	_tip.text = _data.shortcut if _suggestions.visible else _data.hint
	if _stick:
		_to_bottom()


func _select(phrase: String) -> void:
	if _ended:
		return
	_input_line.text = phrase
	_input_line.grab_focus()
	_input_line.caret_column = phrase.length()
	_typing(phrase)


func _return_choices() -> void:
	if _input_line.text.is_empty():
		_select(_saved)
		return
	_saved = _input_line.text
	_input_line.clear()
	_typing("")
	_input_line.grab_focus()


func _recall(direction: int) -> void:
	if _index==_sent.size():
		_draft = _input_line.text
	_index = clampi(_index+direction,0,_sent.size())
	_select(_draft if _index==_sent.size() else _sent[_index])


func _toggle_scroll() -> void:
	if _stick:
		_scroll.scroll_vertical = 0
	else:
		_to_bottom()
	if not _ended:
		_input_line.grab_focus()


func _on_scroll(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	_stick = value >= bar.max_value-bar.page-2
	_archive.text = _data.archive if _stick else _data.back


func _to_bottom() -> void:
	if _loading:
		return
	await get_tree().process_frame
	if not is_instance_valid(_scroll) or not is_inside_tree():
		return
	var bar := _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = ceili(bar.max_value)
	_archive.visible = bar.max_value > bar.page+2
	_on_scroll(_scroll.scroll_vertical)


func _add_line(who: String, text: String, own: bool, clock := "", effect := "", wait := 0.0) -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left" if own else "margin_right",53)
	_list.add_child(margin)
	var pane := PanelContainer.new()
	margin.add_child(pane)
	var fill := UI.box(Color("3b3325") if own else UI.INK,3,Color.TRANSPARENT,18,13)
	var tint := UI.GOLD if own else UI.MINT
	if own:
		fill.border_width_right = 4
	else:
		fill.border_width_left = 4
	fill.border_color = tint
	pane.add_theme_stylebox_override("panel",fill)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",5)
	pane.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	var author := _label(who.to_upper(),22,tint,UI.TITLE)
	var stamp := _label(clock,16,UI.SOFT,UI.NUMBERS)
	stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if own else HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(stamp if own else author)
	var after: Array[Control] = []
	if wait > 0.0 and _data.faces.has(_emo):
		var face := _label(OfficeSim.gtext(_data.faces[_emo][2],_employee.sexo == "f"),17,UI.RED if _emo == "brava" else UI.GOLD)
		row.add_child(face)
		after.append(face)
	if not _loading or _opening:
		if _marks.has(own):
			_marks[own].hide()
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(30,17)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.draw.connect(_pulse.bind(mark,tint))
		mark.hide()
		row.add_child(mark)
		_marks[own] = mark
	row.add_child(author if own else stamp)
	var line := _label(text,24,UI.TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if own else HORIZONTAL_ALIGNMENT_LEFT
	stack.add_child(line)
	if wait > 0.0:
		var dots := _label(".",26,UI.SOFT,UI.TITLE)
		stack.add_child(dots)
		stack.move_child(dots,line.get_index())
		line.visible_ratio = 0.0
		line.hide()
		_reveal = {"label":line,"dots":dots,"wait":wait,"time":0.0,"after":after}
	if not effect.is_empty() and effect != text:
		var result := HBoxContainer.new()
		stack.add_child(result)
		var icon := TextureRect.new()
		icon.texture = UI.icon(UI.Icon.PLAN)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(22,22)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.self_modulate = UI.GOLD
		result.add_child(icon)
		var change := _label(effect,20,UI.GOLD)
		change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		result.add_child(change)
		after.append(result)
	if wait > 0.0:
		for extra: Control in after:
			extra.hide()
	while _list.get_child_count() > 38:
		var first := _list.get_child(0)
		_list.remove_child(first)
		first.queue_free()


static func _label(value: String, px: int, color: Color, font: Font = UI.FACE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	return label


static func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	return b


func _end(interrupted: bool) -> void:
	_ended = true
	_input_line.editable = false
	_entry.hide()
	_entry.get_parent().add_child(_label(_data.gone if interrupted else _data.signed_off,26,UI.GOLD,UI.TITLE))
	_to_bottom()


func _finish() -> void:
	if not visible:
		return
	visible = false
	_clear_stage()
	if _chat != null:
		_chat.close()
	closed.emit()
	if is_instance_valid(_before_focus) and _before_focus.is_visible_in_tree():
		_before_focus.grab_focus()


func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed or e.echo:
		return
	if e.keycode==KEY_ESCAPE:
		_finish()
	elif e.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_scroll.scroll_vertical += int(_scroll.size.y) * (-1 if e.keycode==KEY_PAGEUP else 1)
	elif _ended:
		return
	elif e.keycode == KEY_TAB and _suggestions.visible:
		_topic(posmod(_mode + (-1 if e.shift_pressed else 1),_tabs.get_child_count()))
	elif e.alt_pressed and e.keycode>=KEY_1 and e.keycode<=KEY_9 and _suggestions.visible:
		var index: int = e.keycode-KEY_1
		if index < _suggestions.get_child_count():
			_suggestions.get_child(index).pressed.emit()
	elif e.keycode in [KEY_UP,KEY_DOWN] and _input_line.has_focus() and not _sent.is_empty():
		_recall(-1 if e.keycode==KEY_UP else 1)
	else:
		return
	get_viewport().set_input_as_handled()
