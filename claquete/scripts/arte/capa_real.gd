class_name CapaReal
extends RefCounted
## Cartazes com cara de cinema: gente esculpida na luz da cena, paisagem pintada ponto a ponto, camadas que se dissolvem umas nas
## outras e uma revelação única por cima de tudo. São arranjos clássicos de cartaz, sempre com personagens inventados.
## Capa.monta entrega a folha para cá quando a composição começa com real_. Folha de 2 por 3, y para baixo.

## Onde o título mora: [altura, tamanho máximo, formato forçado]
const TITULO := {"real_montagem": [0.845, 0.44, "bloco"], "real_dois": [0.85, 0.42, "bloco"], "real_penumbra": [0.86, 0.34, "bloco"], "real_dupla_exposicao": [0.86, 0.36, "bloco"], "real_imensidao": [0.2, 0.5, "bloco"], "real_elenco": [0.86, 0.4, "bloco"],
	"real_ceu": [0.86, 0.38, "bloco"], "real_faixas": [0.84, 0.44, "bloco"], "real_contorno": [0.84, 0.44, "bloco"], "real_abraco": [0.84, 0.44, "bloco"], "real_vidro": [0.82, 0.46, "bloco"], "real_agua": [0.81, 0.46, "bloco"],
	"real_branco": [0.19, 0.6, "bloco"], "real_fotograma": [0.79, 0.44, "bloco"], "real_fuga": [0.85, 0.44, "bloco"], "real_olhos": [0.62, 0.5, "bloco"], "real_trono": [0.84, 0.44, "bloco"], "real_horizonte": [0.86, 0.36, "bloco"]}
const LISOS := ["fumaca", "persiana", "palco", "fogo"]     ## ambientes sem horizonte


static func tem(comp: String) -> bool:
	return TITULO.has(comp)


static func lugares(comp: String, n: int, _h: float) -> Array:
	var v := []
	match comp:
		"real_montagem":
			v = [[4, 1.6, 0.55, 0.2, -26, false], [3, 0.42, 0.5, 0.2, 26, false], [2, 1.58, 1.02, 0.27, -24, false], [1, 0.42, 1.0, 0.28, 26, false], [0, 1.0, 0.86, 0.4, 12, false]]
		"real_dois": v = [[1, 1.42, 0.8, 0.46, -30, false], [0, 0.62, 1.02, 0.5, 30, false]]
		"real_penumbra": v = [[0, 1.0, 1.16, 0.9, 18, false]]
		"real_dupla_exposicao": v = [[0, 1.0, 0.98, 0.56, 30, false]]
		"real_imensidao": v = [[0, 1.0, 2.32 - 14.6 * 0.042, 0.042, 0, true]]
		"real_elenco":
			var m := mini(n, 5)
			for i in range(m - 1, -1, -1):
				var x: float = [0.0, -0.42, 0.42, -0.74, 0.74][i]
				var k: float = [0.128, 0.114, 0.114, 0.1, 0.1][i]
				v.append([i, 1.0 + x, 2.42 - 14.6 * k - absf(x) * 0.1, k, -x * 26.0, true])
		"real_ceu": v = [[0, 1.0, 0.95, 0.72, 16, false]]
		"real_contorno": v = [[0, 1.0, 1.02, 0.48, 24, false]]
		"real_abraco": v = [[1, 1.27, 0.96, 0.46, -34, false], [0, 0.74, 1.1, 0.46, 34, false]]
		"real_vidro": v = [[0, 1.0, 1.08, 0.64, 10, false]]
		"real_agua": v = [[0, 1.0, 1.06, 0.52, 8, false]]
		"real_branco":
			var m := mini(n, 5)
			for i in m: v.append([i, 1.0 + (i - (m - 1) * 0.5) * (1.6 / maxf(m, 3)), 2.62 - 14.6 * 0.108 - 0.03 * (i % 2), 0.108, (m * 0.5 - i - 0.5) * 9.0, true])
		"real_fotograma": v = [[1, 1.46, 0.98, 0.25, -24, false], [0, 0.6, 1.08, 0.31, 24, false]]
		"real_fuga": v = [[0, 1.0, 2.3 - 14.6 * 0.122, 0.122, 10, true]]
		"real_olhos": v = [[0, 1.0, 0.98, 1.16, 0, false]]
		"real_trono": v = [[2, 1.52, 1.2, 0.24, -18, false], [1, 0.46, 1.2, 0.24, 18, false], [0, 1.0, 0.86, 0.38, 0, false]]
		"real_horizonte": v = [[0, 1.0 + 0.1, 1.28, 0.54, -20, false]]
	return v.filter(func(q): return q[0] < n)


