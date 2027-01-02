class_name RigInk
extends RefCounted
## Tatuagens da figura da luta (1.74.0). O desenho é o mesmo do retrato e da ficha (InkArt): traço
## com pressão, preenchimento e sombreado, em preto e cinza e um pouco de cor. Cada peça é assada
## uma vez numa fita de triângulos no espaço do desenho (no formato da malha do Rig2D), com a borda
## suave na medida da tela, e a figura só a leva ao corpo a cada quadro com uma transformação (feita
## pelo motor, barata). Até a 1.73.0 o peito refazia o desenho do InkArt a cada quadro e mostrava só
## o contorno, solto por cima da pele, e a manga fechada era o braço inteiro pintado de uma cor.

## Peças que só a figura de lado mostra: o antebraço (de quem fecha a manga e de alguns outros) e
## a parte de cima das costas, que aparece quando o lutador fica de costas para a câmera.
const FOREARM_W := {"waves": 1.4, "tribal": 1.0, "geo": 1.0, "mandala": 0.9, "rose": 1.0, "clock": 0.8, "compass": 0.6, "lion": 0.7,
	"skull": 0.7, "snake": 0.6, "dagger": 0.4}
const BACK_W := {"rose": 1.0, "skull": 0.9, "compass": 0.8, "clock": 0.8, "mandala": 1.0, "lion": 1.0, "cross": 1.0, "sun": 0.8, "snake": 0.6,
	"dagger": 0.5, "anchor": 0.5, "swallow": 0.5, "tribal": 0.6}
## Largura sobre altura do lugar visto de lado: o braço é estreito e a manga dá a volta nele.
const ASP_2D := {"sleeve": 0.5, "forearm": 0.45, "thigh": 0.91, "calf": 0.58, "flank": 0.59, "belly": 1.5, "delt": 0.95, "back": 1.0, "neck": 0.75, "pec": 1.0, "sternum": 0.55}
## Borda suave do traço e do preenchimento, em pixels (da tela do jogo, como o resto da figura).
const FEATHER := 1.0
## Teto de vértices por peça: acima dele os pontos ficam mais espaçados e os detalhes menores somem.
const BUDGET := 2200


## As peças do lutador: as do retrato e da ficha (InkArt.pieces, a mesma semente) e, por cima, o
## antebraço e as costas. Mulheres não ganham peça nas costas (o top cobre a escápula).
static func pieces(seed_value: int, amount: int, neck_kind: int, fem: bool, age: int, pac: bool = false) -> Array:
	var out: Array = InkArt.pieces(seed_value, amount, neck_kind, fem, age, pac)
	if amount <= 0:
		return out
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "tinta da luta", amount])
	var aging := clampf((age - 24.0) / 26.0, 0.0, 0.6)
	var sleeve: Dictionary = {}
	for pc: Dictionary in out:
		if String(pc["z"]) == "sleeve":
			sleeve = pc
	var fw: Dictionary = FOREARM_W.duplicate()
	var bw: Dictionary = BACK_W.duplicate()
	if pac:
		fw["tribal"] = 6.0
		bw["tribal"] = 6.0
	var add := func(zone: String, m: String, sx: float, fade: float) -> void:
		out.append({"z": zone, "m": m, "sx": sx, "sd": r.randi(), "fade": fade, "col": m in InkArt.COLOR_OK and r.randf() < 0.22})
	var first := InkArt.side(seed_value)
	if not sleeve.is_empty():
		# A manga desce pelo antebraço: metade das vezes no mesmo padrão, metade com uma peça.
		var same := r.randf() < 0.5
		var m := String(sleeve["m"]) if same else _pick(r, fw)
		add.call("forearm", m, float(sleeve["sx"]), float(sleeve["fade"]))
		if r.randf() < 0.25:
			add.call("forearm", _pick(r, fw), -float(sleeve["sx"]), clampf(r.randf() * 0.4 + aging, 0.0, 0.8))
	elif amount >= 2 and r.randf() < (0.3 if fem else 0.38):
		add.call("forearm", _pick(r, fw), -first if r.randf() < 0.5 else first, clampf(r.randf() * 0.4 + aging, 0.0, 0.8))
	if not fem and r.randf() < [0.0, 0.08, 0.32, 0.55][clampi(amount, 0, 3)]:
		add.call("back", _pick(r, bw), first, clampf(r.randf() * 0.4 + aging, 0.0, 0.8))
	return out


