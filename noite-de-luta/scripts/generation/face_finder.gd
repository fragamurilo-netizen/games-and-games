class_name FaceFinder
extends RefCounted
## Acha rostos numa foto, sem rede e sem bibliotecas: o detector de Viola-Jones (2001) com o
## classificador frontal de Rainer Lienhart que acompanha o OpenCV (licença Intel de código
## aberto, em data/modelagem/LICENCA_haarcascade.txt). A conta é a mesma de
## tools/modelagem/haar.py, conferida contra o OpenCV.
##
## Só rostos de frente ou quase: é o que serve para medir proporções.

const DATA := "res://data/modelagem/rosto_haar.json"
## A foto é reduzida para este lado maior antes da busca.
const WORK := 256
const SCALE_STEP := 1.1
const MIN_NEIGHBORS := 3

static var _w := 20
static var _h := 20
static var _stage_thr := PackedFloat32Array()
static var _stage_end := PackedInt32Array()
## Por classificador fraco: traço, limiar, valor à esquerda e à direita.
static var _weak_feat := PackedInt32Array()
static var _weak := PackedFloat32Array()
## Por traço: até três retângulos (x, y, w, h) e pesos.
static var _rects := PackedInt32Array()
static var _weights := PackedFloat32Array()
static var _counts := PackedInt32Array()


static func ready() -> bool:
	if _stage_thr.is_empty():
		var file := FileAccess.open(DATA, FileAccess.READ)
		if file == null:
			return false
		var cas: Variant = JSON.parse_string(file.get_as_text())
		if not cas is Dictionary:
			return false
		_w = int(cas.w)
		_h = int(cas.h)
		for feat: Array in cas.features:
			_counts.append(feat.size())
			for k in 3:
				if k < feat.size():
					var r: Array = feat[k]
					_rects.append_array([int(r[0]), int(r[1]), int(r[2]), int(r[3])])
					_weights.append(float(r[4]))
				else:
					_rects.append_array([0, 0, 0, 0])
					_weights.append(0.0)
		for st: Array in cas.stages:
			_stage_thr.append(float(st[0]))
			for wk: Array in st[1]:
				_weak_feat.append(int(wk[0]))
				_weak.append_array([float(wk[1]), float(wk[2]), float(wk[3])])
			_stage_end.append(_weak_feat.size())
	return not _stage_thr.is_empty()


## Tons de cinza com os pesos do treino (0,299 R + 0,587 G + 0,114 B).
static func gray_of(img: Image) -> PackedByteArray:
	var src := img
	if src.get_format() != Image.FORMAT_RGB8:
		src = img.duplicate()
		src.convert(Image.FORMAT_RGB8)
	var rgb := src.get_data()
	var out := PackedByteArray()
	out.resize(src.get_width() * src.get_height())
	for i in out.size():
		var o := i * 3
		out[i] = clampi(roundi(0.299 * rgb[o] + 0.587 * rgb[o + 1] + 0.114 * rgb[o + 2]), 0, 255)
	return out


