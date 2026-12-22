class_name TitleScreen
extends CanvasLayer
## Abertura do jogo: antes de cair na cidade, uma tela de título com a baía de Costa Verde ao
## entardecer (morros, prédios com janelas acendendo, mar com reflexo, tudo desenhado aqui
## mesmo, sem imagem de fora) e o menu: Novo jogo, Continuar, Opções e Sair. Teclado (setas,
## Enter, Esc) ou mouse.
## Quem começa a partida é o main.gd: Novo jogo envia o perfil criado e o modo escolhido. Continuar
## chama main.start_game({"continuar": true}). A tela fica por cima mostrando "Carregando…"
## até a partida existir e então some.

signal start_requested(opts: Dictionary)

const UI := preload("res://scripts/ui/aurora.gd")
const Preferences := preload("res://scripts/ui/preferences.gd")
const ACCENT := UI.ACCENT
const TXT := UI.TXT
const DIM := UI.DIM
const QUALITY := Preferences.QUALITY
const OPTIONS_PATH := Preferences.OPTIONS_PATH
const SAVE_PATH := "user://save/partida.json"

var f_title: Font
var f_med: Font
var f_body: Font
const Backdrop := preload("res://scripts/ui/bay.gd")
var bg: Backdrop
var menu: VBoxContainer
var options_panel: SettingsMenu
var _art: VBoxContainer
var _veil: ColorRect
var loading: Label
var _items: Array = []         # [Button, id, habilitado]
var _sel := 0
var _busy := false
var _hint: Label
var _save_status: Label
var _stick_dir := 0              # analógico no menu: só anda um item por empurrada
var main: Node
var creator: Control


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	f_title = UI.HEAD
	f_med = UI.MED
	f_body = UI.BODY
	var o := load_options()
	apply_options(o)
	bg = Backdrop.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	bg.set_motion(not bool(o.reduzir_movimento))
	_art = VBoxContainer.new()
	_art.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_art.offset_left = 126
	_art.offset_top = -411
	_art.offset_right = 924
	_art.offset_bottom = 410
	_art.add_theme_constant_override("separation", 0)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	var col := _art
	col.add_child(UI.brand("COSTA VERDE     /     2026", 52))
	var logo := Wordmark.new()
	logo.custom_minimum_size.y = 384.0
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.accessibility_name = "Cidades Vivas"
	col.add_child(logo)
	menu = VBoxContainer.new()
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.add_theme_constant_override("separation", 8)
	col.add_child(menu)
	var has_save := FileAccess.file_exists(SAVE_PATH)
	_add_item("NOVO JOGO", "novo", true)
	_add_item("CONTINUAR", "continuar", has_save)
	_add_item("OPÇÕES", "opcoes", true)
	_add_item("SAIR", "sair", true)
	if has_save:
		_sel = 1
		_save_status = _label("Último salvamento  ·  " + _save_time(), f_body, 20, DIM)
	else:
		_save_status = _label("Use F5 durante a partida para salvar.", f_body, 20, DIM)
	var space := Control.new()
	space.custom_minimum_size.y = 18
	col.add_child(space)
	col.add_child(_save_status)
	var foot := _label("18+    Violência, crime e temas adultos", f_body, 21, DIM)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 126
	foot.offset_top = -64
	foot.offset_right = 1000
	foot.offset_bottom = -36
	add_child(foot)
	var hint := _label("", f_med, 23, DIM)
	_hint = hint
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -620
	hint.offset_top = -64
	hint.offset_right = -60
	hint.offset_bottom = -36
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	loading = _label("", f_med, 34, TXT)
	loading.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	loading.offset_left = -700
	loading.offset_top = -130
	loading.offset_right = -60
	loading.offset_bottom = -80
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(loading)
	_veil = ColorRect.new()
	_veil.color = Color(UI.INK, 0.58)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.visible = false
	add_child(_veil)
	options_panel = SettingsMenu.new()
	options_panel.visible = false
	options_panel.closed.connect(_close_options)
	options_panel.changed.connect(func(changed: Dictionary) -> void: bg.set_motion(not bool(changed.reduzir_movimento)))
	add_child(options_panel)
	_refresh()
	_update_hint()


func _save_time() -> String:
	var seconds := FileAccess.get_modified_time(SAVE_PATH) + int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(seconds)
	return "%02d/%02d/%04d às %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


