class_name PhotoLayers
extends RefCounted
## Camadas da foto (3.23): fundo, cabelo, pele do corpo, pele do rosto e roupa, lidas numa grade
## presa aos olhos, e o que sai delas: mapa do cabelo, barba, cores do cabelo, da barba e da pele.
##
## A grade tem 49 x 57 pontos, de 0,125 em 0,125 da distância entre as pupilas (IOD), com a origem
## entre as pupilas. A foto é reduzida (Lanczos) para a IOD ter 16 px e cada ponto é lido em
## bilinear. Uma rede pequena (14 → 32 → 5, data/modelagem/camadas.json) classifica cada ponto;
## ela foi treinada em fotos reais do elenco e em retratos do jogo com o MediaPipe como professor
## (tools/modelagem/treinar_camadas.py). As contas são as de tools/modelagem/grade.py: mudou lá,
## mude aqui. A tabela de cortes, barbas e cores (data/modelagem/cabelos.json) foi medida do mesmo
## jeito em retratos do próprio jogo (tools/modelagem/tabela_cabelos.py).

const DATA := "res://data/modelagem/camadas.json"
const TABLE := "res://data/modelagem/cabelos.json"
const NU := 49
const NV := 57
const STEP := 0.125
const U0 := -3.0
const V0 := -3.5
const IOD_PX := 16.0
const NF := 14
const NC := 5
const HAIR_CU := 12
const HAIR_CV := 9
const BEARD_U := Vector2(-1.75, 1.75)
const BEARD_V := Vector2(0.75, 3.25)

static var _mu := PackedFloat32Array()
static var _sd := PackedFloat32Array()
static var _w1 := PackedFloat32Array()
static var _b1 := PackedFloat32Array()
static var _w2 := PackedFloat32Array()
static var _b2 := PackedFloat32Array()
static var _hidden := 0
static var _loaded := false
static var _table := {}
static var _table_loaded := false


static func ready() -> bool:
	if not _loaded:
		_loaded = true
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		if d is Dictionary and (d as Dictionary).has("rede"):
			var net: Dictionary = d.rede
			_mu = PackedFloat32Array(net.mu)
			_sd = PackedFloat32Array(net.sd)
			_b1 = PackedFloat32Array(net.b1)
			_b2 = PackedFloat32Array(net.b2)
			_hidden = _b1.size()
			_w1 = PackedFloat32Array()
			for row: Array in net.W1:
				_w1.append_array(PackedFloat32Array(row))
			_w2 = PackedFloat32Array()
			for row: Array in net.W2:
				_w2.append_array(PackedFloat32Array(row))
	return _hidden > 0 and _w1.size() == NF * _hidden


static func table() -> Dictionary:
	if not _table_loaded:
		_table_loaded = true
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE)) if FileAccess.file_exists(TABLE) else null
		_table = d if d is Dictionary else {}
	return _table


