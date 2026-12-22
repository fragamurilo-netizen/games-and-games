extends Control
## Conflito em andamento: quem contra quem, o calor da discussão e o que a chefia pode fazer.
## As regras ficam em sim.brawls; aqui só leitura e botões (teclas 1 a 6).
const UI := preload("res://scripts/ui/office_theme.gd")
const COMIC := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const COOL := Color("82e2c8")
const HOT := Color("ff4f37")
const FAR := 3.0

var game: Node
var sim: OfficeSim
var panel := PanelContainer.new()
var _face := Control.new()
var _tip := Label.new()
var _row := HBoxContainer.new()
var _keys: Array[Dictionary] = []      # o que cada tecla numérica faz agora
var _shown := 0.0
var _set := ""
var _pulse := 0.0
var _next := 0.0
var _seen := {}                        # cena que já chamou a atenção


func bind(g: Node) -> void:
	game = g
	sim = g.sim
	name = "Conflito"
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
	var skin := UI.housing(18, 12)
	skin.border_color = HOT
	skin.border_width_bottom = 4
	panel.add_theme_stylebox_override("panel", skin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_face.custom_minimum_size = Vector2(700, 74)
	_face.mouse_filter = MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	box.add_child(_face)
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_row)
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.add_theme_color_override("font_color", UI.SOFT)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_tip)
	panel.hide()
	sim.brawls.changed.connect(_changed)


func rects() -> Array[Control]:
	return [panel]


func visible_now() -> bool:
	return not sim.brawls.fight.is_empty() and sim.brawls.fight.stage != "indo" and game.play.can_use() and not game.play.palette.visible


func center() -> Vector3:
	return sim.brawls._at(sim.brawls.fight.a).lerp(sim.brawls._at(sim.brawls.fight.b), 0.5)


func _changed() -> void:
	var f := sim.brawls.fight
	if f.is_empty() or f.stage == "indo" or is_same(f, _seen):
		return
	_seen = f
	# A confusão merece tempo real.
	if game.hud.speed_i > 1:
		game.hud.set_speed(1)


func _options() -> Array:
	var f := sim.brawls.fight
	if f.boss:
		return sim.brawls.data.defesa
	var out: Array = []
	if (sim.boss.pos as Vector3).distance_to(center()) > FAR:
		out.append({"id": "_ir", "nome": "Correr até lá", "dica": "De longe você só grita. De perto dá para separar ou acalmar."})
	for o: Dictionary in sim.brawls.data.intervir:
		if out.is_empty() or not o.id in ["separar", "conversar"]:
			out.append(o)
	return out


func _build(list: Array) -> void:
	for c: Node in _row.get_children():
		c.queue_free()
	_keys.clear()
	for i in list.size():
		var o: Dictionary = list[i]
		var b := Button.new()
		b.text = "    " + str(o.nome)
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_font_override("font", UI.TITLE)
		b.add_theme_font_size_override("font_size", 21)
		b.accessibility_description = o.dica
		b.add_theme_stylebox_override("normal", UI.box(Color("28494b"), 2, Color.TRANSPARENT, 13, 6))
		b.add_theme_stylebox_override("hover", UI.box(UI.GOLD, 2, Color.TRANSPARENT, 13, 6))
		b.add_theme_stylebox_override("pressed", UI.box(UI.PAPER, 2, Color.TRANSPARENT, 13, 6))
		b.add_theme_stylebox_override("disabled", UI.box(Color("16292d"), 2, Color.TRANSPARENT, 13, 6))
		b.add_theme_color_override("font_hover_color", UI.INK)
		b.add_theme_color_override("font_pressed_color", UI.INK)
		b.draw.connect(func() -> void:
			b.draw_rect(Rect2(8, 11, 19, 20), UI.INK)
			b.draw_string(UI.NUMBERS, Vector2(8, 26), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 19, 14, UI.GOLD))
		b.mouse_entered.connect(func() -> void:
			_say(o.dica))
		b.mouse_exited.connect(func() -> void:
			_say(""))
		b.pressed.connect(choose.bind(str(o.id)))
		_row.add_child(b)
		_keys.append({"id": str(o.id), "button": b})


func _say(text: String, bad := false) -> void:
	var f := sim.brawls.fight
	if text == "" and not f.is_empty():
		text = "%s quer resolver com você. Agora." % sim.brawls._name(f.a) if f.boss else "Motivo: %s." % sim.brawls._motive(f.motive).nome
	_tip.text = text
	_tip.add_theme_color_override("font_color", UI.RED if bad else UI.SOFT)


