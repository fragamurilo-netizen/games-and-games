extends TextureRect
## O atleta do cartaz feito com o boneco 3D da luta (4.21.0): mesma malha, rosto, tatuagem e calção,
## em pose de estúdio, com três luzes e recorte transparente. Desenha uma vez e guarda a imagem.

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Lineup := preload("res://scripts/ui/components/lineup_portrait.gd")
const INK := preload("res://scripts/ui/night_art/night_figure.gdshader")
enum Pose { STARE, FRONT, GUARD }
enum Grade { CINEMA, MONO, DUO, DOTS, WASH }
const KEEP := 10

static var _shots := {}
static var _busy := false


## `span` é a altura do quadro em alturas de corpo: 0.27 mostra cabeça e ombros, 0.5 vai à cintura.
static func make(w: GameWorld, f: Fighter, right: bool, pose: Pose, span: float, px: Vector2) -> TextureRect:
	var t: TextureRect = new()
	t.name = "NightFigure"
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = px
	t.ready.connect(t._shoot.bind(w, f, right, pose, span, px.x / px.y), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	return t


func ink(grade: Grade, color: Color, accent: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = INK
	m.set_shader_parameter("grade", int(grade))
	m.set_shader_parameter("ink", color)
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	m.set_shader_parameter("cells", size.y / 4.6)
	material = m


static func pending() -> bool:
	return _busy


func _shoot(w: GameWorld, f: Fighter, right: bool, pose: Pose, span: float, aspect: float) -> void:
	var key := "%d|%d|%s|%d|%.2f|%.2f" % [w.get_instance_id(), f.id, str(hash(f.look)), int(right) + int(pose) * 2, span, aspect]
	if _shots.has(key):
		texture = _shots[key]
		return
	# Um atleta por vez: montar quatro malhas no mesmo quadro travava o toque no celular.
	while _busy:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_busy = true
	modulate.a = 0.0
	var done := false
	HumanPortrait.ensure(f, w, Callable())
	var level := Quality.current()
	var tall := int([512, 720, 960, 1280][level])
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(roundi(tall * aspect), tall)
	vp.handle_input_locally = false
	vp.transparent_bg = true
	vp.msaa_3d = Quality.MSAA[level]
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	_stage(vp, w, f, right, pose, span, level)
	await RenderingServer.frame_post_draw
	_busy = false
	if not is_instance_valid(vp) or not is_inside_tree():
		return
	var picture := vp.get_texture().get_image()
	if picture != null and not picture.is_empty():
		picture.generate_mipmaps()
		texture = ImageTexture.create_from_image(picture)
		while _shots.size() >= KEEP:
			_shots.erase(_shots.keys()[0])
		_shots[key] = texture
		done = true
	vp.queue_free()
	if done and Anim.on():
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	else:
		modulate.a = 1.0


func _exit_tree() -> void:
	# Fechar o cartaz no meio da foto não pode prender a fila.
	if get_child_count() > 0:
		_busy = false


func _stage(vp: SubViewport, w: GameWorld, f: Fighter, right: bool, pose: Pose, span: float, level: int) -> void:
	var side := 1 if right else 0
	var d := -1.0 if right else 1.0
	var rig := Studio._studio_rig(w, f, side)
	var body := Node3D.new()
	vp.add_child(body)
	var model := Human3D.make(rig, body)
	var locks := HumanLocks.make(rig, body)
	# De perfil os braços ficam soltos: luva na frente tapava o rosto do outro no cartaz.
	var top := Lineup._pose(model, rig, locks, pose == Pose.GUARD, side)
	var at: Vector3 = model.at(Body3D.B_HEAD, model.rest_pos[Human3D.B_EYE])
	# Queixo baixo e testa franzida: cartaz não é foto de documento.
	model.mood(0.0, 0.0, 0.10, 0.62, 0.30, 0.0)
	var axis := Vector3(1.0, 0.01, d * [3.6, 0.24, 0.62][pose]).normalized()
	var cam := Camera3D.new()
	vp.add_child(cam)
	var env := ArenaLight.environment(level, Color("#8FA6C8"), Color("#B9B6BE"))
	env.ambient_light_energy = 0.12
	env.tonemap_exposure = 0.94
	env.glow_enabled = false
	cam.environment = env
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 13.0
	var height := top * span
	# Os olhos ficam no terço de cima; o resto do quadro é ombro, peito e luva.
	# De perfil, o rosto fica um pouco além do meio, com a nuca e o ombro saindo pela borda.
	var target := Vector3(at.x - height * 0.10 if pose == Pose.STARE else 0.0, at.y - height * (0.5 - 0.36), 0.0)
	cam.look_at_from_position(target + axis * height * 0.5 / tan(deg_to_rad(cam.fov) * 0.5), target)
	cam.current = true
	# Luz dura de cima, quase nada de preenchimento e dois recortes: é o contraste dos cartazes.
	var across := axis.cross(Vector3.UP).normalized()
	Studio.key_light(_lamp(vp, axis * 2.0 + Vector3.UP * 3.0 + across * 1.7 * d, Color("#FFF3E4"), 1.55), level, cam.position.distance_to(target))
	_lamp(vp, axis * 1.6 + Vector3.UP * 0.3 - across * 2.4 * d, Color("#C9D8F2"), 0.26)
	_lamp(vp, -axis * 1.6 + Vector3.UP * 1.3 + across * 2.0, Color("#FFFFFF"), 2.0)
	_lamp(vp, -axis * 1.6 + Vector3.UP * 1.3 - across * 2.0, Color("#FFFFFF"), 2.0)


func _lamp(vp: SubViewport, from: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	vp.add_child(light)
	light.light_color = tint
	light.light_energy = power
	light.look_at_from_position(from, Vector3.ZERO)
	return light
