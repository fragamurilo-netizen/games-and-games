extends Control
## Ações livres na tela: a paleta (G), as teclas diretas, a escolha do alvo, o medidor de caos e
## as três metas do dia. As regras ficam em sim.free e sim.goals.
const UI := preload("res://scripts/ui/office_theme.gd")
const COMIC := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const TINT := {"corpo": Color("82e2c8"), "voz": Color("ffbf44"), "contato": Color("f9b08e"), "arremesso": Color("9fd0ff"), "pesado": Color("ff633d")}
const HEAT := [Color("82e2c8"), Color("ffe07a"), Color("ff9b3d"), Color("ff4f37")]
const KEYS := {KEY_J: "pular", KEY_N: "dancar", KEY_Y: "gritar"}
const QUIET := 0.5

var game: Node
var sim: OfficeSim
var opened := false                 # já abriu a paleta alguma vez (tutorial)
var throwing := "bolinha"
var toggle := Button.new()
var palette := PanelContainer.new()
var card := PanelContainer.new()
var _who := Label.new()
var _tip := Label.new()
var _buttons := {}
var _rows: Array[Control] = []
var _gauge := Control.new()
var _stars := Control.new()
var _combo := Label.new()
var _shown := 0.0
var _next := 0.0
var _last_combo := 0
var _flash := 0.0
var _hover := ""


func bind(g: Node) -> void:
	game = g
	sim = g.sim
	name = "Zoeira"
	mouse_filter = MOUSE_FILTER_IGNORE
	game.hud._root.add_child(self)
	game.hud._root.move_child(self, 0)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_goal_card()
	_palette()
	sim.goals.changed.connect(_goals)
	sim.goals.completed.connect(func(_g: Dictionary) -> void:
		_flash = 1.0
		Sfx.ui(self, "meta"))
	_goals()


func rects() -> Array[Control]:
	return [toggle, palette, card]


func _text(parent: Control, value: String, px: int, tint := UI.TEXT, font: Font = UI.FACE) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


# ------------------------------------------------------------------ metas e caos

func _goal_card() -> void:
	add_child(card)
	card.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	card.offset_left = -384
	card.offset_right = -20
	card.offset_top = 158
	card.add_theme_stylebox_override("panel", UI.housing(16, 11))
	card.mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(head)
	_text(head, "METAS DE HOJE", 21, UI.GOLD, UI.TITLE).size_flags_horizontal = SIZE_EXPAND_FILL
	_stars.custom_minimum_size = Vector2(84, 26)
	_stars.mouse_filter = MOUSE_FILTER_IGNORE
	_stars.draw.connect(_draw_stars)
	head.add_child(_stars)
	for i in 3:
		var row := Control.new()
		row.custom_minimum_size = Vector2(0, 31)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.draw.connect(_draw_goal.bind(row, i))
		box.add_child(row)
		_rows.append(row)
	_gauge.custom_minimum_size = Vector2(0, 42)
	_gauge.mouse_filter = MOUSE_FILTER_IGNORE
	_gauge.draw.connect(_draw_gauge)
	box.add_child(_gauge)
	add_child(_combo)
	_combo.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_combo.offset_left = -250
	_combo.offset_right = 250
	_combo.offset_top = 150
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.pivot_offset = Vector2(250, 40)
	_combo.mouse_filter = MOUSE_FILTER_IGNORE
	_combo.add_theme_font_override("font", COMIC)
	_combo.add_theme_font_size_override("font_size", 62)
	_combo.add_theme_color_override("font_color", UI.GOLD)
	_combo.add_theme_color_override("font_outline_color", Color("7a1509"))
	_combo.add_theme_constant_override("outline_size", 14)
	_combo.hide()


static func _star(c: CanvasItem, at: Vector2, radius: float, tint: Color) -> void:
	var p := PackedVector2Array()
	for k in 10:
		p.append(at + Vector2.UP.rotated(TAU * k / 10.0) * (radius if k % 2 == 0 else radius * 0.45))
	c.draw_colored_polygon(p, tint)


func _draw_stars() -> void:
	for i in 3:
		_star(_stars, Vector2(14 + i * 28, 13), 12.0, UI.GOLD if i < sim.goals.stars() else Color("35565a"))