func choose(id: String) -> void:
	if not visible_now():
		return
	if id == "_ir":
		var at := center()
		sim.boss.sentado = false
		sim.boss_walk_to(_spot(at), true)
		game.rig.frame_group(at, 1.2)
		_say("Você está indo para lá.")
		return
	var why := sim.brawls.step_in(id)
	if why != "":
		_say(why, true)
		return
	Sfx.ui(self, "clique")
	_pulse = 1.0
	if not sim.brawls.fight.is_empty():
		game.rig.frame_group(center(), 1.2)


## Um lugar livre a um passo da roda, do lado de onde a chefia vem.
func _spot(at: Vector3) -> Vector3:
	var from: Vector3 = (sim.boss.pos as Vector3) - at
	var spot: Vector3 = sim.free._ring_spot(at, atan2(from.x, from.z), 1.25)
	return spot if spot.is_finite() else at


func key(code: int) -> bool:
	if not panel.visible or code < KEY_1 or code >= KEY_1 + _keys.size():
		return false
	var k: Dictionary = _keys[code - KEY_1]
	if not k.button.disabled:
		choose(k.id)
	return true


func step(delta: float) -> void:
	var on := visible_now()
	if on != panel.visible:
		panel.visible = on
		_set = ""
		if on:
			panel.pivot_offset = Vector2(panel.size.x * 0.5, panel.size.y)
			panel.create_tween().tween_property(panel, "scale", Vector2.ONE, 0.2).from(Vector2(0.9, 0.7)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not on:
		return
	game.hud._action.modulate.a = 0.0
	_shown = move_toward(_shown, float(sim.brawls.fight.heat), delta * 0.9)
	_pulse = maxf(0.0, _pulse - delta * 2.5)
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.08
	var list := _options()
	var tag := ",".join(PackedStringArray(list.map(func(o: Dictionary) -> String: return o.id)))
	if tag != _set:
		_set = tag
		_build(list)
		_say("")
	for k: Dictionary in _keys:
		var used := float(sim.brawls.fight.used.get(k.id, -9999.0))
		k.button.disabled = used > sim.abs_min - (3.0 if k.id in ["separar", "gritar", "conversar"] else 999.0)
	_face.queue_redraw()


func _draw_face() -> void:
	var f := sim.brawls.fight
	if f.is_empty():
		return
	var w := _face.size.x
	var mid := w * 0.5
	var shake := Vector2.ZERO
	if f.stage == "briga":
		var t := Time.get_ticks_msec() / 1000.0
		shake = Vector2(sin(t * 47.0), cos(t * 39.0)) * 1.6
	var left: String = sim.brawls._name(f.a).to_upper()
	var right: String = "VOCÊ" if f.boss else sim.brawls._name(f.b).to_upper()
	_face.draw_string(COMIC, Vector2(0, 31) + shake, left, HORIZONTAL_ALIGNMENT_RIGHT, mid - 40, 32, UI.PAPER)
	_face.draw_string(COMIC, Vector2(mid + 40, 31) - shake, right, HORIZONTAL_ALIGNMENT_LEFT, mid - 40, 32, UI.PAPER)
	# Estrela de impacto com o "×" no meio.
	var star := PackedVector2Array()
	var big := 25.0 + 5.0 * _pulse + (2.5 * sin(Time.get_ticks_msec() / 70.0) if f.stage == "briga" else 0.0)
	for k in 18:
		star.append(Vector2(mid, 21) + Vector2.from_angle(TAU * k / 18.0 + 0.1) * (big if k % 2 == 0 else big * 0.66))
	_face.draw_colored_polygon(star, HOT if f.stage in ["briga", "separa"] else UI.GOLD)
	_face.draw_string(COMIC, Vector2(mid - 20, 31), "×", HORIZONTAL_ALIGNMENT_CENTER, 40, 30, UI.INK)
	# Calor: do cumprimento ao soco.
	var y := 47.0
	_face.draw_rect(Rect2(0, y, w, 12), UI.WELL)
	var cells := 40
	for i in cells:
		var k := float(i) / cells
		if k >= _shown:
			break
		_face.draw_rect(Rect2(w * k + 1, y + 1, w / cells - 2, 10), COOL.lerp(UI.GOLD, minf(1.0, k * 2.0)).lerp(HOT, clampf(k * 2.0 - 1.0, 0.0, 1.0)))
	for mark: Array in [[sim.brawls.data.calor.empurra, "empurrão"], [sim.brawls.data.calor.soco, "soco"]]:
		var x := w * float(mark[0])
		_face.draw_line(Vector2(x, y - 2), Vector2(x, y + 14), UI.PAPER, 2)
		_face.draw_string(UI.FACE, Vector2(x + 4, y + 26), mark[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.SOFT)
	_face.draw_string(UI.FACE, Vector2(0, y + 26), str(sim.brawls.data.fases[f.stage]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HOT if f.stage == "briga" else UI.GOLD)
