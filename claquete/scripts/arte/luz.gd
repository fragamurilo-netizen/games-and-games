class_name Luz
extends RefCounted
## Luz, ar e tinta. Trabalha sobre a imagem já desenhada, para capas e quadros de cena: ilumina figuras recortadas,
## desfoca o que está longe, espalha brilho, escurece cantos, pinta com pincel e solta neve, brasa ou névoa na frente.

const NOMES := {"nenhuma": "Sem luz própria", "estudio": "Estúdio, macia", "cinema": "De lado, dramática", "contra": "Contraluz", "baixo": "De baixo", "neon": "Duas cores"}
const CLIMAS := {"": "Nada na frente", "feixes": "Feixes de luz", "po": "Poeira na luz", "brasas": "Brasas", "neve": "Neve", "chuva": "Chuva", "nevoa": "Névoa", "petalas": "Pétalas", "confete": "Confete", "luzes": "Luzes desfocadas"}


## Quanto a luz precisa subir para um rosto escuro nunca sumir no contraluz.
static func clareia(p: Image, o: Vector2, raio: float) -> float:
	var lum := 0.0
	var nl := 0
	for i in 25:
		var q := Vector2i(o + Vector2((i % 5 - 2) * 0.2, (i / 5 - 1.6) * 0.24) * raio)
		if q.x >= 0 and q.y >= 0 and q.x < p.get_width() and q.y < p.get_height():
			var z := p.get_pixelv(q)
			if z.a > 0.5:
				lum += z.get_luminance()
				nl += 1
	return 1.0 if nl == 0 else clampf(0.36 / maxf(lum / nl, 0.02), 1.0, 1.9)