static func for_face(face: Dictionary) -> Array:
	var eth := int(face.get("eth", 0))
	var base := pieces(int(face.get("ink_seed", 0)), int(face.get("body_tat", 0)), int(face.get("tattoo", 0)),
		bool(face.get("fem", false)), int(face.get("age", 27)), eth == FaceGen.E_PAC or eth == FaceGen.E_MEL)
	return InkStudio.compose(face, base) + InkCatalog.pieces(face.get("ink_free", []), int(face.get("age", 27)), bool(face.get("fem", false)))


static func _pick(r: RandomNumberGenerator, w: Dictionary) -> String:
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var x := r.randf() * total
	for k: String in w:
		x -= float(w[k])
		if x <= 0.0:
			return k
	return String(w.keys()[w.size() - 1])


## O desenho de uma peça para a figura de lado: a mesma semente do retrato, com a proporção do
## lugar no corpo visto de lado (antebraço e costas usam as regras da manga e do ombro).
static func motif(pc: Dictionary) -> Array:
	var piece := pc.duplicate()
	var zone := String(pc["z"])
	piece["asp"] = float(ASP_2D.get(zone, InkArt.ZONE_ASP.get(zone, 1.0)))
	if zone == "chest" and String(pc["m"]) in InkStudio.TALL:
		# As asas de lado a lado no peito: no tronco visto de lado a curva já as estreita.
		piece["asp"] = 2.2
	if zone == "forearm":
		piece["z"] = "sleeve"
	elif zone == "back":
		piece["z"] = "delt"
	return InkArt.motif(piece)


## Prepara o desenho para assar: centralizado, com a meia altura valendo 1, e com o que não muda
## com a escala já calculado (cor da tinta, comprimento, tamanho, se o preenchimento é estrelado).
## `dark` é o tom da pele de 0 (clara) a 1 (escura): a tinta aparece menos na pele escura.
## Devolve {"items": [...], "hw": meia largura} ou vazio.
static func prepare(items: Array, fade: float, dark: float) -> Dictionary:
	var box := extent(items)
	if box.size.y <= 0.0:
		return {}
	var ctr := box.get_center()
	var k := 2.0 / maxf(0.1, box.size.y)
	var strength := (0.92 - 0.3 * fade) * (1.0 - 0.15 * dark)
	var out: Array = []
	for it: Dictionary in items:
		var ink := clampi(int(it["c"]), 0, InkArt.INK_MULT.size() - 1)
		var mul := InkArt.pigment(ink, fade)
		var kind := int(it["k"])
		if kind == InkArt.BLOB:
			var a := float(it["a"]) * 0.95 * strength
			if a >= 0.01:
				out.append({"k": kind, "o": ((it["o"] as Vector2) - ctr) * k, "r": (it["r"] as Vector2) * k, "c": Color(mul, a)})
			continue
		var src: PackedVector2Array = it["p"]
		if src.size() < 2:
			continue
		var q := PackedVector2Array()
		q.resize(src.size())
		var length := 0.0
		var lo := (src[0] - ctr) * k
		var hi := lo
		for i in src.size():
			q[i] = (src[i] - ctr) * k
			lo = lo.min(q[i])
			hi = hi.max(q[i])
			if i > 0:
				length += q[i].distance_to(q[i - 1])
		var size := maxf(hi.x - lo.x, hi.y - lo.y)
		if kind == InkArt.STROKE:
			var ws: PackedFloat32Array = it["w"]
			if ws.size() < src.size():
				continue
			var w := PackedFloat32Array()
			w.resize(src.size())
			var wmax := 0.0
			for i in src.size():
				w[i] = ws[i] * k
				wmax = maxf(wmax, w[i])
			out.append({"k": kind, "p": q, "w": w, "wmax": wmax, "len": length, "size": size, "c": Color(mul, 0.95 * strength)})
		else:
			var a := float(it["a"]) * 0.88 * strength
			if a < 0.01 or q.size() < 3:
				continue
			length += q[0].distance_to(q[q.size() - 1])
			out.append({"k": kind, "p": q, "len": length, "size": size, "c": Color(mul, a), "star": _star_shaped(q)})
	return {"items": out, "hw": box.size.x / maxf(0.1, box.size.y)}


