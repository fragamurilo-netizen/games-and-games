extends Control
## O que a chefia viu na tela de alguém: a tela ao vivo, há quanto tempo, e o que fazer com isso
## (teclas 1 a 7). As regras ficam em sim.pcs; aqui só leitura, botões e a câmera por cima do ombro.
const UI := preload("res://scripts/ui/office_theme.gd")
const Document := preload("res://scripts/computer/live_document.gd")
const SHOT := 0.44
const OFF := {"mode": 0}

var game: Node
var sim: OfficeSim
var panel := PanelContainer.new()
var _doc := Document.new()
var _name := Label.new()
var _what := Label.new()
var _note := Label.new()
var _tip := Label.new()
var _flow := HFlowContainer.new()
var _keys: Array[Dictionary] = []
var _set := ""
var _next := 0.0
var _view := {}                       # câmera antes de debruçar


func bind(g: Node) -> void:
	game = g
	sim = g.sim
	name = "TelaDeAlguem"
	mouse_filter = MOUSE_FILTER_IGNORE
	game.hud._root.add_child(self)
	game.hud._root.move_child(self, 1)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	panel.offset_top = -82
	panel.offset_bottom = -82
	var skin := UI.housing(14, 12)
	skin.border_color = UI.GOLD
	skin.border_width_bottom = 4
	panel.add_theme_stylebox_override("panel", skin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(Document.SIZE) * SHOT
	frame.clip_contents = true
	row.add_child(frame)
	_doc.size = Document.SIZE
	_doc.scale = Vector2.ONE * SHOT
	_doc.clip_contents = true
	_doc.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(_doc)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 600
	side.add_theme_constant_override("separation", 4)
	row.add_child(side)
	for l: Array in [[_name, UI.TITLE, 30, UI.PAPER], [_what, UI.FACE, 19, UI.GOLD], [_note, UI.FACE, 17, UI.SOFT]]:
		var label: Label = l[0]
		label.add_theme_font_override("font", l[1])
		label.add_theme_font_size_override("font_size", l[2])
		label.add_theme_color_override("font_color", l[3])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		side.add_child(label)
	_flow.add_theme_constant_override("h_separation", 6)
	_flow.add_theme_constant_override("v_separation", 6)
	side.add_child(_flow)
	_tip.add_theme_font_size_override("font_size", 15)
	_tip.add_theme_color_override("font_color", UI.SOFT)
	side.add_child(_tip)
	panel.hide()
	sim.pcs.caught.connect(_caught)


func rects() -> Array[Control]:
	return [panel]


func visible_now() -> bool:
	return not sim.pcs.card.is_empty() and game.play.can_use() and not game.play.palette.visible and not game.brawl.panel.visible


## Pedido da ficha: a chefia vai de fininho e a câmera acompanha por trás da cadeira.
func peek(id: String) -> void:
	var why := sim.pcs.peek(id)
	if why != "":
		sim._feed(why)
		return
	if game.hud.speed_i == 0:
		game.hud.set_speed(1)
	game._select("")
	_lean(sim.by_id[id])


func _lean(e: Employee) -> void:
	var rig: CameraRig = game.rig
	if not rig.is_management() or rig.conversation.active:
		return
	if _view.is_empty():
		_view = {"target": rig.target, "yaw": rig.yaw, "pitch": rig.pitch, "distance": rig.distance}
	var fwd := sim.pcs._fwd(e)
	var seat: Vector3 = e.slot.get("pos", e.pos)
	# Por cima do ombro livre: a chefia fica do outro lado do quadro, sem tapar a tela.
	var side := signf(fwd.cross(Vector3.UP).dot(sim.pcs.view_spot(e) - seat))
	rig.follow = null
	rig.yaw = atan2(-fwd.x, -fwd.z) - 0.5 * (side if side != 0.0 else 1.0)
	rig.pitch = deg_to_rad(-25.0)
	rig.look_at_point(seat + fwd * 0.45 + Vector3.UP * 1.05, 3.3)


func _caught(id: String) -> void:
	# Flagra merece tempo real, e a tela merece ser vista.
	if game.hud.speed_i > 1:
		game.hud.set_speed(1)
	Sfx.ui(self, "clique")
	if (sim.boss.pos as Vector3).distance_to(sim.by_id[id].pos) < 3.2:
		_lean(sim.by_id[id])


func _build(list: Array) -> void:
	for c: Node in _flow.get_children():
		c.queue_free()
	_keys.clear()
	for i in list.size():
		var o: Dictionary = list[i]
		var b := Button.new()
		b.text = "    " + str(o.nome)
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_override("font", UI.TITLE)
		b.add_theme_font_size_override("font_size", 19)
		b.accessibility_description = o.dica
		b.add_theme_stylebox_override("normal", UI.box(Color("28494b"), 2, Color.TRANSPARENT, 11, 4))
		b.add_theme_stylebox_override("hover", UI.box(UI.GOLD, 2, Color.TRANSPARENT, 11, 4))
		b.add_theme_stylebox_override("pressed", UI.box(UI.PAPER, 2, Color.TRANSPARENT, 11, 4))
		b.add_theme_color_override("font_hover_color", UI.INK)
		b.add_theme_color_override("font_pressed_color", UI.INK)
		b.draw.connect(func() -> void:
			b.draw_rect(Rect2(7, 9, 17, 18), UI.INK)
			b.draw_string(UI.NUMBERS, Vector2(7, 23), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 17, 13, UI.GOLD))
		b.mouse_entered.connect(func() -> void: _tip.text = o.dica)
		b.mouse_exited.connect(func() -> void: _tip.text = "")
		b.pressed.connect(choose.bind(str(o.id)))
		_flow.add_child(b)
		_keys.append({"id": str(o.id), "button": b})


func choose(id: String) -> void:
	if not visible_now():
		return
	var why := sim.pcs.act(id)
	_tip.text = why
	if why == "":
		Sfx.ui(self, "clique")


func key(code: int) -> bool:
	if not panel.visible or code < KEY_1 or code >= KEY_1 + _keys.size():
		return false
	choose(_keys[code - KEY_1].id)
	return true


func step(delta: float) -> void:
	var on := visible_now()
	if on != panel.visible:
		panel.visible = on
		_set = "?"
		if on:
			panel.pivot_offset = Vector2(panel.size.x * 0.5, panel.size.y)
			panel.create_tween().tween_property(panel, "scale", Vector2.ONE, 0.2).from(Vector2(0.92, 0.75)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not on:
		if not _view.is_empty() and sim.pcs.card.is_empty():
			var rig: CameraRig = game.rig
			if rig.is_management() and rig.follow == null and not rig.conversation.active:
				rig.yaw = _view.yaw
				rig.pitch = _view.pitch
				rig.look_at_point(_view.target, _view.distance)
			_view = {}
		return
	game.hud._action.modulate.a = 0.0
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.066
	var c: Dictionary = sim.pcs.card
	var e: Employee = sim.by_id[c.id]
	var pc: ComputerSystem = game.desk_state.pc
	var going: bool = c.mode == "indo"
	_doc.refresh(OFF if going else pc.work.screen_frame(e), pc.work.portal, sim.clock_text())
	_name.text = e.apelido
	var a: Dictionary = sim.pcs.data.apps.get(c.app, {})
	var since := int(e.mente.get("tela", {}).get("ha", 0)) if c.app != "" else 0
	match str(c.mode):
		"indo": _what.text = "Chegando de fininho. Se perceber, troca de tela."
		"trabalha": _what.text = "Trabalhando de verdade."
		"trocou": _what.text = "A tela mudou na hora em que você chegou."
		"junto": _what.text = "Vocês dois, na mesma tela."
		_: _what.text = "%s%s" % [a.get("nome", ""), "   ·   há %d min" % since if since > 0 else ""]
	var left := sim.pcs.minutes(e)
	_note.text = c.result if c.result != "" else (c.secret if c.secret != "" else ("Hoje: %d min trabalhando, %d min em outra coisa." % [maxi(0, roundi(e.trabalho_min_hoje - left)), roundi(left)] if not going else ""))
	_note.add_theme_color_override("font_color", UI.MINT if c.result != "" else (UI.VERMILION if c.secret != "" else UI.SOFT))
	var list := sim.pcs.options()
	var tag := ",".join(PackedStringArray(list.map(func(o: Dictionary) -> String: return o.id)))
	if tag != _set:
		_set = tag
		_tip.text = ""
		_build(list)
