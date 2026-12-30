class_name Cinema
extends RefCounted
## Fotografia do cenário: pega o desenho em camadas e devolve um lugar com espessura e luz. A ordem das formas diz o que está na
## frente do quê; daí saem a sombra que cada coisa faz na de trás, o escuro dos cantos, a quina que pega luz, o reflexo no
## piso, a luz das lâmpadas que se espalha e as bolas de luz do que está fora de foco. Só usa imagem, então roda em qualquer thread.

const FATIA := 0.08          ## opacidade de cada forma no mapa de alturas: a soma conta quantas há embaixo
const LADO := 192
## Quanto o piso espelha em cada lugar.
const ESPELHA := {"salao": 0.42, "restaurante": 0.36, "hospital": 0.4, "aeroporto": 0.42, "estacao": 0.3, "nave": 0.4, "laboratorio": 0.36, "corredor": 0.26, "igreja": 0.26, "tribunal": 0.24, "parlamento": 0.24, "mercado": 0.32, "banheiro": 0.36,
	"cafe": 0.22, "bar": 0.24, "delegacia": 0.24, "cofre": 0.34, "cozinha": 0.26, "sala": 0.17, "escritorio": 0.2, "quarto": 0.13, "camarim": 0.2, "galpao": 0.14, "porao": 0.16}

static var _grao := _faz_grao()       ## reboco: manchas grandes e miúdas
static var _veio := _faz_veio()       ## madeira e cimento riscado, para o piso
static var _opaco := RegEx.create_from_string('stop-opacity="([0-9.]+)"')
static var _numero := RegEx.create_from_string('fill="([^"]+)"')


static func _ruido(freq: float, semente: int, oit: int) -> PackedByteArray:
	var a := FastNoiseLite.new()
	a.seed = semente
	a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	a.frequency = freq
	a.fractal_octaves = oit
	var im := a.get_seamless_image(LADO, LADO)
	im.convert(Image.FORMAT_L8)
	return im.get_data()


static func _faz_grao() -> PackedFloat32Array:
	var a := _ruido(0.02, 5, 5)
	var b := _ruido(0.16, 9, 3)
	var v := PackedFloat32Array(); v.resize(a.size())
	for i in a.size(): v[i] = (a[i] - 128) / 128.0 * 0.6 + (b[i] - 128) / 128.0 * 0.4
	return v


static func _faz_veio() -> PackedFloat32Array:
	var a := _ruido(0.05, 21, 4)
	var v := PackedFloat32Array(); v.resize(a.size())
	for j in LADO:
		for i in LADO: v[j * LADO + i] = (a[j * LADO + (i / 7) % LADO] - 128) / 128.0
	return v


## O mapa de alturas do cenário: cada forma cheia sobe um degrau; brilho, vidro e fumaça não contam.
static func _alturas(s: Svg, w: int, h: int, vb: Rect2) -> PackedFloat32Array:
	var cheios := {}
	for d in s.defs:
		if not d.begins_with("<linearGradient") and not d.begins_with("<radialGradient"): continue
		var ok := true
		for q in _opaco.search_all(d): if float(q.strings[1]) < 0.9: ok = false
		if ok: cheios[d.get_slice('"', 1)] = true
	var f := Svg.new()
	f.defs = s.defs
	for x in s.corpo:
		if x.begins_with("<g") or x.begins_with("</g"):
			f.corpo.append(x)
			continue
		if not x.begins_with("<path") or x.contains("fill-opacity") or x.contains("stroke-opacity"): continue
		var q := _numero.search(x)
		if q == null: continue
		var c := q.strings[1]
		if c == "none": f.corpo.append(x.left(x.find(" fill=")) + ' fill="none" stroke="#ffffff" stroke-opacity="%s"' % (FATIA * 0.6) + x.substr(x.find(" stroke-width")))
		elif c.begins_with("#") or cheios.has(c.trim_prefix("url(#").trim_suffix(")")): f.corpo.append(x.replace(q.strings[0], 'fill="#ffffff" fill-opacity="%s"' % FATIA))
	f.corpo.insert(0, '<path d="%s" fill="#000000"/>' % Svg.ret(vb.position.x - 1, vb.position.y - 1, vb.size.x + 2, vb.size.y + 2))
	var im := f.imagem(w, h, vb, false)
	im.convert(Image.FORMAT_RF)
	var z := im.get_data().to_float32_array()
	var k := 1.0 / -log(1.0 - FATIA)
	for i in z.size(): z[i] = minf(-log(maxf(1.0 - z[i], 0.05)) * k, 9.0)
	return z


