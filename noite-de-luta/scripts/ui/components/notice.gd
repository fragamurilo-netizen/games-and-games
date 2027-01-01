class_name Notice
extends PanelContainer
## Aviso do que acabou de acontecer: uma tira de fita colada na beira da tela, do tamanho da frase. Branca
## no que deu certo ou só informa, vermelha no que não deu. Não segura o toque e sai sozinha.

const INK := UIColors.L_TEXT

var _tint := UIColors.D_TEXT
var _grow := 1.0
var _flow: HFlowContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var air := StyleBoxEmpty.new()
	air.content_margin_left = 22
	air.content_margin_right = 24
	air.content_margin_top = 11
	air.content_margin_bottom = 12
	add_theme_stylebox_override(&"panel", air)
	_flow = HFlowContainer.new()
	_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flow.add_theme_constant_override(&"h_separation", 16)
	_flow.add_theme_constant_override(&"v_separation", 2)
	add_child(_flow)


## `room` é a largura livre: frase maior que ela quebra em duas linhas.
static func make(text: String, bad: bool, room: float) -> Notice:
	var n := Notice.new()
	n._tint = UIColors.L_RED if bad else UIColors.D_TEXT
	n.say(text, 700.0, 92.0, 23, Color.WHITE if bad else INK)
	n._settle(room)
	return n


## Um nome curto e o que importa: "Conquista  PRIMEIRA VITÓRIA".
static func named(title: String, text: String, room: float) -> Notice:
	var n := Notice.new()
	n.say(title, 620.0, 94.0, 21, UIColors.L_MUTED)
	n.say(text.to_upper(), 860.0, 72.0, 25, INK)
	n._settle(room)
	return n


## A semana nova e o que mudou nela, lado a lado. `lines` = [[texto, cor], ...].
static func week(title: String, lines: Array, room: float) -> Notice:
	var n := Notice.new()
	n.say(title.to_upper(), 860.0, 72.0, 25, INK)
	for ln: Array in lines:
		var tone := INK
		if ln.size() > 1 and (ln[1] as Color).a > 0.0 and (ln[1] as Color).s > 0.25:
			tone = UIColors.readable_on(ln[1], [UIColors.D_TEXT], 4.6)
		n.say(String(ln[0]), 700.0, 90.0, 22, tone)
	n._settle(room)
	return n


func say(text: String, weight: float, width: float, px: int, tone: Color) -> void:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", Fonts.cut(weight, width))
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", tone)
	_flow.add_child(l)


## Largura da frase inteira, até o limite: aí ela quebra (a linha e, se for uma frase só, o texto).
func _settle(room: float) -> void:
	var box := get_theme_stylebox(&"panel").get_minimum_size().x
	var most := maxf(120.0, room - box)
	var need := 0.0
	for l: Label in _flow.get_children():
		var w := l.get_theme_font(&"font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x + 2.0
		if w > most:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = most
			w = most
		need += w + (16.0 if need > 0.0 else 0.0)
	_flow.custom_minimum_size.x = minf(need, most)


func _ready() -> void:
	if not Anim.on():
		return
	_grow = 0.0
	_flow.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_method(func(v: float):
		_grow = v
		queue_redraw(), 0.0, 1.0, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(_flow, "modulate:a", 1.0, 0.08).set_delay(0.06)


## Some depois de `hold` segundos.
func leave(hold: float) -> void:
	var tw := create_tween()
	tw.tween_interval(hold)
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.tween_callback(queue_free)


func _draw() -> void:
	TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size), _tint, 8.0, 0.0, 0.0, true, Vector2.ZERO, _grow)
