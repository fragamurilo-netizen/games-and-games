extends CanvasLayer
## A luta recebe o controle primeiro. Fora dela, os movimentos analógicos
## têm histerese e repetição própria. O foco continua sendo o do Godot.
const ARROWS := {JOY_BUTTON_DPAD_LEFT:SIDE_LEFT, JOY_BUTTON_DPAD_UP:SIDE_TOP,
	JOY_BUTTON_DPAD_RIGHT:SIDE_RIGHT, JOY_BUTTON_DPAD_DOWN:SIDE_BOTTOM}
var active := false
var _axis := Vector2.ZERO
var _side := -1
var _device := -1
var _root_id := 0
var _next := 0
var _last_focus := 0
var _confirm := 0
var _hint: Control


func _ready() -> void:
	layer = 80
	set_process(false)
	Input.joy_connection_changed.connect(_connection)
	get_viewport().gui_focus_changed.connect(_mark)


func _connection(device:int, connected:bool) -> void:
	if not connected and device == _device:
		release()


func release() -> void:
	active = false
	_confirm = 0
	_axis = Vector2.ZERO
	_side = -1
	_device = -1
	set_process(false)
	if is_instance_valid(_hint):
		_hint.hide()


func _notification(what:int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release()


func _scope() -> Control:
	return UIManager.top_modal() if UIManager.has_modal() else UIManager.current()


func _mark(c:Control) -> void:
	if not active or not is_instance_valid(c) or not c.is_inside_tree():
		return
	_last_focus = c.get_instance_id()
	# A moldura também aparece em controles transparentes e temas que
	# escondem o foco de toque. Ela acompanha a rolagem do próprio botão.
	if not is_instance_valid(_hint):
		_hint = Control.new()
		_hint.name = "PadFocus"
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint.z_index = 10
		_hint.draw.connect(_draw_focus)
		add_child(_hint)
	_hint.show()
	set_process(true)
	_align(c)
	_hint.queue_redraw()


## Linha de cartaz e linha de ajuste já ganham a fita vermelha com o foco.
static func _taped(c:Control) -> bool:
	return c is PosterButton or c is OptionRow


func _draw_focus() -> void:
	var s := _hint.size
	if minf(s.x,s.y) <= 4.:
		return
	_hint.draw_rect(Rect2(Vector2.ZERO,s).grow(-1.5),UIColors.TEXT,false,3.)


func _align(c:Control) -> void:
	var r := c.get_global_rect()
	var node := c.get_parent()
	while node != null:
		if node is ScrollContainer:
			r = r.intersection(node.get_global_rect())
		node = node.get_parent()
	_hint.visible = r.has_area() and c.is_visible_in_tree() and not _taped(c)
	if _hint.visible:
		_hint.global_position = r.position
		_hint.size = r.size


func _first(scope:Control) -> Control:
	var first := scope.find_child("PCDefault",true,false) as Control
	if is_instance_valid(first) and _available(first):
		return first
	for b: Node in scope.find_children("*","BaseButton",true,false):
		if _available(b):
			return b
	return null


func _available(c:Control) -> bool:
	return c.is_visible_in_tree() and not c.is_queued_for_deletion() and c.get_focus_mode_with_override() == Control.FOCUS_ALL and not (c is BaseButton and c.disabled)


func _move(side:int) -> void:
	var scope := _scope()
	if not is_instance_valid(scope) or GameManager.turning:
		return
	var focus := get_viewport().gui_get_focus_owner()
	var target:Control
	if focus == null or (UIManager.has_modal() and not scope.is_ancestor_of(focus)):
		target = _first(scope)
	elif focus.has_method(&"pad_move") and focus.call(&"pad_move", side):
		# O próprio controle usou a direção (rodar um elenco, trocar uma opção): o foco fica nele.
		_mark(focus)
		return
	else:
		target = focus.find_valid_focus_neighbor(side as Side)
		# Uma coluna de botões pode ficar fora da área recortada.
		if target == null:
			target = focus.find_next_valid_focus() if side in [SIDE_RIGHT,SIDE_BOTTOM] else focus.find_prev_valid_focus()
	if is_instance_valid(target) and (not UIManager.has_modal() or scope.is_ancestor_of(target)):
		target.grab_focus()
		_mark(target)


func _process(_delta:float) -> void:
	var scope := _scope()
	if not is_instance_valid(scope):
		release()
		return
	var c := get_viewport().gui_get_focus_owner()
	if c == null:
		if is_instance_valid(_hint):
			_hint.hide()
	elif c.get_instance_id() != _last_focus:
		_mark(c)
	elif is_instance_valid(_hint):
		_align(c)
	if _side < 0:
		return
	if scope.get_instance_id() != _root_id:
		_side = -1
		_axis = Vector2.ZERO
		return
	var now := Time.get_ticks_msec()
	if now >= _next:
		_move(_side)
		_next = now + 145


func handle(event:InputEvent) -> bool:
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
		if active:
			release()
		return false
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		return false
	var screen := UIManager.current()
	var scope := _scope()
	if not is_instance_valid(scope) or not is_instance_valid(screen) or GameManager.turning:
		return true
	if not UIManager.has_modal() and UIManager.main.modal_host.get_child_count() > 0:
		return false
	var side := -1
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			return false
		_axis[event.axis] = event.axis_value
		var strength := maxf(absf(_axis.x),absf(_axis.y))
		if strength < .32:
			_side = -1
			return true
		if strength < .60:
			return true
		if absf(_axis.x) > absf(_axis.y):
			side = SIDE_RIGHT if _axis.x > 0 else SIDE_LEFT
		else:
			side = SIDE_BOTTOM if _axis.y > 0 else SIDE_TOP
		if _side == side:
			return true
	else:
		var b:int = event.button_index
		if not event.pressed:
			if b == JOY_BUTTON_A and _confirm != 0:
				var focused := get_viewport().gui_get_focus_owner()
				if is_instance_valid(focused) and focused.get_instance_id() == _confirm:
					_accept(false)
				_confirm = 0
				return true
			if ARROWS.has(b) and _side == ARROWS[b]:
				_side = -1
			return ARROWS.has(b)
		side = ARROWS.get(b,-1)
		if b == JOY_BUTTON_B:
			_side = -1
			var edit := get_viewport().gui_get_focus_owner()
			if edit is LineEdit or edit is TextEdit:
				edit.release_focus()
			else:
				UIManager.handle_back()
			return true
		if not UIManager.has_modal():
			if b == JOY_BUTTON_BACK:
				guide()
				return true
			if b == JOY_BUTTON_START and screen.screen_name == "menu":
				UIManager.push("settings")
				return true
			if b in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER] and screen.show_nav and GameManager.has_career():
				var tabs := UIManager.tabs()
				if not tabs.is_empty():
					var step := -1 if b == JOY_BUTTON_LEFT_SHOULDER else 1
					UIManager.switch_area(tabs[posmod(tabs.find(UIManager.area)+step,tabs.size())])
				return true
	active = true
	_device = event.device
	_root_id = scope.get_instance_id()
	set_process(true)
	if side >= 0:
		_side = side
		_next = Time.get_ticks_msec() + 380
		_move(side)
		return true
	# Entregar A ao botão nativo conserva a semântica de pressionar e soltar,
	# inclusive nos seletores, caixas de confirmação e grupos de opções.
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		var c := get_viewport().gui_get_focus_owner()
		if c == null:
			c = _first(scope)
			if c == null:
				return true
			c.grab_focus()
			_mark(c)
			if c.name != "PCDefault":
				return true
		_mark(c)
		# O Godot pode associar ui_accept a outro índice de controle.
		# A ação passa pelo botão focado, sem emitir pressed por fora.
		if c is BaseButton and _available(c):
			_confirm = c.get_instance_id()
			_accept(true)
			return true
	return false


