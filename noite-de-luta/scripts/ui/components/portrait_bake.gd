class_name PortraitBake
extends RefCounted
## Transforma os comandos de desenho gravados de um retrato (PortraitView em modo de coleta) em
## poucas listas de triângulos, na mesma thread que monta o retrato (1.75).
##
## Antes a thread principal repetia de 1.500 a 4.000 comandos por retrato novo: os fios de cabelo,
## de barba e de sobrancelha são polilinhas, e o Godot monta a malha de cada polilinha na hora em
## que ela é desenhada. Eram de 15 a 40 ms por retrato no computador (várias vezes isso no celular)
## e dois retratos por quadro: a lista engasgava enquanto os retratos chegavam. Aqui sai a mesma
## malha, com a mesma conta do Godot 4.7 (`RendererCanvasCull::canvas_item_add_polyline`,
## `_add_line` e `_add_ellipse`, com a borda antisserrilhada de 1,25 e a largura compensada), e a
## thread principal só entrega os lotes prontos. O que não dá para juntar (texto, triângulos com
## textura e linhas finas de um pixel) segue como comando, na mesma ordem.

## Largura da borda antisserrilhada do Godot (`FEATHER_SIZE`).
const FEATHER := 1.25
## Pontos por lote (os índices cabem em 16 bits).
const MAX_VERTS := 60000
const ELLIPSE_SEGMENTS := 64

var _idx := PackedInt32Array()
var _pts := PackedVector2Array()
var _cols := PackedColorArray()
var _out: Array = []


## Os comandos de uma camada (formato de `PortraitView._rec`) em lotes `[7, índices, pontos, cores]`.
static func bake(cmds: Array) -> Array:
	var b := PortraitBake.new()
	for c: Array in cmds:
		match int(c[0]):
			0:
				if float(c[4]) >= 0.0:
					b._line(c[1], c[2], c[3], float(c[4]), bool(c[5]))
				else:
					b._keep(c)
			1:
				if float(c[3]) >= 0.0:
					b._polyline(c[1], PackedColorArray([c[2]]), float(c[3]), bool(c[4]))
				else:
					b._keep(c)
			2:
				if float(c[3]) >= 0.0:
					b._polyline(c[1], c[2], float(c[3]), bool(c[4]))
				else:
					b._keep(c)
			3:
				b._ellipse(c[1], float(c[2]), c[3])
			4:
				if float(c[7]) >= 0.0:
					b._arc(c[1], float(c[2]), float(c[3]), float(c[4]), int(c[5]), c[6], float(c[7]), bool(c[8]))
				else:
					b._keep(c)
			5:
				b._polygon(c[1], c[2])
			6:
				if c[4] == null:
					b._polygon(c[1], PackedColorArray([c[2]]))
				else:
					b._keep(c)
			7:
				b._tris(c[1], c[2], c[3])
			_:
				b._keep(c)
	b._flush()
	return b._out


## Quantos comandos e pontos saíram (para as sondas).
static func stats(cmds: Array) -> Vector2i:
	var n := 0
	for c: Array in cmds:
		if int(c[0]) == 7:
			n += (c[2] as PackedVector2Array).size()
	return Vector2i(cmds.size(), n)


func _keep(c: Array) -> void:
	_flush()
	_out.append(c)


func _flush() -> void:
	if _pts.is_empty():
		return
	_out.append([7, _idx, _pts, _cols])
	_idx = PackedInt32Array()
	_pts = PackedVector2Array()
	_cols = PackedColorArray()


func _room(n: int) -> int:
	if _pts.size() + n > MAX_VERTS:
		_flush()
	return _pts.size()


## Faixa de triângulos (`PRIMITIVE_TRIANGLE_STRIP`) de `n` pontos a partir de `base`.
func _strip(base: int, n: int) -> void:
	for i in n - 2:
		_idx.append(base + i)
		_idx.append(base + i + 1)
		_idx.append(base + i + 2)


## Quadrilátero do Godot (`CommandPrimitive` de 4 pontos): dois triângulos em leque.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var base := _room(4)
	_pts.append(a)
	_pts.append(b)
	_pts.append(c)
	_pts.append(d)
	_cols.append(ca)
	_cols.append(cb)
	_cols.append(cc)
	_cols.append(cd)
	_idx.append(base)
	_idx.append(base + 1)
	_idx.append(base + 2)
	_idx.append(base)
	_idx.append(base + 2)
	_idx.append(base + 3)


static func _compensated(w: float) -> float:
	if w > 0.0:
		if w <= FEATHER * 2.0 + 0.00001:
			return w * 0.5
		elif w <= FEATHER * 4.0 + 0.00001:
			return remap(w, FEATHER * 2.0, FEATHER * 4.0, w * 0.5, w - FEATHER * 0.5)
		return w - FEATHER * 0.5
	return w


