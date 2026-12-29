class_name CapaAutor
extends RefCounted
## Cartazes de autor: ideias visuais que carregam a folha sozinhas. Rosto feito de linhas ou de palavras, vitral, globo de neve, janelas
## de um prédio, retrovisor, bordado de bruxaria, planta de arquiteto, capa de disco, ingresso, letreiro de estrada...
## Capa.monta entrega a folha para cá quando a composição começa com au_. Folha de 2 por 3, y para baixo.

## Onde o título mora: [altura, tamanho máximo, formato forçado]
const TITULO := {"au_quadro": [0.72, 0.27, "bloco"], "au_linhas": [0.87, 0.34, "bloco"], "au_palavras": [0.86, 0.36, "bloco"], "au_vitral": [0.85, 0.42, "bloco"], "au_trancado": [0.85, 0.42, "bloco"], "au_passos": [0.2, 0.5, "bloco"],
	"au_termica": [0.85, 0.4, "bloco"], "au_sombra": [0.84, 0.44, "bloco"], "au_janelas": [0.86, 0.38, "bloco"], "au_globo": [0.83, 0.44, "bloco"], "au_ampulheta": [0.86, 0.36, "bloco"], "au_iris": [0.83, 0.44, "bloco"],
	"au_mesa": [0.85, 0.4, "bloco"], "au_xadrez": [0.87, 0.34, "bloco"], "au_passaporte": [0.8, 0.34, "bloco"], "au_ingresso": [0.68, 0.4, "bloco"], "au_vinil": [0.8, 0.44, "bloco"], "au_revista": [0.8, 0.5, "bloco"],
	"au_letreiro": [0.33, 0.52, "bloco"], "au_campo": [0.86, 0.36, "bloco"], "au_labirinto": [0.86, 0.38, "bloco"], "au_escadas": [0.85, 0.42, "bloco"], "au_lua": [0.84, 0.42, "bloco"], "au_borda": [0.79, 0.28, "bloco"],
	"au_constelacao": [0.85, 0.4, "bloco"], "au_flores": [0.85, 0.42, "bloco"], "au_quebra": [0.86, 0.38, "bloco"], "au_planta": [0.84, 0.4, "bloco"], "au_retrovisor": [0.8, 0.44, "bloco"], "au_geometria": [0.17, 0.44, "bloco"],
	"au_praia": [0.84, 0.44, "bloco"], "au_fios": [0.85, 0.42, "bloco"],
	"au_holofote": [0.16, 0.44, "bloco"], "au_corredor": [0.86, 0.38, "bloco"], "au_espiral": [0.86, 0.36, "bloco"], "au_envelope": [0.72, 0.4, "bloco"], "au_mapa": [0.84, 0.42, "bloco"], "au_teclado": [0.17, 0.5, "bloco"], "au_elevador": [0.86, 0.38, "bloco"], "au_metro": [0.83, 0.46, "bloco"], "au_tabuleiro": [0.16, 0.46, "bloco"], "au_marquise": [0.33, 0.44, "bloco"], "au_monstro": [0.87, 0.36, "bloco"], "au_livro": [0.2, 0.42, "bloco"], "au_domino": [0.17, 0.46, "bloco"], "au_investigacao": [0.85, 0.38, "bloco"], "au_cabine": [0.895, 0.26, "bloco"], "au_tarja": [0.34, 0.36, "bloco"], "au_synth": [0.2, 0.5, "bloco"], "au_camadas": [0.86, 0.38, "bloco"], "au_guardachuvas": [0.85, 0.42, "bloco"], "au_fosforos": [0.17, 0.46, "bloco"], "au_porta": [0.86, 0.38, "bloco"], "au_barras": [0.85, 0.32, "bloco"], "au_tinta": [0.85, 0.4, "bloco"], "au_placa": [0.86, 0.38, "bloco"], "au_iceberg": [0.86, 0.36, "bloco"], "au_varal": [0.84, 0.42, "bloco"], "au_celular": [0.89, 0.26, "bloco"], "au_arcade": [0.2, 0.44, "bloco"], "au_cedula": [0.8, 0.4, "bloco"], "au_fundo": [0.17, 0.46, "bloco"], "au_radar": [0.86, 0.38, "bloco"], "au_contato": [0.88, 0.28, "bloco"], "au_raiox": [0.86, 0.38, "bloco"], "au_teia": [0.86, 0.36, "bloco"], "au_arvore": [0.87, 0.34, "bloco"], "au_baloes": [0.86, 0.38, "bloco"], "au_figurinha": [0.76, 0.3, "bloco"], "au_estrada": [0.85, 0.42, "bloco"], "au_trilho": [0.2, 0.5, "bloco"]}
const COM_MOTIVO := ["au_mesa", "au_xadrez", "au_praia", "au_borda", "au_monstro", "au_placa", "au_investigacao", "au_mapa"]
const SEM_FRASE := ["au_passos", "au_revista", "au_ingresso", "au_passaporte", "au_letreiro", "au_envelope", "au_marquise", "au_tarja", "au_livro", "au_cedula", "au_figurinha", "au_celular", "au_contato", "au_cabine"]
const SEM_FICHA := ["au_passaporte", "au_ingresso", "au_envelope", "au_figurinha", "au_cedula"]     ## os créditos já fazem parte do desenho
const SEM_VEU := ["au_quadro", "au_passos", "au_mesa", "au_xadrez", "au_passaporte", "au_ingresso", "au_vinil", "au_letreiro", "au_labirinto", "au_escadas", "au_borda", "au_planta", "au_geometria", "au_janelas", "au_iris", "au_globo", "au_sombra", "au_trancado", "au_holofote", "au_espiral", "au_envelope", "au_teclado", "au_elevador", "au_metro", "au_tabuleiro", "au_marquise", "au_livro", "au_domino", "au_cabine", "au_tarja", "au_camadas", "au_fosforos", "au_barras", "au_tinta", "au_cedula", "au_contato", "au_figurinha", "au_celular", "au_placa", "au_guardachuvas"]
const LISAS := ["au_quadro", "au_passos", "au_mesa", "au_xadrez", "au_passaporte", "au_ingresso", "au_vinil", "au_labirinto", "au_escadas", "au_borda", "au_planta", "au_geometria", "au_praia", "au_sombra", "au_holofote", "au_espiral", "au_envelope", "au_teclado", "au_elevador", "au_metro", "au_tabuleiro", "au_marquise", "au_livro", "au_domino", "au_cabine", "au_tarja", "au_camadas", "au_fosforos", "au_barras", "au_tinta", "au_cedula", "au_contato", "au_figurinha", "au_celular", "au_placa", "au_guardachuvas", "au_mapa", "au_investigacao", "au_arcade", "au_synth", "au_raiox", "au_radar", "au_estrada", "au_varal"]


static func tem(comp: String) -> bool:
	return TITULO.has(comp)


## [índice, x, y da cabeça, escala (meia cabeça), giro do rosto, corpo inteiro]
static func lugares(comp: String, n: int, _h: float) -> Array:
	var v := []
	match comp:
		"au_quadro": v = [[0, 1.0, 1.02, 0.2, 14, false]] if n < 2 else [[1, 1.24, 1.0, 0.17, -24, false], [0, 0.82, 1.06, 0.19, 22, false]]
		"au_linhas": v = [[0, 1.0, 1.02, 0.56, 10, false]]
		"au_palavras": v = [[0, 1.0, 1.05, 0.66, 14, false]]
		"au_vitral": v = [[0, 1.0, 1.02, 0.5, 18, false]]
		"au_trancado": v = [[1, 1.0, 1.06, 0.62, -14, false], [0, 1.0, 1.06, 0.62, 14, false]]
		"au_passos": for i in 5: v.append([0, 0.3 + i * 0.35, 2.52 - 14.6 * 0.098, 0.098, 14, true])
		"au_termica": v = [[0, 1.0, 1.02, 0.56, 6, false]]
		"au_sombra": v = [[0, 1.0, 0.92 - 14.6 * 0.034, 0.034, 0, true]]
		"au_janelas": for i in mini(n, 4): v.append([i, [0.44, 1.56, 1.0, 0.44][i], [0.78, 1.3, 1.82, 1.82][i], 0.105, [18, -18, 0, 12][i], false])
		"au_globo": v = [[0, 1.0, 1.66 - 14.6 * 0.044, 0.044, 0, true]]
		"au_ampulheta": v = [[0, 1.0, 1.9 - 14.6 * 0.03, 0.03, 0, true]]
		"au_iris": v = [[0, 1.0, 1.52 - 14.6 * 0.036, 0.036, 0, true]]
		"au_passaporte": v = [[0, 0.56, 0.96, 0.19, 0, false]]
		"au_ingresso": v = [[0, 1.0, 0.98, 0.33, 12, false]] if n < 2 else [[1, 1.32, 0.94, 0.27, -18, false], [0, 0.74, 1.04, 0.29, 18, false]]
		"au_vinil": v = [[0, 0.95, 0.94, 0.35, 16, false]]
		"au_revista": v = [[0, 1.0, 1.12, 0.52, 10, false]]
		"au_letreiro": v = [[0, 1.45, 2.66 - 14.6 * 0.042, 0.042, 0, true]]
		"au_campo": v = [[0, 1.0, 0.72, 0.112, 6, true]]
		"au_labirinto": v = [[0, 1.0, 1.34 - 14.6 * 0.02, 0.02, 0, true]]
		"au_escadas": v = [[0, 1.42, 0.79 - 14.6 * 0.024, 0.024, 0, true]]
		"au_lua": for i in mini(n, 3): v.append([i, 1.0 + [0.0, 0.2, -0.2][i], 2.06 - 14.6 * 0.04, 0.04, 0, true])
		"au_borda": v = [[0, 1.0, 0.72, 0.092, 6, true]]
		"au_constelacao": v = [[0, 1.0, 1.0, 0.5, 26, false]]
		"au_flores": v = [[0, 1.0, 1.0, 0.44, 0, false]]
		"au_quebra": v = [[0, 1.0, 1.04, 0.62, 12, false]]
		"au_planta": v = [[0, 1.0, 0.5, 0.112, 0, true]]
		"au_retrovisor": v = [[0, 1.0, 0.63, 0.44, 0, false]]
		"au_geometria": v = [[0, 1.12, 2.3 - 14.6 * 0.045, 0.045, 0, true]]
		"au_fios": v = [[0, 1.0, 1.02, 0.076, 0, true]]
		"au_xadrez": for i in mini(n, 4): v.append([i, [0.6, 1.4, 0.2, 1.8][i], [0.5, 0.9, 1.3, 1.7][i], 0.125, 0, false])
		"au_mesa": v = [[0, 1.0, 1.14, 0.15, 6, false]]
		_: v = CapaAutor2.lugares(comp, n)
	return v.filter(func(q): return q[0] < n)


# ---------------------------------------------------------------- ajudas

static func _p(v: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, v.size(), 2): r.append(Vector2(v[i], v[i + 1]))
	return r


static func _papel(e: Dictionary, c: Array) -> Array:
	return [c[2], c[0]] if (int(e.semente) / 7) % 2 == 0 else [c[0], c[2]]


## Tudo o que fica fora da forma vira a cor dada; dentro continua a imagem.
static func _janela(im: Image, d: String, cor: Color, w: int, h: int) -> void:
	var s := Svg.new()
	s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + d, cor, 'fill-rule="evenodd"')
	CapaReal._folha(im, s, w, h)


static func _luzes(im: Image) -> PackedByteArray:
	var q: Image = im.duplicate()
	q.convert(Image.FORMAT_L8)
	return q.get_data()


static func _de(l: PackedByteArray, w: int, h: int, p: Vector2) -> float:
	return l[clampi(int(p.y * w * 0.5), 0, h - 1) * w + clampi(int(p.x * w * 0.5), 0, w - 1)] / 255.0


static func _simbolo(s: Svg, nome: String, o: Vector2, k: float, a: Color, b: Color, x: Color, giro := 0.0) -> void:
	s.em(o, k, giro)
	Motivos.desenha(s, nome, a, b, x)
	s.fecha()


## Cor lisa, para figura vista como vulto.
static func _vulto(e: Dictionary, q: Array, cor: Color, w: int, h: int) -> Image:
	return Capa._pessoa(e.pers[q[0]], q, w, h, func(x: Color) -> Color: return cor.lerp(x, 0.06), "contra", 0.0)


