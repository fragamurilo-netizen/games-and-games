class_name WorldIndex
extends RefCounted
## Índice do mundo para a simulação e para as interações: todos os objetos usáveis (com vagas de
## uso), prédios, portas e pontos de interesse, com busca por tag, por atividade e por região.
## Não depende de nada visual: a simulação inteira roda só com este índice.

const CELL := 8.0

var objects: Array = []               # Array[Dictionary]
var _building_grid: Dictionary = {}
var _indexed := 0
var buildings: Array = []             # Array[Building]
var pois: Dictionary = {}             # tipo -> Array[Vector3]
var by_tag: Dictionary = {}           # tag -> Array[int]
var by_activity: Dictionary = {}      # atividade -> Array[int]
var bus_stops: Array = []             # [{uid, pos, name}]
var _grid: Dictionary = {}            # Vector2i -> Array[int]
## prédios fora da simulação da cidade (interiores do mapa grande montados na hora): os objetos
## deles servem ao jogador (busca por perto), mas não entram nas listas por tag e por atividade
var sim_off: Dictionary = {}          # bid -> true


func add_object(def_id: String, gxf: Transform3D, building: Building, unit: String, room: String, floor_i: int, variant: int, node: Node3D) -> int:
	var def: Dictionary = DB.objects.get(def_id, {})
	var uid := objects.size()
	var base_yaw := gxf.basis.get_euler().y
	var slots: Array = []
	for s in def.get("slots", []):
		var use_l := DB.v3(s.get("usar", [0, 0, 0]))
		var app_l := DB.v3(s.get("chegar", s.get("usar", [0, 0, 0])))
		slots.append({
			"use": gxf * use_l,
			"approach": gxf * Vector3(app_l.x, 0.0, app_l.z),
			"yaw": base_yaw + deg_to_rad(float(s.get("rot", 0))),
			"pose": s.get("pose", "em_pe"),
			"seat": float(s.get("altura", 0.0)),
			"role": s.get("papel", ""),
			"user": -1,
		})
	var rec := {
		"uid": uid, "def": def_id, "xf": gxf, "pos": gxf.origin,
		"building": building.bid if building else -1, "unit": unit, "room": room, "floor": floor_i,
		"variant": variant, "slots": slots, "tags": def.get("tags", []), "activities": def.get("atividades", []),
		"value": int(def.get("valor", 0)), "container": def.get("recipiente", ""), "looted": false,
		"node": weakref(node) if node else null, "household": -1, "worker": -1,
	}
	objects.append(rec)
	if building and sim_off.has(building.bid):
		rec["fora_sim"] = true
	for t in ([] if rec.has("fora_sim") else rec["tags"]):
		if not by_tag.has(t):
			by_tag[t] = []
		by_tag[t].append(uid)
	for a in ([] if rec.has("fora_sim") else rec["activities"]):
		if not by_activity.has(a):
			by_activity[a] = []
		by_activity[a].append(uid)
	var gk := _key(rec["pos"])
	if not _grid.has(gk):
		_grid[gk] = []
	_grid[gk].append(uid)
	return uid


func add_poi(kind: String, pos: Vector3) -> void:
	if not pois.has(kind):
		pois[kind] = []
	pois[kind].append(pos)


func _key(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))


func near(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	var r := int(ceil(radius / CELL))
	var c := _key(pos)
	var r2 := radius * radius
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := Vector2i(c.x + dx, c.y + dz)
			if not _grid.has(k):
				continue
			for uid in _grid[k]:
				var o: Dictionary = objects[uid]
				if (o["pos"] as Vector3).distance_squared_to(pos) <= r2:
					out.append(o)
	return out


func building(bid: int) -> Building:
	if bid < 0 or bid >= buildings.size():
		return null
	return buildings[bid]


func _building_cells(b: Building) -> Rect2i:
	var xf := b.world_xf()
	var half := (xf.basis.x.abs() * b.plan.w + xf.basis.z.abs() * b.plan.d) * 0.5
	var first := _key(xf.origin - half)
	return Rect2i(first, _key(xf.origin + half) - first + Vector2i.ONE)


func _index_buildings() -> void:
	# O streamer reserva a última vaga antes de montar cada interior.
	while _indexed < buildings.size():
		var b: Building = buildings[_indexed]
		if b == null and _indexed == buildings.size() - 1:
			break
		if b:
			var cells := _building_cells(b)
			for z in range(cells.position.y, cells.end.y):
				for x in range(cells.position.x, cells.end.x):
					var cell := Vector2i(x, z)
					if not _building_grid.has(cell):
						_building_grid[cell] = []
					_building_grid[cell].append(_indexed)
		_indexed += 1


func building_at(pos: Vector3) -> Dictionary:
	## O jogador e os moradores consultam só os lotes da célula atual.
	if _indexed < buildings.size():
		_index_buildings()
	var outside := {"building": null, "inside": false, "floor": -1, "room": "", "unit": ""}
	for bid: int in _building_grid.get(_key(pos), []):
		var b: Building = buildings[bid]
		var info := b.locate(pos)
		if info["floor"] >= 0:
			info["building"] = b
			if info["inside"]:
				return info
			outside = info
	return outside


func free_slot(o: Dictionary, role := "") -> int:
	var slots: Array = o["slots"]
	for i in slots.size():
		var s: Dictionary = slots[i]
		if s["user"] < 0 and (role == "" or s["role"] == role or (role == "cliente" and s["role"] == "")):
			return i
	return -1


func release_slots_of(person_id: int) -> void:
	for o in objects:
		for s in o["slots"]:
			if s["user"] == person_id:
				s["user"] = -1


func remove_building(bid: int) -> void:
	## Tira do índice um prédio montado na hora (interiores do mapa grande) e todos os objetos
	## dele. Os uids continuam reservados (o registro fica marcado "removido"), então quem guardou
	## um uid antigo só encontra um objeto com todas as vagas tomadas.
	if bid < 0 or bid >= buildings.size():
		return
	if bid < _indexed and buildings[bid] != null:
		var cells := _building_cells(buildings[bid])
		for z in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				var cell := Vector2i(x, z)
				_building_grid[cell].erase(bid)
				if _building_grid[cell].is_empty():
					_building_grid.erase(cell)
	buildings[bid] = null
	var gone := {}
	for o: Dictionary in objects:
		if o["building"] == bid and not o.get("removido", false):
			o["removido"] = true
			for sl: Dictionary in o["slots"]:
				sl["user"] = 1 << 30
			o["node"] = null
			gone[o["uid"]] = true
			var gk := _key(o["pos"])
			if _grid.has(gk):
				(_grid[gk] as Array).erase(o["uid"])
	if gone.is_empty():
		return
	for d: Dictionary in [by_tag, by_activity]:
		for k in d:
			d[k] = (d[k] as Array).filter(func(u: int) -> bool: return not gone.has(u))
