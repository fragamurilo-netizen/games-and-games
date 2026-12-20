class_name OfficeObjects
extends RefCounted
## Um alvo por instância, nas coordenadas do próprio móvel. As vagas são as
## mesmas que a equipe usa. Só as peças móveis saem do lote estático da sala.

var targets: Array[Dictionary] = []
var passages: Array[Dictionary] = []
var parts: Array[Dictionary] = []
var air_units: Array[Dictionary] = []
var _slots := {}
var _switches := {}
var _last := -1
var _age := {}
var _handles := {}
var _overhead := false


func setup(layout: OfficeLayout) -> void:
	for slot: Dictionary in layout.slots:
		if not _slots.has(slot.furn):
			_slots[slot.furn] = []
		_slots[slot.furn].append(slot)
	for i in layout.furniture.size():
		var f: Dictionary = layout.furniture[i]
		var spec: Dictionary = DB.objects.get(f.recipe, {"acao": "Examinar", "pose": "inspect", "caixa": [0.8, 0.8, 0.8]})
		var dims: Array = spec.caixa
		var extent := Vector3(dims[0], dims[1], dims[2])
		if f.recipe == "tapete" and f.tam.size() >= 2:
			extent = Vector3(f.tam[0], 0.02, f.tam[1])
		var center := Vector3(0, spec.get("altura", extent.y * 0.5), 0)
		if f.recipe == "luminaria_pendente":
			center.y = layout.height - 0.75
		var xf: Transform3D = f.xf
		targets.append({"spec": spec, "recipe": f.recipe, "desk": f.id, "xf": xf,
			"inv": xf.affine_inverse(), "box": AABB(center - extent * 0.5, extent), "index": i})


## As evaporadoras ficam nas paredes livres e são montadas depois dos
## móveis. Assim os índices de vagas e estações continuam estáveis.
func register_ac(xf: Transform3D, room: String, flap: MeshInstance3D, lamp: MeshInstance3D) -> void:
	var item := {"spec":{"acao":"Desligar o ar", "pose":"remote"}, "recipe":"air_conditioner",
		"index":targets.size(), "xf":xf, "inv":xf.affine_inverse(), "room":room, "desk":"",
		"box":AABB(Vector3(-0.48, -0.16, -0.11), Vector3(0.96, 0.32, 0.23)),
		"lamp":lamp, "flap":flap, "rest":flap.transform, "amount":1.0}
	targets.append(item)
	air_units.append(item)
	flap.transform = flap.transform.rotated_local(Vector3.RIGHT, 1.65)


func _update_ac(sim: OfficeSim, dt: float) -> void:
	for unit in air_units:
		var on := sim.climate.is_on(unit.room)
		var amount := move_toward(unit.amount, 1.0 if on else 0.0, dt * 1.4)
		if amount == unit.amount:
			continue
		unit.amount = amount
		unit.lamp.visible = on
		unit.spec.acao = sim.climate.data.off if on else sim.climate.data.on
		unit.flap.transform = unit.rest.rotated_local(Vector3.RIGHT, smoothstep(0, 1, amount) * 1.65)


func set_overhead(value: bool) -> void:
	_overhead = value
	for obj in parts:
		if obj.motion == "lamp":
			obj.node.layers = 0 if value else 1


func pick(rig: CameraRig, point: Vector2) -> int:
	var origin := rig.cam.project_ray_origin(point)
	var ray := rig.cam.project_ray_normal(point)
	var best := -1
	var distance := INF
	for item in targets:
		if _overhead and item.recipe == "luminaria_pendente":
			continue
		var inv: Transform3D = item.inv
		var hit: Variant = (item.box as AABB).intersects_ray(inv * origin, inv.basis * ray)
		if hit == null:
			continue
		var world: Vector3 = item.xf * (hit as Vector3)
		var d := origin.distance_squared_to(world)
		if d < distance and rig.interaction_visible(world):
			best = item.index
			distance = d
	return best