## Revela o cenário já desenhado em im. piso: altura da folha onde a parede encontra o chão, ou 0 em externa.
static func revela(im: Image, s: Svg, vb: Rect2, set_: String, lado: float, semente: int, piso := 0.0) -> void:
	var W := im.get_width()
	var H := im.get_height()
	if W < 90: return
	var w := clampi(int(W * 0.62), 90, 720) if W > 420 else W
	var h := int(round(float(w) * H / W))
	var z := _alturas(s, w, h, vb)
	var passo := vb.size.x / w
	var grosso := 0.011
	for i in z.size(): z[i] *= grosso
	var lp := Vector3(-0.5 * lado, -0.62, 0.6).normalized()
	var som := Relevo._sombras(z, w, h, passo, lp)
	for i in som.size(): som[i] = smoothstep(0.001, 0.012, som[i])
	som = Molde._borra(som, w, h, 1)
	var liso := Molde._borra(z, w, h, 1) if w > 200 else z
	var perto := Molde._borra(z, w, h, maxi(1, int(log(w * 0.012) / log(2.0))))
	var longe := Molde._borra(z, w, h, maxi(2, int(log(w * 0.05) / log(2.0))))
	# Quem acende o lugar é o que já está claro no desenho: janela, lâmpada, letreiro. A luz dele chega longe.
	var pq: Image = im.duplicate()
	pq.convert(Image.FORMAT_RGBA8)
	var mw := 64
	var mh := 36
	pq.resize(mw * 4, mh * 4, Image.INTERPOLATE_BILINEAR)
	var pb := pq.get_data()
	var fb := PackedFloat32Array(); fb.resize(mw * mh * 16 * 3)
	for i in mw * mh * 16:
		var l := (pb[i * 4] * 0.3 + pb[i * 4 + 1] * 0.59 + pb[i * 4 + 2] * 0.11) / 255.0
		var k := smoothstep(0.6, 0.95, l)
		for c in 3: fb[i * 3 + c] = pb[i * 4 + c] / 255.0 * k
	var bri := Image.create_from_data(mw * 4, mh * 4, false, Image.FORMAT_RGBF, fb.to_byte_array())
	var aceso: Image = bri.duplicate()
	aceso.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var ac := aceso.get_data().to_float32_array()
	var halo := PackedFloat32Array(); halo.resize(w * h * 3)
	for n in [[mw, mh, 0.9], [16, 9, 1.25], [6, 4, 1.1]]:
		var q: Image = bri.duplicate()
		while q.get_width() > int(n[0]) * 2: q.shrink_x2()
		q.resize(n[0], n[1], Image.INTERPOLATE_BILINEAR)
		q.resize(w, h, Image.INTERPOLATE_CUBIC)
		var v := q.get_data().to_float32_array()
		var p: float = n[2]
		for i in v.size(): halo[i] += maxf(v[i], 0.0) * p
	var yp := int((piso - vb.position.y) / vb.size.y * h) if piso > 0.0 else h + 9
	var esc := PackedByteArray(); esc.resize(w * h * 4)
	var cla := PackedByteArray(); cla.resize(w * h * 4)
	var sx := semente % LADO
	var lim := 0.5 / passo
	var cx := w * (0.5 - 0.08 * lado)
	for j in h:
		var v := float(j) / h
		var no_chao := j >= yp
		var fundo := (j - yp + 1.0) / maxf(h - yp, 1.0)
		var persp := 1.0 / (0.16 + 0.84 * fundo) if no_chao else 1.0
		var canto := exp(-absf(j - yp) / (h * 0.05)) if piso > 0.0 else 0.0
		for i in w:
			var q := j * w + i
			var zz := z[q]
			var gx := (liso[q - 1 if i > 0 else q] - liso[q + 1 if i < w - 1 else q]) * lim
			var gy := (liso[q - w if j > 0 else q] - liso[q + w if j < h - 1 else q]) * lim
			var quina := clampf(-(gx * lp.x + gy * lp.y) * -1.0, -0.55, 0.7)
			var tex: float
			if no_chao:
				var fx := int((i - w * 0.5) * persp * 0.62 * 640.0 / w + sx + 4000) % LADO
				var fz := int(persp * 170.0) % LADO
				tex = _veio[fx * LADO + fz] * 0.13 + _grao[fz * LADO + fx] * 0.05
			else:
				var e := 640.0 / w
				tex = _grao[(int(j * e * 0.8) % LADO) * LADO + (int(i * e * 0.8) + sx) % LADO] * 0.1
			var oc := clampf(1.0 - maxf(0.0, perto[q] - zz) * 16.0 - maxf(0.0, longe[q] - zz) * 7.0, 0.35, 1.0) * (1.0 - 0.36 * canto)
			var cai := 1.0 - 0.3 * smoothstep(0.35, 0.0, v) - 0.26 * smoothstep(0.45, 1.0, absf(i - cx) / (w * 0.56))
			var hr := halo[q * 3]
			var hg := halo[q * 3 + 1]
			var hb := halo[q * 3 + 2]
			var hl := (hr + hg + hb) / 3.0
			var l := cai * oc * (1.0 - 0.52 * som[q] * (1.0 - minf(hl * 0.7, 0.6))) * (1.0 + quina * 0.5 + tex) * (0.98 + minf(hl * 0.75, 0.6))
			l = lerpf(l, maxf(l, 1.0), minf(maxf(ac[q * 3], ac[q * 3 + 1]) * 1.2, 1.0))      # o que é luz não escurece
			var o := q * 4
			if l < 1.0:
				esc[o] = 6; esc[o + 1] = 5; esc[o + 2] = 14
				esc[o + 3] = int(clampf(1.0 - l, 0.0, 0.93) * 255.0)
			var m := maxf(hr, maxf(hg, maxf(hb, 0.001)))
			cla[o] = int(255.0 * lerpf(1.0, hr / m, 0.85)); cla[o + 1] = int(255.0 * lerpf(1.0, hg / m, 0.85)); cla[o + 2] = int(255.0 * lerpf(1.0, hb / m, 0.85))
			cla[o + 3] = int(255.0 * clampf(maxf(l - 1.0, 0.0) * 0.5 + minf(hl * 0.24, 0.36), 0.0, 0.7))
	var tudo := Rect2i(0, 0, W, H)
	for b in [esc, cla]:
		var q := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
		if w != W: q.resize(W, H, Image.INTERPOLATE_CUBIC)
		im.blend_rect(q, tudo, Vector2i.ZERO)
	if piso > 0.0: _reflete(im, int((piso - vb.position.y) / vb.size.y * H), ESPELHA.get(set_, 0.18), semente)


