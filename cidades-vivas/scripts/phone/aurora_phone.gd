class_name AuroraPhone
extends CanvasLayer
## Aurora OS aparece sobre o HUD sem pausar a cidade; o jogador guarda o aparelho para dirigir.

const APPS := [
	["Mensagens", "01"], ["Contatos", "02"], ["Mapa", "03"], ["Roda Livre", "04"],
	["Rango", "05"], ["Música", "06"], ["Agenda", "07"], ["Treino", "08"],
	["Encontro", "09"], ["Ajustes", "10"]
]
var game: Node
var services: AuroraServices
var panel: PanelContainer
var column: VBoxContainer
var body: VBoxContainer
var scroller: ScrollContainer
var clock_label: Label
var page := "Início"
var open_now := false
var _dirty := false
var _font: Font
var _title: Font
var _device: MeshInstance3D
var _old_mouse := Input.MOUSE_MODE_VISIBLE
var _old_hold := ""
var _held: Node3D


func setup(g: Node, opts: Dictionary, store: bool) -> void:
	game = g
	layer = 13
	services = AuroraServices.new()
	add_child(services)
	services.setup(g, opts, store)
	services.changed.connect(func() -> void: _dirty = true)
	_font = load("res://assets/fonts/Barlow-SemiBold.ttf")
	_title = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	panel = PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	panel.hide()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_build_device()


func _build_device() -> void:
	# Acompanha a mão da animação em vez de flutuar na frente do personagem.
	var hand := BoneAttachment3D.new()
	game.player.anim.sk.add_child(hand)
	hand.bone_idx = HumanBuilder.MAO_D
	_device = MeshInstance3D.new()
	hand.add_child(_device)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#284247")
	metal.metallic = 0.55
	metal.roughness = 0.24
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#163e45")
	glass.emission_enabled = true
	glass.emission = Color("#367779")
	glass.emission_energy_multiplier = 0.65
	var parts := MeshBatch.new()
	parts.rbox(Transform3D.IDENTITY, Vector3(0.072, 0.136, 0.009), 0.004, metal)
	parts.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.001, 0.005)), Vector3(0.064, 0.126, 0.0015), 0.0006, glass)
	_device.mesh = parts.commit()
	_device.position = Vector3(0.008, -0.041, 0.015)
	_device.rotation_degrees = Vector3(-22, 0, -10)
	_device.hide()


func _layout() -> void:
	if panel == null:
		return
	var view := get_viewport().get_visible_rect().size
	panel.offset_left = -minf(390.0, view.x - 20.0)
	panel.offset_right = -10.0
	panel.offset_top = 18.0
	panel.offset_bottom = -18.0


func toggle() -> void:
	if open_now:
		hide_phone()
		return
	var p: Player = game.player
	if p.mode not in [Player.FOOT, Player.TAXI, Player.DRIVE] or get_tree().paused or p.carrying != null:
		return
	if p.swim.state in [Swimmer.SWIM, Swimmer.DIVE]:
		return
	if p.mode == Player.DRIVE and (not is_instance_valid(p.vehicle) or absf(p.vehicle.speed) > 1.5):
		game.hud.toast("Pare antes de mexer no celular. A rádio pode continuar tocando.", "info")
		return
	if game.state_map and game.state_map.visible:
		game.state_map.close()
	if game.hud.wheel and game.hud.wheel.is_open:
		return
	open_now = true
	_old_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.aim = false
	p.anim.aiming = false
	_old_hold = p.anim.hold
	p.anim.hold = ""
	_held = p.held
	if is_instance_valid(_held):
		_held.hide()
	if not is_instance_valid(_device):
		_build_device()
	_device.visible = p.mode == Player.FOOT
	panel.show()
	show_page("Início")


func hide_phone() -> void:
	if not open_now:
		return
	open_now = false
	panel.hide()
	if is_instance_valid(_device):
		_device.hide()
	if is_instance_valid(_held):
		_held.show()
	_held = null
	game.player.anim.hold = _old_hold
	Input.mouse_mode = _old_mouse
	services._record()


