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
	flat = true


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
	title.add_child(Kit.banner(I18n.t("CONFIGURAÇÕES"), 31))
	drawer.add_child(title)
	drawer.add_child(UIKit.gap(11))
	var right := UIKit.vbox(12)
	right.size_flags_horizontal = Kit.WIDE
	_heading = Kit.banner("", 44, UIColors.TEXT)
	right.add_child(_heading)
	for item: Node in controls:
		c.remove_child(item)
		var subtitle := item.get_child(0) as Label if item is HBoxContainer and item.get_child_count() > 0 else null
		if subtitle != null and subtitle.theme_type_variation == &"Section":
			_section(drawer, right, I18n.t(subtitle.text))
			item.queue_free()
			continue
		if _pages.is_empty():
			_section(drawer, right, I18n.t("Editor"))
		_pages.back().add_child(item)
	layout.add_child(Kit.panel(drawer, Kit.INK, 21))
	layout.add_child(right)
	c.add_child(layout)
	_select(clampi(_selected, 0, _pages.size() - 1), false)


func _section(drawer: VBoxContainer, right: VBoxContainer, title: String) -> void:
	var idx := _pages.size()
	var b := Kit.button("", _select.bind(idx, true))
	b.accessibility_name = title
	Kit.bare(b)
	var copy := Kit.fitted(title.to_upper(), 23)
	b.add_child(copy)
	copy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	copy.offset_left = 18
	copy.offset_right = -50
	b.draw.connect(func():
		if idx == _selected:
			Kit.ribbon(b, b.button_pressed, b.has_focus())
		else:
			b.draw_rect(Rect2(Vector2.ZERO,b.size), Kit.PANEL.lightened(.1) if b.is_hovered() else Kit.PANEL)
			if b.has_focus():
				b.draw_rect(Rect2(Vector2.ZERO,b.size).grow(-1),Kit.WHITE,false,2))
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
	_heading.text = _sections[idx].accessibility_name.to_upper()
	for i in _pages.size():
		_pages[i].visible = i == idx
		_sections[i].queue_redraw()
	if focus:
		_sections[idx].grab_focus()
	if not focus:
		_sections[idx].name = "PCDefault"
	scroll_to_top()