## Peça do catálogo (`InkCatalog`) na figura de lado: uma grade de pontos com a densidade da gravura em cada um, no formato das
## fitas. A faixa que dá a volta mostra só a metade que está de frente. "half": meia altura em centímetros.
static func plate(pc: Dictionary, dark: float) -> Dictionary:
	var art := InkPlate.image(InkPlate.plate_of(pc), 1)
	if art == null:
		return {}
	var size := InkPlate.size_cm(pc, art)
	if InkPlate.wraps(pc):
		size = Vector2(Body3D.INK_GIRTH.get(pc.z, 32.0) * 0.5, art.get_height() * float(pc.cm) / art.get_width())
		art = art.get_region(Rect2i(art.get_width() / 4, 0, art.get_width() / 2, art.get_height()))
	var k := sqrt(960.0 / maxf(1.0, size.x * size.y))
	var nx := clampi(roundi(size.x * k), 6, 110)
	var ny := clampi(roundi(size.y * k), 6, 110)
	var small := art.duplicate() as Image
	small.resize(nx, ny, Image.INTERPOLATE_LANCZOS)
	if pc.get("flip", false):
		small.flip_x()
	var fade := float(pc.get("fade", 0.2))
	var strength := (0.92 - 0.3 * fade) * (1.0 - 0.15 * dark)
	var ink := InkPlate.ink_of(pc, 0.0, true)
	var mul := Color8(ink.x, ink.y, ink.z)
	var turn := float(pc.get("angle", 0.0))
	var p := PackedVector2Array()
	var m := PackedColorArray()
	var half := size.y * 0.5
	var hw := 0.01
	for j in ny - 1:
		for i in range(-1, nx + 1):
			# A primeira e a última coluna repetem para a fita pular de linha sem riscar a pele.
			var x := clampi(i, 0, nx - 1)
			for y: int in [j, j + 1]:
				if i < 0 and y > j or i == nx and y == j:
					continue
				var v := Vector2(((x + 0.5) / nx - 0.5) * size.x, ((y + 0.5) / ny - 0.5) * size.y).rotated(turn) / half
				hw = maxf(hw, absf(v.x))
				p.append(v)
				m.append(Color(mul, small.get_pixel(x, y).a * strength))
	return {"items": [], "plate": true, "p": p, "m": m, "hw": hw, "half": half}


## Polígono que se vê inteiro do próprio centro (a maioria: pena, folha, dente, losango): vira um
## leque, com um terço dos vértices dos triângulos soltos.
static func _star_shaped(q: PackedVector2Array) -> bool:
	var c := Vector2.ZERO
	for v in q:
		c += v
	c /= float(q.size())
	var sgn := 0.0
	for i in q.size():
		var cr := (q[i] - c).cross(q[(i + 1) % q.size()] - c)
		if absf(cr) < 1e-7:
			continue
		if sgn == 0.0:
			sgn = signf(cr)
		elif signf(cr) != sgn:
			return false
	return sgn != 0.0


## Assa o desenho preparado para `px` pixels por unidade (a meia altura vale 1). Antes de montar,
## estima os vértices e espaça os pontos (e deixa de fora os detalhes menores) até caber no teto.
## Devolve {"p": fita, "m": multiplicador da pele em rgb e a transparência em a} ou vazio.
## `budget`: a vista 3D assa uma vez só, numa textura, e pode guardar o desenho inteiro.
static func bake(prep: Dictionary, px: float, zone: String = "", budget := BUDGET) -> Dictionary:
	var items: Array = prep.get("items", [])
	var art: bool = prep.get("plate", false)
	if items.is_empty() and not art or px <= 0.0:
		return {}
	var spacing := 1.1
	var small := 0.8
	for attempt in 8:
		if _estimate(items, px, spacing, small) <= budget:
			break
		spacing *= 1.35
		small *= 1.25
	var p: PackedVector2Array = prep.p.duplicate() if art else PackedVector2Array()
	var m: PackedColorArray = prep.m.duplicate() if art else PackedColorArray()
	for it: Dictionary in items:
		match int(it["k"]):
			InkArt.STROKE:
				_stroke(p, m, it, px, spacing, small)
			InkArt.FILL:
				_fill(p, m, it, px, spacing, small)
			_:
				_blob(p, m, it, px, small)
	if p.size() < 4:
		return {}
	# Projeta uma única vez na pele arredondada. As coordenadas da pele e a posição
	# da tinta passam pela mesma transformação quando a articulação se move.
	var hw := maxf(0.01, float(prep.hw))
	var arm := zone in ["sleeve", "delt", "forearm", "thigh", "calf"]
	var taper := zone in ["forearm", "calf"]
	for i in p.size():
		var v := p[i]
		var side := minf(1.0, absf(v.x) / hw)
		var u := side * side
		var edge := 1.0
		if arm:
			var end := clampf(v.y, -1.0, 1.0)
			var width := 1.0 - (0.14 * end if taper else 0.13 * end * end)
			v.x *= (1.08 - 0.12 * u) * minf(width, 1.02)
			v.y -= 0.062 * u * (1.0 - end * end)
			edge -= 0.19 * u
		elif zone in ["pec", "back", "chest"]:
			v.y -= 0.067 * u
			edge -= 0.14 * u
		if m[i].a > 0.0:
			var col := m[i]
			col.a *= edge * (1.0 if art else 0.36 + 0.64 * InkArt.density(v))
			m[i] = col
		p[i] = v
	return {"p": p, "m": m}