func _input(event: InputEvent) -> void:
	var joy := event as InputEventJoypadButton
	var key := event as InputEventKey
	var hotkey := key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F4
	hotkey = hotkey or (joy != null and joy.pressed and joy.button_index == JOY_BUTTON_DPAD_UP and Pad.button(JOY_BUTTON_RIGHT_SHOULDER))
	if hotkey:
		toggle()
		get_viewport().set_input_as_handled()
	elif open_now and ((key != null and key.pressed and key.physical_keycode == KEY_ESCAPE) or (joy != null and joy.pressed and joy.button_index in [JOY_BUTTON_B, JOY_BUTTON_START])):
		if page == "Início":
			hide_phone()
		else:
			show_page("Início")
		get_viewport().set_input_as_handled()
	elif open_now and joy != null and joy.pressed:
		match joy.button_index:
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
				var old := get_viewport().gui_get_focus_owner()
				if old:
					var next := old.find_next_valid_focus() if joy.button_index in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT] else old.find_prev_valid_focus()
					if next and panel.is_ancestor_of(next):
						next.grab_focus()
						if scroller.is_ancestor_of(next):
							scroller.ensure_control_visible(next)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_A:
				var target := get_viewport().gui_get_focus_owner()
				if target is Button and panel.is_ancestor_of(target) and not target.disabled:
					target.pressed.emit()
				elif target is HSlider:
					target.value = fmod(target.value + 0.1, 1.1)
				get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if not open_now:
		return
	if get_tree().paused or game.player.mode not in [Player.FOOT, Player.DRIVE, Player.TAXI]:
		hide_phone()
		return
	clock_label.text = "%s    •    %s" % [Clock.hhmm(), "SILENCIOSO" if services.prefs.silencioso else "AURORA OS"]
	if _dirty:
		show_page(page)
		_dirty = false


func _surface(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box


func _label(parent: Control, str_: String, size_ := 22) -> Label:
	var l := Label.new()
	l.text = str_
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", _title if size_ > 26 else _font)
	l.add_theme_font_size_override("font_size", size_ + (3 if services.prefs.texto_grande else 0))
	l.add_theme_color_override("font_color", Color.WHITE if services.prefs.alto_contraste else (Color("#f5e9db") if _dark() else Color("#162b2b")))
	parent.add_child(l)
	return l


func _dark() -> bool:
	return services.prefs.alto_contraste or Clock.hour_f() < 6.5 or Clock.hour_f() >= 18.5


func _button(parent: Control, label_: String, cb: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = label_
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dark := _dark()
	var card := Color("#223032") if dark else Color("#edfdfa")
	var fg := Color("#f5eae1") if dark else Color("#132f30")
	b.add_theme_stylebox_override("normal", _surface(card, Color("#405e61"), 10))
	b.add_theme_stylebox_override("hover", _surface(Color("#24635f") if dark else Color("#a5eee0"), Color("#9feadc"), 10))
	b.add_theme_stylebox_override("focus", _surface(Color.TRANSPARENT, Color("#ff9e84"), 10))
	b.add_theme_stylebox_override("pressed", _surface(Color("#ed886f"), Color("#ffa08b"), 10))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 22 if services.prefs.texto_grande else 19)
	b.disabled = not enabled
	parent.add_child(b)
	if enabled:
		b.pressed.connect(cb)
	return b


func _toast(text: String) -> void:
	game.hud.toast(text, "info")


func show_page(name_: String) -> void:
	var old := get_viewport().gui_get_focus_owner() if is_instance_valid(panel) else null
	var old_text := (old as Button).text if old is Button and panel.is_ancestor_of(old) else ""
	var scroll := scroller.scroll_vertical if is_instance_valid(scroller) and name_ == page else 0
	page = name_
	for c in column.get_children():
		column.remove_child(c)
		c.queue_free()
	panel.add_theme_stylebox_override("panel", _surface(Color("#101719") if _dark() else Color("#e1eae4"), Color("#5a7b77"), 27))
	var head := HBoxContainer.new()
	column.add_child(head)
	clock_label = _label(head, "%s    •    AURORA OS" % Clock.hhmm(), 19)
	clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(head, "×", hide_phone)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.custom_minimum_size.x = 46
	if page != "Início":
		_button(column, "‹   Aplicativos", show_page.bind("Início"))
	_label(column, page, 39)
	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroller)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroller.add_child(body)
	match page:
		"Início": _home()
		"Mensagens": _messages()
		"Contatos": _contacts()
		"Mapa": _map()
		"Roda Livre": _ride()
		"Rango": _food()
		"Música": _music()
		"Agenda": _agenda()
		"Treino": _training()
		"Encontro": _dating()
		"Ajustes": _settings()
	var target := _find_focus(body, old_text)
	if target == null:
		target = close
	target.grab_focus()
	scroller.set_deferred("scroll_vertical", scroll)


func _find_focus(n: Node, old_text: String) -> Control:
	var first: Control
	for child in n.get_children():
		if child is Button and not child.disabled:
			if first == null:
				first = child
			if child.text == old_text:
				return child
		var sub := _find_focus(child, old_text)
		if sub != null:
			if first == null:
				first = sub
			if sub is Button and sub.text == old_text:
				return sub
	return first


