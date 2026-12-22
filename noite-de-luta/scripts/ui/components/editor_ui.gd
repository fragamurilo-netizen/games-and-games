extends RefCounted
## Peças compartilhadas pelos editores. A ordem de leitura continua vertical
## no telefone. Quando há largura suficiente, o resumo fica ao lado da tabela.

const Index := preload("res://scripts/systems/world_editor_index.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Art := preload("res://scripts/ui/components/menu_art.gd")
const INK := Color("#12151C")
const RED := Color("#E91436")
const WHITE := Color("#F9FAFC")
const MUTED := Color("#C0C7D3")


## O rótulo acessível identifica o destino mesmo quando as seis teclas
## de outra linha têm os mesmos números.
static func rating_steps(label: String, shift: Callable) -> HBoxContainer:
	var row := UIKit.hbox(4)
	for amount: int in [-10, -5, -1, 1, 5, 10]:
		var btn := UIKit.button("%+d" % amount, "GhostButton", shift.bind(amount))
		btn.accessibility_name = "%s %+d" % [label, amount]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(btn)
		row.add_child(btn)
	return row


static func wide() -> bool:
	return UILayout.viewport.x >= 1230 and UILayout.viewport.x > UILayout.viewport.y


static func split(host: VBoxContainer, ratio := 0.82) -> Array:
	if not wide():
		return [host, host]
	var row := UIKit.hbox(22)
	host.add_child(row)
	var columns := []
	for i in 2:
		var col := UIKit.vbox(14)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = ratio if i == 0 else 1.0
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(col)
		columns.append(col)
	return columns


static func line(text: String, px: int, tint := WHITE, bold := true) -> Label:
	var l := UIKit.colored(text, tint, "Body")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override(&"font", BrandLogo.font(880 if bold else 650, 72 if bold else 86))
	l.add_theme_font_size_override(&"font_size", px)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return UIKit.fit_font(l, maxi(16, roundi(px * 0.64)))


static func banner(title: String, sub: String, tip: String) -> Control:
	var surface := Control.new()
	surface.custom_minimum_size.y = 132
	surface.clip_contents = true
	Art.photo(surface, Art.ARENA, Color(0.42, 0.46, 0.57), Vector2(0.52, 0.45))
	surface.draw.connect(func():
		surface.draw_rect(Rect2(0, 0, 6, surface.size.y), RED))
	var words := UIKit.vbox(-1)
	words.add_child(line(title.to_upper(), 37))
	words.add_child(line(sub, 22, WHITE, false))
	if not tip.is_empty():
		words.add_child(line(tip, 19, MUTED, false))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var pad := UIKit.margin(words, 24, 4, 20, 4)
	surface.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return surface


static func org_tile(code: String, count: int, open: Callable, mirror := false) -> PanelContainer:
	var name_text := Index.title_for(code,mirror)
	var spec: Dictionary = RealOrgs.doc().get("orgs", {}).get(name_text, {})
	if spec.is_empty():
		for row: Dictionary in RealOrgs.doc().get("orgs", {}).values():
			if String(row.get("elenco", row.get("id", ""))) == code:
				spec = row
				break
	var logo: Texture2D = null
	if mirror:
		logo = MirrorMarks.texture(code,"branco")
	elif code == "ufc" and Promotions.licensed() and ResourceLoader.exists("res://assets/brand/ufc/ufc_branco.png"):
		logo = load("res://assets/brand/ufc/ufc_branco.png")
	elif not spec.is_empty():
		var pair := RealOrgs.logo_on(spec, INK)
		if not pair.is_empty():
			logo = pair[0]
	var row := UIKit.hbox(16)
	row.custom_minimum_size.y = 74
	if logo != null:
		var mark := TextureRect.new()
		mark.texture = logo
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = Vector2(70, 48)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
	else:
		row.add_child(UIKit.icon_tile("shield", 42, MUTED))
	var text := UIKit.vbox(-1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(line(name_text.to_upper(), 26))
	text.add_child(line(Fmt.plural(count, "atleta", "atletas"), 20, MUTED, false))
	row.add_child(text)
	var cell := UIKit.tap_row(row, open)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.content_margin_left = 14
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	style.border_width_left = 4
	style.border_color = Color(MirrorMarks.mark(code).get("c2",RED)) if mirror else RealOrgs.color(spec, "destaque", RED)
	cell.add_theme_stylebox_override(&"panel", style)
	var b := cell.find_child("Tap", true, false) as Button
	b.accessibility_name = name_text
	b.accessibility_description = Fmt.plural(count, "atleta", "atletas")
	return cell


static func search(prompt: String, initial: String, update: Callable, submit: Callable) -> LineEdit:
	var field := LineEdit.new()
	field.name = "Busca"
	field.placeholder_text = I18n.t(prompt)
	field.accessibility_name = field.placeholder_text
	field.text = initial
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 62
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pause := Timer.new()
	pause.one_shot = true
	pause.wait_time = 0.18
	pause.timeout.connect(func(): update.call(field.text))
	field.add_child(pause)
	field.text_changed.connect(func(_q: String): pause.start())
	field.text_submitted.connect(func(q: String):
		if not pause.is_stopped():
			pause.stop()
			update.call(q)
		field.release_focus()
		submit.call())
	return field


static func matches(source: String, words: PackedStringArray) -> bool:
	for part: String in words:
		if not source.contains(part):
			return false
	return true


static func focus_search(field: LineEdit, event: InputEvent) -> bool:
	if not is_instance_valid(field) or not field.is_visible_in_tree() or not event is InputEventKey:
		return false
	if event.pressed and event.ctrl_pressed and event.keycode == KEY_F:
		field.grab_focus()
		field.select_all()
		return true
	return false


static func roster(host: VBoxContainer, summary: Control, table: DataTable, view: String, change: Callable, action: String) -> void:
	var sections := split(host, 0.86)
	var profile: VBoxContainer = sections[0]
	var stats: VBoxContainer = sections[1]
	profile.add_child(summary)
	var count := Fmt.plural(table.items.size(), "atleta", "atletas")
	profile.add_child(UIKit.label(count + "   /   " + I18n.t(action), "Small", true))
	stats.add_child(UIKit.segment(RosterCreator.VIEWS, view, change))
	table.zebra = true
	table.marker = func(f: Fighter): return RED if table.highlight.call(f) else Color.TRANSPARENT
	if wide():
		# A tabela rola sem tirar o atleta e os atalhos da tela.
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		sc.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.50, 360, 660)
		stats.add_child(sc)
		sc.add_child(table)
		sc.set_deferred("scroll_vertical", int(table.state.get("editor_scroll", 0)))
		sc.get_v_scroll_bar().value_changed.connect(func(v: float): table.state.editor_scroll = roundi(v))
	else:
		stats.add_child(table)