func _label(text: String, f: Font, fs: int, col: Color) -> Label:
	return UI.label(text, f, fs, col, true)


func _menu_style(selected: bool) -> StyleBoxFlat:
	var s := UI.tile(ACCENT if selected else Color("0a1929d9"), ACCENT if selected else Color("b1cde12b"), 28, 6)
	s.content_margin_left = 74
	return s


func _add_item(text: String, id: String, enabled: bool) -> void:
	var b := Button.new()
	var idx := _items.size()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	b.disabled = not enabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(472, 68)
	b.add_theme_font_override("font", f_title)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", TXT)
	b.add_theme_color_override("font_disabled_color", Color("a09da7"))
	for state in ["focus", "pressed", "hover", "hover_pressed"]:
		b.add_theme_color_override("font_%s_color" % state, Color("16111f"))
		b.add_theme_stylebox_override(state, _menu_style(true))
	b.add_theme_stylebox_override("normal", _menu_style(false))
	b.add_theme_stylebox_override("disabled", _menu_style(false))
	if not enabled:
		b.tooltip_text = "Nenhuma partida salva"
	b.focus_entered.connect(func() -> void: _sel = idx)
	b.mouse_entered.connect(func() -> void:
		if enabled and not _busy and not options_panel.visible:
			b.grab_focus())
	b.pressed.connect(func() -> void:
		_sel = idx
		_activate())
	menu.add_child(b)
	var icon := MenuIcon.new()
	icon.kind = id
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	b.focus_entered.connect(icon.queue_redraw)
	b.focus_exited.connect(icon.queue_redraw)
	_items.append([b, id, enabled])


func _refresh() -> void:
	if not options_panel.visible:
		(_items[_sel][0] as Button).grab_focus()


func _move(step: int) -> void:
	for _i in _items.size():
		_sel = posmod(_sel + step, _items.size())
		if _items[_sel][2]:
			_refresh()
			break


func _update_hint() -> void:
	if options_panel.visible:
		_hint.text = "%s  Voltar" % (Pad.label("b") if Pad.active else "Esc")
	else:
		_hint.text = "Direcional   Escolher      %s   Confirmar" % Pad.label("a") if Pad.active else "↑ ↓   Escolher      Enter   Confirmar"


func _input(ev: InputEvent) -> void:
	# Também detectar a troca quando o botão consome a tecla antes de _unhandled_input.
	if Pad.note(ev):
		_update_hint()
	if _busy or options_panel.visible or creator:
		return
	if ev is InputEventKey and ev.is_pressed():
		var k := (ev as InputEventKey).keycode
		if k == KEY_DOWN or k == KEY_UP:
			_move(1 if k == KEY_DOWN else -1)
			get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		_pad_input(ev)


func _unhandled_input(ev: InputEvent) -> void:
	if creator:
		return
	if not _busy and options_panel.visible and ev is InputEventJoypadButton:
		_pad_input(ev)
		return
	if _busy or not (ev is InputEventKey) or not ev.is_pressed():
		return
	var k := (ev as InputEventKey).physical_keycode
	if options_panel.visible:
		if k == KEY_ESCAPE:
			_close_options()
		return
	if k in [KEY_DOWN, KEY_S]:
		_move(1)
	elif k in [KEY_UP, KEY_W]:
		_move(-1)
	elif k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_activate()
	get_viewport().set_input_as_handled()


## Controle no menu: direcional ou analógico escolhe, ✕/A confirma, ○/B volta das opções.
## Dentro das opções a navegação é a do Godot (foco), que já entende o controle.
func _pad_input(ev: InputEvent) -> void:
	var step := 0
	if ev is InputEventJoypadMotion:
		var m := ev as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_Y:
			return
		var dir := 0 if absf(m.axis_value) < 0.5 else signi(int(signf(m.axis_value)))
		if dir == _stick_dir:
			return
		_stick_dir = dir
		step = dir
	else:
		var b := ev as InputEventJoypadButton
		if not b.pressed:
			return
		if options_panel.visible:
			if b.button_index == JOY_BUTTON_B:
				_close_options()
				get_viewport().set_input_as_handled()
			return
		match b.button_index:
			JOY_BUTTON_DPAD_DOWN:
				step = 1
			JOY_BUTTON_DPAD_UP:
				step = -1
			JOY_BUTTON_A, JOY_BUTTON_START:
				_activate()
				get_viewport().set_input_as_handled()
				return
	if step != 0 and not options_panel.visible:
		_move(step)
		get_viewport().set_input_as_handled()