func _home() -> void:
	_label(body, "%s · R$ %d" % [String(game.city.def.nome), Game.money], 24)
	_label(body, "A cidade no seu bolso.", 19)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for app in APPS:
		_button(grid, "%s  %s" % [app[1], app[0]], show_page.bind(app[0]))
	_label(body, "F4  abrir / fechar · Esc  voltar", 16)


func _messages() -> void:
	if services.inbox.is_empty():
		_label(body, "Nada chegou. Converse com moradores para formar sua lista.")
	for i in range(services.inbox.size() - 1, -1, -1):
		var m: Dictionary = services.inbox[i]
		_label(body, "%s     %s" % [m.de, m.hora], 25)
		_label(body, m.texto, 20)
		if m.acao == "turno":
			_button(body, "Agendar e marcar a padaria", func() -> void:
				if services.set_shift():
					show_page("Agenda"))
		elif m.acao == "rota_turno":
			_button(body, "Traçar rota ao caixa", _point.bind(services.bakery().entrance_world))


func _contacts() -> void:
	if services.contacts.is_empty():
		_label(body, "Converse com alguém no bairro para guardar o contato.")
	for key: String in services.contacts:
		var p := services.person(key)
		if p == null:
			continue
		_label(body, p.display_name(), 26)
		var job: Dictionary = DB.jobs.get(p.job, {})
		_label(body, String(job.get("nome", "Sem ocupação informada")), 19)
		if p.has_meta("historia"):
			_label(body, String(p.get_meta("historia")), 19)


func _point(p: Vector3) -> void:
	services.mark(p)
	hide_phone()


func _map() -> void:
	_label(body, game.place_name(game.player.global_position), 23)
	if game.state_map:
		_button(body, "Abrir mapa de Costa Verde", func() -> void:
			hide_phone()
			game.state_map.open())
	for spot: Dictionary in game.destinations():
		var d: Vector3 = spot.pos
		_button(body, "%s · %.0f m" % [spot.nome, game.player.global_position.distance_to(d)], _point.bind(d))


func _ride() -> void:
	if not services.route_job.is_empty():
		var job: Dictionary = services.route_job
		_label(body, "%s · R$ %d" % ["Entrega" if job.modo == "entrega" else "Corrida", int(job.valor)], 26)
		_button(body, "Confirmar coleta" if job.fase == "coleta" else "Confirmar chegada", func() -> void:
			if services.work_advance():
				hide_phone()
			else:
				_toast("Pare no ponto marcado e aguarde a outra pessoa."))
		_button(body, "Cancelar serviço", services.cancel_work)
	else:
		_label(body, "PASSAGEIRO", 25)
		for dest: Dictionary in game.destinations():
			var rate := 6 + int(game.player.global_position.distance_to(dest.pos) * 0.035)
			_button(body, "%s · aprox. R$ %d" % [dest.nome, rate], _order_taxi.bind(dest))
		_label(body, "GANHAR POR CORRIDA", 25)
		_button(body, "Receber solicitação de passageiro", _driver.bind(false))
		_button(body, "Levar pedido da padaria", _driver.bind(true))
		_label(body, "Entre no seu veículo e pare para aceitar ou confirmar um serviço.", 19)


func _order_taxi(dest: Dictionary) -> void:
	if services.ride_as_passenger(dest):
		hide_phone()
	else:
		_toast("Não há táxi disponível para a sua posição.")


func _driver(deliver: bool) -> void:
	if services.begin_work(deliver):
		hide_phone()
	else:
		_toast("Pare num veículo disponível no bairro ou tente mais tarde.")


func _food() -> void:
	var shop := services.bakery()
	if shop == null:
		_label(body, "Não há cozinha cadastrada nesta cidade.")
		return
	_label(body, shop.display_name, 25)
	if not services.delivery.is_empty():
		_label(body, "Pedido de %s · %s" % [DB.items[services.delivery.item].nome, services.delivery.fase])
		_button(body, "Receber no ponto marcado", func() -> void:
			if not services.receive_order():
				_toast("Espere o entregador no ponto marcado."), services.delivery.fase == "espera")
		return
	if not shop.is_open_at(Clock.hour_f(), Clock.weekday()):
		_label(body, "Fechado neste horário.")
		return
	for item: String in services.cfg.entrega.pratos:
		var food: Dictionary = DB.items[item]
		_button(body, "%s · R$ %d" % [food.nome, int(food.preco) + int(services.cfg.entrega.taxa)], _buy_food.bind(item))
	_label(body, "Você só paga ao encontrar o entregador.", 18)


