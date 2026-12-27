extends "res://scripts/ui/screens/menu_screen.gd"
## Seletor do PC. A capa reage às setas e ao ponteiro. A leitura e a troca dos
## três saves continuam nos métodos do menu compartilhado.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const DesktopPhoto := preload("res://scripts/ui/components/cover_photo.gd")
const BoxingCover := preload("res://scripts/ui/pc/boxing_cover.gd")
var _background: Control
var _art := ""
var _covers := {}
var _tip: Label
var _selected := 0
var _entries: Array[Button] = []
var _resume := ""


func setup(p: Dictionary) -> void:
	params = p
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	for edge: String in ["left", "right", "top", "bottom"]:
		_margin_node.add_theme_constant_override("margin_" + edge, 0)
	_background = Control.new()
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	move_child(_background, 0)
	scroll().resized.connect(_fit_height)


func on_show() -> void:
	refresh()


func refresh() -> void:
	for key: String in _covers:
		if key != Kit.BOXING and not key.begins_with("mirror/"):
			DesktopPhoto.apply_filter(_covers[key])
			_covers[key].queue_redraw()
	if not GameManager.has_career():
		var last := AppSettings.last_slot
		if not GameManager.slot_used(last):
			for n in range(1, GameManager.SLOTS + 1):
				if GameManager.slot_used(n):
					last = n
					break
		GameManager.use_slot(last, false)
	var root := reset()
	root.add_theme_constant_override(&"separation", 0)
	_entries.clear()
	var saved := GameManager.has_save()
	var small := UILayout.viewport.y < 830 or saved
	var x := roundi(UILayout.viewport.x * 0.065)
	var column := UIKit.vbox(4)
	var badge := UIKit.hbox(13)
	badge.add_child(Kit.emblem(96 if small else 115))
	var word := UIKit.vbox(-10)
	word.add_child(Kit.wordmark(76 if small else 89))
	word.add_child(Kit.line("MMA MANAGER", 20, Kit.WHITE, false, 7))
	badge.add_child(word)
	column.add_child(badge)
	column.add_child(UIKit.gap(20 if small else 35))
	_tip = Kit.fitted("", 22, Color("#D3D5DB"), false)
	if saved:
		var meta := GameManager.save_summary()
		_resume = "%s   /   %s   /   %s" % [_save_role(meta), meta.get("team", ""), GameWorld.week_short(int(meta.get("week", 0)))]
		_item(column, I18n.t("Continuar"), _resume, _open_slot.bind(GameManager.slot), DesktopPhoto.ART[1] if AppSettings.world_real else Kit.ALEX)
		_item(column, I18n.t("Carreiras salvas"), I18n.t("Escolha uma carreira para continuar."), _slots_sheet, DesktopPhoto.ART[2] if AppSettings.world_real else Kit.ALEX)
	var cover := Kit.ALEX if DesktopPhoto.custom(Kit.ALEX) or not AppSettings.world_real else DesktopPhoto.ART[0]
	_item(column, I18n.t("Nova carreira") if saved else I18n.t("Carreira MMA"), I18n.t("Jogue como atleta, empresário ou presidente."), _new, cover)
	_item(column, I18n.t("Luta rápida"), I18n.t("Monte uma exibição e controle um dos atletas."), UIManager.push.bind("quick_fight"), cover)
	_item(column, I18n.t("Noite de lutas"), I18n.t("Monte um card, dispute as lutas e reveja as decisões."), UIManager.push.bind("fight_night"), Kit.BELTS)
	_item(column, I18n.t("Boxe"), I18n.t("Assuma o córner de um boxeador."), UIManager.push.bind("boxing"), Kit.BOXING)
	if Promotions.licensed():
		_item(column, I18n.t("Editor"), I18n.t("Edite atletas, equipes e organizações."), UIManager.push.bind("world_editor"), Kit.KAYLA)
	if saved or Promotions.licensed():
		_item(column, I18n.t("Pesquisar lutadores"), I18n.t("Nome, apelido, país ou equipe"), _search_athletes, Kit.ILIA)
	_item(column, I18n.t("Opções"), I18n.t("Mundo, imagem, áudio e controles."), UIManager.push.bind("settings"), Kit.ILIA)
	_item(column, I18n.t("Créditos"), I18n.t("Equipe e licenças."), UIManager.push.bind("credits"), Kit.BELTS)
	_item(column, I18n.t("Sair"), I18n.t("Fechar o jogo e voltar à área de trabalho."), _exit_game, DesktopPhoto.ART[1] if AppSettings.world_real else Kit.ALEX)
	if saved or small:
		# Com Continuar e Carreiras salvas, reserve espaço para a marca, a dica e os atalhos.
		var available := UILayout.viewport.y - (275 if UILayout.viewport.y < 830 else 306)
		for item in _entries:
			item.custom_minimum_size.y = minf(item.custom_minimum_size.y, floorf(available / _entries.size()) - 4)
	column.add_child(UIKit.gap(10))
	column.add_child(_tip)
	var body := UIKit.margin(column, x, 16, 0, 16)
	body.custom_minimum_size.x = x + 556
	body.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	root.add_child(body)
	var bottom := UIKit.hbox(24)
	bottom.add_child(Kit.shortcut("F1", I18n.t("Controles"), UIManager.main.desktop.help))
	bottom.add_child(Kit.shortcut("F11", I18n.t("Tela cheia"), UIManager.main.desktop.toggle_fullscreen))
	bottom.add_child(UIKit.spacer())
	bottom.add_child(Kit.line("PC   /   " + GameManager.app_version(), 17, Kit.MUTED, false, 1))
	root.add_child(Kit.panel(UIKit.margin(bottom, x - 6, 6, x, 6), Color("#090A0EE6")))
	for i in _entries.size():
		var entry := _entries[i]
		entry.focus_neighbor_top = entry.get_path_to(_entries[posmod(i - 1, _entries.size())])
		entry.focus_neighbor_bottom = entry.get_path_to(_entries[(i + 1) % _entries.size()])
	_selected = clampi(_selected, 0, _entries.size() - 1)
	_focus_item.call_deferred()
	_fit_height.call_deferred()


