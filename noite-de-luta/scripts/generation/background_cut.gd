class_name BackgroundCut
extends RefCounted
## Tira o fundo de cena de uma foto de atleta (3.45). Roda em qualquer thread: não usa nó nem
## variável estática. Parecido com um GrabCut simplificado, feito numa cópia pequena da foto:
##   1. O rosto (achado pelo PortraitStandard) dá as sementes: miolo do rosto e pescoço são
##      pessoa; o alto da foto e as laterais longe do corpo são fundo.
##   2. Histogramas de cor da pessoa e do fundo (4.096 caixas) dão a chance de cada pixel ser
##      pessoa; uma régua de lugar (silhueta de busto em volta do rosto) entra junto.
##   3. A chance é suavizada, cortada em 0,5 e as cores são medidas de novo, quatro vezes.
##   4. Fica só a mancha ligada ao rosto, os buracos internos são fechados, e a máscara volta ao
##      tamanho da foto com a borda esfumada.
## Se o resultado não parecer uma pessoa (área pequena ou grande demais, rosto cortado), devolve a
## foto como veio: melhor um fundo do que um recorte comendo o rosto.

const WORK := 128
const BINS := 16
const ROUNDS := 4


## A foto com o fundo transparente, ou a própria `src` se não der. `face` em pixels da foto.
static func cut(src: Image, face: Rect2) -> Image:
	if src == null or src.is_empty() or face.size.x < 8.0 or face.size.y < 8.0:
		return src
	if src.detect_alpha() != Image.ALPHA_NONE:
		return src
	var full := src
	if full.get_format() != Image.FORMAT_RGBA8:
		full = src.duplicate()
		full.convert(Image.FORMAT_RGBA8)
	var fw := full.get_width()
	var fh := full.get_height()
	var k := float(WORK) / float(maxi(fw, fh))
	var w := maxi(16, roundi(fw * k))
	var h := maxi(16, roundi(fh * k))
	var small := full.duplicate() as Image
	small.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var px := small.get_data()
	var n := w * h
	var bins := PackedInt32Array()
	bins.resize(n)
	for i in n:
		var o := i * 4
		bins[i] = (px[o] >> 4) * 256 + (px[o + 1] >> 4) * 16 + (px[o + 2] >> 4)
	var f := Rect2(face.position * k, face.size * k)
	var cx := f.get_center().x
	var chin := f.end.y
	# Régua de lugar: cabeça (elipse um pouco maior que o rosto, com cabelo) e busto abrindo
	# abaixo do queixo. 1 dentro, cai para 0 longe.
	var prior := PackedFloat32Array()
	prior.resize(n)
	var seed := PackedByteArray() # 0 livre, 1 pessoa certa, 2 fundo certo
	seed.resize(n)
	var head_c := Vector2(cx, f.position.y + f.size.y * 0.42)
	var head_r := Vector2(f.size.x * 0.72, f.size.y * 0.8)
	for y in h:
		for x in w:
			var i := y * w + x
			var d := Vector2((x - head_c.x) / head_r.x, (y - head_c.y) / head_r.y).length()
			var p := 1.0 - smoothstep(0.8, 1.3, d)
			if y > chin:
				var t := (y - chin) / maxf(1.0, f.size.y)
				var half := f.size.x * lerpf(0.42, 1.45, clampf(t * 1.3, 0.0, 1.0))
				var dx := absf(x - cx) / maxf(1.0, half)
				p = maxf(p, 1.0 - smoothstep(0.85, 1.5, dx))
			prior[i] = p
			var inner := Vector2((x - cx) / (f.size.x * 0.32), (y - f.get_center().y) / (f.size.y * 0.36)).length() < 1.0
			var neck := y > chin and y < chin + f.size.y * 0.6 and absf(x - cx) < f.size.x * 0.22
			if inner or neck:
				seed[i] = 1
			elif y < f.position.y - f.size.y * 0.45 or (y < chin + f.size.y * 0.2 and absf(x - cx) > f.size.x * 1.7) \
					or ((x <= 1 or x >= w - 2 or y <= 1) and y < chin + f.size.y * 0.5):
				seed[i] = 2
	var label := PackedFloat32Array()
	label.resize(n)
	for i in n:
		label[i] = 1.0 if seed[i] == 1 else (0.0 if seed[i] == 2 else prior[i])
	var prob := PackedFloat32Array()
	prob.resize(n)
	for r in ROUNDS:
		var hf := PackedFloat32Array()
		var hb := PackedFloat32Array()
		hf.resize(4096)
		hb.resize(4096)
		var sf := 0.0
		var sb := 0.0
		for i in n:
			var l := label[i]
			hf[bins[i]] += l
			hb[bins[i]] += 1.0 - l
			sf += l
			sb += 1.0 - l
		if sf < 4.0 or sb < 4.0:
			return src
		hf = _blur_hist(hf)
		hb = _blur_hist(hb)
		var tf := 0.0
		var tb := 0.0
		for b in 4096:
			tf += hf[b]
			tb += hb[b]
		for i in n:
			if seed[i] == 1:
				prob[i] = 1.0
				continue
			if seed[i] == 2:
				prob[i] = 0.0
				continue
			var lf := (hf[bins[i]] + 0.02) / tf
			var lb := (hb[bins[i]] + 0.02) / tb
			var pc := lf / (lf + lb)
			# Cor e lugar juntos (a cor manda; o lugar desempata e segura a silhueta).
			var pp := clampf(prior[i], 0.03, 0.97)
			var a := pc * pp
			prob[i] = a / (a + (1.0 - pc) * (1.0 - pp))
		prob = _smooth(prob, w, h)
		prob = _smooth(prob, w, h)
		for i in n:
			label[i] = 1.0 if prob[i] >= 0.5 else 0.0
	var mask := _keep_person(label, w, h, Vector2i(clampi(roundi(cx), 0, w - 1), clampi(roundi(f.get_center().y), 0, h - 1)))
	# Conferência: a pessoa ocupa um pedaço razoável e o rosto está inteiro dentro.
	var area := 0
	for i in n:
		if mask[i] > 0:
			area += 1
	var frac := float(area) / float(n)
	var face_in := 0
	var face_n := 0
	var fr := Rect2i(f.grow(-f.size.x * 0.12))
	for y in range(maxi(0, fr.position.y), mini(h, fr.end.y)):
		for x in range(maxi(0, fr.position.x), mini(w, fr.end.x)):
			face_n += 1
			if mask[y * w + x] > 0:
				face_in += 1
	if frac < 0.06 or frac > 0.88 or face_n == 0 or float(face_in) / face_n < 0.85:
		return src
	# Máscara suave no tamanho da foto: a chance dentro da mancha, esfumada.
	var soft := PackedByteArray()
	soft.resize(n)
	for i in n:
		soft[i] = int(clampf(prob[i] if mask[i] > 0 else minf(prob[i], 0.25), 0.0, 1.0) * 255.0)
	var m := Image.create_from_data(w, h, false, Image.FORMAT_L8, soft)
	m.resize(fw, fh, Image.INTERPOLATE_BILINEAR)
	var md := m.get_data()
	var out := full.duplicate() as Image
	var od := out.get_data()
	for i in fw * fh:
		var v := md[i] / 255.0
		od[i * 4 + 3] = int(smoothstep(0.32, 0.68, v) * 255.0)
	out.set_data(fw, fh, false, Image.FORMAT_RGBA8, od)
	out.fix_alpha_edges()
	return out


