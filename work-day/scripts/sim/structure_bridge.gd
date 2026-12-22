class_name StructureBridge
extends RefCounted
## Liga os sistemas da estrutura ao OfficeSim: objetos da sala do chefe (InteractionSystem) com
## quem está perto e quem vê, o RH (HrSystem) e o papel do jogador. Fica fora do OfficeSim para a
## IA dos NPCs poder mexer lá dentro sem conflito: tudo passa por consultas e sinais.
##
## Para a IA dos NPCs: cada ação do chefe com objeto chega em `boss_object_action(result)`
## (sinal) com result.seen_by = {id: "seen"|"heard"}, result.visto_como e result.flagrado_por.
## O efeito padrão (respeito, medo, memória "viu o chefe ...") já é aplicado aqui; a IA pode
## somar reação, fofoca e fala por cima ouvindo o sinal.

signal boss_object_action(result: Dictionary)

var sim: OfficeSim
var objects := InteractionSystem.new()
var hr := HrSystem.new()
var boss_room := ""


func setup(s: OfficeSim) -> void:
	sim = s
	objects.setup_office(s.layout)
	objects.rng.seed = s.rng.randi()
	var rooms := objects.rooms_for("chefe")
	boss_room = rooms[0] if not rooms.is_empty() else ""
	objects.occupants = _occupants
	objects.witnesses = _witnesses
	objects.partner = _partner
	objects.state_changed.connect(_on_state)
	hr.setup(s)
	Campanha.company_id = str(s.company.get("id", ""))
	Campanha.boss_sex = str(s.boss.get("sexo", "m"))
	Campanha.day = s.day
	Campanha.register("rh", hr)
	Campanha.register("escritorio_objetos", objects)


func _occupants(room: String) -> Array:
	var out: Array = []
	for e: Employee in sim.staff:
		if e.present() and sim.layout.room_at(e.pos) == room:
			out.append(e.id)
	return out


func _witnesses(room: String, pos: Vector3) -> Dictionary:
	var senses: Dictionary = sim.perception.gather(sim.layout, sim.staff, pos, "")
	# quem está fora da sala: persiana baixada e porta fechada tapam a vista (só ouve);
	# sala toda fechada (porta, persiana e janela) não deixa nem ouvir
	var sealed: bool = objects.closed_enough(room)["ok"]
	var blinds := objects.find_kind("persiana", room)
	var door := objects.find_kind("porta", room)
	var hidden: bool = (blinds.is_empty() or blinds["state"] == "fechada") and (door.is_empty() or door["state"] != "aberta")
	for id: String in senses.keys():
		var e: Employee = sim.by_id.get(id)
		if e == null or sim.layout.room_at(e.pos) == room:
			continue
		if sealed:
			senses.erase(id)
		elif hidden and senses[id] == "seen":
			senses[id] = "heard"
	return senses


func _partner(kind: String) -> String:
	if kind != "caso":
		return ""
	var best := ""
	var bd := 1e9
	for e: Employee in sim.staff:
		if e.caso and e.present() and not e.ocupado_chefe:
			var d := e.pos.distance_to(sim.boss["pos"])
			if d < bd:
				bd = d
				best = e.id
	return best


# ------------------------------------------------------------------ ações do chefe com objetos

func boss_in(room: String) -> bool:
	return sim.layout.room_at(sim.boss["pos"]) == room


func go_to(obj_id: String) -> void:
	var o: Dictionary = objects.objects.get(obj_id, {})
	if not o.is_empty():
		sim.boss_walk_to(o["approach"])


func boss_use(obj_id: String, verb_id: String) -> Dictionary:
	var o: Dictionary = objects.objects.get(obj_id, {})
	if o.is_empty():
		return {"ok": false, "why": "objeto não existe"}
	if not Campanha.role.can("usar_sala_propria") and o["room"] == boss_room:
		return {"ok": false, "why": "essa sala não é sua"}
	var near := boss_in(o["room"]) or (sim.boss["pos"] as Vector3).distance_to(o["pos"]) < 2.2
	if not near:
		return {"ok": false, "why": "vá até %s primeiro" % sim.layout.room_name(o["room"]).to_lower()}
	var r := objects.perform(obj_id, verb_id)
	if not r["ok"]:
		return r
	Campanha.apply_effects(r["effects"])
	if r["minutes"] >= 2.0 and not r["cut"]:
		sim.boss["fala"] = "(%s)" % str(r["name"]).to_lower()
		sim.boss["fala_ate"] = sim.abs_min + float(r["minutes"])
	_consequences(r)
	boss_object_action.emit(r)
	return r


func pass_cut_time(minutes: float) -> void:
	## Corte de cena: o tempo passa de uma vez enquanto a tela está escura.
	var left := minutes
	while left > 0.0 and not sim.day_over:
		var st := minf(left, 0.5)
		sim.tick(st)
		left -= st


func _consequences(r: Dictionary) -> void:
	var seen: Dictionary = r["seen_by"]
	var fx: Dictionary = r["testemunha"]
	var what := str(r["visto_como"])
	for id: String in seen:
		var e: Employee = sim.by_id.get(id)
		if e == null:
			continue
		var k := 1.0 if seen[id] == "seen" else 0.4
		for key: String in fx:
			e.add(key, float(fx[key]) * k)
		if what != "":
			e.lembrar(sim.day, ("Viu o chefe %s." if seen[id] == "seen" else "Ouviu o chefe %s.") % what)
	if not seen.is_empty():
		sim.perception.record(seen, sim.boss["pos"], sim.abs_min, true)
	var who := str(r["flagrado_por"])
	if who != "":
		var e: Employee = sim.by_id.get(who)
		if e != null:
			sim._feed("%s abriu a porta e %s. Isso vai virar fofoca." % [e.apelido, what], "ruim", e.id)
			sim.estilo = clampf(sim.estilo - 4.0, -100.0, 100.0)
	elif what != "" and seen.size() > 0:
		sim._feed("%d pessoa(s) viram você %s." % [seen.size(), what], "info", "")
	var p := str(r["partner"])
	if p != "":
		var e: Employee = sim.by_id.get(p)
		if e != null:
			e.encontros += 1
			e.add("humor", 6)
			e.lembrar(sim.day, "Encontro a sós com o chefe.")


# ------------------------------------------------------------------ porta trancada bloqueia a passagem

func _on_state(obj_id: String, state: String) -> void:
	var o: Dictionary = objects.objects.get(obj_id, {})
	if o.is_empty() or o["kind"] != "porta":
		return
	for s: Array in o["segs"]:
		_block_edge(s[0], s[1], state == "trancada")


func _block_edge(a: Vector2, b: Vector2, solid: bool) -> void:
	var nav := sim.layout.nav
	var c := OfficeLayout.CELL
	var horiz := absf(a.y - b.y) < 0.01
	if horiz:
		var row := int(round(a.y / c))
		for cx in range(int(round(minf(a.x, b.x) / c)), int(round(maxf(a.x, b.x) / c))):
			for rz in [row - 1, row]:
				if nav.is_in_bounds(cx, rz):
					nav.set_point_solid(Vector2i(cx, rz), solid)
	else:
		var col := int(round(a.x / c))
		for cz in range(int(round(minf(a.y, b.y) / c)), int(round(maxf(a.y, b.y) / c))):
			for rx in [col - 1, col]:
				if nav.is_in_bounds(rx, cz):
					nav.set_point_solid(Vector2i(rx, cz), solid)


# ------------------------------------------------------------------ fim e começo do dia

func on_next_day() -> Array:
	Campanha.day = sim.day
	return hr.new_day()