func _focus_item() -> void:
	if is_visible_in_tree() and not UIManager.has_modal():
		_entries[_selected].grab_focus()


func _item(column: VBoxContainer, title: String, detail: String, cb: Callable, picture := Kit.ALEX) -> void:
	var i := _entries.size()
	var short := UILayout.viewport.y < 830
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = title
	b.custom_minimum_size.y = 50 if short else 64
	b.pressed.connect(func():
		Sfx.click()
		cb.call())
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.focus_entered.connect(func():
		_selected = i
		_tip.text = detail
		_set_cover(picture))
	b.mouse_entered.connect(b.grab_focus)
	b.draw.connect(func():
		var w := b.size.x
		var h := b.size.y
		var active := b.has_focus() or (i == _selected and get_viewport().gui_get_focus_owner() == null)
		if active:
			b.draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(w - 23, 0), Vector2(w - 43, h), Vector2(-10, h)]), Kit.ACTIVE)
			b.draw_colored_polygon(PackedVector2Array([Vector2(w - 17, 0), Vector2(w - 10, 0), Vector2(w - 30, h), Vector2(w - 37, h)]), Kit.RED)
			var tip := Vector2(w - 68, h * 0.5)
			b.draw_polyline(PackedVector2Array([tip + Vector2(-9, -10), tip, tip + Vector2(-9, 10)]), Kit.WHITE, 3, true)
		var px := (35 if active else 30) if short else (46 if active else 39)
		var font := Kit.face()
		var y := h * 0.5 + (font.get_ascent(px) - font.get_descent(px)) * 0.5
		b.draw_string(font, Vector2(17 if active else 0, y), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 94, px, Kit.WHITE if active else Color("#D2D2D4")))
	column.add_child(b)
	_entries.append(b)


func _set_cover(path: String) -> void:
	if not AppSettings.world_real and path != Kit.BOXING:
		path = "mirror/" + path
	if _art == path:
		return
	if _covers.has(_art):
		_covers[_art].hide()
	_art = path
	if _covers.has(path):
		_covers[path].show()
		return
	var cover := Control.new()
	_covers[path] = cover
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if path.begins_with("mirror/"):
		var league := "one" if path.ends_with(Kit.KAYLA) else ("pfl" if path.ends_with(Kit.ILIA) else "ufc")
		MenuArt.photo(cover, MenuArt.ARENA if league == "ufc" else MenuArt.FACEOFF, Color(0.58,0.62,0.72))
		Kit.gradient(cover, Color("#07090C"), Color("#07090C00"))
		var emblem := TextureRect.new()
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.texture = MirrorMarks.texture(league)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(emblem)
		emblem.set_anchor_and_offset(SIDE_LEFT,0.54,0)
		emblem.set_anchor_and_offset(SIDE_RIGHT,0.91,0)
		emblem.set_anchor_and_offset(SIDE_TOP,0.22,0)
		emblem.set_anchor_and_offset(SIDE_BOTTOM,0.67,0)
	elif path == Kit.BOXING:
		cover.draw.connect(BoxingCover.draw.bind(cover))
		Kit.gradient(cover, Color("#07090CC0"), Color("#07090C00"))
	else:
		DesktopPhoto.apply_filter(cover)
		cover.draw.connect(DesktopPhoto.draw.bind(cover, path))
	_background.add_child(cover)
	if path != Kit.BOXING and not path.begins_with("mirror/"):
		_credit(cover, path)


## Identificação editorial independente da fotografia. Os dados da capa são
## estáticos, sem projetar na capa o ranking dinâmico de uma carreira salva.
func _credit(cover: Control, key: String) -> void:
	var athlete_data: Array = COVERS[0]
	for entry: Array in COVERS:
		if entry[0] == key:
			athlete_data = entry
			break
	var name_text := String(athlete_data[1])
	var nation := String(athlete_data[2])
	var weight := I18n.t(athlete_data[3])
	var box := UIKit.vbox(1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.offset_right = -72
	box.offset_left = -570
	box.offset_top = -231
	box.offset_bottom = -116
	var badge := UIKit.hbox(12)
	badge.alignment = BoxContainer.ALIGNMENT_END
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var country := UIKit.flag(nation, 32)
	country.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(country)
	var division := Kit.line(weight, 20, Kit.WHITE, false, 1)
	division.add_theme_constant_override(&"outline_size", 5)
	badge.add_child(division)
	box.add_child(badge)
	var athlete := Kit.line(name_text, 47)
	athlete.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	athlete.add_theme_constant_override(&"outline_size", 6)
	athlete.add_theme_color_override(&"font_outline_color", Color("#00000078"))
	box.add_child(athlete)
	cover.add_child(box)


func _new() -> void:
	var slot := GameManager.free_slot()
	if slot > 0:
		UIManager.push("new_career", {"slot": slot})
	else:
		_slots_sheet(true)


func _exit_game() -> void:
	GameManager.flush()
	get_tree().quit()
