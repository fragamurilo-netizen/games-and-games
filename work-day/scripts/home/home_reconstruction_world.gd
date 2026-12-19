extends Node3D
## Roofless 3D house built from a data plan. Collision has the full architectural height.
## This scene lives in a separate World3D, not the office.
const INTERACT_RADIUS := 0.87
const WALK := 3.15
const SOLID := 1
var geometry: Node3D
var player: CharacterBody3D
var resident: CharacterBody3D
var camera: Camera3D
var indicator: MeshInstance3D
var target_positions: Dictionary = {}
var plan: Dictionary
var foundation: AABB
var _colors: Dictionary
var _materials: Dictionary = {}
var _resident_anim: HumanAnimator
var _player_anim: HumanAnimator
var _player_display: Node3D
var _furniture_centers := {}
var _resident_route: Array[Vector3] = []
var _resident_goal := ""
var _actor_pose_until := 0.0
var _actor_pose := "parado"
var _drive := Vector2.ZERO
var _high_camera := false
var _sun: DirectionalLight3D
var _camera_height := 10.8
var _camera_track := 0.54

func build(current_plan: Dictionary, palette: Dictionary, family: Dictionary, boss_looks: Dictionary) -> void:
	plan = current_plan
	_colors = palette.duplicate()
	_colors.merge(plan.get("palette", {}), true)
	geometry = Node3D.new()
	geometry.name = "ArredoresECasa"
	add_child(geometry)
	var bounds: Array = plan.max_bounds
	foundation = AABB(Vector3(bounds[0], -0.25, bounds[1]), Vector3(bounds[2] - bounds[0], 0.26, bounds[3] - bounds[1]))
	_box(foundation.get_center(), foundation.size, "grass")
	if plan.has("landscape"):
		for row: Array in plan.landscape:
			_box(Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[5]), str(row[6]))
	else:
		_box(Vector3(0.0, 0.019, 6.3), Vector3(18.0, 0.035, 1.35), "path")
		_box(Vector3(0.0, 0.017, 7.65), Vector3(19.0, 0.024, 1.28), "road")
		_box(Vector3(-0.5, 0.018, 4.8), Vector3(1.36, 0.033, 2.68), "path")
	for row: Array in plan.floors:
		_box(Vector3(row[0], 0.024, row[1]), Vector3(float(row[2]) * 2.0, 0.045, float(row[3]) * 2.0), str(row[4]))
	for row: Array in plan.walls:
		_wall(_xz([row[0], row[1]]), _xz([row[2], row[3]]))
	for row: Array in plan.openings:
		_trim(row)
	for row: Array in plan.get("fence", []):
		_garden_fence(_xz([row[0], row[1]]), _xz([row[2], row[3]]), float(row[4]))
	for row: Array in plan.get("features", []):
		_solid_piece(Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[5]), str(row[6]), bool(row[7]))
	for row: Array in plan.furniture:
		_furnish(row)
	for id: String in plan.targets:
		target_positions[id] = _xz(plan.targets[id])
	player = _person("Player", _xz(plan.spawn))
	var clothes := boss_looks.duplicate(true)
	clothes["idade"] = maxi(22, int(clothes.get("idade", 36)))
	clothes["camiseta"] = true
	clothes["roupa"] = "casual"
	_player_anim = _avatar(player, clothes, 510)
	resident = _person("Lia", _xz(plan.family.stations.dinner), true)
	var looks: Dictionary = family.appear.duplicate()
	looks["sexo"] = family.sex
	looks["nome"] = family.name
	looks["idade"] = maxi(22, int(family.age))
	_resident_anim = _avatar(resident, looks, 914)
	target_positions["family"] = resident.position
	indicator = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.24
	ring.outer_radius = 0.31
	ring.rings = 12
	ring.ring_segments = 8
	indicator.mesh = ring
	indicator.material_override = _material("linen")
	indicator.visible = false
	add_child(indicator)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#343a4b")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d4ddf0")
	env.environment.ambient_light_energy = 0.48
	add_child(env)
	_sun = DirectionalLight3D.new()
	_sun.light_energy = 0.68
	_sun.light_color = Color("#ffe1b1")
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 28.0
	_sun.rotation_degrees = Vector3(-43.0, -34.0, 0.0)
	add_child(_sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.9
	camera.far = 45.0
	var profile: Array = plan.get("camera", [])
	if profile.size() == 3:
		camera.size = float(profile[0])
		_camera_height = float(profile[1])
		_camera_track = float(profile[2])
	add_child(camera)
	camera.make_current()
	_update_camera(1.0)

func _person(label: String, where: Vector3, npc := false) -> CharacterBody3D:
	var char_body := CharacterBody3D.new()
	char_body.name = label
	char_body.collision_layer = 2 if npc else 4
	char_body.collision_mask = SOLID if npc else SOLID | 2
	char_body.position = where
	char_body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	char_body.safe_margin = 0.002
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.245
	capsule.height = 1.62
	collision.shape = capsule
	collision.position.y = 0.82
	char_body.add_child(collision)
	add_child(char_body)
	return char_body

func _avatar(char_body: CharacterBody3D, looks: Dictionary, seed_value: int) -> HumanAnimator:
	var instance := HumanBuilder.assemble(HumanBuilder.build(looks))
	char_body.add_child(instance)
	if char_body == player:
		_player_display = instance
	var animator := HumanAnimator.new()
	animator.setup(instance.get_node("esqueleto"), instance.get_meta("j"), seed_value)
	animator.snap_pose("parado")
	animator.update(0.01)
	return animator

func set_drive(direction: Vector2) -> void:
	_drive = direction.limit_length()

func toggle_camera() -> void:
	_high_camera = not _high_camera

func show_morning() -> void:
	_sun.light_energy = 0.88
	_sun.light_color = Color("#fff2cf")

func set_family_station(station: String) -> void:
	if station == _resident_goal or not plan.family.stations.has(station):
		return
	_resident_goal = station
	var route: Array = plan.family.route
	var final := _xz(plan.family.stations[station])
	var index := _nearest_route_index(resident.position, route)
	var goal := _nearest_route_index(final, route)
	_resident_route.clear()
	if resident.position.distance_to(_xz(route[index])) > 0.08:
		_resident_route.append(_xz(route[index]))
	if index != goal:
		var direction := 1 if goal > index else -1
		for j in range(index + direction, goal + direction, direction):
			_resident_route.append(_xz(route[j]))
	if _resident_route.is_empty() or _resident_route.back().distance_to(final) > 0.05:
		_resident_route.append(final)

func _nearest_route_index(from: Vector3, route: Array) -> int:
	var best := 0
	for j in range(1, route.size()):
		if from.distance_squared_to(_xz(route[j])) < from.distance_squared_to(_xz(route[best])):
			best = j
	return best

func nearest() -> Dictionary:
	if player == null:
		return {}
	var best := ""
	var distance := INTERACT_RADIUS + 0.0001
	for key: String in target_positions:
		var to: Vector3 = target_positions[key]
		var d := _flat(player.position - to).length()
		if d < distance and _visible_point(to):
			best = key
			distance = d
	if best.is_empty():
		return {}
	return {"id": best, "distance": distance}

func can_use(id: String) -> bool:
	if player == null or not target_positions.has(id):
		return false
	var to: Vector3 = target_positions[id]
	return _flat(player.position - to).length() <= INTERACT_RADIUS and _visible_point(to)

func _visible_point(where: Vector3) -> bool:
	if not is_inside_tree() or get_world_3d().direct_space_state == null:
		return false
	var a := player.global_position + Vector3.UP * 0.55
	var b := to_global(where) + Vector3.UP * 0.55
	if a.distance_to(b) < 0.03:
		return true
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, SOLID)).is_empty()

