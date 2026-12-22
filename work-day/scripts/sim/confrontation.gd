extends RefCounted
## A aproximação usa a mesma grade da chefia. Só a cena já ao alcance
## reserva a vítima. O ocorrido é registrado uma única vez, no impacto.
var data: Dictionary = DB._read("confrontation.json", {})
var actions: Array[Dictionary] = []
var active: Dictionary = {}
var last: Dictionary = {}
var _index := {}
var _rng := RandomNumberGenerator.new()
var _office: WeakRef
var sim: OfficeSim:
	get:
		return _office.get_ref()


func setup(s: OfficeSim) -> void:
	_office = weakref(s)
	_rng.seed = hash("confrontation|" + str(s.rng.seed) + "|" + str(s.company.id))
	actions.assign(data.actions)
	for action: Dictionary in actions:
		_index[action.id] = action


func new_day() -> void:
	_finish()
	last = {}
	sim.boss.erase("wound_until")


func _available(e: Employee) -> bool:
	if e == null or e.idade < 22 or e.status != "presente" or e.sai_cedo or e.mente.has("casualty"):
		return false
	if e.ocupado_chefe or e.talking or e.partner != null or e.mente.has("waiting_for") or e.mente.has("listener") or e.mente.has("abordagem"):
		return false
	if e.doing("banheiro") or e.doing("visitar_rh") or e.act.get("onde") == "fora":
		return false
	var room := sim.layout.room_at(e.pos)
	return room != "" and not OfficePerception._private_room(sim.layout, room)


func targets() -> Array[Employee]:
	var out: Array[Employee] = []
	for e: Employee in sim.staff:
		if _available(e):
			out.append(e)
	return out


func _reason(action: Dictionary, arriving: bool) -> String:
	var reasons: Dictionary = data.reasons
	if action.is_empty():
		return reasons.unknown
	if sim.day_over or sim.boss.get("offsite", false) or not sim.pending_event.is_empty() or sim.improv.released:
		return reasons.closed
	if sim.response.blocked():
		return reasons.police
	if sim.response.suspended_until >= sim.day:
		return reasons.suspended
	if sim.hour + float(action.duration) / 60.0 >= float(sim._cfg_t.get("fecha", 20.0)):
		return reasons.late
	if sim._coffee_active():
		return reasons.coffee
	if not active.is_empty() or (not arriving and (not sim.boss.task.is_empty() or sim.boss.talking or sim.boss.moving)):
		return reasons.busy
	return ""


func _witnesses(senses: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for id: String in senses:
		var e: Employee = sim.by_id[id]
		if senses[id] == "seen" and not e.mente.has("casualty"):
			ids.append(id)
	return ids


static func _seated(e: Employee) -> bool:
	# A atividade pode mudar só os braços (celular), preservando a cadeira.
	if e.moving:
		return false
	var pose := str(e.slot.get("pose", e.pose))
	return pose in ["sentado", "sentado_mesa", "sentado_alto", "sentado_reuniao", "comer", "relaxar"]


func _in_range(action: Dictionary, point: Vector3, e: Employee) -> bool:
	var distance := point.distance_to(e.pos)
	if distance < float(action.min_range) or distance > float(action.reach):
		return false
	var layout := sim.layout
	if layout.room_at(point) != layout.room_at(e.pos) or layout.nav.is_point_solid(layout.to_cell(point)):
		return false
	# Uma cadeira pode ocupar a célula da pessoa. Mesas, paredes e
	# divisórias de vidro entre os dois continuam bloqueando a ação.
	if not layout._clear(point, e.pos.move_toward(point, 0.24)) or OfficePerception._barriers(layout, point, e.pos) != Vector2i.ZERO:
		return false
	for other: Employee in sim.staff:
		if e == other or not other.present():
			continue
		if other.pos.distance_squared_to(point) < 0.25:
			return false
		var nearest := Geometry3D.get_closest_point_to_segment(other.pos, point, e.pos)
		if other.pos.distance_squared_to(nearest) < 0.075:
			return false
	return true


func _spot(action: Dictionary, e: Employee) -> Vector3:
	var origin: Vector3 = sim.boss.pos
	if not sim.boss.sentado and _in_range(action, origin, e):
		return origin
	var direction := e.pos.direction_to(origin)
	if _seated(e) and action.id != "shoot":
		# O encosto da cadeira não é um bom ponto de aproximação. Procura
		# primeiro o lado mais próximo e só então as demais áreas livres.
		var lateral := Vector3(cos(e.yaw), 0, -sin(e.yaw))
		direction = lateral if direction.dot(lateral) >= 0 else -lateral
	if direction.is_zero_approx():
		direction = Vector3.BACK
	for distance: float in action.distances:
		for step: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]:
			var point := e.pos + direction.rotated(Vector3.UP, step * PI / 8.0) * distance
			if _in_range(action, point, e) and sim._service_reachable(origin, point):
				return point
	return Vector3.INF


