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
var upper_body := false


func setup(w: GameWorld, actor: Fighter, changes: Dictionary, height: float, angle: float, close: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(height, height)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stretch = true
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i.ONE * maxi(160, int(height))
	_viewport.handle_input_locally = false
	add_child(_viewport)
	_cam = Camera3D.new()
	_viewport.add_child(_cam)
	_lamps = Studio.lighting(_viewport,_cam)
	azimuth = angle
	close_up = close
	resized.connect(_frame, CONNECT_DEFERRED)
	show_actor(w, actor, changes)


func show_actor(w: GameWorld, actor: Fighter, changes: Dictionary = {}) -> void:
	# A mesma ficha pode envelhecer, mudar de equipe ou receber outro visual.
	# Inclui a roupa resolvida e os traços efetivos que Rig2D usa na luta.
	var draft := Workshop.double_of(actor)
	# Com a ficha de nascença guardada, o rosto e o cabelo continuam os dele enquanto o corpo muda.
	if not changes.is_empty():
		BodyDesign.keep_birth(draft)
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
	if not changes.is_empty() and HumanPortrait.allowed(draft, world):
		# A leitura do rosto novo leva segundos. Até lá vale um esboço feito da leitura dele.
		var key := HumanPortrait.key_of(draft, world)
		if HumanPortrait.pack(key).is_empty():
			HumanPortrait.sketch(key, HumanPortrait.pack(HumanPortrait.key_of(actor, world)), load("res://scripts/autoload/portraits.gd").spec_of(world, draft))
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
		Studio.frame(_cam, _model, azimuth, close_up, upper_body)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