func cue(action: String, result_pose: String) -> void:
	_actor_pose = result_pose
	if action in ["sofa", "tv"]:
		_actor_pose = "relaxar"
		_player_anim.seat_h = 0.63
		_stage_player("sofa", -PI * 0.84)
	elif action == "sleep":
		_player_anim.lie_h = 0.54
		_stage_player("bed", 0.0)
	elif action == "eat":
		_actor_pose = "comer"
	elif action in ["family", "household"]:
		_resident_anim.play_action("responder", 1.0, 0.9)
	_actor_pose_until = 1.15

func _stage_player(fixture: String, yaw: float) -> void:
	if not _furniture_centers.has(fixture):
		return
	var spot: Vector3 = _furniture_centers[fixture]
	_player_display.position = player.to_local(to_global(spot))
	_player_display.rotation.y = yaw - player.rotation.y

func _physics_process(delta: float) -> void:
	if player == null:
		return
	var floor_motion := Vector3(_drive.x, 0.0, _drive.y) if _actor_pose_until <= 0.0 else Vector3.ZERO
	player.velocity = floor_motion * WALK
	player.move_and_slide()
	player.position.x = clampf(player.position.x, foundation.position.x + 0.36, foundation.end.x - 0.36)
	player.position.z = clampf(player.position.z, foundation.position.z + 0.36, foundation.end.z - 0.36)
	var family_motion := Vector3.ZERO
	while not _resident_route.is_empty():
		var gap := _flat(_resident_route[0] - resident.position)
		if gap.length() > 0.085:
			family_motion = gap.normalized() * minf(1.48, gap.length() / delta)
			break
		_resident_route.pop_front()
	resident.velocity = family_motion
	resident.move_and_slide()
	target_positions["family"] = resident.position
	_actor_pose_until = maxf(_actor_pose_until - delta, 0.0)
	if _actor_pose_until <= 0.0:
		_player_display.position = Vector3.ZERO
		_player_display.rotation.y = 0.0
	_animate(player, _player_anim, floor_motion, _actor_pose if _actor_pose_until > 0.0 else "parado", delta)
	_animate(resident, _resident_anim, family_motion, "parado", delta)
	var target := nearest()
	indicator.visible = not target.is_empty()
	if indicator.visible:
		indicator.position = (target_positions[target.id] as Vector3) + Vector3.UP * 0.06
	_update_camera(minf(delta * 7.0, 1.0))

