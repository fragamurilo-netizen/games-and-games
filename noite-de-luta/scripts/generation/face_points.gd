class_name FacePoints
extends RefCounted
## Os 60 pontos do rosto numa foto, dentro do jogo e sem rede: cascata de árvores de regressão
## (Kazemi e Sullivan, 2014), treinada em tools/modelagem/treinar_pontos.py com o MediaPipe como
## professor. Começa da caixa do FaceFinder. Depois leva os pontos "de frente" (regressão
## linear), para as proporções não dependerem do giro da cabeça.
##
## Índices dos 60 pontos: ver POINTS em tools/modelagem/medir.py (malha de 478 do MediaPipe).

const DATA := "res://data/modelagem/pontos.bin"
const COUNT := 60
## Posições na lista de 60 (as mesmas de medir.P).
const I := {10: 0, 297: 1, 284: 2, 389: 3, 454: 4, 361: 5, 397: 6, 379: 7, 400: 8, 152: 9, 176: 10, 150: 11,
	172: 12, 132: 13, 234: 14, 162: 15, 54: 16, 67: 17, 70: 18, 63: 19, 105: 20, 66: 21, 107: 22, 336: 23,
	296: 24, 334: 25, 293: 26, 300: 27, 33: 28, 160: 29, 158: 30, 133: 31, 153: 32, 144: 33, 362: 34, 385: 35,
	387: 36, 263: 37, 373: 38, 380: 39, 468: 40, 473: 41, 168: 42, 6: 43, 4: 44, 2: 45, 64: 46, 294: 47,
	98: 48, 327: 49, 61: 50, 291: 51, 0: 52, 13: 53, 14: 54, 17: 55, 37: 56, 267: 57, 84: 58, 314: 59}

static var _k := 0
static var _levels := 0
static var _trees := 0
static var _depth := 0
static var _pool := 0
static var _work := 1.0
static var _mean := PackedFloat32Array()
static var _basis := PackedFloat32Array()
static var _box := PackedFloat32Array()
static var _front_w := PackedFloat32Array()
static var _front_b := PackedFloat32Array()
static var _anchor: Array[PackedInt32Array] = []
static var _offset: Array[PackedFloat32Array] = []
static var _split_u: Array[PackedInt32Array] = []
static var _split_v: Array[PackedInt32Array] = []
static var _split_t: Array[PackedFloat32Array] = []
static var _leaves: Array[PackedFloat32Array] = []


static func ready() -> bool:
	if _mean.is_empty():
		var file := FileAccess.open(DATA, FileAccess.READ)
		if file == null or file.get_buffer(4).get_string_from_ascii() != "CPP1":
			return false
		var b := file.get_buffer(file.get_length() - 4)
		var at := 0
		var n := b.decode_u32(at)
		_k = b.decode_u32(at + 4)
		_levels = b.decode_u32(at + 8)
		_trees = b.decode_u32(at + 12)
		_depth = b.decode_u32(at + 16)
		_pool = b.decode_u32(at + 20)
		_work = b.decode_float(at + 24)
		at += 28
		if n != COUNT:
			return false
		_mean = b.slice(at, at + COUNT * 8).to_float32_array()
		at += COUNT * 8
		_basis = b.slice(at, at + COUNT * 2 * _k * 4).to_float32_array()
		at += COUNT * 2 * _k * 4
		_box = b.slice(at, at + 24).to_float32_array()
		at += 24
		_front_w = b.slice(at, at + COUNT * 2 * COUNT * 2 * 4).to_float32_array()
		at += COUNT * 2 * COUNT * 2 * 4
		_front_b = b.slice(at, at + COUNT * 2 * 4).to_float32_array()
		at += COUNT * 2 * 4
		var nodes := (1 << _depth) - 1
		var leaves := 1 << _depth
		for lvl in _levels:
			var anchor := PackedInt32Array()
			var offset := PackedFloat32Array()
			anchor.resize(_pool)
			offset.resize(_pool * 2)
			for p in _pool:
				anchor[p] = b[at]
				offset[p * 2] = b.decode_float(at + 1)
				offset[p * 2 + 1] = b.decode_float(at + 5)
				at += 9
			var su := PackedInt32Array()
			var sv := PackedInt32Array()
			var st := PackedFloat32Array()
			var lv := PackedFloat32Array()
			su.resize(_trees * nodes)
			sv.resize(_trees * nodes)
			st.resize(_trees * nodes)
			lv.resize(_trees * leaves * _k)
			for t in _trees:
				for j in nodes:
					su[t * nodes + j] = b.decode_u16(at)
					sv[t * nodes + j] = b.decode_u16(at + 2)
					st[t * nodes + j] = b.decode_float(at + 4)
					at += 8
				for j in leaves * _k:
					lv[t * leaves * _k + j] = b.decode_half(at)
					at += 2
			_anchor.append(anchor)
			_offset.append(offset)
			_split_u.append(su)
			_split_v.append(sv)
			_split_t.append(st)
			_leaves.append(lv)
	return not _mean.is_empty()


