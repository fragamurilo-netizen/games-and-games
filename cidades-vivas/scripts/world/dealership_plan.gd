class_name DealershipPlan
extends RefCounted
## Em que terreno vazio de avenida fica cada concessionária. O mapa é refeito a cada bake, então
## a procura acontece ao abrir o jogo e dá sempre o mesmo resultado para o mesmo mapa: o lote tem
## de caber inteiro, sem prédio, praça, água nem outra rua em cima, e quase plano.
## O lote escolhido vira uma área do mapa ("concessionaria"), para nada nascer dentro dele.

const AREA := "concessionaria"
const STEP := 14.0          ## metros entre as tentativas ao longo da avenida

## [{loja, nome, x, z, w, d, rot, y, y_rua, rua}] na ordem de `lojas`; frente = +Z local, para a rua
var lots: Array = []
var ms := 0

static var _shared: DealershipPlan = null
static var _shared_for: WorldData = null

var _data: WorldData
var _cfg: Dictionary
var _roads := {}            ## Vector2i -> vias da célula
var _blds := {}


static func of(data: WorldData) -> DealershipPlan:
	if _shared == null or _shared_for != data:
		_shared = DealershipPlan.new()
		_shared_for = data
		_shared._run(data)
	return _shared


func lot(store: String) -> Dictionary:
	for l: Dictionary in lots:
		if l["loja"] == store:
			return l
	return {}


func _run(data: WorldData) -> void:
	var t0 := Time.get_ticks_msec()
	_data = data
	_cfg = CarCatalog.cfg()["terreno"]
	var stores: Array = CarCatalog.cfg()["lojas"]
	var w := float(_cfg["frente"])
	var d := float(_cfg["fundo"])
	# avenidas da mais perto do centro para a mais longe: a primeira que servir fica com a loja
	var avenues: Array = []
	for id in data._vias_offs.size():
		var at := data._vias_body + data._vias_offs[id]
		if data._vias.decode_u8(at) == WorldData.AVENIDA and not data._no_road.has(id):
			avenues.append([Vector2(data._vias.decode_float(at + 6), data._vias.decode_float(at + 10)).length(), id])
	avenues.sort()
	var gap := float(_cfg["distancia"])
	var found: Array = []
	for row: Array in avenues:
		if lots.size() >= stores.size():
			break
		var here: Array = []
		_along(data.road(row[1]), w, d, here)
		here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["nota"] < b["nota"])
		for c: Dictionary in here:
			if not _take(c, stores, gap):
				found.append(c)
	# mapa pequeno: aceita lojas mais juntas antes de desistir
	while lots.size() < stores.size() and gap > 60.0:
		gap *= 0.6
		for c: Dictionary in found:
			_take(c, stores, gap)
	for l: Dictionary in lots:
		data.add_area(AREA, l["x"], l["z"], l["w"], l["d"], l["rot"], data.district_at(l["x"], l["z"]))
		# a grade do terreno tem passo de 5 m: a folga garante o piso plano até a borda do pátio
		data.level_ground(l["x"], l["z"], float(l["w"]) + 7.0, float(l["d"]) + 7.0, l["rot"], l["y"])
	_roads.clear()
	_blds.clear()
	ms = Time.get_ticks_msec() - t0


func _take(c: Dictionary, stores: Array, gap: float) -> bool:
	if lots.size() >= stores.size() or lots.any(func(l: Dictionary) -> bool: return Vector2(l["x"] - c["x"], l["z"] - c["z"]).length() < gap):
		return false
	var s: Dictionary = stores[lots.size()]
	c["loja"] = String(s["id"])
	c["nome"] = String(s["nome"])
	lots.append(c)
	return true


func _along(rd: Dictionary, w: float, d: float, out: Array) -> void:
	var pts: PackedVector3Array = rd["pts"]
	var fl: PackedByteArray = rd["flags"]
	var off := float(rd["hw"]) + float(WorldData.SIDEWALK[rd["cls"]]) + float(_cfg["folga"]) + d * 0.5
	var next := w * 0.5
	var arc := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var seg := Vector2(b.x - a.x, b.z - a.z)
		var len := seg.length()
		while next < arc + len and len > 0.1:
			var t := (next - arc) / len
			next += STEP
			if (int(fl[i]) | int(fl[i + 1])) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL):
				continue
			var p := a.lerp(b, t)
			var dir := seg / len
			for side: float in [1.0, -1.0]:
				var n := Vector2(-dir.y, dir.x) * side
				var c := Vector2(p.x, p.z) + n * off
				var got := _lot_at(c, -n, w, d, p.y, int(rd["id"]))
				if not got.is_empty():
					got["rua"] = String(rd["name"])
					out.append(got)
		arc += len