func action(i: int, rig: CameraRig = null, point := Vector2.INF) -> Dictionary:
	var item := targets[i]
	var spec: Dictionary = item.spec
	if not spec.has("zonas") or rig == null or not point.is_finite():
		return spec
	var inv: Transform3D = item.inv
	var origin := inv * rig.cam.project_ray_origin(point)
	var ray := inv.basis * rig.cam.project_ray_normal(point)
	var hit: Variant = (item.box as AABB).intersects_ray(origin, ray)
	if hit != null:
		for zone: Dictionary in spec.zonas:
			if hit.x >= zone.min and hit.x < zone.max:
				return zone
	return spec


func nearby(pos: Vector3) -> int:
	var best := -1
	var distance := 1.05
	for item in targets:
		if _overhead and item.recipe == "luminaria_pendente":
			continue
		var local: Vector3 = item.inv * pos
		var box: AABB = item.box
		var gap := local - local.clamp(box.position, box.end)
		var d := Vector2(gap.x, gap.z).length()
		if d < distance and item.recipe != "tapete":
			best = item.index
			distance = d
	return best


func _approach(layout: OfficeLayout, item: Dictionary) -> Dictionary:
	var xf: Transform3D = item.xf
	var box: AABB = item.box
	var front := clampf(box.end.z + 0.40, 0.48, 1.1)
	var expected := xf * Vector3(0, 0, front)
	expected.y = 0.0
	var preferred_room: String = item.get("room", layout.room_at(xf * Vector3(0, 0, minf(front, 0.32))))
	var best := Vector3.INF
	var best_distance := INF
	var center := layout.to_cell(expected)
	for dx in range(-5, 6):
		for dz in range(-5, 6):
			var cell := center + Vector2i(dx, dz)
			if not layout.nav.is_in_boundsv(cell) or layout.nav.is_point_solid(cell):
				continue
			var p := layout.cell_pos(cell)
			if layout.room_at(p) != preferred_room:
				continue
			var d := p.distance_squared_to(expected)
			if d < best_distance:
				best_distance = d
				best = p
	if not best.is_finite():
		return {}
	var dir := xf.origin - best
	return {"i": -1 - int(item.index), "furn": item.index, "tag": item.recipe, "room": preferred_room,
		"pos": best, "approach": best, "yaw": atan2(dir.x, dir.z), "seat": 0.46}


func use(sim: OfficeSim, i: int, spec := {}) -> String:
	var item := targets[i]
	if spec.is_empty():
		spec = item.spec
	if sim.day_over or not sim.pending_event.is_empty() or sim.boss.get("offsite", false):
		return "O escritório está indisponível agora."
	var task: Dictionary = sim.boss.task
	if not task.is_empty() and not task.has("object_index"):
		return "Conclua a ação atual primeiro."
	var slot := {}
	var dist := INF
	var pos: Vector3 = sim.boss.pos
	var spots: Array = _slots.get(i, [])
	if spots.is_empty():
		slot = _approach(sim.layout, item)
	else:
		for candidate: Dictionary in spots:
			if spec.has("tag") and spec.tag != candidate.tag:
				continue
			if sim.reserved.has(candidate.i) and candidate.i != task.get("slot", {}).get("i", -9999):
				continue
			var d := pos.distance_squared_to(candidate.approach)
			if d < dist and sim._service_reachable(pos, candidate.approach):
				slot = candidate.duplicate()
				dist = d
	if slot.is_empty() or not sim._service_reachable(pos, slot.approach):
		return "O local está ocupado ou sem acesso."
	sim._boss_release_service()
	if spec.get("tipo") == "fixture":
		return sim.boss_go_service(slot.room, slot.tag, slot.i)
	slot.pose = spec.get("pose", slot.get("pose", "em_pe_usando"))
	sim.reserved[slot.i] = "_chefe_servico"
	sim.boss.task = {"service": slot.room, "slot": slot, "service_stage": "entering", "manual": false,
		"object_index": i, "label": spec.acao}
	sim._boss_route(slot.approach)
	if slot.approach != slot.pos:
		var route: PackedVector3Array = sim.boss.path
		route.append(slot.pos)
		sim.boss.path = route
	sim._feed(spec.acao + " · " + sim.layout.room_name(slot.room))
	return ""


