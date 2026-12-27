extends OfficeLiftFloor
## Térreo visitável. A grade e a posição externa pertencem à viagem, mas o
## expediente, o caixa e as necessidades continuam sendo os da mesma partida.

var camera_blocks: Array[AABB] = []
var overview := Vector3(21, 1.3, 13.6)
var points: Array[Dictionary] = []
var visits := {}
var _office: OfficeSim
var _data: Dictionary
var _scene: Node3D
var _info := ""
var _ttl := 0.0
var _busy := 0.0
var _destination := ""
var _framing: CameraRig
var _route_view := {}
var _sitting := false
var _last_day := -1


func setup(office: OfficeSim) -> void:
	_office = office
	_data = DB._read("bairro.json", {})
	name = "PracaDasOficinas"
	var rows := []
	for i in 33:
		rows.append("S".repeat(42))
	layout = OfficeLayout.new()
	layout.build({"planta": rows, "salas": {"S": {"nome": _data.nome}}, "pe_direito": 15.0})
	gate = Vector3(21.0, 0, 5.52)
	facing = Vector3.BACK
	var theme: Dictionary = _data.empresas[office.company.id]
	_scene = load("res://scripts/world/street_scene.gd").new()
	add_child(_scene)
	_scene.build(self, _data, theme, str(office.company.nome))
	_last_day = office.day


func block(rect: Rect2, height: float, camera := true) -> void:
	layout._block_rect(Transform3D.IDENTITY, rect)
	if camera:
		camera_blocks.append(AABB(Vector3(rect.position.x, 0, rect.position.y), Vector3(rect.size.x, height, rect.size.y)))


func point(id: String, center: Vector3, size: Vector3, spot: Vector3, yaw := PI) -> void:
	var entry: Dictionary = _data.lojas.get(id, _data.praca.get(id, {}))
	points.append({"id": id, "data": entry, "box": AABB(center - size * 0.5, size), "spot": spot, "yaw": yaw})


func _closest(view: OfficeSim) -> Dictionary:
	var best := {}
	var dist := 1.22
	var p: Vector3 = view.boss.pos
	for entry in points:
		var gap := p.distance_to(entry.spot)
		if gap < dist:
			dist = gap
			best = entry
	return best


func click(pixel: Vector2, rig: CameraRig, view: OfficeSim) -> bool:
	var eye := rig.cam.project_ray_origin(pixel)
	var ray := rig.cam.project_ray_normal(pixel)
	var best := {}
	var nearest := INF
	for entry in points:
		var hit: Variant = (entry.box as AABB).intersects_ray(eye, ray)
		if hit == null:
			continue
		var range_ := eye.distance_squared_to(hit)
		if range_ < nearest and rig.interaction_visible(entry.spot + Vector3.UP * 0.8):
			nearest = range_
			best = entry
	if best.is_empty():
		return false
	if (view.boss.pos as Vector3).distance_to(best.spot) < 0.36:
		if rig.is_management() and rig.distance > 10.0:
			_frame_interaction(rig,best)
		if best.data.get("preco", 0) > 0:
			_notify(_prompt(best), false)
		else:
			use_nearby(view)
		return true
	_busy = 0
	_ttl = 0
	_sitting = false
	_destination = best.id
	view.boss_walk_to(best.spot)
	_framing = null
	if rig.is_management():
		rig.follow = null
		var route_length := (view.boss.pos as Vector3).distance_to(best.spot)
		var mid: Vector3 = (view.boss.pos as Vector3).lerp(best.spot,0.6)
		rig.look_at_point(mid,clampf(maxf(rig.distance,route_length*0.96),9.0,30.0))
		_framing = rig
		_route_view = {"point":mid,"distance":rig.distance,"yaw":rig.yaw,"pitch":rig.pitch}
	return true


func _frame_interaction(rig: CameraRig, entry: Dictionary) -> void:
	var spot: Vector3 = entry.spot
	rig.follow = null
	rig.yaw = deg_to_rad(-12)
	rig.pitch = deg_to_rad(-24)
	match entry.id:
		"coffee","tailor","music","station":
			# Vê o balcão de lado, sem a copa das árvores entre a lente e o rosto.
			rig.yaw = deg_to_rad(36 if (spot.x > 8 and spot.x < 16) or spot.x > 34 else -36)
			rig.pitch = deg_to_rad(-14)
			rig.look_at_point(spot+Vector3(0,1.25,-0.52),5.0 if entry.id in ["coffee","tailor"] else 7.2)
		"fountain":
			rig.yaw = deg_to_rad(8)
			rig.look_at_point(Vector3(21,1.18,26.8),12.2)
		"fruit":
			rig.pitch = deg_to_rad(-14)
			rig.look_at_point(spot+Vector3(0,1.22,-1.25),6.8)
		"bus":
			rig.look_at_point(spot+Vector3(0,1.64,-0.6),8.1)
		_:
			rig.look_at_point(spot+Vector3.UP*0.91,6.4)


