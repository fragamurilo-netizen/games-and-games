class_name StartPicker
extends Control
## Partida nova, depois do criador de personagem: onde e em que hora começar.
## Os lugares e horários vêm de data/ui/inicio.json. Emite "confirmed" com {"inicio", "hora_inicio"}.

signal confirmed(choice: Dictionary)
signal canceled

const UI := preload("res://scripts/ui/aurora.gd")
const DATA := "res://data/ui/inicio.json"

var _places: Array = []
var _hours: Array = []
var _place_cards: Array[ChoiceCard] = []
var _hour_buttons: Array[Button] = []
var _place := 0
var _hour := 0
var _go: Button


func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else {}
	if d is Dictionary:
		_places = (d as Dictionary).get("lugares", [])
		_hours = (d as Dictionary).get("horarios", [])
	var bg := ColorRect.new()
	bg.color = Color(UI.INK, 0.82)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(20, UI.INK, UI.EDGE, 38, 30))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -700
	panel.offset_right = 700
	panel.offset_top = -330
	panel.offset_bottom = 330
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	panel.add_child(col)
	col.add_child(UI.brand("ONDE COMEÇAR"))
	col.add_child(UI.label("Escolha o ponto de partida e a hora do primeiro dia. Dá para ir a qualquer lugar depois.", UI.BODY, 22, UI.DIM))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(cards)
	for i in _places.size():
		var p: Dictionary = _places[i]
		var card := ChoiceCard.new(String(p.get("icone", "pino")), String(p.get("nome", "")), String(p.get("texto", "")), 312.0, 290.0)
		card.pressed.connect(_pick_place.bind(i))
		card.focus_entered.connect(_pick_place.bind(i))
		cards.add_child(card)
		_place_cards.append(card)
	col.add_child(UI.rule())
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	col.add_child(hrow)
	var hl := UI.label("HORA DE CHEGADA", UI.HEAD, 30, UI.TEAL)
	hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hl.custom_minimum_size.x = 260
	hrow.add_child(hl)
	for i in _hours.size():
		var h: Dictionary = _hours[i]
		var b := UI.button("        %s  ·  %02d:00" % [String(h.get("nome", "")), int(h.get("hora", 7))], _pick_hour.bind(i))
		b.custom_minimum_size = Vector2(230, 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var g := HudIcons.Glyph.new(String(h.get("icone", "relogio")), UI.GOLD, 24.0)
		g.position = Vector2(18, 17)
		b.add_child(g)
		hrow.add_child(b)
		_hour_buttons.append(b)
	col.add_spacer(false)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	var note := UI.label("Esc volta ao personagem", UI.BODY, 21, UI.DIM)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(note)
	footer.add_spacer(false)
	var back := UI.button("Voltar", func() -> void: canceled.emit())
	back.custom_minimum_size.x = 200
	footer.add_child(back)
	_go = UI.button("Começar", _confirm, true)
	_go.custom_minimum_size.x = 260
	footer.add_child(_go)
	col.add_child(footer)
	_pick_place(0)
	_pick_hour(0)
	if not _place_cards.is_empty():
		_place_cards[0].grab_focus.call_deferred()


func _pick_place(i: int) -> void:
	_place = i
	for k in _place_cards.size():
		_place_cards[k].picked = k == i


func _pick_hour(i: int) -> void:
	_hour = i
	for k in _hour_buttons.size():
		var on := k == i
		_hour_buttons[k].add_theme_stylebox_override("normal", UI.tile(Color("154143"), UI.TEAL) if on else UI.tile(UI.TILE))
		_hour_buttons[k].add_theme_color_override("font_color", UI.TEAL if on else UI.TXT)


func choice() -> Dictionary:
	var out := {}
	if _place < _places.size():
		out["inicio"] = String((_places[_place] as Dictionary).get("id", "praca"))
	if _hour < _hours.size():
		out["hora_inicio"] = float((_hours[_hour] as Dictionary).get("hora", 7))
	return out


func _confirm() -> void:
	confirmed.emit(choice())


func _input(ev: InputEvent) -> void:
	if visible and ev.is_action_pressed("ui_cancel"):
		canceled.emit()
		get_viewport().set_input_as_handled()
