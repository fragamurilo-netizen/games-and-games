extends TextureRect
## Retrato fixo de exibição. Renderiza uma única vez e libera os corpos,
## as luzes, as malhas de cabelo e os buffers do estúdio antes do gongo.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")


static func available(w: GameWorld, a: Fighter, b: Fighter) -> bool:
	if AppSettings.no_rigs or DisplayServer.get_name() == "headless":
		return false
	if Quality.current() < Quality.HIGH and AppSettings.graphics_profile() != AppSettings.GraphicsProfile.DETAIL:
		if OS.has_feature("mobile") or AppSettings.fight_quality == 0:
			return false
	for f: Fighter in [a,b]:
		if RealPhotos.real_identity(f,w) or RealPhotos.show_photo(f,w):
			return false
	return true


static func mount(stage: Control, w: GameWorld, athlete: Fighter, side: int, rival_cm := 0) -> void:
	var portrait = new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var spacing := 0.492 if athlete.look.has("bx_div") else 0.452
	# O corte de busto usa a mesma escala dos pés da pesagem. A câmera
	# mostra 4,66 das 7,65 unidades do corpo. Não alinhar as testas.
	var cm := maxi(1, athlete.height_cm)
	var relative := clampf(float(cm) / maxi(cm,rival_cm), .74, 1.)
	var gaze := clampf(atan2(float(rival_cm-cm), 96.), -.25, .25) if rival_cm > 0 else 0.
	portrait.ready.connect(portrait._render.bind(w,athlete,side,gaze), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	stage.add_child(portrait)
	var place := func():
		var span := minf(stage.size.x * 0.64, stage.size.y * 1.34)
		# A distância segue o tamanho dos punhos, inclusive em telas largas.
		var x := stage.size.x * 0.5 + span * (-spacing if side == 0 else spacing)
		portrait.size = Vector2.ONE * span * relative
		var drop := (1. - relative) * span * 1.58
		portrait.position = Vector2(x - portrait.size.x * .5, drop + minf(0, stage.size.y - span) * .06)
	stage.resized.connect(place)
	place.call()


func _render(w: GameWorld, f: Fighter, side: int, gaze: float) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	HumanPortrait.ensure(f, w, _render.bind(w, f, side, gaze))
	var vp := SubViewport.new()
	vp.own_world_3d = true
	var level := Quality.current()
	vp.size = Vector2i.ONE * int([352,576,896,1536][level])
	vp.handle_input_locally = false
	vp.transparent_bg = true
	vp.msaa_3d = Quality.MSAA[level]
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var actor := Studio.build(w, f, vp, side, gaze)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var env := ArenaLight.environment(level, Color("#8FB4E8"), Color("#C8CCD2"))
	env.ambient_light_energy = 0.23
	env.tonemap_exposure = 1.18
	env.glow_enabled = false
	cam.environment = env
	var d := 1.0 if side == 0 else -1.0
	Studio.frame(cam, actor, d * 1.49, false, true)
	# Enquadrar a cabeça e o peito mantendo a margem acima do cabelo.
	cam.position.y += 0.05
	cam.fov = 9.3
	Studio.key_light(_light(vp, Vector3(3.2,3.38,.32*d), Color("#FFF3E8"), 1.72),level,cam.position.length())
	_light(vp, Vector3(.9,.62,3*d), Color("#D1E7FF"), 0.418)
	_light(vp, Vector3(-3,1.68,0.12*d), Color("#FF6C5E") if side == 0 else Color("#61A4FF"), 1.98)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp) or not is_inside_tree():
		return
	var picture := vp.get_texture().get_image()
	if picture != null and not picture.is_empty():
		picture.generate_mipmaps()
		texture = ImageTexture.create_from_image(picture)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vp.queue_free()


func _light(vp: SubViewport, from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.light_color = tint
	light.light_energy = power
	light.look_at_from_position(from, Vector3.ZERO)
	return light
