class_name RoadMarking
extends RefCounted
## Sinalização horizontal além das faixas (regras e textos em data/rua.json, "sinalizacao"):
## PARE no chão antes da linha de retenção, setas nas pistas de mais de uma faixa, vagas
## demarcadas, área de parada de ônibus com o texto pintado, lombada com faixas oblíquas
## amarelas e aviso na frente da escola, e zebrado amarelo e preto no nariz dos canteiros.
## Tudo com a tinta gasta do RoadSurface, que fura conforme a idade da rua.

const Y := 0.007
const ROWS := 7
const COLS := 5
const GLYPHS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".####", "#....", "#....", "#....", "#....", "#....", ".####"],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"G": [".####", "#....", "#....", "#..##", "#...#", "#...#", ".###."],
	"I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"N": ["#...#", "##..#", "##..#", "#.#.#", "#..##", "#..##", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
}


class DriverFrame:
	## Referencial de quem dirige: f para a frente, rr para a direita, a partir de um ponto.
	var o := Vector2.ZERO
	var f := Vector2(0, 1)
	var rr := Vector2(1, 0)

	func w(x: float, y: float, h := Y) -> Vector3:
		var p := o + rr * x + f * y
		return Vector3(p.x, h, p.y)


static func build(r: CityBuilder.Result) -> void:
	var cfg: Dictionary = DB.street.get("sinalizacao", {})
	var paint := MeshBatch.new()
	var solid := MeshBatch.new()
	var white := Color(0.93, 0.93, 0.89)
	var yellow := Color(0.96, 0.74, 0.13)
	var cross_w := CityBuilder.CROSS_W
	var pare := str(cfg.get("pare", "PARE"))
	var arrow_back := float(cfg.get("seta_antes", 10.0))
	for rd: RoadNet.Road in r.net.roads.values():
		var wear := 0.12 + 0.42 * RoadSurface.road_age(rd)
		var m_white := RoadSurface.paint_mat(white, wear)
		for sg in CityBuilder._segments(r.net, rd):
			var t0: float = sg["t0"]
			var t1: float = sg["t1"]
			for end_i in 2:
				var ii: int = sg["i0"] if end_i == 0 else sg["i1"]
				if ii < 0:
					continue
				var it: RoadNet.Inter = r.net.inters[ii]
				var t_edge := t0 if end_i == 0 else t1
				var sgn := 1.0 if end_i == 0 else -1.0
				var direction := -1 if end_i == 0 else 1
				var n_l := rd.fwd if direction > 0 else rd.back
				if n_l <= 0 or t1 - t0 < 16.0:
					continue
				var ts := t_edge + sgn * (0.6 + cross_w + 0.6)
				for li in n_l:
					var lat := rd.lane_offset(direction, li) * float(direction)
					# PARE antes da linha de retenção (o alto das letras fica do lado do cruzamento)
					if not it.lights and rd.axis in it.stop_axes and pare != "":
						var h := 1.6
						var fr := _frame(rd, ts - float(direction) * (0.2 + 0.8 + h), lat, direction)
						_text(paint, fr, pare, minf(rd.lw - 0.6, 2.8), h, m_white)
					# seta de seguir em frente nas pistas com mais de uma faixa no sentido
					if n_l >= 2 and t1 - t0 > arrow_back + 22.0:
						var fa := _frame(rd, ts - float(direction) * (arrow_back + 5.0), lat, direction)
						_arrow(paint, fa, m_white)
		_parking_ticks(r, rd, m_white, paint)
		_median_noses(r, rd, solid, cfg)
	_bus_boxes(r, cfg, paint, yellow, white)
	_school_zones(r, cfg, paint, solid, yellow, white)
	var pm := MeshInstance3D.new()
	pm.name = "sinalizacao_pintada"
	pm.mesh = paint.commit()
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.root.add_child(pm)
	if not solid.is_empty():
		var sm := MeshInstance3D.new()
		sm.name = "lombadas_canteiros"
		sm.mesh = solid.commit()
		r.root.add_child(sm)