static func _com_pose(e: Dictionary, i: int, pose: String) -> Dictionary:
	var g: Dictionary = e.pers[i].duplicate()
	g.op = g.op.duplicate()
	g.op.pose = pose
	return {"pers": {i: g}, "trato": e.trato}


## Rosto na luz de estúdio sobre fundo próprio: a matéria-prima das ideias que transformam o retrato em outra coisa.
static func _base(e: Dictionary, c: Array, qs: Array, w: int, h: int, fundo: Color, luz := "cinema") -> Image:
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	im.fill(fundo)
	for q in qs: CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, luz, e.lado, 0.5))
	return im


static func _motivos(e: Dictionary, r: RandomNumberGenerator, n: int) -> Array:
	var v := [e.motivo] if e.motivo != "" else []
	var tab: Array = ["chave", "carta", "relogio", "telefone", "xicara", "rosa", "maleta", "violao", "vela", "anel", "chapeu", "claquete", "olho", "coracao", "taca", "estrela", "bicicleta", "microfone", "lampada", "garrafa"].filter(func(x): return Motivos.TODOS.has(x))
	while v.size() < n:
		var x: String = tab[r.randi() % tab.size()]
		tab.erase(x)
		v.append(x)
	return v


# ---------------------------------------------------------------- a cena

static func cena(e: Dictionary, c: Array, t: Dictionary, w: int, h: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	var lado: float = e.lado
	var P := _papel(e, c)
	var amb := CapaReal._ambiente(e)
	if amb.trim_prefix("filme_") in CapaReal.LISOS: amb = ["filme_mar", "filme_montanhas", "filme_ceu", "filme_floresta"][int(e.semente) % 4]
	var qs := Capa._gente(e)
	var rostos := []
	var quem := []
	for q in qs:
		rostos.append(Rect2(q[1] - 0.8 * q[3], q[2] - 0.9 * q[3], 1.6 * q[3], 2.0 * q[3]))
		quem.append(q[0])
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	im.fill(P[0])
	var s := Svg.new()
	match e.comp:
		"au_quadro":
			im = CapaReal._tela(amb, c, e.semente, 1.45, w, h)
			Luz.desfoca(im, 0.006)
			for q in qs: CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, "cinema", signf(1.0 - q[1] + 0.01), 0.5))
			CapaReal.revela(im, c, 0.22, e.trato == "pb")
			var d: String = [Svg.ret(0.42, 0.62, 1.16, 1.02), Svg.oval(Vector2(1, 1.12), 0.52, 0.6), CapaIdeias._arco(0.48, 0.52, 1.04, 1.2), Svg.oval(Vector2(1, 1.12), 0.58, 0.58)][int(e.semente) / 3 % 4]
			var campo: Color = [P[0], c[3], c[1].lerp(c[2], 0.25)][int(e.semente) / 5 % 3]
			_janela(im, d, campo, w, h)
			s.traco(d, Color(c[0], 0.65), 0.008)
		"au_linhas":
			var luz := _luzes(_suave(_base(e, c, qs, w, h, Color.BLACK), 60))
			im.fill(c[0].darkened(0.5))
			var dest := 18 + int(e.semente) % 26
			for i in 62:
				var y := 0.28 + i * 0.0335
				var pts := PackedVector2Array()
				for k in 91:
					var x := 0.12 + k * 1.76 / 90.0
					var borda := smoothstep(0.12, 0.5, x) * (1.0 - smoothstep(1.5, 1.88, x))
					pts.append(Vector2(x, y - _de(luz, w, h, Vector2(x, y + 0.02)) * 0.17 * borda - r.randf() * 0.006 * borda))
				var fech := pts.duplicate()
				fech.append_array(PackedVector2Array([Vector2(1.88, y + 0.05), Vector2(0.12, y + 0.05)]))
				s.pinta(Svg.reta(fech), c[0].darkened(0.5))
				s.traco(Svg.reta(pts, false), c[3] if i == dest else c[2], 0.0095)
		"au_palavras": _palavras(im, e, c, qs, w, h)
		"au_vitral":
			var b := CapaReal._tela(amb, c, e.semente, 1.7, w, h)
			CapaReal._claro(b, Vector2(1, 0.9), Vector2(0.95, 1.0), Color(c[3].lerp(c[2], 0.4), 0.75), w, h)
			for q in qs: CapaReal._poe(b, CapaReal._gente(e, c, q, w, h, "cinema", lado, 0.7))
			_vitral(s, b, c, qs[0], r, w, h)
		"au_trancado":
			var a := _base(e, c, [qs[0]], w, h, c[1])
			var b := _base(e, c, [qs[-1]], w, h, c[3].darkened(0.1))
			var n := 13
			for i in n:
				var x0 := i * w / n
				var x1 := (i + 1) * w / n
				im.blit_rect(a if i % 2 else b, Rect2i(x0, 0, x1 - x0, h), Vector2i(x0, 0))
				var fx := 2.0 * i / n
				s.forma(Svg.ret(fx, 0, 0.05, 3), s.linear(Vector2(fx, 0), Vector2(fx + 0.05, 0), [[0.0, Color(0, 0, 0, 0.42)], [1.0, Color(0, 0, 0, 0)]]))
			s.forma(Svg.ret(0, 2.1, 2, 0.9), s.linear(Vector2(0, 2.05), Vector2(0, 2.5), [[0.0, Color(c[0], 0)], [1.0, c[0]]]))
		"au_passos":
			var chao := 2.52
			s.forma(Svg.ret(0, chao - 0.06, 2, 3), s.linear(Vector2(0, chao - 0.06), Vector2(0, 3), [[0.0, Color(c[1], 0.0)], [0.2, Color(c[1], 0.5)], [1.0, Color(c[1], 0.15)]]))
			CapaReal._folha(im, s, w, h)
			s = Svg.new()
			var ps := ["parado", "relaxado", "sentinela", "corre", ["vitoria", "danca", "heroi", "recua"][int(e.semente) % 4]]
			for i in qs.size():
				var q: Array = qs[i if lado > 0 else qs.size() - 1 - i]
				var g := Capa._pessoa(_com_pose(e, q[0], ps[i]).pers[q[0]], q, w, h, Callable(), "estudio", lado)
				if i < 4:
					var f := 0.16 + 0.17 * i
					CapaReal._dissolve(g, 9.0, 9.1, Vector2.ZERO, Vector2.ZERO, f)
				CapaReal._poe(im, g)
			rostos = [rostos[-1] if lado > 0 else rostos[0]]
			quem = [0]
		"au_termica": _termica(im, s, e, qs, w, h, r)
		"au_sombra": _sombra(im, e, c, qs, w, h, lado)
		"au_janelas": _janelas(im, e, c, qs, r, w, h)
		"au_globo": im = _globo(e, c, qs, amb, r, w, h)
		"au_ampulheta": im = _ampulheta(e, c, qs, amb, r, w, h)
		"au_iris": im = _iris(e, c, qs, amb, r, w, h)
		"au_mesa":
			var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
			im.fill(campo)
			var ms := _motivos(e, r, 11)
			var k := 0
			for y in 4: for x in 3:
				var o := Vector2(0.38 + x * 0.62, 0.46 + y * 0.425)
				if qs.size() and y == 1 and x == 1: continue
				s.borrao(o + Vector2(0.05, 0.07), 0.24, 0.2, Color(0, 0, 0, 0.28))
				var a: Color = c[0] if campo.get_luminance() > 0.3 else c[2]
				_simbolo(s, ms[k], o, 0.37, a, c[3] if campo != c[3] else c[2], campo.darkened(0.45), r.randf_range(-16, 16))
				k += 1
			if qs.size():
				CapaReal._folha(im, s, w, h)
				s = Svg.new()
				s.borrao(Vector2(1.05, 1.0), 0.36, 0.38, Color(0, 0, 0, 0.35))
				s.pinta(Svg.ret(0.72, 0.65, 0.56, 0.62), Color("f6f3ea"))
				s.pinta(Svg.ret(0.76, 0.69, 0.48, 0.46), c[1].lerp(c[2], 0.4))
				CapaReal._folha(im, s, w, h)
				s = Svg.new()
				var g := _base(e, c, [[qs[0][0], 1.0, 0.9, 0.15, 6, false]], w, h, c[1].lerp(c[2], 0.35))
				im.blit_rect(g, _px(Rect2(0.76, 0.69, 0.48, 0.46), w), _px(Rect2(0.76, 0.69, 0.48, 0.46), w).position)
				rostos = [Rect2(0.88, 0.77, 0.24, 0.3)]
		"au_xadrez": _xadrez(im, e, c, qs, r, w, h)
		"au_passaporte": _passaporte(im, e, c, qs, r, w, h)
		"au_ingresso": _ingresso(im, e, c, qs, amb, r, w, h)
		"au_vinil": _vinil(im, e, c, qs, amb, r, w, h)
		"au_revista": _revista(im, e, c, qs, w, h)
		"au_letreiro": im = _letreiro(e, c, qs, amb, t, r, w, h)
		"au_campo": _campo(im, e, c, qs, r, w, h)
		"au_labirinto":
			var o := Vector2(1.0, 1.18)
			im.fill(P[0])
			for i in 9:
				var raio := 0.16 + i * 0.095
				var ab := r.randf() * TAU
				var folga := 0.13 / raio
				var pts := PackedVector2Array()
				for k in 60: pts.append(o + Vector2.from_angle(ab + folga + (TAU - folga * 2.0) * k / 59.0) * raio)
				s.traco(Svg.curva(pts), P[1], 0.03)
				if i < 8: for k in 2 + i / 2:
					var a := r.randf() * TAU
					s.traco(Svg.reta(PackedVector2Array([o + Vector2.from_angle(a) * raio, o + Vector2.from_angle(a) * (raio + 0.095)]), false), P[1], 0.03)
			s.forma(Svg.oval(o, 0.125, 0.125), s.radial(o, 0.13, [[0.0, c[3].lerp(Color.WHITE, 0.35)], [1.0, c[3]]]))
			CapaReal._folha(im, s, w, h)
			s = Svg.new()
			for q in qs: CapaReal._poe(im, _vulto(e, q, c[0].darkened(0.3), w, h))
		"au_escadas": _escadas(im, e, c, qs, r, w, h)
		"au_lua":
			im = CapaReal._tela("filme_espaco" if e.semente % 3 == 0 else "filme_fumaca", c, e.semente, 2.6, w, h)
			im.adjust_bcs(0.5, 1.0, 0.8)
			for i in 90: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 2.2), 0.004, 0.004), Color(c[2], r.randf_range(0.2, 0.9)))
			var o := Vector2(1.0, 1.16)
			var cor: Color = c[2] if e.semente % 2 else c[3].lerp(c[2], 0.3)
			s.borrao(o, 1.25, 1.25, Color(cor, 0.45))
			s.forma(Svg.oval(o, 0.76, 0.76), s.radial(o + Vector2(-0.2, -0.2), 1.1, [[0.0, cor.lightened(0.3)], [0.65, cor], [1.0, cor.darkened(0.35)]]))
			s.recorta(Svg.oval(o, 0.76, 0.76))
			for i in 16: s.borrao(o + Vector2.from_angle(r.randf() * TAU) * r.randf() * 0.68, r.randf_range(0.06, 0.26), r.randf_range(0.05, 0.2), Color(cor.darkened(0.55), 0.3))
			for i in 22:
				var q := o + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * 0.7
				var z := r.randf_range(0.012, 0.05)
				s.traco(Svg.oval(q, z, z * 0.92), Color(cor.darkened(0.4), 0.45), z * 0.25)
				s.pinta(Svg.oval(q + Vector2(z, z) * 0.12, z * 0.8, z * 0.74), Color(cor.darkened(0.5), 0.25))
			s.fecha()
			s.pinta(Svg.curva(_p([-0.2, 2.4, 0.3, 2.16, 1.0, 2.05, 1.6, 2.14, 2.2, 2.32, 2.2, 3.2, -0.2, 3.2]), true), c[0].darkened(0.65))
			CapaReal._folha(im, s, w, h)
			s = Svg.new()
			for q in qs: CapaReal._poe(im, _vulto(e, q, c[0].darkened(0.68), w, h))
		"au_borda": _borda(im, e, c, qs, amb, r, w, h)
		"au_constelacao": _constelacao(im, s, e, c, qs, r, w, h)
		"au_flores": _flores(im, e, c, qs, amb, r, w, h)
		"au_quebra": _quebra(im, e, c, qs, amb, r, w, h)
		"au_planta": _planta(im, e, c, qs, r, w, h)
		"au_retrovisor": im = _retrovisor(e, c, qs, r, w, h)
		"au_geometria": _geometria(im, e, c, qs, r, w, h)
		"au_praia": _praia(im, e, c, r, w, h)
		"au_fios": _fios(im, e, c, qs, r, w, h)
		_: im = CapaAutor2.cena(im, e, c, qs, amb, r, w, h, rostos, quem)
	CapaReal._folha(im, s, w, h)
	return [im, rostos, quem]


