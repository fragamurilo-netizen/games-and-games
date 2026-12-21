extends MultiMeshInstance3D
## Pegadas nascem do deslocamento de cada corpo. Uma única malha reutiliza
## os lugares das marcas antigas. A maré apaga o que o mar cobriu.
const LIMIT := 112
const TICK := 0.095
const RANGE := 24.0
const LIFE := 72.0
var game: Node
var _time := 0.0
var _walkers := {}
var _next := 0
var _count := 0
var _samples := 0
var _marks := []


func setup(g: Node) -> void:
	game = g
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _allocate() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.18, 0.34)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/footprint.gdshader")
	plane.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0


func _physics_process(delta: float) -> void:
	_time += delta
	if _time < TICK:
		return
	var dt := _time
	_time = 0.0
	var p: Player = game.player
	var pos := p.global_position
	if _count:
		_erode(dt, pos, Weather.current.rain if Weather.current else 0.0)
	if game.costa and not game.costa.data.pa_rect.has_point(Vector2(pos.x, pos.z)):
		if game.costa.data.biome_at(pos.x, pos.z) not in [WorldData.AREIA, WorldData.RESTINGA, WorldData.OCEANO]:
			_walkers.clear()
			return
	elif not game.city.terrain.surface_at(pos.x, pos.z).begins_with("areia"):
		_walkers.clear()
		return
	_samples += 1
	if p.mode == Player.FOOT and p.is_on_floor():
		_follow(p, 1.0)
	var near := 0
	for id in game.npcs.bodies:
		var actor: NpcBody = game.npcs.bodies[id]
		if actor.visible and actor.person.state in [Person.WALK, Person.FLEE] and pos.distance_squared_to(actor.global_position) < RANGE * RANGE:
			_follow(actor, clampf(actor.head_h / 1.72, 0.56, 1.16))
			near += 1
			if near >= 12:
				break
	for id in _walkers.keys():
		if _walkers[id].tick != _samples:
			_walkers.erase(id)


func _follow(actor: Node3D, scale_factor: float) -> void:
	var pos := actor.global_position
	var id := actor.get_instance_id()
	if not _walkers.has(id):
		_walkers[id] = {"pos": pos, "side": 1.0, "tick": _samples}
		return
	var state: Dictionary = _walkers[id]
	state.tick = _samples
	var d: Vector3 = pos - state.pos
	d.y = 0.0
	var length := d.length()
	if length < 0.64 * scale_factor:
		return
	state.pos = pos
	if length > 1.9:
		return
	var forward := d / length
	var lateral := forward.cross(Vector3.UP)
	var foot: Vector3 = pos + lateral * 0.098 * float(state.side) * scale_factor
	state.side *= -1.0
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.26, foot - Vector3.UP * 0.42, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.72:
		return
	var surface: String = Terrain.ground_at(hit.position).tipo
	if surface.begins_with("areia"):
		_stamp(hit.position, hit.normal, forward, state.side, scale_factor, surface == "areia_molhada")


func _stamp(pos: Vector3, normal: Vector3, direction: Vector3, side: float, scale_factor: float, wet: bool) -> void:
	if not multimesh:
		_allocate()
	var x := direction.cross(normal).normalized()
	var axes := Basis(x, normal, x.cross(normal)).scaled(Vector3.ONE * scale_factor)
	multimesh.set_instance_transform(_next, Transform3D(axes, pos + normal * 0.009))
	var custom := Color(1.0, side, float(wet), 1.0)
	var mark := {"pos": pos, "life": LIFE, "custom": custom}
	if _next == _marks.size():
		_marks.append(mark)
	else:
		_marks[_next] = mark
	multimesh.set_instance_custom_data(_next, custom)
	_count = mini(_count + 1, LIMIT)
	multimesh.visible_instance_count = _count
	visible = true
	_next = (_next + 1) % LIMIT


func _erode(dt: float, center: Vector3, rain: float) -> void:
	var alive := 0
	for i in _count:
		var mark: Dictionary = _marks[i]
		if mark.life <= 0.0:
			continue
		var pos: Vector3 = mark.pos
		mark.life -= dt * (1.0 + 10.0 * rain)
		if pos.distance_squared_to(center) > 62.0 * 62.0:
			mark.life = 0.0
		elif (i + _samples) % 5 == 0 and pos.y < 1.4:
			var sea := Water.at_p(pos)
			if sea and sea.height_at(pos.x, pos.z) >= pos.y:
				mark.life = 0.0
		if mark.life > 0.0:
			alive += 1
		var value: Color = mark.custom
		value.r = smoothstep(0.0, 0.66 * LIFE, mark.life)
		multimesh.set_instance_custom_data(i, value)
	if alive == 0:
		multimesh.visible_instance_count = 0
		visible = false
		_next = 0
		_count = 0
		_marks.clear()
