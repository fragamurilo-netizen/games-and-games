extends Node3D
## Cenários dos intervalos da campanha. Toda a cenografia fixa compartilha
## três lotes de instâncias. Só o que pode se mover ganha um nó próprio.
const Ceremony := preload("res://scripts/ui/fight2d/ceremony_props_3d.gd")
const DARK := Color("#101219")
const METAL := Color("#465263")
const RED := Color("#96232E")
const CREAM := Color("#FFE9BE")
const ICE := Color("#B5DCFF")
const CABLE := Color("#0A0B0D")

var _poses: Array[Array] = [[], [], []]
var _inks: Array[Array] = [[], [], []]
var _beams: Array[ShaderMaterial] = []
var _belt: Node3D
var _stands: ShaderMaterial
var _volume := false


func build(room: String, seed_value: int, level: int) -> void:
	_volume = AppSettings.cinema and level >= 1
	_box(Vector3(0., -.1, 0.), Vector3(60., .2, 46.), DARK)
	match room:
		"gym":
			_gym()
		"locker":
			_locker()
		"scale", "press":
			_media(room == "press")
		"belt", "cage":
			_arena(seed_value, room == "belt")
	_flush()


func advance(t: float, waist: Transform3D) -> void:
	if _belt:
		_belt.transform = Transform3D(Basis(-waist.basis.z, waist.basis.y, waist.basis.x), waist.origin)
	if _stands:
		var cheer := .32 if not _belt else .48 + .39 * smoothstep(.12, 1.7, t)
		_stands.set_shader_parameter(&"reaction", Vector2(t, cheer + .055 * sin(3.8 * t)))
	for beam in _beams:
		beam.set_shader_parameter(&"clock", t)


func _box(at: Vector3, dimensions: Vector3, tint: Color, lit := false, roll := .0) -> void:
	var group := int(lit)
	_poses[group].append(Transform3D(Basis(Vector3.BACK, roll).scaled_local(dimensions), at))
	_inks[group].append(tint)


func _tube(a: Vector3, b: Vector3, r: float, tint: Color) -> void:
	var pose := ArenaSet.aim_beam(a, b)
	pose.basis = pose.basis.scaled_local(Vector3(r, 1., r))
	_poses[2].append(pose)
	_inks[2].append(tint)


func _flush() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.
	cylinder.bottom_radius = 1.
	cylinder.height = 1.
	cylinder.rings = 0
	cylinder.radial_segments = 24
	for group in _poses.size():
		if _poses[group].is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cylinder if group == 2 else BoxMesh.new()
		batch.use_colors = true
		batch.instance_count = _poses[group].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _poses[group][i])
			var tint: Color = _inks[group][i]
			batch.set_instance_color(i, tint if group == 1 else tint.darkened(.36))
		var coat := StandardMaterial3D.new()
		coat.vertex_color_use_as_albedo = true
		coat.vertex_color_is_srgb = true
		coat.roughness = .49
		if group == 1:
			coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_batch(batch, coat)
	_poses.clear()
	_inks.clear()