static func _px(a: Rect2, w: int) -> Rect2i:
	return Rect2i(Vector2i(a.position * w * 0.5), Vector2i(a.size * w * 0.5))


static func _suave(im: Image, lado: int) -> Image:
	return Impressao._simples(im, lado)


# ---------------------------------------------------------------- o retrato vira matéria

static func _palavras(im: Image, e: Dictionary, c: Array, qs: Array, w: int, h: int) -> void:
	var luz := _luzes(_base(e, c, qs, w, h, Color(0.045, 0.045, 0.045), "estudio"))
	var s := Svg.new()
	var frase: String = String(e.titulo).to_upper() + "  "
	var tam := 0.062
	var lg := maxf(0.2, Letras.largura(frase, "LeagueGothic", tam, 0.02))
	var linha := Letras.caminho(frase.repeat(ceili(2.6 / lg)), "LeagueGothic", tam, Vector2.ZERO, 0.0, 0.02)
	for i in 48:
		s.abre('transform="translate(%s)"' % Svg.pt(Vector2(-fmod(i * 0.37, lg), 0.08 + i * 0.053)))
		s.pinta(linha, Color.WHITE)
		s.fecha()
	var m := s.imagem(w, h, Capa.FOLHA, false)
	m.convert(Image.FORMAT_RGBA8)
	var a := m.get_data()
	var breu: Color = c[0].darkened(0.55)
	var tab := PackedByteArray()
	for i in 256:
		var l := clampf(pow(i / 255.0 * 1.75, 0.8), 0.0, 1.0)
		var q: Color = breu.lerp(c[1], l * 2.2) if l < 0.4545 else c[1].lerp(c[2], (l - 0.4545) / 0.5455)
		tab.append_array([q.r8, q.g8, q.b8, int(clampf(0.12 + l * 1.5, 0, 1) * 255)])
	for i in luz.size():
		var k := i * 4
		if a[k + 3] == 0: continue
		var j := luz[i] * 4
		a[k] = tab[j]; a[k + 1] = tab[j + 1]; a[k + 2] = tab[j + 2]
		a[k + 3] = a[k + 3] * tab[j + 3] >> 8
	im.fill(breu)
	CapaReal._poe(im, Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, a))


static func _vitral(s: Svg, b: Image, c: Array, q: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var pts := PackedVector2Array()
	for y in 13: for x in 9: pts.append(Vector2((x - 0.2 + r.randf() * 0.7) * 0.25, (y - 0.2 + r.randf() * 0.7) * 0.25))
	var o := Vector2(q[1], q[2])
	for i in 430: pts.append(o + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * Vector2(q[3] * 0.95, q[3] * 1.35))
	for z in [[-0.36, -0.08], [0.36, -0.08], [-0.2, -0.08], [0.2, -0.08], [0.0, 0.28], [0.0, 0.05], [-0.25, 0.52], [0.25, 0.52], [0.0, 0.5], [0.0, 0.62], [-0.28, -0.26], [0.28, -0.26]]: pts.append(o + Vector2(z[0], z[1]) * q[3])
	for z in [[-0.2, -0.2], [2.2, -0.2], [-0.2, 3.2], [2.2, 3.2]]: pts.append(Vector2(z[0], z[1]))
	var peq := _suave(b, maxi(110, w / 2))
	var tri := Geometry2D.triangulate_delaunay(pts)
	for i in range(0, tri.size(), 3):
		var p := PackedVector2Array([pts[tri[i]], pts[tri[i + 1]], pts[tri[i + 2]]])
		var m := (p[0] + p[1] + p[2]) / 3.0
		var cor := peq.get_pixel(clampi(int(m.x * w * 0.5), 0, w - 1), clampi(int(m.y * w * 0.5), 0, h - 1))
		cor.s = minf(1.0, cor.s * 1.4)
		cor.v = clampf(cor.v * r.randf_range(0.94, 1.2), 0, 1)
		var perto := ((m - o) / Vector2(q[3], q[3] * 1.35)).length() < 1.0
		s.pinta(Svg.reta(p), cor, 'stroke="%s" stroke-width="%s" stroke-linejoin="round"' % [Svg.hexa(cor.darkened(0.18) if perto else c[0].darkened(0.7)), Svg.f(0.003 if perto else 0.012)])


static func _termica(im: Image, s: Svg, e: Dictionary, qs: Array, w: int, h: int, r: RandomNumberGenerator) -> void:
	var luz := _luzes(_suave(_base(e, [Color.BLACK, Color.GRAY, Color.WHITE, Color.WHITE], qs, w, h, Color(0.07, 0.07, 0.07)), 130))
	var ramp := [Color("06021f"), Color("2a0a6e"), Color("8b1a9c"), Color("e0403f"), Color("ff9a1f"), Color("fff06a"), Color("ffffff")]
	var tab := PackedByteArray()
	for i in 256:
		var q := Impressao._rampa(ramp, clampf(i / 255.0 * 1.25, 0, 1))
		tab.append_array([q.r8, q.g8, q.b8])
	var d := PackedByteArray()
	d.resize(w * h * 4)
	for i in luz.size():
		var j := luz[i] * 3
		var k := i * 4
		d[k] = tab[j]; d[k + 1] = tab[j + 1]; d[k + 2] = tab[j + 2]; d[k + 3] = 255
	im.set_data(w, h, false, Image.FORMAT_RGBA8, d)
	var br := Color(1, 1, 1, 0.9)
	for x in [-1.0, 1.0]: for y in [-1.0, 1.0]:
		var o := Vector2(1, 1.04) + Vector2(x * 0.62, y * 0.72)
		s.traco(Svg.reta(PackedVector2Array([o - Vector2(0, y * 0.16), o, o - Vector2(x * 0.16, 0)]), false), br, 0.011)
	s.traco(Svg.reta(_p([1.0, 0.94, 1.0, 1.14]), false), br, 0.007)
	s.traco(Svg.reta(_p([0.9, 1.04, 1.1, 1.04]), false), br, 0.007)
	s.forma(Svg.ret(1.82, 0.5, 0.05, 1.3), s.linear(Vector2(0, 1.8), Vector2(0, 0.5), range(7).map(func(i): return [i / 6.0, ramp[i]])))
	s.pinta(Letras.caminho("%d,%d °C" % [36 + r.randi() % 3, r.randi() % 10], "VT323", 0.13, Vector2(1.1, 0.36), 0.0), br)
	s.pinta(Letras.caminho("REC", "VT323", 0.13, Vector2(0.24, 0.36), 0.0), br)
	s.pinta(Svg.oval(Vector2(0.18, 0.325), 0.028, 0.028), Color("ff3030"))


static func _constelacao(im: Image, s: Svg, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var luz := _luzes(_base(e, c, qs, w, h, Color.BLACK, "estudio"))
	var fraco := _base(e, c, qs, w, h, Color(0, 0, 0, 0), "contra")
	fraco.adjust_bcs(0.8, 1.0, 0.5)
	CapaReal._dissolve(fraco, 1.5, 2.3, Vector2.ZERO, Vector2.ZERO, 0.34)
	im.fill(c[0].darkened(0.45))
	var o := Vector2(1, 1.1)
	s.borrao(o, 1.3, 1.4, Color(c[1], 0.45))
	for i in 5: s.traco(Svg.oval(o, 0.3 + i * 0.22, 0.3 + i * 0.22), Color(c[2], 0.22), 0.005)
	for i in 12: s.traco(Svg.reta(PackedVector2Array([o + Vector2.from_angle(TAU * i / 12) * 0.3, o + Vector2.from_angle(TAU * i / 12) * 1.18]), false), Color(c[2], 0.13), 0.004)
	for i in 60:
		var a := TAU * i / 60
		s.traco(Svg.reta(PackedVector2Array([o + Vector2.from_angle(a) * 1.18, o + Vector2.from_angle(a) * (1.22 if i % 5 else 1.26)]), false), Color(c[2], 0.4), 0.005)
	CapaReal._folha(im, s, w, h)
	CapaReal._poe(im, fraco)
	s.corpo.clear()
	s.defs.clear()
	s._borroes.clear()
	var fortes := PackedVector2Array()
	for i in 5200:
		var p := Vector2(r.randf() * 2.0, r.randf() * 2.45)
		var l := _de(luz, w, h, p)
		if r.randf() > pow(l, 1.5) * 1.5 + 0.02: continue
		var z := r.randf_range(0.0028, 0.0075)
		s.pinta(Svg.oval(p, z, z), Color(c[2].lerp(c[3], r.randf() * 0.5), clampf(0.35 + l, 0, 1)))
		if l > 0.35 and fortes.size() < 46 and r.randf() < 0.14: fortes.append(p)
	if fortes.size() > 6:
		var tri := Geometry2D.triangulate_delaunay(fortes)
		for i in range(0, tri.size(), 3): if fortes[tri[i]].distance_to(fortes[tri[i + 1]]) < 0.42: s.traco(Svg.reta(PackedVector2Array([fortes[tri[i]], fortes[tri[i + 1]]]), false), Color(c[3], 0.55), 0.005)
	for p in fortes:
		s.borrao(p, 0.045, 0.045, Color(c[3], 0.6))
		s.pinta(Bandeira.estrela(p, 0.026, r.randf() * 60), c[2].lightened(0.3))


static func _quebra(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var foto := CapaReal._tela(amb, c, e.semente, 1.7, w, h)
	Luz.desfoca(foto, 0.015)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.55))
	CapaReal.revela(foto, c, 0.2, e.trato == "pb")
	im.blit_rect(foto, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var nx := 5
	var ny := 7
	var L := 0.4
	var faltam := {}
	while faltam.size() < 5: faltam[Vector2i(r.randi() % nx, r.randi() % 6)] = true
	var s := Svg.new()
	var lado_h := {}
	var lado_v := {}
	for y in ny + 1: for x in nx + 1:
		lado_h[Vector2i(x, y)] = 1.0 if r.randf() < 0.5 else -1.0
		lado_v[Vector2i(x, y)] = 1.0 if r.randf() < 0.5 else -1.0
	# o encaixe de um lado, de a até b, com a orelha para a esquerda ou para a direita
	var orelha := func(a: Vector2, b: Vector2, k: float) -> PackedVector2Array:
		var d := b - a
		var n := d.orthogonal() * k
		var v := PackedVector2Array([a, a + d * 0.36 + n * 0.02, a + d * 0.42 + n * 0.06])
		for i in 7: v.append(a + d * 0.5 + n * 0.15 + (d.rotated(PI) * cos(PI * 1.35 * (i / 6.0 - 0.5) + 0.0) * 0.0) + Vector2(-cos(lerpf(-0.85, PI + 0.85, i / 6.0)) * d.length() * 0.13, 0).rotated(d.angle()) + n.normalized() * sin(lerpf(-0.85, PI + 0.85, i / 6.0)) * d.length() * 0.12)
		v.append_array(PackedVector2Array([a + d * 0.58 + n * 0.06, a + d * 0.64 + n * 0.02, b]))
		return v
	var fundo: Color = c[3] if e.semente % 2 else c[2]
	for f in faltam:
		var a := Vector2(f.x, f.y) * L
		var p: PackedVector2Array = orelha.call(a, a + Vector2(L, 0), lado_h[f])
		p.append_array(orelha.call(a + Vector2(L, 0), a + Vector2(L, L), lado_v[f + Vector2i(1, 0)]))
		var baixo: PackedVector2Array = orelha.call(a + Vector2(0, L), a + Vector2(L, L), lado_h[f + Vector2i(0, 1)])
		baixo.reverse()
		p.append_array(baixo)
		var esq: PackedVector2Array = orelha.call(a, a + Vector2(0, L), lado_v[f])
		esq.reverse()
		p.append_array(esq)
		var d := Svg.reta(p)
		s.pinta(d, fundo)
		s.recorta(d)
		s.traco(d, Color(0, 0, 0, 0.3), 0.05)
		s.fecha()
	for y in ny + 1: for x in nx:
		if y > 0 and y < ny and y * L < 2.5: s.traco(Svg.reta(orelha.call(Vector2(x, y) * L, Vector2(x + 1, y) * L, lado_h[Vector2i(x, y)]), false), Color(0, 0, 0, 0.42), 0.009)
	for y in ny: for x in nx + 1:
		if x > 0 and x < nx and y * L < 2.4: s.traco(Svg.reta(orelha.call(Vector2(x, y) * L, Vector2(x, y + 1) * L, lado_v[Vector2i(x, y)]), false), Color(0, 0, 0, 0.42), 0.009)
	CapaReal._folha(im, s, w, h)


# ---------------------------------------------------------------- figura e cenário

static func _sombra(im: Image, e: Dictionary, c: Array, qs: Array, w: int, h: int, lado: float) -> void:
	var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
	im.fill(campo)
	var s := Svg.new()
	s.forma(Svg.ret(0, 0, 2, 3), s.radial(Vector2(1, 0.7), 2.4, [[0.0, Color(1, 1, 1, 0.22)], [1.0, Color(0, 0, 0, 0.28)]]))
	CapaReal._folha(im, s, w, h)
	if qs.is_empty(): return
	var breu: Color = c[0].darkened(0.2)
	# a sombra é de outra pessoa, ou da mesma em outra pose
	var dono: int = 1 if e.pers.size() > 1 else 0
	var g := Capa._pessoa(_com_pose(e, dono, ["heroi", "vitoria", "soco", "danca"][int(e.semente) / 4 % 4]).pers[dono], [dono, 1.0, 0.36, 0.12, 0, true], w, h, func(_x: Color) -> Color: return breu, "contra", 0.0)
	g.convert(Image.FORMAT_RGBA8)
	var u := g.get_used_rect()
	g = g.get_region(u)
	g.flip_y()
	g.resize(int(u.size.x * 1.25), int(w * 0.82), Image.INTERPOLATE_BILINEAR)
	var y0 := int(0.905 * w * 0.5)
	for y in g.get_height():   # quanto mais longe do pé, mais inclinada
		im.blend_rect(g, Rect2i(0, y, g.get_width(), 1), Vector2i(int(w * 0.5 - g.get_width() * 0.5 + lado * y * 0.2), y0 + y))
	for q in qs: CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, "estudio", lado, 0.3))


