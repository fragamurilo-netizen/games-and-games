class_name StreetGraph
extends RefCounted
## Grafo das vias geradas de um pedaço do estado (várias células em volta do jogador). Serve para
## quem anda a pé (calçada do lado direito de quem caminha) e para os carros (faixa da direita,
## mão brasileira). As pontas das vias que se cruzam caem no mesmo nó porque o gerador grava o
## ponto do cruzamento nas duas (bandeira V_JUNCTION); o encaixe é por grade de 1,5 m.

const SNAP := 1.5
const BUCKET := 32.0
## Classes por onde carro anda (rua, avenida, rodovia, rodovia dupla, estrada de terra, vicinal).
const CAR_CLASSES := [0, 1, 3, 4, 5, 8]
## Classes por onde gente anda (sem rodovia, ferrovia nem pista de avião).
const FOOT_CLASSES := [0, 1, 2, 5, 8, 9]
const SPEED := {0: 11.0, 1: 15.0, 3: 21.0, 4: 24.0, 5: 8.5, 8: 9.5}

var astar := AStar2D.new()
var foot := AStar2D.new()
var pos := PackedVector3Array()          # posição (com altura) de cada nó
var edge_cls: Dictionary = {}            # Vector2i(menor, maior) -> classe
var edge_hw: Dictionary = {}             # Vector2i(menor, maior) -> meia largura
var _key: Dictionary = {}                # Vector2i encaixado -> nó
var _bucket: Dictionary = {}             # Vector2i do balde -> PackedInt32Array de nós
var car_nodes := PackedInt32Array()      # nós que têm pelo menos uma ligação de carro
var car_len := 0.0
var bounds := Rect2()


func build(data: WorldData, c0: Vector2i, c1: Vector2i, exclude: Rect2) -> void:
	bounds = Rect2(Vector2(c0) * WorldData.CELL, Vector2(c1 - c0 + Vector2i.ONE) * WorldData.CELL)
	var grow := bounds.grow(40.0)
	var seen: Dictionary = {}
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for rd: Dictionary in data.roads_in_cell(cx, cz):
				var id := int(rd["id"])
				if seen.has(id):
					continue
				seen[id] = true
				var cls := int(rd["cls"])
				if not (cls in CAR_CLASSES or cls in FOOT_CLASSES):
					continue
				var pts: PackedVector3Array = rd["pts"]
				var fl: PackedByteArray = rd["flags"]
				var prev := -1
				for i in pts.size():
					var p := pts[i]
					var inside := grow.has_point(Vector2(p.x, p.z)) and not exclude.has_point(Vector2(p.x, p.z))
					if not inside or (int(fl[i]) & WorldData.V_TUNNEL) != 0:
						prev = -1
						continue
					var n := _node(p)
					if prev >= 0 and prev != n:
						_link(prev, n, cls, float(rd["hw"]))
					prev = n
	for k: Vector2i in edge_cls:
		var cls: int = edge_cls[k]
		if cls in CAR_CLASSES:
			car_len += pos[k.x].distance_to(pos[k.y])
	var has_car: Dictionary = {}
	for k: Vector2i in edge_cls:
		if int(edge_cls[k]) in CAR_CLASSES:
			has_car[k.x] = true
			has_car[k.y] = true
	for n in has_car:
		car_nodes.append(int(n))


func _node(p: Vector3) -> int:
	var k := Vector2i(roundi(p.x / SNAP), roundi(p.z / SNAP))
	if _key.has(k):
		return _key[k]
	var n := pos.size()
	pos.append(p)
	_key[k] = n
	astar.add_point(n, Vector2(p.x, p.z))
	foot.add_point(n, Vector2(p.x, p.z))
	var b := Vector2i(floori(p.x / BUCKET), floori(p.z / BUCKET))
	if not _bucket.has(b):
		_bucket[b] = PackedInt32Array()
	(_bucket[b] as PackedInt32Array).append(n)
	return n


