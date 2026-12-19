extends CanvasLayer
signal go_home
var _panel: PanelContainer
var _heading: Label
var _hint: Label
var _notice: Label
var _exit: Button
var _last_zone := ""
var _visible_stop := false

func _ready() -> void:
	layer = 7
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(24, 24)
	add_child(_panel)
	var theme_box := StyleBoxFlat.new()
	theme_box.bg_color = Color("#14212b")
	theme_box.border_color = Color("#405259")
	theme_box.set_border_width_all(1)
	theme_box.set_corner_radius_all(8)
	theme_box.content_margin_top = 12
	theme_box.content_margin_bottom = 12
	theme_box.content_margin_left = 16
	theme_box.content_margin_right = 16
	_panel.add_theme_stylebox_override("panel", theme_box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_panel.add_child(column)
	_heading = Label.new()
	_heading.add_theme_font_size_override("font_size", 21)
	_heading.modulate = Color("#f4d7a2")
	column.add_child(_heading)
	_hint = Label.new()
	column.add_child(_hint)
	_notice = Label.new()
	_notice.hide()
	_notice.add_theme_font_size_override("font_size", 15)
	column.add_child(_notice)
	_exit = Button.new()
	_exit.name = "IrParaCasa"
	_exit.text = "Seguir para casa  [E]"
	_exit.hide()
	_exit.pressed.connect(func() -> void: go_home.emit())
	column.add_child(_exit)

func covers(screen: Vector2) -> bool:
	return _panel.get_global_rect().has_point(screen)

func update_zone(zone: String, at_stop: bool, hour: String) -> void:
	if _last_zone == zone and _visible_stop == at_stop:
		return
	_last_zone = zone
	_visible_stop = at_stop
	var names := {"office":"Escritório", "lobby":"Portaria", "street":"Rua da empresa", "parking":"Estacionamento"}
	_heading.text = "%s   •   Expediente encerrado às %s" % [names.get(zone, ""), hour]
	match zone:
		"office":
			_hint.text = "L indica o elevador. Desça à portaria (1º andar)."
		"lobby":
			_hint.text = "Atravesse as portas de vidro para sair à rua. L volta ao elevador."
		"parking":
			_hint.text = "Para sair a pé, volte de elevador e desça na portaria."
		_:
			_hint.text = "Você está na parada." if at_stop else "Siga pela calçada até a parada coberta."
	_exit.visible = at_stop

func show_notice(value: String) -> void:
	_notice.text = value
	_notice.visible = not value.is_empty()