static func _janelas(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var par: Color = c[0].lerp(c[1], 0.45 if e.semente % 2 else 0.12)
	im.fill(par)
	var s := Svg.new()
	for y in 48:
		var x := -0.1 * (y % 2)
		while x < 2.0:
			s.pinta(Svg.ret(x + 0.004, y * 0.0625 + 0.004, 0.192, 0.054, 0.004), Color(par.lightened(0.12) if r.randf() < 0.5 else par.darkened(0.14), 0.55))
			x += 0.2
	CapaReal._folha(im, s, w, h)
	s = Svg.new()
	var por := {}
	for q in qs: por[Vector2i(roundi((q[1] - 0.44) / 0.56), roundi((q[2] - 0.78) / 0.52) + 1)] = q
	var acesa: Color = c[2].lerp(c[3], 0.45)
	for y in 4: for x in 3:
		var o := Vector2(0.44 + x * 0.56, 0.3 + y * 0.52 - 0.02)
		var a := Rect2(o.x - 0.19, o.y - 0.17, 0.38, 0.4)
		var q: Array = por.get(Vector2i(x, y), [])
		var liga: bool = not q.is_empty() or r.randf() < 0.34
		s.borrao(o, 0.38, 0.4, Color(acesa, 0.2 if liga else 0.0))
		s.pinta(Svg.ret(a.position.x - 0.03, a.position.y - 0.03, 0.44, 0.46), par.darkened(0.45))
		if liga: s.forma(Svg.ret(a.position.x, a.position.y, 0.38, 0.4), s.linear(a.position, a.end, [[0.0, acesa.lightened(0.25)], [1.0, acesa.darkened(0.12)]]))
		else: s.forma(Svg.ret(a.position.x, a.position.y, 0.38, 0.4), s.linear(a.position, a.end, [[0.0, c[0].lightened(0.1)], [1.0, c[0].darkened(0.4)]]))
		CapaReal._folha(im, s, w, h)
		s = Svg.new()
		if not q.is_empty():
			var g := _vulto(e, [q[0], o.x, o.y - 0.02, q[3], q[4], false], c[0].darkened(0.2), w, h) if (x + y) % 3 == 1 and qs.size() > 2 else CapaReal._gente(e, c, [q[0], o.x, o.y - 0.02, q[3], q[4], false], w, h, "cinema", e.lado, 0.4)
			im.blend_rect(g, _px(a, w), _px(a, w).position)
		elif liga and r.randf() < 0.5:
			s.recorta(Svg.ret(a.position.x, a.position.y, 0.38, 0.4))
			_simbolo(s, ["gato", "vela", "garrafa", "lampada", "violao", "telefone"][r.randi() % 6], o + Vector2(0.03, 0.09), 0.2, c[0].darkened(0.2), acesa, c[0])
			s.fecha()
		if r.randf() < 0.45: for i in 7: s.pinta(Svg.ret(a.position.x, a.position.y + i * 0.02, 0.38, 0.012), Color(c[2].lerp(par, 0.3), 0.75))
		s.pinta(Svg.ret(o.x - 0.008, a.position.y, 0.016, 0.4), par.darkened(0.45))
		s.pinta(Svg.ret(a.position.x, o.y + 0.03, 0.38, 0.014), par.darkened(0.45))
		s.pinta(Svg.ret(a.position.x - 0.05, a.end.y + 0.02, 0.48, 0.03), par.lightened(0.2))
		s.pinta(Svg.ret(a.position.x - 0.05, a.end.y + 0.045, 0.48, 0.018), Color(0, 0, 0, 0.4))
	s.forma(Svg.ret(0, 2.05, 2, 0.95), s.linear(Vector2(0, 2.0), Vector2(0, 2.22), [[0.0, Color(c[0].darkened(0.5), 0.0)], [1.0, Color(c[0].darkened(0.5), 0.94)]]))
	CapaReal._folha(im, s, w, h)


static func _globo(e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var o := Vector2(1.0, 1.08)
	var R := 0.72
	var dentro := CapaReal._tela(amb, c, e.semente, 1.5, w, h)
	for q in qs: CapaReal._poe(dentro, CapaReal._gente(e, c, q, w, h, "contra", e.lado, 0.6))
	CapaReal.revela(dentro, c, 0.2)
	var fora := CapaReal._tela("filme_fumaca", c, e.semente + 4, 1.9, w, h)
	fora.adjust_bcs(0.75, 1.0, 0.9)
	var s := Svg.new()
	s.borrao(o, 1.2, 1.2, Color(c[2].lerp(c[3], 0.4), 0.35))
	s.borrao(Vector2(1, 2.16), 0.8, 0.09, Color(0, 0, 0, 0.7))
	s.forma(Svg.reta(_p([0.5, 1.72, 1.5, 1.72, 1.66, 2.12, 0.34, 2.12])), s.linear(Vector2(0.34, 0), Vector2(1.66, 0), [[0.0, Color("23120c")], [0.3, Color("8a5230")], [0.55, Color("5a2f1a")], [1.0, Color("1c0e09")]]))
	s.pinta(Svg.ret(0.3, 2.08, 1.4, 0.07, 0.03), Color("3a1e12"))
	s.forma(Svg.ret(0.66, 1.84, 0.68, 0.15, 0.02), s.linear(Vector2(0.66, 0), Vector2(1.34, 0), [[0.0, Color("a87b2a")], [0.5, Color("ffe9a3")], [1.0, Color("94661c")]]))
	CapaReal._folha(fora, s, w, h)
	s = Svg.new()
	for i in 130: s.pinta(Svg.oval(o + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * R, r.randf_range(0.004, 0.014), r.randf_range(0.004, 0.014)), Color(1, 1, 1, r.randf_range(0.4, 0.95)))
	s.forma(Svg.oval(o, R, R), s.radial(o, R, [[0.0, Color(1, 1, 1, 0)], [0.8, Color(1, 1, 1, 0.02)], [0.95, Color(c[0], 0.35)], [1.0, Color(1, 1, 1, 0.55)]]))
	s.borrao(o + Vector2(-0.36, -0.4), 0.2, 0.1, Color(1, 1, 1, 0.75), -42)
	s.traco(Svg.curva(Svg.quad(o + Vector2(0.62, 0.1), o + Vector2(0.56, 0.46), o + Vector2(0.24, 0.63))), Color(1, 1, 1, 0.35), 0.03)
	CapaReal._folha(dentro, s, w, h)
	_colar(fora, dentro, Svg.oval(o, R, R), w, h)
	return fora


## Copia de b para a só o que está dentro da forma.
static func _colar(a: Image, b: Image, d: String, w: int, h: int) -> void:
	var s := Svg.new()
	s.pinta(d, Color.WHITE)
	var m := s.imagem(w, h, Capa.FOLHA, false)
	m.convert(Image.FORMAT_RGBA8)
	a.blend_rect_mask(b, m, Rect2i(0, 0, w, h), Vector2i.ZERO)


static func _ampulheta(e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var im := CapaReal._tela("filme_fumaca", c, e.semente, 1.9, w, h)
	im.adjust_bcs(0.6, 1.0, 0.9)
	CapaReal._claro(im, Vector2(1, 1.15), Vector2(1.0, 1.2), Color(c[3].lerp(c[2], 0.4), 0.4), w, h)
	var cima := Svg.curva(_p([0.44, 0.36, 1.0, 0.33, 1.56, 0.36, 1.54, 0.72, 1.3, 1.0, 1.04, 1.17, 0.96, 1.17, 0.7, 1.0, 0.46, 0.72]), true)
	var baixo := Svg.curva(_p([0.96, 1.17, 1.04, 1.17, 1.3, 1.34, 1.54, 1.62, 1.56, 1.98, 1.0, 2.01, 0.44, 1.98, 0.46, 1.62, 0.7, 1.34]), true)
	var a := CapaReal._tela(amb, c, e.semente, 0.82, w, h)
	var b := CapaReal._tela("filme_deserto" if amb != "filme_deserto" else "filme_neve", c, e.semente + 7, 1.8, w, h)
	for q in qs: CapaReal._poe(b, _vulto(e, q, c[0].darkened(0.5), w, h))
	_colar(im, a, cima, w, h)
	_colar(im, b, baixo, w, h)
	var s := Svg.new()
	s.traco(Svg.reta(_p([1.0, 1.1, 1.0, 1.86]), false), Color(c[3].lerp(c[2], 0.5), 0.9), 0.016)
	for i in 30: s.pinta(Svg.oval(Vector2(1.0 + r.randfn(0, 0.025), r.randf_range(1.2, 1.88)), 0.005, 0.005), c[3].lerp(c[2], 0.5))
	for d in [cima, baixo]:
		s.traco(d, Color(1, 1, 1, 0.5), 0.02)
		s.traco(d, Color(c[0].darkened(0.4), 0.5), 0.007)
	s.traco(Svg.curva(_p([0.55, 0.46, 0.55, 0.7, 0.74, 0.92])), Color(1, 1, 1, 0.55), 0.025)
	s.traco(Svg.curva(_p([0.56, 1.88, 0.55, 1.66, 0.74, 1.42])), Color(1, 1, 1, 0.4), 0.022)
	for y in [0.25, 1.99]: s.forma(Svg.ret(0.3, y, 1.4, 0.1, 0.03), s.linear(Vector2(0.3, 0), Vector2(1.7, 0), [[0.0, Color("4a2a12")], [0.35, Color("d8a65a")], [0.6, Color("8a5526")], [1.0, Color("2c1608")]]))
	for x in [0.35, 1.61]: s.forma(Svg.ret(x, 0.33, 0.04, 1.68), s.linear(Vector2(x, 0), Vector2(x + 0.04, 0), [[0.0, Color("5a3418")], [0.5, Color("c8924a")], [1.0, Color("3a1f0c")]]))
	CapaReal._folha(im, s, w, h)
	return im


static func _iris(e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var o := Vector2(1.0, 1.12)
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var pele: Color = c[1].lerp(c[0], 0.5)
	im.fill(pele)
	var s := Svg.new()
	s.borrao(Vector2(1, 0.55), 1.3, 0.5, Color(c[0].darkened(0.4), 0.7))
	s.borrao(Vector2(1, 1.9), 1.4, 0.5, Color(c[2], 0.16))
	var olho := Svg.curva(_p([-0.02, 1.2, 0.42, 0.72, 1.0, 0.54, 1.58, 0.7, 2.04, 1.12, 1.6, 1.58, 1.0, 1.7, 0.4, 1.56]), true)
	s.borrao(o, 1.2, 0.78, Color(c[0].darkened(0.6), 0.6))
	s.forma(olho, s.radial(o, 1.1, [[0.0, c[2].lightened(0.35)], [0.62, c[2].lerp(Color.WHITE, 0.2)], [1.0, c[2].darkened(0.5)]]))
	s.recorta(olho)
	for i in 26:
		var a := (0.0 if i % 2 else PI) + r.randf_range(-0.42, 0.42)
		var p0 := o + Vector2.from_angle(a) * Vector2(1.05, 0.7)
		s.traco(Svg.curva(PackedVector2Array([p0, p0.lerp(o, 0.18) + Vector2(0, r.randf_range(-0.03, 0.03)), p0.lerp(o, r.randf_range(0.25, 0.42))])), Color("b8372a", 0.35), 0.006)
	s.forma(Svg.oval(o, 0.56, 0.56), s.radial(o, 0.56, [[0.0, c[3].lightened(0.3)], [0.62, c[3]], [0.9, c[3].darkened(0.55)], [1.0, c[0].darkened(0.6)]]))
	for i in 150:
		var a := TAU * i / 150.0 + r.randf_range(-0.02, 0.02)
		s.traco(Svg.reta(PackedVector2Array([o + Vector2.from_angle(a) * 0.36, o + Vector2.from_angle(a + r.randf_range(-0.03, 0.03)) * r.randf_range(0.44, 0.54)]), false), Color([c[2], c[0], c[3].lightened(0.4)][i % 3], 0.4), 0.007)
	s.fecha()
	CapaReal._folha(im, s, w, h)
	var tela := CapaReal._tela(amb, c, e.semente, 1.38, w, h)
	CapaReal._claro(tela, Vector2(1, 1.2), Vector2(0.5, 0.35), Color(c[2], 0.5), w, h)
	for q in qs: CapaReal._poe(tela, _vulto(e, q, c[0].darkened(0.55), w, h))
	_colar(im, tela, Svg.oval(o, 0.4, 0.4), w, h)
	s = Svg.new()
	s.traco(Svg.oval(o, 0.4, 0.4), Color(c[0].darkened(0.6), 0.85), 0.03)
	s.recorta(olho)
	s.forma(Svg.ret(0, 0.5, 2, 0.5), s.linear(Vector2(0, 0.52), Vector2(0, 0.98), [[0.0, Color(c[0].darkened(0.7), 0.75)], [1.0, Color(c[0], 0)]]))
	s.fecha()
	s.borrao(o + Vector2(-0.2, -0.24), 0.1, 0.075, Color(1, 1, 1, 0.95), -30)
	s.borrao(o + Vector2(0.24, 0.26), 0.05, 0.04, Color(1, 1, 1, 0.6))
	var cil := c[0].darkened(0.75) as Color
	s.traco(Svg.curva(_p([-0.05, 1.22, 0.42, 0.72, 1.0, 0.54, 1.58, 0.7, 2.06, 1.13])), cil, 0.05)
	s.traco(Svg.curva(_p([0.0, 1.22, 0.4, 1.56, 1.0, 1.7, 1.6, 1.58, 2.04, 1.13])), Color(cil, 0.7), 0.016)
	s.traco(Svg.curva(_p([-0.1, 0.92, 0.42, 0.52, 1.0, 0.37, 1.58, 0.5, 2.1, 0.86])), Color(cil, 0.5), 0.03)
	for i in 30:
		var x := 0.1 + i * 0.062
		var y := 0.54 + pow(absf(x - 1.0), 1.9) * 0.55
		var b := Vector2(x, y)
		var v := Vector2((x - 1.0) * 0.3, -0.24 + absf(x - 1.0) * 0.07)
		s.pinta(Svg.fita(Svg.quad(b, b + v * 0.6 + Vector2((x - 1.0) * 0.02, 0), b + v + Vector2((x - 1.0) * 0.12, 0), 5), PackedFloat32Array([0.022, 0.02, 0.016, 0.01, 0.006, 0.001])), cil)
	CapaReal._folha(im, s, w, h)
	return im


static func _letreiro(e: Dictionary, c: Array, qs: Array, amb: String, t: Dictionary, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var im := CapaReal._tela(amb if amb in ["filme_cidade", "filme_deserto", "filme_mar", "filme_rua", "filme_sertao", "filme_campo"] else "filme_deserto", c, e.semente, 2.3, w, h)
	im.adjust_bcs(0.62, 1.05, 1.0)
	var a: Rect2 = t.caixa.grow(0.1)
	a.size.x = maxf(a.size.x, 1.3); a.position.x = 1.0 - a.size.x * 0.5
	var s := Svg.new()
	var fer := c[0].darkened(0.6) as Color
	for x in [0.62, 1.1]: s.forma(Svg.ret(x, a.end.y - 0.05, 0.07, 3), s.linear(Vector2(x, 0), Vector2(x + 0.07, 0), [[0.0, fer.lightened(0.2)], [1.0, fer]]))
	s.borrao(a.get_center(), a.size.x * 0.85, a.size.y * 1.1, Color(c[3], 0.5))
	var cx := c[0].lerp(c[1], 0.35).darkened(0.25) as Color
	s.pinta(Svg.ret(a.position.x - 0.05, a.position.y - 0.05, a.size.x + 0.1, a.size.y + 0.1, 0.09), c[3].darkened(0.25))
	s.forma(Svg.ret(a.position.x, a.position.y, a.size.x, a.size.y, 0.06), s.linear(a.position, Vector2(a.position.x, a.end.y), [[0.0, cx.lightened(0.08)], [1.0, cx.darkened(0.4)]]))
	# seta de lâmpadas e placa de vagas
	var topo := a.position.y - 0.05
	var y1 := a.end.y + 0.14
	s.pinta(Svg.ret(0.62, y1, 0.62, 0.2, 0.04), fer.lightened(0.1))
	s.traco(Svg.ret(0.62, y1, 0.62, 0.2, 0.04), c[2], 0.012)
	var pl: String = ["SESSÃO ÚNICA", "SÓ ESTA NOITE", "ABERTO", "HÁ VAGAS"][int(e.semente) % 4]
	Capa._cabe(s, pl, "BebasNeue", 0.13, Vector2(0.93, y1 + 0.145), 0.54, c[3].lightened(0.35), 0.03)
	var est := Vector2(1.0 - a.size.x * 0.5 + 0.12, topo - 0.06)
	s.borrao(est, 0.3, 0.3, Color(c[3], 0.5))
	s.pinta(Bandeira.estrela(est, 0.2, -10), c[3].lightened(0.15))
	s.pinta(Bandeira.estrela(est, 0.12, -10), c[2].lightened(0.3))
	var n := 34
	var per := 2.0 * (a.size.x + a.size.y)
	for i in n:
		var d := per * i / n
		var p := a.position
		if d < a.size.x: p += Vector2(d, 0)
		elif d < a.size.x + a.size.y: p = Vector2(a.end.x, a.position.y + d - a.size.x)
		elif d < a.size.x * 2 + a.size.y: p = Vector2(a.end.x - (d - a.size.x - a.size.y), a.end.y)
		else: p = Vector2(a.position.x, a.end.y - (d - a.size.x * 2 - a.size.y))
		p += (p - a.get_center()).normalized() * 0.022
		s.borrao(p, 0.05, 0.05, Color(c[2], 0.65))
		s.pinta(Svg.oval(p, 0.015, 0.015), Color(c[2].lightened(0.6), 1.0 if r.randf() < 0.9 else 0.3))
	s.forma(Svg.ret(0, 2.4, 2, 0.6), s.linear(Vector2(0, 2.4), Vector2(0, 3), [[0.0, Color(fer, 0)], [0.5, Color(fer, 0.85)], [1.0, fer]]))
	CapaReal._folha(im, s, w, h)
	for q in qs: CapaReal._poe(im, _vulto(e, q, fer, w, h))
	return im


static func _retrovisor(e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> Image:
	var im := CapaReal._tela(["filme_deserto", "filme_rua", "filme_floresta", "filme_tempestade"][int(e.semente) % 4], c, e.semente, 1.5, w, h)
	var s := Svg.new()
	var hz := 1.5
	s.forma(Svg.reta(_p([0.96, hz, 1.04, hz, 2.3, 2.6, -0.3, 2.6])), s.linear(Vector2(0, hz), Vector2(0, 2.4), [[0.0, c[0].lerp(c[1], 0.4)], [1.0, c[0].darkened(0.35)]]))
	for i in 7:
		var a := pow((i + 0.1) / 7.0, 1.9)
		var b := pow((i + 0.55) / 7.0, 1.9)
		s.pinta(Svg.reta(_p([1.0 - 0.004 - a * 0.03, hz + a * 1.0, 1.0 + 0.004 + a * 0.03, hz + a * 1.0, 1.0 + 0.004 + b * 0.03, hz + b * 1.0, 1.0 - 0.004 - b * 0.03, hz + b * 1.0])), c[3])
	s.borrao(Vector2(1, hz), 0.5, 0.16, Color(c[2], 0.75))
	CapaReal._folha(im, s, w, h)
	# o espelho
	var esp := Svg.ret(0.16, 0.36, 1.68, 0.56, 0.2)
	var foto := CapaReal._tela("filme_rua", c, e.semente + 3, 1.0, w, h)
	Luz.desfoca(foto, 0.03)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.7))
	CapaReal.revela(foto, c, 0.25, e.trato == "pb")
	s = Svg.new()
	s.pinta(Svg.ret(0.95, -0.1, 0.1, 0.5), Color("0b0c0f"))
	s.borrao(Vector2(1, 0.72), 1.0, 0.44, Color(0, 0, 0, 0.5))
	s.pinta(Svg.ret(0.11, 0.31, 1.78, 0.66, 0.24), Color("0d0e12"))
	s.traco(Svg.ret(0.125, 0.325, 1.75, 0.63, 0.23), Color(1, 1, 1, 0.18), 0.008)
	CapaReal._folha(im, s, w, h)
	_colar(im, foto, esp, w, h)
	s = Svg.new()
	s.recorta(esp)
	s.forma(Svg.reta(_p([0.3, 0.3, 0.62, 0.3, 0.36, 1.0, 0.04, 1.0])), "#ffffff", 0.12)
	s.fecha()
	# painel do carro
	s.pinta(Svg.curva(_p([-0.2, 2.24, 0.5, 2.06, 1.0, 2.02, 1.5, 2.06, 2.2, 2.24, 2.2, 3.2, -0.2, 3.2]), true), Color("08090c"))
	s.traco(Svg.curva(_p([-0.2, 2.24, 0.5, 2.06, 1.0, 2.02, 1.5, 2.06, 2.2, 2.24])), Color(c[3], 0.35), 0.014)
	var vol := Vector2(1.0 - 0.5 * e.lado, 2.6)
	s.traco(Svg.oval(vol, 0.62, 0.52), Color("15171c"), 0.09)
	s.traco(Svg.oval(vol, 0.62, 0.52), Color(1, 1, 1, 0.1), 0.012)
	for i in 14: s.traco(Svg.reta(PackedVector2Array([Vector2(r.randf() * 2, 1.0 + r.randf()), Vector2(r.randf() * 2, 1.0 + r.randf())]), false), Color(1, 1, 1, 0.012), 0.03)
	CapaReal._folha(im, s, w, h)
	return im


static func _campo(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var s := Svg.new()
	var tipo := int(e.semente) % 3
	if tipo == 0:      # água vista do alto
		im.fill(c[1].lerp(c[0], 0.25))
		s.borrao(Vector2(1, 1.2), 1.3, 1.5, Color(c[2], 0.25))
		for i in 46:
			var o := Vector2(1.0 + r.randfn(0, 0.02), 1.2)
			var k := 0.3 + i * 0.045
			s.traco(Svg.oval(o, k * 0.72, k), Color(c[2], 0.3 * exp(-i * 0.05) + 0.06), 0.012 + r.randf() * 0.01)
		for i in 60: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.05, 0.2), 0.012, Color(c[2].lightened(0.3), 0.35), r.randf_range(-20, 20))
	elif tipo == 1:    # flores até onde a vista alcança
		im.fill(c[0].lerp(c[1], 0.5))
		for i in 90: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 3), 0.1, 0.03), c[0].lerp(c[1], r.randf()), 'transform="rotate(%d %s)"' % [r.randi() % 180, Svg.pt(Vector2(1, 1.5))])
		for i in 260: Fundos._flor(s, Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.05, 0.13), [c[3], c[2], c[1].lightened(0.3)][r.randi() % 3], [c[2], c[3], c[0]][r.randi() % 3], 5 + r.randi() % 3, r.randf() * TAU)
	else:              # tapete geométrico
		im.fill(c[1])
		for y in 9: for x in 7:
			var o := Vector2(x * 0.34 - 0.02 + (0.17 if y % 2 else 0.0), y * 0.36 + 0.05)
			for k in 4: s.pinta(Svg.reta(PackedVector2Array([o + Vector2(0, -0.2 + k * 0.045), o + Vector2(0.17 - k * 0.04, 0), o + Vector2(0, 0.2 - k * 0.045), o + Vector2(-0.17 + k * 0.04, 0)])), [c[3], c[0], c[2], c[1]][k])
	CapaReal._folha(im, s, w, h)
	for q in qs:
		var k: float = q[3]
		var v := Svg.new()
		var so := _com_pose(e, q[0], ["abraco", "relaxado", "danca", "vitoria"][int(e.semente) / 3 % 4])
		var op: Dictionary = so.pers[q[0]].op
		op.fino = k * w > 56.0
		op.cena = "estudio"
		var giro: float = e.lado * (16.0 + r.randf() * 14.0)
		v.em(Vector2(1.0 + sin(deg_to_rad(giro)) * 0.62, 1.2 - cos(deg_to_rad(giro)) * 0.62), k, giro)
		Corpo.new(v, so.pers[q[0]].f, op).desenha()
		v.fecha()
		var g := v.imagem(w, h, Capa.FOLHA, false)
		g.convert(Image.FORMAT_RGBA8)
		var b := g.duplicate()
		b.adjust_bcs(0.0, 1.0, 0.0)
		CapaReal._dissolve(b, 9.0, 9.1, Vector2.ZERO, Vector2.ZERO, 0.45)
		Luz.desfoca(b, 0.01)
		im.blend_rect(b, Rect2i(0, 0, w, h), Vector2i(int(w * 0.02), int(w * 0.03)))
		CapaReal._poe(im, g)