func preview(id: String, target := "") -> Dictionary:
	var act: Dictionary = _index.get(id, {})
	var plan := {"id": id, "name": act.get("name", ""), "target": target, "duration": act.get("duration", 0.0),
		"risk": act.get("risk", ""), "reason": _reason(act, false), "position": Vector3.INF, "witnesses": []}
	if plan.reason != "":
		return plan
	var e: Employee = sim.by_id.get(target)
	if not _available(e):
		plan.reason = data.reasons.target
		return plan
	plan.position = _spot(act, e)
	if not plan.position.is_finite():
		plan.reason = data.reasons.route
	else:
		plan.witnesses = _witnesses(sim.perception.gather(sim.layout, sim.staff, e.pos, e.id))
	return plan


func start(id: String, target := "") -> String:
	var plan := preview(id, target)
	if plan.reason != "":
		return plan.reason
	var e: Employee = sim.by_id[target]
	sim.boss.task = {"acao": "confrontation", "id": id, "target": target, "limit": sim.abs_min + data.travel_limit,
		"focus": e.pos, "retry": sim.abs_min + data.retry_after}
	if plan.position == sim.boss.pos:
		begin(sim.boss.task)
	else:
		sim._boss_route(plan.position)
	return ""


func _abort(why: String) -> void:
	_finish()
	sim._feed(why)


## Retorna true se não é mais preciso consumir os pontos da caminhada.
func approach(task: Dictionary) -> bool:
	var e: Employee = sim.by_id.get(task.target)
	var action: Dictionary = _index[task.id]
	var why := _reason(action, true)
	if why != "" or not _available(e):
		_abort(why if why != "" else data.reasons.moved)
		return true
	if sim.abs_min > task.limit:
		_abort(data.reasons.timeout)
		return true
	if _in_range(action, sim.boss.pos, e):
		begin(task)
		return true
	if sim.abs_min >= task.retry and e.pos.distance_squared_to(task.focus) > 0.5:
		_reroute(task, e)
		return sim.boss.task.is_empty()
	return false


func _reroute(task: Dictionary, e: Employee) -> void:
	var destination := _spot(_index[task.id], e)
	if not destination.is_finite():
		_abort(data.reasons.route)
		return
	task.focus = e.pos
	task.retry = sim.abs_min + data.retry_after
	sim._boss_route(destination)


func _resolve(action: Dictionary, e: Employee, seated: bool) -> Dictionary:
	var inputs := {"energy": e.v("energia"), "fear": e.v("medo"), "moving": float(e.moving), "seated": float(seated),
		"repeat": float(e.ultima("confrontation") >= 0.0), "temper": e.t("temperamento"), "pride": e.t("orgulho"),
		"distance": e.pos.distance_to(sim.boss.pos)}
	inputs.dodge = clampf(sim.formula(data.formulas.dodge, inputs), 0.0, 1.0)
	var outcome := "miss"
	if _rng.randf() >= sim.formula(action.miss, inputs):
		if action.id == "prank":
			outcome = "humiliated"
		else:
			var roll := _rng.randf()
			outcome = "fatal" if roll < action.fatal else ("critical" if roll < action.fatal + action.critical else "hurt")
	var counter: bool = action.id == "punch" and outcome in ["miss", "hurt"] and _rng.randf() < sim.formula(data.formulas.counter, inputs)
	inputs.hurt = float(outcome == "hurt")
	var wound := counter and _rng.randf() < sim.formula(data.formulas.wound, inputs)
	var reaction: String = {"miss": "dodge", "hurt": "recoil", "humiliated": "protest"}.get(outcome, "fall")
	return {"outcome": outcome, "reaction": reaction, "counter": counter, "wound": wound,
		"counter_at": action.get("counter_at", 0.0), "distance": inputs.distance,
		"duration": action.counter_end if counter else action.duration}