static func _frame(rd: RoadNet.Road, t: float, lat: float, direction: int) -> DriverFrame:
	var d := rd.dir()
	var fr := DriverFrame.new()
	fr.o = CityBuilder._road_pt(rd, t, lat)
	fr.f = d * float(direction)
	fr.rr = Vector2(-fr.f.y, fr.f.x)
	return fr


static func _rect(b: MeshBatch, fr: DriverFrame, x0: float, x1: float, y0: float, y1: float, mat: Material, h := Y) -> void:
	b.quad(fr.w(x0, y0, h), fr.w(x1, y0, h), fr.w(x1, y1, h), fr.w(x0, y1, h), Vector3.UP, mat)


static func _text(b: MeshBatch, fr: DriverFrame, txt: String, width: float, height: float, mat: Material, h := Y) -> void:
	## Letras de estêncil alongadas (como as da rua), centradas no ponto do referencial; a linha
	## de base fica em y = 0 e o alto das letras em y = height.
	var chars := txt.to_upper()
	var n := chars.length()
	if n == 0:
		return
	var gap := 1.0
	var total_cols := n * COLS + (n - 1) * gap
	var cw := width / total_cols
	var ch := height / ROWS
	var x := -width * 0.5
	for i in n:
		var c := chars[i]
		var accent := ""
		if c in ["Ô", "Ó", "Ò", "Õ"]:
			accent = c
			c = "O"
		elif c in ["Á", "Â", "Ã", "À"]:
			c = "A"
		elif c in ["É", "Ê"]:
			c = "E"
		elif c in ["Í"]:
			c = "I"
		elif c in ["Ú"]:
			c = "U"
		elif c in ["Ç"]:
			c = "C"
		var rows: Array = GLYPHS.get(c, [])
		for row in rows.size():
			var line: String = rows[row]
			var y1 := height - row * ch
			var y0 := y1 - ch
			var col := 0
			while col < COLS:
				if line[col] != "#":
					col += 1
					continue
				var start := col
				while col < COLS and line[col] == "#":
					col += 1
				_rect(b, fr, x + start * cw, x + col * cw, y0, y1, mat, h)
		if accent == "Ô":
			# circunflexo: duas perninhas acima da letra
			var top := height + ch * 0.4
			_rect(b, fr, x + 1.0 * cw, x + 2.2 * cw, top, top + ch * 0.8, mat, h)
			_rect(b, fr, x + 2.8 * cw, x + 4.0 * cw, top, top + ch * 0.8, mat, h)
			_rect(b, fr, x + 2.0 * cw, x + 3.0 * cw, top + ch * 0.6, top + ch * 1.3, mat, h)
		x += (COLS + gap) * cw


static func _arrow(b: MeshBatch, fr: DriverFrame, mat: Material) -> void:
	## Seta alongada de seguir em frente: haste de 3,4 m e ponta de 1,6 m.
	_rect(b, fr, -0.08, 0.08, 0.0, 3.4, mat)
	b.tri(fr.w(-0.32, 3.4), fr.w(0.32, 3.4), fr.w(0.0, 5.0), Vector3.UP, mat)


static func _parking_ticks(r: CityBuilder.Result, rd: RoadNet.Road, mat: Material, b: MeshBatch) -> void:
	## Vagas demarcadas: tracinho entre uma vaga e outra no estacionamento junto ao meio-fio.
	if rd.park <= 0.0:
		return
	var spacing := float(r.def.get("estacionamento", {}).get("vaga", 6.0))
	var d := rd.dir()
	var right := Vector2(-d.y, d.x)
	var done := {}
	for slot: Dictionary in r.parking:
		if str(slot["road"]) != rd.id:
			continue
		var p3: Vector3 = slot["pos"]
		var p := Vector2(p3.x, p3.z)
		var t := rd.t_of(p)
		var side := signf((p - rd.a).dot(right))
		for tt: float in [t - spacing * 0.5, t + spacing * 0.5]:
			var key := "%d|%d" % [roundi(tt * 10.0), int(side)]
			if done.has(key):
				continue
			done[key] = true
			var la := (rd.half - rd.park) * side
			var lb := (rd.half - 0.45) * side
			var q := [CityBuilder._road_pt(rd, tt - 0.05, la), CityBuilder._road_pt(rd, tt + 0.05, la), CityBuilder._road_pt(rd, tt + 0.05, lb), CityBuilder._road_pt(rd, tt - 0.05, lb)]
			b.quad(Vector3(q[0].x, Y, q[0].y), Vector3(q[1].x, Y, q[1].y), Vector3(q[2].x, Y, q[2].y), Vector3(q[3].x, Y, q[3].y), Vector3.UP, mat)