# ---------------------------------------------------------------- camadas

static func _folha(im: Image, s: Svg, w: int, h: int) -> void:
	if not s.corpo.is_empty(): im.blend_rect(s.imagem(w, h, Capa.FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Paisagem da capa. Cenário desenhado vira o equivalente pintado; cartão-postal continua sendo o postal.
static func _ambiente(e: Dictionary) -> String:
	var f: String = e.fundo
	if f.begins_with("filme_") or f.begins_with("postal_"): return f
	var v: Array = Paisagem.DE.get(f, ["filme_fumaca"])
	return v[int(e.semente) % v.size()]


static func _tela(nome: String, c: Array, semente: int, hz: float, w: int, h: int) -> Image:
	var s := Svg.new()
	Fundos.desenha(s, nome, c, semente, hz, clampi(w, 90, 400))
	var im := s.imagem(w, h, Capa.FOLHA, false)
	im.convert(Image.FORMAT_RGBA8)
	return im


## A pessoa já na luz da cena, recortada em folha transparente.
static func _gente(e: Dictionary, c: Array, q: Array, w: int, h: int, luz: String, lado: float, forca := 0.6) -> Image:
	var p := Capa._pessoa(e.pers[q[0]], q, w, h, Callable(), luz, lado)
	p.convert(Image.FORMAT_RGBA8)
	Luz.banha(p, luz, c, Vector2(q[1], q[2]) * w * 0.5, q[3] * w * 0.5, lado, e.trato == "pb", forca)
	return p


## Dissolve a camada: some entre y0 e y1 (na folha) e, se houver raio, também longe do centro.
static func _dissolve(p: Image, y0: float, y1: float, o := Vector2.ZERO, raio := Vector2.ZERO, alfa := 1.0) -> void:
	var w := p.get_width()
	var h := p.get_height()
	var u := p.get_used_rect()
	var d := p.get_data()
	var k := 2.0 / w
	for y in range(u.position.y, u.end.y):
		var fy := y * k
		var ay := (1.0 - smoothstep(y0, y1, fy)) * alfa if y1 > y0 else smoothstep(y1, y0, fy) * alfa
		var i := (y * w + u.position.x) * 4 + 3
		if raio.x <= 0.0:
			if ay >= 0.999: continue
			var m := int(ay * 256.0)
			for x in range(u.position.x, u.end.x):
				d[i] = d[i] * m >> 8
				i += 4
			continue
		var dy := (fy - o.y) / raio.y
		dy *= dy
		for x in range(u.position.x, u.end.x):
			if d[i]:
				var dx := (x * k - o.x) / raio.x
				d[i] = int(d[i] * ay * (1.0 - smoothstep(0.55, 1.0, sqrt(dx * dx + dy))))
			i += 4
	p.set_data(w, h, false, Image.FORMAT_RGBA8, d)


static func _poe(im: Image, p: Image) -> void:
	im.blend_rect(p, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i.ZERO)


static func _claro(im: Image, o: Vector2, r: Vector2, cor: Color, w: int, h: int) -> void:
	var s := Svg.new()
	s.borrao(o, r.x, r.y, cor)
	_folha(im, s, w, h)


## Figuras pequenas, de corpo inteiro, contra a luz do horizonte.
static func _miudos(im: Image, e: Dictionary, c: Array, y: float, k: float, n: int, lado: float, w: int, h: int, poses := ["heroi", "sentinela", "uma_mao"]) -> void:
	n = mini(n, e.pers.size())
	var s := Svg.new()
	for i in n:
		var x := 1.0 + (i - (n - 1) * 0.5) * k * 8.5 + 0.16 * lado
		s.borrao(Vector2(x - lado * k * 2.0, y + 0.012), k * 5.5, k * 0.8, Color(0, 0, 0, 0.6))
	_folha(im, s, w, h)
	for i in n:
		var p: Dictionary = e.pers[i].duplicate()
		p.op = p.op.duplicate()
		p.op.pose = poses[i % poses.size()]
		var x := 1.0 + (i - (n - 1) * 0.5) * k * 8.5 + 0.16 * lado
		var g := Capa._pessoa(p, [i, x, y - 14.6 * k, k, 0, true], w, h, func(q: Color) -> Color: return (c[0] as Color).darkened(0.45).lerp(q, 0.3))
		Luz.banha(g, "contra", c, Vector2(x, y - 14.6 * k) * w * 0.5, k * w * 0.5, lado, e.trato == "pb")
		_poe(im, g)


## Revelação do filme: contraste em S, sombra puxada para o escuro da paleta, claro para a luz, e a mesma tinta em tudo.
static func revela(im: Image, c: Array, tinta: float, cinza := false) -> void:
	var d := im.get_data()
	var du := PackedInt32Array()
	var cv := PackedInt32Array()
	var ord := c.duplicate()
	ord.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
	var esc: Color = (ord[0] as Color).darkened(0.35)
	var cla: Color = (ord[3] as Color).lerp(Color.WHITE, 0.35)
	var mei: Color = (c[1] as Color).lerp(c[3], 0.3)
	for i in 256:
		var l := i / 255.0
		var q := esc.lerp(mei, l * 2.0) if l < 0.5 else mei.lerp(cla, l * 2.0 - 1.0)
		if cinza: q = Color(l, l, l)
		du.append_array([q.r8, q.g8, q.b8])
		var s := l * l * (3.0 - 2.0 * l)
		cv.append(int(lerpf(l, s, 0.42 if not cinza else 0.6) * 255.0))
	var t := 256 if cinza else int(tinta * 256.0)
	var f := 256 - t
	for i in range(0, d.size(), 4):
		var r := cv[d[i]]
		var g := cv[d[i + 1]]
		var b := cv[d[i + 2]]
		var l := ((r * 77 + g * 150 + b * 29) >> 8) * 3
		d[i] = (r * f + du[l] * t) >> 8
		d[i + 1] = (g * f + du[l + 1] * t) >> 8
		d[i + 2] = (b * f + du[l + 2] * t) >> 8
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)


# ---------------------------------------------------------------- montagem

## Desenha a imagem do cartaz, sem letra. Devolve [imagem, rostos, quem].
static func cena(e: Dictionary, c: Array, w: int, h: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	var lado: float = e.lado
	var amb := _ambiente(e)
	var solto: bool = amb.trim_prefix("filme_") in LISOS
	var luz: String = e.luz if e.get("luz", "nenhuma") != "nenhuma" else "cinema"
	var qs := Capa._gente(e)
	var rostos := []
	var quem := []
	for q in qs:
		if q[3] * w > 14.0 or q[5]: rostos.append(Rect2(q[1] - 0.8 * q[3], q[2] - 0.9 * q[3], 1.6 * q[3], 2.0 * q[3]))
		quem.append(q[0])
	var im: Image
	match e.comp:
		"real_montagem", "real_dois", "real_trono":
			im = _tela("filme_fumaca" if e.semente % 3 else "filme_ceu", c, e.semente, 3.4 if e.semente % 3 == 0 else 1.9, w, h)
			_claro(im, Vector2(1.0 + 0.2 * lado, 0.85), Vector2(1.1, 1.2), Color(c[2].lerp(c[3], 0.4), 0.4), w, h)
			var baixo := _tela(amb if not solto else "filme_montanhas", c, e.semente + 9, 2.02, w, h)
			_dissolve(baixo, 1.72, 1.3)
			for q in qs:
				var hero: bool = q[0] == 0
				var l := signf(1.0 - q[1]) if absf(q[1] - 1.0) > 0.2 else lado
				var p := _gente(e, c, q, w, h, luz, l, 0.6 if hero else 0.72)
				var y: float = q[2]
				var k: float = q[3]
				if hero: _dissolve(p, y + k * 1.5, y + k * 2.9, Vector2(q[1], y + k * 0.7), Vector2(k * 3.1, k * 3.4))
				else: _dissolve(p, y + k * 0.85, y + k * 1.9, Vector2(q[1], y + k * 0.15), Vector2(k * 1.9, k * 2.2), 0.94)
				if not hero or qs.size() > 1: _claro(im, Vector2(q[1], y + k * 1.3), Vector2(k * 1.7, k * 1.7), Color(c[0].darkened(0.4), 0.5), w, h)
				_poe(im, p)
			_claro(im, Vector2(1.0 + 0.2 * lado, 1.9), Vector2(0.9, 0.28), Color(c[2].lerp(c[3], 0.4), 0.5), w, h)
			_poe(im, baixo)
			_miudos(im, e, c, 2.12, 0.03 if e.comp != "real_dois" else 0.02, 3 if e.comp == "real_montagem" else 1, lado, w, h)
		"real_penumbra":
			im = _tela("filme_persiana" if amb == "filme_persiana" else "filme_fumaca", c, e.semente, 1.9, w, h)
			im.adjust_bcs(0.55, 1.05, 0.85)
			for q in qs:
				var p := _gente(e, c, q, w, h, "cinema" if luz in ["estudio", "contra"] else luz, lado, 0.55)
				_poe(im, p)
			var s := Svg.new()   # metade do rosto fica na sombra
			s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2(1.0 + 0.05 * lado, 1.2), Vector2(1.0 - 0.8 * lado, 1.32), [[0.0, Color(c[0].darkened(0.75), 0.0)], [0.4, Color(c[0].darkened(0.75), 0.78)], [0.8, Color(c[0].darkened(0.8), 0.97)]]))
			s.forma(Svg.ret(0, 1.6, 2, 1.4), s.linear(Vector2(0, 1.75), Vector2(0, 2.6), [[0.0, Color(c[0].darkened(0.8), 0.0)], [1.0, Color(c[0].darkened(0.8), 0.98)]]))
			_folha(im, s, w, h)
		"real_dupla_exposicao":
			im = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			var pap: Color = c[2].lerp(Color.WHITE, 0.35)
			im.fill(pap)
			_claro(im, Vector2(1.0, 1.1), Vector2(1.5, 1.7), Color(1, 1, 1, 0.5), w, h)
			for q in qs: _poe(im, _exposta(e, c, q, _tela(amb if not solto else "filme_floresta", c, e.semente, 1.75, w, h), lado, w, h))
		"real_imensidao":
			im = _tela(amb if not solto else "filme_deserto", c, e.semente, 1.95, w, h)
			_claro(im, Vector2(1.0, 2.05), Vector2(0.55, 0.22), Color(c[2], 0.4), w, h)
			for q in qs:
				var s := Svg.new()
				s.borrao(Vector2(q[1], q[2] + q[3] * 14.7), q[3] * 7.0, q[3] * 0.9, Color(0, 0, 0, 0.55))
				s.forma(Svg.reta(PackedVector2Array([Vector2(q[1] - q[3] * 1.4, q[2] + q[3] * 14.6), Vector2(q[1] + q[3] * 1.4, q[2] + q[3] * 14.6), Vector2(q[1] + q[3] * 3.4, 3), Vector2(q[1] - q[3] * 3.4, 3)])), s.linear(Vector2(0, q[2] + q[3] * 14.6), Vector2(0, 2.95), [[0.0, Color(0, 0, 0, 0.55)], [1.0, Color(0, 0, 0, 0.0)]]))
				_folha(im, s, w, h)
				var p := Capa._pessoa(e.pers[q[0]], q, w, h, func(x: Color) -> Color: return (c[0] as Color).darkened(0.5).lerp(x, 0.35), "contra", lado)
				Luz.banha(p, "contra", c, Vector2(q[1], q[2]) * w * 0.5, q[3] * w * 0.5, lado, e.trato == "pb")
				_poe(im, p)
		"real_elenco", "real_fuga":
			var fuga: bool = e.comp == "real_fuga"
			im = _tela(amb, c, e.semente, 1.95, w, h)
			if fuga:
				var fo := _tela("filme_fogo", c, e.semente + 3, 1.9, w, h)
				_dissolve(fo, 1.95, 2.25, Vector2(1.0 - 0.3 * lado, 1.35), Vector2(1.35, 1.3), 0.96)
				_poe(im, fo)
			else: Luz.desfoca(im, 0.008)
			_claro(im, Vector2(1.0, 1.35), Vector2(0.95, 1.0), Color(c[2].lerp(c[3], 0.35), 0.55), w, h)
			var s := Svg.new()
			s.forma(Svg.ret(0, 2.05, 2, 0.95), s.linear(Vector2(0, 2.05), Vector2(0, 2.7), [[0.0, Color(c[0].darkened(0.5), 0.0)], [0.35, Color(c[0].darkened(0.55), 0.8)], [1.0, Color(c[0].darkened(0.6), 1.0)]]))
			for q in qs: s.borrao(Vector2(q[1], q[2] + q[3] * 14.6), q[3] * 5.0, q[3] * 0.8, Color(0, 0, 0, 0.7))
			_folha(im, s, w, h)
			for q in qs:
				var g: Dictionary = e.pers[q[0]].duplicate()
				g.op = g.op.duplicate()
				if fuga: g.op.pose = ["heroi", "parado", "sentinela"][int(e.semente) % 3]
				var e2 := {"pers": {q[0]: g}, "trato": e.trato}
				var p := _gente(e2, c, q, w, h, "contra" if fuga else luz, lado if q[0] == 0 else signf(1.0 - q[1]), 0.8 if not fuga else 0.6)
				if q[0] > 0: p.adjust_bcs(0.86, 1.0, 0.92)
				_poe(im, p)
			var nev := _tela("filme_fumaca", c, e.semente + 5, 1.9, w, h)
			_dissolve(nev, 9.0, 9.1, Vector2(1.0, 2.42), Vector2(1.6, 0.4), 0.55)
			_poe(im, nev)
		"real_ceu":
			var nome: String = amb if not solto and amb not in ["filme_floresta", "filme_rua", "filme_cidade", "filme_castelo", "filme_sertao"] else "filme_mar"
			im = _tela(nome, c, e.semente, 2.08, w, h)
			for q in qs:
				var p := _gente(e, c, q, w, h, "cinema" if luz == "contra" else luz, lado, 0.5)
				_dissolve(p, 1.45, 2.15, Vector2(q[1], q[2] + 0.12), Vector2(q[3] * 1.5, q[3] * 1.75), 0.74)
				_poe(im, p)
			var nuv := _tela(nome, c, e.semente, 2.08, w, h)
			_dissolve(nuv, 2.1, 1.55, Vector2.ZERO, Vector2.ZERO, 1.0)
			_poe(im, nuv)
			_miudos(im, e, c, 2.24, 0.022, 2, lado, w, h)
		"real_faixas": im = _faixas(e, c, amb, w, h, luz, rostos, quem)
		"real_contorno":
			im = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			im.fill(c[0].darkened(0.55))
			var fu := _tela("filme_fumaca", c, e.semente, 1.9, w, h)
			_dissolve(fu, 9.0, 9.1, Vector2(1.0 + 0.1 * lado, 1.0), Vector2(1.5, 1.7), 0.9)
			_poe(im, fu)
			_claro(im, Vector2(1.0 - 0.12 * lado, 0.95), Vector2(1.0, 1.15), Color(c[3].lerp(c[2], 0.25), 0.85), w, h)
			for q in qs:
				var p := _gente(e, c, q, w, h, "contra", lado, 1.0)
				p.adjust_bcs(0.72, 1.12, 0.8)
				_poe(im, p)
		"real_abraco":
			im = _tela(amb if not solto else "filme_mar", c, e.semente, 1.75, w, h)
			Luz.desfoca(im, 0.022)
			_claro(im, Vector2(1.0, 0.98), Vector2(0.95, 0.95), Color(c[2].lerp(c[3], 0.2), 0.75), w, h)
			for q in qs: _poe(im, _gente(e, c, q, w, h, "contra" if luz != "neon" else "neon", signf(1.0 - q[1]), 0.62))
			_claro(im, Vector2(1.0, 0.7), Vector2(0.5, 0.7), Color(c[2].lerp(c[3], 0.15), 0.16), w, h)
		"real_vidro":
			im = _tela(amb if not solto else "filme_rua", c, e.semente, 1.9, w, h)
			Luz.desfoca(im, 0.03)
			for q in qs: _poe(im, _gente(e, c, q, w, h, luz, lado, 0.6))
			_vidro(im, c, r, w, h)
		"real_agua":
			im = _tela("filme_lago" if amb not in ["filme_mar", "filme_tempestade"] else amb, c, e.semente, 1.44, w, h)
			var y0 := 1.44
			for q in qs: _poe(im, _gente(e, c, q, w, h, luz, lado, 0.55))
			_agua(im, y0, c, w, h)
		"real_branco":
			im = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			im.fill(Color("f6f5f2").lerp(c[2], 0.12))
			var s := Svg.new()
			s.forma(Svg.ret(0, 2.3, 2, 0.7), s.linear(Vector2(0, 2.3), Vector2(0, 3), [[0.0, Color(c[1].darkened(0.4), 0.0)], [1.0, Color(c[1].darkened(0.4), 0.2)]]))
			for q in qs:
				s.borrao(Vector2(q[1] - 0.05 * lado, q[2] + q[3] * 14.55), q[3] * 4.2, q[3] * 0.7, Color(0, 0, 0, 0.5))
				s.borrao(Vector2(q[1] - 0.16 * lado, q[2] + q[3] * 14.6), q[3] * 7.0, q[3] * 1.1, Color(0, 0, 0, 0.18))
			_folha(im, s, w, h)
			for q in qs: _poe(im, _gente(e, c, q, w, h, "estudio", lado, 0.3))
		"real_fotograma":
			im = _tela(amb, c, e.semente, 1.3, w, h)
			Luz.desfoca(im, 0.012)
			for q in qs:
				var p := _gente(e, c, q, w, h, luz, signf(1.0 - q[1]), 0.65)
				if q[0] > 0:
					p.adjust_bcs(0.88, 1.0, 0.9)
					Luz.desfoca(p, 0.004)
				_poe(im, p)
			var s := Svg.new()
			var papel: Color = c[0].darkened(0.35) if e.semente % 2 else c[2].lerp(Color.WHITE, 0.25)
			s.pinta(Svg.ret(0, 1.86, 2, 1.14), papel)
			s.pinta(Svg.ret(0, 0, 2, 0.34), papel)
			_folha(im, s, w, h)
		"real_olhos":
			im = _tela(amb if not solto else "filme_floresta", c, e.semente, 2.2, w, h)
			var es := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			es.fill(c[0].darkened(0.7))
			_dissolve(es, 1.5, 2.1)
			_poe(im, es)
			for q in qs:
				var p := _gente(e, c, q, w, h, luz, lado, 0.45)
				_dissolve(p, 9.0, 9.1, Vector2(1.0, q[2]), Vector2(1.45, 0.62))
				_poe(im, p)
			_miudos(im, e, c, 2.36, 0.024, 1, lado, w, h)
		_:   # real_horizonte: a pessoa olha e o mundo inteiro cabe atrás dela
			im = _tela(amb if not solto else "filme_campo", c, e.semente, 1.7, w, h)
			Luz.desfoca(im, 0.006)
			for q in qs: _poe(im, _gente(e, c, q, w, h, luz, -signf(q[1] - 1.0), 0.65))
	return [im, rostos, quem]