## Cada peça tem um pivô real no espaço do móvel. O corpo do móvel continua no MeshBatch.
func part(c: Dictionary, motion: String, pivot: Vector3, travel: Vector3, angle := 0.0) -> Dictionary:
	var local := c.duplicate()
	local.mb = MeshBatch.new()
	local.xf = Transform3D(Basis.IDENTITY, -pivot)
	var rest := (c.xf as Transform3D).translated_local(pivot)
	var slot_id := -1
	if motion in ["chair", "tap"]:
		var best := INF
		for slot: Dictionary in _slots.get(c.ctx.furniture_index, []):
			var d := rest.origin.distance_squared_to(slot.pos)
			if d < best:
				best = d
				slot_id = slot.i
	parts.append({"mesh": local.mb, "rest": rest, "index": c.ctx.furniture_index,
		"motion": motion, "slot": slot_id, "travel": travel, "angle": angle, "amount": 0.0})
	local.part_data = parts.back()
	return local


func register_handle(local: Dictionary, at: Vector3, side: int) -> void:
	var part_data: Dictionary = local.part_data
	var i: int = part_data.index
	if not _handles.has(i):
		_handles[i] = []
	_handles[i].append({"part": part_data, "point": local.xf * at, "side": side})


func hand_targets(i: int, actor: Node3D) -> Dictionary:
	var contacts := {}
	for h: Dictionary in _handles.get(i, []):
		var node: MeshInstance3D = h.part.node
		contacts[h.side] = actor.to_local(node.to_global(h.point))
	return contacts


func attach(parent: Node3D, building_id := 0.0, floor_y := 0.0) -> void:
	for part_data in parts:
		var node := MeshInstance3D.new()
		node.mesh = part_data.mesh.commit()
		part_data.erase("mesh")
		node.name = "%s_%d" % [part_data.motion, part_data.index]
		node.transform = part_data.rest
		parent.add_child(node)
		part_data.node = node
		if targets[part_data.index].recipe in Furniture.WALL_FORMS:
			node.set_instance_shader_parameter("building_id", building_id)
			node.set_instance_shader_parameter("base_y", floor_y)
		if part_data.motion in ["screen", "ink", "water", "tap", "coffee"]:
			node.hide()
		if part_data.motion == "chair":
			node.transform = node.transform.translated_local(part_data.travel).rotated_local(Vector3.UP, part_data.angle)
		if part_data.motion == "lamp":
			var light := OmniLight3D.new()
			light.position.y = -0.18
			light.light_color = Color(1.0, 0.89, 0.76)
			light.light_energy = 0.55
			light.omni_range = 2.8
			node.add_child(light)


func passage(node: MeshInstance3D, origin: Vector3, center: Vector3, width: float, offset: Vector3, angle: float) -> void:
	node.position = origin
	node.layers = 1
	passages.append({"node": node, "origin": origin, "center": center, "offset": offset,
		"angle": angle, "radius": maxf(1.45, width * 0.65 + 0.5), "hold": 0.0, "phase": 0.0})


func _open_passages(sim: OfficeSim, dt: float) -> void:
	var people := PackedVector3Array()
	if not sim.boss.get("offsite", false):
		people.append(sim.boss.pos)
	for e: Employee in sim.staff:
		if e.present() or e.status == "saindo":
			people.append(e.pos)
	for door in passages:
		var center: Vector3 = door.center
		door.hold = maxf(0.0, door.hold - dt)
		for p in people:
			if p.distance_squared_to(center) < door.radius * door.radius:
				door.hold = 0.55
				break
		var opening: bool = door.hold > 0
		var phase := move_toward(door.phase, float(opening), dt / (0.4 if opening else 0.65))
		if phase == door.phase:
			continue
		door.phase = phase
		var amount := smoothstep(0, 1, phase)
		door.node.position = door.origin + door.offset * amount
		door.node.rotation.y = door.angle * amount