static func _road_at(r: CityBuilder.Result, p: Vector2) -> RoadNet.Road:
	for rd: RoadNet.Road in r.net.roads.values():
		if r.net.road_rect(rd).has_point(p):
			return rd
	return null


static func _bus_boxes(r: CityBuilder.Result, cfg: Dictionary, b: MeshBatch, yellow: Color, white: Color) -> void:
	## Área de parada de ônibus: retângulo amarelo tracejado junto ao meio-fio e o texto no meio.
	var txt := str(cfg.get("onibus", "ÔNIBUS"))
	var length := float(cfg.get("onibus_comprimento", 13.0))
	for stop: Dictionary in r.bus_stops:
		var c3: Vector3 = stop["curb"]
		var s3: Vector3 = stop["pos"]
		# o ponto "curb" fica perto do meio-fio, às vezes ainda na calçada: sonda um pouco além
		var c := Vector2(c3.x, c3.z) + (Vector2(c3.x, c3.z) - Vector2(s3.x, s3.z)).normalized() * 1.2
		var rd := _road_at(r, c)
		if rd == null:
			continue
		var d := rd.dir()
		var right := Vector2(-d.y, d.x)
		var side := signf((c - rd.a).dot(right))
		var direction := 1 if side > 0.0 else -1
		if (rd.fwd if direction > 0 else rd.back) <= 0:
			continue
		var wear := 0.1 + 0.35 * RoadSurface.road_age(rd)
		var m_y := RoadSurface.paint_mat(yellow, wear)
		var m_w := RoadSurface.paint_mat(white, wear)
		var width := maxf(rd.park, rd.lw) - 0.15
		var t := rd.t_of(c)
		var outer := rd.half - 0.42
		var inner := outer - width
		var lat_c := (outer + inner) * 0.5 * side
		var fr := _frame(rd, t - float(direction) * length * 0.5, lat_c, direction)
		var hw := width * 0.5
		# lados curtos cheios, lados compridos tracejados
		_rect(b, fr, -hw, hw, 0.0, 0.15, m_y)
		_rect(b, fr, -hw, hw, length - 0.15, length, m_y)
		var y := 0.0
		while y < length:
			var y1 := minf(y + 1.0, length)
			_rect(b, fr, -hw, -hw + 0.12, y, y1, m_y)
			_rect(b, fr, hw - 0.12, hw, y, y1, m_y)
			y += 2.0
		var tf := _frame(rd, t - float(direction) * 1.2, lat_c, direction)
		_text(b, tf, txt, width - 0.5, 2.4, m_w)