func _accept(down:bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"ui_accept"
	ev.pressed = down
	get_viewport().push_input(ev,true)


static func guide() -> void:
	var col := UIKit.vbox(12)
	col.custom_minimum_size.x = minf(580.,UILayout.viewport.x-112.)
	col.add_child(UIKit.label(I18n.t("Controle"), "H2"))
	var ids := Input.get_connected_joypads()
	var caption := Input.get_joy_name(ids[0]) if not ids.is_empty() else I18n.t("Conecte o controle por USB ou Bluetooth.")
	var device := UIKit.label(caption,"Meta",true)
	device.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	col.add_child(device)
	for entry in [
		["MENU", ["accept", "Selecionar"], ["cancel", "Voltar"], ["options", "Opções"], ["page_left", "Área anterior"], ["page_right", "Próxima área"]],
		["TRANSMISSÃO", ["options", "Pausa"], ["norte", "Lutar"], ["view", "Câmera"], ["oeste", "Tela cheia"], ["r1", "Velocidade"]],
		["REPRISE", ["l1", "Lance anterior"], ["r1", "Próximo lance"], ["options", "Pausa"], ["norte", "Velocidade"], ["view", "Ângulo 3D"]]]:
		col.add_child(UIKit.label(I18n.t(entry[0]),"Section"))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation",18)
		flow.add_theme_constant_override(&"v_separation",8)
		for pair:Array in entry.slice(1):
			var item := UIKit.hbox(6)
			item.add_child(PadIcons.make(pair[0],32))
			item.add_child(UIKit.label(I18n.t(pair[1]),"Small"))
			flow.add_child(item)
		col.add_child(flow)
	col.add_child(ControlGuide.pages(true))
	col.add_child(UIKit.button(I18n.t("Fechar"),"PrimaryButton",UIManager.close_modal))
	UIManager.show_modal(col)