## O piso devolve a parede de cabeça para baixo: nítido perto da parede, tremido e fraco perto da câmera.
static func _reflete(im: Image, y0: int, forca: float, semente: int) -> void:
	var W := im.get_width()
	var a := im.get_height() - y0
	if a < 8 or y0 < 16: return
	var alto := mini(y0, int(a * 1.35))
	var q := im.get_region(Rect2i(0, y0 - alto, W, alto))
	q.flip_y()
	q.resize(maxi(W / 5, 8), maxi(a / 2, 4), Image.INTERPOLATE_TRILINEAR)      # borra mais de lado do que de cima a baixo
	q.resize(W, a, Image.INTERPOLATE_CUBIC)
	q.convert(Image.FORMAT_RGBA8)
	var m := PackedByteArray(); m.resize(64 * 32 * 2)
	for j in 32:
		var t := j / 31.0
		for i in 64:
			var n := _grao[((j * 9 + semente) % LADO) * LADO + (i * 3) % LADO]
			m[(j * 64 + i) * 2] = 255
			m[(j * 64 + i) * 2 + 1] = int(255.0 * clampf(forca * (1.0 - 0.72 * t) * (1.0 + 0.5 * n), 0.0, 1.0))
	var ma := Image.create_from_data(64, 32, false, Image.FORMAT_LA8, m)
	ma.resize(W, a, Image.INTERPOLATE_BILINEAR)
	ma.convert(Image.FORMAT_RGBA8)
	# alfa da máscara na imagem refletida
	var d := q.get_data()
	var md := ma.get_data()
	for i in range(3, d.size(), 4): d[i] = md[i]
	im.blend_rect(Image.create_from_data(W, a, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, W, a), Vector2i(0, y0))


## Um ponto de luz sozinho. Letreiro comprido, janela e tubo de neon ficam só fora de foco, sem virar um colar de bolinhas.
static func _solta(g: PackedByteArray, w: int, h: int, x: int, y: int, luz: float) -> bool:
	var claros := 0
	for i in 12:
		var q := Vector2i((Vector2(x, y) + Vector2.from_angle(i * TAU / 12.0) * 7.0).round())
		if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h: continue
		var o := (q.y * w + q.x) * 4
		if (g[o] * 0.3 + g[o + 1] * 0.59 + g[o + 2] * 0.11) / 255.0 > luz * 0.74: claros += 1
	return claros == 0


