extends Node
## Teste da cara de fora dos prédios de serviço no mapa gerado (data/world/fachadas_servico.json):
## monta as células de alguns prédios de cada uso (hospital, UPA, posto, bombeiros, delegacia,
## escola, creche, hotel, mercado...) e confere que cada um tem letreiro com o nome, que a placa de
## parede some junto com a fachada quando o prédio de perto monta, e que pilar de marquise, mastro e
## poste de placa não ficam no leito da rua nem na calçada.
## Uso: godot --headless --path . -- --tool=fachadas_test

const PER_USE := 5


func _ready() -> void:
	var d := WorldData.new()
	if not d.load_all():
		push_error("fachadas_test: mundo não carregou")
		get_tree().quit(1)
		return
	var veg := Vegetation.new()
	veg.load_defs()
	var t0 := Time.get_ticks_msec()
	WorldCell.prepare_services(d)
	if WorldCell.civic.is_empty() or WorldCell.svc.is_empty():
		push_error("fachadas_test: plano de serviços ou data/world/fachadas_servico.json vazio")
		get_tree().quit(1)
		return
	# alguns prédios de cada uso, espalhados pela lista
	var by_use := {}
	var ids: Array = WorldCell.civic.keys()
	ids.sort()
	for id: int in ids:
		var uso := String((WorldCell.civic[id] as Dictionary)["uso"])
		if not by_use.has(uso):
			by_use[uso] = []
		(by_use[uso] as Array).append(id)
	var picks: Array = []
	for uso: String in by_use:
		var arr: Array = by_use[uso]
		var step := maxi(1, int(arr.size() / float(PER_USE)))
		for j in PER_USE:
			if j * step < arr.size():
				picks.append(arr[j * step])
	var cells := {}
	for id: int in picks:
		var b := d.building(id)
		var k := Vector2i(int(floor(float(b["x"]) / WorldCell.CELL)), int(floor(float(b["z"]) / WorldCell.CELL)))
		if not cells.has(k):
			cells[k] = []
		(cells[k] as Array).append(id)
	var bad := 0
	var ok_use := {}
	var where := {}
	for k: Vector2i in cells:
		var c := WorldCell.build(d, veg, k.x, k.y)
		var roads: Array = []
		var seen := {}
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for rd: Dictionary in d.roads_in_cell(k.x + dx, k.y + dz):
					if not seen.has(int(rd["id"])):
						seen[int(rd["id"])] = true
						roads.append(rd)
		for id: int in cells[k]:
			var b := d.building(id)
			var uso := String((WorldCell.civic[id] as Dictionary)["uso"])
			var ctr := Vector2(float(b["x"]), float(b["z"]))
			var reach := maxf(float(b["w"]), float(b["d"])) * 0.5 + 6.0
			var found := false
			var inv := Basis(Vector3.UP, float(b["rot"])).inverse()
			for sg: Array in c.signs:
				var o: Vector3 = (sg[0] as Transform3D).origin
				if Vector2(o.x, o.z).distance_to(ctr) <= reach:
					found = true
					if String(sg[1]).strip_edges() == "":
						push_error("fachadas_test: letreiro vazio no prédio %d (%s)" % [id, uso])
						bad += 1
					# placa de parede: tem de cair no recorte que esconde a fachada de longe
					# quando o prédio de perto monta (senão ficam dois letreiros)
					if int(sg[4]) >= 0:
						var lo := inv * Vector3(o.x - ctr.x, 0, o.z - ctr.y)
						if int(sg[4]) != id or absf(lo.x) > float(b["w"]) * 0.5 + 0.75 or absf(lo.z) > float(b["d"]) * 0.5 + 0.75:
							push_error("fachadas_test: placa de parede de %s %d fora do recorte (%.1f, %.1f)" % [uso, id, lo.x, lo.z])
							bad += 1
					if not where.has(uso):
						where[uso] = "(%.0f, %.0f)" % [o.x, o.z]
					break
			if not found:
				push_error("fachadas_test: %s %d em (%.0f, %.0f) sem letreiro" % [uso, id, ctr.x, ctr.y])
				bad += 1
			else:
				ok_use[uso] = int(ok_use.get(uso, 0)) + 1
			# pilar, mastro e poste de placa: fora do leito e da calçada
			var basis := Basis(Vector3.UP, float(b["rot"]))
			for bx: Array in c.boxes:
				var size: Vector3 = bx[1]
				if size.x > 0.4 or size.z > 0.4:
					continue
				var p: Vector3 = (bx[0] as Transform3D).origin
				var lp := basis.inverse() * Vector3(p.x - ctr.x, 0, p.z - ctr.y)
				if absf(lp.x) > float(b["w"]) * 0.5 + 15.0 or absf(lp.z) > float(b["d"]) * 0.5 + 15.0:
					continue
				if absf(lp.x) < float(b["w"]) * 0.5 and absf(lp.z) < float(b["d"]) * 0.5:
					continue
				var g := _curb(roads, Vector2(p.x, p.z))
				if g.x < g.y - 0.1:
					push_error("fachadas_test: peça da frente de %s %d na %s em (%.1f, %.1f), %s, beira %.2f" % [uso, id, "calçada" if g.x > 0.0 else "rua", p.x, p.z, str(size), g.x])
					bad += 1
	var ms := Time.get_ticks_msec() - t0
	var keys := by_use.keys()
	keys.sort()
	for u: String in keys:
		print("  %-14s %4d no mapa, %2d conferidos com letreiro  ex. %s" % [u, (by_use[u] as Array).size(), int(ok_use.get(u, 0)), where.get(u, "")])
	for u: String in WorldCell.svc:
		if by_use.has(u) and int(ok_use.get(u, 0)) == 0:
			push_error("fachadas_test: nenhum %s com letreiro" % u)
			bad += 1
	print("fachadas: %d prédios de serviço em %d células em %.1f s, %d problemas" % [picks.size(), cells.size(), ms / 1000.0, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _curb(roads: Array, p2: Vector2) -> Vector2:
	## Distância até a beira do leito da via mais perto e a calçada dela (túnel não conta).
	var best := Vector2(INF, 0.0)
	for rd: Dictionary in roads:
		var rp: PackedVector3Array = rd["pts"]
		var rf: PackedByteArray = rd["flags"]
		for k in rp.size() - 1:
			if rf[k] & rf[k + 1] & WorldData.V_TUNNEL:
				continue
			var q := Geometry2D.get_closest_point_to_segment(p2, Vector2(rp[k].x, rp[k].z), Vector2(rp[k + 1].x, rp[k + 1].z))
			var g := q.distance_to(p2) - float(rd["hw"])
			if g < best.x:
				best = Vector2(g, float(WorldData.SIDEWALK[int(rd["cls"])]))
	return best