static func _flores(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var b := CapaReal._tela(amb, c, e.semente, 1.8, w, h)
	Luz.desfoca(b, 0.025)
	im.blit_rect(b, Rect2i(0, 0, w, h), Vector2i.ZERO)
	CapaReal._claro(im, Vector2(1, 0.95), Vector2(0.9, 1.0), Color(c[2].lerp(c[3], 0.3), 0.5), w, h)
	var s := Svg.new()
	for q in qs:
		CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.5))
		var o := Vector2(q[1], q[2] - q[3] * 0.02)
		var k: float = q[3]
		match int(e.semente) % 3:
			0, 1:      # buquê no lugar do rosto
				for i in 34:
					var a := r.randf() * TAU
					var p := o + Vector2.from_angle(a) * Vector2(k * 0.95, k * 1.12) * sqrt(r.randf())
					var v := Vector2.from_angle(a)
					s.pinta(Svg.curva(PackedVector2Array([p, p + v * k * 0.35 + v.orthogonal() * k * 0.1, p + v * k * 0.62, p + v * k * 0.35 - v.orthogonal() * k * 0.1]), true), Color("2f5a34").lerp(c[1], 0.35).lightened(r.randf() * 0.15))
				var fl := []
				for i in 30: fl.append(sqrt(r.randf()))
				fl.sort()
				fl.reverse()
				for z in fl:
					var p: Vector2 = o + Vector2.from_angle(r.randf() * TAU) * Vector2(k * 0.8, k * 0.98) * z
					var tam := k * lerpf(0.42, 0.24, z) * r.randf_range(0.85, 1.2)
					var cor: Color = [c[3], c[2], c[3].lerp(c[2], 0.5), c[1].lightened(0.35)][r.randi() % 4]
					s.borrao(p + Vector2(0.01, 0.02), tam * 1.05, tam * 0.95, Color(0, 0, 0, 0.35))
					for anel in 3: for i in 7:
						var v := Vector2.from_angle(TAU * i / 7.0 + anel * 0.5 + z * 9.0)
						var tt: float = tam * (1.0 - anel * 0.3)
						s.forma(Svg.curva(PackedVector2Array([p, p + v.rotated(-0.45) * tt * 0.8, p + v * tt, p + v.rotated(0.45) * tt * 0.8]), true), s.radial(p, tam, [[0.0, cor.darkened(0.5)], [0.55, cor.darkened(0.08)], [1.0, cor.lightened(0.14)]]))
					s.pinta(Svg.oval(p, tam * 0.12, tam * 0.12), c[0].lerp(c[3], 0.5))
			2:         # nuvem carregada, com raio
				for i in 60:
					var p := o + Vector2(r.randfn(0, k * 0.62), r.randfn(-k * 0.1, k * 0.4))
					var z := r.randf_range(0.18, 0.5) * k
					var cor := Color("e8edf2").lerp(c[1], 0.25).darkened(clampf((p.y - o.y) / k * 0.4 + 0.25, 0, 0.6))
					s.borrao(p, z * 1.3, z, Color(cor, 0.85))
				for i in 3: _simbolo(s, "raio", o + Vector2((i - 1) * k * 0.6, k * (1.05 + 0.12 * (i % 2))), k * 0.5, c[3].lightened(0.2), c[2], c[0], (i - 1) * -10.0)
	CapaReal._folha(im, s, w, h)


