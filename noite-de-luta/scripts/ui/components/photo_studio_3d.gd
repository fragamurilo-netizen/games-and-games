extends "res://scripts/ui/components/fit_preview_3d.gd"
## Ensaio local do modelo de luta. A câmera e o trio de luzes giram juntos,
## sem trocar a malha, o cabelo, o uniforme ou as texturas do atleta.
const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const SIZES := {"rosto": Vector2i(1440, 1440), "perfil": Vector2i(1440, 1440), "card": Vector2i(1440, 1800)}
const ANGLES := {"rosto": 0.0, "perfil": PI * 0.5, "card": PI * 0.12}

var crop := "rosto"
var _lights: Node3D
var _rim: DirectionalLight3D
var _angle: Label
var _caption: Label


func _lighting() -> void:
	_lights = Node3D.new()
	_viewport.add_child(_lights)
	# Luz principal, preenchimento e recorte de ombros e cabelo.
	_softbox(Vector3(2.36, 2.95, 2.6), Color("#FFF5EB"), 1.36)
	_softbox(Vector3(2.0, 0.7, -2.5), Color("#D6E5FF"), 0.34)
	_rim = _softbox(Vector3(-2.5, 1.2, -1.4), Color("#C4DAFF"), 1.19)
	_cam.environment.ambient_light_energy = 0.34
	_cam.environment.tonemap_exposure = 1.24


func _softbox(source: Vector3, tint: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	_lights.add_child(light)
	light.light_color = tint
	light.light_energy = energy
	light.look_at_from_position(source, Vector3.ZERO)
	return light


func _background(key: String) -> void:
	_viewport.transparent_bg = key == "livre"
	_cam.environment.background_color = Color("#481521") if key == "rubro" else Color("#14181E")
	_rim.light_color = Color("#FF786D") if key == "rubro" else Color("#C4DAFF")
	_frame()


func _frame() -> void:
	if is_instance_valid(_model) and is_visible_in_tree():
		_lights.rotation.y = -azimuth
		_angle.text = "%d°" % roundi(rad_to_deg(azimuth))
		Studio.frame(_cam, _model, azimuth, close_up, crop == "card")
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _resize() -> void:
	var space: Vector2 = get_parent().size
	var pixels: Vector2i = SIZES[crop]
	size = (Vector2(pixels) * minf(space.x / pixels.x, space.y / pixels.y)).floor()
	position = ((space - size) * 0.5).floor()


func select(key: String) -> void:
	crop = key
	var pixels: Vector2i = SIZES[crop]
	_caption.text = "PNG   ·   %d × %d" % [pixels.x, pixels.y]
	_resize()
	orbit(float(ANGLES[key]) - azimuth, key != "card")


func _drag(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
		orbit(-TAU * ev.relative.x / maxf(1.0, size.x), close_up)


## Uma segunda câmera vê o mesmo mundo da prévia por um quadro, na
## resolução de saída. Nada da interface vai junto no arquivo.
func capture() -> Image:
	if not is_inside_tree() or not is_instance_valid(_model):
		return null
	var vp := SubViewport.new()
	vp.world_3d = _viewport.find_world_3d()
	vp.size = SIZES[crop]
	vp.transparent_bg = _viewport.transparent_bg
	vp.msaa_3d = _viewport.msaa_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	get_parent().add_child(vp)
	var cam := Camera3D.new()
	cam.environment = _cam.environment
	vp.add_child(cam)
	Studio.frame(cam, _model, azimuth, close_up, crop == "card")
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _save(label: String, button: Button) -> void:
	button.disabled = true
	var suffix := "3d-" + crop
	var image := await capture()
	if not is_instance_valid(button) or not is_inside_tree():
		return
	button.disabled = false
	if image == null or image.is_empty():
		UIManager.toast(I18n.t("Não foi possível preparar o retrato."), UIColors.RED)
		return
	Pose.choose_png(self, image, label, suffix)


func _action(text: String, cb: Callable, primary := false) -> Button:
	var b := UIKit.button(I18n.t(text), "InkButton" if primary else "GhostButton", cb)
	b.custom_minimum_size.y = UIKit.segment_height()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override(&"font_size", 22)
	return b


func _controls(box: BoxContainer, label: String, wide: bool) -> void:
	var title := UIKit.label(label, "H2", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(title)
	box.add_child(UIKit.segment([["rosto", "Rosto"], ["perfil", "Perfil"], ["card", "Card"]], crop, select))
	var row := UIKit.hbox(4)
	row.add_child(_action("← Girar", func(): orbit(-PI / 12, close_up)))
	_angle = UIKit.label("", "H3")
	_angle.custom_minimum_size.x = 88
	_angle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_angle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_angle)
	row.add_child(_action("Girar →", func(): orbit(PI / 12, close_up)))
	box.add_child(row)
	box.add_child(UIKit.segment([["neutro", "Neutro"], ["rubro", "Rubro"], ["livre", "Sem fundo"]], "neutro", _background))
	_caption = UIKit.label("", "Small")
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_caption)
	var actions: BoxContainer = UIKit.vbox(8) if wide else UIKit.hbox(8)
	var save := _action("Salvar PNG", Callable(), true)
	save.pressed.connect(_save.bind(label, save))
	actions.add_child(save)
	actions.add_child(_action("Fechar", UIManager.close_modal))
	box.add_child(actions)


static func open(w: GameWorld, f: Fighter) -> void:
	if f == null or UIManager.has_modal() or RealPhotos.needs_silhouette(f, w):
		return
	var screen := UIManager.get_viewport().get_visible_rect().size
	var wide := screen.x > screen.y and screen.x > 615
	var panel := BoxContainer.new()
	panel.vertical = not wide
	panel.set_meta(&"pc_wide", true)
	panel.add_theme_constant_override(&"separation", 12)
	var stage := Control.new()
	var max_height := 770.0 if wide else minf(680.0, (screen.x - 104.0) * 1.13)
	stage.custom_minimum_size.y = clampf(screen.y - (204 if wide else 570), 190, max_height)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(stage)
	var photo = new()
	photo.name = "Studio3D"
	stage.add_child(photo)
	var controls := UIKit.vbox(8)
	if wide:
		controls.custom_minimum_size.x = 322
		controls.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(controls)
	photo._controls(controls, f.display_name(), wide)
	UIManager.show_modal(panel)
	photo.setup(w, f, {}, 0.0, 0.0, true)
	photo.mouse_filter = Control.MOUSE_FILTER_STOP
	photo.mouse_default_cursor_shape = Control.CURSOR_DRAG
	photo.gui_input.connect(photo._drag)
	stage.resized.connect(photo._resize)
	photo.select("rosto")
