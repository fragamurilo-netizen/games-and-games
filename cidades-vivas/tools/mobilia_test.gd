extends Node
## Teste da mobília da rua no mapa gerado (data/rua.json "mapa_gerado"): nas células mais cheias de
## prédios, a calçada ganha ponto de ônibus, orelhão e placa de velocidade, e as praças grandes
## ganham parquinho, academia e mesas. Nada pode ficar no leito da rua nem dentro de prédio, e
## poste de uma via não pode cair no asfalto da outra (cruzamento em T).
## Uso: godot --headless --path . -- --tool=mobilia_test

const N_CITY := 14
const N_PRACA := 8


func _ready() -> void:
	var d := WorldData.new()
	if not d.load_all():
		push_error("mobilia_test: mundo não carregou")
		get_tree().quit(1)
		return
	var veg := Vegetation.new()
	veg.load_defs()
	var cells := _busy_cells(d) + _praca_cells(d)
	var count := {}
	var where := {}
	var bad := 0
	var built := {}
	var t0 := Time.get_ticks_msec()
	for cell: Vector2i in cells:
		if built.has(cell):
			continue
		built[cell] = true
		var c := WorldCell.build(d, veg, cell.x, cell.y)
		var roads := d.roads_in_cell(cell.x, cell.y)
		var blds := d.buildings_in_cell(cell.x, cell.y)
		for key: String in c.poles:
			var id := key.get_slice("#", 0)
			if not DB.objects.has(id):
				continue
			var def: Dictionary = DB.objects[id]
			var poste := (def.get("tags", []) as Array).has("poste")
			if not poste:
				count[id] = int(count.get(id, 0)) + (c.poles[key] as Array).size()
			if not poste and not where.has(id) and not (c.poles[key] as Array).is_empty():
				var o: Vector3 = (c.poles[key][0] as Transform3D).origin
				where[id] = "(%.0f, %.0f)" % [o.x, o.z]
			for xf: Transform3D in c.poles[key]:
				var p := xf.origin
				var on_road := _on_road(roads, p)
				if on_road != "":
					push_error("mobilia_test: %s no leito da via %s em (%.1f, %.1f)" % [id, on_road, p.x, p.z])
					bad += 1
				if poste:
					continue
				var inside := _in_building(blds, p)
				if inside >= 0:
					push_error("mobilia_test: %s dentro do prédio %d em (%.1f, %.1f)" % [id, inside, p.x, p.z])
					bad += 1
	var ms := Time.get_ticks_msec() - t0
	var keys := count.keys()
	keys.sort()
	for k: String in keys:
		print("  %-24s %4d  ex. %s" % [k, count[k], where.get(k, "")])
	var speed := 0
	for k: String in keys:
		if k.begins_with("placa_velocidade"):
			speed += int(count[k])
	var want := {"ponto_onibus": int(count.get("ponto_onibus", 0)), "orelhao": int(count.get("orelhao", 0)), "placa de velocidade": speed,
		"parquinho": int(count.get("gangorra", 0)) + int(count.get("gira_gira", 0)) + int(count.get("trepa_trepa", 0)),
		"academia": int(count.get("ati_pedal", 0)) + int(count.get("ati_remada", 0)), "mesas": int(count.get("mesa_xadrez", 0))}
	for k: String in want:
		if int(want[k]) == 0:
			push_error("mobilia_test: nenhum(a) %s nas células testadas" % k)
			bad += 1
	print("mobília: %d células em %d ms, %d problemas" % [built.size(), ms, bad])
	get_tree().quit(1 if bad > 0 else 0)


func _busy_cells(d: WorldData) -> Array:
	## As células com mais prédios (o centro das cidades).
	var score := []
	var idx: Dictionary = d._pred_idx
	var cx0 := int(idx["cx0"])
	var cz0 := int(idx["cz0"])
	for cz in range(cz0, cz0 + int(idx["rows"])):
		for cx in range(cx0, cx0 + int(idx["cols"])):
			var n := d.buildings_in_cell(cx, cz).size()
			if n > 0:
				score.append([n, Vector2i(cx, cz)])
	score.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var out := []
	for k in mini(N_CITY, score.size()):
		out.append(score[k][1])
	return out


func _praca_cells(d: WorldData) -> Array:
	## As células das maiores praças (onde o parquinho e a academia cabem).
	var big := []
	for a: Dictionary in d.meta.get("areas", []):
		if String(a["tipo"]) == "praca" and float(a["w"]) >= 46.0 and float(a["d"]) >= 34.0:
			var c: Array = a["c"]
			big.append([float(a["w"]) * float(a["d"]), Vector2i(int(floor(float(c[0]) / WorldData.CELL)), int(floor(float(c[1]) / WorldData.CELL)))])
	big.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out := []
	for k in mini(N_PRACA, big.size()):
		out.append(big[k][1])
	return out


func _on_road(roads: Array, p: Vector3) -> String:
	for rd: Dictionary in roads:
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		var hw: float = rd["hw"]
		for i in pts.size() - 1:
			if fl[i] & fl[i + 1] & WorldData.V_TUNNEL:
				continue
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
			if q.distance_to(Vector2(p.x, p.z)) < hw - 0.3:
				return "%d (%s)" % [int(rd["id"]), String(rd["name"])]
	return ""


func _in_building(blds: Array, p: Vector3) -> int:
	for b: Dictionary in blds:
		var lp := Basis(Vector3.UP, float(b["rot"])).inverse() * Vector3(p.x - float(b["x"]), 0, p.z - float(b["z"]))
		if absf(lp.x) < float(b["w"]) * 0.5 - 0.3 and absf(lp.z) < float(b["d"]) * 0.5 - 0.3:
			return int(b.get("id", -1))
	return -1
