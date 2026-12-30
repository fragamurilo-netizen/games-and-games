class_name Impressao
extends RefCounted
## Técnicas de impressão e de ateliê aplicadas à arte inteira da capa: xilogravura, retícula, água-forte, carvão, aquarela...
## Trabalham na imagem pronta, sem as letras (ou por cima delas, em TUDO). c é a paleta da capa: escuro, meio, claro, destaque.

const NOMES := {"": "Impressão normal", "xilo": "Xilogravura", "gravura": "Água-forte", "pontos": "Retícula de gibi", "chapada": "Tinta chapada", "carvao": "Carvão", "aquarela": "Aquarela", "risografia": "Risografia", "xerox": "Fotocópia", "mosaico": "Mosaico", "pixels": "Pixels", "fita": "Fita de vídeo", "linhas": "Linhas de TV", "tapecaria": "Bordado"}
const TUDO := ["risografia", "xerox", "fita", "linhas"]   ## passam por cima das letras também


static func _tabela(f: Callable) -> PackedInt32Array:
	var v := PackedInt32Array()
	for i in 256: v.append(int(f.call(i / 255.0)))
	return v


static func _rampa(cs: Array, l: float) -> Color:
	var x := clampf(l, 0.0, 1.0) * (cs.size() - 1)
	var i := mini(int(x), cs.size() - 2)
	return (cs[i] as Color).lerp(cs[i + 1], x - i)


## Menos detalhe, sem laço em GDScript: encolhe e estica.
static func _simples(im: Image, lado: int) -> Image:
	var q: Image = im.duplicate()
	var w := im.get_width()
	var h := im.get_height()
	if w > lado:
		q.resize(lado, int(lado * float(h) / w), Image.INTERPOLATE_LANCZOS)
		q.resize(w, h, Image.INTERPOLATE_CUBIC)
	return q


static func _ruidos() -> PackedByteArray:
	if _nz.is_empty():
		_trava.lock()
		if _nz.is_empty():
			var r := RandomNumberGenerator.new()
			r.seed = 11
			var v := PackedByteArray()
			v.resize(65536)
			for i in 65536: v[i] = r.randi() & 255
			_nz = v
		_trava.unlock()
	return _nz


static var _nz := PackedByteArray()
static var _trava := Mutex.new()


static func aplica(im: Image, nome: String, c: Array, semente := 1) -> void:
	if nome == "" or not NOMES.has(nome): return
	im.convert(Image.FORMAT_RGBA8)
	match nome:
		"xilo": _riscado(im, c, 1)
		"gravura": _riscado(im, c, 2)
		"tapecaria": _bordado(im, c)
		"pontos": _pontos(im, c)
		"chapada": _chapada(im, c)
		"carvao": _carvao(im, c)
		"aquarela": _aquarela(im, c, semente)
		"risografia": _riso(im, c)
		"xerox": _xerox(im)
		"mosaico": _mosaico(im, c)
		"pixels": _pixels(im, c)
		"fita": _fita(im, semente)
		"linhas": _linhas(im)


## Luz de cada ponto já com mais contraste, de 0 a 255.
static func _luzes(im: Image, forca := 1.35) -> PackedByteArray:
	var q: Image = im.duplicate()
	q.convert(Image.FORMAT_L8)
	var d := q.get_data()
	var hist := PackedInt32Array()
	hist.resize(256)
	for i in range(0, d.size(), 7): hist[d[i]] += 1
	var n := 0
	var tot := d.size() / 7
	var a := 0
	var b := 255
	for i in 256:
		n += hist[i]
		if n < tot * 0.03: a = i
		if n < tot * 0.95: b = i
	var t := _tabela(func(x): return 255.0 * clampf(((x * 255.0 - a) / maxf(b - a, 24.0) - 0.5) * forca + 0.5, 0.0, 1.0))
	for i in d.size(): d[i] = t[d[i]]
	return d


