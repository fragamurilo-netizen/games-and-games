extends ColorRect
## O quadro lê a mesma memória da ficha. Trocar o centro não muda a seleção do
## escritório até que se abra uma ficha ou se escolha conversar com alguém.
const UI := preload("res://scripts/ui/office_theme.gd")
const Photos := preload("res://scripts/ui/staff_photo.gd")
const PAIR := Color("ffadbb")
const POINTS := [Vector2(0.31, 0.17), Vector2(0.69, 0.17), Vector2(0.865, 0.5),
	Vector2(0.69, 0.83), Vector2(0.31, 0.83), Vector2(0.135, 0.5)]
var hud: Hud
var center: Employee
var peers: Array[Dictionary] = []
var links: Dictionary = {}
var selected := ""
var history: Array[String] = []
var map := Control.new()
var details := VBoxContainer.new()
var picker := OptionButton.new()
var back := Button.new()
var title := Label.new()
var photos := Photos.new()
var pending: Array = []
var loading: TextureRect
var cards := {}
var return_focus: WeakRef


static func entry(owner_hud: Hud, parent: Control, e: Employee) -> void:
	if e.gone():
		return
	var open := Button.new()
	open.name = "OpenTeamNetwork"
	open.text = "Rede da equipe"
	UI.key(open, UI.Icon.TEAM, "Ver vínculos, família e compromissos", 48, 44, 26)
	open.add_theme_stylebox_override("normal", UI.box(UI.LINE, 1, Color.TRANSPARENT, 8, 3))
	open.add_theme_color_override("icon_normal_color", UI.GOLD)
	open.pressed.connect(func() -> void:
		if owner_hud.modal_open() or owner_hud._root.has_node("TeamNetwork") or e.gone():
			return
		var board = new()
		board.name = "TeamNetwork"
		board.hud = owner_hud
		board.return_focus = weakref(open)
		owner_hud._root.add_child(board)
		board.display(e))
	parent.add_child(open)
	parent.move_child(open, 1)


static func ranked(owner_hud: Hud, e: Employee) -> Array[Dictionary]:
	var social := owner_hud.sim.social
	var moods := social.feelings
	var result: Array[Dictionary] = []
	var partner := social.peers.partner(e)
	for o: Employee in owner_hud.sim.active_staff():
		if o == e:
			continue
		var a := moods.read(e, o)
		var b := moods.read(o, e)
		var label := "Colegas"
		var tint := UI.SOFT
		var rank := 0
		var low := minf(a.sympathy, b.sympathy)
		var high := maxf(a.sympathy, b.sympathy)
		var conflict: bool = e.mente.get("peer_conflict", {}).get("other") == o.id or o.mente.get("peer_conflict", {}).get("other") == e.id
		if a.blocked:
			label = "Bloqueio"
			tint = UI.RED
			rank = 5
		elif conflict or high <= moods.rules.dislike:
			label = "Conflito" if conflict else "Rivalidade"
			tint = UI.RED
			rank = 5
		elif a.boundary:
			label = "Só trabalho"
			rank = 2
		elif partner == o or (e.mente.get("peer_partner") == o.id and o.mente.get("peer_partner") == e.id and e.relacoes.get(o.id, {}).get("stage") == "date"):
			label = "Namoro" if partner == o else "Encontro"
			tint = PAIR
			rank = 6
		elif low >= moods.rules.like:
			label = "Amizade"
			tint = UI.MINT
			rank = 4
		elif low <= moods.rules.dislike:
			label = "Atrito"
			tint = UI.RED
			rank = 3
		elif high >= moods.rules.like:
			label = "Simpatia"
			tint = UI.MINT
			rank = 1
		var weight := rank * 4.0 + maxf(absf(low), absf(high)) + maxf(a.interest, b.interest)
		result.append({"id": o.id, "label": label, "tint": tint, "weight": weight})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.weight > b.weight if a.weight != b.weight else a.id < b.id)
	return result