## Desfoque de lente: além de borrar, cada ponto aceso vira um disco com a borda um pouco mais clara.
static func desfoca(im: Image, foco: float) -> void:
	var W := im.get_width()
	var H := im.get_height()
	var raio := foco * W
	var antes: Image = im.duplicate()
	Luz.desfoca(im, foco * 0.8)
	if raio < 7.0: return
	raio = minf(raio * 1.05, W * 0.035)
	var cel := maxi(int(raio * 0.8), 5)
	var gw := W / cel
	var gh := H / cel
	antes.resize(gw * 3, gh * 3, Image.INTERPOLATE_BILINEAR)
	var g := antes.get_data()
	var luzes := []
	for y in gh:
		for x in gw:
			var melhor := 0.0
			var onde := 0
			for k in 9:
				var o := ((y * 3 + k / 3) * gw * 3 + x * 3 + k % 3) * 4
				var l := (g[o] * 0.3 + g[o + 1] * 0.59 + g[o + 2] * 0.11) / 255.0
				if l > melhor:
					melhor = l
					onde = o
			var soma := 0.0
			for k in 9:
				var o := ((y * 3 + k / 3) * gw * 3 + x * 3 + k % 3) * 4
				soma += (g[o] * 0.3 + g[o + 1] * 0.59 + g[o + 2] * 0.11) / 255.0
			if melhor > 0.66 and melhor - soma / 9.0 > 0.16 and _solta(g, gw * 3, gh * 3, x * 3 + 1, y * 3 + 1, melhor): luzes.append([melhor - soma / 18.0, Vector2(x + 0.5, y + 0.5) * cel, Color8(g[onde], g[onde + 1], g[onde + 2])])
	# Fileira de pontos claros é um tubo ou uma beirada, não uma lâmpada.
	luzes = luzes.filter(func(a): return luzes.reduce(func(n, b): return n + int((a[1] as Vector2).distance_squared_to(b[1]) < cel * cel * 9.5), 0) < 3)
	if luzes.is_empty(): return
	luzes.sort_custom(func(a, b): return a[0] > b[0])
	var cam := PackedByteArray(); cam.resize(W * H * 4)
	var postos := PackedVector2Array()
	for q in luzes.slice(0, 160):
		var o: Vector2 = q[1]
		var junto := false
		for v in postos: if v.distance_squared_to(o) < raio * raio * 1.3: junto = true
		if junto or postos.size() > 46: continue
		postos.append(o)
		var c: Color = (q[2] as Color).lightened(0.12)
		var f := clampf(float(q[0]) * 0.62, 0.1, 0.5)
		for y in range(maxi(int(o.y - raio), 0), mini(int(o.y + raio) + 1, H)):
			for x in range(maxi(int(o.x - raio), 0), mini(int(o.x + raio) + 1, W)):
				var t := Vector2(x + 0.5, y + 0.5).distance_to(o) / raio
				if t > 1.0: continue
				var al := f * (0.66 + 0.34 * smoothstep(0.62, 0.92, t)) * (1.0 - smoothstep(0.92, 1.0, t))
				var k := (y * W + x) * 4
				var b := cam[k + 3] / 255.0
				var n := 1.0 - (1.0 - b) * (1.0 - al)
				var m := al / maxf(n, 0.001)
				cam[k] = int(lerpf(cam[k], c.r * 255.0, m)); cam[k + 1] = int(lerpf(cam[k + 1], c.g * 255.0, m)); cam[k + 2] = int(lerpf(cam[k + 2], c.b * 255.0, m))
				cam[k + 3] = int(n * 255.0)
	im.blend_rect(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, cam), Rect2i(0, 0, W, H), Vector2i.ZERO)


## A sombra larga que a pessoa deixa na parede e no chão atrás dela.
static func sombra_de_gente(im: Image, marcas: Array, caixa: Rect2, lado: float, perto: bool) -> void:
	var s := Svg.new()
	for q in marcas:
		var k: float = q[3]
		if k > 0.4: continue
		var o := Vector2(q[1], q[2]) + Vector2(1.5 * k * lado, 0.5 * k)
		var f := 0.4 if perto else 0.3
		s.borrao(o, k * 1.5, k * 1.75, Color(0.01, 0.01, 0.03, f))
		s.borrao(o + Vector2(0.25 * k * lado, 4.6 * k), k * 3.5, k * 4.0, Color(0.01, 0.01, 0.03, f))
	if s.corpo.is_empty(): return
	var a := s.imagem(im.get_width() / 2, im.get_height() / 2, caixa, false)
	a.convert(Image.FORMAT_RGBA8)
	a.resize(im.get_width(), im.get_height(), Image.INTERPOLATE_BILINEAR)
	im.blend_rect(a, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
