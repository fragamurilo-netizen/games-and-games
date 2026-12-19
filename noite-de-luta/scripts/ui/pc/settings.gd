extends "res://scripts/ui/screens/settings_screen.gd"
## Reutiliza os controles do jogo e agrupa cada seção da ficha em sua própria
## página com navegação lateral. Os callbacks de gravação são os do formulário.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
var _selected := 0
var _pages: Array[VBoxContainer] = []
var _sections: Array[Button] = []
var _heading: Label


func setup(p: Dictionary) -> void:
	super.setup(p)
	max_content_width = 1410
	intro_enabled = false


func refresh() -> void:
	super.refresh()
	var c := content()
	var controls := c.get_children()
	_pages.clear()
	_sections.clear()
	var layout := UIKit.hbox(40)
	var drawer := UIKit.vbox(4)
	drawer.custom_minimum_size.x = 370
	var title := UIKit.hbox(12)
	title.add_child(Kit.strip(Kit.RED, 5, 30))
	title.add_child(Kit.line(I18n.t("CONFIGURAÇÕES"), 31))
	drawer.add_child(title)
	drawer.add_child(UIKit.gap(11))
	var right := UIKit.vbox(12)
	right.size_flags_horizontal = Kit.WIDE
	_heading = Kit.fitted("", 44, UIColors.TEXT)
	right.add_child(_heading)
	right.add_child(Kit.strip(UIColors.LINE))
	for item: Node in controls:
		c.remove_child(item)
		var subtitle := item.get_child(0) as Label if item is HBoxContainer and item.get_child_count() > 0 else null
		if subtitle != null and subtitle.theme_type_variation == &"Section":
			_section(drawer, right, I18n.t(subtitle.text))
			item.queue_free()
			continue
		if _pages.is_empty():
			_section(drawer, right, I18n.t("Editor de carreira"))
		_pages.back().add_child(item)
	layout.add_child(Kit.panel(drawer, Kit.INK, 21))
	layout.add_child(right)
	c.add_child(layout)
	_select(clampi(_selected, 0, _pages.size() - 1), false)


func _section(drawer: VBoxContainer, right: VBoxContainer, title: String) -> void:
	var idx := _pages.size()
	var b := Kit.button(title, _select.bind(idx, true), "", false, 22)
	b.custom_minimum_size.y = 49
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	drawer.add_child(b)
	_sections.append(b)
	var page := UIKit.vbox(12)
	_pages.append(page)
	right.add_child(page)


func _select(idx: int, focus: bool) -> void:
	_selected = idx
	_heading.text = _sections[idx].text
	for i in _pages.size():
		_pages[i].visible = i == idx
		var style := Kit.surface(Kit.ACTIVE if i == idx else Kit.PANEL)
		style.content_margin_left = 16
		_sections[i].add_theme_stylebox_override(&"normal", style)
	if focus:
		_sections[idx].grab_focus()
	if not focus:
		_sections[idx].name = "PCDefault"
	scroll_to_top()
