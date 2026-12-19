extends Node
## Não produz spoilers; testa percepção local em ação real e barreira física.

func _ready() -> void:
	for cid: String in ["agencia","advocacia","atendimento"]:
		var s := OfficeSim.new()
		s.setup(cid,"m",24)
		var target := s.staff[0]
		var seen := s.staff[1]
		var ignored := s.staff[2]
		var distant := s.staff[3]
		var amid := s.layout.room_center("O")
		target.pos = amid
		seen.pos = amid + Vector3(0.7,0,0)
		seen.yaw = -PI * 0.5
		ignored.pos = s.layout.room_center("B")
		distant.pos = amid + Vector3(0,0,50)
		target.status = "presente"
		seen.status = "presente"
		ignored.status = "presente"
		distant.status = "presente"
		s.boss["pos"] = amid + Vector3(0,0,0.2)
		var phase := seen.phase
		var task := seen.act
		var hidden_state := ignored.estado.duplicate()
		var hidden_memory := ignored.memoria.size()
		assert(s.boss_act(target.id,"humilhar") == "")
		var cue := s.perception.reaction(seen.id,s.abs_min)
		assert(cue.get("sense") == "seen" and cue.get("cue") == "apreensivo")
		assert(s.perception.reaction(ignored.id,s.abs_min).is_empty())
		assert(s.perception.reaction(distant.id,s.abs_min).is_empty())
		assert(seen.phase == phase and seen.act == task)
		assert(ignored.estado == hidden_state and ignored.memoria.size() == hidden_memory)
		assert(s.perception.reaction(seen.id,s.abs_min + 3.0).is_empty())
		var worker := Worker.new()
		worker.emp = seen
		worker.sim = s
		seen.talking = false
		seen.ocupado_chefe = false
		var visual := OfficeInteractionVisual.new()
		var saw_cue := visual._observed_cue(worker,0.4)
		assert(saw_cue.get("kind") == "apreensivo" and saw_cue.get("look") == target.pos)
		s.perception.record({seen.id:"heard"},target.pos,s.abs_min,true)
		assert(not visual._observed_cue(worker,0.4).has("look"))
		assert(seen.phase == phase and seen.act == task)
		worker.free()
		# Testa lado oposto de uma parede cega interna não privada.
		var walls_checked := 0
		for wall: Dictionary in s.layout.walls:
			if wall["kind"] != "parede" or wall["left"] == "" or wall["right"] == "":
				continue
			if OfficePerception._private_room(s.layout, wall["left"]) or OfficePerception._private_room(s.layout, wall["right"]):
				continue
			var a: Vector2 = wall["a"]
			var b: Vector2 = wall["b"]
			var pos := (a + b) * 0.5
			var normal := (b-a).normalized().orthogonal()
			var src := pos - normal * 0.8
			var dest := pos + normal * 0.8
			var place := Vector3(src.x,0,src.y)
			seen.pos = Vector3(dest.x,0,dest.y)
			seen.yaw = atan2(-normal.x,-normal.y)
			var through := s.perception.gather(s.layout,s.staff,place,target.id)
			if through.get(seen.id,"") == "heard":
				walls_checked += 1
		assert(walls_checked > 0)
		print("PERCEPTION_PASS ",cid," visão/privacidade/interrupção zero e ",walls_checked," paredes testadas")
	get_tree().quit()