func _line(from: Vector2, to: Vector2, col: Color, w: float, aa: bool) -> void:
	var diff := from - to
	var dir := diff.orthogonal().normalized()
	if aa:
		w = _compensated(w)
	var t := dir * w * 0.5
	var bl := from + t
	var br := from - t
	var el := to + t
	var er := to - t
	_quad(bl, br, er, el, col, col, col, col)
	if not aa:
		return
	var bs := FEATHER
	if 0.0 <= w and w < 1.0:
		bs *= w
	var dir2 := diff.normalized()
	var border := dir * bs
	var border2 := dir2 * bs
	var tr := Color(col, 0.0)
	_quad(bl, bl + border, el + border, el, col, tr, tr, col)
	_quad(br, br - border, er - border, er, col, tr, tr, col)
	_quad(bl, bl + border2, br + border2, br, col, tr, tr, col)
	_quad(el, el - border2, er - border2, er, col, tr, tr, col)
	_quad(bl, bl + border2, bl + border + border2, bl + border, col, tr, tr, tr)
	_quad(br, br + border2, br - border + border2, br - border, col, tr, tr, tr)
	_quad(el, el - border2, el + border - border2, el + border, col, tr, tr, tr)
	_quad(er, er - border2, er - border - border2, er - border, col, tr, tr, tr)


static func _seg_dir(p: PackedVector2Array, i: int, prev: Vector2) -> Vector2:
	if i == p.size() - 1:
		return prev
	var d := (p[i + 1] - p[i]).normalized()
	if d.is_zero_approx():
		return prev
	return d


static func _edge_offset(seg: Vector2, prev: Vector2) -> Vector2:
	var bisector := (prev * seg.length() - seg * prev.length()).normalized()
	var length := 1.0
	var angle := atan2(bisector.cross(prev), bisector.dot(prev))
	var s := sin(angle)
	if not is_zero_approx(s) and not seg.is_equal_approx(prev):
		length = clampf(1.0 / s, -3.0, 3.0)
	else:
		bisector = seg.orthogonal()
	if bisector.is_zero_approx():
		bisector = seg.orthogonal()
	return bisector * length


func _polyline(p: PackedVector2Array, pc: PackedColorArray, w: float, aa: bool) -> void:
	var n := p.size()
	if n < 2:
		return
	if aa:
		w = _compensated(w)
	if w < 0.0:
		return
	var loop := p[0].is_equal_approx(p[n - 1])
	var first := Vector2.ZERO
	for i in range(1, n):
		first = (p[i] - p[i - 1]).normalized()
		if not first.is_zero_approx():
			break
	var last := Vector2.ZERO
	for i in range(n - 1, 0, -1):
		last = (p[i] - p[i - 1]).normalized()
		if not last.is_zero_approx():
			break
	var count := n * 2
	var col := Color(1, 1, 1, 1)
	var col2 := Color(1, 1, 1, 0)
	var ncol := pc.size()
	if not aa:
		var base := _room(count)
		var prev := Vector2.ZERO
		for i in n:
			var seg := _seg_dir(p, i, prev)
			if i == 0 and loop:
				prev = last
			elif i == n - 1 and loop:
				prev = first
			var off: Vector2
			if i == 0 and not loop:
				off = first.orthogonal()
			elif i == n - 1 and not loop:
				off = last.orthogonal()
			else:
				off = _edge_offset(seg, prev)
			var e := off * (w * 0.5)
			_pts.append(p[i] + e)
			_pts.append(p[i] - e)
			if i < ncol:
				col = pc[i]
			_cols.append(col)
			_cols.append(col)
			prev = seg
		_strip(base, count)
		return
	var bs := FEATHER
	if w < 1.0:
		bs *= w
	var extra := 0 if loop else 4
	var extra_side := 0 if loop else 5
	# As três faixas do Godot (o miolo, a borda de um lado e a do outro), na mesma ordem.
	var mp := PackedVector2Array()
	var mc := PackedColorArray()
	var lp := PackedVector2Array()
	var lc := PackedColorArray()
	var rp := PackedVector2Array()
	var rc := PackedColorArray()
	mp.resize(count + extra)
	mc.resize(count + extra)
	lp.resize(count + extra_side)
	lc.resize(count + extra_side)
	rp.resize(count + extra_side)
	rc.resize(count + extra_side)
	var prev := Vector2.ZERO
	for i in n:
		var is_first := i == 0
		var is_last := i == n - 1
		var seg := _seg_dir(p, i, prev)
		if is_first and loop:
			prev = last
		elif is_last and loop:
			prev = first
		var off: Vector2
		if is_first and not loop:
			off = first.orthogonal()
		elif is_last and not loop:
			off = last.orthogonal()
		else:
			off = _edge_offset(seg, prev)
		var e := off * (w * 0.5)
		var border := off * bs
		var pos := p[i]
		var j := i * 2 + (0 if loop else 2)
		mp[j] = pos + e
		mp[j + 1] = pos - e
		lp[j] = pos + e
		lp[j + 1] = pos + e + border
		rp[j] = pos - e
		rp[j + 1] = pos - e - border
		if i < ncol:
			col = pc[i]
			col2 = Color(col.r, col.g, col.b, 0.0)
		mc[j] = col
		mc[j + 1] = col
		lc[j] = col
		lc[j + 1] = col2
		rc[j] = col
		rc[j + 1] = col2
		if is_first and not loop:
			var bb := -seg * bs
			mp[0] = pos + e + bb
			mp[1] = pos - e + bb
			mc[0] = col2
			mc[1] = col2
			lp[0] = pos + e + bb
			lp[1] = pos + e + bb + border
			lc[0] = col2
			lc[1] = col2
			rp[0] = pos - e + bb
			rp[1] = pos - e + bb - border
			rc[0] = col2
			rc[1] = col2
		if is_last and not loop:
			var eb := prev * bs
			var k := count + 2
			mp[k] = pos + e + eb
			mp[k + 1] = pos - e + eb
			mc[k] = col2
			mc[k + 1] = col2
			lp[k] = pos + e
			lp[k + 1] = pos + e + eb + border
			lp[k + 2] = pos + e + eb
			lc[k] = col
			lc[k + 1] = col2
			lc[k + 2] = col2
			rp[k] = pos - e
			rp[k + 1] = pos - e + eb - border
			rp[k + 2] = pos - e + eb
			rc[k] = col
			rc[k + 1] = col2
			rc[k + 2] = col2
		prev = seg
	for strip: Array in [[mp, mc], [lp, lc], [rp, rc]]:
		var sp: PackedVector2Array = strip[0]
		var base := _room(sp.size())
		_pts.append_array(sp)
		_cols.append_array(strip[1])
		_strip(base, sp.size())