func _batch(batch: MultiMesh, mat: Material) -> void:
	var item := MultiMeshInstance3D.new()
	add_child(item)
	item.multimesh = batch
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _piece(parent: Node3D, at: Vector3, geo: Mesh, mat: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	parent.add_child(item)
	item.mesh = geo
	item.position = at
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return item


func _decal(at: Vector3, title: String, height: float, tint: Color, roll := .0) -> void:
	var sign := Label3D.new()
	add_child(sign)
	sign.font = UfcTv.heavy()
	sign.font_size = 96
	sign.pixel_size = height / 96.
	sign.outline_size = 0
	sign.modulate = tint
	sign.text = title
	sign.position = at
	sign.rotation.z = roll


func _shine(at: Vector3, size: Vector2, tint: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = FightView3D._halo()
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var panel := QuadMesh.new()
	panel.size = size
	_piece(self, at, panel, mat)


func _shaft(source: Vector3, target: Vector3, tint: Color) -> void:
	var spread := Vector2(.31, 2.13)
	var mat := ArenaSet.beam_material(tint, spread, _volume)
	mat.set_shader_parameter(&"power", .54 if _volume else .16)
	_piece(self, source, ArenaSet.beam_mesh(spread, _volume), mat).transform = ArenaSet.aim_beam(source, target)
	if _volume:
		_beams.append(mat)


func _locker() -> void:
	_box(Vector3(0., 5., -7.8), Vector3(48., 24., .2), DARK)
	for i in range(-8, 9):
		var x := i * 2.25
		var opened := i in [-4, -1, 3, 6]
		var steel := Color("#212938") if i % 3 else Color("#1A2230")
		_box(Vector3(x, 4.45, -6.3), Vector3(2.24, 8.9, 1.98), DARK)
		if opened:
			# Nicho de madeira com iluminação própria e toalha pendurada.
			_box(Vector3(x, 4.12, -5.26), Vector3(2.05, 8.2, .14), Color("#3A241E"))
			_box(Vector3(x, 7.97, -5.16), Vector3(1.82, .044, .08), CREAM, true)
			_shine(Vector3(x, 7.94, -5.02), Vector2(5.2, 3.2), Color(CREAM, .69))
			_tube(Vector3(x-.96, 6.8, -4.57), Vector3(x+.96, 6.8, -4.57), .056, METAL)
			for k in 7:
				_box(Vector3(x-.15+.13*k, 5.44, -4.44 + .05*cos(2.6*k)),
					Vector3(.16, 2.85+.09*sin(2.8*k), .21), RED.darkened(.14 * (k % 2)))
			for k in [-1., 1.]:
				_box(Vector3(x + 1.08*k, 4.45, -4.86), Vector3(.09, 8.9, 1.02), steel)
			continue
		_box(Vector3(x, 4.42, -4.88), Vector3(2.16, 8.71, .98), steel)
		for j in 4:
			_box(Vector3(x, 7.1 - .125*j, -4.37), Vector3(1.35, .068, .07), CABLE)
		_box(Vector3(x+.67, 4.82, -4.31), Vector3(.34, .75, .12), DARK)
		_box(Vector3(x+.67, 4.82, -4.24), Vector3(.092, .45, .12), METAL)
		_box(Vector3(x, 7.9, -4.35), Vector3(.74, .38, .06), METAL)
		_decal(Vector3(x, 7.9, -4.30), "%02d" % (i+14), .34, CREAM)
	_box(Vector3(0., 9., -4.45), Vector3(43., .2, 1.16), CABLE)
	_box(Vector3(0., 8.95, -3.85), Vector3(42., .066, .04), ICE, true)
	for j in 3:
		_box(Vector3(0., 1.86, -2.53-j*.48), Vector3(40., .2, .44), Color("#6E4027"))
	for i in range(-5, 6):
		_box(Vector3(i*4.06, .9, -2.86), Vector3(.19, 1.8, .86), DARK)
	_box(Vector3(-3., 10.2, -3.82), Vector3(4.6,.34,1.16), DARK)
	_box(Vector3(-3., 10., -3.82), Vector3(4.4,.072,1.04), ICE, true)
	_shaft(Vector3(-3., 10., -3.8), Vector3(-.6, .0, -.4), ICE)


func _gym() -> void:
	_box(Vector3(0., 6., -10.2), Vector3(60., 25., .2), Color("#262732"))
	_box(Vector3(0., 4.52, -10.), Vector3(60., 1.31, .15), RED)
	for i in range(-6, 7):
		var x := i * 3.72
		_box(Vector3(x, 8., -10.), Vector3(3.48, 3.42, .13), Color("#78878F"), true)
		for k in 3:
			_box(Vector3(x+(k-1.)*.86, 8., -9.9), Vector3(.072, 3.42, .11), DARK)
			_box(Vector3(x, 8.+(k-1.)*.86, -9.89), Vector3(3.48, .072, .11), DARK)
	# Cordas do ringue de treino e sacos suspensos.
	for k in 4:
		var y := 2.05 + k * .98
		_tube(Vector3(-22.,y,-7.62), Vector3(22.,y,-7.62), .084, RED if k==3 else METAL)
	_box(Vector3(0., 11.21, -4.3), Vector3(54., .28, .39), METAL)
	for i in range(-3, 4):
		var x := i * 5.33 + .56
		var top := Vector3(x, 7.38, -4.3)
		_tube(top, top-Vector3.UP*5.92, .84, DARK)
		_tube(top-Vector3.UP*.21, top-Vector3.UP*.57, .86, RED)
		_tube(top-Vector3.UP*5.32, top-Vector3.UP*5.65, .86, RED)
		_decal(top+Vector3(0.,-2.69,.87), "CAGEPULSE", .53, Color("#8794A4"), PI*.5)
		for k in [-1., 1.]:
			_tube(top+Vector3(k*.63, 0., .12), top+Vector3.UP*1.71, .046, METAL)
		_tube(top+Vector3.UP*1.71, top+Vector3.UP*3.73, .046, CABLE)
	for x in [-6., 1., 6.]:
		_shine(Vector3(x, 8., -9.61), Vector2(12., 9.), Color(CREAM, .34))
		_shaft(Vector3(x, 8.8, -9.53), Vector3(x-5., .0, 2.), CREAM)


func _media(press: bool) -> void:
	_box(Vector3(0., 5., -5.66), Vector3(58., 20., .27), DARK)
	_box(Vector3(0., 5., -5.34), Vector3(11.6, 20., .32), Color("#1E2635"))
	for i in range(-3, 4):
		for j in 6:
			var brand := (j + i) % 2 == 0
			var pos := Vector3(i * 3.4, 1.95 + j*1.59, -5.10)
			if brand:
				_decal(pos, "CAGEPULSE", .47, Color("#646B78"))
			else:
				_decal(pos, "MMA", .59, Color("#904655"))
				_box(pos + Vector3.DOWN*.28, Vector3(.99,.04,.04), RED)
	for k in [-1., 1.]:
		var tone := Color("#F03C55") if k < 0. else Color("#4A96E8")
		for j in 3:
			_box(Vector3((5.92+j*.26)*k, 6., -5.04), Vector3(.09, 18., .15), tone, true)
		_shine(Vector3(6.1*k, 6.97, -4.8), Vector2(5., 15.), Color(tone,.79))
		_shaft(Vector3(7.9*k, 10.8, -4.), Vector3(1.8*k, 0., .0), tone)
	if not press:
		return
	_box(Vector3(0., 1.54, 1.91), Vector3(14., 3.08, 2.29), DARK)
	_box(Vector3(0., 3.07, 1.93), Vector3(14.16, .16, 2.38), Color("#2E303A"))
	_box(Vector3(0., 2.89, 3.1), Vector3(14., .057, .14), RED)
	_decal(Vector3(0., 2.04, 3.09), "CAGEPULSE", .96, Color("#C4CBD5"))
	for k in [-1., 1.]:
		_box(Vector3(2.64*k, 3.58, -.92), Vector3(2.5, 3.01, .46), CABLE)
		var foot := Vector3(1.32*k, 3.18, 2.65)
		var neck := Vector3(1.48*k, 4.06, 1.98)
		_tube(foot, foot+Vector3.UP*.08, .31, CABLE)
		_tube(foot, neck, .047, METAL)
		_box(neck, Vector3(.57, .38, .48), RED)
		_decal(neck+Vector3.BACK*.25, "MMA", .20, Color.WHITE)
		_tube(neck+Vector3(0., .13, -.09), neck+Vector3(.1*k, .39, -.38), .17, CABLE)
		var drink := Vector3(4.32*k, 3.15, 2.33)
		_tube(drink, drink+Vector3.UP*.92, .19, METAL)
		_tube(drink+Vector3.UP*.19, drink+Vector3.UP*.64, .197, DARK)
		_tube(drink+Vector3.UP*.91, drink+Vector3.UP*1.06, .124, ICE)


func _arena(seed_value: int, victory: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	var seat := QuadMesh.new()
	seat.size = Vector2(3.37, 6.24)
	crowd.mesh = seat
	crowd.use_custom_data = true
	crowd.use_colors = true
	crowd.instance_count = 21 * 8
	for i in crowd.instance_count:
		var row := floorf(i / 21.)
		if i % 21 == 0:
			_box(Vector3(0., 1.23 + 2.15*row, -15.4 - 2.65*row), Vector3(65., 3.24, .3), Color("#0B101B"), true)
		var at := Vector3((i%21 - 10.)*2.57 + fmod(row,2.)*1.24, 2.41 + 2.15*row, -15. - 2.65*row)
		crowd.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		crowd.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),.1))
		crowd.set_instance_color(i, Color("#9BB6E3")*.74)
	_stands = ShaderMaterial.new()
	_stands.shader = preload("res://scripts/ui/fight2d/stands_3d.gdshader")
	_stands.set_shader_parameter(&"people", preload("res://assets/corpo3d/torcida.png"))
	_stands.set_shader_parameter(&"still", float(AppSettings.reduce_motion))
	_stands.set_shader_parameter(&"house", .51)
	_stands.set_shader_parameter(&"spill", .38)
	_batch(crowd, _stands)
	var grid := ShaderMaterial.new()
	grid.shader = preload("res://scripts/ui/fight2d/cage_focus.gdshader")
	grid.set_shader_parameter(&"chain", FightView3D._chain_texture())
	grid.set_shader_parameter(&"repeats", Vector2(39., 10.))
	grid.set_shader_parameter(&"focus", Vector3(0., 5.5, 0.))
	var fence := QuadMesh.new()
	fence.size = Vector2(34., 8.4)
	_piece(self, Vector3(0., 4.2, -8.), fence, grid)
	_tube(Vector3(-17.,8.45,-8.), Vector3(17.,8.45,-8.), .24, DARK)
	var tone := CREAM if victory else ICE
	for k in [-1., 1.]:
		var post := Vector3(5.73*k, 0., -7.81)
		_tube(post, post+Vector3.UP*8.64, .43, DARK)
		_decal(post+Vector3(0.,5.32,.47), "CAGEPULSE", .72, Color("#BEC5D0"), PI*.5)
		_shaft(Vector3(k*9., 13.92, -12.), Vector3(-k*1.8,1.,-1.), tone)
		_shaft(Vector3(k*13., 13.92, -12.), Vector3(k*3.,1.,-1.), tone)
	_box(Vector3(0.,11.93,-16.59), Vector3(53.,.57,.36), DARK)
	for i in range(-8, 9):
		var lamp := Vector3(i*2.39, 11.93, -16.2)
		_box(lamp, Vector3(.93, .21, .27), tone, true)
		_shine(lamp+Vector3.BACK*.17, Vector2(5., 4.3), tone)
	if victory:
		_champion()


func _champion() -> void:
	_belt = Node3D.new()
	add_child(_belt)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("#161215")
	leather.roughness = .44
	var strap := SphereMesh.new()
	_piece(_belt, Vector3.ZERO, strap, leather).scale = Vector3(1.72,.7,1.34)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#F2BD54")
	gold.metallic = .31
	gold.roughness = .21
	for i in 3:
		var plate := CylinderMesh.new()
		plate.radial_segments = 8
		plate.height = .13
		plate.top_radius = .49
		plate.bottom_radius = .54
		var part := _piece(_belt, Vector3(0., 0., .65+i*.061), plate, leather if i==1 else gold)
		var width := 1. - .205*i
		part.rotation.x = PI*.5
		part.scale = Vector3(width*1.26, 1., width)
	Ceremony.relief(_belt, "MMA")
