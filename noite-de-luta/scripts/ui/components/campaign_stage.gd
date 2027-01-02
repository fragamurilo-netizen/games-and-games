extends Control
## Palco isolado do mundo da luta. Um corte troca o ponto de vista e o
## interlocutor, sem remontar as pessoas nem voltar a respiração ao zero.
const Actor := preload("res://scripts/ui/components/campaign_stage_actor.gd")
const Floor := preload("res://scripts/ui/components/campaign_stage_set.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")

var _place := ""
var _seed := 0
var _hero: Fighter
var _rival: Fighter
var _view: SubViewport
var _cam: Camera3D
var _lens: ShaderMaterial
var _set: Floor
var _cast: Array[Actor] = []
var _quality: Quality
var _clock := 0.
var _age := 0.
var _speaker := ""
var _line := 0
var _mark := Vector3.ZERO
var _frame := 0.
var _elapsed := 0.


func setup(place: String, hero: Fighter, rival: Fighter, seed_value: int) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_place = place
	_hero = hero
	_rival = rival
	_seed = seed_value


func shot(index: int, speaker: String) -> void:
	if _line == index and _speaker == speaker:
		return
	_speaker = speaker
	_line = index
	_age = 0.
	if _cam:
		_direct(true)


func _ready() -> void:
	if not _hero:
		set_process(false)
		return
	_quality = Quality.new(AppSettings.fight_quality, OS.has_feature("mobile"), AppSettings.graphics_profile())
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.msaa_3d = Quality.MSAA[_quality.level]
	_view.mesh_lod_threshold = Quality.MESH_ERROR[_quality.level]
	add_child(_view)
	var surface := TextureRect.new()
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.texture = _view.get_texture()
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(surface)
	surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var room := Node3D.new()
	_view.add_child(room)
	_cam = Camera3D.new()
	_cam.near = .18
	_cam.far = 140.
	_cam.current = true
	_view.add_child(_cam)
	if AppSettings.cinema:
		_camera_finish(surface)
	_light(room)
	_set = Floor.new()
	room.add_child(_set)
	_set.build(_place, _seed, _quality.level)
	var pair := _speaker != "cover" and (_place in ["gym", "locker"] or (_place in ["scale", "press"] and _rival != null))
	var gap := 2.26
	if _place == "press" or _place == "gym":
		gap = 2.64
	elif _place == "scale":
		gap = 2.02
	for i in (2 if pair else 1):
		var member := Actor.new()
		var face := -PI * .5
		var pos := Vector3.ZERO
		if _speaker == "cover":
			face = -1.10
		elif pair:
			pos.x = -gap if i == 0 else gap
			if _place == "press":
				face += .19 if i == 0 else -.19
			else:
				face = -.19 if i == 0 else PI + .19
		member.mount(room, _place, _hero if i == 0 else _rival, i, pos, face)
		if _place == "belt" and i == 0:
			member.crown(_hero, _quality.level == Quality.PERFORMANCE)
		_cast.append(member)
	resized.connect(_resize)
	_resize()


func _resize() -> void:
	if _view and size.x >= 2. and size.y >= 2.:
		_view.size = _quality.resolution(size, get_screen_transform().get_scale())
		_direct(true)


## Mesma curva de cor da transmissão. Nos planos de diálogo o ponto
## focal acompanha o rosto, deixando o fundo e o público fora de foco.
func _camera_finish(surface: TextureRect) -> void:
	var grade := ShaderMaterial.new()
	grade.shader = preload("res://scripts/ui/fight2d/broadcast_grade.gdshader")
	# Sem a tabela de cores a cena inteira sai branca.
	preload("res://scripts/ui/fight2d/arena_grade.gd").new().bind(grade)
	surface.material = grade
	if _quality.level < Quality.HIGH:
		grade.set_shader_parameter(&"sharp", -.09)
		return
	_lens = ShaderMaterial.new()
	_lens.shader = preload("res://scripts/ui/fight2d/arena_lens.gdshader")
	_lens.render_priority = -127
	_lens.set_shader_parameter(&"fine_lens", _quality.level == Quality.ULTRA)
	_lens.set_shader_parameter(&"aperture", 1.07)
	var pane := MeshInstance3D.new()
	var screen := QuadMesh.new()
	screen.size = Vector2(2.,2.)
	pane.mesh = screen
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.material_override = _lens
	pane.extra_cull_margin = 200.
	_cam.add_child(pane)