static func _school_zones(r: CityBuilder.Result, cfg: Dictionary, paint: MeshBatch, solid: MeshBatch, yellow: Color, white: Color) -> void:
	## Lombada na frente da escola (faixas oblíquas amarelas) e o aviso pintado nos dois sentidos.
	var lc: Dictionary = cfg.get("lombada", {})
	var tags: Array = lc.get("perto_de", ["escola"])
	var txt := str(lc.get("texto", "ESCOLA"))
	var length := float(lc.get("comprimento", 3.7))
	var height := float(lc.get("altura", 0.08))
	var m_asph := Mats.surface(str(lc.get("piso", "asfalto")))
	for bld: Building in r.buildings:
		var hit := false
		for tg in tags:
			if tg in bld.tags:
				hit = true
		if not hit:
			continue
		var e := Vector2(bld.entrance_world.x, bld.entrance_world.z)
		var best: RoadNet.Road = null
		var best_d := 1e9
		for rd: RoadNet.Road in r.net.roads.values():
			if rd.median > 0.0:
				continue
			var t := rd.t_of(e)
			if t < 0.0 or t > rd.a.distance_to(rd.b):
				continue
			var dist := absf((e - rd.a).dot(Vector2(-rd.dir().y, rd.dir().x)))
			if dist < best_d:
				best_d = dist
				best = rd
		if best == null or best_d > best.half + best.sidewalk + 3.0:
			continue
		var rd := best
		var te := rd.t_of(e)
		var seg_ok := false
		for sg in CityBuilder._segments(r.net, rd):
			if te > float(sg["t0"]) + 12.0 and te < float(sg["t1"]) - 12.0:
				seg_ok = true
		if not seg_ok:
			continue
		var wear := 0.08 + 0.3 * RoadSurface.road_age(rd)
		var m_y := RoadSurface.paint_mat(yellow, wear)
		var m_w := RoadSurface.paint_mat(white, wear)
		_hump(solid, paint, rd, te, length, height, m_asph, m_y)
		r.humps.append({"road": rd.id, "t": te})
		for direction: int in [1, -1]:
			var n_l := rd.fwd if direction > 0 else rd.back
			for li in n_l:
				var lat := rd.lane_offset(direction, li) * float(direction)
				var fr := _frame(rd, te - float(direction) * (length * 0.5 + 4.0 + 1.6), lat, direction)
				_text(paint, fr, txt, minf(rd.lw - 0.5, 2.8), 1.6, m_w)


static func _hump(solid: MeshBatch, paint: MeshBatch, rd: RoadNet.Road, tc: float, length: float, height: float, m_asph: Material, m_paint: Material) -> void:
	## Lombada tipo II (perfil senoidal) de meio-fio a meio-fio, deixando a sarjeta livre.
	var lo := -rd.half + 0.4
	var hi := rd.half - 0.4
	var n := 10
	var prof: Array = []
	for i in n + 1:
		var s := float(i) / n
		prof.append([tc - length * 0.5 + length * s, height * sin(PI * s)])
	var d := rd.dir()
	var up_of := func(i: int) -> Vector3:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, n)
		var slope := (float(prof[i1][1]) - float(prof[i0][1])) / (float(prof[i1][0]) - float(prof[i0][0]))
		return (Vector3.UP - Vector3(d.x, 0, d.y) * slope).normalized()
	var pt := func(t: float, lat: float, y: float) -> Vector3:
		var q := CityBuilder._road_pt(rd, t, lat)
		return Vector3(q.x, y, q.y)
	for i in n:
		var ta: float = prof[i][0]
		var tb: float = prof[i + 1][0]
		var ya: float = prof[i][1]
		var yb: float = prof[i + 1][1]
		var nn: Vector3 = (up_of.call(i) + up_of.call(i + 1)).normalized()
		solid.quad(pt.call(ta, lo, ya), pt.call(tb, lo, yb), pt.call(tb, hi, yb), pt.call(ta, hi, ya), nn, m_asph)
		# pontas do lado da sarjeta
		for lat: float in [lo, hi]:
			var side_n := Vector3(-d.y, 0, d.x) * signf(lat)
			solid.quad(pt.call(ta, lat, 0.0), pt.call(tb, lat, 0.0), pt.call(tb, lat, yb), pt.call(ta, lat, ya), side_n, m_asph)
	# faixas oblíquas a 45°, seguindo o perfil
	var stripe := 0.45
	var pitch := 1.1
	var x := lo - length
	while x < hi:
		for i in n:
			var ta: float = prof[i][0]
			var tb: float = prof[i + 1][0]
			var sa := ta - (tc - length * 0.5)
			var sb := tb - (tc - length * 0.5)
			var a0 := clampf(x + sa, lo, hi)
			var a1 := clampf(x + sa + stripe, lo, hi)
			var b0 := clampf(x + sb, lo, hi)
			var b1 := clampf(x + sb + stripe, lo, hi)
			if a1 - a0 < 0.01 and b1 - b0 < 0.01:
				continue
			var ya: float = float(prof[i][1]) + 0.004
			var yb: float = float(prof[i + 1][1]) + 0.004
			paint.quad(pt.call(ta, a0, ya), pt.call(ta, a1, ya), pt.call(tb, b1, yb), pt.call(tb, b0, yb), Vector3.UP, m_paint)
		x += pitch


