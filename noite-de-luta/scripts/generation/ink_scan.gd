class_name InkScan
extends RefCounted
## Tatuagens achadas sozinhas na foto de corpo inteiro recortada (3.27): a silhueta dá as regiões
## do corpo (ombros, peito, esterno, costelas, antebraços, panturrilhas), o estudo de tatuagem
## (`ink_reference.gd`) mede a tinta em cada uma e escolhe o desenho do catálogo mais parecido
## no tamanho, no tom e na distribuição do traço. Roupa, luva e sombra de músculo não contam:
## a região precisa ser de pele e a tinta, contrastar dos dois lados.

const Study := preload("res://scripts/generation/ink_reference.gd")
const ROWS := 200
## Parte da região que precisa ser pele ou tinta sobre pele.
const MIN_SKIN := 0.55
## Quanta tinta a região precisa ter para valer uma tatuagem.
const MIN_INK := 0.045
## Tinta cercada de pele que a região precisa ter, e quanto dela precisa ser corpo.
const MIN_HELD := 0.12
const MIN_AREA := 0.35
static var debug := false


## Regiões do corpo na foto: {zona_lado: Rect2 em fração da imagem}. Vazio sem silhueta de pé.
## Sem pescoço: na foto de pé ele cai no queixo, na barba e no cabelo preso.
static func zones(photo: Image) -> Dictionary:
	if photo == null or photo.is_empty() or photo.detect_alpha() == Image.ALPHA_NONE:
		return {}
	var small := photo.duplicate() as Image
	var k := float(ROWS) / small.get_height()
	small.resize(maxi(8, roundi(small.get_width() * k)), ROWS, Image.INTERPOLATE_BILINEAR)
	small.convert(Image.FORMAT_RGBA8)
	var w := small.get_width()
	var data := small.get_data()
	# Trechos contínuos de corpo em cada linha.
	var spans: Array = []
	var top := -1
	var bottom := -1
	for y in ROWS:
		var row: Array = []
		var start := -1
		for x in w + 1:
			var on := x < w and data[(y * w + x) * 4 + 3] > 128
			if on and start < 0:
				start = x
			elif not on and start >= 0:
				if x - start >= 2:
					row.append(Vector2i(start, x))
				start = -1
		spans.append(row)
		if not row.is_empty():
			if top < 0:
				top = y
			bottom = y
	if top < 0 or bottom - top < ROWS * 0.6:
		return {}
	var height := float(bottom - top)
	# Corpo inteiro de pé: bem mais alto que largo.
	var at := func(f: float) -> int: return clampi(top + roundi(height * f), 0, ROWS - 1)
	var widest := func(y: int) -> Vector2i:
		var best := Vector2i.ZERO
		for s: Vector2i in spans[y]:
			if s.y - s.x > best.y - best.x:
				best = s
		return best
	# Ombros: a linha mais larga entre 15% e 24% da altura.
	var sh := Vector2i.ZERO
	var sh_y: int = at.call(0.2)
	for y in range(at.call(0.15), at.call(0.24)):
		var s: Vector2i = widest.call(y)
		if s.y - s.x > sh.y - sh.x:
			sh = s
			sh_y = y
	var sw := float(sh.y - sh.x)
	if sw < w * 0.2 or sw > height * 0.55:
		return {}
	var out := {}
	var rect := func(x0: float, x1: float, y0: float, y1: float) -> Rect2:
		return Rect2(x0 / w, y0 / ROWS, (x1 - x0) / w, (y1 - y0) / ROWS)
	var cx := (sh.x + sh.y) * 0.5
	var y_sh := float(sh_y)
	var unit := height / 7.6 # uma cabeça
	# Lado esquerdo da imagem = lado direito do atleta.
	out["delt_r"] = rect.call(sh.x, sh.x + sw * 0.2, y_sh - unit * 0.25, y_sh + unit * 0.75)
	out["delt_l"] = rect.call(sh.y - sw * 0.2, sh.y, y_sh - unit * 0.25, y_sh + unit * 0.75)
	out["pec_r"] = rect.call(sh.x + sw * 0.2, cx, y_sh - unit * 0.1, y_sh + unit * 0.75)
	out["pec_l"] = rect.call(cx, sh.y - sw * 0.2, y_sh - unit * 0.1, y_sh + unit * 0.75)
	# Tronco abaixo do peito: o trecho mais largo da linha (os braços são trechos à parte).
	var ty: int = at.call(0.345)
	var torso: Vector2i = widest.call(ty)
	var tw := float(torso.y - torso.x)
	if tw > sw * 0.3:
		var tcx := (torso.x + torso.y) * 0.5
		out["sternum"] = rect.call(tcx - tw * 0.2, tcx + tw * 0.2, y_sh + unit * 0.7, y_sh + unit * 1.55)
		out["flank_r"] = rect.call(torso.x, tcx - tw * 0.2, y_sh + unit * 0.8, y_sh + unit * 1.7)
		out["flank_l"] = rect.call(tcx + tw * 0.2, torso.y, y_sh + unit * 0.8, y_sh + unit * 1.7)
		# Antebraços: trechos fora do tronco entre 33% e 46% da altura.
		for side: int in [-1, 1]:
			var box := Rect2()
			for y in range(at.call(0.33), at.call(0.46)):
				for s: Vector2i in spans[y]:
					var mid := (s.x + s.y) * 0.5
					if s == widest.call(y) or signf(mid - tcx) != float(side) or s.y - s.x > sw * 0.3:
						continue
					var r := Rect2(s.x, y, s.y - s.x, 1)
					box = r if box.size == Vector2.ZERO else box.merge(r)
			if box.size.y >= unit * 0.4:
				out["forearm_" + ("r" if side < 0 else "l")] = rect.call(box.position.x, box.end.x, box.position.y, box.end.y)
	# Panturrilhas: os trechos das pernas entre 78% e 90%.
	for side: int in [-1, 1]:
		var box := Rect2()
		for y in range(at.call(0.78), at.call(0.9)):
			var row: Array = spans[y]
			if row.is_empty():
				continue
			var s: Vector2i = row[0] if side < 0 else row[row.size() - 1]
			if row.size() == 1 and side > 0:
				continue
			var r := Rect2(s.x, y, s.y - s.x, 1)
			box = r if box.size == Vector2.ZERO else box.merge(r)
		if box.size.y >= unit * 0.4:
			out["calf_" + ("r" if side < 0 else "l")] = rect.call(box.position.x, box.end.x, box.position.y, box.end.y)
	return out