## Rostos achados, do mais provável para o menos: [{rect (na foto original), vizinhos, nota}].
## `min_frac`: o menor rosto procurado, em fração do lado maior da foto.
static func find(img: Image, min_frac := 0.1) -> Array:
	if img == null or img.is_empty() or not ready():
		return []
	var small := img.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGB8)
	var k := float(WORK) / maxi(small.get_width(), small.get_height())
	if k < 1.0:
		small.resize(maxi(1, roundi(small.get_width() * k)), maxi(1, roundi(small.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	else:
		k = 1.0
	var w := small.get_width()
	var h := small.get_height()
	var gray := gray_of(small)
	var ii := PackedFloat64Array()
	var sq := PackedFloat64Array()
	var stride := w + 1
	ii.resize(stride * (h + 1))
	sq.resize(stride * (h + 1))
	for y in h:
		var row := 0.0
		var row2 := 0.0
		for x in w:
			var v := float(gray[y * w + x])
			row += v
			row2 += v * v
			ii[(y + 1) * stride + x + 1] = ii[y * stride + x + 1] + row
			sq[(y + 1) * stride + x + 1] = sq[y * stride + x + 1] + row2
	var hits: Array = []
	var scale := maxf(1.0, maxf(24.0, min_frac * maxi(w, h)) / _w)
	while _w * scale <= w and _h * scale <= h:
		_scan(ii, sq, stride, w, h, scale, hits)
		scale *= SCALE_STEP
	var faces := _group(hits)
	for f: Dictionary in faces:
		var r: Rect2 = f.rect
		f.rect = Rect2(r.position / k, r.size / k)
		# O rosto principal costuma ser grande e ficar no alto da foto.
		f.score = float(f.neighbors) * r.size.x / (1.0 + (r.position.y + r.size.y * 0.5) / h)
	faces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	return faces


static func _scan(ii: PackedFloat64Array, sq: PackedFloat64Array, stride: int, w: int, h: int, scale: float, hits: Array) -> void:
	var win := roundi(_w * scale)
	# Passo do OpenCV: duas casas da escala até 2x, depois uma (a janela é grande).
	var step := maxi(1, roundi(scale * 2.0)) if scale <= 2.0 else maxi(1, roundi(scale))
	var ex := roundi(scale)
	var ew := roundi((_w - 2) * scale)
	var eh := roundi((_h - 2) * scale)
	var inv := 1.0 / (ew * eh)
	# Traços na escala: os pesos são refeitos para a soma das áreas fechar em zero.
	var feats := _counts.size()
	var sr := PackedInt32Array()
	sr.resize(feats * 12)
	var sw := PackedFloat32Array()
	sw.resize(feats * 3)
	for f in feats:
		var area0 := 1
		var sum0 := 0.0
		for k in _counts[f]:
			var o := (f * 3 + k) * 4
			var rx := roundi(_rects[o] * scale)
			var ry := roundi(_rects[o + 1] * scale)
			var rw := mini(roundi(_rects[o + 2] * scale), win - rx)
			var rh := mini(roundi(_rects[o + 3] * scale), win - ry)
			# Cantos como deslocamentos no vetor da integral.
			sr[o] = ry * stride + rx
			sr[o + 1] = ry * stride + rx + rw
			sr[o + 2] = (ry + rh) * stride + rx
			sr[o + 3] = (ry + rh) * stride + rx + rw
			var wt := _weights[f * 3 + k] * inv
			if k == 0:
				area0 = maxi(1, rw * rh)
			else:
				sum0 += wt * rw * rh
			sw[f * 3 + k] = wt
		sw[f * 3] = -sum0 / area0
	var n0 := ex * stride + ex
	var n1 := ex * stride + ex + ew
	var n2 := (ex + eh) * stride + ex
	var n3 := (ex + eh) * stride + ex + ew
	var stages := _stage_thr.size()
	for y in range(0, h - win + 1, step):
		for x in range(0, w - win + 1, step):
			var base := y * stride + x
			var s1 := ii[base + n3] - ii[base + n1] - ii[base + n2] + ii[base + n0]
			var s2 := sq[base + n3] - sq[base + n1] - sq[base + n2] + sq[base + n0]
			var mean := s1 * inv
			var variance := s2 * inv - mean * mean
			var norm := sqrt(variance) if variance > 0.0 else 1.0
			var passed := true
			var first := 0
			for s in stages:
				var total := 0.0
				var last := _stage_end[s]
				for wk in range(first, last):
					var f := _weak_feat[wk]
					var val := 0.0
					for k in _counts[f]:
						var o := (f * 3 + k) * 4
						val += (ii[base + sr[o + 3]] - ii[base + sr[o + 1]] - ii[base + sr[o + 2]] + ii[base + sr[o]]) * sw[f * 3 + k]
					total += _weak[wk * 3 + 1] if val < _weak[wk * 3] * norm else _weak[wk * 3 + 2]
				first = last
				if total < _stage_thr[s]:
					passed = false
					break
			if passed:
				hits.append(Rect2i(x, y, win, win))


## Junta janelas parecidas (como o groupRectangles do OpenCV) e tira a média de cada grupo.
static func _group(rects: Array) -> Array:
	var n := rects.size()
	var label := PackedInt32Array()
	label.resize(n)
	for i in n:
		label[i] = i
	for i in n:
		for j in range(i + 1, n):
			var a: Rect2i = rects[i]
			var b: Rect2i = rects[j]
			var d := 0.2 * (mini(a.size.x, b.size.x) + mini(a.size.y, b.size.y)) * 0.5
			if absf(a.position.x - b.position.x) <= d and absf(a.position.y - b.position.y) <= d \
					and absf(a.end.x - b.end.x) <= d and absf(a.end.y - b.end.y) <= d:
				label[_root(label, i)] = _root(label, j)
	var groups := {}
	for i in n:
		var r := _root(label, i)
		if not groups.has(r):
			groups[r] = []
		groups[r].append(rects[i])
	var out: Array = []
	for g: Array in groups.values():
		if g.size() < MIN_NEIGHBORS:
			continue
		var acc := Vector4.ZERO
		for r: Rect2i in g:
			acc += Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
		acc /= g.size()
		out.append({"rect": Rect2(roundf(acc.x), roundf(acc.y), roundf(acc.z), roundf(acc.w)), "neighbors": g.size()})
	return out


static func _root(label: PackedInt32Array, a: int) -> int:
	while label[a] != a:
		label[a] = label[label[a]]
		a = label[a]
	return a
