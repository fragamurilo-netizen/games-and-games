extends Node

func _run_until(s: OfficeSim, done: Callable, limit := 200) -> bool:
	for i in limit:
		if done.call():
			return true
		s.tick(0.5)
	return done.call()


func _ready() -> void:
	for cid: String in ["agencia", "advocacia", "atendimento"]:
		var s := OfficeSim.new()
		s.setup(cid, "m", 19)
		s._next_check = INF
		assert(s.internal_destinations().size() == 3)
		assert(s.boss_go_service("?").contains("não existe"))
		var original: Vector3 = s.layout.entrance_in
		var destinations := {}
		var e: Employee = s.staff[0]
		for p: Employee in s.staff:
			if p != e: p.ocupado_chefe = true
		s.reserved.clear()
		for site: Dictionary in s.internal_destinations():
			var room: String = site["room"]
			var seats: Array = s.layout.slots_by_tag(site["tag"]).filter(func(v: Dictionary) -> bool: return v["room"] == room)
			assert(not seats.is_empty(), cid + " " + room)
			destinations[room] = seats.size()
			for v: Dictionary in seats:
				var c := s.layout.to_cell(v["approach"])
				assert(not s.layout.nav.is_point_solid(c))
				assert(s._service_reachable(original, v["approach"]))
				assert(s._service_reachable(v["approach"], original))
			# Use and leave this actual room as the boss.
			s.boss["pos"] = original
			assert(s.boss_go_service(room) == "")
			assert(_run_until(s, func() -> bool: return (s.boss["task"] as Dictionary).has("service_until")))
			assert(s.layout.room_at(s.boss["pos"]) == room)
			assert((s.boss["pos"] as Vector3).distance_to(s.boss["task"]["slot"]["pos"]) < 0.03)
			assert(s.boss["sentado"] == (site["tag"] == "banheiro"))
			assert(_run_until(s, func() -> bool: return (s.boss["task"] as Dictionary).is_empty()))
			assert(not reserved_by_boss(s))
			s.boss_walk_to(original)
			assert(_run_until(s, func() -> bool: return not s.boss["moving"]))
			assert((s.boss["pos"] as Vector3).distance_to(original) < 0.1)
			# Busy slots have a plain refusal, never a fallback to another room.
			for v: Dictionary in seats: s.reserved[v["i"]] = "occupant"
			assert(s.boss_go_service(room).contains("ocupado"))
			for v: Dictionary in seats: s.reserved.erase(v["i"])
		assert(destinations.has("B") and destinations.has("J") and destinations.has("H"))
		# Ordinary bathroom lookup selects each actual room when the other is occupied.
		for room: String in ["B", "J"]:
			s._release(e)
			e.slot = {}
			e.status = "presente"
			e.pos = original
			e.moving = false
			e.ocupado_chefe = false
			e.estado["bexiga"] = 100.0
			for v: Dictionary in s.layout.slots_by_tag("banheiro"):
				if v["room"] != room: s.reserved[v["i"]] = "occupant"
			s._start(e, DB.activities["banheiro"])
			assert(e.slot["room"] == room)
			assert(_run_until(s, func() -> bool: return e.doing("banheiro") and e.phase == "fazendo"))
			assert(s.layout.room_at(e.pos) == room)
			assert(_run_until(s, func() -> bool: return not e.doing("banheiro")))
			assert(e.v("bexiga") < 0.4)
			for v: Dictionary in s.layout.slots_by_tag("banheiro"):
				if s.reserved.get(v["i"], "") == "occupant": s.reserved.erase(v["i"])
		# Real command pathway sends the NPC into RH, then completes and releases the spot.
		e.status = "presente"
		e.pos = original
		s.boss["pos"] = original + Vector3(0.2,0,0)
		assert(s.boss_act(e.id, "mandar_rh") == "")
		assert(_run_until(s, func() -> bool: return e.doing("visitar_rh") and e.phase == "fazendo"))
		assert(s.layout.room_at(e.pos) == "H")
		assert(_run_until(s, func() -> bool: return not e.doing("visitar_rh")))
		assert(_run_until(s, func() -> bool: return s.layout.room_at(e.pos) != "H"))
		var missing := []
		for a: Dictionary in DB.activities.values():
			if a.get("onde","") == "vaga" and s.layout.slots_by_tag(a.get("tag","")).is_empty():
				missing.append(a["id"])
		print("SERVICE_PASS ", cid, " slots=", destinations, " routes matched, unavailable optional activities=",missing)
	get_tree().quit()


func reserved_by_boss(s: OfficeSim) -> bool:
	return "_chefe_servico" in s.reserved.values()
