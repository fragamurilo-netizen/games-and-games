extends Node
## Teste das ruas do mapa gerado: monta umas 80 células espalhadas pelo mapa e confere, para cada
## via que passa por elas, que
## - o eixo da via tem asfalto (ou terra, trilho...) em toda a parte que fica dentro da célula,
##   mesmo quando a via começa em outra célula (antes só a célula do primeiro ponto montava a via);
## - o chão não aparece por cima do leito nas ruas da cidade;
## - a calçada não entra no leito de outra via (quadradinhos de calçada no meio do cruzamento).
## Uso: godot --headless --path . -- --tool=estradas_test

const PASSO := 4.0
const MARGEM := 3.0
const BALDE := 8.0
const ALVO := 80


func _ready() -> void:
	var d := WorldData.new()
	if not d.load_all():
		push_error("estradas_test: mundo não carregou")
		get_tree().quit(1)
		return
	var veg := Vegetation.new()
	veg.load_defs()
	WorldCell.prepare_services(d)
	var n: int = d._vias_offs.size()
	var cells := {}
	var stride := maxi(1, int(n / float(ALVO / 2)))
	var id := 0
	while id < n and cells.size() < ALVO:
		var pts: PackedVector3Array = d.road(id)["pts"]
		if pts.size() >= 2:
			for p: Vector3 in [pts[0], pts[pts.size() - 1]]:
				cells[Vector2i(int(floor(p.x / WorldCell.CELL)), int(floor(p.z / WorldCell.CELL)))] = true
		id += stride
	# Os pontos fixos de antes (viela de Ribeira, canteiro do Centro Velho) eram do mapa antigo e
	# mudam a cada nova geração. Agora o teste pega os cruzamentos da própria geração: no meio de
	# cada cruzamento de rua ou avenida tem de haver leito e nenhum pedaço de calçada.
	var cruz_ok := 0
	var cruz_ruins: Array[String] = []
	var layers := {}
	var amostras := 0
	var sem_leito := 0
	var chao_por_cima := 0
	var calcada_no_leito := 0
	var tris_calcada := 0
	var exemplos: Array[String] = []
	var t0 := Time.get_ticks_msec()
	var t_build := 0
	var tris_vias := 0
	var pontas := 0
	var soltas := 0
	for k: Vector2i in cells:
		var tb := Time.get_ticks_usec()
		var c := WorldCell.build(d, veg, k.x, k.y)
		t_build += Time.get_ticks_usec() - tb
		var g := c.roads
		tris_vias += g.idx.size() / 3
		var vistos := 0
		for rd: Dictionary in d.roads_in_cell(k.x, k.y):
			var rc := int(rd["cls"])
			if vistos >= 4 or not (rc == WorldData.RUA or rc == WorldData.AVENIDA):
				continue
			var jp: PackedVector3Array = rd["pts"]
			var jf: PackedByteArray = rd["flags"]
			for i in jp.size():
				if (jf[i] & WorldData.V_JUNCTION) == 0 or (jf[i] & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
					continue
				var q := Vector2(jp[i].x, jp[i].z)
				if not Rect2(c.ox + 12, c.oz + 12, WorldCell.CELL - 24, WorldCell.CELL - 24).has_point(q):
					continue
				var ls := _layers_at(g, q)
				vistos += 1
				if ls.is_empty() or ls.has(20):
					if cruz_ruins.size() < 6:
						cruz_ruins.append("cruzamento em %.0f, %.0f com camadas %s" % [q.x, q.y, str(ls)])
					layers[q] = ls
				else:
					cruz_ok += 1
				break
		# triângulos do leito (classe < 20) num balde de BALDE metros
		var grid := {}
		for t in range(0, g.idx.size(), 3):
			var cls := g.uv2[g.idx[t]].x
			if cls >= 20.0:
				continue
			var a := g.v[g.idx[t]]
			var b := g.v[g.idx[t + 1]]
			var e := g.v[g.idx[t + 2]]
			var lo := Vector2(minf(a.x, minf(b.x, e.x)), minf(a.z, minf(b.z, e.z)))
			var hi := Vector2(maxf(a.x, maxf(b.x, e.x)), maxf(a.z, maxf(b.z, e.z)))
			for bz in range(int(floor(lo.y / BALDE)), int(floor(hi.y / BALDE)) + 1):
				for bx in range(int(floor(lo.x / BALDE)), int(floor(hi.x / BALDE)) + 1):
					var kk := Vector2i(bx, bz)
					if not grid.has(kk):
						grid[kk] = []
					(grid[kk] as Array).append(t)
		var cell_rect := Rect2(c.ox + MARGEM, c.oz + MARGEM, WorldCell.CELL - 2 * MARGEM, WorldCell.CELL - 2 * MARGEM)
		for rd: Dictionary in d.roads_in_cell(k.x, k.y):
			var cls := int(rd["cls"])
			var pts: PackedVector3Array = rd["pts"]
			var fl: PackedByteArray = rd["flags"]
			var cidade := cls == WorldData.RUA or cls == WorldData.AVENIDA or cls == WorldData.VIELA
			for i in pts.size() - 1:
				if ((fl[i] | fl[i + 1]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
					continue
				var L := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length()
				var s := 0.0
				while s < L:
					var p := pts[i].lerp(pts[i + 1], s / maxf(L, 0.001))
					s += PASSO
					if not cell_rect.has_point(Vector2(p.x, p.z)):
						continue
					amostras += 1
					var h := _height_at(g, grid, p.x, p.z)
					# Uma viela recortada na borda da célula pode terminar no asfalto
					# cuja linha central, dona da malha, fica na célula vizinha.
					if cls == WorldData.VIELA and (is_nan(h) or c._ground(p.x, p.z) > h + 0.02):
						var adjacent := _adjacent_height(d, veg, k, p)
						if not is_nan(adjacent) and (is_nan(h) or adjacent > h):
							h = adjacent
					if is_nan(h):
						sem_leito += 1
						if exemplos.size() < 8:
							exemplos.append("sem leito: via %d (classe %d) em %.0f, %.0f" % [int(rd["id"]), cls, p.x, p.z])
					elif cidade and c._ground(p.x, p.z) > h + 0.02:
						chao_por_cima += 1
						if exemplos.size() < 8:
							exemplos.append("chão por cima: via %d em %.0f, %.0f (%.2f m)" % [int(rd["id"]), p.x, p.z, c._ground(p.x, p.z) - h])
		# pontas de rua da cidade dentro da célula que não chegam em nenhuma outra via
		var cr: Array = c._cell_roads
		for rd: Dictionary in cr:
			var rc := int(rd["cls"])
			if not (rc == WorldData.RUA or rc == WorldData.AVENIDA or rc == WorldData.VIELA):
				continue
			var rp: PackedVector3Array = rd["pts"]
			var rf: PackedByteArray = rd["flags"]
			for ei in 2:
				var ix := 0 if ei == 0 else rp.size() - 1
				var e := rp[ix]
				if not cell_rect.has_point(Vector2(e.x, e.z)) or (rf[ix] & 15) != 0:
					continue
				var touch := false
				for o: Dictionary in cr:
					if o == rd:
						continue
					var op: PackedVector3Array = o["pts"]
					for j in op.size() - 1:
						var q := Geometry2D.get_closest_point_to_segment(Vector2(e.x, e.z), Vector2(op[j].x, op[j].z), Vector2(op[j + 1].x, op[j + 1].z))
						if q.distance_to(Vector2(e.x, e.z)) < 0.6:
							touch = true
							break
					if touch:
						break
				pontas += 1
				if not touch:
					soltas += 1
					if OS.get_environment("CV_PONTAS") != "" and soltas % 9 == 1:
						var dmin := INF
						for o: Dictionary in cr:
							if o == rd:
								continue
							var op2: PackedVector3Array = o["pts"]
							for j in op2.size() - 1:
								dmin = minf(dmin, Geometry2D.get_closest_point_to_segment(Vector2(e.x, e.z), Vector2(op2[j].x, op2[j].z), Vector2(op2[j + 1].x, op2[j + 1].z)).distance_to(Vector2(e.x, e.z)))
						print("    ponta solta em %.0f, %.0f (classe %d, via mais perto a %.1f m)" % [e.x, e.z, rc, dmin])
		# calçada (classe 20) com o meio dentro do leito de outra via
		for t in range(0, g.idx.size(), 3):
			if g.uv2[g.idx[t]].x != 20.0:
				continue
			var m := (g.v[g.idx[t]] + g.v[g.idx[t + 1]] + g.v[g.idx[t + 2]]) / 3.0
			if absf(g.n[g.idx[t]].y) < 0.9:
				continue
			tris_calcada += 1
			var h := _height_at(g, grid, m.x, m.z)
			if not is_nan(h) and absf(h - m.y) < 0.6:
				calcada_no_leito += 1
	var ms := Time.get_ticks_msec() - t0
	print("estradas_test: %d células em %d ms (montar: %.0f ms/célula), %d pontos no eixo das vias, %d triângulos de calçada" % [cells.size(), ms, t_build / 1000.0 / maxf(cells.size(), 1), amostras, tris_calcada])
	print("  sem leito: %d (%.2f%%)   chão por cima do asfalto: %d   calçada dentro do leito: %d" % [sem_leito, 100.0 * sem_leito / maxf(amostras, 1), chao_por_cima, calcada_no_leito])
	print("  pontas de rua soltas (sem chegar em outra via): %d de %d" % [soltas, pontas])
	print("  triângulos das vias: %d (%.0f por célula)" % [tris_vias, tris_vias / maxf(cells.size(), 1)])
	for e in exemplos:
		print("  ", e)
	var ok := sem_leito <= amostras / 500 and chao_por_cima <= amostras / 500 and calcada_no_leito <= tris_calcada / 50
	print("  cruzamentos conferidos: %d bons, %d com buraco ou calçada no meio" % [cruz_ok, layers.size()])
	for e in cruz_ruins:
		print("  ", e)
	if cruz_ok == 0 or layers.size() > maxi(1, (cruz_ok + layers.size()) / 50):
		ok = false
	d.wilds.data = null
	print("estradas_test: ", "OK" if ok else "FALHOU")
	get_tree().quit(0 if ok else 1)


static func _layers_at(g: GeoBuf, p: Vector2, height := false) -> Array:
	var hits := []
	for t in range(0, g.idx.size(), 3):
		var cls := int(g.uv2[g.idx[t]].x)
		if cls > 20 or (height and cls == 20):
			continue
		var a := g.v[g.idx[t]]
		var b := g.v[g.idx[t + 1]]
		var e := g.v[g.idx[t + 2]]
		var bc := _bary(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(e.x, e.z))
		if bc.x >= 0.0 and bc.y >= 0.0 and bc.z >= 0.0:
			hits.append(a.y * bc.x + b.y * bc.y + e.y * bc.z if height else cls)
	return hits


static func _adjacent_height(d: WorldData, veg: Vegetation, key: Vector2i, p: Vector3) -> float:
	var best := NAN
	var point := Vector2(p.x, p.z)
	for x in range(key.x - 1, key.x + 2):
		for z in range(key.y - 1, key.y + 2):
			var rect := Rect2(x * WorldCell.CELL, z * WorldCell.CELL, WorldCell.CELL, WorldCell.CELL)
			if Vector2i(x, z) == key or not rect.grow(14.0).has_point(point):
				continue
			var neighbor := WorldCell.build(d, veg, x, z)
			for y in _layers_at(neighbor.roads, point, true):
				if is_nan(best) or y > best:
					best = y
	return best


static func _height_at(g: GeoBuf, grid: Dictionary, x: float, z: float) -> float:
	var kk := Vector2i(int(floor(x / BALDE)), int(floor(z / BALDE)))
	if not grid.has(kk):
		return NAN
	var best := NAN
	var p := Vector2(x, z)
	for t: int in grid[kk]:
		var a := g.v[g.idx[t]]
		var b := g.v[g.idx[t + 1]]
		var e := g.v[g.idx[t + 2]]
		var bc := _bary(p, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(e.x, e.z))
		if bc.x < -0.001 or bc.y < -0.001 or bc.z < -0.001:
			continue
		var y := a.y * bc.x + b.y * bc.y + e.y * bc.z
		if is_nan(best) or y > best:
			best = y
	return best


static func _bary(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := p - a
	var den := v0.x * v1.y - v1.x * v0.y
	if absf(den) < 1e-8:
		return Vector3(-1, -1, -1)
	var v := (v2.x * v1.y - v1.x * v2.y) / den
	var w := (v0.x * v2.y - v2.x * v0.y) / den
	return Vector3(1.0 - v - w, v, w)