## Quantos vértices a fita teria com esse espaçamento (o mesmo critério de `_stroke`, `_fill` e
## `_blob`, sem montar nada).
static func _estimate(items: Array, px: float, spacing: float, small: float) -> int:
	var n := 0
	for it: Dictionary in items:
		var kind := int(it["k"])
		if kind == InkArt.BLOB:
			var rp := maxf((it["r"] as Vector2).x, (it["r"] as Vector2).y) * px
			if rp >= small * 0.9:
				n += (clampi(int(rp * 1.2), 6, 16) + 1) * 2 + 2
			continue
		var size := float(it["size"]) * px
		var pts := mini((it["p"] as PackedVector2Array).size(), int(float(it["len"]) * px / spacing) + 2)
		if kind == InkArt.STROKE:
			var wmax := float(it["wmax"]) * px
			if size < small and wmax < small * 1.25:
				continue
			n += pts * (6 if wmax >= 1.5 else 4) + 2
		else:
			if size < small:
				continue
			pts = maxi(3, pts)
			n += (pts + 1) * 2 + (pts + 1) * 2 + 4 if bool(it["star"]) else (pts - 2) * 6 + (pts + 1) * 2 + 4
	return n


## Caixa do desenho (traços, preenchimentos e sombreados).
static func extent(items: Array) -> Rect2:
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for it: Dictionary in items:
		if int(it["k"]) == InkArt.BLOB:
			var o: Vector2 = it["o"]
			var rr: Vector2 = it["r"]
			mn = mn.min(o - rr)
			mx = mx.max(o + rr)
		else:
			for v: Vector2 in (it["p"] as PackedVector2Array):
				mn = mn.min(v)
				mx = mx.max(v)
	if mn.x > mx.x:
		return Rect2()
	return Rect2(mn, mx - mn)


## Emenda a fita nova na anterior (uma linha sem área, como `Rig2D._join`).
static func _append(p: PackedVector2Array, m: PackedColorArray, rows: PackedVector2Array, cols: PackedColorArray) -> void:
	if rows.size() < 4:
		return
	if not p.is_empty():
		p.append(p[p.size() - 1])
		m.append(m[m.size() - 1])
		p.append(rows[0])
		m.append(cols[0])
	p.append_array(rows)
	m.append_array(cols)


## Os pontos de uma linha a cada `spacing` px (o primeiro e o último sempre ficam), com o índice
## de origem de cada um.
static func _resample(src: PackedVector2Array, px: float, spacing: float) -> PackedInt32Array:
	var step := spacing / px
	var keep := PackedInt32Array([0])
	var last := src[0]
	var n0 := src.size()
	for i in range(1, n0):
		var d := src[i].distance_to(last)
		if d < 0.0001:
			continue
		if d >= step or i == n0 - 1:
			keep.append(i)
			last = src[i]
	return keep