## Dupla exposição: a paisagem entra pelas sombras da pessoa e toma conta do peito.
static func _exposta(e: Dictionary, c: Array, q: Array, tela: Image, lado: float, w: int, h: int) -> Image:
	var p := _gente(e, c, q, w, h, "cinema", lado, 0.3)
	_dissolve(p, 2.15, 2.62)
	var d := p.get_data()
	var t := tela.get_data()
	var k := 2.0 / w
	for y in h:
		var a := smoothstep(q[2] - q[3] * 1.0, q[2] + q[3] * 1.7, y * k)
		for x in w:
			var i := (y * w + x) * 4
			if d[i + 3] == 0: continue
			var l := (d[i] * 77 + d[i + 1] * 150 + d[i + 2] * 29) / 65280.0
			var m := clampf(a * 1.05 + (0.48 - l) * 0.65, 0.0, 1.0)
			var som := lerpf(1.0, 0.6 + l * 0.75, 0.4)
			d[i] = int(minf(lerpf(d[i], t[i] * som, m), 255.0))
			d[i + 1] = int(minf(lerpf(d[i + 1], t[i + 1] * som, m), 255.0))
			d[i + 2] = int(minf(lerpf(d[i + 2], t[i + 2] * som, m), 255.0))
	p.set_data(w, h, false, Image.FORMAT_RGBA8, d)
	return p