# ---------------------------------------------------------------- folha desenhada

static func _escadas(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var fundo: Color = c[3] if e.semente % 2 else c[1]
	im.fill(fundo)
	var s := Svg.new()
	var ax := Vector2(0.866, 0.5)
	var ay := Vector2(-0.866, 0.5)
	var az := Vector2(0, -1)
	var P := func(o: Vector2, x: float, y: float, z: float) -> Vector2: return o + ax * x + ay * y + az * z
	var a: Color = c[2]
	var b: Color = c[2].lerp(fundo, 0.55).darkened(0.12)
	var d: Color = c[0]
	var bloco := func(o: Vector2, x: float, y: float, z: float, lx: float, ly: float, lz: float) -> void:
		s.pinta(Svg.reta(PackedVector2Array([P.call(o, x, y, z + lz), P.call(o, x + lx, y, z + lz), P.call(o, x + lx, y + ly, z + lz), P.call(o, x, y + ly, z + lz)])), a)
		s.pinta(Svg.reta(PackedVector2Array([P.call(o, x, y + ly, z + lz), P.call(o, x + lx, y + ly, z + lz), P.call(o, x + lx, y + ly, z), P.call(o, x, y + ly, z)])), b)
		s.pinta(Svg.reta(PackedVector2Array([P.call(o, x + lx, y, z + lz), P.call(o, x + lx, y + ly, z + lz), P.call(o, x + lx, y + ly, z), P.call(o, x + lx, y, z)])), d)
	# três lances que se cruzam, desenhados do fundo para a frente
	for f in 3:
		var o := Vector2([1.42, 0.62, 1.3][f], [1.06, 1.55, 2.12][f])
		var sobe := f % 2 == 0
		for i in range(8, -1, -1):
			var z := 0.055 * (8 - i)
			if sobe: bloco.call(o, i * 0.085 - 0.34, -0.1, -0.5, 0.085, 0.3, 0.5 + z)
			else: bloco.call(o, -0.1, (8 - i) * 0.085 - 0.34, -0.5, 0.3, 0.085, 0.5 + 0.055 * i)
		var arco: Vector2 = P.call(o, 0.05, 0.2, -0.28)
		s.pinta(Svg.oval(arco, 0.07, 0.12), d)
	CapaReal._folha(im, s, w, h)
	for q in qs: CapaReal._poe(im, _vulto(e, [q[0], 1.13, 0.635 - 14.6 * q[3] + 0.0, q[3], 0, true], c[0].darkened(0.3), w, h))
	s = Svg.new()
	for i in 5: s.traco(Svg.curva(PackedVector2Array([Vector2(0.2 + r.randf() * 0.4, 0.36 + i * 0.07), Vector2(0.26 + r.randf() * 0.4, 0.35 + i * 0.07)])), Color(c[0], 0.0), 0.01)
	CapaReal._folha(im, s, w, h)


static func _borda(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var b := CapaReal._tela(amb, c, e.semente, 1.72, w, h)
	CapaReal._claro(b, Vector2(1, 0.8), Vector2(0.4, 0.5), Color(c[2].lerp(c[3], 0.3), 0.6), w, h)
	for q in qs: CapaReal._poe(b, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.45))
	CapaReal.revela(b, c, 0.25)
	im.blit_rect(b, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var arco := CapaIdeias._arco(0.42, 0.42, 1.16, 1.66)
	var campo := c[0].darkened(0.1) as Color
	_janela(im, arco, campo, w, h)
	var s := Svg.new()
	s.traco(arco, c[3], 0.03)
	s.traco(arco, campo, 0.01)
	s.traco(Svg.ret(0.06, 0.06, 1.88, 2.88, 0.02), c[3], 0.012)
	s.traco(Svg.ret(0.09, 0.09, 1.82, 2.82, 0.02), Color(c[2], 0.7), 0.005)
	# metade desenhada, metade espelhada, como bordado
	var ramos := []
	for i in 7: ramos.append([Vector2(0.24, 0.42 + i * 0.29), r.randf_range(0.055, 0.095), r.randi() % 3, r.randf() * TAU])
	for i in 3: ramos.append([Vector2(0.42 + i * 0.24, 0.26 if i < 2 else 0.24), r.randf_range(0.06, 0.09), r.randi() % 3, r.randf() * TAU])
	for i in 3: ramos.append([Vector2(0.4 + i * 0.24, 2.8), r.randf_range(0.05, 0.08), r.randi() % 3, r.randf() * TAU])
	var bichos := ["corvo", "coruja", "borboleta", "olho", "lua", "sol", "mao", "gato", "cobra", "caveira", "coracao"].filter(func(x): return Motivos.TODOS.has(x))
	var bic: String = e.motivo if e.motivo != "" else bichos[r.randi() % bichos.size()]
	for m in 2:
		s.em(Vector2(2.0 * m, 0), 1.0, 0.0, m == 1)
		s.traco(Svg.curva(_p([0.16, 2.72, 0.3, 2.3, 0.18, 1.9, 0.31, 1.5, 0.17, 1.1, 0.3, 0.7, 0.2, 0.36, 0.5, 0.22, 0.9, 0.24])), c[1].lerp(c[2], 0.25), 0.018)
		for i in 18:
			var p := Vector2(0.24 + 0.07 * sin(i * 1.55), 0.34 + i * 0.13)
			var v := Vector2.from_angle((0.4 if i % 2 else PI - 0.4)) * 0.11
			s.pinta(Svg.curva(PackedVector2Array([p, p + v * 0.5 + v.orthogonal() * 0.28, p + v, p + v * 0.5 - v.orthogonal() * 0.28]), true), c[1].lerp(c[2], 0.12 + 0.3 * (i % 3) / 2.0))
		for q in ramos: Fundos._flor(s, q[0], q[1], [c[3], c[2], c[1].lightened(0.35)][q[2]], [c[2], c[3], c[2]][q[2]], 6, q[3])
		_simbolo(s, bic, Vector2(0.25, 1.24), 0.24, c[2], c[3], campo)
		_simbolo(s, "estrela", Vector2(0.62, 2.24), 0.12, c[3], c[2], campo)
		s.fecha()
	CapaReal._folha(im, s, w, h)


static func _xadrez(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var s := Svg.new()
	var ms := _motivos(e, r, 8)
	var k := 0
	var caras := {}
	for q in qs: caras[Vector2i(int(q[1] / 0.4), int((q[2] - 0.3) / 0.4))] = q
	var cs := [c[0], c[3], c[2], c[1]]
	im.fill(c[0])
	for y in 4: for x in 5:
		var a := Rect2(x * 0.4, 0.3 + y * 0.4, 0.4, 0.4)
		var cor: Color = cs[(x + y * 3 + int(e.semente)) % 4]
		s.pinta(Svg.ret(a.position.x, a.position.y, 0.402, 0.402), cor)
		if not caras.has(Vector2i(x, y)):
			if (x * 7 + y * 5 + int(e.semente)) % 3 == 0:
				match r.randi() % 3:
					0: s.pinta(Svg.oval(a.get_center(), 0.16, 0.16), cs[(x + y * 3 + int(e.semente) + 2) % 4])
					1: s.pinta(Svg.reta(PackedVector2Array([a.position, a.end, Vector2(a.position.x, a.end.y)])), cs[(x + y * 3 + int(e.semente) + 1) % 4])
					2: for i in 4: s.pinta(Svg.ret(a.position.x, a.position.y + i * 0.1, 0.4, 0.05), cs[(x + y * 3 + int(e.semente) + 2) % 4])
			else:
				var tinta: Color = c[2] if cor.get_luminance() < 0.3 else c[0]
				_simbolo(s, ms[k % ms.size()], a.get_center(), 0.29, tinta, cs[(x + y * 3 + int(e.semente) + 1) % 4] if cs[(x + y * 3 + int(e.semente) + 1) % 4] != cor else c[3], cor)
				k += 1
	CapaReal._folha(im, s, w, h)
	for z in caras:
		var q: Array = caras[z]
		var a := Rect2(z.x * 0.4, 0.3 + z.y * 0.4, 0.4, 0.4)
		var cor: Color = cs[(z.x + z.y * 3 + int(e.semente)) % 4]
		var g := _base(e, c, [[q[0], a.get_center().x, a.get_center().y, q[3], q[4], false]], w, h, cor)
		im.blit_rect(g, _px(a, w), _px(a, w).position)


static func _passaporte(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var pap: Color = Color("efe8d6").lerp(c[2], 0.35)
	im.fill(pap)
	var s := Svg.new()
	var ti := c[0].darkened(0.1) as Color
	for i in 30:   # guilhochê do papel de segurança
		var pts := PackedVector2Array()
		for k in 60: pts.append(Vector2(k * 2.0 / 59.0, 0.1 + i * 0.1 + sin(k * 0.42 + i * 0.6) * 0.09 * cos(i * 0.4 + k * 0.05)))
		s.traco(Svg.curva(pts), Color([c[1], c[3]][i % 2], 0.2), 0.005)
	s.pinta(Letras.caminho("PASSAPORTE", "LibreFranklin:wght=800", 0.115, Vector2(0.18, 0.44), 0.0, 0.08), ti)
	s.pinta(Letras.caminho("PASSPORT  ·  PASSEPORT  ·  PASAPORTE", "LibreFranklin:wght=500", 0.045, Vector2(0.18, 0.52), 0.0, 0.03), Color(ti, 0.7))
	s.pinta(Svg.ret(0.18, 0.64, 0.76, 0.96), c[1].lerp(c[2], 0.5))
	var y := 0.7
	for q in [["SOBRENOME / NAME", "PERSONAGEM"], ["TIPO / TYPE", "P"], ["ESTREIA / ISSUED", String(e.estreia).left(18) if e.estreia != "" else "EM BREVE"], ["EMISSOR / AUTHORITY", String(e.estudio).left(20) if e.estudio != "" else "CINEMA"]]:
		s.pinta(Letras.caminho(q[0], "LibreFranklin:wght=500", 0.036, Vector2(1.04, y), 0.0, 0.02), Color(ti, 0.65))
		Capa._cabe(s, String(q[1]).to_upper(), "SpecialElite", 0.08, Vector2(1.42, y + 0.1), 0.76, ti)
		y += 0.23
	CapaReal._folha(im, s, w, h)
	for q in qs:
		var a := Rect2(0.18, 0.64, 0.76, 0.96)
		var g := _base(e, c, [[q[0], 0.56, 1.02, 0.24, 0, false]], w, h, c[2].lerp(c[1], 0.3), "estudio")
		im.blit_rect(g, _px(a, w), _px(a, w).position)
	s = Svg.new()
	for i in 3:    # carimbos
		var o: Vector2 = [Vector2(1.42, 1.72), Vector2(0.86, 1.62), Vector2(1.62, 0.36)][i]
		var cor: Color = Color([c[3], c[1].darkened(0.1), Color("a3262c")][i], 0.78)
		s.em(o, 1.0, [-14, 11, 18][i])
		if i == 1:
			s.traco(Svg.ret(-0.34, -0.15, 0.68, 0.3, 0.03), cor, 0.016)
			s.pinta(Letras.caminho("ENTRADA", "LibreFranklin:wght=800", 0.1, Vector2(0, 0.0), 0.5, 0.05), cor)
			s.pinta(Letras.caminho("%02d.%02d" % [1 + r.randi() % 28, 1 + r.randi() % 12], "SpecialElite", 0.09, Vector2(0, 0.1), 0.5, 0.05), cor)
		else:
			s.traco(Svg.oval(Vector2.ZERO, 0.24, 0.24), cor, 0.016)
			s.traco(Svg.oval(Vector2.ZERO, 0.17, 0.17), cor, 0.008)
			_simbolo(s, "aviao", Vector2.ZERO, 0.24, cor, Color(cor, 0.2), cor)
		s.fecha()
	var mrz := ("P<" + String(e.titulo).to_upper().replace(" ", "<") + "<".repeat(40)).left(36)
	for i in 2: s.pinta(Letras.caminho(mrz if i == 0 else ("%09d<%s" % [r.randi() % 999999999, "0123456789BRA<<<"]).rpad(36, "<").left(36), "VT323", 0.105, Vector2(0.14, 2.76 + i * 0.09), 0.0), Color(ti, 0.85))
	s.traco(Svg.reta(_p([0, 1.98, 2, 1.98]), false), Color(0, 0, 0, 0.14), 0.012)
	CapaReal._folha(im, s, w, h)


static func _ingresso(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var campo := c[0] as Color
	var pap: Color = c[2].lerp(Color.WHITE, 0.15)
	var foto := CapaReal._tela(amb, c, e.semente, 1.55, w, h)
	Luz.desfoca(foto, 0.012)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.5))
	CapaReal.revela(foto, c, 0.35, e.trato == "pb")
	im.blit_rect(foto, Rect2i(0, 0, w, h), Vector2i.ZERO)
	_janela(im, Svg.ret(0.34, 0.56, 1.32, 1.08), pap, w, h)
	var bor := Svg.ret(-0.1, -0.1, 2.2, 3.2)
	for i in 23:   # recorte serrilhado
		var y := 0.2 + i * 0.12
		for x in [0.16, 1.84]: bor += Svg.oval(Vector2(x, y), 0.036, 0.036)
	bor += Svg.ret(0.16, 0.14, 1.68, 2.74)
	var s := Svg.new()
	s.pinta(bor, campo, 'fill-rule="evenodd"')
	s.traco(Svg.ret(0.27, 0.24, 1.46, 2.54), c[3], 0.014)
	s.pinta(Letras.caminho("ENTRADA ÚNICA", "BebasNeue", 0.17, Vector2(1, 0.47), 0.5, 0.1), c[0])
	for i in 26: s.pinta(Svg.oval(Vector2(0.2 + i * 0.064, 2.4), 0.011, 0.011), campo)
	var cor := c[0] as Color
	s.pinta(Letras.caminho("FILA", "LibreFranklin:wght=600", 0.05, Vector2(0.42, 2.52), 0.0), cor)
	s.pinta(Letras.caminho("ABCDEFGHJK"[r.randi() % 10], "BebasNeue", 0.2, Vector2(0.42, 2.71), 0.0), c[3].darkened(0.1))
	s.pinta(Letras.caminho("POLTRONA", "LibreFranklin:wght=600", 0.05, Vector2(0.68, 2.52), 0.0), cor)
	s.pinta(Letras.caminho(str(1 + r.randi() % 28), "BebasNeue", 0.2, Vector2(0.68, 2.71), 0.0), c[3].darkened(0.1))
	var x := 1.1
	while x < 1.62:
		var z := r.randf_range(0.006, 0.022)
		s.pinta(Svg.ret(x, 2.49, z, 0.22), cor)
		x += z + r.randf_range(0.008, 0.02)
	CapaReal._folha(im, s, w, h)


static func _vinil(im: Image, e: Dictionary, c: Array, qs: Array, amb: String, r: RandomNumberGenerator, w: int, h: int) -> void:
	var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
	im.fill(campo)
	var s := Svg.new()
	var o := Vector2(1.2, 0.98)
	s.borrao(Vector2(1.0, 1.22), 1.0, 1.0, Color(0, 0, 0, 0.35))
	s.pinta(Svg.oval(o, 0.74, 0.74), Color("0c0c0f"))
	for i in 22: s.traco(Svg.oval(o, 0.28 + i * 0.021, 0.28 + i * 0.021), Color(1, 1, 1, 0.05 + 0.05 * (i % 4 == 0 as int)), 0.004)
	s.recorta(Svg.oval(o, 0.74, 0.74))
	for a in [-0.75, 2.4]: s.forma(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a - 0.16) * 0.9, o + Vector2.from_angle(a + 0.16) * 0.9])), "#ffffff", 0.16)
	s.fecha()
	CapaReal._folha(im, s, w, h)
	var foto := CapaReal._tela(amb, c, e.semente, 1.5, w, h)
	Luz.desfoca(foto, 0.01)
	for q in qs: CapaReal._poe(foto, CapaReal._gente(e, c, q, w, h, "cinema", e.lado, 0.55))
	CapaReal.revela(foto, c, 0.4, e.trato == "pb")
	var a := Rect2(0.24, 0.42, 1.38, 1.38)
	im.blit_rect(foto, _px(a, w), _px(a, w).position)
	s = Svg.new()
	s.traco(Svg.oval(a.get_center(), 0.61, 0.61), Color(1, 1, 1, 0.16), 0.02)   # marca do disco na capa
	for i in 5: s.traco(Svg.reta(_p([0.24 + r.randf() * 1.38, 0.42, 0.24 + r.randf() * 1.38, 1.8]), false), Color(1, 1, 1, 0.05), 0.006)
	s.traco(Svg.ret(a.position.x, a.position.y, 1.38, 1.38), Color(1, 1, 1, 0.25), 0.012)
	s.pinta(Svg.ret(0.3, 0.48, 0.36, 0.13), c[3])
	s.pinta(Letras.caminho("ESTÉREO", "LibreFranklin:wght=800", 0.066, Vector2(0.48, 0.568), 0.5, 0.04), c[0])
	CapaReal._folha(im, s, w, h)