## Ilumina uma figura recortada. o e raio: centro e tamanho da cabeça em pontos da imagem. lado: de onde vem a luz (-1 ou 1). sobe_: o ganho já medido no rosto. aresta: força do contorno aceso.
static func banha(p: Image, nome: String, c: Array, o: Vector2, raio: float, lado: float, cinza := false, forca := 1.0, sobe_ := -1.0, aresta := 1.0) -> void:
	if nome in ["", "nenhuma"] or raio < 1.0: return
	p.convert(Image.FORMAT_RGBA8)
	var w := p.get_width()
	var h := p.get_height()
	var usado := p.get_used_rect()
	if usado.size.x < 2: return
	var esc := _tinta(c[0].lerp(c[1], 0.35), 0.5)
	var cla := _tinta(c[2], 1.12)
	var con: Color = c[3].lightened(0.25)
	var dir := Vector2(lado * 0.86, -0.5)
	var borda := 0.75
	match nome:
		"estudio":
			esc = _tinta(c[1], 0.72)
			borda = 0.25
		"contra":
			esc = _tinta(c[0].lerp(c[1], 0.5), 0.36)
			cla = _tinta(c[2], 0.72)
			con = c[2].lightened(0.3)
			borda = 1.25
		"baixo":
			dir = Vector2(lado * 0.25, 0.97)
			esc = _tinta(c[0].lerp(c[1], 0.3), 0.26)
			cla = _tinta(c[3].lerp(c[2], 0.5), 1.1)
			borda = 0.4
		"neon":
			esc = _tinta(c[1].lerp(c[3], 0.65), 0.72)
			cla = _tinta(c[2], 1.05)
			borda = 1.1
	if cinza:
		esc = _cinza(esc); cla = _cinza(cla); con = _cinza(con)
	var sobe := sobe_ if sobe_ > 0.0 else clareia(p, o, raio)
	esc *= sobe
	cla *= sqrt(sobe)
	borda *= aresta
	# mapa miúdo da luz: cada figura é um volume redondo, estreito na cabeça e largo nos ombros
	var mw := maxi(8, w / 8)
	var mh := maxi(8, h / 8)
	var b := PackedByteArray()
	b.resize(mw * mh * 3)
	for y in mh:
		var v := ((y + 0.5) * h / mh - o.y) / raio
		var larga := lerpf(0.86, 2.3, smoothstep(0.7, 1.9, v))
		var ny := clampf(v / 1.15, -1.0, 1.0) if v < 1.1 else lerpf(0.95, 0.1, smoothstep(1.1, 2.2, v))
		var desce := lerpf(1.0, 0.72, smoothstep(1.6, 7.0, v))
		for x in mw:
			var nx := clampf(((x + 0.5) * w / mw - o.x) / raio / larga, -1.0, 1.0)
			var k := smoothstep(-0.62, 0.66, nx * dir.x + ny * dir.y * (0.75 if nome != "baixo" else 1.0))
			var i := (y * mw + x) * 3
			b[i] = clampi(int(lerpf(1.0, lerpf(esc.r, cla.r, k) * desce, forca) * 128.0), 0, 255)
			b[i + 1] = clampi(int(lerpf(1.0, lerpf(esc.g, cla.g, k) * desce, forca) * 128.0), 0, 255)
			b[i + 2] = clampi(int(lerpf(1.0, lerpf(esc.b, cla.b, k) * desce, forca) * 128.0), 0, 255)
	var mapa := Image.create_from_data(mw, mh, false, Image.FORMAT_RGB8, b)
	mapa.resize(w, h, Image.INTERPOLATE_BILINEAR)
	b = mapa.get_data()
	# contorno aceso do lado oposto ao da luz principal
	var d := p.get_data()
	var orig := d.duplicate()
	var fora := Vector2(-lado, -0.35 if nome != "baixo" else -0.9)
	if nome == "contra": fora = Vector2(-lado * 0.7, -0.8)
	# recorte desfocado e deslocado: onde ele some, a borda da figura pega a contraluz, com queda macia para dentro
	var sil := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	var fe := maxf(raio * 0.085, 1.0)
	if fe > 1.6:
		var k := 1.0 / (fe * 0.62)
		sil.resize(maxi(4, int(w * k)), maxi(4, int(h * k)), Image.INTERPOLATE_LANCZOS)
		sil.resize(maxi(8, int(w * k * 0.62)), maxi(8, int(h * k * 0.62)), Image.INTERPOLATE_CUBIC)
		sil.resize(maxi(8, int(w * k * 2.0)), maxi(8, int(h * k * 2.0)), Image.INTERPOLATE_CUBIC)
		sil.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var sd := sil.get_data()
	var s0 := Vector2i((fora * maxf(raio * 0.075, 1.0)).round())
	var mx := absi(s0.x)
	var my := absi(s0.y)
	var o0 := (s0.y * w + s0.x) * 4
	var fr := int(con.r * 255.0 * borda * forca)
	var fg := int(con.g * 255.0 * borda * forca)
	var fb := int(con.b * 255.0 * borda * forca)
	for y in range(usado.position.y, usado.end.y):
		var linha := y * w
		var dentro := y >= my and y < h - my
		for x in range(usado.position.x, usado.end.x):
			var i := (linha + x) * 4
			var a := orig[i + 3]
			if a == 0: continue
			var j := (linha + x) * 3
			var r := 0
			if dentro and x >= mx and x < w - mx:
				r = maxi(0, a - sd[i + o0 + 3])
				r = r * (r + 90) / 345
			if r > 3:
				d[i] = mini(255, (d[i] * b[j] >> 7) + (fr * r >> 8))
				d[i + 1] = mini(255, (d[i + 1] * b[j + 1] >> 7) + (fg * r >> 8))
				d[i + 2] = mini(255, (d[i + 2] * b[j + 2] >> 7) + (fb * r >> 8))
			else:
				d[i] = mini(255, d[i] * b[j] >> 7)
				d[i + 1] = mini(255, d[i + 1] * b[j + 1] >> 7)
				d[i + 2] = mini(255, d[i + 2] * b[j + 2] >> 7)
	p.set_data(w, h, false, Image.FORMAT_RGBA8, d)


## Cor de luz: guarda o tom, com o brilho pedido e sem exagero de saturação.
static func _tinta(c: Color, v: float) -> Color:
	var m := maxf(maxf(c.r, c.g), maxf(c.b, 0.02))
	var q := Color(c.r / m, c.g / m, c.b / m).lerp(Color.WHITE, 0.45)
	return Color(q.r * v, q.g * v, q.b * v)