func _arc(c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float, aa: bool) -> void:
	if n < 2:
		return
	var pts := PackedVector2Array()
	pts.resize(n)
	var delta := clampf(a1 - a0, -TAU, TAU)
	for i in n:
		var th := (float(i) / (n - 1.0)) * delta + a0
		pts[i] = c + Vector2(r * cos(th), r * sin(th))
	_polyline(pts, PackedColorArray([col]), w, aa)


## `draw_circle` cheio com antisserrilhado (`canvas_item_add_ellipse`).
func _ellipse(pos: Vector2, radius: float, col: Color) -> void:
	var major := maxf(0.0, radius - FEATHER * 0.25)
	var minor := major
	var step := TAU / ELLIPSE_SEGMENTS
	var base := _room(ELLIPSE_SEGMENTS + 2)
	for i in ELLIPSE_SEGMENTS + 1:
		var a := i * step
		_pts.append(pos + Vector2(cos(a) * major, sin(a) * minor))
		_cols.append(col)
	_pts.append(pos)
	_cols.append(col)
	for i in ELLIPSE_SEGMENTS:
		_idx.append(base + ELLIPSE_SEGMENTS + 1)
		_idx.append(base + i)
		_idx.append(base + i + 1)
	var bs := FEATHER
	var axis := maxf(major, minor) * 2.0
	if 0.0 <= axis and axis < 1.0:
		bs *= axis * 0.5
	var tr := Color(col, 0.0)
	var count := 2 * ELLIPSE_SEGMENTS + 2
	base = _room(count)
	for i in ELLIPSE_SEGMENTS + 1:
		var a := i * step
		var cs := cos(a)
		var sn := sin(a)
		_pts.append(pos + Vector2(cs * major, sn * minor))
		_pts.append(pos + Vector2(cs * (major + bs), sn * (minor + bs)))
		_cols.append(col)
		_cols.append(tr)
	_strip(base, count)


func _polygon(p: PackedVector2Array, pc: PackedColorArray) -> void:
	if p.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(p)
	if tri.is_empty():
		return
	_tris(tri, p, pc)


func _tris(idx: PackedInt32Array, p: PackedVector2Array, pc: PackedColorArray) -> void:
	var n := p.size()
	if n == 0:
		return
	if n > MAX_VERTS:
		_keep([7, idx, p, pc])
		return
	var base := _room(n)
	_pts.append_array(p)
	if pc.size() == n:
		_cols.append_array(pc)
	else:
		var c := pc[0] if pc.size() > 0 else Color(1, 1, 1, 1)
		for i in n:
			_cols.append(c)
	if idx.is_empty():
		for i in n - n % 3:
			_idx.append(base + i)
	else:
		for k in idx:
			_idx.append(base + k)
