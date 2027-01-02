class_name PickSheet
extends RefCounted
## Filtro com muitas opções (3.92): na tela fica um botão só, com a escolha em uso; as opções
## abrem numa folha embaixo, perto do dedo. Fica no lugar das fileiras de abas que empurravam a
## lista para o meio da tela.


## O botão do filtro. `active` = há um filtro ligado (filete vermelho embaixo).
static func button(text: String, cb: Callable, active := false, hint := "") -> Button:
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.text = I18n.t(text).to_upper()
	b.accessibility_name = I18n.t(hint) + ": " + I18n.t(text) if hint != "" else I18n.t(text)
	b.icon = UIKit.icon("down")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_constant_override(&"icon_max_width", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = UIKit.segment_height()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if active:
		b.draw.connect(func(): b.draw_rect(Rect2(0, b.size.y - 4, b.size.x, 4), UIColors.L_RED))
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		cb.call())
	return b


## Grade de opções: `items` = [[chave, texto, detalhe], ...].
static func grid(items: Array, selected: String, cb: Callable, columns := 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override(&"h_separation", UITokens.S1)
	g.add_theme_constant_override(&"v_separation", UITokens.S1)
	for it: Array in items:
		var key := String(it[0])
		var on := key == selected
		var b := Button.new()
		b.theme_type_variation = "ChipButton"
		b.toggle_mode = true
		b.button_pressed = on
		b.text = I18n.t(String(it[1])).to_upper()
		b.accessibility_name = I18n.t(String(it[1]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size.y = UITokens.H_BUTTON_SM
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var detail := String(it[2]) if it.size() > 2 else ""
		if detail != "":
			var tag := UIKit.colored(detail, b.get_theme_color(&"font_pressed_color", &"ChipButton") if on else UIColors.MUTED, "Small")
			tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			tag.offset_left = -96
			tag.offset_right = -14
			b.add_child(tag)
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			cb.call(key))
		g.add_child(b)
	return g


## Folha pronta: título e grade. Escolher fecha e chama `cb`.
static func open(title: String, items: Array, selected: String, cb: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(title))
	v.add_child(grid(items, selected, func(key: String):
		UIManager.close_modal()
		cb.call(key), _columns()))
	UIManager.show_modal(v, true)


## Escolha em que cada opção diz o que faz: `items` = [[chave, título, explicação], ...]. `foot` entra embaixo.
static func explain(title: String, items: Array, selected: String, cb: Callable, foot: Control = null) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(title, "Title", true))
	v.add_child(UIKit.option_grid(items, selected, func(key: String):
		UIManager.close_modal()
		cb.call(key), 1))
	if foot != null:
		v.add_child(foot)
	UIManager.show_modal(v, true)


## Vários filtros numa folha só. Cada escolha já vale na lista de trás, e a fita de baixo conta quantos ficaram.
## `groups` = [[título, itens, valor atual (Callable), escolher (Callable)], ...]; `count` devolve o texto da fita.
static func filters(title: String, groups: Array, count: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	_fill_filters(v, title, groups, count)
	UIManager.show_modal(v, true)


static func _fill_filters(v: VBoxContainer, title: String, groups: Array, count: Callable) -> void:
	UIKit.clear(v)
	v.add_child(UIKit.label(title, "Title"))
	for g: Array in groups:
		var now: Callable = g[2]
		var choose: Callable = g[3]
		if String(g[0]) != "":
			v.add_child(UIKit.section_header(String(g[0])))
		var items: Array = g[1]
		v.add_child(grid(items, String(now.call()), func(key: String):
			choose.call(key)
			_fill_filters(v, title, groups, count), 3 if items.size() > 8 and UILayout.is_landscape() else 2))
	v.add_child(UIKit.button(String(count.call()), "InkButton", UIManager.close_modal))


## As categorias para um filtro, com o limite de peso.
static func division_items(all: String) -> Array:
	var items: Array = [["", all]]
	for d: Dictionary in DataDB.divisions():
		items.append([String(d["id"]), Matchmaker.division_short(String(d["id"])), Fmt.kg(float(d["limit_kg"]))])
	return items


static func _columns() -> int:
	return 3 if UILayout.is_landscape() else 2


## Todas as categorias, com o limite de peso, e uma primeira opção sem filtro (vazia = sem ela).
static func divisions(all: String, selected: String, cb: Callable) -> void:
	var items: Array = [["", all]] if all != "" else []
	for d: Dictionary in DataDB.divisions():
		items.append([String(d["id"]), Matchmaker.division_short(String(d["id"])), Fmt.kg(float(d["limit_kg"]))])
	open("Categoria", items, selected, cb)