static func _faixas(e: Dictionary, c: Array, amb: String, w: int, h: int, luz: String, rostos: Array, quem: Array) -> Image:
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	im.fill(c[0].darkened(0.6))
	var n: int = clampi(e.pers.size(), 1, 3)
	var alt := 1.44 / n
	for i in n:
		var y0 := 0.3 + i * alt
		var y1 := y0 + alt - 0.022
		var x: float = [1.32, 0.68, 1.3][i] if e.lado > 0 else [0.68, 1.32, 0.7][i]
		var k := alt * (0.98 if n > 1 else 0.6)
		var cor := [c[1], c[3], c[0], c[2]].duplicate()
		var troca := [c[0].darkened(0.2), cor[i % 4], c[2], c[3]]
		var f := _tela("filme_fumaca", troca, e.semente + i, 1.9, w, h)
		var g := {"pers": e.pers, "trato": e.trato}
		_poe(f, _gente(g, troca, [i, x, y0 + alt * 0.56, k, (1.0 - x) * 60.0, false], w, h, luz, signf(1.0 - x), 0.7))
		var a := int(y0 * w * 0.5)
		im.blit_rect(f, Rect2i(0, a, w, int((y1 - y0) * w * 0.5)), Vector2i(0, a))
		rostos.append(Rect2(x - 0.6 * k, y0, 1.2 * k, alt))
		quem.append(i)
	var t := _tela(amb if not amb.trim_prefix("filme_") in LISOS else "filme_cidade", c, e.semente, 2.1, w, h)
	var a := int(1.74 * w * 0.5)
	im.blit_rect(t, Rect2i(0, a, w, h - a), Vector2i(0, a))
	_miudos(im, e, c, 2.24, 0.024, 2, e.lado, w, h, ["corre", "parado"])
	return im


