extends RefCounted
## A mesma paleta e os mesmos estados de controle do expediente à estação de trabalho.

const GOLD := Color("ffbf44")
const MINT := Color("82e2c8")
const TEXT := Color("fff8e4")
const SOFT := Color("bfd3cc")
const INK := Color("10282d")
const PANEL := Color("10282df9")
const LINE := Color("315056")
const RED := Color("ff998b")


const TITLE := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const FACE := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const NUMBERS := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const ICONS := preload("res://assets/ui/instruments.svg")
const VERMILION := Color("ff633d")
const PAPER := Color("f4ecd6")
const WELL := Color("081a1e")
enum Icon { TEAM, MANAGEMENT, DESK, COMPUTER, LOCATIONS, PLAN, FOLLOW, EYE, CINEMA, OBSERVE, WALLS, PROJECTS, NEWS, PAUSE, PLAY, FAST, FASTER, SKIP, MONEY, STAR }


static func icon(index: Icon) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = ICONS
	tex.region = Rect2(int(index) * 64, 0, 64, 64)
	tex.filter_clip = true
	return tex


static func housing(x := 9.0, y := 9.0) -> StyleBoxFlat:
	var b := box(INK, 2, LINE, x, y)
	b.set_border_width_all(0)
	b.border_width_bottom = 3
	b.border_color = WELL
	b.shadow_color = Color("0311117f")
	b.shadow_size = 5
	b.shadow_offset = Vector2(1, 4)
	return b


## Uma aba de arquivo acompanha as gavetas laterais, abertas por cima do mundo.
static func drawer(panel: PanelContainer, right := true) -> void:
	var backing := housing(14, 14)
	backing.border_color = GOLD
	backing.border_width_bottom = 0
	backing.border_width_top = 3
	panel.add_theme_stylebox_override("panel", backing)
	panel.draw.connect(func() -> void:
		var w := panel.size.x
		panel.draw_colored_polygon(PackedVector2Array([Vector2(w - 112, 1), Vector2(w - 100, -9),
			Vector2(w, -9), Vector2(w, 1)]), GOLD)
		for i in 3:
			panel.draw_line(Vector2(w - 38 + 9*i, 1), Vector2(w - 31 + 9*i, -9), INK, 3, true))
	panel.visibility_changed.connect(func() -> void:
		if panel.is_visible_in_tree():
			panel.pivot_offset = Vector2(panel.size.x if right else 0.0, 0.0)
			panel.create_tween().tween_property(panel, "scale", Vector2.ONE, 0.18).from(Vector2(0.94, 0.99)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))


## No console de instrumentos a faixa dourada marca o modo ativo.
static func key(b: Button, glyph: Icon, caption: String, width := 54.0, height := 50.0, icon_size := 31) -> void:
	b.icon = icon(glyph)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if b.text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", icon_size)
	b.add_theme_constant_override("h_separation", 5)
	b.custom_minimum_size = Vector2(width, height)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = caption
	b.accessibility_name = caption
	b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", 20)
	var base := box(Color.TRANSPARENT, 1, Color.TRANSPARENT, 6, 5)
	var hover := box(Color("28494b"), 1, Color.TRANSPARENT, 6, 5)
	var pressed := box(GOLD, 1, Color.TRANSPARENT, 6, 5)
	pressed.border_color = Color("bc7027")
	pressed.border_width_bottom = 3
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("icon_normal_color", PAPER)
	b.add_theme_color_override("icon_hover_color", GOLD)
	for state: String in ["pressed", "hover_pressed"]:
		b.add_theme_color_override("icon_" + state + "_color", INK)
		b.add_theme_color_override("font_" + state + "_color", INK)


static func box(bg: Color, radius := 2, edge := Color.TRANSPARENT, x := 12.0, y := 8.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.content_margin_left = x
	b.content_margin_right = x
	b.content_margin_top = y
	b.content_margin_bottom = y
	if edge.a > 0.0:
		b.border_color = edge
		b.set_border_width_all(1)
	return b


static func create(compact := false) -> Theme:
	var t := Theme.new()
	t.default_font = FACE
	t.default_font_size = 17 if compact else 18
	var padding := 7 if compact else 13
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "TooltipPanel", box(PAPER, 1, INK))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_constant("separation", "HBoxContainer", 4 if compact else 8)
	t.set_constant("separation", "VBoxContainer", 4 if compact else 8)
	var normal := box(Color("214045"), 2, Color.TRANSPARENT, padding, 8)
	var hover := box(Color("345c60"), 2, Color.TRANSPARENT, padding, 8)
	var pressed := box(GOLD, 2, Color.TRANSPARENT, padding, 8)
	var focus := box(Color.TRANSPARENT, 2, TEXT)
	focus.set_expand_margin_all(2)
	for kind: String in ["Button", "MenuButton"]:
		t.set_stylebox("normal", kind, normal)
		t.set_stylebox("hover", kind, hover)
		t.set_stylebox("pressed", kind, pressed)
		t.set_stylebox("hover_pressed", kind, pressed)
		t.set_stylebox("focus", kind, focus)
		t.set_stylebox("disabled", kind, box(Color("173339"), 2, Color.TRANSPARENT, padding, 8))
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_pressed_color", kind, INK)
		t.set_color("font_hover_pressed_color", kind, INK)
		t.set_color("font_disabled_color", kind, Color("90aaa9"))
	t.set_stylebox("panel", "PanelContainer", housing(18, 16))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 2, LINE))
	t.set_stylebox("hover", "PopupMenu", hover)
	t.set_constant("v_separation", "PopupMenu", 14)
	t.set_stylebox("panel", "TabContainer", box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0, 10))
	for kind: String in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", kind, box(PAPER, 0, Color.TRANSPARENT, padding, 8))
		t.set_stylebox("tab_unselected", kind, normal)
		t.set_stylebox("tab_hovered", kind, hover)
		t.set_color("font_selected_color", kind, INK)
		t.set_color("font_unselected_color", kind, SOFT)
		t.set_constant("h_separation", kind, 8)
	t.set_stylebox("normal", "LineEdit", box(INK, 2, LINE))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, 2, MINT))
	t.set_stylebox("background", "ProgressBar", box(LINE, 0, Color.TRANSPARENT, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(MINT, 0, Color.TRANSPARENT, 0, 0))
	return t


static func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", box(GOLD, 2, Color.TRANSPARENT, 14, 10))
	b.add_theme_stylebox_override("hover", box(GOLD.lightened(0.15), 2, Color.TRANSPARENT, 14, 10))
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