static func _cinza(c: Color) -> Color:
	var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return Color(l, l, l)


## Fora de foco. forca em fração da largura.
static func desfoca(im: Image, forca: float) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var k := clampf(1.0 / maxf(forca * w, 1.0), 0.02, 1.0)
	if k > 0.8: return
	if k > 0.3:
		im.resize(maxi(4, int(w * k)), maxi(4, int(h * k)), Image.INTERPOLATE_LANCZOS)
		im.resize(maxi(8, int(w * sqrt(k))), maxi(8, int(h * sqrt(k))), Image.INTERPOLATE_CUBIC)
		im.resize(w, h, Image.INTERPOLATE_CUBIC)
		return
	# Borrão largo: três pontos por raio e duas passadas de sino, para a diagonal não sair em degraus.
	im.resize(maxi(8, int(w * k * 2.6)), maxi(8, int(h * k * 2.6)), Image.INTERPOLATE_LANCZOS)
	if im.get_format() != Image.FORMAT_RGBA8: im.convert(Image.FORMAT_RGBA8)
	var mw := im.get_width()
	var mh := im.get_height()
	var b := im.get_data()
	for eixo in [4, mw * 4]:
		var g := b.duplicate()
		var salto: int = eixo
		for y in range(0 if salto == 4 else 2, mh if salto == 4 else mh - 2):
			for x in range(2 if salto == 4 else 0, mw - 2 if salto == 4 else mw):
				var o := (y * mw + x) * 4
				for c in 4: b[o + c] = (g[o + c - salto * 2] + g[o + c + salto * 2] + (g[o + c - salto] + g[o + c + salto]) * 4 + g[o + c] * 6) >> 4
	im.set_data(mw, mh, false, Image.FORMAT_RGBA8, b)
	im.resize(w, h, Image.INTERPOLATE_CUBIC)