## Traço de largura variável: miolo e borda suave de FEATHER px. Fino (menos de 1,5 px) vira uma
## fita em "tenda" (escura no meio e sumindo para os lados), que é como um traço fino aparece na
## tela; abaixo de 1 px ele afina na transparência, não na largura.
static func _stroke(p: PackedVector2Array, m: PackedColorArray, it: Dictionary, px: float, spacing: float, small: float) -> void:
	var wmax := float(it["wmax"]) * px
	if float(it["size"]) * px < small and wmax < small * 1.25:
		return
	var src: PackedVector2Array = it["p"]
	var ws: PackedFloat32Array = it["w"]
	var col: Color = it["c"]
	var keep := _resample(src, px, spacing)
	var n := keep.size()
	if n < 2:
		return
	var q := PackedVector2Array()
	var w := PackedFloat32Array()
	q.resize(n)
	w.resize(n)
	for i in n:
		q[i] = src[keep[i]]
		w[i] = ws[keep[i]] * px
	var nn := PackedVector2Array()
	nn.resize(n)
	var prev := Vector2.ZERO
	for i in n:
		var sn := prev
		if i < n - 1:
			var d := q[i + 1] - q[i]
			sn = Vector2(-d.y, d.x).normalized()
		var v := sn
		if i > 0 and i < n - 1:
			v = (prev + sn).normalized()
			v /= maxf(0.5, v.dot(sn))
		prev = sn
		nn[i] = v
	var inv := 1.0 / px
	var c0 := Color(col, 0.0)
	var rows := PackedVector2Array()
	var cols := PackedColorArray()
	if wmax < 1.5:
		rows.resize(n * 4)
		cols.resize(n * 4)
		for i in n:
			var ho := maxf(1.0, (w[i] + FEATHER) * 0.5)
			var ci := Color(col, col.a * minf(1.0, w[i] / ho))
			var o := nn[i] * (ho * inv)
			var r := i * 2
			rows[r] = q[i] + o
			rows[r + 1] = q[i]
			cols[r] = c0
			cols[r + 1] = ci
			r = (2 * n - 1 - i) * 2
			rows[r] = q[i]
			rows[r + 1] = q[i] - o
			cols[r] = ci
			cols[r + 1] = c0
	else:
		rows.resize(n * 6)
		cols.resize(n * 6)
		for i in n:
			var hi := maxf(0.0, (w[i] - FEATHER) * 0.5)
			var ci := Color(col, col.a * minf(1.0, w[i] / FEATHER))
			var oi := nn[i] * (hi * inv)
			var oo := nn[i] * ((hi + FEATHER) * inv)
			var r := i * 2
			rows[r] = q[i] + oo
			rows[r + 1] = q[i] + oi
			cols[r] = c0
			cols[r + 1] = ci
			r = (2 * n - 1 - i) * 2
			rows[r] = q[i] + oi
			rows[r + 1] = q[i] - oi
			cols[r] = ci
			cols[r + 1] = ci
			r = (2 * n + i) * 2
			rows[r] = q[i] - oi
			rows[r + 1] = q[i] - oo
			cols[r] = ci
			cols[r + 1] = c0
	_append(p, m, rows, cols)