func _buy_food(item: String) -> void:
	if services.order(item):
		hide_phone()
	else:
		_toast("Sem entregador, saldo insuficiente ou fora da área da padaria.")


func _music() -> void:
	var radio := services.radio
	_label(body, "Saída: %s" % ("som do veículo" if radio.output() == "veiculo" else "fones"), 26)
	for preset: Dictionary in radio.presets:
		_button(body, "%s\n%s%s" % [preset.nome, preset.faixa, "  •  Sintonizada" if radio.station == preset.id else ""], _tune.bind(preset.id))
	_button(body, "Pausar música" if radio.playing else "Tocar música", func() -> void:
		radio.toggle()
		show_page("Música"))
	_button(body, "Usar fones no veículo" if radio.route == "auto" else "Alternar automaticamente para o veículo", func() -> void:
		radio.route = "fone" if radio.route == "auto" else "auto"
		radio.refresh_gain()
		show_page("Música"))
	_volume("Volume dos fones", radio.headphones, true)
	_volume("Volume do veículo", radio.vehicle, false)


func _tune(id: String) -> void:
	if services.radio.tune(id):
		show_page("Música")


func _volume(label_: String, value_: float, headset: bool) -> void:
	var lbl := _label(body, "%s · %d%%" % [label_, roundi(value_ * 100)], 19)
	var level := HSlider.new()
	level.max_value = 1.0
	level.step = 0.05
	level.value = value_
	level.custom_minimum_size.y = 24
	body.add_child(level)
	level.value_changed.connect(func(v: float) -> void:
		if headset:
			services.radio.headphones = v
		else:
			services.radio.vehicle = v
		lbl.text = "%s · %d%%" % [label_, roundi(v * 100)]
		services.radio.refresh_gain())


func _agenda() -> void:
	_label(body, Clock.long_label(), 22)
	var day: Dictionary = services.diary.get("diaria", {})
	if not day.is_empty():
		_label(body, "Caixa da manhã · dia %d, das 8h às 12h" % (int(day.dia) + 1))
		_button(body, "Traçar rota ao caixa", _point.bind(services.bakery().entrance_world))
	else:
		_button(body, "Receber lembrete da diária", func() -> void: services.set_shift(), services.bakery() != null)
	var date: Dictionary = services.diary.get("encontro", {})
	if date.get("status", "") == "marcado":
		_button(body, "Encontro no calçadão · marcar no mapa", _point.bind(DB.v3(date.ponto)))
		_button(body, "Cancelar encontro", services.cancel_date)


func _training() -> void:
	_label(body, "Caminhada registrada: %.0f m" % float(services.stats.metros))
	_label(body, "Condição atual: %d/100" % roundi(game.player.health))
	_label(body, "Sessões: %d · %d min" % [int(services.stats.treinos), roundi(float(services.stats.minutos_treino))])
	if Game.domestic:
		_label(body, "Energia %d%% · descanso e treino seguem o relógio da cidade." % roundi(float(Game.domestic.needs.energia) * 100))
	_button(body, "Localizar barras de exercício", func() -> void:
		var idx: WorldIndex = game.city.index
		var at := Vector3.INF
		var best := INF
		for uid in idx.by_activity.get("malhar", []):
			var q: Vector3 = idx.objects[int(uid)].pos
			if game.player.global_position.distance_to(q) < best:
				best = game.player.global_position.distance_to(q)
				at = q
		if at != Vector3.INF:
			_point(at))


func _dating() -> void:
	_label(body, "Só adultos. O convite é para um encontro em local público e pode ser recusado.", 20)
	for key: String in services.contacts:
		var p := services.person(key)
		if services.eligible(p):
			_button(body, "Convidar %s · %d anos" % [p.display_name(), p.age], _invite.bind(p))


func _invite(p: Person) -> void:
	services.invite(p)
	show_page("Mensagens")


func _settings() -> void:
	for o: Array in [["silencioso","Modo silencioso"], ["alto_contraste","Alto contraste"], ["texto_grande","Texto maior"]]:
		_button(body, "%s · %s" % [o[1], "Ligado" if services.prefs[o[0]] else "Desligado"], _pref.bind(o[0]))
	_label(body, "F4 no teclado · R1 + ↑ no controle. O jogo continua enquanto o aparelho está aberto.", 18)


func _pref(key: String) -> void:
	services.prefs[key] = not services.prefs[key]
	services._record()
	show_page("Ajustes")