func _draw_goal(row: Control, i: int) -> void:
	if i >= sim.goals.goals.size():
		return
	var g: Dictionary = sim.goals.goals[i]
	var ok: bool = g.ok
	row.draw_rect(Rect2(0, 5, 19, 19), UI.MINT if ok else UI.WELL)
	if ok:
		row.draw_polyline(PackedVector2Array([Vector2(4, 14), Vector2(8, 19), Vector2(16, 9)]), UI.INK, 3, true)
	var note := "" if g.conta == "" or g.n <= 1 or ok else "%d/%d" % [int(g.feito), g.n]
	if g.fim != "" and not ok:
		note = "no fim"
	var room := row.size.x - 30 - (56 if note != "" else 0)
	var px := 17
	while px > 12 and UI.FACE.get_string_size(g.texto, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	row.draw_string(UI.FACE, Vector2(29, 21), g.texto, HORIZONTAL_ALIGNMENT_LEFT, room, px, Color("9fc2b9") if ok else UI.PAPER)
	if note != "":
		row.draw_string(UI.NUMBERS, Vector2(row.size.x - 58, 21), note, HORIZONTAL_ALIGNMENT_RIGHT, 58, 14, UI.GOLD)
	if note.contains("/"):
		row.draw_rect(Rect2(29, 27, row.size.x - 29, 2), Color("2a4a4e"))
		row.draw_rect(Rect2(29, 27, (row.size.x - 29) * clampf(g.feito / g.n, 0, 1), 2), UI.GOLD)


func _draw_gauge() -> void:
	var w := _gauge.size.x
	var heat: Color = HEAT[sim.free.level()]
	_gauge.draw_string(UI.TITLE, Vector2(0, 19), "CAOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.SOFT)
	var label := sim.free.level_name()
	var loss := roundi((1.0 - sim.free.focus()) * 100.0)
	if loss >= 3:
		label += "   ·   foco −%d%%" % loss
	_gauge.draw_string(UI.FACE, Vector2(50, 19), label, HORIZONTAL_ALIGNMENT_RIGHT, w - 50, 16, heat)
	_gauge.draw_rect(Rect2(0, 27, w, 11), UI.WELL)
	var full := w * _shown / 100.0
	for i in 24:
		var x := w * i / 24.0
		if x >= full:
			break
		var tint: Color = HEAT[clampi(i / 6, 0, 3)]
		if sim.free.at_war() and fmod(Time.get_ticks_msec() / 160.0 + i, 2.0) < 1.0:
			tint = UI.PAPER
		_gauge.draw_rect(Rect2(x + 1, 28, minf(w / 24.0 - 2, full - x), 9), tint)


func _goals() -> void:
	_stars.queue_redraw()
	for r in _rows:
		r.queue_redraw()


# ------------------------------------------------------------------ paleta

func _palette() -> void:
	add_child(toggle)
	toggle.name = "Zoeira"
	toggle.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	toggle.offset_left = 218
	toggle.offset_right = 388
	toggle.offset_top = -64
	toggle.offset_bottom = -14
	toggle.focus_mode = FOCUS_NONE
	toggle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	toggle.accessibility_name = "Ações livres"
	toggle.tooltip_text = "Pular, dançar, gritar, jogar coisas…   ·   G"
	for state: String in ["normal", "pressed", "hover", "focus"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggle.draw.connect(_draw_toggle)
	toggle.mouse_entered.connect(toggle.queue_redraw)
	toggle.mouse_exited.connect(toggle.queue_redraw)
	toggle.pressed.connect(toggle_palette)
	add_child(palette)
	palette.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	palette.grow_horizontal = GROW_DIRECTION_BOTH
	palette.grow_vertical = GROW_DIRECTION_BEGIN
	palette.offset_bottom = -78
	palette.offset_top = -78
	palette.add_theme_stylebox_override("panel", UI.housing(18, 13))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	palette.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_who.add_theme_font_override("font", UI.TITLE)
	_who.add_theme_font_size_override("font_size", 25)
	_who.add_theme_color_override("font_color", UI.PAPER)
	_who.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_who)
	_text(head, "Clique em alguém para mirar", 15, UI.SOFT)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	box.add_child(columns)
	for group: Dictionary in sim.free.data.grupos:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		col.custom_minimum_size.x = 176
		columns.add_child(col)
		var title := _text(col, str(group.nome).to_upper(), 18, TINT[group.id], UI.TITLE)
		title.add_theme_stylebox_override("normal", _underline(TINT[group.id]))
		for a: Dictionary in sim.free.data.acoes:
			if a.grupo == group.id:
				_option(col, a)
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.add_theme_color_override("font_color", UI.SOFT)
	_tip.text = "Passe o mouse para ver o efeito. Ações diferentes em sequência fazem combo."
	box.add_child(_tip)
	palette.hide()


static func _underline(tint: Color) -> StyleBoxFlat:
	var b := UI.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 2, 2)
	b.border_color = tint
	b.border_width_bottom = 3
	return b


func _option(parent: Control, a: Dictionary) -> void:
	var b := Button.new()
	b.name = a.id
	b.text = a.nome
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.custom_minimum_size.y = 34
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", UI.box(Color("1b383d"), 2, Color.TRANSPARENT, 10, 4))
	b.add_theme_stylebox_override("hover", UI.box(TINT[a.grupo], 2, Color.TRANSPARENT, 10, 4))
	b.add_theme_stylebox_override("pressed", UI.box(UI.PAPER, 2, Color.TRANSPARENT, 10, 4))
	b.add_theme_stylebox_override("disabled", UI.box(Color("142b30"), 2, Color.TRANSPARENT, 10, 4))
	b.add_theme_color_override("font_hover_color", UI.INK)
	b.add_theme_color_override("font_pressed_color", UI.INK)
	b.accessibility_description = a.dica
	if a.has("tecla"):
		b.draw.connect(func() -> void:
			var letter: String = a.tecla
			if a.get("objeto", "") != "" and a.id != throwing:
				return
			b.draw_rect(Rect2(b.size.x - 28, 7, 20, 20), UI.INK)
			b.draw_string(UI.NUMBERS, Vector2(b.size.x - 28, 22), letter, HORIZONTAL_ALIGNMENT_CENTER, 20, 14, UI.GOLD))
	b.mouse_entered.connect(func() -> void:
		_hover = a.id
		_describe())
	b.mouse_exited.connect(func() -> void:
		_hover = ""
		_describe())
	b.pressed.connect(use.bind(a.id))
	parent.add_child(b)
	_buttons[a.id] = b


func _draw_toggle() -> void:
	var on := palette.visible
	var bg := UI.VERMILION if not on else UI.PAPER
	if toggle.is_hovered():
		bg = bg.lightened(0.14)
	var s := toggle.size
	toggle.draw_colored_polygon(PackedVector2Array([Vector2(7, 4), Vector2(s.x, 4), Vector2(s.x - 7, s.y), Vector2(0, s.y)]), Color("03111190"))
	toggle.draw_colored_polygon(PackedVector2Array([Vector2(7, 0), Vector2(s.x, 0), Vector2(s.x - 7, s.y - 5), Vector2(0, s.y - 5)]), bg)
	# Bolinha de papel com riscos de velocidade.
	var c := Vector2(33, 23)
	for i in 3:
		toggle.draw_line(c + Vector2(-20 - i % 2 * 4, -8 + i * 8), c + Vector2(-12, -8 + i * 8), UI.INK, 2.5, true)
	var ball := PackedVector2Array()
	for k in 9:
		ball.append(c + Vector2.from_angle(TAU * k / 9.0) * (11.0 if k % 2 else 9.0))
	toggle.draw_colored_polygon(ball, UI.INK)
	toggle.draw_polyline(PackedVector2Array([c + Vector2(-6, -3), c + Vector2(1, 1), c + Vector2(4, -6)]), bg, 1.6, true)
	toggle.draw_string(COMIC, Vector2(53, 32), "ZOEIRA", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UI.INK)
	toggle.draw_rect(Rect2(s.x - 40, 11, 24, 24), UI.INK)
	toggle.draw_string(UI.NUMBERS, Vector2(s.x - 40, 29), "G", HORIZONTAL_ALIGNMENT_CENTER, 24, 18, bg)


func can_use() -> bool:
	return game._menu == null and game._editor == null and game._desk_overlay == null and game._chat_overlay == null and game.hud.visible \
		and not game.hud.modal_open() and not game.story.active and not game.lift.blocks_world() and not game.lift.is_offsite() and not game.scene_cut.busy \
		and (game.home_screen == null or not game.home_screen.visible) and not game.structure_panel.is_open() and not sim.day_over and sim.pending_event.is_empty() and not sim.response.serving()


func toggle_palette() -> void:
	if not palette.visible and not can_use():
		return
	palette.visible = not palette.visible
	opened = opened or palette.visible
	Sfx.ui(self, "clique")
	toggle.queue_redraw()
	_describe()
	_refresh()


## Quem vai levar: a pessoa marcada, senão a mais próxima.
func target(a := {}) -> String:
	if game.selected != "" and sim.free.reachable(sim.by_id.get(game.selected)):
		return game.selected
	return sim.free.nearest(7.5 if a.is_empty() or a.has("objeto") else 3.0)


func use(id: String) -> void:
	if not can_use():
		return
	var a: Dictionary = sim.free.actions[id]
	if a.has("objeto"):
		throwing = id
		for other: String in _buttons:
			_buttons[other].queue_redraw()
	var why := ""
	if a.has("confronto"):
		var who := target()
		if who == "":
			why = sim.free.data.avisos.sem_alvo
		else:
			why = sim.confrontation.start(a.confronto, who)
			if why == "":
				palette.hide()
				toggle.queue_redraw()
				game.rig.frame_group(sim.boss.pos)
				game.rig.follow = game.boss_w
	else:
		# Sem alvo marcado, grito e risada são para todo mundo ouvir.
		why = sim.free.perform(id, "" if a.alvo == "nao" or (a.alvo == "pode" and not a.has("objeto") and game.selected == "") else target(a))
	if why != "":
		_tip.text = why
		_tip.add_theme_color_override("font_color", UI.RED)
		if not palette.visible:
			sim._feed(why)
		return
	if game.hud.speed_i != 1:
		game.hud.set_speed(1)
	_describe()


func key(code: int) -> bool:
	if code == KEY_G:
		toggle_palette()
		return true
	if code == KEY_R:
		use(throwing)
		return true
	if KEYS.has(code):
		use(KEYS[code])
		return true
	if code == KEY_ESCAPE and palette.visible:
		toggle_palette()
		return true
	return false


func _describe() -> void:
	_tip.add_theme_color_override("font_color", UI.SOFT)
	if _hover == "":
		_tip.text = "Passe o mouse para ver o efeito. Ações diferentes em sequência fazem combo."
		return
	var a: Dictionary = sim.free.actions[_hover]
	_tip.text = str(a.dica) + ("   ·   R$ %d" % int(a.custo) if a.has("custo") and not a.dica.contains("R$") else "")


func _refresh() -> void:
	if not palette.visible:
		return
	var e: Employee = sim.by_id.get(target())
	_who.text = "Sem alvo por perto" if e == null else "Alvo: %s   ·   %s" % [e.apelido, e.feeling_word()]
	if e != null:
		var note := sim.free.mood_note(e)
		if note != "":
			_who.text += "   ·   " + note
	for id: String in _buttons:
		var a: Dictionary = sim.free.actions[id]
		_buttons[id].disabled = (a.alvo == "sim" and e == null) or sim.money < float(a.get("custo", 0))


func step(delta: float) -> void:
	var usable := can_use()
	toggle.visible = usable
	card.visible = usable and not game.hud._panel.visible
	if not usable and palette.visible:
		palette.hide()
	game.hud._action.modulate.a = 0.0 if palette.visible else 1.0
	_shown = move_toward(_shown, sim.free.chaos if not sim.free.at_war() else 100.0, delta * 40.0)
	_next -= delta
	if _next <= 0.0:
		_next = 0.15
		_gauge.queue_redraw()
		_refresh()
		for i in mini(3, sim.goals.goals.size()):
			if sim.goals.goals[i].conta == "pontos":
				_rows[i].queue_redraw()
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 0.8)
		card.modulate = Color.WHITE.lerp(Color(1.7, 1.5, 0.9), _flash)
	var combo: int = sim.free.combo
	if combo != _last_combo:
		if combo >= 2 and combo > _last_combo and usable:
			_combo.text = "COMBO ×%d" % combo
			_combo.show()
			_combo.modulate.a = 1.0
			_combo.scale = Vector2.ONE * 0.4
			var t := _combo.create_tween()
			t.tween_property(_combo, "scale", Vector2.ONE * (0.9 + 0.09 * combo), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_interval(0.7)
			t.tween_property(_combo, "modulate:a", 0.0, 0.3)
			Sfx.ui(self, "combo")
		_last_combo = combo