## Os 60 pontos (pixels da foto) a partir da caixa de um rosto do FaceFinder.
## Três começos levemente diferentes; a mediana de cada ponto tira um começo ruim.
static func fit(img: Image, face: Rect2) -> PackedVector2Array:
	if img == null or img.is_empty() or not ready():
		return PackedVector2Array()
	var center := face.get_center() + Vector2(_box[0], _box[1]) * face.size.x
	var scale := _box[2] * face.size.x
	# Recorte em volta do rosto, reduzido até o rosto ter o tamanho do treino.
	var k := _work / scale
	var half := scale * 3.2
	var region := Rect2i(Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if region.size.x < 8 or region.size.y < 8:
		return PackedVector2Array()
	var crop := img.get_region(region)
	if crop.is_compressed():
		crop.decompress()
	crop.convert(Image.FORMAT_RGB8)
	var cw := maxi(8, roundi(region.size.x * k))
	var ch := maxi(8, roundi(region.size.y * k))
	crop.resize(cw, ch, Image.INTERPOLATE_BILINEAR)
	var kx := float(cw) / region.size.x
	var ky := float(ch) / region.size.y
	var gray := FaceFinder.gray_of(crop)
	var c := (center - Vector2(region.position)) * Vector2(kx, ky)
	var s := scale * kx
	var runs: Array[PackedVector2Array] = []
	for jitter: Vector3 in [Vector3.ZERO, Vector3(0.03, -0.02, 0.04), Vector3(-0.03, 0.02, -0.04)]:
		runs.append(_run(gray, cw, ch, c + Vector2(jitter.x, jitter.y) * s, s * exp(jitter.z)))
	var out := PackedVector2Array()
	out.resize(COUNT)
	for p in COUNT:
		var xs: Array[float] = [runs[0][p].x, runs[1][p].x, runs[2][p].x]
		var ys: Array[float] = [runs[0][p].y, runs[1][p].y, runs[2][p].y]
		xs.sort()
		ys.sort()
		out[p] = Vector2(xs[1] / kx, ys[1] / ky) + Vector2(region.position)
	return out


static func _run(gray: PackedByteArray, w: int, h: int, c: Vector2, s: float) -> PackedVector2Array:
	var cur := PackedVector2Array()
	cur.resize(COUNT)
	for p in COUNT:
		cur[p] = c + Vector2(_mean[p * 2], _mean[p * 2 + 1]) * s
	var nodes := (1 << _depth) - 1
	var leaves := 1 << _depth
	var feat := PackedFloat32Array()
	feat.resize(_pool)
	var delta := PackedFloat32Array()
	for lvl in _levels:
		var sim := _similarity(cur)
		var a := sim.x
		var bq := sim.y
		var anchor := _anchor[lvl]
		var offset := _offset[lvl]
		for p in _pool:
			var q := cur[anchor[p]]
			var dx := offset[p * 2]
			var dy := offset[p * 2 + 1]
			var x := clampi(roundi(q.x + a * dx - bq * dy), 0, w - 1)
			var y := clampi(roundi(q.y + bq * dx + a * dy), 0, h - 1)
			feat[p] = gray[y * w + x]
		delta.resize(0)
		delta.resize(_k)
		var su := _split_u[lvl]
		var sv := _split_v[lvl]
		var st := _split_t[lvl]
		var lv := _leaves[lvl]
		for t in _trees:
			var j := 0
			var base := t * nodes
			for d in _depth:
				var n := base + (1 << d) - 1 + j
				j = 2 * j + (0 if feat[su[n]] - feat[sv[n]] > st[n] else 1)
			var leaf := (t * leaves + j) * _k
			for m in _k:
				delta[m] += lv[leaf + m]
		for p in COUNT:
			var sx := 0.0
			var sy := 0.0
			var row := p * 2 * _k
			for m in _k:
				sx += _basis[row + m] * delta[m]
				sy += _basis[row + _k + m] * delta[m]
			cur[p] += Vector2(a * sx - bq * sy, bq * sx + a * sy)
	return cur


## Rotação e escala (a, b) da forma média para a forma atual, por mínimos quadrados.
static func _similarity(cur: PackedVector2Array) -> Vector2:
	var mc := Vector2.ZERO
	var cc := Vector2.ZERO
	for p in COUNT:
		mc += Vector2(_mean[p * 2], _mean[p * 2 + 1])
		cc += cur[p]
	mc /= COUNT
	cc /= COUNT
	var norm := 0.0
	var pa := 0.0
	var qa := 0.0
	for p in COUNT:
		var m := Vector2(_mean[p * 2], _mean[p * 2 + 1]) - mc
		var d := cur[p] - cc
		norm += m.length_squared()
		pa += m.dot(d)
		qa += m.x * d.y - m.y * d.x
	return Vector2(pa / norm, qa / norm)


## Os pontos sem posição, escala e rolagem (linha das pupilas na horizontal).
static func normalized(pts: PackedVector2Array) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var s := 0.0
	for p in pts:
		s += (p - c).length_squared()
	s = sqrt(s / pts.size())
	var ang := (pts[I[473]] - pts[I[468]]).angle()
	var out := PackedVector2Array()
	for p in pts:
		out.append(((p - c) / maxf(s, 0.0001)).rotated(-ang))
	return out


## Os mesmos pontos como se a cabeça estivesse de frente para a câmera.
static func frontal(pts: PackedVector2Array) -> PackedVector2Array:
	if not ready() or pts.size() != COUNT:
		return pts
	var x := normalized(pts)
	var out := PackedVector2Array()
	out.resize(COUNT)
	var n := COUNT * 2
	for j in n:
		var v := _front_b[j]
		for i in n:
			v += (x[i / 2].x if i % 2 == 0 else x[i / 2].y) * _front_w[i * n + j]
		if j % 2 == 0:
			out[j / 2].x = v
		else:
			out[j / 2].y = v
	return out


## Giro aproximado da cabeça (−1 a 1): o nariz fora do meio entre os dois lados do rosto.
static func turn(pts: PackedVector2Array) -> float:
	var left := pts[I[234]]
	var right := pts[I[454]]
	var tip := pts[I[4]]
	var span := right.x - left.x
	if absf(span) < 0.001:
		return 0.0
	return clampf(((tip.x - left.x) / span - 0.5) * 2.0, -1.0, 1.0)


## Proporções do rosto (as mesmas de medir.ratios), pela largura nas maçãs.
static func ratios(pts: PackedVector2Array) -> Dictionary:
	var axis := (pts[I[473]] - pts[I[468]]).normalized()
	if axis.x < 0:
		axis = -axis
	var down := Vector2(-axis.y, axis.x)
	if down.y < 0:
		down = -down
	var hz := func(a: int, b: int) -> float: return absf((pts[I[b]] - pts[I[a]]).dot(axis))
	var vt := func(a: int, b: int) -> float: return (pts[I[b]] - pts[I[a]]).dot(down)
	var mid := func(a: int, b: int) -> Vector2: return (pts[I[a]] + pts[I[b]]) * 0.5
	var fw: float = maxf(0.0001, hz.call(234, 454))
	var pupils: Vector2 = mid.call(468, 473)
	var mouth: Vector2 = mid.call(61, 291)
	var eye_l: float = hz.call(33, 133)
	var eye_r: float = hz.call(362, 263)
	var eye := maxf(0.0001, (eye_l + eye_r) * 0.5)
	var brow: Vector2 = mid.call(105, 334)
	return {
		"altura": vt.call(10, 152) / fw,
		"temporas": hz.call(162, 389) / fw,
		"testa": hz.call(54, 284) / fw,
		"mandibula": hz.call(172, 397) / fw,
		"queixo_largura": hz.call(176, 400) / fw,
		"queixo": (pts[I[152]] - pts[I[17]]).dot(down) / fw,
		"olhos_dist": hz.call(468, 473) / fw,
		"olhos_canto": hz.call(133, 362) / fw,
		"olho": eye / fw,
		"abertura": (float(vt.call(160, 144)) + vt.call(158, 153) + vt.call(385, 380) + vt.call(387, 373)) * 0.25 / eye,
		"inclinacao": ((pts[I[133]] - pts[I[33]]).dot(down) + (pts[I[362]] - pts[I[263]]).dot(down)) * 0.5 / fw,
		"nariz": hz.call(64, 294) / fw,
		"narinas": hz.call(98, 327) / fw,
		"nariz_altura": (pts[I[2]] - pupils).dot(down) / fw,
		"boca": hz.call(61, 291) / fw,
		"boca_altura": (mouth - pts[I[2]]).dot(down) / fw,
		"labio_sup": vt.call(0, 13) / fw,
		"labio_inf": vt.call(14, 17) / fw,
		"sobrancelha": (pupils - brow).dot(down) / fw,
		"sobrancelha_vao": hz.call(107, 336) / fw,
		"testa_altura": (brow - pts[I[10]]).dot(down) / fw,
		"mandibula_baixa": hz.call(150, 379) / fw,
	}