## Mapa da tinta cercada de pele (3.27, calibrado em 20 atletas da ESPN conferidos à mão, 19 certos):
## pele é o tom do tronco em qualquer luz; a área do corpo é a pele com os buracos fechados; tinta é o
## escuro que sai do tom de pele DENTRO dessa área. Sombra de músculo escurece sem mudar o tom;
## cinturão, bermuda e camiseta encostam no fundo e não ficam cercados de pele.
## Devolve {w, h, ink, area, frac}: `frac` é a tinta do tronco (15% a 44% da altura).
const MAP_ROWS := 400
const SKIN_CHROMA := 0.05
const INK_DARK := 0.85
const BODY_INK := 0.14


static func ink_map(photo: Image) -> Dictionary:
	if photo == null or photo.is_empty() or photo.detect_alpha() == Image.ALPHA_NONE:
		return {}
	var img := photo.duplicate() as Image
	var k := float(MAP_ROWS) / img.get_height()
	var w := maxi(8, int(img.get_width() * k))
	var h := MAP_ROWS
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	var n := w * h
	var on := PackedByteArray()
	on.resize(n)
	var lum := PackedFloat32Array()
	lum.resize(n)
	var ch := PackedVector3Array()
	ch.resize(n)
	var top := -1
	var bottom := -1
	for i in n:
		var r := data[i * 4] / 255.0
		var g := data[i * 4 + 1] / 255.0
		var b := data[i * 4 + 2] / 255.0
		var s := r + g + b + 0.001
		lum[i] = s / 3.0
		ch[i] = Vector3(r, g, b) / s
		if data[i * 4 + 3] > 127:
			on[i] = 1
			var y := i / w
			if top < 0:
				top = y
			bottom = y
	if top < 0 or bottom - top < h * 0.5:
		return {}
	var height := bottom - top
	var y0 := top + int(height * 0.15)
	var y1 := top + int(height * 0.44)
	# Tom de pele: a metade mais clara do tronco.
	var lv := PackedFloat32Array()
	for i in range(y0 * w, y1 * w):
		if on[i]:
			lv.append(lum[i])
	if lv.size() < 200:
		return {}
	lv.sort()
	var thr := lv[lv.size() / 2]
	var cr := PackedFloat32Array()
	var cg := PackedFloat32Array()
	var cb := PackedFloat32Array()
	var ll := PackedFloat32Array()
	for i in range(y0 * w, y1 * w):
		if on[i] and lum[i] > thr:
			cr.append(ch[i].x)
			cg.append(ch[i].y)
			cb.append(ch[i].z)
			ll.append(lum[i])
	for arr: PackedFloat32Array in [cr, cg, cb, ll]:
		arr.sort()
	var m := cr.size() / 2
	var tone := Vector3(cr[m], cg[m], cb[m])
	var lt := ll[m]
	var skin := PackedByteArray()
	skin.resize(n)
	for i in n:
		if on[i] and ch[i].distance_to(tone) < SKIN_CHROMA and lum[i] > 0.45 * lt:
			skin[i] = 1
	var area := _fill_holes(_erode(_erode(_dilate(_dilate(skin, w, h), w, h), w, h), w, h), w, h)
	var ink := PackedByteArray()
	ink.resize(n)
	var a_sum := 0
	var i_sum := 0
	for i in n:
		if not (area[i] and on[i]):
			area[i] = 0
			continue
		if not skin[i] and lum[i] < INK_DARK * lt:
			ink[i] = 1
		if i >= y0 * w and i < y1 * w:
			a_sum += 1
			i_sum += ink[i]
	return {"w": w, "h": h, "ink": ink, "area": area, "frac": float(i_sum) / maxf(1.0, a_sum)}


