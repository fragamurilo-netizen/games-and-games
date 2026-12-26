class_name ChoicePanel
extends PanelContainer

## Lista curta de escolhas no canto da tela (andar do elevador...). Teclas 1 a 9, setas e
## Enter, clique ou o botão do controle escolhem; Esc ou B fecham. Fecha sozinha quando o
## jogador se afasta mais de `reach` metros de onde abriu.

const UI := preload("res://scripts/ui/aurora.gd")

var _rows: Array = []
var _list: VBoxContainer
var _player: Node3D
var _origin := Vector3.ZERO
var reach := 3.5


static func open(hud: Node, player: Node3D, title: String, subtitle: String, rows: Array) -> ChoicePanel:
	## rows: [[texto, Callable], ...]. Só uma lista aberta por vez.
	var old: Node = hud.get_node_or_null("ChoicePanel")
	if old:
		old.name = "ChoicePanelOld"
		old.queue_free()
	var p := ChoicePanel.new()
	p.name = "ChoicePanel"
	p.add_theme_stylebox_override("panel", UI.panel(18, UI.PANEL, UI.EDGE, 22, 22))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	p.position = Vector2(62, -200)
	p.custom_minimum_size = Vector2(560, 0)
	p._player = player
	p._origin = player.global_position if player else Vector3.ZERO
	p._list = VBoxContainer.new()
	p._list.add_theme_constant_override("separation", 8)
	p.add_child(p._list)
	p._list.add_child(UI.label(title.to_upper(), UI.HEAD, 40, UI.GOLD))
	if subtitle != "":
		p._list.add_child(UI.label(subtitle, UI.BODY, 21, UI.DIM))
	p._list.add_child(UI.rule())
	var root: Node = hud.get("root") if hud.get("root") else hud
	root.add_child(p)
	for i in rows.size():
		var row: Array = rows[i]
		var cb: Callable = row[1]
		var b := UI.button("%s    %s" % [str(i + 1) if i < 9 else " ", String(row[0])], func() -> void: p._pick(cb))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		b.disabled = not cb.is_valid()
		p._list.add_child(b)
		p._rows.append([b, cb])
	p._list.add_child(UI.button("Fechar", p.close))
	p.call_deferred("_focus_first")
	return p


func _focus_first() -> void:
	for r: Array in _rows:
		if not (r[0] as Button).disabled:
			(r[0] as Button).grab_focus()
			return


func _pick(cb: Callable) -> void:
	close()
	if cb.is_valid():
		cb.call()


func close() -> void:
	if is_queued_for_deletion():
		return
	queue_free()


func _process(_dt: float) -> void:
	if _player and is_instance_valid(_player) and _player.global_position.distance_to(_origin) > reach:
		close()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or (ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B):
		close()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = (ev as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_9:
			var i := k - KEY_1
			if i < _rows.size() and not (_rows[i][0] as Button).disabled:
				get_viewport().set_input_as_handled()
				_pick(_rows[i][1])
