extends Control
## Ensina jogando: um passo por vez na primeira partida, dicas que aparecem uma única vez quando
## a situação acontece e a folha de ajuda (F1). Textos e condições em data/tutorial.json.
const UI := preload("res://scripts/ui/office_theme.gd")

var game: Node
var sim: OfficeSim
var data: Dictionary = DB._read("tutorial.json", {})
var step_i := -1                       # -1 = tutorial encerrado
var card := PanelContainer.new()
var sheet := ColorRect.new()
var _title := Label.new()
var _body := Label.new()
var _count := Label.new()
var _ok := Button.new()
var _skip := Button.new()
var _tips: Array[String] = []
var _seen: Array = []
var _tip_left := 0.0
var _from := Vector3.ZERO
var _done := {}


func bind(g: Node) -> void:
	game = g
	sim = g.sim
	name = "Tutorial"
	mouse_filter = MOUSE_FILTER_IGNORE
	game.hud._root.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_seen = str(GameOptions.get_value("dicas")).split(",", false)
	_card()
	_help()
	_from = sim.boss.pos
	if not GameOptions.get_value("tutorial_ok"):
		step_i = 0
	sim.free.performed.connect(_on_free)
	_show_step()


func _label(l: Label, px: int, tint: Color, font: Font = UI.FACE) -> void:
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.mouse_filter = MOUSE_FILTER_IGNORE


func _card() -> void:
	add_child(card)
	card.position = Vector2(28, 206)
	card.custom_minimum_size.x = 372
	var paper := UI.box(UI.PAPER, 2, Color.TRANSPARENT, 18, 14)
	paper.border_width_left = 7
	paper.border_color = UI.VERMILION
	paper.shadow_color = Color("0311118f")
	paper.shadow_size = 7
	paper.shadow_offset = Vector2(0, 5)
	card.add_theme_stylebox_override("panel", paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	card.add_child(box)
	_label(_count, 14, Color("9a4a2c"), UI.NUMBERS)
	_label(_title, 28, UI.INK, UI.TITLE)
	_label(_body, 18, Color("2c4a4d"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 330
	for l: Label in [_count, _title, _body]:
		box.add_child(l)
	var row := HBoxContainer.new()
	box.add_child(row)
	_ok.text = "Entendi"
	UI.primary(_ok)
	_ok.pressed.connect(_press_ok)
	_skip.text = "Pular tutorial"
	_skip.flat = true
	_skip.add_theme_color_override("font_color", Color("6d5a44"))
	_skip.add_theme_color_override("font_hover_color", UI.INK)
	_skip.pressed.connect(func() -> void: _finish())
	for b: Button in [_ok, _skip]:
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		row.add_child(b)
	card.hide()


func _help() -> void:
	add_child(sheet)
	sheet.color = Color("03171be0")
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.housing(34, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "COMO JOGAR"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(title, 40, UI.GOLD, UI.TITLE)
	head.add_child(title)
	var again := Button.new()
	again.text = "Refazer tutorial"
	again.pressed.connect(func() -> void:
		sheet.hide()
		restart())
	head.add_child(again)
	var close := Button.new()
	close.text = "Fechar (F1)"
	close.pressed.connect(sheet.hide)
	UI.primary(close)
	head.add_child(close)
	var goal := Label.new()
	goal.text = "Mantenha o caixa no azul entregando projetos, cumpra as três metas do dia e descubra até onde a equipe aguenta você."
	_label(goal, 19, UI.SOFT)
	box.add_child(goal)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 46)
	grid.add_theme_constant_override("v_separation", 18)
	box.add_child(grid)
	for group: Array in data.ajuda:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		col.custom_minimum_size.x = 540
		grid.add_child(col)
		var t := Label.new()
		t.text = str(group[0]).to_upper()
		_label(t, 23, UI.MINT, UI.TITLE)
		col.add_child(t)
		for line: Array in group[1]:
			var row := HBoxContainer.new()
			col.add_child(row)
			var k := Label.new()
			k.text = line[0]
			k.custom_minimum_size.x = 170
			_label(k, 17, UI.GOLD, UI.TITLE)
			row.add_child(k)
			var d := Label.new()
			d.text = line[1]
			_label(d, 17, UI.PAPER)
			row.add_child(d)
	sheet.hide()


func toggle_help() -> void:
	sheet.visible = not sheet.visible


func restart() -> void:
	GameOptions.set_value("tutorial_ok", false)
	_done.clear()
	_from = sim.boss.pos
	step_i = 0
	_show_step()


func _finish() -> void:
	step_i = -1
	GameOptions.set_value("tutorial_ok", true)
	card.hide()


func _press_ok() -> void:
	if _tip_left > 0.0:
		_tip_left = 0.0
		_show_step()
	elif step_i >= 0:
		_advance()


func _advance() -> void:
	step_i += 1
	Sfx.ui(self, "combo")
	if step_i >= data.passos.size():
		_finish()
	else:
		_show_step()


func _show_step() -> void:
	if step_i < 0:
		card.hide()
		return
	var s: Dictionary = data.passos[step_i]
	_count.text = "PASSO %d DE %d" % [step_i + 1, data.passos.size()]
	_title.text = s.titulo
	_body.text = s.texto
	_ok.visible = s.quando == "ok"
	_skip.visible = true
	_pop()


func _pop() -> void:
	card.show()
	card.reset_size()
	card.pivot_offset = Vector2(0, 40)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.2).from(Vector2(0.86, 0.86)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Uma dica de situação, uma vez por jogador.
func tip(id: String) -> void:
	if id in _seen or id in _tips or not data.dicas.has(id):
		return
	_tips.append(id)


func _on_free(id: String, tally: Dictionary) -> void:
	if sim.free.actions.has(id) and sim.free.actions[id].has("objeto"):
		_done.arremesso = true
	if id == "guerra":
		tip("guerra")
	if tally.get("irritou", 0) > 0 and tally.get("alvo", "") != "":
		tip("rancor")
	if sim.free.combo >= 3:
		tip("combo")
	if sim.free.marks.size() >= 6:
		tip("sujeira")


func _met(what: String) -> bool:
	match what:
		"andou": return (sim.boss.pos as Vector3).distance_to(_from) > 1.5
		"ficha": return game.selected != ""
		"falou": return not sim.goals._talked.is_empty() or game._chat_overlay != null
		"paleta": return game.play.opened
		"arremesso": return _done.has("arremesso")
		"projetos": return game._desk_overlay != null
	return false


func step(delta: float) -> void:
	if int(sim.report.get("queixas", 0)) > 0:
		tip("queixa")
	if sim.free.focus() < 0.9:
		tip("bagunca")
	var free: bool = game.play.can_use()
	visible = free or sheet.visible
	if not free and not sheet.visible:
		# O passo dos projetos se cumpre com a tela do computador aberta.
		if step_i >= 0 and _tip_left <= 0.0 and _met(data.passos[step_i].quando):
			_advance()
		return
	if _tip_left > 0.0:
		_tip_left -= delta
		if _tip_left <= 0.0:
			_show_step()
		return
	if step_i >= 0:
		if _met(data.passos[step_i].quando):
			_advance()
		return
	if not _tips.is_empty():
		var id: String = _tips.pop_front()
		_seen.append(id)
		GameOptions.set_value("dicas", ",".join(PackedStringArray(_seen)))
		var d: Dictionary = data.dicas[id]
		_count.text = "DICA"
		_title.text = d.titulo
		_body.text = d.texto
		_ok.show()
		_skip.hide()
		_tip_left = 14.0
		_pop()
