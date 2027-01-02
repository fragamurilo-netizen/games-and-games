extends RefCounted
## Canhão de acompanhamento da transmissão. Uma única luz com a lente na
## treliça e o facho apontado para o mesmo lugar. Sem mapa de sombras extra.
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const CORNERS := {"vermelho": Color("#FFC2AD"), "azul": Color("#A9D9FF")}
const SOLO := ["locutor", "vermelho", "azul", "vitoria", "festa", "round", "aceno"]
const GROUP := ["leitura", "instrucoes", "entrevista", "revista"]

var spot: SpotLight3D
var shaft: MeshInstance3D
var air: ShaderMaterial
var cue := ""
var _mark := Vector3.ZERO
var _volume := false


func _build(view: FightView3D) -> void:
	spot = SpotLight3D.new()
	spot.spot_angle_attenuation = .72
	spot.spot_attenuation = .48
	spot.spot_range = 84.
	spot.light_specular = .22
	spot.light_cull_mask = 3
	view._vp.add_child(spot)
	_volume = view._quality.level >= Quality.HIGH
	shaft = MeshInstance3D.new()
	var shape := Vector2(.52, 7.)
	shaft.mesh = ArenaSet.beam_mesh(shape, _volume)
	air = ArenaSet.beam_material(Color.WHITE, shape, _volume)
	shaft.material_override = air
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view._vp.add_child(shaft)


func _off(view: FightView3D) -> void:
	if cue.is_empty():
		return
	cue = ""
	spot.visible = false
	shaft.visible = false
	# A entrada do outro atleta pode ter começado já neste quadro.
	view._dimmed = -1
	view._dim_house(view.brain._walk_on())


func step(view: FightView3D, dt: float) -> void:
	var scene := view._scene
	var group := scene in GROUP
	if (not group and scene not in SOLO) or view.brain.production < 1 or view.brain.in_replay() \
			or not AppSettings.cinema or AppSettings.reduce_motion or view._quality.level < Quality.BALANCED or view.cues.busy():
		_off(view)
		return
	var mark := Vector3.ZERO
	var n := 0
	for fig: Dictionary in view._subjects:
		if fig.has("frame_hip"):
			mark += fig.root.transform * Vector3(fig.frame_hip)
			n += 1
		elif fig.has("ground"):
			# Locutor e árbitro já registram o apoio no espaço da arena.
			mark += Vector3(fig.ground)
			n += 1
	if n == 0:
		_off(view)
		return
	mark /= n
	mark.y = 0.
	if spot == null:
		_build(view)
	if cue != scene:
		cue = scene
		_mark = mark
		spot.visible = true
		shaft.visible = true
		var tint: Color = CORNERS.get(scene, Color("#FFE3B7") if scene in ["vitoria", "festa", "leitura"] else Color("#E5F0FF"))
		# A cor do canto aparece sobretudo no ar, preservando a pele.
		spot.light_color = Color("#FFF9EF").lerp(tint, .16)
		spot.light_energy = (2.2 if view._adv else 1.35) * (.78 if group else 1.)
		air.set_shader_parameter(&"tint", tint)
		if _volume:
			air.set_shader_parameter(&"radii", Vector2(.52, 7.) * (1.5 if group else 1.))
		air.set_shader_parameter(&"power", (.26 if group else .44) if _volume else .18)
		view._fans.set_shader_parameter(&"house", view.HOUSE * (.82 if group else .64))
		view._sun.light_energy = view.KEY * view._g_key * (.92 if group else .83)
		view._rim.light_energy = view.RIM * view._g_rim * 1.06
		for lamp in view._lamps:
			lamp.light_energy = view.LAMPS * view._g_lamps * .73
	else:
		_mark = _mark.lerp(mark, 1. - exp(-9. * dt))
	# A treliça gira com o octógono. Os atores e a câmera ficam no mundo.
	var half := view._bowl.rig_half
	var source := view._venue.transform * view._hall.transform * Vector3(half * (1. if scene == "azul" else -1.) / 7., view._bowl.rig_y - .6, half)
	var radius := 10.5 if group else 7.
	var length := source.distance_to(_mark)
	spot.spot_angle = rad_to_deg(atan(radius / length))
	spot.transform = Transform3D(Basis.looking_at(_mark - source), source)
	shaft.transform = ArenaSet.aim_beam(source, _mark).scaled_local(Vector3(radius / 7., 1., radius / 7.))
	if _volume:
		air.set_shader_parameter(&"clock", view._t)
