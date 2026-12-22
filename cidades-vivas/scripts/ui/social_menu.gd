extends CanvasLayer
## A conversa só pausa durante a escolha. A resposta sai na voz da pessoa, na própria rua.

const UI := preload("res://scripts/ui/aurora.gd")
var _card: PanelContainer
var _contact: Person
var _world: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	layer = 23
	hide()


func present(world: Node, p: Person) -> void:
	_world = world
	_contact = p
	get_tree().paused = true
	show()
	_fill(false)


func _fill(confirm: bool) -> void:
	if _card:
		_card.hide()
		_card.queue_free()
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UI.panel(20, UI.PANEL, UI.EDGE, 28, 24))
	_card.custom_minimum_size.x = 492
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 11)
	_card.add_child(col)
	var cfg: Dictionary = _world.cfg
	var bond: Dictionary = _world.record(_contact)
	var status := UI.label("%s  ·  %d ANOS" % [String(cfg.vinculo[bond.tipo]).to_upper(), _contact.age], UI.MED, 21, UI.TEAL)
	col.add_child(status)
	var title := UI.label(_contact.full_name(), UI.HEAD, 40)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	var note := UI.label(cfg.mensagens.confirmacao if confirm else _contact.label, UI.BODY, 21, UI.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	col.add_child(UI.rule())
	var actions: Array = ["confirmar"] if confirm else _world.choices(_contact)
	actions.append("encerrar")
	var first: Button
	for key: String in actions:
		var caption := String(cfg.opcoes[key]).format({"preco": cfg.cafe_reais})
		var btn := UI.button(caption, _choose.bind(key), key == "confirmar")
		col.add_child(btn)
		if first == null or (confirm and key == "encerrar"):
			first = btn
	_card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.offset_left = -558
	_card.offset_right = -66
	_card.offset_top = -1
	_card.offset_bottom = 1
	first.grab_focus()


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("ui_cancel") or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_choose("encerrar")


func _choose(key: String) -> void:
	if not visible:
		return
	if key == "separar":
		_fill(true)
		return
	var p := _contact
	_contact = null
	hide()
	get_tree().paused = false
	if key != "encerrar":
		_world.interact(p, "separar" if key == "confirmar" else key)
