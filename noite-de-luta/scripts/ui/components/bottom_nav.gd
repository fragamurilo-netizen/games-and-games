class_name BottomNav
extends PanelContainer
## Navegação principal: Início · Equipe · Rankings · Mercado · Academia. Embaixo no celular em
## retrato; em telas largas vira um trilho estreito na lateral esquerda.

signal tab_selected(tab: String)

const TABS_BY_ROLE := {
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

var _buttons: Dictionary = {}
var _active := ""
var vertical := false
var role := ""


func _ready() -> void:
	# Barra preta em todas as telas (desde a 1.67): ícones e nomes claros do tema escuro.
	theme = Autoloads.dark_theme()
	set_role("empresario")


## Monta os botões do papel (empresário ou presidente); nada muda se o papel é o mesmo.
func set_role(r: String) -> void:
	if r == role:
		return
	role = r
	var old := get_node_or_null("Row")
	if old != null:
		remove_child(old)
		old.queue_free()
	_buttons.clear()
	var row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override(&"separation", 6 if vertical else 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for t in TABS_BY_ROLE.get(r, TABS_BY_ROLE["empresario"]):
		var b := Button.new()
		b.theme_type_variation = "NavButton"
		b.text = t[1]
		b.icon = UIKit.icon(t[2])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, UITokens.H_NAV - 8)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		UIKit.press_fx(b, null, 0.92)
		var tab: String = t[0]
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			tab_selected.emit(tab))
		row.add_child(b)
		_buttons[tab] = b
	row.resized.connect(queue_redraw)
	if is_inside_tree():
		set_vertical(vertical)
		select(_active)


## Lateral (true) ou embaixo (false).
func set_vertical(on: bool) -> void:
	vertical = on
	var old: BoxContainer = get_node("Row")
	if (old is VBoxContainer) != on:
		var row: BoxContainer = VBoxContainer.new() if on else HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for b in old.get_children():
			old.remove_child(b)
			row.add_child(b)
		remove_child(old)
		old.queue_free()
		row.name = "Row"
		add_child(row)
		row.resized.connect(queue_redraw)
	var cur: BoxContainer = get_node("Row")
	cur.add_theme_constant_override(&"separation", 6 if on else 0)
	custom_minimum_size = Vector2(UILayout.RAIL_W, 0) if on else Vector2.ZERO
	remove_theme_stylebox_override(&"panel")
	var sb := (get_theme_stylebox(&"panel", &"BottomBar") as StyleBoxFlat).duplicate() as StyleBoxFlat
	if UIColors.light:
		# Menus claros: a faixa preta do rodapé do site, com um filete grafite separando do papel.
		sb.bg_color = UIColors.INK
		sb.border_color = UIColors.INK_LINE
	if on:
		sb.border_width_top = 0
		sb.border_width_right = 1
		sb.content_margin_top = UITokens.S1 if UILayout.viewport.y < 720.0 else 16
	add_theme_stylebox_override(&"panel", sb)
	for b: Button in _buttons.values():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rail_height := UITokens.H_BUTTON if UILayout.viewport.y < 560.0 else (UITokens.H_ROW if UILayout.viewport.y < 720.0 else 104)
		b.custom_minimum_size = Vector2(0, rail_height if on else UITokens.H_NAV - 8)
	queue_redraw()


func select(tab: String) -> void:
	for k in _buttons:
		_buttons[k].set_pressed_no_signal(k == tab)
	# A barra amarela desliza da aba de antes até a nova.
	if _buttons.has(_active) and _buttons.has(tab) and tab != _active and Anim.on() and is_visible_in_tree():
		_from = _bar_rect(_active)
		_slide = 0.0
		if _slide_tw != null and _slide_tw.is_valid():
			_slide_tw.kill()
		_slide_tw = create_tween()
		_slide_tw.tween_method(func(v: float):
			_slide = v
			queue_redraw(), 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active = tab
	queue_redraw()


var _slide := 1.0
var _from := Rect2()
var _slide_tw: Tween


func _bar_rect(tab: String) -> Rect2:
	var b: Button = _buttons[tab]
	var r := Rect2(b.position + (get_node("Row") as Control).position, b.size)
	return Rect2(r.position.x + 6.0, r.position.y, r.size.x - 12.0, 5.0)


## Aba ativa: uma barra amarela grossa no alto da aba (o ícone e o nome ficam amarelos).
func _draw() -> void:
	if not _buttons.has(_active):
		return
	var to := _bar_rect(_active)
	if _slide < 1.0:
		to = Rect2(_from.position.lerp(to.position, _slide), _from.size.lerp(to.size, _slide))
	# Facho de refletor saindo da barra e acendendo a aba (só na barra de baixo, em pé). Desde a
	# 1.67 a barra é preta também nos menus, então o facho vale nos dois.
	var red := UIColors.L_RED if UIColors.light else UIColors.GOLD
	if not UILayout.is_wide():
		var top := to.position.y + to.size.y
		var depth := minf(size.y - top, 74.0)
		var lit := Color(red, 0.2 if UIColors.light else 0.16)
		var off := Color(red, 0.0)
		draw_polygon(PackedVector2Array([Vector2(to.position.x, top), Vector2(to.end.x, top),
			Vector2(to.end.x + 10.0, top + depth), Vector2(to.position.x - 10.0, top + depth)]),
			PackedColorArray([lit, lit, off, off]))
	draw_rect(to, red)