## Tinta numa região (fração da imagem) do mapa: [tinta / área, área / região].
static func ink_in(map: Dictionary, region: Rect2) -> Vector2:
	var w: int = map.w
	var h: int = map.h
	var r := Rect2i(Rect2(region.position * Vector2(w, h), region.size * Vector2(w, h))).intersection(Rect2i(0, 0, w, h))
	if r.size.x <= 0 or r.size.y <= 0:
		return Vector2.ZERO
	var ink: PackedByteArray = map.ink
	var area: PackedByteArray = map.area
	var a := 0
	var t := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := y * w + x
			a += area[i]
			t += ink[i]
	return Vector2(float(t) / maxf(1.0, a), float(a) / (r.size.x * r.size.y))


static func _dilate(src: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var out := src.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			if src[i]:
				continue
			if (x > 0 and src[i - 1]) or (x < w - 1 and src[i + 1]) or (y > 0 and src[i - w]) or (y < h - 1 and src[i + w]):
				out[i] = 1
	return out


static func _erode(src: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var out := src.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			if not src[i]:
				continue
			if x == 0 or x == w - 1 or y == 0 or y == h - 1 or not src[i - 1] or not src[i + 1] or not src[i - w] or not src[i + w]:
				out[i] = 0
	return out


## Fecha os buracos: o que o fundo, entrando pela borda, não alcança vira área.
static func _fill_holes(src: PackedByteArray, w: int, h: int) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack := PackedInt32Array()
	for x in w:
		for i: int in [x, (h - 1) * w + x]:
			if not src[i] and not seen[i]:
				seen[i] = 1
				stack.append(i)
	for y in h:
		for i: int in [y * w, y * w + w - 1]:
			if not src[i] and not seen[i]:
				seen[i] = 1
				stack.append(i)
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := i % w
		for j: int in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if j >= 0 and j < w * h and not src[j] and not seen[j]:
				seen[j] = 1
				stack.append(j)
	var out := PackedByteArray()
	out.resize(w * h)
	for i in w * h:
		out[i] = 0 if seen[i] else 1
	return out


## Tom da pele do corpo: mediana do peito.
static func _skin(photo: Image, region: Rect2) -> Color:
	var dims := Vector2(photo.get_size())
	var px: Array = []
	for j in 12:
		for i in 12:
			var p := Vector2i((region.position + region.size * Vector2((i + 0.5) / 12.0, (j + 0.5) / 12.0)) * dims)
			var c := photo.get_pixelv(p.clamp(Vector2i.ZERO, photo.get_size() - Vector2i.ONE))
			if c.a > 0.8:
				px.append(c)
	if px.size() < 20:
		return Color.TRANSPARENT
	px.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	# A metade mais clara: a tinta puxa a mediana para baixo num peito fechado.
	var sum := Color(0, 0, 0, 0)
	var lo := px.size() / 2
	var hi := px.size() * 9 / 10
	for i in range(lo, hi):
		sum += px[i]
	return sum / float(maxi(1, hi - lo))


## Quanto da região é pele (em qualquer luz) e quanto é escuro sobre pele.
static func _cover(photo: Image, region: Rect2, skin: Color) -> Vector2:
	var dims := Vector2(photo.get_size())
	var body := 0
	var skinny := 0
	var dark := 0
	var tone := Vector3(skin.r, skin.g, skin.b)
	for j in 20:
		for i in 20:
			var p := Vector2i((region.position + region.size * Vector2((i + 0.5) / 20.0, (j + 0.5) / 20.0)) * dims)
			var c := photo.get_pixelv(p.clamp(Vector2i.ZERO, photo.get_size() - Vector2i.ONE))
			if c.a < 0.8:
				continue
			body += 1
			var v := Vector3(c.r, c.g, c.b)
			var lc := maxf(v.x + v.y + v.z, 0.03)
			var lt := maxf(tone.x + tone.y + tone.z, 0.03)
			var chroma := (v / lc).distance_to(tone / lt)
			if chroma < 0.1 and lc / lt > 0.25:
				skinny += 1
				if lc / lt < 0.62:
					dark += 1
	if body < 60:
		return Vector2.ZERO
	return Vector2(float(skinny) / body, float(dark) / body)


## As tatuagens da foto no formato do visual (`look.ink`), por cima de `previous` só nas regiões
## que a foto mostra com tinta. `report` recebe o que foi visto em cada região.
static func ink_from(photo: Image, seed_value: int, age: int, female: bool, previous: Dictionary = {}, report: Dictionary = {}) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var found := zones(photo)
	if debug:
		print("zonas ", found.size(), " em ", Time.get_ticks_msec() - t0)
	if found.is_empty():
		return {}
	var chest: Rect2 = found.pec_r.merge(found.pec_l)
	var skin := _skin(photo, chest)
	if skin.a == 0.0:
		return {}
	var map := ink_map(photo)
	if map.is_empty():
		return {}
	report["corpo"] = {"frac": map.frac}
	var engine := Study.new()
	var seen := {}
	for slot: String in found:
		var region: Rect2 = found[slot]
		var cover := _cover(photo, region, skin)
		var zone := slot.get_slice("_", 0)
		var side := 1.0 if slot.ends_with("_l") else -1.0
		var held := ink_in(map, region)
		var row := {"pele": cover.x, "escuro": cover.y, "tinta": 0.0, "cerco": held.x, "area": held.y}
		report[slot] = row
		if float(map.frac) < BODY_INK or held.y < MIN_AREA or held.x < MIN_HELD:
			continue
		if cover.x < MIN_SKIN or (female and zone in InkStudio.COVERED):
			continue
		var t1 := Time.get_ticks_msec()
		var study := Study.measure(photo, region, 1)
		if debug:
			print(slot, " medida ", Time.get_ticks_msec() - t1, " ", not study.is_empty())
		if study.is_empty():
			continue
		var mask: Image = study.mask
		var n := 0
		for y in mask.get_height():
			for x in mask.get_width():
				if mask.get_pixel(x, y).a > 0.0:
					n += 1
		var ink := float(n) / float(mask.get_width() * mask.get_height())
		row["tinta"] = ink
		if ink < MIN_INK:
			continue
		var t2 := Time.get_ticks_msec()
		var ranked: Array = engine.ranked(study, zone, side, seed_value, age)
		if debug:
			print(slot, " catálogo ", Time.get_ticks_msec() - t2)
		if ranked.is_empty():
			continue
		var spec: Dictionary = (study.spec as Dictionary).duplicate()
		spec["m"] = ranked[0].m
		if bool(ranked[0].get("flip", false)):
			spec["flip"] = 1
		row["m"] = spec.m
		seen[slot] = {"zone": zone, "side": side, "spec": spec, "ink": ink}
	if seen.is_empty():
		return {}
	var out := InkStudio.clean(previous)
	# Os dois peitorais e o esterno fechados viram o peito inteiro.
	if seen.has("pec_l") and seen.has("pec_r") and float(seen.pec_l.ink) + float(seen.pec_r.ink) > 0.3 and not female:
		var wide: Array = engine.ranked(Study.measure(photo, (found.pec_r as Rect2).merge(found.pec_l), 1), "chest", 1.0, seed_value, age)
		if not wide.is_empty():
			var spec: Dictionary = (seen.pec_l.spec as Dictionary).duplicate()
			spec["m"] = wide[0].m
			out = Study.propose(out, "chest", 1.0, spec, female)
			seen.erase("pec_l")
			seen.erase("pec_r")
			seen.erase("sternum")
	for slot: String in seen:
		var s: Dictionary = seen[slot]
		out = Study.propose(out, s.zone, s.side, s.spec, female)
	return out


## As tatuagens achadas entram só onde o visual ainda não tem peça escolhida: o que veio do estudo
## à mão ou do editor fica (3.27: Charles, Topuria e Pereira perdiam as mangas desenhadas).
static func merged(current: Variant, found: Dictionary) -> Dictionary:
	var out := InkStudio.clean(current)
	var taken := func(slot: String) -> bool: return out.has(slot) and String(out[slot].get("m", "none")) != "none"
	for slot: String in InkStudio.clean(found):
		if taken.call(slot):
			continue
		if slot == "chest" and (taken.call("pec_l") or taken.call("pec_r") or taken.call("sternum")):
			continue
		if (slot.begins_with("pec") or slot == "sternum") and taken.call("chest"):
			continue
		out[slot] = found[slot]
	return InkStudio.clean(out)
