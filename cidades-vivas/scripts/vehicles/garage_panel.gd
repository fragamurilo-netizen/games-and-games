extends CanvasLayer
## Oficina de prévia independente do trânsito. Pinta uma cópia isolada; o veículo
## real só muda depois que o projeto é gravado com sucesso e confirmado.
const Finish = preload("res://scripts/vehicles/vehicle_finish.gd")
const LABELS := {"tinta": "Pintura", "rodas": "Rodas", "teto": "Teto", "estofado": "Bancos", "aros": "Aros"}
const TEXT := Color("#f4f1e9")
const LIGHT := Color("#b7c6ca")
const HIGHLIGHT := Color("#ff8158")
const FONT := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const HEAD := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
var vehicle: Node
var draft := {}
var stored := {}
var path := Finish.PATH
var preview: VehicleBuilder.Parts
var preview_color := Color.WHITE
var selectors := {}
var status: Label
var _paused_here := false
var _closed := false
var _spin := true


func _ready() -> void:
	layer = 82
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paused_here = not get_tree().paused
	get_tree().paused = true
	var bg := ColorRect.new()
	bg.color = Color("#101822")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	bg.add_child(row)
	var left := CenterContainer.new()
	left.custom_minimum_size.x = 535
	row.add_child(left)
	var controls := VBoxContainer.new()
	controls.custom_minimum_size.x = 429
	controls.add_theme_constant_override("separation", 13)
	left.add_child(controls)
	_label(controls, "COSTA VERDE    /    OFICINA MÓVEL", 21, HIGHLIGHT)
	var display := String(vehicle.def.nome).split(" · ")
	_label(controls, display[0].to_upper(), 50, TEXT, HEAD)
	_label(controls, String(display[1] if display.size() > 1 else vehicle.def.classe).to_upper() + ("    /    " + vehicle.plate if not vehicle.plate.is_empty() else ""), 19, LIGHT)
	controls.add_child(HSeparator.new())
	stored = Finish.read(vehicle.def, path)
	for key: String in Finish.fields(vehicle.def):
		var box := HBoxContainer.new()
		controls.add_child(box)
		var text: String = "Selim" if key == "estofado" and vehicle.def.classe == "moto" else LABELS[key]
		var label := _label(box, text, 22, LIGHT)
		label.custom_minimum_size.x = 106
		var select := OptionButton.new()
		select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		select.custom_minimum_size.y = 52
		select.add_theme_font_override("font", FONT)
		select.add_theme_font_size_override("font_size", 21)
		for item: Array in Finish.options(key):
			select.add_item(String(item[0]))
			if item[1] is String and String(item[1]).begins_with("#"):
				var swatch := Image.create(28, 18, false, Image.FORMAT_RGB8)
				swatch.fill(Color(item[1]))
				select.set_item_icon(select.item_count - 1, ImageTexture.create_from_image(swatch))
		select.item_selected.connect(_select.bind(key))
		box.add_child(select)
		selectors[key] = select
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	controls.add_child(actions)
	_button(actions, "De fábrica", _reset)
	var reuse := _button(actions, "Usar projeto salvo", _reuse)
	reuse.disabled = stored.is_empty()
	status = _label(controls, "O projeto fica salvo por modelo. Só este veículo muda ao confirmar.", 19, LIGHT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(415, 58)
	_button(controls, "SALVAR E APLICAR", confirm, true)
	_button(controls, "Cancelar   ·   Esc", cancel)
	_label(controls, "Arraste a prévia para girar.", 18, LIGHT)
	_studio(row)
	_show_design(vehicle.finish)
	selectors.tinta.grab_focus()


func _label(parent: Control, text: String, size: int, tint: Color, font: Font = FONT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", tint)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 52
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 20)
	if primary:
		b.add_theme_color_override("font_color", HIGHLIGHT)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _studio(parent: Control) -> void:
	var stage := SubViewportContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.stretch = true
	stage.gui_input.connect(_drag)
	parent.add_child(stage)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.add_child(view)
	var cam := Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#263341")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e3e9f0")
	env.ambient_light_energy = 0.78
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var length := float(vehicle.length)
	cam.size = maxf(2.82, length * 1.12)
	view.add_child(cam)
	var aim := Vector3(0, float(vehicle.def.alt) * 0.48, 0)
	cam.position = aim + Vector3(0, length * 0.83, length * 2.0)
	cam.look_at(aim, Vector3.UP)
	cam.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, 35, 0)
	light.light_energy = 1.6
	light.shadow_enabled = true
	view.add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	ground.material_override = Mats.painted(Color("#2b3641"), 0.72)
	view.add_child(ground)
	preview_color = vehicle.factory_color
	preview = VehicleCache.build(vehicle.def, preview_color)
	view.add_child(preview.root)
	preview.root.rotation.y = -0.95
	for zone in ["frente", "tras"]:
		for piece: Node3D in preview.loose.get(zone, []):
			var label := piece.get_node_or_null("placa") as Label3D
			if label:
				label.text = vehicle.plate


func _process(delta: float) -> void:
	if preview and _spin:
		preview.root.rotate_y(delta * 0.18)


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_spin = false
		preview.root.rotate_y(event.relative.x * 0.011)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (InputMap.has_action("pausar") and event.is_action_pressed("pausar")):
		get_viewport().set_input_as_handled()
		cancel()


func _select(index: int, key: String) -> void:
	draft[key] = index
	_redraw()


func _show_design(design: Dictionary) -> void:
	draft = Finish.clean(vehicle.def, design)
	for key in selectors:
		selectors[key].select(draft[key])
	_redraw()


func _redraw() -> void:
	preview_color = Finish.apply(preview, vehicle.def, vehicle.factory_color, preview_color, draft)


func _reset() -> void:
	_show_design({})


func _reuse() -> void:
	_show_design(stored)


func confirm() -> void:
	if _closed:
		return
	if not is_instance_valid(vehicle) or not vehicle.can_customize():
		cancel()
		return
	if Finish.save(vehicle.def, draft, path) != OK:
		status.text = "Não foi possível salvar. O veículo não mudou."
		return
	vehicle.apply_finish(draft)
	_close()
	Bus.say("Projeto aplicado a este veículo e salvo por modelo.")


func cancel() -> void:
	_close()


func _close() -> void:
	if not _closed:
		_closed = true
		queue_free()


func _exit_tree() -> void:
	if _paused_here and get_tree():
		get_tree().paused = false
