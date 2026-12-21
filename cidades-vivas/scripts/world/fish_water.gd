class_name FishWater
extends RefCounted
## Que água tem num ponto, para a pesca: mar, alto-mar (mar fundo), mangue, rio ou lago, com o
## nível da superfície e o fundo. Pergunta primeiro à `Water` (mar da fatia, piscinas, lagos e
## rios montados como WaterBody) e depois ao mapa de Costa Verde (rios, lagos e mar do mundo.json).
## Piscina não tem peixe.

static var costa: CostaVerde
static var _river_idx: Dictionary = {}    # Vector2i (célula de 250 m) -> [[rio, ponto], ...]
static var _lakes: Array = []
static var _rules: Dictionary = {}


static func bind(cv: CostaVerde) -> void:
	costa = cv
	_river_idx.clear()
	_lakes.clear()
	if cv == null:
		return
	for lake: Dictionary in cv.data.meta.get("lagos", []):
		var poly := PackedVector2Array()
		for point: Array in lake["pts"]:
			poly.append(Vector2(float(point[0]), float(point[1])))
		if poly.is_empty():
			continue
		var rect := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			rect = rect.expand(q)
		_lakes.append([rect.grow(0.1), poly, float(lake["nivel"]) + 0.02])
	var rivers: Array = cv.data.meta.get("rios", [])
	for ri in rivers.size():
		var pts: Array = rivers[ri]["pts"]
		for i in pts.size() - 1:
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			var hw := maxf(float(a[3]), float(b[3])) * 0.5 + 2.0
			var x0 := minf(float(a[0]), float(b[0])) - hw
			var x1 := maxf(float(a[0]), float(b[0])) + hw
			var z0 := minf(float(a[1]), float(b[1])) - hw
			var z1 := maxf(float(a[1]), float(b[1])) + hw
			for cz in range(int(floor(z0 / WorldData.CELL)), int(floor(z1 / WorldData.CELL)) + 1):
				for cx in range(int(floor(x0 / WorldData.CELL)), int(floor(x1 / WorldData.CELL)) + 1):
					var k := Vector2i(cx, cz)
					if not _river_idx.has(k):
						_river_idx[k] = []
					(_river_idx[k] as Array).append([ri, i])


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = DB.fishing.get("regras", {})
	return _rules


static func sample(x: float, z: float) -> Dictionary:
	## {} se não tem água de pesca; senão {"tipo", "fundo" (m), "nivel" (y da superfície)}.
	var w := Water.at(x, z)
	if w:
		var d := float(w.call("water_depth_at", x, z))
		if d > 0.25:
			var lvl := float(w.call("height_at", x, z))
			if w is WaterBody:
				var wb := w as WaterBody
				if wb.kind == WaterBody.POOL:
					return {}
				return _finish({"tipo": "rio" if wb.kind == WaterBody.RIVER else "lago", "fundo": d, "nivel": lvl}, x, z)
			return _finish({"tipo": "mar", "fundo": d, "nivel": lvl}, x, z)
	if costa == null or costa.in_handmade_slice(Vector3(x, 0, z)):
		return {}
	var data := costa.data
	var h := data.base_height(x, z)
	# lagos
	var pt := Vector2(x, z)
	for lake: Array in _lakes:
		if (lake[0] as Rect2).has_point(pt) and Geometry2D.is_point_in_polygon(pt, lake[1]):
			var lv: float = lake[2]
			return _finish({"tipo": "lago", "fundo": maxf(lv - h, 1.2), "nivel": lv}, x, z)
	# lagoas do campo (Wilds)
	if data.wilds:
		var pond := data.wilds.in_pond(x, z)
		if not pond.is_empty():
			var lv := float(pond["nivel"])
			return _finish({"tipo": "lago", "fundo": maxf(lv - h, 0.8), "nivel": lv}, x, z)
	# rios
	var k := Vector2i(int(floor(x / WorldData.CELL)), int(floor(z / WorldData.CELL)))
	var rivers: Array = data.meta.get("rios", [])
	for e: Array in _river_idx.get(k, []):
		var pts: Array = rivers[int(e[0])]["pts"]
		var a: Array = pts[int(e[1])]
		var b: Array = pts[int(e[1]) + 1]
		var pa := Vector2(float(a[0]), float(a[1]))
		var pb := Vector2(float(b[0]), float(b[1]))
		var q := Geometry2D.get_closest_point_to_segment(Vector2(x, z), pa, pb)
		var t := 0.0 if pa.distance_to(pb) < 0.01 else pa.distance_to(q) / pa.distance_to(pb)
		var hw := lerpf(float(a[3]), float(b[3]), t) * 0.5
		if q.distance_to(Vector2(x, z)) <= hw:
			var lv := maxf(lerpf(float(a[2]), float(b[2]), t), data.sea_level + 0.04) + 0.02
			var depth := maxf(lv - h, 0.6 + hw * 0.08)
			return _finish({"tipo": "rio", "fundo": depth, "nivel": lv, "largura": hw * 2.0}, x, z)
	# mar
	if h < data.sea_level - 0.25 or data.biome_at(x, z) == WorldData.OCEANO:
		return _finish({"tipo": "mar", "fundo": maxf(data.sea_level - h, 0.5), "nivel": data.sea_level}, x, z)
	return {}


static func _finish(r: Dictionary, x: float, z: float) -> Dictionary:
	var t := String(r["tipo"])
	if t == "mar" and float(r["fundo"]) >= float(rules().get("fundo_alto_mar", 12.0)):
		r["tipo"] = "alto_mar"
	elif (t == "mar" or t == "rio") and costa and not costa.in_handmade_slice(Vector3(x, 0, z)):
		# perto de mangue (até 60 m): água de mangue
		for off: Vector2 in [Vector2.ZERO, Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]:
			if costa.data.biome_at(x + off.x, z + off.y) == WorldData.MANGUE:
				r["tipo"] = "mangue"
				break
	return r


static func label(tipo: String) -> String:
	return {"mar": "mar", "alto_mar": "mar fundo", "mangue": "mangue", "rio": "rio", "lago": "lago"}.get(tipo, tipo)