func _animate(char_body: CharacterBody3D, animator: HumanAnimator, movement: Vector3, pose: String, delta: float) -> void:
	var walking := movement.length_squared() > 0.015 and char_body.get_real_velocity().length_squared() > 0.01
	if walking:
		char_body.rotation.y = lerp_angle(char_body.rotation.y, atan2(movement.x, movement.z), minf(delta * 11.0, 1.0))
	animator.speed = char_body.get_real_velocity().length() if walking else 0.0
	animator.set_pose("andar" if walking else pose)
	animator.update(delta)

func _update_camera(weight: float) -> void:
	var aim := player.position * _camera_track
	var widen := _camera_height - 10.8
	var offset := Vector3(1.4, 14.0 + widen, 7.0 + widen * .57) if _high_camera else Vector3(2.65, _camera_height, 8.25 + widen * .57)
	camera.position = camera.position.lerp(aim + offset, weight)
	camera.look_at(aim, Vector3.UP)

func _furnish(row: Array) -> void:
	var id: String = row[0]
	var at := _xz([row[1], row[2]])
	var size := Vector3(row[3], row[5], row[4])
	var material: String = row[6]
	_furniture_centers[id] = at
	if id in ["sofa", "sofa_l"]:
		size.y = 0.54
		_furniture_centers["sofa"] = at
	var any_collision := id not in ["shower"]
	if id in ["dining", "patio_table", "reading_desk"]:
		_collision(at + Vector3.UP * (0.09 + size.y * 0.5), size)
		for corner: Vector2 in [Vector2(-1,-1), Vector2(-1,1), Vector2(1,-1), Vector2(1,1)]:
			_box(at + Vector3(corner.x * (size.x * 0.5 - 0.10), size.y * 0.5, corner.y * (size.z * 0.5 - 0.11)), Vector3(0.09, size.y, 0.09), material)
	else:
		_solid_piece(at + Vector3.UP * (0.09 + size.y * 0.5), size, material, any_collision)
	match id:
		"sofa", "sofa_l":
			_box(at + Vector3(0.0, 0.34, 0.34), Vector3(size.x, 0.74, 0.19), material)
			for step in [-1.0, 1.0]:
				_box(at + Vector3(float(step) * (size.x * 0.5 - 0.13), 0.42, 0.0), Vector3(0.24, 0.4, size.z), material)
				_box(at + Vector3(float(step) * 0.39, 0.68, 0.03), Vector3(0.72, 0.11, 0.64), "linen")
			if id == "sofa_l":
				_solid_piece(at + Vector3(size.x * 0.31, 0.34, -0.54), Vector3(0.78, 0.57, 0.9), material, true)
		"dining", "patio_table", "reading_desk":
			_box(at + Vector3(0, size.y + 0.09, 0), Vector3(size.x + 0.085, 0.055, size.z + 0.085), material)
			if id == "dining":
				for x: float in [-0.33, 0.33]:
					_box(at + Vector3(x, size.y + 0.12, 0.28), Vector3(0.20, 0.06, 0.22), "ceramic")
		"island":
			_box(at + Vector3.UP * (size.y + 0.12), Vector3(size.x + 0.08, 0.09, size.z + 0.08), "tile")
			for z: float in [-0.29, 0.29]:
				_box(at + Vector3(size.x * 0.46 + 0.02, size.y - 0.08, z), Vector3(0.043, 0.037, 0.23), "metal")
		"water_basin":
			_box(at + Vector3.UP * (size.y + 0.084), Vector3(size.x - 0.16, 0.036, size.z - 0.16), "water")
			_box(at + Vector3(0.0, size.y + 0.165, -size.z * .33), Vector3(0.24, 0.14, 0.19), "metal")
		"fridge":
			_box(at + Vector3(0.17, 1.26, size.z * 0.5 + 0.02), Vector3(0.042, 0.34, 0.06), "metal")
			_box(at + Vector3(0.0, 0.88, size.z * 0.5 + 0.012), Vector3(size.x, 0.025, 0.026), "rubber")
		"media":
			_box(at + Vector3(0.0, 0.82, -0.18), Vector3(0.8, 0.43, 0.09), "screen")
			_box(at + Vector3(0.0, 0.62, -0.14), Vector3(0.43, 0.075, 0.23), "rubber")
		"bed":
			_box(at + Vector3(0.0, 0.41, 0.0), Vector3(size.x + 0.04, 0.18, size.z + 0.06), "fabric")
			_box(at + Vector3(0.0, 0.76, -0.82), Vector3(size.x + 0.08, 0.75, 0.13), "frame")
			for step in [-1.0, 1.0]:
				_box(at + Vector3(float(step) * 0.39, 0.64, -0.53), Vector3(0.55, 0.126, 0.43), "linen")
		"counter", "sink":
			_box(at + Vector3.UP * (size.y + 0.11), Vector3(size.x + 0.06, 0.065, size.z + 0.06), "ceramic")
			_box(at + Vector3(0.0, size.y + 0.14, 0.16), Vector3(0.3, 0.07, 0.32), "metal")
		"shower":
			_box(at + Vector3(0.0, 0.11, 0.0), Vector3(size.x, 0.11, size.z), "ceramic")
			_box(at + Vector3(size.x * 0.47, 1.22, 0.0), Vector3(0.045, 2.17, size.z), "metal")
		"wardrobe":
			_box(at + Vector3(0.29, 0.88, 0.09), Vector3(0.066, 0.28, 0.054), "metal")
		"planter":
			for j in range(6):
				var h := 0.12 + float(j % 3) * 0.078
				_box(at + Vector3((float(j) - 2.5) * 0.26, 0.46 + h / 2.0, 0.0), Vector3(0.21, h, 0.22), "grass")
		"mailer":
			_box(at + Vector3(0.0, 0.89, 0.16), Vector3(0.26, 0.038, 0.035), "screen")