## O claro transborda, como na lente.
static func fulgor(im: Image, limiar := 0.62, forca := 0.5) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var q: Image = im.duplicate()
	q.resize(maxi(6, w / 12), maxi(6, h / 12), Image.INTERPOLATE_LANCZOS)
	var d := q.get_data()
	for i in range(0, d.size(), 4):
		var l := (d[i] * 77 + d[i + 1] * 150 + d[i + 2] * 29) / 65280.0
		var a := clampf((l - limiar) / (1.0 - limiar), 0.0, 1.0)
		d[i] = mini(255, d[i] + 40); d[i + 1] = mini(255, d[i + 1] + 40); d[i + 2] = mini(255, d[i + 2] + 40)
		d[i + 3] = int(a * 255.0 * forca)
	q = Image.create_from_data(q.get_width(), q.get_height(), false, Image.FORMAT_RGBA8, d)
	q.fix_alpha_edges()
	q.resize(maxi(3, q.get_width() / 2), maxi(3, q.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	q.resize(w, h, Image.INTERPOLATE_CUBIC)
	im.blend_rect(q, Rect2i(0, 0, w, h), Vector2i.ZERO)


## Cantos escuros, centro inteiro. o: ponto que fica claro, de 0 a 1.
static func vinheta(im: Image, cor: Color, forca: float, o := Vector2(0.5, 0.45)) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var d := PackedByteArray()
	d.resize(32 * 32 * 4)
	for y in 32:
		for x in 32:
			var v := (Vector2((x + 0.5) / 32.0, (y + 0.5) / 32.0) - o) * Vector2(1.25, 1.1)
			var i := (y * 32 + x) * 4
			d[i] = cor.r8; d[i + 1] = cor.g8; d[i + 2] = cor.b8
			d[i + 3] = int(255.0 * forca * smoothstep(0.32, 0.86, v.length()))
	var q := Image.create_from_data(32, 32, false, Image.FORMAT_RGBA8, d)
	q.resize(w, h, Image.INTERPOLATE_CUBIC)
	im.blend_rect(q, Rect2i(0, 0, w, h), Vector2i.ZERO)


# ---------------------------------------------------------------- pincel

static var _tx: PackedInt32Array
static var _ty: PackedInt32Array
static var _tb: PackedInt32Array
static var _trava := Mutex.new()


## Azulejo de pinceladas: para cada ponto, a distância até o meio da pincelada que o cobriu e o relevo das cerdas.
static func _pinceladas() -> void:
	_trava.lock()
	if _tx.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 31
		var a := PackedInt32Array(); a.resize(65536)
		var b := a.duplicate()
		var t := a.duplicate(); t.fill(128)
		for n in 2600:
			var o := Vector2(r.randf() * 256, r.randf() * 256)
			var dir := Vector2.from_angle(0.9 + 0.8 * sin(o.x * TAU / 256.0) + 0.6 * cos(o.y * TAU / 256.0) + r.randfn(0, 0.35))
			var nor := dir.orthogonal()
			var comp := r.randf_range(7, 15)
			var larg := r.randf_range(2.2, 4.4)
			var tom := r.randi_range(-7, 7)
			var cerda := r.randf() * 9.0
			for i in range(-int(comp), int(comp) + 1):
				for j in range(-int(larg), int(larg) + 1):
					if absf(j) > larg * sqrt(maxf(0.0, 1.0 - pow(absf(i) / comp, 3.0))): continue
					var q := o + dir * i + nor * j
					var k := (posmod(int(q.y), 256) << 8) + posmod(int(q.x), 256)
					a[k] = int(o.x - q.x + dir.x * i * 0.35)
					b[k] = int(o.y - q.y + dir.y * i * 0.35)
					t[k] = 128 + tom + int(5.0 * sin(j * 2.1 + cerda)) + (5 if j <= -int(larg) else (-6 if j >= int(larg) else 0))
		_ty = b
		_tb = t
		_tx = a
	_trava.unlock()


## Transforma o desenho em pintura de guache. calmos: áreas (na folha de 2 de largura) em que o pincel é fino, como os rostos.
static func pintura(im: Image, calmos := [], forca := 0.5) -> void:
	_pinceladas()
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	var d := im.get_data()
	var s := d.duplicate()
	var k := maxf(760.0 / w, 1.0)   # em miniatura o pincel não vira ruído
	var cols := PackedInt32Array()
	for x in w: cols.append(int(x * k) & 255)
	var f0 := forca / k
	var rs := calmos.map(func(q): return Rect2i(q.position * w * 0.5, q.size * w * 0.5))
	for y in h:
		var ly := (int(y * k) & 255) << 8
		var trechos := []
		for q in rs: if y >= q.position.y and y < q.end.y: trechos.append(q)
		for x in w:
			var t := ly + cols[x]
			var f := f0
			for q in trechos: if x >= q.position.x and x < q.end.x: f = f0 * 0.3
			var px := clampi(x + int(_tx[t] * f), 0, w - 1)
			var py := clampi(y + int(_ty[t] * f), 0, h - 1)
			var i := (y * w + x) * 4
			var j := (py * w + px) * 4
			var g := _tb[t]
			d[i] = mini(255, s[j] * g >> 7)
			d[i + 1] = mini(255, s[j + 1] * g >> 7)
			d[i + 2] = mini(255, s[j + 2] * g >> 7)
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)


# ---------------------------------------------------------------- ar

## O que passa na frente da lente. area: retângulo do desenho; perto: também solta pedaços grandes e desfocados.
static func clima(s: Svg, nome: String, c: Array, r: RandomNumberGenerator, area: Rect2, lado := 1.0) -> void:
	var a := area.position
	var t := area.size
	var u := minf(t.x, t.y) / 2.0
	var em := func() -> Vector2: return a + Vector2(r.randf(), r.randf()) * t
	match nome:
		"feixes":
			var o := a + Vector2(t.x * (0.5 + 0.62 * lado), -t.y * 0.12)
			for i in 7:
				var g := (0.95 + i * 0.16 + r.randf_range(-0.05, 0.05))
				var dir := Vector2(-lado * cos(g), sin(g))
				var l := r.randf_range(0.05, 0.13)
				var fim := o + dir * t.length() * 1.2
				var n := dir.orthogonal() * t.length() * l
				s.forma(Svg.reta(PackedVector2Array([o, fim + n, fim - n])), s.linear(o, fim, [[0.0, Color(c[2], 0.3)], [0.35, Color(c[2], r.randf_range(0.06, 0.16))], [0.85, Color(c[2], 0.0)]]))
		"po":
			for i in 70:
				var q := r.randf_range(0.003, 0.009) * u * 2.0
				s.pinta(Svg.oval(em.call(), q, q), Color(c[2], r.randf_range(0.15, 0.6)))
			for i in 7: s.borrao(em.call(), u * r.randf_range(0.04, 0.09), u * r.randf_range(0.04, 0.09), Color(c[2], 0.22))
		"brasas":
			for i in 60:
				var p: Vector2 = em.call()
				p.y = a.y + t.y * (1.0 - pow(r.randf(), 1.5))
				var q := r.randf_range(0.004, 0.012) * u * 2.0
				var cor: Color = [c[3], c[3].lightened(0.35), Color("ffd27a")][i % 3]
				s.borrao(p, q * 3.4, q * 3.4, Color(cor, 0.5))
				s.traco(Svg.reta(PackedVector2Array([p, p + Vector2(r.randf_range(-1.5, 1.5), -r.randf_range(1.0, 4.0)) * q]), false), Color(cor.lightened(0.3), 0.95), q)
			for i in 6: s.borrao(em.call(), u * 0.08, u * 0.08, Color(c[3], 0.35))
		"neve":
			for i in 130:
				var q := r.randf_range(0.004, 0.016) * u * 2.0
				s.pinta(Svg.oval(em.call(), q * 0.7, q * 0.7), Color(1, 1, 1, r.randf_range(0.35, 0.95)))
			for i in 16: s.borrao(em.call(), u * r.randf_range(0.05, 0.12), u * r.randf_range(0.05, 0.12), Color(1, 1, 1, 0.5))
		"chuva":
			for i in 110:
				var p: Vector2 = em.call()
				var q := r.randf_range(0.06, 0.24) * u
				s.traco(Svg.reta(PackedVector2Array([p, p + Vector2(-0.18 * lado, 1.0) * q]), false), Color(c[2].lightened(0.3), r.randf_range(0.12, 0.5)), u * r.randf_range(0.003, 0.008))
		"nevoa":
			for i in 14:
				var p := a + Vector2(r.randf(), 1.0 - pow(r.randf(), 1.6) * 0.62) * t
				s.borrao(p, t.x * r.randf_range(0.25, 0.6), t.y * r.randf_range(0.05, 0.12), Color(c[1].lerp(c[2], 0.45), r.randf_range(0.14, 0.34)))
		"petalas":
			for i in 34:
				var p: Vector2 = em.call()
				var q := r.randf_range(0.018, 0.05) * u
				s.pinta(Svg.oval(p, q, q * 0.5), Color([c[3], c[3].lightened(0.35), c[2]][i % 3], r.randf_range(0.65, 0.95)), 'transform="rotate(%s %s)"' % [Svg.g(r.randf() * 180.0), Svg.pt(p)])
			for i in 6: s.borrao(em.call(), u * 0.13, u * 0.08, Color(c[3].lightened(0.2), 0.5), r.randf() * 180.0)
		"confete":
			var cs := [c[3], c[2], c[1], c[3].lightened(0.4)]
			for i in 70:
				var p: Vector2 = em.call()
				var q := r.randf_range(0.014, 0.032) * u
				s.pinta(Svg.ret(p.x - q, p.y - q * 0.45, q * 2.0, q * 0.9), cs[i % 4], 'transform="rotate(%s %s)"' % [Svg.g(r.randf() * 180.0), Svg.pt(p)])
		"luzes":
			for i in 22:
				var p: Vector2 = em.call()
				var q := r.randf_range(0.04, 0.13) * u
				var cor: Color = [c[3], c[2], c[3].lightened(0.3)][i % 3]
				s.pinta(Svg.oval(p, q, q), Color(cor, r.randf_range(0.1, 0.24)))
				s.traco(Svg.oval(p, q, q), Color(cor.lightened(0.3), 0.22), u * 0.004)