func _follow_route(view: OfficeSim) -> void:
	if not is_instance_valid(_framing):
		return
	var rig := _framing
	if not rig.is_management() or rig.follow or not rig.target.is_equal_approx(_route_view.point) or not is_equal_approx(rig.yaw,_route_view.yaw) or not is_equal_approx(rig.pitch,_route_view.pitch) or not is_equal_approx(rig.distance,_route_view.distance):
		_framing = null
	elif not view.boss.moving:
		_framing = null
		var entry := _closest(view)
		if entry.get("id","") == _destination and _destination != "":
			_frame_interaction(rig,entry)


func _prompt(entry: Dictionary) -> String:
	if visits.get(entry.id) == _office.day and not entry.data.get("repetir",false):
		return "%s   ·   Volte amanhã" % entry.data.nome
	var price := int(entry.data.get("preco", 0))
	var cost := "   ·   R$ %d do caixa" % price if price else ""
	return "E    %s%s" % [entry.data.acao, cost]


func hint(view: OfficeSim, near_gate: bool) -> String:
	if _ttl > 0:
		return _info
	var nearby := _closest(view)
	if not nearby.is_empty():
		return _prompt(nearby)
	if _destination != "" and view.boss.moving:
		var d: Dictionary = _data.lojas.get(_destination, _data.praca.get(_destination, {}))
		return "A caminho de %s   ·   E ao chegar" % d.nome
	return _data.elevador if near_gate else _data.dica


func _notify(text: String, log_it := true) -> void:
	_info = text
	_ttl = 4.0
	if log_it:
		_office._feed(text)


func use_nearby(view: OfficeSim) -> bool:
	if _busy > 0.0 or _office.day_over or not _office.pending_event.is_empty():
		return false
	var entry := _closest(view)
	if entry.is_empty():
		_notify(_data.dica, false)
		return true
	var id: String = entry.id
	if id == "bench" and (view.boss.pos as Vector3).distance_to(entry.spot) > 0.09:
		_sitting = true
		_destination = id
		view.boss_walk_to(entry.spot)
		return true
	var spec: Dictionary = entry.data
	if visits.get(id) == _office.day:
		if spec.get("repetir",false):
			_scene.react(id)
			_busy = 2.4
			_notify(spec.reprise,false)
		else:
			_notify(_prompt(entry), false)
		return true
	var price := int(spec.get("preco", 0))
	if price > 0:
		if _office.money < price:
			_notify("O caixa não cobre a cesta de R$ %d." % price, false)
			return true
		if not _office.staff.any(func(e: Employee) -> bool: return e.present()):
			_notify("Ainda não há ninguém no escritório para receber a cesta.", false)
			return true
		_office.money -= price
	view.boss.moving = false
	view.boss.yaw = entry.yaw
	view.boss.pose = spec.pose
	view.boss.sentado = spec.pose == "sentado"
	_busy = 2.4
	_destination = ""
	_office.set_meta("street_visit_" + id, _office.day)
	if id == "bus":
		_scene.react(id)
		_notify(_data.obra, false)
		return true
	visits[id] = _office.day
	if spec.has("efeitos"):
		Campanha.apply_effects(spec.efeitos)
	if spec.has("equipe"):
		for employee: Employee in _office.staff:
			if employee.present():
				for key: String in spec.equipe:
					employee.add(key, float(spec.equipe[key]))
	_scene.react(id)
	_notify(spec.resultado + ("   ·   −R$ %d" % price if price else ""))
	return true


func cancel_route() -> void:
	_framing = null
	_sitting = false
	_destination = ""
	_ttl = 0


func advance(dt: float, view: OfficeSim) -> void:
	if dt <= 0:
		return
	if _last_day != _office.day:
		_last_day = _office.day
		visits.clear()
	_follow_route(view)
	_ttl = maxf(0.0, _ttl - dt)
	if _busy > 0.0:
		_busy = 0.0 if view.boss.moving else maxf(0.0, _busy - dt)
		if _busy == 0.0 and not view.boss.moving:
			view.boss.pose = "em_pe"
			view.boss.sentado = false
	if not view.boss.moving:
		_destination = ""
		if _sitting:
			_sitting = false
			var entry := _closest(view)
			if entry.get("id","") == "bench" and (view.boss.pos as Vector3).distance_to(entry.spot) <= 0.09:
				use_nearby(view)
	_scene.advance(dt, view.boss.pos, _office.hour)


func crossing_clear(view: OfficeSim) -> bool:
	return _scene._traffic.crossing_clear(view.boss.pos)
