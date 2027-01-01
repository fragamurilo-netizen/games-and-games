class_name BottomNav
extends PanelContainer
## A barra da carreira: as áreas pelo nome, sem ícones, e na ponta a tecla vermelha do tempo (AdvanceKey).
## Embaixo no celular em pé; em telas largas vira um trilho na lateral esquerda, com a tecla no pé.

signal tab_selected(tab: String)

const TABS_BY_ROLE := {
	"atleta": [
		["hub", "Início", "home"],
		["athlete_train", "Treino", "glove"],
		["rankings", "Ranking", "belt"],
		["athlete_offers", "Propostas", "mail"],
		["athlete_history", "Trajetória", "list"],
	],
	"empresario": [
		["hub", "Início", "home"],
		["team", "Equipe", "users"],
		["rankings", "Rankings", "belt"],
		["market", "Mercado", "swap"],
		["gym", "Academia", "shield"],
	],
	"presidente": [
		["hub", "Início", "home"],
		["events", "Eventos", "glove"],
		["rankings", "Rankings", "list"],
		["titles", "Cinturões", "belt"],
		["org", "Organização", "shield"],
	],
}
## Corpo das palavras: o maior em que todas cabem.
const WORD_MAX := 23
const WORD_MIN := 15
## Espaço de cada lado da palavra (o dedo acerta mais do que a letra ocupa).
const GAP := 7.0

var _buttons: Dictionary = {}
var _active := ""
var vertical := false
var role := ""
var key: AdvanceKey


func _ready() -> void:
	# Barra preta em todas as telas (desde a 1.67), com as cores do tema escuro.
	theme = Autoloads.dark_theme()
	key = AdvanceKey.new()
	set_role("empresario")
	resized.connect(_fit_words)


## Monta as palavras do papel (empresário, presidente ou atleta); nada muda se o papel é o mesmo.
func set_role(r: String) -> void:
	if r == role:
		return
	role = r
	_buttons.clear()
	var row := _fresh_row()
	for t: Array in TABS_BY_ROLE.get(r, TABS_BY_ROLE["empresario"]):
		var b := Button.new()
		b.theme_type_variation = "NavButton"
		b.text = I18n.t(t[1]).to_upper()
		b.add_theme_font_override(&"font", Fonts.cut(800.0, 66.0))
		for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
			b.add_theme_stylebox_override(state, _word_box())
		b.add_theme_color_override(&"font_color", UIColors.D_MUTED)
		b.add_theme_color_override(&"font_hover_color", UIColors.D_TEXT)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		var tab: String = t[0]
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			tab_selected.emit(tab))
		row.add_child(b)
		_buttons[tab] = b
	_place_key(row)
	if is_inside_tree():
		set_vertical(vertical)
		select(_active)


static func _word_box() -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = GAP
	box.content_margin_right = GAP
	return box


