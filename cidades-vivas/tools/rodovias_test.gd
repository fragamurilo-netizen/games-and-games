extends Node
## Testa a Rodovia dos Tropeiros na malha final e percorre todos os perfis
## das rodovias, inclusive os dois lados das emendas e os acostamentos.
## godot --headless --path . -- --tool=rodovias_test

const SURFACES := preload("res://tools/estradas_test.gd")
const LATERAL := [-1.0, -0.7, -0.35, 0.0, 0.35, 0.7, 1.0]
var world := WorldData.new()
var heights := {}
var samples := 0
var covered := 0
var steep := 0
var tunnels := 0


func _ready() -> void:
	if not world.load_all():
		get_tree().quit(1)
		return
	var sections := 0
	for id in world._vias_offs.size():
		var cls := world._vias.decode_u8(world._vias_body + world._vias_offs[id])
		if cls not in [WorldData.RODOVIA, WorldData.RODOVIA_DUPLA] or world._no_road.has(id):
			continue
		sections += 1
		_check_road(world.road(id))
	var local := _check_tropeiros()
	print("rodovias_test: %d trechos, %d amostras, %d invasões de terreno, %d rampas excessivas, %d segmentos sob túnel. Malha dos Tropeiros: %s" % [
		sections, samples, covered, steep, tunnels, "OK" if local else "FALHOU"])
	world.wilds.data = null
	get_tree().quit(0 if local and covered == 0 and steep == 0 and samples > 0 else 1)


func _check_road(rd: Dictionary) -> void:
	var pts: PackedVector3Array = rd.pts
	var fl: PackedByteArray = rd.flags
	var hw: float = rd.hw
	var grade_limit := 0.10 if rd.cls == WorldData.RODOVIA else 0.08
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var length := Vector2(b.x - a.x, b.z - a.z).length()
		if absf(b.y - a.y) > grade_limit * length + 0.005:
			if steep < 6:
				print("Rampa excessiva em ", rd.id, " no segmento ", i)
			steep += 1
		if fl[i] & fl[i + 1] & WorldData.V_TUNNEL:
			tunnels += 1  # no interior do túnel o morro fica sobre a pista
			continue
		var t0: Vector3 = rd.start_dir if i == 0 and fl[i] & WorldData.V_SEAM else WorldCell._tangent(pts, i)
		var t1: Vector3 = rd.end_dir if i + 2 == pts.size() and fl[i + 1] & WorldData.V_SEAM else WorldCell._tangent(pts, i + 1)
		var steps := maxi(1, ceili(a.distance_to(b) / 2.5))
		for s in steps + 1:
			var frac := float(s) / steps
			var dir := t0.lerp(t1, frac).normalized()
			var p := a.lerp(b, frac)
			for side: float in LATERAL:
				var x := p.x - dir.z * hw * side
				var z := p.z + dir.x * hw * side
				var asphalt := p.y + 0.05 - absf(side) * 0.06
				var penetration := _ground(x, z) - asphalt
				samples += 1
				if penetration > 0.001:
					if covered < 6:
						print("Rodovia %d em (%.2f, %.2f), solo %.3f m acima da pista" % [rd.id, x, z, penetration])
					covered += 1


func _vertex(p: Vector2) -> float:
	if not heights.has(p):
		heights[p] = world.height(p.x, p.y)
	return heights[p]


func _ground(x: float, z: float) -> float:
	# Mesma triangulação da malha e da colisão, sem gerar prédios e vegetação
	# em todas as células ao longo das rodovias.
	var corner := Vector2(floorf(x / WorldCell.CELL), floorf(z / WorldCell.CELL)) * WorldCell.CELL
	var near_pa := Rect2(corner, Vector2.ONE * WorldCell.CELL).grow(80.0).intersects(world.pa_rect)
	var step := 2.5 if near_pa else 5.0
	var fx := x / step
	var fz := z / step
	var tx := fx - floorf(fx)
	var tz := fz - floorf(fz)
	var a := Vector2(floorf(fx), floorf(fz)) * step
	var b := _vertex(a + Vector2(step, 0))
	var c := _vertex(a + Vector2(0, step))
	if tx + tz <= 1.0:
		var h := _vertex(a)
		return h + (b - h) * tx + (c - h) * tz
	var h := _vertex(a + Vector2(step, step))
	return h + (c - h) * (1.0 - tx) + (b - h) * (1.0 - tz)


func _check_tropeiros() -> bool:
	# A emenda 330/331 cobria as quatro faixas nos últimos 20 m do 330.
	var key := CostaVerde.cell_of(Vector3(3048, 0, -18004))
	var veg := Vegetation.new()
	veg.load_defs()
	WorldCell.prepare_services(world)
	var cell := WorldCell.build(world, veg, key.x, key.y)
	var rd := world.road(330)
	if rd.cls != WorldData.RODOVIA_DUPLA:
		return false
	var pts: PackedVector3Array = rd.pts
	var dir := (pts[-1] - pts[-2]).normalized()
	for t: float in [0.25, 0.5, 0.75, 0.95]:
		var p := pts[-2].lerp(pts[-1], t)
		for side: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
			var point := Vector2(p.x - dir.z * side, p.z + dir.x * side)
			var surfaces := SURFACES._layers_at(cell.roads, point, true)
			if surfaces.is_empty() or surfaces.max() < cell.grid_h(point.x, point.y):
				print("Falha na malha dos Tropeiros em ", point)
				return false
	return true