func _wall(a: Vector3, b: Vector3) -> void:
	var span := b - a
	var center := (a + b) * 0.5
	var along_x := absf(span.x) > 0.1
	var extent := Vector3(absf(span.x) + 0.12 if along_x else 0.17, float(plan.ceiling), 0.17 if along_x else absf(span.z) + 0.12)
	_solid_piece(center + Vector3.UP * (extent.y / 2.0), extent, "wall", true)
	_box(center + Vector3.UP * 0.097, Vector3(extent.x + 0.025, 0.14, extent.z + 0.025), "trim")
	_box(center + Vector3.UP * (extent.y + 0.01), Vector3(extent.x + 0.07, 0.068, extent.z + 0.07), "frame")

func _trim(entry: Array) -> void:
	var start := float(entry[0])
	var finish := float(entry[1])
	var fixed := float(entry[2])
	var along_z: bool = entry.size() > 3 and entry[3] == "z"
	for edge: float in [start, finish]:
		var at := Vector3(fixed, 1.12, edge) if along_z else Vector3(edge, 1.12, fixed)
		var size := Vector3(0.24, 2.25, 0.092) if along_z else Vector3(0.092, 2.25, 0.24)
		_box(at, size, "frame")
	var mid := (start + finish) * 0.5
	var header := Vector3(fixed, 2.27, mid) if along_z else Vector3(mid, 2.27, fixed)
	var size := Vector3(0.24, 0.09, finish - start + 0.092) if along_z else Vector3(finish - start + 0.092, 0.09, 0.24)
	_box(header, size, "frame")

