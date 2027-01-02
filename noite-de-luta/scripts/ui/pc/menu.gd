extends "res://scripts/ui/screens/menu_screen.gd"
## O cartaz do menu no computador: a linha escolhida manda na foto e na frase do rodapé. Ponteiro, teclado e
## controle usam o mesmo foco, e a volta de uma luta cai na linha de onde se saiu. Parado por um tempo, o jogo
## põe uma luta para rodar, como os de fliperama.

const TV := preload("res://scripts/ui/components/menu_tv.gd")
const IDLE_S := 75.0

var _note: Label
var _keys: HBoxContainer
var _pad := false
var _idle := 0.0


func refresh() -> void:
	super.refresh()
	if _entries.is_empty():
		return
	_selected = clampi(_selected, 0, _entries.size() - 1)
	_entries[_selected].name = "PCDefault"
	# O caminho entre as linhas vai pelo nome delas: refeito depois de trocar o da escolhida.
	_wire(_grid)
	for i in _entries.size():
		_entries[i].focus_entered.connect(_pick.bind(i))
		_entries[i].mouse_entered.connect(_hover.bind(i))
	_pad = not Input.get_connected_joypads().is_empty()
	_footer()
	_pick(_selected)
	_focus_item.call_deferred()


func _footer() -> void:
	if _photo == null or UILayout.viewport.x <= UILayout.viewport.y:
		return
	var bar := UIKit.hbox(22)
	_photo.get_parent().add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.anchor_left = 0.5
	bar.offset_left = 40
	bar.offset_right = -roundi(UILayout.viewport.x * 0.026)
	bar.offset_top = -FOOT + 2
	bar.offset_bottom = -6
	_note = Kit.fitted("", 23, UIColors.D_MUTED, false)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(_note)
	_keys = UIKit.hbox(8)
	bar.add_child(_keys)
	_hints()


func _hints() -> void:
	if _keys == null or not is_instance_valid(_keys):
		return
	UIKit.clear(_keys)
	_keys.add_child(Kit.shortcut("A" if _pad else "ENTER", I18n.t("Selecionar"), func(): _entries[_selected].pressed.emit()))
	_keys.add_child(Kit.shortcut("START" if _pad else "F2", I18n.t("Opções"), UIManager.push.bind("settings")))


func _hover(i: int) -> void:
	if UIManager.current() == self and not UIManager.has_modal() and _entries[i].is_visible_in_tree():
		_entries[i].grab_focus()


func _pick(i: int) -> void:
	_selected = i
	for k in _entries.size():
		(_entries[k] as PosterButton).chosen = k == i
	_show_art(MenuShots.OWN if i == 0 and MenuShots.own() else String(_entries[i].get_meta(&"art")))
	if _note != null and is_instance_valid(_note):
		_note.text = String(_entries[i].get_meta(&"note"))
		_note.resized.emit()


func _process(delta: float) -> void:
	if UIManager.current() != self or UIManager.has_modal() or not get_window().has_focus():
		_idle = 0.0
		return
	_idle += delta
	if _idle > IDLE_S:
		_idle = 0.0
		TV.play(randi() % TV.SHOWS.size())


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared() < 4.0:
		return
	_idle = 0.0
	if _entries.is_empty() or UIManager.current() != self or UIManager.has_modal() or GameManager.turning:
		return
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)
	if pad != _pad and (pad or event is InputEventKey or event is InputEventMouseButton):
		_pad = pad
		_hints()
