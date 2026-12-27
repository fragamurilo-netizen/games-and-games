extends RefCounted


const LABELS := {"deque": "À beira da piscina", "rede": "Junto à rede", "sol": "Perto das espreguiçadeiras"}
const TAGS := {"deque": "piscina_borda", "rede": "sentar", "sol": "sol"}


static func near(s: RefCounted, p: RefCounted) -> String:
	if p.slot < 0: return ""
	var slot: Dictionary = s.space.slots[p.slot]
	if slot.tag in ["piscina_borda", "nadar"]: return "deque"
	if slot.tag == "sol": return "sol"
	if slot.get("recipe", "") == "r_rede": return "rede"
	return ""


static func _clear(layout: OfficeLayout, point: Vector3, room: String, others: PackedVector3Array) -> bool:
	for pos: Vector3 in others:
		if point.distance_squared_to(pos) < 0.85: return false
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var spot := point + offset * 0.19
		if layout.room_at(spot) != room or layout.nav.is_point_solid(layout.to_cell(spot)): return false
	return true


static func find(s: RefCounted, a: RefCounted, b: RefCounted, kind: String) -> Dictionary:
	var layout: OfficeLayout = s.space.layout
	if kind not in TAGS or layout == null or s.weather().chuva > 0.35: return {}
	var others := PackedVector3Array()
	for i: int in s.inside:
		if i == a.id or i == b.id: continue
		var q: RefCounted = s.cast[i]
		others.append(q.loc)
		if not q.trip.is_empty(): others.append(s.pos_at(q))
	var choices: Array = s.space.by_tag.get(TAGS[kind], []).duplicate()
	choices.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return b.loc.distance_squared_to(x.pos) < b.loc.distance_squared_to(y.pos))
	for anchor: Dictionary in choices:
		if kind == "rede" and anchor.get("recipe", "") != "r_rede": continue
		if s.space.occ[anchor.i] not in [-1, a.id, b.id]: continue
		var origin: Vector3 = anchor.approach
		origin.y = 0.0
		var room := layout.room_at(origin)
		var outward: Vector3 = origin - anchor.pos
		outward.y = 0.0
		if outward.length_squared() < 0.001: outward = Vector3(sin(anchor.yaw), 0, cos(anchor.yaw))
		outward = outward.normalized()
		for radius: float in [0.18, 0.52, 0.93, 1.3]:
			for phi: float in [0.0, 0.65, -0.65, 1.32, -1.32]:
				var mid := origin + outward.rotated(Vector3.UP, phi) * radius
				if not _clear(layout, mid, room, others): continue
				for theta: float in [PI * 0.5, PI * 0.25, -PI * 0.25, 0.0]:
					var side := outward.rotated(Vector3.UP, theta) * 0.51
					if not _clear(layout, mid + side, room, others) or not _clear(layout, mid - side, room, others): continue
					if (a.loc - mid).dot(side) < 0.0: side = -side
					return {"a": mid + side, "b": mid - side, "pos": mid, "room": room, "local": kind}
	return {}


static func meet(s: RefCounted, a: RefCounted, b: RefCounted, kind: String) -> Dictionary:
	var place := find(s, a, b, kind)
	if place.is_empty(): return {}
	for p: RefCounted in [a, b]:
		s._end_act(p)
		s.space.leave(p)
		var to: Vector3 = place.a if p.id == a.id else place.b
		s._walk(p, to, place.room, atan2(place.pos.x - to.x, place.pos.z - to.z))
	place.t = s.now + maxf(s._trip_left(a), s._trip_left(b)) + 0.7
	return place
