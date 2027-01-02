extends "res://scripts/ui/screens/menu_screen.gd"
## Mesa de modos do PC. O próprio nome abre o modo. A seleção do controle,
## do teclado e do ponteiro usa o mesmo foco, inclusive ao voltar de uma luta.
const INK := Color("#08090C")
var _modes: Array[Dictionary] = []
var _backdrop: Control
var _summary: Label
var _counter: Label
var _active := -1
var _arrows: HBoxContainer
var _duel: Button
var _keys: HBoxContainer
var _pad := false
var _fade_in: Tween


func on_show() -> void:
	super.on_show()
	if not _modes.is_empty():
		_focus_item.call_deferred()


func refresh() -> void:
	_modes.clear()
	if params.get("tv",false) or UILayout.viewport.x < 1120 or UILayout.viewport.x < UILayout.viewport.y * 1.21:
		super.refresh()
		return
	var root := reset()
	root.add_theme_constant_override(&"separation", 0)
	var save := _slot()
	_entries.clear()
	_active = -1
	if not save.is_empty():
		_add_mode(4, I18n.t("Continuar"), String(save.get("team","")) + "   /   " + GameWorld.week_short(int(save.get("week",0))), _open_slot.bind(GameManager.slot))
	_add_mode(3, I18n.t("Luta rápida"), I18n.t("Escolha os atletas, as regras e o seu córner."), UIManager.push.bind("quick_fight"))
	_add_mode(7, I18n.t("Campanha"), I18n.t("A Chamada · Do circuito regional à defesa do cinturão."), UIManager.push.bind("campaign"))
	for n in 2:
		var extra: Dictionary = ModeCards.cards()[n]
		_add_mode(8 + n, extra.title, extra.resume if extra.resume != "" else extra.sub, extra.open)
	_add_mode(5, I18n.t("Modo Competição"), I18n.t("Grand Prix ou temporada. Uma chave, um cinturão."), UIManager.push.bind("cup"))
	_add_mode(1, I18n.t("Modo Noite"), I18n.t("Monte o card e lute a noite inteira."), UIManager.push.bind("fight_night"))
	_add_mode(6, I18n.t("Arcade"), I18n.t("Suba a torre, um rival por andar, até o campeão."), UIManager.push.bind("arcade"))
	_add_mode(0, I18n.t("Carreira MMA" if save.is_empty() else "Nova carreira"), I18n.t("Atleta") + "    /    " + I18n.t("Empresário") + "    /    " + I18n.t("Presidente"), _new)
	_add_mode(2, I18n.t("Boxe"), I18n.t("Entre no ringue e dispute o cinturão."), UIManager.push.bind("boxing"))
	_selected = clampi(_selected, 0, _modes.size()-1)
	var gutter := roundi(UILayout.viewport.x * .041)
	var head := _masthead(gutter, UILayout.viewport.x < 1490, save)
	root.add_child(head)
	root.add_child(Kit.strip(Color("#37393E")))
	var stage := Control.new()
	stage.clip_contents = true
	stage.size_flags_vertical = Kit.WIDE
	stage.custom_minimum_size.y = 470
	root.add_child(stage)
	_backdrop = Control.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(_backdrop)
	var choices := UIKit.vbox(0)
	stage.add_child(choices)
	var cap := UIKit.hbox(14)
	cap.add_child(Kit.line(I18n.t("Modos de jogo").to_upper(), 19, Kit.WHITE, false, 3))
	var rule := Kit.strip(Color("#FFFFFF48"))
	rule.size_flags_horizontal = Kit.WIDE
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(rule)
	_counter = Kit.line("", 20, Color("#E0E1E5"), false, 2)
	cap.add_child(_counter)
	choices.add_child(UIKit.margin(cap, 16, 0, 26, 16))
	for i in _modes.size():
		var row := _choice(i)
		choices.add_child(row)
		_track(row)
		row.focus_entered.connect(_show.bind(i))
		row.mouse_entered.connect(_hover.bind(i))
	_summary = Kit.fitted("", 23, Color("#E1E2E6"), false)
	choices.add_child(UIKit.margin(_summary, 18, 17, 8, 0))
	_arrows = UIKit.hbox(8)
	for d: int in [-1,1]:
		_arrows.add_child(Front.arrow(d, _cycle_art.bind(d)))
	stage.add_child(_arrows)
	_duel = Kit.shortcut("Y", "%s × %s   ·   77 KG" % [I18n.t("Boxe"), I18n.t("Wrestling")], _duel_start)
	_duel.name = "Duelo77"
	_duel.add_theme_color_override("font_color", Color.WHITE)
	_duel.add_theme_stylebox_override("normal", _duel_box())
	stage.add_child(_duel)
	var place := func():
		if not is_instance_valid(choices):
			return
		var w := minf(stage.size.x * .371, stage.size.y * .81)
		var h := clampf((stage.size.y * .88 - 100.) / _entries.size(), 45., 122.)
		for b: Button in _entries:
			b.custom_minimum_size.y = floorf(h)
		choices.size = Vector2(w, choices.get_combined_minimum_size().y)
		choices.position = Vector2(gutter - 16, maxf(0., roundf((stage.size.y - choices.size.y) * .48)))
		_arrows.reset_size()
		_duel.reset_size()
		_arrows.position = Vector2(stage.size.x - gutter - _arrows.size.x, 24.)
		_duel.position = stage.size - _duel.size - Vector2(gutter, 31)
	stage.resized.connect(place)
	choices.minimum_size_changed.connect(place)
	place.call_deferred()
	root.add_child(Kit.strip(Color("#37393E")))
	_keys = UIKit.hbox(10)
	root.add_child(Kit.panel(UIKit.margin(_keys, gutter, 6, gutter, 6), INK))
	_pad = not Input.get_connected_joypads().is_empty()
	_hints()
	_entries[_selected].name = "PCDefault"
	for i in _entries.size():
		var b := _entries[i]
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(_entries[i - 1])
		if i + 1 < _entries.size():
			b.focus_neighbor_bottom = b.get_path_to(_entries[i + 1])
	_show(_selected)
	_fit_height.call_deferred()
	_focus_item.call_deferred()