static func _revista(im: Image, e: Dictionary, c: Array, qs: Array, w: int, h: int) -> void:
	var campo: Color = [c[3], c[1], c[2]][int(e.semente) % 3]
	im.fill(campo)
	var s := Svg.new()
	s.borrao(Vector2(1, 1.2), 1.2, 1.5, Color(1, 1, 1, 0.22))
	var nome: String = ["PLANO", "SESSÃO", "TELA", "ROLO", "FOCO", "CORTE"][int(e.semente) / 5 % 6]
	var tinta: Color = c[0] if campo.get_luminance() > 0.35 else c[2]
	Capa._cabe(s, nome, "AbrilFatface" if e.semente % 2 else "Anton", 0.62, Vector2(1, 0.72), 1.78, tinta)
	CapaReal._folha(im, s, w, h)
	for q in qs: CapaReal._poe(im, CapaReal._gente(e, c, q, w, h, "estudio", e.lado, 0.35))
	s = Svg.new()
	var ch := [["O FILME QUE", "TODO MUNDO COMENTA"], ["12 PÁGINAS", "DOS BASTIDORES"], ["ENTREVISTA", "A DIREÇÃO ABRE O JOGO"], ["PÔSTER", "GRÁTIS NESTA EDIÇÃO"]]
	for i in 4:
		var q: Array = ch[(i + int(e.semente)) % 4]
		var esq := i % 2 == 0
		var p := Vector2(0.1 if esq else 1.9, 1.0 + (i / 2) * 0.42 + (0.0 if esq else 0.16))
		s.pinta(Letras.caminho(q[0], "Anton", 0.1, p, 0.0 if esq else 1.0), c[3] if campo != c[3] else tinta)
		var ls := Letras.quebra(q[1], 2)
		for k in ls.size(): s.pinta(Letras.caminho(ls[k], "LibreFranklin:wght=700", 0.052, p + Vector2(0, 0.075 + k * 0.062), 0.0 if esq else 1.0), tinta)
	s.pinta(Letras.caminho("Nº %d" % (100 + int(e.semente) % 800), "LibreFranklin:wght=700", 0.05, Vector2(1.9, 0.85), 1.0), tinta)
	CapaReal._folha(im, s, w, h)


