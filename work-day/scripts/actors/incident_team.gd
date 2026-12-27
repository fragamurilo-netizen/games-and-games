extends Node3D
## A equipe vem do elevador pela mesma malha de navegação dos funcionários.
## O tempo da ocorrência controla os passos, inclusive durante a pausa.
var units: Array[Dictionary] = []
var _framed := false
var _arrived := false


func _destination(sim: OfficeSim, target: Vector3, offset: float) -> Vector3:
	var layout := sim.layout
	var toward := target.direction_to(layout.entrance)
	if toward.is_zero_approx():
		toward = Vector3.RIGHT
	for step in [0, 1, -1, 2, -2, 3, -3, 4]:
		var p := target + toward.rotated(Vector3.UP, float(step) * PI / 4 + offset) * 1.08
		var cell := layout.to_cell(p)
		if layout.nav.is_point_solid(cell) or layout.room_at(p) != layout.room_at(target):
			continue
		if p.distance_to(sim.boss.pos) < 0.64 or p.distance_to(sim.response.emergency.point) < 0.64:
			continue
		if units.any(func(u: Dictionary) -> bool: return p.distance_to(u.destination) < 0.67):
			continue
		return p
	return layout.cell_pos(layout.free_cell_near(layout.to_cell(target + toward)))


func _deploy(sim: OfficeSim, spec: Dictionary) -> void:
	var call := sim.response.emergency
	var target: Vector3 = call.point if spec.medical else sim.boss.pos
	var destination := _destination(sim, target, spec.offset)
	var route := Curve3D.new()
	route.add_point(sim.layout.entrance)
	var previous := sim.layout.entrance
	for p in sim.layout.path(previous, destination):
		if previous.distance_squared_to(p) > 0.0001:
			route.add_point(p)
			previous = p
	var unit := Node3D.new()
	unit.name = spec.role
	add_child(unit)
	var badge := Label3D.new()
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.font = preload("res://assets/fonts/Barlow-SemiBold.ttf")
	badge.font_size = 42
	badge.pixel_size = 0.0028
	badge.text = spec.label
	badge.modulate = Color(spec.color)
	badge.outline_size = 11
	badge.outline_modulate = Color("101722")
	badge.position.y = 2.03
	unit.add_child(badge)
	unit.hide()
	units.append({"node": unit, "job": HumanBuilder.start(spec.appearance), "route": route,
		"length": route.get_baked_length(), "destination": destination, "target": target, "pose": spec.pose})


func tick(sim: OfficeSim, dt: float, rig: CameraRig) -> void:
	var scene := sim.confrontation.active
	if scene.is_empty():
		_framed = false
	elif not _framed:
		var a: Vector3 = sim.boss.pos
		var b: Vector3 = scene.position
		_framed = rig.frame_group(a.lerp(b, 0.5), scene.distance * 0.52)
		if _framed:
			rig.distance = clampf(scene.distance * 1.48 + 2.5, 3.9, rig.distance)
			var side := atan2(b.x - a.x, b.z - a.z) + PI * 0.5
			rig.yaw = side if cos(side - rig.yaw) >= 0.0 else side + PI
			rig.pitch = deg_to_rad(-21)
	var call := sim.response.emergency
	if call.is_empty():
		if not units.is_empty():
			_clear()
		return
	if units.is_empty():
		for spec: Dictionary in sim.response.data.team:
			if not spec.medical or call.medical:
				_deploy(sim, spec)
	var elapsed := clampf((sim.abs_min - call.at) / maxf(call.eta - call.at, 0.01), 0, 1)
	if call.arrived and not _arrived:
		_arrived = rig.frame_group((sim.boss.pos as Vector3).lerp(call.point, 0.5), (sim.boss.pos as Vector3).distance_to(call.point) * 0.55 + 1.1)
	for item: Dictionary in units:
		var actor: Node3D = item.node
		if item.job != null:
			if not item.job.done():
				continue
			var model := HumanBuilder.assemble(item.job.take())
			item.job = null
			actor.add_child(model)
			item.anim = HumanAnimator.new()
			item.anim.setup(model.get_node("esqueleto"), model.get_meta("j"), absi(actor.name.hash()))
			actor.show()
		var path: Curve3D = item.route
		var remaining := minf(item.length, (call.eta - call.at) * 2.8) * (1.0 - elapsed)
		var pos := path.sample_baked(item.length - remaining)
		var walking := remaining > 0.045
		var look: Vector3 = path.sample_baked(item.length - remaining + 0.15) if walking else item.target
		actor.position = pos
		actor.rotation.y = atan2(look.x - pos.x, look.z - pos.z)
		var anim: HumanAnimator = item.anim
		anim.speed = 1.85 if walking else 0.0
		anim.set_pose("andar" if walking else item.pose)
		anim.update(dt)


func _clear() -> void:
	for item: Dictionary in units:
		if item.job != null:
			item.job.drop()
		item.node.queue_free()
	units.clear()
	_arrived = false


func _exit_tree() -> void:
	_clear()