func _activate() -> void:
	if _busy or options_panel.visible or creator:
		return
	var it: Array = _items[_sel]
	if not bool(it[2]):
		return
	match String(it[1]):
		"novo":
			_art.hide()
			_hint.hide()
			_veil.show()
			creator = preload("res://scripts/ui/character_creator.gd").new()
			creator.confirmed.connect(_created)
			creator.canceled.connect(_cancel_creator)
			add_child(creator)
		"continuar":
			_start({"continuar": true})
		"opcoes":
			_art.hide()
			_veil.show()
			options_panel.open()
			_update_hint()
		"sair":
			get_tree().quit()


func _cancel_creator() -> void:
	creator.queue_free()
	creator = null
	_hint.show()
	_close_options()


func _created(opts: Dictionary) -> void:
	# depois do personagem, onde e quando começar
	creator.hide()
	creator.process_mode = Node.PROCESS_MODE_DISABLED
	var picker := StartPicker.new()
	add_child(picker)
	picker.confirmed.connect(func(choice: Dictionary) -> void:
		picker.queue_free()
		_cancel_creator()
		opts.merge(choice, true)
		_start(opts))
	picker.canceled.connect(func() -> void:
		picker.queue_free()
		creator.process_mode = Node.PROCESS_MODE_INHERIT
		creator.show())


func _start(opts: Dictionary) -> void:
	_busy = true
	_hint.visible = false
	bg.set_motion(false)
	menu.modulate.a = 0.35
	loading.text = "Carregando Porto Aurora…"
	# deixa a tela desenhar o "Carregando" antes de travar montando a cidade
	for i in 3:
		await get_tree().process_frame
	start_requested.emit(opts)
	if main and main.has_method("start_game"):
		main.call("start_game", opts)
	for i in 4:
		await get_tree().process_frame
	var tw := create_tween()
	for c in get_children():
		if c is CanvasItem:
			tw.parallel().tween_property(c, "modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


# ------------------------------------------------------------------ opções

func _close_options() -> void:
	options_panel.hide()
	_veil.hide()
	_art.show()
	_refresh()
	_update_hint()


static func load_options() -> Dictionary:
	return SettingsMenu.load_all()


static func apply_options(o: Dictionary) -> void:
	SettingsMenu.apply_all(o)


class Wordmark extends Control:
	func _draw() -> void:
		draw_string(UI.HEAD, Vector2(-6, 157), "CIDADES", HORIZONTAL_ALIGNMENT_LEFT, -1, 184, UI.TXT)
		draw_string(UI.HEAD, Vector2(-5, 333), "VIVAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 240, UI.ACCENT)


class MenuIcon extends Control:
	var kind: String

	func _draw() -> void:
		var b := get_parent() as Button
		var active := b.has_focus()
		var ink := UI.INK if active else (UI.TEAL if not b.disabled else Color("97a0ad"))
		var c := Vector2(37, size.y * 0.5)
		if active:
			var a := Vector2(size.x - 36.0, c.y)
			draw_line(a - Vector2(7, 0), a + Vector2(9, 0), ink, 3, true)
			draw_polyline(PackedVector2Array([a + Vector2(2, -8), a + Vector2(10, 0), a + Vector2(2, 8)]), ink, 3, true)
		match kind:
			"novo":
				draw_arc(c, 14, 0, TAU, 36, ink, 2.5, true)
				for axis in [Vector2.RIGHT, Vector2.DOWN]:
					draw_line(c - axis * 7.0, c + axis * 7.0, ink, 2.5, true)
			"continuar":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -13), c + Vector2(13, 0), c + Vector2(-9, 13)]), ink)
			"opcoes":
				for i in 3:
					var a := c + Vector2(0, (i - 1) * 10)
					var d := a + Vector2(-5 if i == 1 else 6, 0)
					draw_line(a - Vector2(14, 0), a + Vector2(14, 0), ink, 2.5, true)
					draw_circle(d, 4, ink, true, -1, true)
			"sair":
				draw_arc(c, 13, -PI * 0.33, PI * 1.33, 32, ink, 2.8, true)
				draw_line(c + Vector2(0, -15), c, ink, 3.0, true)
