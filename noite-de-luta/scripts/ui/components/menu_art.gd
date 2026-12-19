extends RefCounted
## Cenas dos menus. Carrega somente a capa visível. Os textos ficam fora da imagem
## para conservar tradução, foco e legibilidade em layouts de celular e desktop.

const ARENA := "res://assets/ui/menu/arena.png"
const GYM := "res://assets/ui/menu/academia.png"
const FACEOFF := "res://assets/ui/menu/encarada.png"


## Preenche o espaço sem distorcer. O ponto focal da foto pode ser deslocado para
## manter a encarada ou a área de treino visível ao girar o aparelho.
static func photo(panel: Control, path: String, tint := Color.WHITE, focus := Vector2(0.5, 0.5)) -> void:
	var texture := load(path) as Texture2D
	if texture == null:
		return
	panel.draw.connect(func():
		var size := panel.size
		if minf(size.x, size.y) < 1:
			return
		var ts := texture.get_size()
		var crop := size / maxf(size.x / ts.x, size.y / ts.y)
		var start := (focus * ts - crop * 0.5).clamp(Vector2.ZERO, ts - crop)
		panel.draw_texture_rect_region(texture, Rect2(Vector2.ZERO, size), Rect2(start, crop), tint))


## A escolha do papel usa os mesmos botões em toda a foto. O estado selecionado
## se distingue também pelo visto e pela moldura, mesmo sem ver a cor.
static func roles(selected: String, choose: Callable) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	var group := ButtonGroup.new()
	for row: Array in [["empresario", I18n.t("Empresário"), GYM, Vector2(0.63, 0.46)],
			["presidente", I18n.t("Presidente"), ARENA, Vector2(0.5, 0.58)]]:
		var role := String(row[0])
		var active := role == selected
		var pic := Control.new()
		pic.custom_minimum_size.y = clampf(UILayout.viewport.x * 0.23, 116, 152)
		var light := 1.0 if active else 0.67
		photo(pic, row[2], Color(light, light, light), row[3])
		var b := UIKit.button(row[1], "GhostButton")
		b.text = b.text.to_upper()
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = active
		b.add_theme_font_override(&"font", Fonts.ui(800, 69))
		b.add_theme_font_size_override(&"font_size", 27)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.icon = UIKit.icon("check") if active else null
		b.add_theme_constant_override(&"icon_max_width", 25)
		b.custom_minimum_size.y = pic.custom_minimum_size.y + 58
		b.pressed.connect(func():
			if not active:
				Sfx.click()
				choose.call(role))
		var base := StyleBoxFlat.new()
		base.bg_color = UIColors.INK if active else UIColors.INK_2
		if active:
			base.border_width_bottom = 5
			base.border_color = UIColors.L_RED
		base.content_margin_left = 15
		base.content_margin_right = 12
		base.content_margin_top = pic.custom_minimum_size.y
		base.content_margin_bottom = 4
		for state: String in ["pressed", "hover_pressed", "normal", "hover"]:
			var style := base.duplicate() as StyleBoxFlat
			if state.begins_with("hover"):
				style.bg_color = UIColors.INK_LINE
			b.add_theme_stylebox_override(state, style)
			b.add_theme_color_override("font_" + state + "_color", UIColors.ON_INK)
		b.add_theme_color_override(&"font_color", UIColors.ON_INK)
		b.add_theme_color_override(&"icon_pressed_color", UIColors.ON_INK)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		b.add_child(pic)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


## A luta da própria equipe pode estar na preliminar. A arte apresenta a dupla
## escolhida, com cartel e canto, mesmo quando outra luta encabeça o evento.
static func duel(w: GameWorld, b: Bout, height: int) -> Control:
	var row := UIKit.hbox(0)
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var face := FightKit.cutout(w, f, height, i == 1, 1.12)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(face)
		var corner := ColorRect.new()
		corner.color = UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE
		corner.custom_minimum_size.y = 5
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(corner)
		var tag := UIKit.fit_font(UIKit.colored(f.nickname if f.nickname != "" else f.first, UIColors.ON_INK_MUTED, "Caps"), 17)
		var name_label := UIKit.fit_font(UIKit.colored(f.short_name(), UIColors.ON_INK, "Title"), 21)
		for label: Label in [tag, name_label]:
			label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(label)
		var info := UIKit.hbox(UITokens.S1)
		var flag := UIKit.flag(f.nation, 26)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_child(flag)
		info.add_child(UIKit.label(f.record_text() if f.is_pro() else I18n.t("Estreia"), "Small"))
		col.add_child(info)
		row.add_child(col)
		if i == 0:
			var vs := UIKit.colored("VS", UIColors.ON_INK, "Section")
			vs.custom_minimum_size.x = 52
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(vs)
	return row
