extends SubViewportContainer
## Prévia imóvel, sem relógio de luta, entrada na arena ou atualização a cada quadro.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")


var _viewport: SubViewport
var _cam: Camera3D
var _model: Node3D
var _stamp := 0
var _lamps: Node3D
var azimuth := 0.0
var close_up := false


func setup(w: GameWorld, actor: Fighter, changes: Dictionary, height: float, angle: float, close: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(height, height)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stretch = true
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i.ONE * maxi(160, int(height))
	_viewport.handle_input_locally = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var env := ArenaLight.environment(2, Color("#8FB4E8"), Color("#C8CCD2"))
	env.background_color = Color("#252B38")
	env.adjustment_contrast = 1.035
	env.adjustment_saturation = 1.01
	env.ambient_light_energy = 0.38
	env.tonemap_exposure = 1.27
	env.glow_enabled = false
	_cam = Camera3D.new()
	_cam.environment = env
	_viewport.add_child(_cam)
	_lighting()
	azimuth = angle
	close_up = close
	resized.connect(_frame, CONNECT_DEFERRED)
	show_actor(w, actor, changes)


func _lighting() -> void:
	# A principal contorna o nariz e o peitoral. A luz frontal secundária
	# abre as órbitas. O recorte oposto separa a nuca e o tecido escuro.
	_lamps = Node3D.new()
	_viewport.add_child(_lamps)
	for panel in [[Vector3(2.4,2.55,2.24),"FFF1E5",1.47],
			[Vector3(2.7,0.48,-2.36),"D7E5FF",0.49],
			[Vector3(-2.4,1.4,-1.6),"B7D6FF",1.28]]:
		var light := DirectionalLight3D.new()
		_lamps.add_child(light)
		light.light_energy = panel[2]
		light.light_color = Color(panel[1])
		light.look_at_from_position(panel[0],Vector3.ZERO)
		if _lamps.get_child_count() == 1:
			Studio.key_light(light,preload("res://scripts/ui/fight2d/fight_quality.gd").current(),54.)


func show_actor(w: GameWorld, actor: Fighter, changes: Dictionary = {}) -> void:
	# A mesma ficha pode envelhecer, mudar de equipe ou receber outro visual.
	# Inclui a roupa resolvida e os traços efetivos que Rig2D usa na luta.
	var draft := Fighter.from_dict(actor.to_dict())
	draft.look = actor.look.merged(changes, true)
	var world := w if w != null else GameWorld.new()
	var stamp := hash([draft.id, draft.face_seed, draft.eth, draft.sex, world.age_of(draft),
		draft.look0, draft.height_cm, draft.reach_cm, draft.natural_kg, draft.division, draft.nation,
		RealPhotos.model_look(draft, world), Wardrobe.fight_kit(world, draft)])
	if is_instance_valid(_model):
		if stamp == _stamp:
			_frame.call_deferred()
			return
		_viewport.remove_child(_model)
		_model.queue_free()
	_stamp = stamp
	# Método, e não função solta: quem fecha a tela antes da leitura acabar não pode ser chamado depois.
	HumanPortrait.ensure(draft, world, _portrait_read.bind(stamp, world, actor, changes))
	_model = Studio.build(world, draft, _viewport)
	_frame.call_deferred()


func _portrait_read(stamp: int, w: GameWorld, actor: Fighter, changes: Dictionary) -> void:
	if _stamp == stamp:
		_stamp = 0
		show_actor(w, actor, changes)


func orbit(delta_angle: float, close: bool) -> void:
	azimuth = wrapf(azimuth + delta_angle, -PI, PI)
	close_up = close
	_frame()


func _frame() -> void:
	if is_instance_valid(_model) and is_inside_tree() and is_visible_in_tree():
		if is_instance_valid(_lamps):
			_lamps.rotation.y = -azimuth
		Studio.frame(_cam, _model, azimuth, close_up)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
