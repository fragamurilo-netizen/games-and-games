extends Node
## Inventário técnico sem simular que decoração, adornos ou portas fixas já são pegáveis.
## Cabeça sem tela: classifica as instâncias de receitas presentes nas três plantas.

const NON_PHYSICAL := ["quadro_parede", "logo_parede", "luminaria_pendente", "tv_parede", "quadro_branco"]
const STATIC := ["coluna", "bancada_pia", "cabine", "bancada_copa", "rack_servidor", "balcao_recepcao"]
const CANDIDATE := ["planta_mesa", "puff", "bebedouro", "impressora"]
const REAL_TAGS := ["chefe", "trabalhar", "banheiro", "pia", "rh"]

func _ready() -> void:
	var known := {}
	for a: Dictionary in DB.activities.values():
		if a.get("tag","") != "":
			known[str(a["tag"])] = true
	for tag: String in REAL_TAGS:
		known[tag] = true
	for cid: String in ["agencia","advocacia","atendimento"]:
		var sim := OfficeSim.new()
		sim.setup(cid,"m",7)
		var summary := {"use":0,"static":0,"decor":0,"candidate":0,"unbound_tag":0,"unreachable_anchor":0}
		var rooms := {}
		var ids := {}
		for i in sim.layout.furniture.size():
			var f: Dictionary = sim.layout.furniture[i]
			var p: Vector3 = f["xf"].origin
			var room := sim.layout.room_at(p)
			var form := str(f["forma"])
			var id := str(f["id"])
			if id == "":
				id = "%s@%.2f,%.2f" % [f["recipe"],p.x,p.z]
			assert(not ids.has(id), cid + " duplicate instance " + id)
			ids[id] = true
			var tags := PackedStringArray()
			var used := PackedStringArray()
			var modeled := false
			for slot: Dictionary in sim.layout.slots:
				if int(slot["furn"]) != i:
					continue
				tags.append(slot["tag"])
				modeled = modeled or known.has(slot["tag"])
				if known.has(slot["tag"]) and slot["room"] != "" and sim._service_reachable(sim.layout.entrance_in,slot["approach"]):
					used.append(slot["tag"])
			var kind := "use"
			if used.is_empty():
				if not tags.is_empty():
					kind = "unreachable_anchor" if modeled else "unbound_tag"
				elif form in STATIC:
					kind = "static"
				elif form in CANDIDATE:
					kind = "candidate"
				else:
					kind = "decor"
			summary[kind] += 1
			if not rooms.has(room):
				rooms[room] = {"name":sim.layout.room_name(room),"unimplemented":[]}
			if kind in ["unbound_tag","unreachable_anchor","candidate"]:
				var record := {"instance":id,"recipe":f["recipe"],"tags":tags,
					"collider_footprints":(f["def"] as Dictionary).get("bloqueia",[]).size(),
					"fixed":form in STATIC or form in NON_PHYSICAL,
					"ready_to_pick_up":false,"category":kind}
				rooms[room]["unimplemented"].append(record)
		assert(summary.values().reduce(func(total: int, n: int) -> int: return total+n,0) == sim.layout.furniture.size())
		print("PROP_AUDIT ", JSON.stringify({"company":cid,"counts":summary,"rooms":rooms,
			"scope":"instâncias de Furniture; objetos pessoais da mesa são auditados à parte por desk_targets"}))
	get_tree().quit()
