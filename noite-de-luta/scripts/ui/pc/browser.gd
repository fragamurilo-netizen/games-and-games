extends HBoxContainer
## Lista paginada e ficha lado a lado. O seletor guarda só uma página de botões
## e cria apenas a arte da ficha em foco, inclusive em saves com várias temporadas.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const PAGE := 7
var _buttons: Array[Button] = []
var _target: VBoxContainer
var _active := -1
var _render: Callable


func setup(items: Array, active: int, describe: Callable, render: Callable, jump: Callable) -> void:
	_render = render
	add_theme_constant_override(&"separation", 24)
	var list := UIKit.vbox(5)
	list.size_flags_horizontal = Kit.WIDE
	add_child(list)
	_target = UIKit.vbox(12)
	_target.size_flags_horizontal = Kit.WIDE
	_target.size_flags_stretch_ratio = 1.24
	add_child(_target)
	active = clampi(active, 0, items.size() - 1)
	var start := active - active % PAGE
	for i in range(start, mini(start + PAGE, items.size())):
		var labels: Array = describe.call(items[i])
		var b := Kit.button("", _select.bind(i))
		b.custom_minimum_size.y = 76
		b.accessibility_name = labels[0]
		b.focus_entered.connect(_select.bind(i))
		var text := UIKit.vbox(-3)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text.offset_left = 18
		text.offset_top = 0
		text.offset_right = -18
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_child(Kit.fitted(labels[0], 23))
		text.add_child(Kit.fitted(labels[1], 19, Kit.MUTED, false))
		b.add_child(text)
		_buttons.append(b)
		if active == i:
			b.name = "PCDefault"
		list.add_child(b)
	if items.size() > PAGE:
		var pager := UIKit.hbox(10)
		var prev := Kit.text_button(I18n.t("Anterior"), jump.bind(start - PAGE), "back")
		prev.disabled = start == 0
		var advance := Kit.text_button(I18n.t("Próxima"), jump.bind(start + PAGE), "forward")
		advance.disabled = start + PAGE >= items.size()
		pager.add_child(prev)
		pager.add_child(UIKit.spacer())
		pager.add_child(Kit.line("%d – %d   /   %d" % [start + 1, mini(start + PAGE, items.size()), items.size()], 18, Kit.MUTED, false))
		pager.add_child(UIKit.spacer())
		pager.add_child(advance)
		list.add_child(pager)
	_select(active)


func _select(index: int) -> void:
	if index == _active:
		return
	if _active >= 0:
		_buttons[_active % PAGE].add_theme_stylebox_override(&"normal", Kit.surface(Kit.PANEL))
	_active = index
	var selected := Kit.surface(Color("#322029"))
	selected.border_width_left = 4
	selected.border_color = Kit.RED
	_buttons[index % PAGE].add_theme_stylebox_override(&"normal", selected)
	UIKit.clear(_target)
	_render.call(_target, index)