## Vidro molhado: embaçado nas bordas, gotas que escorrem e cada gota com a sua luz virada.
static func _vidro(im: Image, c: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var b: Image = im.duplicate()
	Luz.desfoca(b, 0.035)
	b.adjust_bcs(1.1, 0.9, 0.9)
	var m := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	m.fill(Color(1, 1, 1, 1))
	_dissolve(m, 9.0, 9.1, Vector2(1.0, 1.08), Vector2(1.0, 1.15))
	var d := b.get_data()
	var a := m.get_data()
	for i in range(3, d.size(), 4): d[i] = int((255 - a[i]) * 0.85)
	b.set_data(w, h, false, Image.FORMAT_RGBA8, d)
	_poe(im, b)
	var s := Svg.new()
	var cl: Color = c[2].lerp(Color.WHITE, 0.5)
	for i in 260:
		var o := Vector2(r.randf() * 2.0, r.randf() * 3.0)
		var k := pow(r.randf(), 3.0) * 0.026 + 0.0045
		if i < 16: # as que escorrem deixam rastro
			var v := PackedVector2Array([o])
			for j in 6: v.append(v[-1] + Vector2(r.randfn(0.0, 0.012), r.randf_range(0.04, 0.12)))
			s.traco(Svg.curva(v), Color(cl, 0.12), 0.02)
			s.traco(Svg.curva(v), Color(0, 0, 0, 0.14), 0.007)
			o = v[-1]
			k = 0.02
		s.pinta(Svg.oval(o, k, k * 1.25), Color(c[0].darkened(0.4), 0.42))
		s.pinta(Svg.oval(o + Vector2(0, k * 0.35), k * 0.74, k * 0.72), Color(cl, 0.34))
		s.pinta(Svg.oval(o + Vector2(-k * 0.3, -k * 0.5), k * 0.22, k * 0.2), Color(1, 1, 1, 0.8))
	_folha(im, s, w, h)


## Espelha o que está acima da linha da água, com ondas que crescem para perto.
static func _agua(im: Image, y0: float, c: Array, w: int, h: int) -> void:
	var l0 := int(y0 * w * 0.5)
	var d := im.get_data()
	var s := d.duplicate()
	var n := Paisagem.ruido(0, 1)
	var esc: Color = c[0].darkened(0.35)
	for y in range(l0, h):
		var p := float(y - l0) / (h - l0)
		var pr := 1.0 / (p + 0.06)
		for x in w:
			var fx := (x + 0.5) / w - 0.5
			var o := Paisagem._b(n, fx * pr * 12.0 + 70.0, pr * 26.0) - 0.5
			var o2 := Paisagem._b(n, fx * pr * 30.0, pr * 60.0) - 0.5
			var xr := clampi(x + int((o * 0.13 + o2 * 0.06) * w * (0.15 + p)), 0, w - 1)
			var yr := clampi(l0 - 1 - int((y - l0) * 0.92 + o * 0.12 * w * (0.1 + p)), 0, l0 - 1)
			var i := (y * w + x) * 4
			var j := (yr * w + xr) * 4
			var k := clampf(0.8 - p * 0.62 + o2 * 0.5, 0.0, 1.0)
			d[i] = int(lerpf(esc.r8, s[j], k))
			d[i + 1] = int(lerpf(esc.g8, s[j + 1], k))
			d[i + 2] = int(lerpf(esc.b8, s[j + 2], k))
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)
	var g := Svg.new()
	g.borrao(Vector2(1.0, y0), 0.62, 0.012, Color(c[2], 0.7))
	for i in 3: g.traco("M" + Svg.pt(Vector2(1.0 - 0.5 - i * 0.16, y0 + 0.03 + i * 0.05)) + "q" + Svg.pt(Vector2(0.5 + i * 0.16, 0.05)) + " " + Svg.pt(Vector2(1.0 + i * 0.32, 0)), Color(c[2], 0.22 - i * 0.05), 0.006)
	_folha(im, g, w, h)


