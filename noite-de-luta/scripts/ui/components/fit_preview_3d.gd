extends SubViewportContainer
## Prévia imóvel, sem relógio de luta, entrada na arena ou atualização a cada quadro.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")


func setup(w: GameWorld, actor: Fighter, changes: Dictionary, height: float, angle: float, close: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(height, height)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stretch = true
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i.ONE * maxi(160, int(height))
	viewport.handle_input_locally = false
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#14181E")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CEDBEB")
	env.ambient_light_energy = 0.48
	var cam := Camera3D.new()
	cam.environment = env
	viewport.add_child(cam)
	for side in [1, -1]:
		var light := DirectionalLight3D.new()
		viewport.add_child(light)
		light.light_energy = 1.22 if side == 1 else 0.75
		light.light_color = Color("#FFF2E8") if side == 1 else Color("#BCCFF3")
		light.look_at_from_position(Vector3(2, 2, 1) if side == 1 else Vector3(-2, 1, -1), Vector3.ZERO)
	var draft := Fighter.from_dict(actor.to_dict())
	draft.look = actor.look.merged(changes, true)
	var model := Studio.build(w, draft, viewport)
	var refit := func():
		if is_instance_valid(cam) and cam.is_inside_tree() and is_inside_tree():
			Studio.frame(cam, model, angle, close)
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	resized.connect(refit, CONNECT_DEFERRED)
	refit.call_deferred()