## Preenchimento: leque do centro (ou triângulos, se o polígono não se vê inteiro do centro) e uma
## borda suave para fora.
static func _fill(p: PackedVector2Array, m: PackedColorArray, it: Dictionary, px: float, spacing: float, small: float) -> void:
	if float(it["size"]) * px < small:
		return
	var src: PackedVector2Array = it["p"]
	var col: Color = it["c"]
	var keep := _resample(src, px, spacing)
	var poly := PackedVector2Array()
	for i in keep:
		poly.append(src[i])
	if poly.size() > 3 and poly[0].distance_to(poly[poly.size() - 1]) < spacing / px * 0.5:
		poly.remove_at(poly.size() - 1)
	var star := bool(it["star"])
	if poly.size() < 3:
		# Dente, lança e barra já nascem com poucos pontos: espaçar mais só os apagaria.
		if src.size() > 9:
			return
		poly = src.duplicate()
	var rows := PackedVector2Array()
	if star:
		var c := Vector2.ZERO
		for v in poly:
			c += v
		c /= float(poly.size())
		rows.resize((poly.size() + 1) * 2)
		for i in poly.size() + 1:
			rows[i * 2] = c
			rows[i * 2 + 1] = poly[i % poly.size()]
	else:
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			# Espaçar pode cruzar o contorno: tenta o polígono inteiro.
			poly = src.duplicate()
			tri = Geometry2D.triangulate_polygon(poly)
			if tri.is_empty():
				return
		var t := 0
		while t + 2 < tri.size():
			var a := poly[tri[t]]
			var c := poly[tri[t + 2]]
			if not rows.is_empty():
				rows.append(rows[rows.size() - 1])
				rows.append(a)
			rows.append(a)
			rows.append(poly[tri[t + 1]])
			rows.append(c)
			rows.append(c)
			t += 3
	var cols := PackedColorArray()
	cols.resize(rows.size())
	cols.fill(col)
	_append(p, m, rows, cols)
	var nq := poly.size()
	var area := 0.0
	for i in nq:
		area += poly[i].cross(poly[(i + 1) % nq])
	var fo := FEATHER / px * (1.0 if area > 0.0 else -1.0)
	var ring := PackedVector2Array()
	var rc := PackedColorArray()
	ring.resize((nq + 1) * 2)
	rc.resize((nq + 1) * 2)
	var c0 := Color(col, 0.0)
	for i in nq + 1:
		var cur := poly[i % nq]
		var d := poly[(i + 1) % nq] - poly[(i + nq - 1) % nq]
		ring[i * 2] = cur + Vector2(d.y, -d.x).normalized() * fo
		ring[i * 2 + 1] = cur
		rc[i * 2] = c0
		rc[i * 2 + 1] = col
	_append(p, m, ring, rc)


## Sombreado: leque do centro (a cor cheia) até a borda da elipse (transparente).
static func _blob(p: PackedVector2Array, m: PackedColorArray, it: Dictionary, px: float, small: float) -> void:
	var r: Vector2 = it["r"]
	var rp := maxf(r.x, r.y) * px
	if rp < small * 0.9:
		return
	var o: Vector2 = it["o"]
	var col: Color = it["c"]
	var seg := clampi(int(rp * 1.2), 6, 16)
	var rr := r + Vector2.ONE * (0.5 / px)
	var rows := PackedVector2Array()
	var cols := PackedColorArray()
	rows.resize((seg + 1) * 2)
	cols.resize((seg + 1) * 2)
	var e0 := Color(col, 0.0)
	for i in seg + 1:
		var a := TAU * float(i) / float(seg)
		rows[i * 2] = o
		rows[i * 2 + 1] = o + Vector2(cos(a) * rr.x, sin(a) * rr.y)
		cols[i * 2] = col
		cols[i * 2 + 1] = e0
	_append(p, m, rows, cols)


## A fita de tinta do RigInk é uma sequência de triângulos. A borda suave
## e a pressão do traço são interpoladas pela posição dentro do triângulo.
static func paint_triangle(image: Image, slot: int, a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color, wrap := true) -> void:
	var u := b-a
	var v := c-a
	var det := u.cross(v)
	if absf(det) < 0.02:
		return
	var lo := a.min(b).min(c).floor()
	var hi := a.max(b).max(c).ceil()
	for y in range(maxi(0,int(lo.y)),mini(984 if wrap else image.get_height(),int(hi.y))):
		for x in range(int(lo.x),int(hi.x)):
			var d := Vector2(x+0.5,y+0.5)-a
			var b_weight := d.cross(v) / det
			var c_weight := u.cross(d) / det
			if b_weight < 0 or c_weight < 0 or b_weight+c_weight > 1.0:
				continue
			var ink := ca*(1.0-b_weight-c_weight) + cb*b_weight + cc*c_weight
			if not wrap and (x < 0 or x >= image.get_width()):
				continue
			# No estúdio guardar as componentes de cor. Sobreposição de
			# triângulos da mesma fita não deve escurecer o mesmo traço duas vezes.
			var j := posmod(x,512)+slot if wrap else x
			var old := image.get_pixel(j,y)
			if wrap:
				# A cor da tinta vai junto: vermelho e azul continuam vermelho e azul na pele do 3D.
				var stain := Color.WHITE.lerp(Color(ink, 1.0), minf(1.0, ink.a * 1.53))
				if stain.get_luminance() < old.get_luminance():
					image.set_pixel(j, y, stain)
			else:
				var dye := Color.WHITE.lerp(ink,clampf(ink.a*1.46,0.0,1.0))
				if dye.get_luminance() < old.get_luminance():
					image.set_pixel(j,y,dye)