func advance(sim: OfficeSim, dt: float) -> void:
	if dt <= 0.0:
		return
	_update_ac(sim, dt)
	_open_passages(sim, dt)
	var active := {}
	var seats := {}
	var kitchen := {}
	var task: Dictionary = sim.boss.task
	var index := -1
	if task.get("service_stage") == "using":
		index = task.slot.furn
		active[index] = task.slot
		seats[task.slot.i] = true
		if task.slot.tag in ["cafe", "microondas"]:
			kitchen[task.slot.tag + str(index)] = true
		if _last != index:
			_switches[index] = not _switches.get(index, false)
	elif sim.boss.sentado:
		var chair := sim.layout.slot_of_owner("mesa_chefe", "chefe")
		if not chair.is_empty():
			seats[chair.i] = true
	_last = index
	for e: Employee in sim.staff:
		if e.present() and e.slot.has("furn") and not e.moving:
			seats[e.slot.i] = true
			if e.phase == "fazendo":
				active[e.slot.furn] = e.slot
				if e.slot.tag in ["cafe", "microondas"]:
					kitchen[e.slot.tag + str(e.slot.furn)] = true
	for i: int in _age.keys():
		if not active.has(i):
			_age.erase(i)
	for i: int in active:
		_age[i] = float(_age.get(i, 0.0)) + dt
	for obj in parts:
		var node: MeshInstance3D = obj.node
		var on := active.has(obj.index)
		var mode: String = obj.motion
		var age := float(_age.get(obj.index, 0.0))
		var duration := 0.72
		match mode:
			"screen", "ink", "lamp":
				on = _switches.get(obj.index, false)
				if mode == "screen":
					on = sim.lounge.screens.get(obj.index, on)
				duration = 2.4 if mode == "ink" else 0.32
			"chair", "tap":
				on = seats.has(obj.slot)
				duration = 0.52 if mode == "chair" else 0.15
			"ball":
				on = age > 0.85
				duration = 0.65
			"paper":
				duration = 1.1
			"hatch":
				on = kitchen.has("microondas" + str(obj.index)) and age > 0.34
			"mug":
				on = kitchen.has("cafe" + str(obj.index)) and age > 1.8
				duration = 0.08
			"water", "coffee":
				on = age > 0.24 and age < 1.8 and (mode == "water" or kitchen.has("cafe" + str(obj.index)))
				duration = 0.14
			"door", "drawer":
				on = age > 0.34
		var amount := move_toward(obj.amount, 1.0 if on else 0.0, dt / duration)
		if amount == obj.amount:
			continue
		obj.amount = amount
		var weight := smoothstep(0, 1, amount)
		if mode == "chair":
			weight = 1.0 - weight
		var rest: Transform3D = obj.rest
		var travel: Vector3 = obj.travel
		if mode == "ball" and on:
			var slot: Dictionary = active[obj.index]
			var local: Vector3 = targets[obj.index].inv * slot.pos
			if local.x > 0:
				travel.x = -0.45
			obj.stroke = travel
		if mode == "ball":
			travel = obj.get("stroke", travel)
		node.transform = rest.translated_local(travel * weight).rotated_local(Vector3.UP, obj.angle * weight)
		if mode == "mug":
			node.visible = weight < 0.5
		if mode in ["water", "screen", "ink", "lamp", "tap", "coffee"]:
			node.visible = weight > 0.01 if mode != "lamp" else weight < 0.5
			if mode == "ink":
				node.scale.x = maxf(weight, 0.001)
			if mode in ["tap", "coffee"]:
				node.scale.y = maxf(weight, 0.001)