func _duel_box() -> StyleBoxFlat:
	var box := Kit.surface(Color("#07090DF2"))
	box.content_margin_left = 63
	box.content_margin_right = 20
	box.border_color = Kit.RED
	box.border_width_left = 5
	return box


func _hints() -> void:
	UIKit.clear(_keys)
	var small := UILayout.viewport.x < 1500
	var go := Kit.shortcut("A" if _pad else "ENTER", I18n.t("Selecionar"), _activate)
	go.add_theme_color_override(&"font_color", Color.WHITE)
	_keys.add_child(go)
	_keys.add_child(Kit.shortcut("X", I18n.t("Lessa × Brook"), _demo))
	_keys.add_child(Kit.shortcut("START", I18n.t("Opções"), UIManager.push.bind("settings")) if _pad else Kit.shortcut("F1", I18n.t("Controles"), UIManager.main.desktop.help))
	if not small and not _pad:
		_keys.add_child(Kit.shortcut("F11", I18n.t("Tela cheia"), UIManager.main.desktop.toggle_fullscreen))
	_keys.add_child(UIKit.spacer())
	_keys.add_child(Front.link(I18n.t("Créditos"), UIManager.push.bind("credits"), ""))
	_keys.add_child(Front.link(I18n.t("Sair"), _exit_game, ""))
	_keys.add_child(UIKit.gap(14))
	_keys.add_child(Kit.line("V" + GameManager.app_version(), 17, Kit.MUTED, false, 1))


func _input(event: InputEvent) -> void:
	if _modes.is_empty() or UIManager.current() != self or UIManager.has_modal() or GameManager.turning:
		return
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > .6)
	if pad != _pad and (pad or event is InputEventKey or event is InputEventMouseButton):
		_pad = pad
		_hints()
	var cmd := 0
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_X: cmd = 1
			JOY_BUTTON_Y: cmd = 2
			JOY_BUTTON_LEFT_SHOULDER: cmd = 3
			JOY_BUTTON_RIGHT_SHOULDER: cmd = 4
	elif event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and not event.alt_pressed:
		match event.keycode:
			KEY_X: cmd = 1
			KEY_Y: cmd = 2
			KEY_Q: cmd = 3
			KEY_E: cmd = 4
	if cmd == 1:
		_demo()
	elif cmd == 2 and _duel.visible:
		_duel_start()
	elif cmd in [3, 4] and _arrows.visible:
		_cycle_art(-1 if cmd == 3 else 1)
	else:
		return
	get_viewport().set_input_as_handled()


func _duel_start() -> void:
	UIManager.push("quick_fight", {"duelo77": true})