func _garden_fence(a: Vector3, b: Vector3, height: float) -> void:
	var span := b - a
	var mid := (a + b) * 0.5
	var size := Vector3(maxf(absf(span.x), 0.13), height, maxf(absf(span.z), 0.13))
	_solid_piece(mid + Vector3.UP * (height * 0.5), size, "cedar", true)
	_box(mid + Vector3.UP * (height + 0.03), Vector3(size.x + 0.045, 0.06, size.z + 0.045), "frame")

func _solid_piece(at: Vector3, size: Vector3, role: String, solid: bool) -> void:
	# Glass width is thin: never obscure the full shower volume.
	var mesh_size := Vector3(size.x, size.y, 0.035) if role == "glass" else size
	var mesh_at := at - Vector3(0, 0, size.z * 0.5) if role == "glass" else at
	_box(mesh_at, mesh_size, role)
	if solid:
		_collision(at, size)

func _collision(at: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	wall.position = at
	wall.collision_layer = SOLID
	wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	wall.add_child(shape)
	geometry.add_child(wall)

func _box(at: Vector3, size: Vector3, role: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(role)
	instance.position = at
	geometry.add_child(instance)

func _material(role: String) -> StandardMaterial3D:
	if not _materials.has(role):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(str(_colors.get(role, "#777777")))
		material.roughness = 0.87
		if role == "metal":
			material.roughness = 0.46
			material.metallic = 0.63
		elif role == "water":
			material.roughness = 0.23
			material.metallic_specular = 0.62
		elif role == "glass":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color.a = 0.27
			material.roughness = 0.22
		_materials[role] = material
	return _materials[role]

func _xz(xz: Array) -> Vector3:
	return Vector3(xz[0], 0.053, xz[1])

func _flat(value: Vector3) -> Vector3:
	value.y = 0.0
	return value