func begin(task: Dictionary) -> void:
	var e: Employee = sim.by_id.get(task.target)
	var action: Dictionary = _index[task.id]
	if not _available(e):
		_abort(data.reasons.moved)
		return
	if not _in_range(action, sim.boss.pos, e):
		_reroute(task, e)
		return
	var seated := _seated(e)
	active = _resolve(action, e, seated)
	active.merge({"id": task.id, "target": e.id, "name": action.name, "position": e.pos, "seated": seated,
		"target_height": float(e.aparencia.get("altura", 1.72)), "boss_height": float(sim.boss.aparencia.get("altura", 1.72)),
		"started": sim.abs_min, "end": sim.abs_min + active.duration, "impact": action.impact, "hit": false,
		"countered": false, "witnesses": [], "moving": e.moving, "pose": e.pose, "yaw": e.yaw})
	var direction: Vector3 = e.pos - sim.boss.pos
	sim.boss.moving = false
	sim.boss.pose = "em_pe"
	sim.boss.yaw = atan2(direction.x, direction.z)
	e.ocupado_chefe = true
	e.moving = false
	if not seated:
		e.yaw = atan2(-direction.x, -direction.z)
		e.pose = "em_pe"


func visual(id: String) -> Dictionary:
	if active.is_empty():
		return {}
	var chief := id in ["boss", "chefe"]
	var target: bool = id == active.target
	if not chief and not target and not id in active.witnesses:
		return {}
	return {"kind": active.id, "role": "boss" if chief else ("target" if target else "audience"),
		"elapsed": sim.abs_min - active.started, "duration": active.duration, "impact": active.impact,
		"position": sim.boss.pos if target else active.position, "distance": active.distance, "seated": active.seated,
		"target_height": active.target_height, "boss_height": active.boss_height,
		"outcome": active.outcome, "hit": active.hit, "counter": active.counter, "counter_at": active.counter_at,
		"wound": active.wound, "reaction": active.reaction if target else ("panic" if active.id == "shoot" else "cover")}


func _reply(e: Employee, key: String) -> void:
	var lines: Array = data.replies.get(key, [])
	if not lines.is_empty():
		sim._say(e, lines[_rng.randi_range(0, lines.size() - 1)])


func _impact(e: Employee) -> void:
	var senses := sim.perception.gather(sim.layout, sim.staff, e.pos, e.id)
	active.hit = true
	active.witnesses = _witnesses(senses)
	e.registrar("confrontation", sim.abs_min)
	sim.perception.record(senses, e.pos, sim.abs_min, true)
	sim.ai.world.notice("incident", e, {"kind": active.id, "outcome": active.outcome, "people": active.witnesses})
	_reply(e, active.reaction)
	sim.rumors.after_confrontation(active.id, e)
	sim.response.report(active.id, e, active.outcome, active.witnesses, active.position)


func tick() -> void:
	if active.is_empty():
		return
	var e: Employee = sim.by_id.get(active.target)
	var elapsed: float = sim.abs_min - active.started
	if not active.hit:
		if e == null or e.status != "presente" or e.idade < 22 or sim.boss.get("offsite", false) or e.mente.has("casualty"):
			_abort(data.reasons.moved)
			return
		if elapsed >= active.impact:
			if not _in_range(_index[active.id], sim.boss.pos, e):
				_abort(data.reasons.moved)
				return
			_impact(e)
	if active.counter and not active.countered and elapsed >= active.counter_at and e != null and e.status == "presente":
		active.countered = true
		_reply(e, "counter")
		var message: String = data.counter_miss
		if active.wound:
			sim.boss.wound_until = sim.abs_min + data.wound_minutes
			message = data.counter_wound
		sim._feed(message.format({"nome": e.apelido, "minutes": int(data.wound_minutes)}), "ruim", e.id)
	if sim.abs_min >= active.end:
		_finish()


func cancel() -> bool:
	if sim.boss.task.get("acao") != "confrontation" or active.get("hit", false):
		return false
	_finish()
	return true


func _finish() -> void:
	if not active.is_empty():
		var e: Employee = sim.by_id.get(active.target)
		if e != null and not e.mente.has("casualty") and not (active.hit and active.outcome in ["critical", "fatal"]):
			e.ocupado_chefe = false
			if e.status == "presente" and active.hit and e.sai_cedo:
				# O atendimento autorizou a saída. Não volte a trabalhar nem
				# substitua a fala do incidente por uma despedida de rotina.
				var reply := e.fala
				var until := e.fala_ate
				sim._go_home(e)
				e.fala = reply
				e.fala_ate = until
			elif e.status == "presente":
				e.moving = active.moving
				e.pose = active.pose
				e.yaw = active.yaw
		if active.hit:
			last = active
		active = {}
	if sim.boss.task.get("acao") == "confrontation":
		sim.boss.task = {}
		sim.boss.moving = false
		sim.boss.pose = "em_pe"
		sim.boss.path = PackedVector3Array()
		sim.boss.path_i = 0