static func _median_noses(r: CityBuilder.Result, rd: RoadNet.Road, solid: MeshBatch, cfg: Dictionary) -> void:
	## Nariz do canteiro central pintado com faixas amarelas e pretas (frente e começo das laterais).
	if rd.median <= 0.0:
		return
	var m_y := Mats.surface({"p": "meio_fio_pintado", "a": str(cfg.get("canteiro_amarelo", "#d9a521")), "r": 0.6})
	var m_k := Mats.surface({"p": "meio_fio_pintado", "a": str(cfg.get("canteiro_preto", "#1b1b1a")), "r": 0.6})
	var d := rd.dir()
	var right := Vector2(-d.y, d.x)
	var hw := rd.median * 0.5
	var hgt := 0.2
	var cross_w := CityBuilder.CROSS_W
	for sg in CityBuilder._segments(r.net, rd):
		var t0: float = sg["t0"]
		var t1: float = sg["t1"]
		var ma := t0 + (cross_w + 1.6 if int(sg["i0"]) >= 0 else 0.0)
		var mb := t1 - (cross_w + 1.6 if int(sg["i1"]) >= 0 else 0.0)
		if mb - ma <= 2.0:
			continue
		for end_i in 2:
			if int(sg["i0" if end_i == 0 else "i1"]) < 0:
				continue
			var tn := ma if end_i == 0 else mb
			var out := -1.0 if end_i == 0 else 1.0     # para onde a ponta olha, ao longo de d
			var face_n := Vector3(d.x, 0, d.y) * out
			# frente: faixas diagonais de 25 cm, alternando amarelo e preto
			var k := 0
			var x := -hw - hgt
			while x < hw:
				var x0 := clampf(x, -hw, hw)
				var x1 := clampf(x + 0.25, -hw, hw)
				var x0t := clampf(x + hgt, -hw, hw)
				var x1t := clampf(x + 0.25 + hgt, -hw, hw)
				var off := 0.004 * out
				var pa := CityBuilder._road_pt(rd, tn + off, x0)
				var pb := CityBuilder._road_pt(rd, tn + off, x1)
				var pc := CityBuilder._road_pt(rd, tn + off, x1t)
				var pd := CityBuilder._road_pt(rd, tn + off, x0t)
				if x1 - x0 > 0.005 or x1t - x0t > 0.005:
					solid.quad(Vector3(pa.x, 0.0, pa.y), Vector3(pb.x, 0.0, pb.y), Vector3(pc.x, hgt, pc.y), Vector3(pd.x, hgt, pd.y), face_n, m_y if k % 2 == 0 else m_k)
				k += 1
				x += 0.25
			# laterais: dois metros de faixas a partir do nariz
			for side: float in [-1.0, 1.0]:
				var side_n := Vector3(right.x, 0, right.y) * side
				var lat := (hw + 0.004) * side
				for j in 8:
					var ta := tn - out * 0.25 * j
					var tb := tn - out * 0.25 * (j + 1)
					var qa := CityBuilder._road_pt(rd, ta, lat)
					var qb := CityBuilder._road_pt(rd, tb, lat)
					var qc := CityBuilder._road_pt(rd, tb - out * hgt * 0.0, lat)
					solid.quad(Vector3(qa.x, 0.0, qa.y), Vector3(qb.x, 0.0, qb.y), Vector3(qc.x, hgt, qc.y), Vector3(qa.x, hgt, qa.y), side_n, m_y if j % 2 == 0 else m_k)