## Entalhe na madeira (1) ou traço cruzado na chapa de cobre (2). A cor de destaque sobrevive como segunda tinta.
static func _riscado(im: Image, c: Array, modo: int) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(_simples(im, 260 if modo == 1 else 420), 1.5)
	var d := im.get_data()
	var p := maxf(w / (92.0 if modo == 1 else 150.0), 2.2)
	var onda := PackedFloat32Array()
	for x in w: onda.append(p * (0.9 * sin(x * 0.021 * 900.0 / w) + 0.5 * sin(x * 0.057 * 900.0 / w + 1.7)))
	var tri := PackedInt32Array()   # altura da madeira ao longo de um sulco
	for i in 64: tri.append(int(absf(i / 32.0 - 1.0) * 255.0))
	var esc: Color = c[0].darkened(0.35)
	var pap: Color = c[2].lerp(Color("f6efdc"), 0.35)
	var dq: Color = c[3]
	var E_ := [esc.r8, esc.g8, esc.b8]
	var P_ := [pap.r8, pap.g8, pap.b8]
	var D_ := [dq.r8, dq.g8, dq.b8]
	var e0: int = E_[0]; var e1: int = E_[1]; var e2: int = E_[2]
	var p0: int = P_[0]; var p1: int = P_[1]; var p2: int = P_[2]
	var d0: int = D_[0]; var d1: int = D_[1]; var d2: int = D_[2]
	var pb := dq.s < 0.2
	var k := 64.0 / p
	for y in h:
		var i := y * w
		for x in w:
			var v := l[i]
			var tinta := false
			if modo == 1:
				tinta = v < 46 or (v < 205 and tri[int((y + onda[x]) * k) & 63] > v + 24)
			else:
				tinta = v < 26 or (v < 222 and tri[int((y + x * 0.6 + onda[x] * 0.4) * k) & 63] > v + 34) or (v < 120 and tri[int((y - x * 0.7) * k) & 63] > v + 96)
			var j := i * 4
			if tinta:
				d[j] = e0; d[j + 1] = e1; d[j + 2] = e2
			elif not pb and absi(d[j] - d0) + absi(d[j + 1] - d1) + absi(d[j + 2] - d2) < 120:
				d[j] = d0; d[j + 1] = d1; d[j + 2] = d2
			else:
				d[j] = p0; d[j + 1] = p1; d[j + 2] = p2
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Pontos de gráfica: a cor fica viva dentro do ponto e o papel aparece entre eles.
static func _pontos(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(im, 1.2)
	var base := _simples(im, 300)
	var d := base.get_data()
	var pap: Color = c[2].lightened(0.25)
	var p0 := pap.r8; var p1 := pap.g8; var p2 := pap.b8
	var esc: Color = c[0].darkened(0.3)
	var e0 := esc.r8; var e1 := esc.g8; var e2 := esc.b8
	var p := maxf(w / 105.0, 3.0)
	var raio := PackedInt32Array()   # distância ao centro do ponto numa célula de 32 por 32
	for y in 32: for x in 32: raio.append(int(Vector2(x - 15.5, y - 15.5).length() * 11.6))
	var k := 32.0 / p * 0.7071
	# cor mais viva e em poucos degraus
	var t := _tabela(func(x): return 255.0 * clampf((roundf(x * 5.0) / 5.0 - 0.5) * 1.25 + 0.54, 0.0, 1.0))
	for y in h:
		var i := y * w
		for x in w:
			var j := i * 4
			var v := l[i]
			if v < 34:
				d[j] = e0; d[j + 1] = e1; d[j + 2] = e2
			elif raio[((int((y - x) * k) & 31) << 5) + (int((x + y) * k) & 31)] > 268 - v:
				d[j] = p0; d[j + 1] = p1; d[j + 2] = p2
			else:
				d[j] = t[d[j]]; d[j + 1] = t[d[j + 1]]; d[j + 2] = t[d[j + 2]]
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Quatro ou cinco tintas lisas, com os contornos arredondados de quem cortou máscara à mão.
static func _chapada(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(_simples(im, 200), 1.25)
	var cs: Array = c.duplicate()
	cs.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	cs = [cs[0].darkened(0.25), cs[1], cs[2], cs[3], cs[3].lightened(0.35)]
	var d := im.get_data()
	var fx := PackedInt32Array()
	for i in 256: fx.append(0 if i < 58 else (1 if i < 112 else (2 if i < 168 else (3 if i < 226 else 4))))
	var R := PackedInt32Array(); var G := PackedInt32Array(); var B := PackedInt32Array()
	for q in cs: R.append(q.r8); G.append(q.g8); B.append(q.b8)
	for i in l.size():
		var q := fx[l[i]]
		var j := i * 4
		d[j] = R[q]; d[j + 1] = G[q]; d[j + 2] = B[q]
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


static func _carvao(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(im, 1.5)
	var nz := _ruidos()
	var d := im.get_data()
	var esc: Color = c[0].lerp(Color("1b1918"), 0.6)
	var pap: Color = c[2].lerp(Color("efe7d6"), 0.5)
	var R := _tabela(func(x): return esc.lerp(pap, x).r8)
	var G := _tabela(func(x): return esc.lerp(pap, x).g8)
	var B := _tabela(func(x): return esc.lerp(pap, x).b8)
	var k := maxf(620.0 / w, 1.0)
	for y in h:
		var i := y * w
		var ly := int(y * k)
		for x in w:
			var lx := int(x * k)
			# grão do papel mais risco inclinado da barra
			var n := (nz[((ly & 255) << 8) + (lx & 255)] + nz[(((ly + lx) & 255) << 8) + 7] * 2) / 3
			var v := l[i]
			v = clampi(v + (n - 118) * (300 - v) / 420, 0, 255)
			var j := i * 4
			d[j] = R[v]; d[j + 1] = G[v]; d[j + 2] = B[v]
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Mancha de aguada: contorno que escorre, tinta mais escura na beirada e papel nas bordas da folha.
static func _aquarela(im: Image, c: Array, semente: int) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var f := FastNoiseLite.new()
	f.seed = semente
	f.frequency = 0.02
	f.fractal_octaves = 3
	var n := f.get_image(200, 300)
	n.resize(w, h, Image.INTERPOLATE_CUBIC)
	n.convert(Image.FORMAT_L8)
	var nd := n.get_data()
	var nz := _ruidos()
	var a := _simples(im, 340).get_data()
	var m := _simples(im, 46).get_data()
	var d := im.get_data()
	var pap: Color = c[2].lerp(Color("fbf6ea"), 0.7)
	var p0 := pap.r8; var p1 := pap.g8; var p2 := pap.b8
	var ampl := w / 46.0
	var tam := w * h
	for y in h:
		var i := y * w
		var by := minf(y, h - 1 - y) / w * 256.0
		for x in w:
			var q := nd[i]
			var o := clampi(i + int((q - 128) * ampl / 128.0) + int((nd[(i + 4099) % tam] - 128) * ampl / 128.0) * w, 0, tam - 1) * 4
			var j := i * 4
			var borda := minf(minf(x, w - 1 - x) / w * 256.0, by)
			var tinta := clampi(int((borda + (q - 128) * 0.35 - 3.0) * 26.0), 0, 256)   # quanto a tinta chegou até aqui
			if tinta > 0:
				tinta = tinta * (206 + (nz[(i * 3) & 65535] >> 4) + (q >> 3)) >> 8
			var g := 256 - tinta
			for k in 3:
				var v: int = a[o + k] + (a[o + k] - m[o + k]) / 3   # reforça a beirada da mancha
				d[j + k] = clampi((clampi(v + 14, 0, 255) * tinta + ([p0, p1, p2][k] as int) * g) >> 8, 0, 255)
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Duas tintas que não casam direito, com granulado.
static func _riso(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(im, 1.15)
	var nz := _ruidos()
	var d := im.get_data()
	var pap := Color("f3ecdc").lerp(c[2], 0.3)
	var ta: Color = c[0].lerp(c[1], 0.45)
	var tb: Color = c[3] if c[3].s > 0.25 else c[1]
	var sx := maxi(1, w / 130)
	var tam := w * h
	var AR := _tabela(func(x): return 256.0 * lerpf(1.0, ta.r, x)); var AG := _tabela(func(x): return 256.0 * lerpf(1.0, ta.g, x)); var AB := _tabela(func(x): return 256.0 * lerpf(1.0, ta.b, x))
	var BR := _tabela(func(x): return 256.0 * lerpf(1.0, tb.r, x)); var BG := _tabela(func(x): return 256.0 * lerpf(1.0, tb.g, x)); var BB := _tabela(func(x): return 256.0 * lerpf(1.0, tb.b, x))
	var p0 := pap.r8; var p1 := pap.g8; var p2 := pap.b8
	var k := maxf(700.0 / w, 1.0)
	for y in h:
		var i := y * w
		var ly := (int(y * k) & 255) << 8
		for x in w:
			var n := nz[ly + (int(x * k) & 255)]
			var va := 255 - l[i]
			var vb := 255 - l[mini(i + sx + sx * w, tam - 1)]
			va = 255 if va > 200 else (0 if va < 74 else clampi((va - 74) * 2 - n + 90, 0, 255))
			vb = clampi((vb - 26) * 3 - n + 60, 0, 235) if vb < 214 else 120
			var j := i * 4
			d[j] = p0 * AR[va] * BR[vb] >> 16
			d[j + 1] = p1 * AG[va] * BG[vb] >> 16
			d[j + 2] = p2 * AB[va] * BB[vb] >> 16
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


static func _xerox(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var l := _luzes(im, 2.1)
	var nz := _ruidos()
	var d := im.get_data()
	var k := maxf(800.0 / w, 1.0)
	for y in h:
		var i := y * w
		var ly := (int(y * k) & 255) << 8
		var faixa := (nz[(y * 97 / h * 31) & 65535] - 128) / 9
		for x in w:
			var n := nz[ly + (int(x * k) & 255)]
			var v := clampi(l[i] + faixa + (n - 128) / 3, 14, 240)
			if n > 253: v = 240
			var j := i * 4
			d[j] = v; d[j + 1] = v; d[j + 2] = v * 250 >> 8
			i += 1
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Pastilhas com rejunte.
static func _mosaico(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var n := 58
	var q: Image = im.duplicate()
	q.adjust_bcs(1.06, 1.12, 1.25)
	q.resize(n, int(n * float(h) / w), Image.INTERPOLATE_LANCZOS)
	var m := q.get_height()
	var nz := _ruidos()
	for y in m: for x in n:
		var g := (nz[(y * 251 + x * 17) & 65535] - 128) / 128.0
		var cor := q.get_pixel(x, y)
		q.set_pixel(x, y, cor.lightened(g * 0.14) if g > 0 else cor.darkened(-g * 0.16))
	q.resize(w, h, Image.INTERPOLATE_NEAREST)
	im.blit_rect(q, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var esp := maxi(1, w / 420)
	var rej: Color = c[0].darkened(0.35)
	for x in n: im.fill_rect(Rect2i(x * w / n, 0, esp, h), rej)
	for y in m: im.fill_rect(Rect2i(0, y * h / m, w, esp), rej)


static func _pixels(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var n := 96
	var q: Image = im.duplicate()
	q.adjust_bcs(1.05, 1.2, 1.2)
	q.resize(n, int(n * float(h) / w), Image.INTERPOLATE_LANCZOS)
	var pal := []
	for i in 10: pal.append(_rampa([c[0].darkened(0.4), c[0], c[1], c[1].lerp(c[2], 0.5), c[2]], i / 9.0))
	pal.append_array([c[3], c[3].darkened(0.3), c[3].lightened(0.3)])
	for y in q.get_height(): for x in n:
		var p := q.get_pixel(x, y)
		var gd := (([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y & 3) * 4 + (x & 3)] as float) / 16.0 - 0.5) * 0.09
		var melhor: Color = pal[0]
		var dm := 9.0
		for z in pal:
			var t: float = absf(p.r + gd - z.r) + absf(p.g + gd - z.g) * 1.3 + absf(p.b + gd - z.b)
			if t < dm:
				dm = t
				melhor = z
		q.set_pixel(x, y, melhor)
	q.resize(w, h, Image.INTERPOLATE_NEAREST)
	im.blit_rect(q, Rect2i(0, 0, w, h), Vector2i.ZERO)


static func _bordado(im: Image, c: Array) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var n := 110
	var q: Image = im.duplicate()
	q.adjust_bcs(1.05, 1.1, 1.3)
	q.resize(n, int(n * float(h) / w), Image.INTERPOLATE_LANCZOS)
	q.resize(w, h, Image.INTERPOLATE_NEAREST)
	var d := q.get_data()
	var p := float(w) / n
	var esc := PackedInt32Array()   # um ponto em cruz de 16 por 16
	for y in 16: for x in 16:
		var a := minf(absf(x - y), absf(15 - x - y))
		esc.append(int(256.0 * (1.12 - 0.09 * a if a < 3.5 else 0.42)))
	var k := 16.0 / p
	for y in h:
		var j := y * w * 4
		var ly := (int(y * k) & 15) << 4
		for x in w:
			var g := esc[ly + (int(x * k) & 15)]
			d[j] = mini(255, d[j] * g >> 8); d[j + 1] = mini(255, d[j + 1] * g >> 8); d[j + 2] = mini(255, d[j + 2] * g >> 8)
			j += 4
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Fita gasta: cores que escorregam para o lado e linhas arrastadas.
static func _fita(im: Image, semente: int) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var a := im.get_data()
	var d := a.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var sx := maxi(1, w / 110)
	var des := PackedInt32Array()
	des.resize(h)
	for i in 5:
		var y0 := r.randi() % h
		var n := r.randi_range(h / 90, h / 26)
		var v := int(r.randf_range(-0.06, 0.06) * w)
		for y in range(y0, mini(h, y0 + n)): des[y] = v + (r.randi() % (sx + 1))
	for y in h:
		var b := y * w * 4
		var o := des[y]
		var esc := 232 if (y * 480 / h) & 1 else 256
		for x in w:
			var j := b + x * 4
			d[j] = mini(255, a[b + clampi(x + o + sx, 0, w - 1) * 4] * esc >> 8)
			d[j + 1] = mini(255, a[b + clampi(x + o, 0, w - 1) * 4 + 1] * esc >> 8)
			d[j + 2] = mini(255, a[b + clampi(x + o - sx, 0, w - 1) * 4 + 2] * esc >> 8)
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


static func _linhas(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var n := 240
	var alt := maxi(1, h / n / 2)
	var faixa := Image.create_empty(w, alt, false, Image.FORMAT_RGBA8)
	faixa.fill(Color(0, 0, 0, 0.26))
	for i in n: im.blend_rect(faixa, Rect2i(0, 0, w, alt), Vector2i(0, i * h / n))
	Luz.fulgor(im, 0.55, 0.5)