func _link(a: int, b: int, cls: int, hw: float) -> void:
	var k := Vector2i(mini(a, b), maxi(a, b))
	if edge_cls.has(k) and int(edge_cls[k]) in CAR_CLASSES:
		return
	edge_cls[k] = cls
	edge_hw[k] = hw
	if cls in CAR_CLASSES:
		astar.connect_points(a, b)
	if cls in FOOT_CLASSES:
		foot.connect_points(a, b)


func cls_of(a: int, b: int) -> int:
	return int(edge_cls.get(Vector2i(mini(a, b), maxi(a, b)), -1))


func hw_of(a: int, b: int) -> float:
	return float(edge_hw.get(Vector2i(mini(a, b), maxi(a, b)), 3.0))


func nearest(p: Vector3, for_car := false, max_r := 160.0) -> int:
	var best := -1
	var bd := max_r * max_r
	var b0 := Vector2i(floori((p.x - max_r) / BUCKET), floori((p.z - max_r) / BUCKET))
	var b1 := Vector2i(floori((p.x + max_r) / BUCKET), floori((p.z + max_r) / BUCKET))
	for bz in range(b0.y, b1.y + 1):
		for bx in range(b0.x, b1.x + 1):
			var arr: Variant = _bucket.get(Vector2i(bx, bz))
			if arr == null:
				continue
			for n: int in arr:
				var g: AStar2D = astar if for_car else foot
				if g.get_point_connections(n).is_empty():
					continue
				var d := Vector2(pos[n].x - p.x, pos[n].z - p.z).length_squared()
				if d < bd:
					bd = d
					best = n
	return best


func walk_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	## Caminho a pé pela calçada da direita. Se não houver ligação, vai reto.
	var out := PackedVector3Array()
	var a := nearest(from)
	var b := nearest(to)
	if a < 0 or b < 0:
		out.append(to)
		return out
	var ids := foot.get_id_path(a, b)
	if ids.is_empty():
		out.append(to)
		return out
	for i in ids.size():
		var n: int = ids[i]
		var p := pos[n]
		var dir: Vector3
		if i + 1 < ids.size():
			dir = pos[ids[i + 1]] - p
		elif i > 0:
			dir = p - pos[ids[i - 1]]
		else:
			dir = to - p
		dir.y = 0.0
		var off := 0.0
		if i + 1 < ids.size():
			off = _side(n, ids[i + 1])
		elif i > 0:
			off = _side(ids[i - 1], n)
		if dir.length() > 0.01:
			var r := Vector3(-dir.z, 0, dir.x).normalized()
			p += r * off
		out.append(p)
	out.append(to)
	return out


func _side(a: int, b: int) -> float:
	var cls := cls_of(a, b)
	if cls == 2 or cls == 9:
		return 0.0                     # viela e passarela: anda no meio
	if cls == 5 or cls == 8:
		return hw_of(a, b) + 0.6       # estrada de terra: no acostamento
	return hw_of(a, b) + 1.3           # calçada


func lane_offset(a: int, b: int) -> float:
	var cls := cls_of(a, b)
	var hw := hw_of(a, b)
	match cls:
		1:
			return hw * 0.42           # avenida: faixa da direita do lado de cá do canteiro
		4:
			return hw * 0.45
		_:
			return hw * 0.48


func car_neighbors(n: int) -> PackedInt64Array:
	return astar.get_point_connections(n)


func random_car_edge(rng: RandomNumberGenerator, near: Vector3, r0: float, r1: float) -> Vector2i:
	## Uma aresta de carro a uma distância entre r0 e r1 de "near" (para nascer fora da vista).
	if car_nodes.is_empty():
		return Vector2i(-1, -1)
	for tries in 40:
		var n: int = car_nodes[rng.randi() % car_nodes.size()]
		var d := Vector2(pos[n].x - near.x, pos[n].z - near.z).length()
		if d < r0 or d > r1:
			continue
		var nb := astar.get_point_connections(n)
		if nb.is_empty():
			continue
		return Vector2i(n, nb[rng.randi() % nb.size()])
	return Vector2i(-1, -1)