## Troca a fileira (deitada ou em pé) sem perder as palavras nem a tecla.
func _fresh_row() -> BoxContainer:
	var old := get_node_or_null(^"Row")
	if old != null:
		if key != null and key.get_parent() == old:
			old.remove_child(key)
		remove_child(old)
		old.queue_free()
	var row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override(&"separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.resized.connect(queue_redraw)
	return row


func _place_key(row: BoxContainer) -> void:
	if vertical:
		var push := Control.new()
		push.name = "Push"
		push.size_flags_vertical = Control.SIZE_EXPAND_FILL
		push.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(push)
	row.add_child(key)


## Lateral (true) ou embaixo (false).
func set_vertical(on: bool) -> void:
	vertical = on
	var old: BoxContainer = get_node(^"Row")
	if (old is VBoxContainer) != on:
		for b: Button in _buttons.values():
			old.remove_child(b)
		var row := _fresh_row()
		for b: Button in _buttons.values():
			row.add_child(b)
		_place_key(row)
	custom_minimum_size = Vector2(UILayout.RAIL_W, 0) if on else Vector2.ZERO
	var short := UILayout.viewport.y < 720.0
	var bar := StyleBoxFlat.new()
	bar.bg_color = UIColors.INK
	bar.border_color = UIColors.INK_LINE
	if on:
		bar.border_width_right = 1
		bar.content_margin_left = 10
		bar.content_margin_top = 4 if short else 14
		bar.content_margin_bottom = 10
	else:
		bar.border_width_top = 1
		bar.content_margin_left = 9
	add_theme_stylebox_override(&"panel", bar)
	for b: Button in _buttons.values():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if on else HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(0, (58 if UILayout.viewport.y < 560.0 else (66 if short else 76)) if on else UITokens.H_NAV)
	key.custom_minimum_size = Vector2(0, 84 if short else 104) if on else Vector2(AdvanceKey.AWAIT, 0)
	key.size_flags_vertical = Control.SIZE_SHRINK_END if on else Control.SIZE_EXPAND_FILL
	_fit_words.call_deferred()
	queue_redraw()


## Todas as palavras no mesmo corpo, o maior em que a fileira inteira cabe. Cada uma ocupa o espaço do
## próprio nome: "Início" não precisa da largura de "Organização".
func _fit_words() -> void:
	if _buttons.is_empty() or size.x < 40.0:
		return
	var font := Fonts.cut(800.0, 66.0)
	var px := WORD_MAX + (3 if vertical else 0)
	var room := size.x - 20.0 if vertical else size.x - 12.0 - (AdvanceKey.AWAIT if key.visible else 0.0)
	while px > WORD_MIN:
		var need := 0.0
		for b: Button in _buttons.values():
			var w := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + GAP * 2.0
			need = maxf(need, w) if vertical else need + w
		if need <= room:
			break
		px -= 1
	for b: Button in _buttons.values():
		b.add_theme_font_size_override(&"font_size", px)
		b.size_flags_stretch_ratio = 1.0 if vertical else maxf(1.0, font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + GAP * 2.0)
	queue_redraw()


## A tecla do tempo acompanha a semana, as lutas e a tela à vista.
func sync_key(w: GameWorld, screen: BaseScreen) -> void:
	var had := key.visible
	key.sync(w, screen)
	if had != key.visible:
		_fit_words.call_deferred()


func select(tab: String) -> void:
	for k: String in _buttons:
		_buttons[k].set_pressed_no_signal(k == tab)
		(_buttons[k] as Button).add_theme_color_override(&"font_pressed_color", Color.WHITE)
	# A marca desliza da palavra de antes até a nova.
	if _buttons.has(_active) and _buttons.has(tab) and tab != _active and Anim.on() and is_visible_in_tree():
		_from = _mark_rect(_active)
		_slide = 0.0
		if _slide_tw != null and _slide_tw.is_valid():
			_slide_tw.kill()
		_slide_tw = create_tween()
		_slide_tw.tween_method(func(v: float):
			_slide = v
			queue_redraw(), 0.0, 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active = tab
	queue_redraw()


var _slide := 1.0
var _from := Rect2()
var _slide_tw: Tween


## A tira fina sob a palavra, do tamanho dela.
func _mark_rect(tab: String) -> Rect2:
	var b: Button = _buttons[tab]
	var at := b.position + (get_node(^"Row") as Control).position
	var px := b.get_theme_font_size(&"font_size")
	var wide := Fonts.cut(800.0, 66.0).get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x + GAP if vertical else at.x + (b.size.x - wide) * 0.5
	return Rect2(x - 3.0, at.y + b.size.y * 0.5 + px * 0.5 + 3.0, wide + 6.0, 6.0)


func _draw() -> void:
	if not _buttons.has(_active):
		return
	var to := _mark_rect(_active)
	if _slide < 1.0:
		to = Rect2(_from.position.lerp(to.position, _slide), _from.size.lerp(to.size, _slide))
	TapeBox.paint(get_canvas_item(), to, UIColors.L_RED, 3.0, 0.0, 0.0, false)
