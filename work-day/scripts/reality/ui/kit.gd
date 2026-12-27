extends RefCounted


const Symbols := preload("res://scripts/reality/ui/symbols.gd")
const NIGHT := Color("081322")
const DEEP := Color("050b16")
const PANEL := Color("101f34")
const PANEL2 := Color("182e46")
const LINE := Color("335069")
const PINK := Color("f32a66")
const CYAN := Color("38eed9")
const GOLD := Color("ffc93c")
const GREEN := Color("3ddc97")
const RED := Color("ff4d4d")
const WHITE := Color("f5f7ff")
const SOFT := Color("aec7dc")
const TITLE := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const BODY := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const MONO := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const ICONS := preload("res://assets/fonts/VigiadosTV.ttf")
const REL_COL := {"afinidade": "3ddc97", "confianca": "19e3ff", "respeito": "8fb4ff", "admiracao": "b49bff", "intimidade": "ff9ecb", "atracao": "ff2e7e", "lealdade": "ffc93c", "ressentimento": "ff4d4d", "rivalidade": "ff7a3d", "ciume": "c04dff",
	"medo": "8a93b8", "dependencia": "e39bff", "compatibilidade": "7fe0c2", "interesse": "ffe08a", "conflitos": "d9534f", "credibilidade": "6fd3ff", "reciprocidade": "a4f0c8"}


static func box(c := PANEL, r := 14, bw := 0, bc := LINE, pad := 14) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(mini(r, 12))
	b.corner_detail = 10
	if pad >= 8 and c.a > 0.66:
		b.shadow_color = Color(0.005, 0.009, 0.025, 0.24)
		b.shadow_offset = Vector2(0, 3)
		b.shadow_size = 5 if pad > 12 else 2
	b.set_border_width_all(bw)
	b.border_color = bc
	b.set_content_margin_all(pad)
	b.anti_aliasing = true
	return b


static func slab(c := PINK, pad_x := 12, pad_y := 4) -> StyleBoxFlat:
	## Tarja inclinada de transmissão.
	var b := box(c, 3, 0, c, 0)
	b.skew = Vector2(0.105, 0)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b


static func theme() -> Theme:
	for font: Font in [HEAD, BODY, MONO, TITLE]:
		if ICONS not in font.fallbacks: font.fallbacks = [ICONS]
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 20
	t.set_color("font_color", "Label", WHITE)
	t.set_color("font_color", "OptionButton", WHITE)
	t.set_color("font_hover_color", "OptionButton", CYAN)
	t.set_color("font_color", "LineEdit", WHITE)
	t.set_color("font_placeholder_color", "LineEdit", SOFT)
	t.set_color("caret_color", "LineEdit", CYAN)
	t.set_color("font_color", "PopupMenu", WHITE)
	t.set_color("font_hover_color", "PopupMenu", CYAN)
	t.set_color("font_color", "TooltipLabel", WHITE)
	t.set_stylebox("hover", "PopupMenu", box(PANEL2, 6, 0, LINE, 6))
	t.set_constant("v_separation", "PopupMenu", 10)
	for item: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_font("font", item, HEAD)
		t.set_constant("h_separation", item, 8)
		t.set_color("icon_hover_color", item, CYAN)
	t.set_stylebox("panel", "PopupPanel", box(NIGHT, 12, 1, LINE, 10))
	for s: Array in [["normal", box(PANEL2, 8, 1, LINE, 10)], ["hover", box(Color("1d405b"), 8, 2, CYAN, 10)], ["pressed", box(DEEP, 8, 2, PINK, 10)], ["disabled", box(Color("141b38"), 10, 0, LINE, 10)], ["focus", box(Color(0, 0, 0, 0), 10, 2, CYAN, 10)]]:
		t.set_stylebox(s[0], "Button", s[1])
		t.set_stylebox(s[0], "OptionButton", s[1])
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", CYAN)
	t.set_color("font_pressed_color", "Button", PINK)
	t.set_color("font_disabled_color", "Button", Color("5b668f"))
	t.set_stylebox("panel", "PanelContainer", box())
	t.set_stylebox("normal", "LineEdit", box(DEEP, 10, 2, LINE, 10))
	t.set_stylebox("focus", "LineEdit", box(DEEP, 10, 2, CYAN, 10))
	t.set_stylebox("background", "ProgressBar", box(DEEP, 6, 0, LINE, 0))
	t.set_stylebox("fill", "ProgressBar", box(CYAN, 6, 0, LINE, 0))
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.05), 5, 0, LINE, 3))
	t.set_stylebox("grabber", "VScrollBar", box(LINE, 5, 0, LINE, 3))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(CYAN, 5, 0, LINE, 3))
	t.set_stylebox("slider", "HSlider", box(DEEP, 5, 0, LINE, 4))
	t.set_stylebox("grabber_area", "HSlider", box(PINK, 5, 0, LINE, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(PINK, 5, 0, LINE, 4))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, 10, 2, LINE, 8))
	t.set_stylebox("panel", "TooltipPanel", box(DEEP, 8, 1, CYAN, 8))
	return t


static func label(txt: String, size := 20, c := WHITE, f: Font = BODY, wrap := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func tag(txt: String, c := PINK, size := 20, fc := WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", slab(c))
	p.add_child(label(txt, size, fc, HEAD))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func button(txt: String, cb: Callable, size := 20, c := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_override("font", HEAD)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_text = false
	if c.a > 0.0:
		b.add_theme_stylebox_override("normal", box(c, 10, 0, LINE, 10))
		b.add_theme_stylebox_override("hover", box(c.lightened(0.15), 10, 2, WHITE, 10))
		b.add_theme_stylebox_override("pressed", box(c.darkened(0.2), 10, 0, LINE, 10))
		var fc := NIGHT if c.get_luminance() > 0.51 else WHITE
		for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, fc)
		for k: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(k, fc)
	b.pressed.connect(cb)
	return b


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func bar(v: float, c := CYAN, w := 160, h := 8) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.001
	p.value = v
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", box(c, 4, 0, LINE, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func face(tex: Texture2D, size := 72, ring := LINE) -> PanelContainer:
	## Retrato recortado em cartão arredondado. Troque com set_face.
	var p := PanelContainer.new()
	var st := box(PANEL2, maxi(8, roundi(size * 0.19)), 2, ring, 0)
	st.set_content_margin_all(3)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(size, size)
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var t := TextureRect.new()
	t.name = "img"
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(t)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func set_face(p: Control, tex: Texture2D) -> void:
	(p.get_node("img") as TextureRect).texture = tex
	if p.has_node("iniciais"): p.get_node("iniciais").visible = tex == null


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func slide_in(c: Control, from := Vector2(60, 0), t := 0.35) -> void:
	c.modulate.a = 0.0
	var p := c.position
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, t)
	tw.tween_property(c, "position", p, t).from(p + from).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func clock(m: float) -> String:
	return "%02d:%02d" % [int(m / 60.0) % 24, int(m) % 60]