static func lab(c: Color) -> Vector3:
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	var x := (r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047
	var y := r * 0.2126 + g * 0.7152 + b * 0.0722
	var z := (r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883
	var fx := _f(x)
	var fy := _f(y)
	var fz := _f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func _lin(x: float) -> float:
	return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)


static func _f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


## Volta do Lab para uma cor (para mostrar e para comparar com as paletas do jogo).
static func color_of(l: Vector3) -> Color:
	var fy := (l.x + 16.0) / 116.0
	var fx := fy + l.y / 500.0
	var fz := fy - l.z / 200.0
	var xyz := Vector3(_fi(fx) * 0.95047, _fi(fy), _fi(fz) * 1.08883)
	var r := 3.2406 * xyz.x - 1.5372 * xyz.y - 0.4986 * xyz.z
	var g := -0.9689 * xyz.x + 1.8758 * xyz.y + 0.0415 * xyz.z
	var b := 0.0557 * xyz.x - 0.2040 * xyz.y + 1.0570 * xyz.z
	return Color(_gamma(r), _gamma(g), _gamma(b))


static func _fi(t: float) -> float:
	return t * t * t if t > 0.206893 else (t - 16.0 / 116.0) / 7.787


static func _gamma(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 12.92 * x if x <= 0.0031308 else 1.055 * pow(x, 1.0 / 2.4) - 0.055


static func _median(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return NAN
	var s := values.duplicate()
	s.sort()
	var n := s.size()
	return s[n / 2] if n % 2 == 1 else (s[n / 2 - 1] + s[n / 2]) * 0.5


static func _median3(items: Array[Vector3]) -> Vector3:
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var c := PackedFloat32Array()
	for v in items:
		a.append(v.x)
		b.append(v.y)
		c.append(v.z)
	return Vector3(_median(a), _median(b), _median(c))


static func _sample(data: PackedByteArray, w: int, h: int, x: float, y: float) -> Color:
	var xs := clampf(x - 0.5, 0.0, w - 1.0001)
	var ys := clampf(y - 0.5, 0.0, h - 1.0001)
	var x0 := int(xs)
	var y0 := int(ys)
	var fx := xs - x0
	var fy := ys - y0
	var i00 := (y0 * w + x0) * 3
	var i10 := i00 + 3
	var i01 := i00 + w * 3
	var i11 := i01 + 3
	var out := Color(0, 0, 0)
	for ch in 3:
		var v := data[i00 + ch] * (1.0 - fx) * (1.0 - fy) + data[i10 + ch] * fx * (1.0 - fy)
		v += data[i01 + ch] * (1.0 - fx) * fy + data[i11 + ch] * fx * fy
		out[ch] = v / 255.0
	return out


## A foto inteira lida na grade. pts são os 60 pontos do FacePoints. Vazio se não der.
static func analyze(img: Image, pts: PackedVector2Array) -> Dictionary:
	var g := _read(img, pts)
	if g.is_empty():
		return {}
	var prob := _classify(g.L, g.inside, g.skin, g.bg)
	var out := descriptors(g.L, prob, g.skin)
	out["iod"] = g.iod
	return out


## Cabelo ponto a ponto na grade (3.28, para o cabelo escaneado): a chance de cabelo em cada um
## dos NU × NV pontos, o referencial da grade na foto (origem, ângulo, IOD) e as cores do fundo,
## da pele e do cabelo em Lab. Vazio se não der.
static func hair_field(img: Image, pts: PackedVector2Array) -> Dictionary:
	var g := _read(img, pts)
	if g.is_empty():
		return {}
	var prob := _classify(g.L, g.inside, g.skin, g.bg)
	var hair := PackedFloat32Array()
	hair.resize(NU * NV)
	var top: Array[Vector3] = []
	for j in NV:
		var v := V0 + STEP * j
		for i in NU:
			var idx := j * NU + i
			hair[idx] = prob[idx * NC + 1]
			if v < -0.3 and hair[idx] > 0.55:
				top.append(g.L[idx])
	var out := {"p": hair, "o": g.o, "ang": g.ang, "iod": g.iod, "bg": g.bg, "skin": g.skin}
	if top.size() >= 6:
		out["hair"] = _median3(top)
	return out


static func _read(img: Image, pts: PackedVector2Array) -> Dictionary:
	if img == null or img.is_empty() or pts.size() != FacePoints.COUNT or not ready():
		return {}
	var a: Vector2 = pts[FacePoints.I[468]]
	var b: Vector2 = pts[FacePoints.I[473]]
	if b.x < a.x:
		var t := a
		a = b
		b = t
	var d := b - a
	var iod := d.length()
	if iod < 12.0:
		return {}
	var ang := d.angle()
	var o := (a + b) * 0.5
	var k := IOD_PX / maxf(iod, 1.0)
	var small := img.duplicate() as Image
	if small.is_compressed():
		small.decompress()
	small.convert(Image.FORMAT_RGB8)
	var w0 := small.get_width()
	var h0 := small.get_height()
	var sw := maxi(1, roundi(w0 * k))
	var sh := maxi(1, roundi(h0 * k))
	small.resize(sw, sh, Image.INTERPOLATE_LANCZOS)
	var data := small.get_data()
	var kx := float(sw) / w0
	var ky := float(sh) / h0
	var cs := cos(ang)
	var sn := sin(ang)
	var n := NU * NV
	var L: Array[Vector3] = []
	L.resize(n)
	var inside := PackedFloat32Array()
	inside.resize(n)
	for j in NV:
		var v := V0 + STEP * j
		for i in NU:
			var u := U0 + STEP * i
			var gx := o.x + (u * cs - v * sn) * iod
			var gy := o.y + (u * sn + v * cs) * iod
			var x := gx * kx
			var y := gy * ky
			var idx := j * NU + i
			inside[idx] = 1.0 if x >= 0.0 and x <= sw and y >= 0.0 and y <= sh else 0.0
			L[idx] = lab(_sample(data, sw, sh, x, y))
	var border: Array[Vector3] = []
	for s in 16:
		var t := (s + 0.5) / 16.0
		border.append(lab(_sample(data, sw, sh, t * sw, 1.0)))
	for s in 16:
		var t := (s + 0.5) / 16.0
		border.append(lab(_sample(data, sw, sh, t * sw, sh - 1.0)))
	for s in 16:
		var t := (s + 0.5) / 16.0
		border.append(lab(_sample(data, sw, sh, 1.0, t * sh)))
	for s in 16:
		var t := (s + 0.5) / 16.0
		border.append(lab(_sample(data, sw, sh, sw - 1.0, t * sh)))
	var bg := _median3(border)
	var cheeks: Array[Vector3] = []
	for j in NV:
		var v := V0 + STEP * j
		if v < 0.35 or v > 0.85:
			continue
		for i in NU:
			var u := absf(U0 + STEP * i)
			if u >= 0.4 and u <= 1.0:
				cheeks.append(L[j * NU + i])
	var skin := _median3(cheeks)
	return {"L": L, "inside": inside, "skin": skin, "bg": bg, "o": o, "ang": ang, "iod": iod}


static func _classify(L: Array[Vector3], inside: PackedFloat32Array, skin: Vector3, bg: Vector3) -> PackedFloat32Array:
	var n := NU * NV
	var raw := PackedFloat32Array()
	raw.resize(n * NC)
	var x := PackedFloat32Array()
	x.resize(NF)
	var hid := PackedFloat32Array()
	hid.resize(_hidden)
	for j in NV:
		var v := V0 + STEP * j
		for i in NU:
			var u := U0 + STEP * i
			var idx := j * NU + i
			var c := L[idx]
			var il := L[j * NU + maxi(i - 1, 0)].x
			var ir := L[j * NU + mini(i + 1, NU - 1)].x
			var iu := L[maxi(j - 1, 0) * NU + i].x
			var id := L[mini(j + 1, NV - 1) * NU + i].x
			x[0] = u / 3.0
			x[1] = v / 3.5
			x[2] = absf(u) / 3.0
			x[3] = c.x / 100.0
			x[4] = c.y / 100.0
			x[5] = c.z / 100.0
			x[6] = (c.x - skin.x) / 100.0
			x[7] = (c.y - skin.y) / 100.0
			x[8] = (c.z - skin.z) / 100.0
			x[9] = (c.x - bg.x) / 100.0
			x[10] = (c.y - bg.y) / 100.0
			x[11] = (c.z - bg.z) / 100.0
			x[12] = (absf(ir - il) + absf(id - iu)) / 200.0
			x[13] = inside[idx]
			for f in NF:
				x[f] = (x[f] - _mu[f]) / _sd[f]
			for hh in _hidden:
				var s := _b1[hh]
				for f in NF:
					s += x[f] * _w1[f * _hidden + hh]
				hid[hh] = maxf(0.0, s)
			var z: Array[float] = []
			var top := -INF
			for cc in NC:
				var s := _b2[cc]
				for hh in _hidden:
					s += hid[hh] * _w2[hh * NC + cc]
				z.append(s)
				top = maxf(top, s)
			var tot := 0.0
			for cc in NC:
				z[cc] = exp(z[cc] - top)
				tot += z[cc]
			for cc in NC:
				raw[idx * NC + cc] = z[cc] / tot
	# 3 x 3 na grade, as bordas repetem o vizinho.
	var out := PackedFloat32Array()
	out.resize(n * NC)
	for j in NV:
		for i in NU:
			for cc in NC:
				var s := 0.0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var jj := clampi(j + dy, 0, NV - 1)
						var ii := clampi(i + dx, 0, NU - 1)
						s += raw[(jj * NU + ii) * NC + cc]
				out[(j * NU + i) * NC + cc] = s / 9.0
	return out


static func descriptors(L: Array[Vector3], prob: PackedFloat32Array, skin: Vector3) -> Dictionary:
	var out := {}
	var mapa := PackedFloat32Array()
	for cj in HAIR_CV:
		for ci in HAIR_CU:
			var s := 0.0
			for j in range(cj * 4, cj * 4 + 4):
				for i in range(ci * 4, ci * 4 + 4):
					s += prob[(j * NU + i) * NC + 1]
			mapa.append(s / 16.0)
	out["mapa"] = mapa
	var top: Array[Vector3] = []
	var scalp_face := 0.0
	var scalp_hair := 0.0
	var scalp_n := 0
	for j in NV:
		var v := V0 + STEP * j
		for i in NU:
			var u := U0 + STEP * i
			var idx := j * NU + i
			var hair := prob[idx * NC + 1]
			if v < -0.3 and hair > 0.55:
				top.append(L[idx])
			if absf(u) < 0.8 and v >= -2.5 and v <= -1.2:
				scalp_face += prob[idx * NC + 3]
				scalp_hair += hair
				scalp_n += 1
	out["couro"] = scalp_face / maxf(1.0, scalp_n)
	out["fios"] = scalp_hair / maxf(1.0, scalp_n)
	if top.size() >= 6:
		out["cor_cabelo"] = _median3(top)
		var dist := PackedFloat32Array()
		for c in top:
			var dd := c - skin
			dist.append(Vector2(dd.x, Vector2(dd.y, dd.z).length()).length())
		out["contraste"] = _median(dist)
	else:
		out["contraste"] = 0.0
	var nb_u := roundi((BEARD_U.y - BEARD_U.x) / 0.5)
	var nb_v := roundi((BEARD_V.y - BEARD_V.x) / 0.5)
	var i0 := roundi((BEARD_U.x - U0) / STEP)
	var j0 := roundi((BEARD_V.x - V0) / STEP)
	var dark := PackedFloat32Array()
	dark.resize(NU * NV)
	var beard_px: Array[Vector3] = []
	for j in NV:
		var v := V0 + STEP * j
		for i in NU:
			var u := U0 + STEP * i
			var idx := j * NU + i
			var cover := clampf(prob[idx * NC + 3] + prob[idx * NC + 1], 0.0, 1.0)
			dark[idx] = clampf((skin.x - L[idx].x - 6.0) / 14.0, 0.0, 1.0) * cover
			if u >= BEARD_U.x and u < BEARD_U.y and v >= BEARD_V.x and v < BEARD_V.y and dark[idx] > 0.5:
				beard_px.append(L[idx])
	var barba := PackedFloat32Array()
	for cj in nb_v:
		for ci in nb_u:
			var s := 0.0
			for j in range(j0 + cj * 4, j0 + cj * 4 + 4):
				for i in range(i0 + ci * 4, i0 + ci * 4 + 4):
					s += dark[j * NU + i]
			barba.append(s / 16.0)
	out["barba"] = barba
	if beard_px.size() >= 4:
		out["cor_barba"] = _median3(beard_px)
	out["pele"] = skin
	return out


# --- Várias fotos e a escolha no jogo -----------------------------------------------------------

## Junta as leituras de várias fotos (peso = qualidade da foto).
## O cabelo usa só as fotos em que o fundo não foi confundido com cabelo. A barba e a pele
## usam todas. Guarda também o quanto as fotos discordam na cor (luz diferente em cada uma).
static func combine(list: Array, raw_weights: Array) -> Dictionary:
	if list.is_empty():
		return {}
	var weights: Array = []
	var hair_weights: Array = []
	for i in list.size():
		var m := PackedFloat32Array(list[i].get("mapa", []))
		weights.append(float(raw_weights[i]))
		hair_weights.append(float(raw_weights[i]) * hair_trust(m))
	var out := {"fotos": list.size()}
	var mass := _sum(weights)
	var hair_mass := _sum(hair_weights)
	if hair_mass > 0.0:
		out["mapa"] = _mix(list, "mapa", hair_weights, hair_mass)
		for key: String in ["couro", "fios", "contraste"]:
			var s := 0.0
			for i in list.size():
				s += float(list[i].get(key, 0.0)) * float(hair_weights[i]) / hair_mass
			out[key] = s
	if mass > 0.0:
		out["barba"] = _mix(list, "barba", weights, mass)
	for key: String in ["cor_cabelo", "cor_barba", "pele"]:
		var ws: Array = hair_weights if key == "cor_cabelo" else weights
		var s := Vector3.ZERO
		var m := 0.0
		var lo := INF
		var hi := -INF
		for i in list.size():
			var v: Variant = list[i].get(key)
			if v is Vector3 and not is_nan((v as Vector3).x) and float(ws[i]) > 0.0:
				s += (v as Vector3) * float(ws[i])
				m += float(ws[i])
				lo = minf(lo, (v as Vector3).x)
				hi = maxf(hi, (v as Vector3).x)
		if m > 0.0:
			out[key] = s / m
			out[key + "_spread"] = hi - lo
	return out


## Confiança no mapa de cabelo de uma foto. Cabelo muito longe da cabeça (além de 2 distâncias
## entre as pupilas) só de um lado é o fundo escuro confundido com cabelo: a foto não conta.
static func hair_trust(m: PackedFloat32Array) -> float:
	if m.size() < HAIR_CU * HAIR_CV:
		return 0.0
	var left := _cells(m, Vector2i(3, HAIR_CV), [0, 1])
	var right := _cells(m, Vector2i(3, HAIR_CV), [HAIR_CU - 2, HAIR_CU - 1])
	var top := _cells(m, Vector2i(0, 1), range(HAIR_CU))
	var far := maxf(left, right)
	if (far > 0.3 and absf(left - right) > 0.2) or minf(left, right) > 0.45 or top > 0.5:
		return 0.0
	return clampf(1.0 - maxf(0.0, far - 0.1) * 3.0, 0.2, 1.0)


static func _sum(values: Array) -> float:
	var s := 0.0
	for v: float in values:
		s += v
	return s


static func _mix(list: Array, key: String, weights: Array, mass: float) -> PackedFloat32Array:
	var acc := PackedFloat32Array()
	for i in list.size():
		if float(weights[i]) <= 0.0 or not list[i].has(key):
			continue
		var v := PackedFloat32Array(list[i][key])
		if acc.is_empty():
			acc.resize(v.size())
		for c in mini(v.size(), acc.size()):
			acc[c] += v[c] * float(weights[i]) / mass
	return acc


## Cortes que a foto escolhe, por nível de cabelo (o jogo tem 448; muitos dependem de tinta,
## desenho na máquina ou do penteado, que a foto de frente não decide).
## Preso para trás (coque, rabo, tranças) parece curto de frente: só para elas, que usam
## muito na luta. Neles, curto é curto.
const HAIR_LEVELS := {
	"careca": [11],
	"raspado": [0, 84, 133, 49, 368, 416],
	"curto": [1, 4, 17, 46, 26, 2, 12, 3],
	"volume": [5, 30, 6, 47, 26, 3],
	"longo": [8, 142, 22, 9],
}
const HAIR_LEVELS_F := {
	"careca": [11],
	"raspado": [0, 84, 133, 49],
	"curto": [13, 9, 22, 59, 1, 26, 2, 12],
	"volume": [5, 30, 6, 47, 9, 22],
	"longo": [8, 142, 22, 9],
}
## Só barbas que a foto de frente separa pela quantidade. Bigode sozinho e cavanhaques
## desenhados confundem com a sombra do nariz e do queixo.
const BEARD_CANDIDATES := [0, 1, 10, 2, 3, 36, 9, 4, 163, 43]
## Peso do tom (a, b) contra a claridade na cor do cabelo. A luz da foto puxa o tom
## (luz quente avermelha o loiro), então a claridade decide mais.
const HC_TINT := 0.75
static var _sk_line := Vector2.ZERO


## Tom de pele do jogo para a claridade da pele (já na escala do jogo). Reta ajustada na
## tabela de tons renderizados: os meios-tons alternam de subtom e não dão uma escada.
static func skin_tone(l: float) -> float:
	if _sk_line == Vector2.ZERO:
		var tones: Array = table().get("sk", [])
		if tones.size() < 4:
			return NAN
		var mx := 0.0
		var my := 0.0
		for t: Array in tones:
			mx += float(t[1])
			my += float(t[0])
		mx /= tones.size()
		my /= tones.size()
		var sxy := 0.0
		var sxx := 0.0
		for t: Array in tones:
			sxy += (float(t[1]) - mx) * (float(t[0]) - my)
			sxx += (float(t[1]) - mx) * (float(t[1]) - mx)
		var b := sxy / maxf(sxx, 0.0001)
		_sk_line = Vector2(b, my - b * mx)
	var tones2: Array = table().get("sk", [])
	var lo := float(tones2[0][0])
	var hi := float(tones2[-1][0])
	return snappedf(clampf(_sk_line.x * l + _sk_line.y, minf(lo, hi), maxf(lo, hi)), 0.1)


static func _cells(m: PackedFloat32Array, rows: Vector2i, cols: Array) -> float:
	var s := 0.0
	var n := 0
	for j in range(rows.x, rows.y):
		for i: int in cols:
			if j * HAIR_CU + i < m.size():
				s += m[j * HAIR_CU + i]
				n += 1
	return s / maxf(1.0, n)


## Nível do cabelo pelo mapa (topo, laterais) e pelo contraste com a pele.
static func hair_level(m: PackedFloat32Array, contrast: float, female := true) -> String:
	var top := _cells(m, Vector2i(2, 5), [4, 5, 6, 7])
	var sides := _cells(m, Vector2i(6, 9), [2, 3, 8, 9])
	if contrast < 14.0 or top < 0.14:
		return "careca"
	# Cabelo comprido no homem é raro no elenco: pede mais cabelo dos lados do pescoço.
	if sides > (0.2 if female else 0.32):
		return "longo"
	if top < 0.36:
		return "raspado"
	if top < 0.6:
		return "curto"
	return "volume"


static func _beard_amount(b: PackedFloat32Array) -> Vector3:
	# x: barba no queixo e na mandíbula; y: abaixo do queixo (comprida); z: bigode.
	var w := roundi((BEARD_U.y - BEARD_U.x) / 0.5)
	var amount := 0.0
	var n := 0
	for j in range(1, 4):
		for i in range(1, 6):
			amount += b[j * w + i]
			n += 1
	var low := (b[3 * w + 2] + b[3 * w + 3] + b[3 * w + 4] + b[4 * w + 3]) / 4.0
	var lip := (b[2] + b[3] + b[4]) / 3.0
	return Vector3(amount / n, low, lip)


static func _minus(a: PackedFloat32Array, b: Array) -> PackedFloat32Array:
	var out := a.duplicate()
	for i in mini(out.size(), b.size()):
		out[i] -= float(b[i])
	return out


static func _mean_abs(a: PackedFloat32Array, b: Array) -> float:
	var n := mini(a.size(), b.size())
	if n == 0:
		return INF
	var s := 0.0
	for i in n:
		s += absf(a[i] - float(b[i]))
	return s / n


## O que a foto diz do cabelo, da barba e das cores, nos índices do jogo. Só troca o que o
## visual já tem quando o nível muda (careca × raspado × curto × volume × longo; barba rala ×
## cheia × comprida). Sem nada no visual, vale o mais parecido.
static func pick(desc: Dictionary, female: bool, current: Dictionary = {}) -> Dictionary:
	var out := {}
	var tab := table()
	if desc.is_empty() or tab.is_empty():
		return out
	var tune: Dictionary = tab.get("ajuste", {})
	# Sem foto confiável para o cabelo, não mexer no corte nem na cor dele.
	var hair := _minus(desc.get("mapa", PackedFloat32Array()), tune.get("vies_cabelo", []))
	var contrast := float(desc.get("contraste", 0.0))
	var level := hair_level(hair, contrast, female) if desc.has("mapa") else ""
	# Cabelo claro (loiro, descolorido, grisalho) contrasta pouco com a pele, mas os fios
	# achados são bem mais claros que ela. Careca não tem fio: é raspado.
	if level == "careca" and desc.get("cor_cabelo") is Vector3 and desc.get("pele") is Vector3:
		if (desc.cor_cabelo as Vector3).x > (desc.pele as Vector3).x + 10.0:
			level = "raspado"
	out["nivel"] = level
	var tag := "f" if female else "m"
	var styles: Dictionary = tab.get("hs", {})
	var now_level := ""
	if level != "" and current.has("hs") and styles.has(str(int(current.hs))):
		var t: Dictionary = styles[str(int(current.hs))]
		var k := tag if t.has(tag) else "m"
		now_level = hair_level(PackedFloat32Array(t[k]), float(t.get(k + "_contraste", 40.0)), female)
	out["nivel_atual"] = now_level
	if level != "" and now_level != level:
		var best := -1
		var best_d := INF
		for i: int in (HAIR_LEVELS_F if female else HAIR_LEVELS)[level]:
			var t: Dictionary = styles.get(str(i), {})
			var k := tag if t.has(tag) else "m"
			if not t.has(k):
				continue
			var d := _mean_abs(hair, t[k])
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			out["hs"] = best
	if not female and desc.has("barba"):
		var beard := _minus(desc.barba, tune.get("vies_barba", []))
		var a := _beard_amount(beard)
		out["barba_qtd"] = a
		var beards: Dictionary = tab.get("bd", {})
		var far := true
		if current.has("bd") and beards.has(str(int(current.bd))):
			var c := _beard_amount(PackedFloat32Array(beards[str(int(current.bd))]))
			# Abaixo do queixo a sombra do pescoço também escurece: só conta com barba cheia.
			# Barba curta e rala some em foto clara: tirar barba pede diferença maior que pôr.
			far = (a.x - c.x) > 0.12 or (c.x - a.x) > 0.2 or (absf(c.y - a.y) > 0.15 and a.x > 0.3)
		if far:
			var bb := -1
			var bb_d := INF
			for i: int in BEARD_CANDIDATES:
				if not beards.has(str(i)):
					continue
				var c := _beard_amount(PackedFloat32Array(beards[str(i)]))
				if c.y > 0.05 and a.x < 0.3:
					continue
				var d := absf(c.x - a.x) + 0.7 * absf(c.y - a.y) + 0.2 * absf(c.z - a.z)
				if d < bb_d:
					bb_d = d
					bb = i
			if bb >= 0:
				out["bd"] = bb
	var light: Array = tab.get("luz", [1.0, 0.0])
	if desc.get("cor_cabelo") is Vector3 and level not in ["", "careca"]:
		var c: Vector3 = desc.cor_cabelo
		c.x = c.x * float(light[0]) + float(light[1])
		var chroma := Vector2(c.y, c.z).length()
		var hc_best := -1
		var hc_d := INF
		var colors: Dictionary = tab.get("hc", {})
		for key: String in colors:
			var i := int(key)
			if (i in FaceGen.DYED and chroma < 28.0) or i == FaceGen.HC_TIPS:
				continue
			var t: Array = colors[key]
			var d := Vector3(c.x - float(t[0]), (c.y - float(t[1])) * HC_TINT, (c.z - float(t[2])) * HC_TINT).length()
			if d < hc_d:
				hc_d = d
				hc_best = i
		if hc_best >= 0:
			out["hc"] = hc_best
			out["d_hc"] = hc_d
	if desc.get("pele") is Vector3:
		var sk := skin_tone((desc.pele as Vector3).x * float(light[0]) + float(light[1]))
		if not is_nan(sk):
			out["sk"] = sk
	return out


## Distância entre a cor do cabelo da foto e uma cor do jogo (mesma conta do pick).
static func hair_color_distance(desc: Dictionary, hc: int) -> float:
	var t: Array = table().get("hc", {}).get(str(hc), [])
	if t.is_empty() or not (desc.get("cor_cabelo") is Vector3):
		return INF
	var light: Array = table().get("luz", [1.0, 0.0])
	var c: Vector3 = desc.cor_cabelo
	c.x = c.x * float(light[0]) + float(light[1])
	return Vector3(c.x - float(t[0]), (c.y - float(t[1])) * HC_TINT, (c.z - float(t[2])) * HC_TINT).length()