## Espalha cada caixa do histograma para as vizinhas (cor parecida conta um pouco).
static func _blur_hist(hist: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(4096)
	for b in 4096:
		var v := hist[b]
		if v == 0.0:
			continue
		var r := b >> 8
		var g := (b >> 4) & 15
		var bl := b & 15
		out[b] += v * 0.4
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var rr := r + d.x
			var gg := g + d.y
			var bb := bl + d.z
			if rr < 0 or rr > 15 or gg < 0 or gg > 15 or bb < 0 or bb > 15:
				continue
			out[(rr << 8) | (gg << 4) | bb] += v * 0.1
	return out


## Média 3×3 (aproxima a vizinhança de um corte em grafo: pixel isolado segue os vizinhos).
static func _smooth(a: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.size())
	for y in h:
		var y0 := maxi(0, y - 1)
		var y1 := mini(h - 1, y + 1)
		for x in w:
			var x0 := maxi(0, x - 1)
			var x1 := mini(w - 1, x + 1)
			var s := 0.0
			var c := 0
			for yy in range(y0, y1 + 1):
				for xx in range(x0, x1 + 1):
					s += a[yy * w + xx]
					c += 1
			out[y * w + x] = s / c
	return out


## Só a mancha ligada ao rosto; buracos que não tocam a borda viram pessoa.
static func _keep_person(label: PackedFloat32Array, w: int, h: int, at: Vector2i) -> PackedByteArray:
	var n := w * h
	var mask := PackedByteArray()
	mask.resize(n)
	var start := at.y * w + at.x
	if label[start] < 0.5:
		return mask
	var stack := PackedInt32Array([start])
	mask[start] = 1
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := i % w
		var y := i / w
		for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w if y > 0 else -1, i + w if y < h - 1 else -1]:
			if j >= 0 and mask[j] == 0 and label[j] >= 0.5:
				mask[j] = 1
				stack.append(j)
	# Fundo que chega na borda continua fundo; o resto (buracos) é pessoa.
	var outside := PackedByteArray()
	outside.resize(n)
	var q := PackedInt32Array()
	for x in w:
		for y: int in [0, h - 1]:
			var i := y * w + x
			if mask[i] == 0 and outside[i] == 0:
				outside[i] = 1
				q.append(i)
	for y in h:
		for x: int in [0, w - 1]:
			var i := y * w + x
			if mask[i] == 0 and outside[i] == 0:
				outside[i] = 1
				q.append(i)
	while not q.is_empty():
		var i := q[q.size() - 1]
		q.resize(q.size() - 1)
		var x := i % w
		var y := i / w
		for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w if y > 0 else -1, i + w if y < h - 1 else -1]:
			if j >= 0 and mask[j] == 0 and outside[j] == 0:
				outside[j] = 1
				q.append(j)
	for i in n:
		if outside[i] == 0:
			mask[i] = 1
	return mask
