extends Node
## Um retrato por aparência. A câmera só existe durante a exposição.
## As fichas usam a malha do funcionário. Um candidato ainda não tem corpo na cena.
const UI := preload("res://scripts/ui/office_theme.gd")
const SIZE := Vector2i(192, 224)
const LIMIT := 24
static var _photos := {}

var _target: TextureRect
var _data := {}
var _key := ""
var _job: HumanBuilder.BuildJob
var _exposing := false


func _ready() -> void:
	set_process(false)


func frame(row: Control, height := 98) -> TextureRect:
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 3, Color.TRANSPARENT, 4, 4))
	row.add_child(card)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = Vector2(height * 6.0 / 7.0, height)
	card.add_child(picture)
	return picture


func show_person(picture: TextureRect, data: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		picture.get_parent().hide()
		return
	_target = picture
	_data = data
	_key = JSON.stringify([data.nome, data.sexo, data.idade, data.aparencia])
	picture.accessibility_name = "Retrato de " + str(data.nome)
	picture.texture = _photos.get(_key)
	set_process(_job != null or picture.texture == null)


func _process(_delta: float) -> void:
	if _exposing:
		return
	if _job:
		if not _job.done():
			return
		var finished := _job
		_job = null
		if finished.tag != _key or not is_instance_valid(_target):
			finished.drop()
			return
		_expose(HumanBuilder.assemble(finished.take()))
		return
	if not is_instance_valid(_target) or not _target.is_visible_in_tree() or _target.texture != null:
		set_process(false)
		return
	for w: Worker in get_tree().get_nodes_in_group("work_day_workers"):
		if w.emp != null and w.emp.id == _data.id:
			if not w.ready_body() or w._job != null:
				return
			var copy := w.body.duplicate(0) as Node3D
			(copy.get_node("esqueleto") as Skeleton3D).reset_bone_poses()
			_expose(copy)
			return
	var appearance: Dictionary = _data.aparencia.duplicate()
	appearance.merge({"nome": _data.nome, "sexo": _data.sexo, "idade": _data.idade}, true)
	_job = HumanBuilder.start(appearance, _key)


func _expose(model: Node3D) -> void:
	_exposing = true
	var key := _key
	var photo := SubViewport.new()
	photo.size = SIZE
	photo.world_3d = World3D.new()
	photo.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(photo)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("7d9a98")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# A mesma curva do escritório preserva textura em cabelos grisalhos e peles claras.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1
	env.tonemap_white = 6.0
	env.ambient_light_color = Color("dee5ef")
	env.ambient_light_energy = 0.38
	photo.world_3d.environment = env
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-27, 38, 0)
	fill.light_energy = 0.86
	photo.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 220, 0)
	rim.light_color = Color("c1e8ff")
	rim.light_energy = 0.4
	photo.add_child(rim)
	var camera := Camera3D.new()
	var h := float(model.get_meta("j").H)
	camera.fov = 28
	camera.position = Vector3(0, h * 0.921, h * 0.466)
	photo.add_child(camera)
	model.rotation.y = 0.14
	model.visible = true
	photo.add_child(model)
	await RenderingServer.frame_post_draw
	var image := photo.get_texture().get_image()
	photo.queue_free()
	_exposing = false
	if image == null:
		set_process(false)
		return
	if _photos.size() >= LIMIT:
		_photos.erase(_photos.keys()[0])
	_photos[key] = ImageTexture.create_from_image(image)
	if is_instance_valid(_target) and _key == key:
		_target.texture = _photos[key]
		set_process(false)


func _exit_tree() -> void:
	if _job:
		_job.drop()
		_job = null