## O mesmo contrato de Capa.monta.
static func monta(e: Dictionary, w: int) -> Dictionary:
	var h := int(w * 1.5)
	var c := Capa.cores(e)
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	var t := Capa._titulo(e)
	var v := cena(e, c, w, h)
	var im: Image = v[0]
	var info := {"rostos": v[1], "quem": v[2], "titulo": t.caixa}
	var clara: bool = e.comp in ["real_branco", "real_dupla_exposicao"]
	if e.get("clima", "") != "" and not clara and e.comp != "real_fotograma":
		var ar := Svg.new()
		Luz.clima(ar, e.clima, c, r, Capa.FOLHA, e.lado)
		_folha(im, ar, w, h)
	revela(im, c, {"cinema": 0.26, "pintura": 0.16, "natural": 0.1, "duotom": 0.8}.get(e.trato, 0.2), e.trato == "pb")
	if e.trato == "pintura": Luz.pintura(im, v[1])
	if not clara:
		Luz.fulgor(im, 0.7, 0.36)
		Luz.vinheta(im, c[0].darkened(0.6), 0.55)
	var tec: String = e.get("tecnica", "")
	if tec not in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	Capa._letreiro(im, e, c, t, w, h, r, info)
	if tec in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	Capa._acaba(im, e, c, w, h, r)
	info.vista = Capa._vista(im)
	info.img = im
	return info