func _lot_at(c: Vector2, front: Vector2, w: float, d: float, road_y: float, road_id: int) -> Dictionary:
	# barato primeiro: bioma e bandeiras no centro
	if _data.is_water(c.x, c.y) or (_data.flags_at(c.x, c.y) & WorldData.F_URB) == 0 or _data.pa_rect.grow(90.0).has_point(c):
		return {}
	var side := Vector2(front.y, -front.x)
	var lo := INF
	var hi := -INF
	for j in 4:
		for i in 5:
			var q := c + side * lerpf(-0.5, 0.5, i / 4.0) * w + front * lerpf(-0.5, 0.5, j / 3.0) * d
			if _data.is_water(q.x, q.y) or _data.biome_at(q.x, q.y) == WorldData.AREIA:
				return {}
			var hh := _data.base_height(q.x, q.y)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
			if hi - lo > float(_cfg["desnivel"]):
				return {}
	var y := (hi + lo) * 0.5
	if absf(y - road_y) > 0.7:
		return {}
	var margin := float(_cfg["folga"])
	var reach := Vector2(w, d).length() * 0.5
	var c0 := Vector2i(floori((c.x - reach - 40.0) / WorldData.CELL), floori((c.y - reach - 40.0) / WorldData.CELL))
	var c1 := Vector2i(floori((c.x + reach + 40.0) / WorldData.CELL), floori((c.y + reach + 40.0) / WorldData.CELL))
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cz)
			if not _blds.has(key):
				_blds[key] = _data.buildings_in_cell(cx, cz)
				_roads[key] = _data.roads_in_cell(cx, cz)
			for b: Dictionary in _blds[key]:
				var bw := float(b["w"])
				var bd := float(b["d"])
				var at := Vector2(b["x"], b["z"])
				if at.distance_to(c) < reach + Vector2(bw, bd).length() * 0.5 + margin and _overlap(c, side, front, w, d, at, float(b["rot"]), bw, bd, margin):
					return {}
			for a: Dictionary in _data.areas_in_cell(cx, cz):
				var at := Vector2(a["x"], a["z"])
				if _overlap(c, side, front, w, d, at, float(a["rot"]), float(a["w"]), float(a["d"]), margin):
					return {}
			for rd: Dictionary in _roads[key]:
				if _road_hits(rd, c, side, front, w, d, road_id):
					return {}
	var info := _data.district_info(c.x, c.y)
	# na mesma avenida, o mais plano e mais perto do centro
	var score := c.length() * 0.001 + (hi - lo) * 0.8 + maxf(road_y - y, 0.0) * 2.0 + maxf(y - road_y, 0.0) + (0.0 if not info.is_empty() else 3.0)
	return {"x": c.x, "z": c.y, "w": w, "d": d, "rot": atan2(front.x, front.y), "y": y, "y_rua": road_y, "nota": score}


static func _overlap(c: Vector2, side: Vector2, front: Vector2, w: float, d: float, at: Vector2, rot: float, bw: float, bd: float, margin: float) -> bool:
	## Dois retângulos girados se tocam? (eixos separadores)
	var bx := Vector2(cos(rot), -sin(rot))
	var bz := Vector2(sin(rot), cos(rot))
	var off := at - c
	for ax: Vector2 in [side, front, bx, bz]:
		var ra := absf(ax.dot(side)) * w * 0.5 + absf(ax.dot(front)) * d * 0.5
		var rb := absf(ax.dot(bx)) * bw * 0.5 + absf(ax.dot(bz)) * bd * 0.5
		if absf(ax.dot(off)) > ra + rb + margin:
			return false
	return true


func _road_hits(rd: Dictionary, c: Vector2, side: Vector2, front: Vector2, w: float, d: float, own: int) -> bool:
	var pts: PackedVector3Array = rd["pts"]
	var pad := float(rd["hw"]) + float(WorldData.SIDEWALK[rd["cls"]]) + (0.6 if int(rd["id"]) == own else 1.0)
	var hw := w * 0.5 + pad
	var hd := d * 0.5 + pad
	for i in pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z) - c
		var b := Vector2(pts[i + 1].x, pts[i + 1].z) - c
		var la := Vector2(a.dot(side), a.dot(front))
		var lb := Vector2(b.dot(side), b.dot(front))
		if minf(la.x, lb.x) > hw or maxf(la.x, lb.x) < -hw or minf(la.y, lb.y) > hd or maxf(la.y, lb.y) < -hd:
			continue
		var steps := maxi(1, ceili(la.distance_to(lb) / 3.0))
		for k in steps + 1:
			var q := la.lerp(lb, float(k) / steps)
			if absf(q.x) < hw and absf(q.y) < hd:
				return true
	return false