func _ready() -> void:
	color = Color("031414b5")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(photos)
	var board := PanelContainer.new()
	add_child(board)
	board.set_anchors_preset(Control.PRESET_CENTER)
	board.offset_left = -710
	board.offset_top = -415
	board.offset_right = 710
	board.offset_bottom = 415
	var frame := UI.housing(23, 19)
	frame.border_width_top = 4
	frame.border_color = UI.GOLD
	board.add_theme_stylebox_override("panel", frame)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	board.add_child(layout)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	layout.add_child(row)
	hud._symbol(row, UI.Icon.TEAM, UI.GOLD, 39)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	hud._title(row, title, 34, UI.PAPER)
	back.text = "Voltar"
	back.name = "PreviousCenter"
	back.pressed.connect(_previous)
	row.add_child(back)
	picker.name = "CompareMember"
	picker.custom_minimum_size.x = 310
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.accessibility_name = "Ver vínculo com"
	picker.item_selected.connect(func(index: int) -> void: _pick(picker.get_item_metadata(index)))
	row.add_child(picker)
	var close := hud._button(row, "Fechar    Esc", dismiss)
	close.name = "CloseNetwork"
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)
	map.name = "Connections"
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(map)
	map.draw.connect(_draw_map)
	map.resized.connect(_place)
	var scroll := hud._scroll(body, details)
	scroll.custom_minimum_size.x = 460
	details.add_theme_constant_override("separation", 13)
	hud._panel.visibility_changed.connect(_check_profile)
	board.pivot_offset = board.size * 0.5
	board.create_tween().tween_property(board, "scale", Vector2.ONE, 0.14).from(Vector2(0.975, 0.975)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	close.grab_focus()


func _check_profile() -> void:
	if not hud._panel.visible:
		dismiss()


func dismiss() -> void:
	if not is_inside_tree():
		return
	var focus: Button = return_focus.get_ref()
	hide()
	get_parent().remove_child(self)
	queue_free()
	if focus != null and focus.is_visible_in_tree():
		focus.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss()


func _previous() -> void:
	if not history.is_empty():
		display(hud.sim.by_id[history.pop_back()])


func display(e: Employee) -> void:
	center = e
	title.text = "REDE DA EQUIPE     /     " + e.nome
	back.visible = not history.is_empty()
	peers = ranked(hud, e)
	links.clear()
	var you := {"id": "", "label": "Chefia", "tint": UI.GOLD}
	links[""] = you
	picker.clear()
	picker.add_item("Com você")
	picker.set_item_metadata(0, "")
	for row: Dictionary in peers:
		links[row.id] = row
		picker.add_item(hud.sim.by_id[row.id].nome)
		picker.set_item_metadata(picker.item_count - 1, row.id)
	var initial := str(hud.get_meta("relationship_target", "")) if e.id == hud.selected_id else ""
	_pick(initial if links.has(initial) else "")


func _pick(id: String) -> void:
	selected = id
	for i in picker.item_count:
		if picker.get_item_metadata(i) == id:
			picker.select(i)
			break
	# O mapa é estável enquanto o par já está à vista. O foco do teclado e
	# a fila de retratos em andamento sobrevivem à comparação de dois colegas.
	if cards.has(id) and cards.get(center.id, {}).get("anchor") == Vector2(0.5, 0.5):
		for key: String in cards:
			_paper(cards[key].node, key == id, cards[key].tint)
		_detail()
		map.queue_redraw()
		return
	hud._clear(map)
	cards.clear()
	pending.clear()
	loading = null
	# Dá vez às relações de cada tipo antes de repetir uma categoria.
	var nodes: Array[Dictionary] = []
	var shown := []
	for peer: Dictionary in peers:
		if not peer.tint in shown and peer.tint != UI.SOFT:
			shown.append(peer.tint)
			nodes.append(peer)
	for peer: Dictionary in peers:
		if nodes.size() >= 5:
			break
		if not nodes.has(peer):
			nodes.append(peer)
	if id != "" and not nodes.has(links[id]):
		nodes[4] = links[id]
	nodes.push_front(links[""])
	_badge(center.id, "Em foco", UI.PAPER, Vector2(0.5, 0.5))
	for i in nodes.size():
		_badge(nodes[i].id, nodes[i].label, nodes[i].tint, POINTS[i])
	_place()
	_detail()
	map.queue_redraw()
	set_process(not pending.is_empty())


func _badge(id: String, kind: String, tint: Color, anchor: Vector2) -> void:
	var focus := id == center.id
	var who: Employee = hud.sim.by_id.get(id)
	var display_name := "Você" if who == null else who.apelido
	var full := "Você" if who == null else who.nome
	var button := Button.new()
	button.name = "Portrait_" + (id if id != "" else "boss")
	button.size = Vector2(171, 205) if focus else Vector2(146, 177)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Abrir ficha de " + full if focus else full + "  ·  " + kind
	button.accessibility_name = button.tooltip_text
	if focus:
		button.pressed.connect(_open.bind(id, false))
	else:
		button.pressed.connect(_pick.bind(id))
	_paper(button, selected == id, tint)
	button.add_theme_stylebox_override("pressed", UI.box(UI.GOLD, 1, tint, 0, 0))
	map.add_child(button)
	var display := TextureRect.new()
	display.name = "Photo"
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.size = Vector2(112, 131) if focus else Vector2(93, 109)
	display.position = Vector2((button.size.x - display.size.x) * 0.5, 8)
	display.accessibility_name = "Retrato de " + full
	var initials := hud._label(display_name.left(1), 45, UI.LINE, false)
	initials.position = display.position
	initials.size = display.size
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(initials)
	button.add_child(display)
	if DisplayServer.get_name() != "headless":
		var app: Dictionary = hud.sim.boss.aparencia
		var personal := who.to_data() if who != null else {"nome": app.get("nome", "Você"), "sexo": hud.sim.boss.sexo,
			"aparencia": app, "idade": app.get("idade", 36), "id": "__chefia__"}
		pending.append([display, personal])
	var tag := hud._label(display_name, 23 if focus else 21, UI.INK, false)
	tag.clip_text = true
	tag.add_theme_font_override("font", UI.TITLE)
	tag.position = Vector2(5, display.position.y + display.size.y)
	tag.size = Vector2(button.size.x - 10, 31)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(tag)
	var relation := hud._label(kind.to_upper(), 16, UI.INK, false)
	relation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relation.add_theme_stylebox_override("normal", UI.box(tint, 0, Color.TRANSPARENT, 0, 2))
	relation.position = Vector2(0, button.size.y - 27)
	relation.size = Vector2(button.size.x, 27)
	relation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	relation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(relation)
	cards[id] = {"node": button, "anchor": anchor, "tint": tint}


func _paper(button: Button, active: bool, tint: Color) -> void:
	var paper := UI.GOLD if active else UI.PAPER
	button.add_theme_stylebox_override("normal", UI.box(paper, 1, Color.TRANSPARENT, 0, 0))
	button.add_theme_stylebox_override("hover", UI.box(paper.lightened(0.3), 1, tint, 0, 0))


func _process(_dt: float) -> void:
	# Um único fotógrafo e uma exposição por vez para toda a rede.
	if is_instance_valid(loading) and loading.texture == null:
		return
	while not pending.is_empty():
		var job: Array = pending.pop_front()
		loading = job[0]
		photos.show_person(loading, job[1])
		if loading.texture == null:
			return
	set_process(false)


func _place() -> void:
	for card: Dictionary in cards.values():
		card.node.position = (map.size * card.anchor - card.node.size * 0.5).round()
	map.queue_redraw()


func _draw_map() -> void:
	map.draw_rect(Rect2(Vector2.ZERO, map.size), UI.WELL)
	for x in range(20, int(map.size.x), 26):
		for y in range(18, int(map.size.y), 26):
			map.draw_circle(Vector2(x, y), 1.3, Color("193638"))
	for id: String in cards:
		if id == center.id:
			continue
		var a := map.size * 0.5
		var b: Vector2 = map.size * cards[id].anchor
		var tint: Color = cards[id].tint
		if id == selected:
			map.draw_rect(cards[id].node.get_rect().grow(7), UI.GOLD, false, 3)
		if tint == UI.RED:
			map.draw_dashed_line(a, b, tint, 4 if id == selected else 2, 8)
		else:
			map.draw_line(a, b, tint, 4 if id == selected else 2, true)
		var pin := a.lerp(b, 0.54)
		map.draw_circle(pin, 10, UI.WELL, true, -1, true)
		map.draw_circle(pin, 6, tint, true, -1, true)


func _heading(text: String, tint: Color = UI.GOLD) -> void:
	var label := hud._label(text, 26, tint)
	label.add_theme_font_override("font", UI.TITLE)
	details.add_child(label)


func _direction(a: String, b: String, mood: Dictionary, player := false) -> void:
	var rules := hud.sim.social.feelings
	var value := float(mood.sympathy)
	var label := rules.label(value)
	if player:
		label = "Apoio" if value > 0.0 else ("Hostilidade" if value < 0.0 else "Neutra")
	var tint := UI.MINT if value >= rules.rules.like else (UI.RED if value <= rules.rules.dislike else UI.SOFT)
	var line := HBoxContainer.new()
	details.add_child(line)
	line.add_child(hud._label(a + "  →  " + b, 19, UI.PAPER))
	line.add_child(hud._label(label, 19, tint, false))
	var meter := Control.new()
	meter.custom_minimum_size.y = 12
	meter.draw.connect(func() -> void:
		var middle := meter.size.x / 2.0
		meter.draw_rect(Rect2(0, 3, meter.size.x, 6), UI.LINE)
		meter.draw_rect(Rect2(middle + minf(0, value) * middle, 3, absf(value) * middle, 6), tint)
		meter.draw_line(Vector2(middle, 0), Vector2(middle, 12), UI.PAPER, 2))
	details.add_child(meter)


func _detail() -> void:
	hud._clear(details)
	(details.get_parent() as ScrollContainer).scroll_vertical = 0
	var o: Employee = hud.sim.by_id.get(selected)
	var name_b := o.apelido if o != null else "Você"
	var bond: Dictionary = center.mente.get("boss_bond", {})
	var stage := str(bond.get("stage", "boundary" if center.recusou else ("together" if center.caso else "neutral")))
	var status: String = hud.sim.bonds.data.status.get(stage, "")
	_heading(center.apelido + "   /   " + name_b)
	var feelings := hud.sim.social.feelings
	var a := feelings.read(center, o)
	var b := feelings.read(o, center) if o != null else feelings.player(center)
	var relation := str(links[selected].label) if o != null else status
	if a.boundary:
		relation = "Contato bloqueado" if a.blocked else "Limite expresso   /   Só trabalho"
	details.add_child(hud._label(relation, 21, UI.RED if a.boundary else links[selected].tint))
	_direction(center.apelido, name_b, a)
	_direction(name_b, center.apelido, b, o == null)
	var actions := HBoxContainer.new()
	details.add_child(actions)
	var target := o if o != null else center
	var jump := hud._button(actions, "Ver ficha", _open.bind(target.id, false))
	jump.name = "VisitProfile"
	var chat := hud._button(actions, "Conversar com " + target.apelido, _open.bind(target.id, true))
	chat.name = "Talk"
	chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat.clip_text = true
	chat.tooltip_text = "Ir até " + target.nome + " para conversar."
	UI.primary(chat)
	chat.disabled = not _available(target)
	if chat.disabled:
		chat.tooltip_text = "Conversa indisponível neste momento."
	if o != null:
		var recenter := hud._button(details, "Ver a rede de " + o.apelido, _recenter.bind(o))
		recenter.name = "Recenter"
		recenter.icon = UI.icon(UI.Icon.TEAM)
		recenter.add_theme_constant_override("icon_max_width", 24)
		recenter.add_theme_color_override("icon_normal_color", UI.GOLD)
	var memories: Array = center.relacoes.get(selected, {}).get("impressions", []) if o != null else center.mente.get("player_attitude", {}).get("impressions", [])
	var note := str(bond.get("date_note", "")) if o == null else ""
	if o != null and memories.is_empty() and hud.sim.social.peers.partner(center) == o:
		var shared_memory := str(center.mente.get("peer_note", ""))
		if o.apelido in shared_memory:
			note = shared_memory
	if note != "":
		details.add_child(hud._label(note, 18, UI.PAPER))
	if not memories.is_empty():
		var memo: Dictionary = memories.front()
		details.add_child(hud._label("Dia %d   /   %s" % [int(memo.day), memo.note], 18, UI.SOFT))
	_personal(status)


func _personal(status: String) -> void:
	var paper := PanelContainer.new()
	paper.name = "FamilyNote"
	paper.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 1, Color.TRANSPARENT, 18, 13))
	details.add_child(paper)
	var box := VBoxContainer.new()
	paper.add_child(box)
	var record := hud._label("FORA DA FIRMA    /    " + center.apelido.to_upper(), 21, UI.INK)
	record.add_theme_font_override("font", UI.TITLE)
	box.add_child(record)
	var household := hud.sim.social.peers.household(center)
	var partner: Employee = hud.sim.by_id.get(household.partner)
	var partner_name := partner.apelido if partner != null else ("você" if center.caso else "")
	if not partner_name.is_empty():
		var family := "Namora " + partner_name
		var children := int(center.vida.get("filhos", 0))
		if children > 0:
			family += "   /   %d %s" % [children, "filho" if children == 1 else "filhos"]
		box.add_child(hud._label(family, 18, UI.INK))
	for fact: Array in center.life_facts(true):
		if (fact[0] == "estado_civil" and partner_name.is_empty()) or (fact[0] == "pet" and "pet" in center.conhecidos):
			box.add_child(hud._label(fact[1], 18, UI.INK))
	var personal: Dictionary = center.mente.get("personal", {})
	var shared: Dictionary = personal.get("shared", {})
	var story := str(household.get("news", ""))
	if story != "":
		box.add_child(hud._label(story, 17, Color("28484a")))
	for entry_key: String in ["family", "night", "friend"]:
		if shared.has(entry_key):
			box.add_child(hud._label("“%s”" % shared[entry_key], 18, Color("28484a")))
			break
	if shared.get("family", "") == "" and story == "":
		box.add_child(hud._label("Ainda não contou sobre a família.", 17, Color("4f5b55")))
	var plan := str(household.get("agenda", ""))
	var shift: Dictionary = center.mente.get("life_shift", {})
	if plan == "" and not shift.is_empty() and not personal.is_empty() and (not personal.private_goal or shared.has("goal")):
		var labels: Dictionary = hud.sim.ai.life.data.profile
		var when: String = labels.reserved if shift.approved else labels.plan
		if shift.done:
			when = labels.pause if personal.private_goal else labels.done
		plan = when + "   /   " + str(hud.sim.ai.life.data.plans.get(personal.action, ""))
	if plan != "":
		box.add_child(hud._label(plan, 17, Color("844322")))
	if selected != "":
		details.add_child(hud._label("Com você    /    " + status, 17, UI.GOLD))


func _recenter(who: Employee) -> void:
	history.append(center.id)
	if history.size() > 25:
		history.pop_front()
	display(who)


func _available(who: Employee) -> bool:
	return who.status == "presente" and not who.talking and not who.ocupado_chefe and not who.mente.has("casualty") and hud.sim.boss.task.is_empty() and not who.doing("banheiro") and not who.doing("visitar_rh") and not who.doing("chorar")


func _open(id: String, talk: bool) -> void:
	var e: Employee = hud.sim.by_id.get(id)
	if e == null or e.gone() or (talk and not _available(e)):
		return
	dismiss()
	hud.select_request.emit(id)
	if talk:
		hud.chat_request.emit(id)
	else:
		hud._profile_tabs.current_tab = 2