func _light(room: Node3D) -> void:
	var warm := _place in ["gym", "locker", "belt"]
	var env := ArenaLight.environment(_quality.level, Color("#799ED3"), Color("#C7C5CE"))
	env.background_color = Color("#060811")
	env.ambient_light_energy = .31
	env.tonemap_exposure = 1.25
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.04
	_cam.environment = env
	var source := Vector3(-2.8, 3., 3.)
	if _place in ["gym", "locker"]:
		source.x = 2.75
	var key := _panel(room, source, Color("#FFEBD6") if warm else Color("#FFEEE3"), 1.58)
	Studio.key_light(key, _quality.level, 45.)
	_panel(room, Vector3(-source.x, .65, 1.7), Color("#BCCCEB"), .62)
	_panel(room, Vector3(.96, 1.8, -2.8), Color("#FFDDA1") if _place == "belt" else Color("#B4D9FF"), 1.55)


func _panel(room: Node3D, at: Vector3, tone: Color, power: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = tone
	lamp.light_energy = power
	room.add_child(lamp)
	lamp.look_at_from_position(at, Vector3.ZERO)
	return lamp


func _process(delta: float) -> void:
	if not _view or not is_visible_in_tree() or AppSettings.reduce_motion:
		return
	_elapsed += delta
	var rate := 30. if _quality.level <= Quality.BALANCED else 60.
	if _elapsed + .0001 < 1. / rate:
		return
	_frame = minf(.08, _elapsed)
	_elapsed = 0.
	_age += _frame
	_clock += _frame
	_direct(false)


func _direct(cut: bool) -> void:
	if _cast.is_empty():
		return
	var cover := _speaker == "cover"
	var duo := _cast.size() == 2 and not cover
	var still := AppSettings.reduce_motion
	var age := 1.54 if still else _age
	var t := 1.46 if still else _clock
	var focus := 1 if duo and _speaker in ["rival", "coach"] else 0
	for actor: Actor in _cast:
		actor.root.visible = not cover or actor.side == 0
		if not actor.root.visible:
			continue
		var aim := Vector3(.9 * sin(.63 * t), 7., 8.)
		if cover:
			aim = Vector3(-4.86, 6.4, 7.)
		elif duo and _place != "press":
			var opposite := _cast[1 - actor.side]
			aim = opposite.root.position + Vector3.UP * (6.83 * opposite.root.scale.y)
		elif _place == "press":
			aim = Vector3(-1.6 if _line % 2 else .8, 5.52, 7.5)
		elif _place == "belt":
			aim = Vector3(-3.7 + 6.5 * smoothstep(.35, 4.1, t), 8.5, 9.)
		var talking := _speaker == "player" if actor.side == 0 else _speaker in ["coach", "rival"]
		actor.perform(t, age, not still and talking, aim, cover, _cast[0].pad_mark)
	_set.advance(t)
	var ratio := maxf(.3, size.x / maxf(1., size.y))
	var glide := .54 if still else smoothstep(.0, 4.5, age)
	var gaze := _cast[focus].head
	var two := duo and (_line == 0 or _speaker in ["press","manager","announcer"])
	var screen_height := 4.72 - .54 * glide
	var angle := -.29 if focus == 0 else .29
	var tilt := -.033
	if cover:
		screen_height = maxf(4.67 - .44 * glide, 3.27 / ratio)
		gaze.x -= minf(.25, .155 * ratio) * screen_height * ratio
		angle = -.13
	elif two:
		gaze = (_cast[0].head + _cast[1].head) * .5
		gaze.y = maxf(_cast[0].head.y, _cast[1].head.y)
		screen_height = maxf(5.65 - glide * .86, (absf(_cast[0].head.x - _cast[1].head.x) + 2.7) / ratio)
		angle = (-.18 + .33 * glide) * (-1. if _line % 2 else 1.)
		if _place == "press":
			screen_height = maxf(screen_height, 6.3 - .7 * glide)
			tilt = .054
	elif duo:
		# Cruzar os ombros sem trocar os lados da tela na resposta.
		angle = .42 if focus == 0 else -.42
		if _place == "scale":
			angle *= 1.39
		if _place == "press":
			angle *= .46
			tilt = .071
		screen_height = maxf(3.73 - .38 * glide, 2.54 / ratio)
		gaze.x += (.095 if focus == 0 else -.095) * screen_height * minf(ratio, 1.3)
	elif _place == "belt":
		screen_height = maxf(8.75 - .62 * glide, 4.74 / ratio)
		angle = -.28 + .5 * glide
		tilt = -.078
	else:
		screen_height = maxf(5.36 - glide, 3.2 / ratio)
	var eye := .339 if _place != "belt" else .346
	gaze.y -= screen_height * (.5 - eye)
	_mark = gaze if cut else _mark.lerp(gaze, 1. - exp(-5.2 * _frame))
	if not still and not two:
		angle += .115 * glide
	_cam.fov = 24. if two else 21.
	var direction := Vector3(sin(angle) * cos(tilt), sin(tilt), cos(angle) * cos(tilt))
	var reach := .5 * screen_height / tan(deg_to_rad(_cam.fov * .5))
	_cam.look_at_from_position(_mark + direction * reach, _mark)
	if _lens:
		_lens.set_shader_parameter(&"focus_point", _mark + direction * 1.06)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