static func _planta(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var az: Color = Color("12407a").lerp(c[1], 0.35)
	az.v = minf(az.v, 0.42)
	im.fill(az)
	var br := Color(0.93, 0.96, 1.0)
	var s := Svg.new()
	for i in 41: s.traco(Svg.reta(_p([i * 0.05, 0, i * 0.05, 3]), false), Color(br, 0.16 if i % 5 else 0.3), 0.003)
	for i in 61: s.traco(Svg.reta(_p([0, i * 0.05, 2, i * 0.05]), false), Color(br, 0.16 if i % 5 else 0.3), 0.003)
	s.traco(Svg.ret(0.07, 0.07, 1.86, 2.86), Color(br, 0.9), 0.01)
	CapaReal._folha(im, s, w, h)
	s = Svg.new()
	for q in qs:
		var g := Capa._pessoa(_com_pose(e, q[0], ["parado", "cintura", "heroi"][int(e.semente) % 3]).pers[q[0]], q, w, h, func(x: Color) -> Color: return az.lerp(br, clampf(0.22 + x.get_luminance() * 0.85, 0.06, 0.95)), "estudio", e.lado)
		CapaReal._poe(im, g)
		var y0: float = q[2] - q[3] * 1.15
		var y1: float = q[2] + q[3] * 14.6
		var x: float = q[1] - 0.52
		s.traco(Svg.reta(PackedVector2Array([Vector2(x, y0), Vector2(x, y1)]), false), br, 0.006)
		for y in [y0, y1]:
			s.traco(Svg.reta(PackedVector2Array([Vector2(x - 0.05, y), Vector2(q[1] + 0.2, y)]), false), Color(br, 0.6), 0.004)
			s.traco(Svg.reta(PackedVector2Array([Vector2(x - 0.03, y + 0.03), Vector2(x + 0.03, y - 0.03)]), false), br, 0.009)
		s.em(Vector2(x - 0.04, (y0 + y1) * 0.5), 1.0, -90)
		s.pinta(Letras.caminho("%d,%02d m" % [1, 58 + r.randi() % 34], "Caveat:wght=700", 0.13, Vector2.ZERO, 0.5), br)
		s.fecha()
		var notas := ["ver detalhe A", "não confiar", "ponto fraco", "peça original", "refazer"]
		for i in 3:
			var p := Vector2(q[1] + 0.04, y0 + [0.16, 0.62, 1.3][i])
			var f := Vector2(1.44, p.y - 0.12 + 0.1 * i)
			s.traco(Svg.curva(PackedVector2Array([p + Vector2(0.12, 0), p + Vector2(0.24, -0.05), f + Vector2(-0.03, -0.03)])), Color(br, 0.85), 0.006)
			s.traco(Svg.oval(p, 0.12, 0.1), Color(br, 0.7), 0.006)
			s.pinta(Letras.caminho(notas[(i * 2 + int(e.semente)) % 5], "Caveat:wght=700", 0.098, f, 0.0), br)
	CapaReal._folha(im, s, w, h)


static func _geometria(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	im.fill(c[2])
	var s := Svg.new()
	match int(e.semente) % 4:
		0:
			s.pinta(Svg.oval(Vector2(1, 1.62), 0.78, 0.78), c[3])
			s.pinta(Svg.ret(0, 1.62, 2, 1.4), c[2])
			for i in 9: s.pinta(Svg.ret(0.22 + i * 0.04, 1.68 + i * 0.068, 1.56 - i * 0.08, 0.036), c[1] if i % 2 else c[0])
		1:
			for y in 4: for x in 4:
				var o := Vector2(x * 0.5, 0.92 + y * 0.5)
				var cor: Color = [c[3], c[1], c[0]][r.randi() % 3]
				var k := r.randi() % 4
				s.recorta(Svg.ret(o.x, o.y, 0.5, 0.5))
				s.pinta(Svg.oval(o + Vector2(0.5 * (k % 2), 0.5 * (k / 2)), 0.5, 0.5), cor)
				if r.randf() < 0.4: s.pinta(Svg.oval(o + Vector2(0.5 * (k % 2), 0.5 * (k / 2)), 0.25, 0.25), c[2])
				s.fecha()
		2:
			for i in 7: s.pinta(Svg.oval(Vector2(1.0 - 0.3 * e.lado, 3.0), 2.1 - i * 0.28, 2.1 - i * 0.28), [c[3], c[2], c[1], c[2], c[0], c[2], c[3]][i])
		3:
			s.pinta(Svg.reta(_p([0, 3, 0, 1.4, 2, 2.1, 2, 3])), c[1])
			s.pinta(Svg.reta(_p([0, 3, 0, 2.2, 2, 1.6, 2, 3])), Color(c[0], 0.92))
			s.pinta(Svg.oval(Vector2(1.0 - 0.45 * e.lado, 1.3), 0.34, 0.34), c[3])
	var chao: float = 2.3
	if int(e.semente) % 4 in [0, 3, 1]: s.pinta(Svg.ret(0, chao, 2, 1), c[0])
	CapaReal._folha(im, s, w, h)
	for q in qs: CapaReal._poe(im, _vulto(e, q, c[0] if int(e.semente) % 4 != 3 else c[2], w, h))


static func _praia(im: Image, e: Dictionary, c: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var areia: Color = c[2].lerp(Color("f1d9ae"), 0.4)
	im.fill(areia)
	var s := Svg.new()
	for i in 300: s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * 3), 0.006, 0.006), Color(areia.darkened(0.25), 0.5))
	var y0 := 0.62
	for i in 4:
		var pts := PackedVector2Array([Vector2(-0.2, -0.2)])
		for k in 9: pts.append(Vector2(-0.2 + k * 0.3, y0 - i * 0.1 + sin(k * 1.3 + i) * 0.045))
		pts.append(Vector2(2.2, -0.2))
		s.pinta(Svg.curva(pts, true), [Color(1, 1, 1, 0.75), c[1].lerp(c[2], 0.55), c[1].lerp(c[2], 0.25), c[1]][i])
	var unico := r.randi_range(6, 9)
	var n := 0
	for y in 5: for x in 4:
		var o := Vector2(0.26 + x * 0.5 + (0.12 if y % 2 else -0.03) + r.randf_range(-0.05, 0.05), 0.92 + y * 0.36 + r.randf_range(-0.05, 0.05))
		var k := r.randf_range(0.14, 0.19)
		var a: Color = [c[3], c[1], c[0]][(x + y) % 3]
		s.em(o + Vector2(k * 0.9, k * 0.75), 1.0, r.randf_range(-30, 30))   # toalha e banhista
		s.pinta(Svg.ret(-0.06, -0.12, 0.12, 0.25), [c[3], c[1], Color.WHITE][r.randi() % 3])
		var pele := Color(["f0c39c", "c98a5b", "8a5733", "5a3622"][r.randi() % 4])
		s.pinta(Svg.oval(Vector2(0, -0.075), 0.022, 0.026), pele.darkened(0.5))
		s.pinta(Svg.ret(-0.022, -0.05, 0.044, 0.07, 0.018), [c[0], c[3], c[1]][r.randi() % 3])
		for q in [-0.012, 0.012]: s.traco(Svg.reta(PackedVector2Array([Vector2(q, 0.015), Vector2(q * 1.4, 0.1)]), false), pele, 0.015)
		s.fecha()
		s.borrao(o + Vector2(0.05, 0.07), k * 1.15, k * 1.1, Color(0, 0, 0, 0.32))
		if n == unico and e.motivo != "":
			_simbolo(s, e.motivo, o, k * 2.6, c[3], c[2], c[0])
		else:
			for i in 8:
				var a0 := TAU * i / 8.0
				s.forma(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a0) * k, o + Vector2.from_angle(a0 + TAU / 16) * k * 0.96, o + Vector2.from_angle(a0 + TAU / 8) * k])), Svg.hexa(a if i % 2 else Color.WHITE.lerp(c[2], 0.3)))
			s.forma(Svg.oval(o, k, k), s.radial(o + Vector2(-0.03, -0.04), k * 1.2, [[0.0, Color(1, 1, 1, 0.3)], [0.6, Color(1, 1, 1, 0)], [1.0, Color(0, 0, 0, 0.3)]]))
			s.pinta(Svg.oval(o, 0.014, 0.014), a.darkened(0.3))
		n += 1
	CapaReal._folha(im, s, w, h)


static func _fios(im: Image, e: Dictionary, c: Array, qs: Array, r: RandomNumberGenerator, w: int, h: int) -> void:
	var b := CapaReal._tela("filme_palco", c, e.semente, 2.1, w, h)
	im.blit_rect(b, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var s := Svg.new()
	CapaReal._claro(im, Vector2(1, 1.5), Vector2(0.7, 0.9), Color(c[2].lerp(c[3], 0.4), 0.45), w, h)
	var breu := c[0].darkened(0.6) as Color
	# a cruzeta e os dedos de quem manda
	s.pinta(Svg.curva(_p([0.2, -0.1, 0.3, 0.3, 0.44, 0.42, 0.55, 0.36, 0.6, 0.5, 0.72, 0.56, 0.8, 0.44, 0.92, 0.6, 1.06, 0.58, 1.1, 0.44, 1.26, 0.54, 1.38, 0.46, 1.36, 0.32, 1.54, 0.36, 1.62, 0.24, 1.7, -0.1]), true), breu)
	for v in [[0.35, 0.62, 1.65, 0.5], [0.82, 0.38, 1.2, 0.78]]: s.traco(Svg.reta(_p(v), false), Color("6a4426").lerp(c[1], 0.3), 0.035)
	CapaReal._folha(im, s, w, h)
	s = Svg.new()
	for q in qs:
		var k: float = q[3]
		var o := Vector2(q[1], q[2])
		s.borrao(o + Vector2(0, k * 14.7), k * 5.0, k * 0.8, Color(0, 0, 0, 0.6))
		var fim := [o + Vector2(-k * 4.6, k * 1.6), o + Vector2(k * 4.6, k * 1.6), o + Vector2(0, -k * 1.1), o + Vector2(-k * 0.9, k * 9.0), o + Vector2(k * 0.9, k * 9.0)]
		var ini := [Vector2(0.38, 0.62), Vector2(1.62, 0.5), Vector2(1.0, 0.57), Vector2(0.86, 0.42), Vector2(1.16, 0.74)]
		for i in 5: s.traco(Svg.reta(PackedVector2Array([ini[i], fim[i]]), false), Color(c[2], 0.75), 0.006)
		CapaReal._folha(im, s, w, h)
		s = Svg.new()
		CapaReal._poe(im, CapaReal._gente(_com_pose(e, q[0], "vitoria"), c, q, w, h, "cinema", e.lado, 0.5))
	if r.randf() < 0.0: return


# ---------------------------------------------------------------- a folha inteira

## O mesmo contrato de Capa.monta.
static func monta(e: Dictionary, w: int) -> Dictionary:
	var h := int(w * 1.5)
	var c := Capa.cores(e)
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	var t := Capa._titulo(e)
	var v := cena(e, c, t, w, h)
	var im: Image = v[0]
	im.convert(Image.FORMAT_RGBA8)
	var info := {"rostos": v[1], "quem": v[2], "titulo": t.caixa}
	if e.comp in ["au_globo", "au_ampulheta", "au_iris", "au_letreiro", "au_retrovisor", "au_lua", "au_flores", "au_fios"] or e.comp in CapaAutor2.FILMADAS:
		CapaReal.revela(im, c, 0.12, e.trato == "pb")
		Luz.fulgor(im, 0.7, 0.34)
		Luz.vinheta(im, c[0].darkened(0.6), 0.45)
	elif e.trato == "pb" and e.comp not in ["au_termica", "au_planta", "au_radar", "au_raiox"]: im.adjust_bcs(1.0, 1.05, 0.0)
	var tec: String = e.get("tecnica", "")
	if tec not in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	Capa._letreiro(im, e, c, t, w, h, r, info)
	if tec in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	Capa._acaba(im, e, c, w, h, r)
	info.vista = Capa._vista(im)
	info.img = im
	return info
