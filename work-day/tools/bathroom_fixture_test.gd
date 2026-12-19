extends Node
## Exercita cabine e pia no personagem jogável pela ação do HUD, sem câmera íntima ou dados reais.
func _ready() -> void:
	_run.call_deferred()


func _until(s: OfficeSim, f: Callable) -> bool:
	for i in 210:
		if f.call():
			return true
		s.tick(0.5)
	return f.call()


func _run() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		var g: Node = load("res://scripts/game.gd").new()
		add_child(g)
		g._start(cid)
		var s: OfficeSim = g.sim
		var doors: BathroomDoors = g.builder.bathroom_doors
		s._next_check = INF
		# Estado de teste: impedir a escala aleatória de monopolizar as cabines de teste.
		for e: Employee in s.staff:
			e.ocupado_chefe = true
		s.reserved.clear()
		for room: String in ["B","J"]:
			var toilet: Dictionary = s.layout.slots_by_tag("banheiro").filter(func(x: Dictionary) -> bool: return x["room"] == room)[0]
			var sink: Dictionary = s.layout.slots_by_tag("pia").filter(func(x: Dictionary) -> bool: return x["room"] == room)[0]
			for slot: Dictionary in [toilet,sink]:
				var typ: String = slot["tag"]
				var menu := g.hud._destinations.get_popup() as PopupMenu
				var match_menu := -1
				for i in menu.item_count:
					if (menu.get_item_metadata(i) as Dictionary).get("slot") == slot["i"]:
						match_menu = i
						break
				assert(match_menu >= 0)
				menu.id_pressed.emit(match_menu)
				assert(s.reserved[slot["i"]] == "_chefe_servico")
				assert(_until(s, func() -> bool: return s.boss["task"].get("service_stage") == "at_door"))
				assert(not s.fixture_door_closed(slot["i"]))
				g.hud._process(0.3)
				assert(g.hud._use_fixture.visible)
				g.hud._use_fixture.pressed.emit()
				assert(_until(s, func() -> bool: return s.boss["task"].get("service_stage") == "using"))
				assert(s.layout.room_at(s.boss["pos"]) == room)
				assert((s.boss["pos"] as Vector3).distance_to(slot["pos"]) < 0.05)
				assert(s.boss["sentado"] == (typ == "banheiro"))
				if typ == "banheiro":
					var h: Node3D = doors.hinges[slot["i"]]
					assert(s.fixture_door_closed(slot["i"]))
					doors._process(1.0)
					assert(absf(h.rotation.y) < 0.01)
					var e := s.staff[0]
					e.pos = slot["pos"]
					var other := s._free_slot(e,"banheiro",room)
					assert(other.is_empty() or other["i"] != slot["i"])
				assert(_until(s, func() -> bool: return s.boss["task"].get("service_stage") == "ready_exit"))
				assert(s.reserved.has(slot["i"]))
				g.hud._process(0.3)
				g.hud._leave_fixture.pressed.emit()
				assert(not s.fixture_door_closed(slot["i"]))
				assert(_until(s, func() -> bool: return s.boss["task"].is_empty()))
				assert(not s.reserved.has(slot["i"]))
				if typ == "banheiro":
					doors._process(1.0)
					assert(absf(doors.hinges[slot["i"]].rotation.y - BathroomDoors.OPEN) < 0.01)
			s.reserved[toilet["i"]] = s.staff[1].id
			assert(s.boss_go_service(room,"banheiro",toilet["i"]).contains("ocupado"))
			s.reserved.erase(toilet["i"])
			assert(s.boss_go_service(room,"banheiro",toilet["i"]) == "")
			assert(s.boss_leave_fixture())
			assert(not s.reserved.has(toilet["i"]))
			assert(s.boss_go_service(room,"banheiro",toilet["i"]) == "")
			s.next_day()
			assert(not s.reserved.has(toilet["i"]))
			assert(not s.fixture_door_closed(toilet["i"]))
			s._next_check = INF
		var restored := OfficeSim.new()
		restored.setup(cid, "m", 99, true)
		for v: Dictionary in restored.layout.slots_by_tag("banheiro"):
			assert(restored.reserved.get(v["i"], "") != "_chefe_servico")
		assert(restored.boss["task"].is_empty())
		print("BATH_PASS ",cid," cabine/pia nas duas salas, seleção, dobradiça, NPC conflito, cancelamento e virada")
		g.free()
	get_tree().quit()