func _add_mode(art: int, title: String, desc: String, action: Callable) -> void:
	_modes.append({"art":art,"title":title,"desc":desc,"action":action})


func _activate() -> void:
	_modes[_active].action.call()


func _demo() -> void:
	TV.play(0)


func _hover(i:int) -> void:
	if UIManager.current() == self and not UIManager.has_modal() and _entries[i].is_visible_in_tree():
		_entries[i].grab_focus()
		_show(i)


func _show(i: int) -> void:
	if _active == i or i >= _modes.size():
		return
	var old := _active
	_active = i
	_selected = i
	var m := _modes[i]
	_counter.text = "%02d  /  %02d" % [i + 1, _modes.size()]
	_summary.text = m.desc
	_summary.resized.emit()
	_arrows.visible = m.art in [3,4]
	_duel.visible = m.art == 3
	if _duel.visible:
		_duel.focus_neighbor_left = _duel.get_path_to(_entries[i])
	if _arrows.visible:
		_arrows.get_child(0).focus_neighbor_left = _arrows.get_child(0).get_path_to(_entries[i])
	_paint(m.art, old >= 0)
	for b in _entries:
		b.queue_redraw()


func _cycle_art(direction: int) -> void:
	_cover = posmod(_cover + direction, COVERS.size() + 1 if AppSettings.world_real else 2)
	_paint(_modes[_active].art, true)


func _paint(idx: int, animate: bool) -> void:
	if _fade_in != null:
		_fade_in.kill()
	UIKit.clear(_backdrop)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(host)
	if idx in [3,4] and _cover > 0:
		_poster(host,false)
	else:
		var art := Front.texture(idx)
		host.draw.connect(func():
			var s := host.size
			if s.x < 2 or s.y < 2:
				return
			var inset := s.x * (.09 if idx == 3 else .295)
			var dest := Rect2(inset, 0, s.x - inset, s.y)
			var src := Front.region(idx, art)
			var crop := dest.size / maxf(dest.size.x / src.size.x, dest.size.y / src.size.y)
			var focus := Vector2(.62, .22) if idx >= 3 else Vector2([.73,.32,.8][idx],.42)
			if idx == 5:
				focus = Vector2(.05, .58)
			host.draw_rect(Rect2(Vector2.ZERO,s),INK)
			host.draw_texture_rect_region(art,dest,Rect2(src.position + (src.size - crop) * focus,crop)))
	var matte := Control.new()
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(matte)
	matte.draw.connect(func():
		var s := matte.size
		var edge := minf(s.x * .355, s.y * .77)
		matte.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(edge + s.y * .081,0),Vector2(edge - s.y * .081,s.y),Vector2(0,s.y)]), Color(INK, .92))
		_shade(matte, Rect2(edge - s.y * .083, 0, s.y * .26, s.y), Color(INK,.65), Color(INK,0), false))
	if animate and Anim.on():
		_fade_in = host.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fade_in.tween_property(host, "modulate:a", 1., .19).from(.42)
		_fade_in.tween_property(host, "position:x", 0., .22).from(22.)


static func _shade(host:Control, r:Rect2, a:Color, b:Color, vertical:bool) -> void:
	if not r.has_area():
		return
	host.draw_polygon(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),
		PackedColorArray([a,a,b,b] if vertical else [a,b,b,a]))


func _choice(i: int) -> Button:
	var m := _modes[i]
	var b := Kit.button("", m.action)
	b.accessibility_name = m.title
	b.size_flags_horizontal = Kit.WIDE
	Kit.bare(b)
	b.draw.connect(func():
		var s := b.size
		if minf(s.x, s.y) < 8:
			return
		var active := i == _active
		var col := Color.WHITE if active else Color("#BEC1CA")
		var font := Kit.headline()
		var px := clampi(roundi(s.y * (.62 if active else .52)), 25, 74)
		var x := 36. if active else 20.
		var room := s.x - x - (90 if active else 30)
		var text := String(m.title).to_upper()
		while px > 19 and font.get_string_size(text,0,-1,px).x > room:
			px -= 1
		if active:
			Kit.ribbon(b, b.button_pressed, b.has_focus())
		else:
			b.draw_line(Vector2(x, s.y), Vector2(s.x - 33, s.y), Color("#FFFFFF24"))
		b.draw_string(font, Vector2(x, roundf(s.y * .5 + px * .425)), text, 0, room, px, col))
	return b
