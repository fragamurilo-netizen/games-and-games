class_name DownScreen
extends Control
## Tela de volta ao jogo depois de apagar, se afogar, cair do cavalo ou ser preso: o que
## aconteceu e para onde voltar (hospital ou UPA mais perto, casa, delegacia, último salvamento).
## O game_root monta as opções (down_options) e recebe a escolhida pelo Callable.

const UI := preload("res://scripts/ui/aurora.gd")
const TITLES := {
	"preso": ["PRESO", "A polícia te levou. A fiança sai do seu saldo."],
	"afogado": ["VOCÊ SE AFOGOU", "Alguém te tirou da água a tempo."],
	"queda do cavalo": ["VOCÊ CAIU DO CAVALO", "A queda te apagou por algumas horas."],
	"morto": ["VOCÊ APAGOU", "Os ferimentos te derrubaram. Seis horas se passam até você acordar."],
}

var _done: Callable
var _opts: Array = []
var _cards: Array[ChoiceCard] = []
var _title: Label
var _sub: Label
var _row: HBoxContainer


func _ready() -> void:
	theme = UI.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.03, 0.86)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -720
	col.offset_right = 720
	col.offset_top = -300
	col.offset_bottom = 300
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	add_child(col)
	_title = UI.label("", UI.HEAD, 92, Color("ff6b6b"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_sub = UI.label("", UI.BODY, 24, UI.DIM)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	col.add_child(gap)
	var ask := UI.label("ONDE VOCÊ ACORDA", UI.HEAD, 30, UI.TEAL)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(ask)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 20)
	col.add_child(_row)


func open(kind: String, opts: Array, done: Callable) -> void:
	_done = done
	_opts = opts
	var t: Array = TITLES.get(kind, TITLES["morto"])
	_title.text = t[0]
	_title.add_theme_color_override("font_color", Color("8fb8ff") if kind == "preso" else Color("ff6b6b"))
	_sub.text = t[1]
	for c in _cards:
		c.queue_free()
	_cards.clear()
	for i in opts.size():
		var o: Dictionary = opts[i]
		var card := ChoiceCard.new(String(o.get("icone", "pino")), String(o.get("nome", "")), String(o.get("texto", "")), 330.0, 270.0)
		card.pressed.connect(_choose.bind(i))
		_row.add_child(card)
		_cards.append(card)
	_cards[0].picked = true
	visible = true
	get_tree().paused = true
	_cards[0].grab_focus.call_deferred()


func _choose(i: int) -> void:
	visible = false
	get_tree().paused = false
	var cb := _done
	_done = Callable()
	if cb.is_valid():
		cb.call(_opts[i])
