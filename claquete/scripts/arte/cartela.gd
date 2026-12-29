class_name Cartela
extends RefCounted
## Cartelas de trailer: letra por cima da imagem ou tela inteira de texto, com a cara de cada época do cinema.
## d: {t, txt, sub, era, genero, cores, capa, estudio, sobre}. Folha de 2 de largura; a altura vem do formato da tela.

const LETRA := {   ## por época e gênero; "" vale para os demais
	"mudo": {"": "PlayfairDisplay:wght=700", "terror": "UnifrakturCookBold", "aventura": "Rye"},
	"classico": {"": "Limelight", "acao": "Bangers", "aventura": "Rye", "terror": "Creepster", "romance": "Pacifico", "comedia": "Bangers", "ficcao": "Bangers", "policial": "LeagueGothic", "historico": "Cinzel:wght=800", "suspense": "LeagueGothic", "musical": "Limelight", "drama": "Pacifico", "fantasia": "Cinzel:wght=700"},
	"moderno": {"": "LibreFranklin:wght=800", "romance": "Righteous", "musical": "Righteous", "terror": "AbrilFatface", "drama": "LibreFranklin:wght=500", "historico": "AbrilFatface", "fantasia": "AbrilFatface"},
	"video": {"": "Cinzel:wght=700", "acao": "Michroma", "ficcao": "Orbitron:wght=700", "comedia": "LibreFranklin:wght=800", "musical": "Righteous", "policial": "BebasNeue", "suspense": "BebasNeue"},
	"atual": {"": "LeagueGothic", "drama": "LibreFranklin:wght=300", "romance": "LibreFranklin:wght=300", "ficcao": "Michroma", "fantasia": "Cinzel:wght=600", "historico": "Cinzel:wght=600", "terror": "LibreFranklin:wght=400", "comedia": "LibreFranklin:wght=800", "aventura": "BebasNeue"}}
const MARCAS := ["farol", "estrela", "claquete", "balao", "coroa", "lua", "sol", "corvo", "borboleta", "planeta"]


static func letra(era: String, g: String) -> String:
	return LETRA[era].get(g, LETRA[era][""])


static func desenha(d: Dictionary, w: int, formato: float) -> Image:
	var alt := 2.0 / formato
	var h := int(round(w / formato))
	var c: Array = d.cores
	var s := Svg.new()
	var o := Vector2(1.0, alt * 0.5)
	var fundo := false
	match d.t:
		"estudio":
			fundo = true
			_estudio(s, d, c, alt)
		"titulo": return _titulo(d, w, h, formato)
		"data": _data(s, d, c, alt)
		"louros": _louros(s, d, c, alt)
		"classifica":
			fundo = true
			_classifica(s, d, alt)
		_:
			if d.era == "mudo": _intertitulo(s, d, c, alt)
			elif d.sobre: _grito(s, d, c, alt)
			elif d.t == "credito": _credito(s, d, c, o, alt)
			elif d.txt.begins_with("“"): _aspas(s, d, c, o, alt)
			elif d.txt.length() <= 9 and not " " in d.txt.strip_edges() and d.era in ["atual", "video", "moderno"]: _palavra(s, d, c, o)
			else: _frase(s, d, c, o, alt)
	var im := s.imagem(w, h, Rect2(0, 0, 2, alt), false)
	im.convert(Image.FORMAT_RGBA8)
	return im


static func _linhas(s: Svg, txt: String, f: String, tam: float, o: Vector2, larg: float, cor: Color, esp := 0.0, n := 1, extra := Callable()) -> float:
	var ls := Letras.quebra(txt, n)
	for l in ls:
		var q := Letras.largura(l, f, 1.0, esp)
		tam = minf(tam, larg / maxf(q, 0.01))
	var y := o.y - (ls.size() - 1) * tam * 0.56 + tam * 0.34
	for l in ls:
		var p := Letras.caminho(l, f, tam, Vector2(o.x, y), 0.5, esp)
		if extra.is_valid(): extra.call(p, y, tam)
		else: s.pinta(p, cor)
		y += tam * 1.12
	return tam


static func _maiusculas(f: String, t: String) -> String:
	return t if f.get_slice(":", 0) in ["Pacifico", "UnifrakturCookBold", "PlayfairDisplay", "Righteous", "AbrilFatface"] else t.to_upper()


## Cartela preta do cinema mudo, com moldura e florão.
static func _intertitulo(s: Svg, d: Dictionary, c: Array, alt: float) -> void:
	var cr := Color("f0e8d4")
	s.traco(Svg.ret(0.1, 0.1, 1.8, alt - 0.2), cr, 0.014)
	s.traco(Svg.ret(0.135, 0.135, 1.73, alt - 0.27), cr, 0.005)
	for q in [[0.1, 0.1, 1, 1], [1.9, 0.1, -1, 1], [0.1, alt - 0.1, 1, -1], [1.9, alt - 0.1, -1, -1]]:
		for k in 3: s.traco(Svg.curva(PackedVector2Array([Vector2(q[0] + q[2] * (0.07 + k * 0.05), q[1]), Vector2(q[0] + q[2] * (0.06 + k * 0.04), q[1] + q[3] * (0.06 + k * 0.04)), Vector2(q[0], q[1] + q[3] * (0.07 + k * 0.05))])), cr, 0.007)
	var f := letra("mudo", d.genero)
	if d.sub != "": _linhas(s, d.sub, "PlayfairDisplay:wght=500", 0.085, Vector2(1.0, alt * 0.33), 1.4, cr)
	_linhas(s, d.txt, f, 0.17, Vector2(1.0, alt * (0.47 if d.sub == "" else 0.52)), 1.45, cr, 0.0, 1 if d.txt.length() < 20 else (2 if d.txt.length() < 44 else 3))
	for l in [-1.0, 1.0]: s.traco(Svg.curva(PackedVector2Array([Vector2(1.0 + l * 0.05, alt - 0.3), Vector2(1.0 + l * 0.2, alt - 0.34), Vector2(1.0 + l * 0.36, alt - 0.29), Vector2(1.0 + l * 0.42, alt - 0.32)])), cr, 0.007)
	s.pinta(Svg.oval(Vector2(1.0, alt - 0.3), 0.018, 0.018), cr)
	_linhas(s, d.estudio, "PlayfairDisplay:wght=500", 0.045, Vector2(1.0, alt - 0.2), 1.2, Color(cr, 0.8))


## Letra gigante e torta por cima da cena, dos anos 30 aos 50.
static func _grito(s: Svg, d: Dictionary, c: Array, alt: float) -> void:
	var f := letra(d.era, d.genero)
	var n := 1 if d.txt.length() < 14 else (2 if d.txt.length() < 34 else 3)
	s.abre('transform="rotate(-5 %s)"' % Svg.pt(Vector2(1.0, alt * 0.7)))
	_linhas(s, _maiusculas(f, d.txt), f, 0.34 if n == 1 else 0.25, Vector2(1.0, alt * (0.68 if n < 3 else 0.6)), 1.74, c[3], 0.0, n, func(p: String, y: float, tam: float) -> void:
		for k in range(7, 0, -1): Capa._desloca(s, p, Vector2(tam * 0.012, tam * 0.014) * k, Color(0, 0, 0, 0.9))
		s.traco(p, Color("1a0d0a"), tam * 0.07)
		s.forma(p, s.linear(Vector2(0, y - tam * 0.75), Vector2(0, y), [[0.0, Color("fffbe0")], [0.55, Color("ffd84a")], [1.0, Color("f0731f")]])))
	s.fecha()


static func _credito(s: Svg, d: Dictionary, c: Array, o: Vector2, alt: float) -> void:
	var f := letra(d.era, d.genero)
	var clara: Color = c[2].lightened(0.35)
	match d.era:
		"classico":
			s.pinta(Svg.ret(0, 0, 2, alt), Color(0, 0, 0, 0.001))
			if d.sub != "": _linhas(s, d.sub, "PlayfairDisplay:wght=600", 0.09, o - Vector2(0, 0.2), 1.4, clara)
			_linhas(s, _maiusculas(f, d.txt), f, 0.24, o + Vector2(0, 0.02), 1.6, c[3], 0.0, 1, func(p: String, _y: float, tam: float) -> void:
				Capa._desloca(s, p, Vector2(tam * 0.05, tam * 0.06), Color(c[1].darkened(0.3), 1.0))
				s.pinta(p, Color("fff3cf")))
		"video":
			s.borrao(o, 0.95, 0.3, Color(c[1].lerp(Color("2a5bd0"), 0.4), 0.55))
			if d.sub != "": _linhas(s, d.sub.to_upper(), "LibreFranklin:wght=600", 0.05, o - Vector2(0, 0.17), 1.4, clara, 0.25)
			_linhas(s, d.txt.to_upper(), f, 0.17, o + Vector2(0, 0.01), 1.6, Color.WHITE, 0.06, 1, func(p: String, y: float, tam: float) -> void:
				s.forma(p, s.linear(Vector2(0, y - tam * 0.75), Vector2(0, y), [[0.0, Color.WHITE], [0.48, Color("b9c8dc")], [0.52, Color("5f7391")], [1.0, Color("dfe8f4")]])))
		"moderno":
			if d.sub != "": _linhas(s, d.sub, "LibreFranklin:wght=500", 0.075, o - Vector2(0, 0.17), 1.5, c[3])
			_linhas(s, d.txt, f, 0.19, o + Vector2(0, 0.02), 1.6, Color("f6f1e6"))
		_:
			s.borrao(o, 1.0, 0.22, Color(c[3], 0.1))
			if d.sub != "": _linhas(s, d.sub.to_upper(), "LibreFranklin:wght=500", 0.04, o - Vector2(0, 0.14), 1.5, Color(clara, 0.85), 0.4)
			_linhas(s, d.txt.to_upper(), f, 0.15, o + Vector2(0, 0.01), 1.55, Color("f7f5f0"), 0.16)


static func _frase(s: Svg, d: Dictionary, c: Array, o: Vector2, alt: float) -> void:
	var f := letra(d.era, d.genero)
	var n := 1 if d.txt.length() <= 24 else 2
	match d.era:
		"video":
			s.borrao(o, 1.0, 0.36, Color(c[1].lerp(Color("2a5bd0"), 0.4), 0.6))
			_linhas(s, d.txt.to_upper(), f, 0.16, o, 1.7, Color.WHITE, 0.05, n, func(p: String, y: float, tam: float) -> void:
				s.traco(p, Color(c[3], 0.25), tam * 0.12)
				s.forma(p, s.linear(Vector2(0, y - tam * 0.75), Vector2(0, y), [[0.0, Color.WHITE], [1.0, c[2]]])))
		"moderno": _linhas(s, d.txt, f, 0.17, o, 1.64, Color("f6f1e6"), 0.0, n)
		"classico": _linhas(s, _maiusculas(f, d.txt), f, 0.2, o, 1.66, Color("fff3cf"), 0.0, n)
		_:
			s.borrao(o, 1.0, 0.24, Color(c[3], 0.12))
			_linhas(s, d.txt.to_upper(), f, 0.13, o, 1.64, Color("f7f5f0"), 0.14, n)


static func _data(s: Svg, d: Dictionary, c: Array, alt: float) -> void:
	var f := letra(d.era, d.genero) if d.era != "atual" else "LeagueGothic"
	if d.era == "mudo":
		_intertitulo(s, d.merged({"sub": ""}, true), c, alt)
		return
	if d.sub != "": _linhas(s, d.sub, "LibreFranklin:wght=400", 0.06, Vector2(1.0, alt * 0.3), 1.6, Color(c[2].lightened(0.3), 0.9))
	var esp := 0.1 if d.era in ["atual", "video"] else 0.0
	_linhas(s, _maiusculas(f, d.txt), f, 0.19, Vector2(1.0, alt * 0.5), 1.7, c[3].lightened(0.15) if c[3].get_luminance() < 0.5 else c[3], esp, 1 if d.txt.length() < 26 else 2)
	_linhas(s, d.estudio.to_upper(), "LeagueGothic:wdth=75", 0.085, Vector2(1.0, alt * 0.76), 1.5, Color(1, 1, 1, 0.8), 0.06)


## Vinheta da casa: emblema aceso, raios e o nome do estúdio.
static func _estudio(s: Svg, d: Dictionary, c: Array, alt: float) -> void:
	var h := absi(hash(d.txt))
	var pal: Array = [["070b1c", "1d3d7a", "ffe9b0", "f5b83d"], ["14060d", "6d1430", "ffe3c4", "e9a33a"], ["04140f", "14584a", "f2f3d0", "d9c23f"], ["0b0716", "46307f", "f0dcff", "ffb64d"]][h % 4].map(func(x): return Color(x))
	if d.era in ["mudo", "classico"]: pal = ["0b0b0c", "4c4c50", "f1efe8", "c9c7c0"].map(func(x): return Color(x))
	s.forma(Svg.ret(0, 0, 2, alt), s.linear(Vector2.ZERO, Vector2(0, alt), [[0.0, pal[0]], [0.7, pal[1]], [1.0, pal[0]]]))
	var o := Vector2(1.0, alt * 0.42)
	for i in 18:
		var a := TAU * i / 18.0 + 0.1
		s.forma(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(a - 0.055) * 1.6, o + Vector2.from_angle(a + 0.055) * 1.6])), s.radial(o, 1.3, [[0.0, Color(pal[2], 0.5)], [0.6, Color(pal[2], 0.1)], [1.0, Color(pal[2], 0.0)]]))
	s.borrao(o, 0.62, 0.56, Color(pal[3], 0.6))
	var r := RandomNumberGenerator.new()
	r.seed = h
	for i in 60:
		var t := r.randf_range(0.002, 0.006)
		s.pinta(Svg.oval(Vector2(r.randf() * 2, r.randf() * alt * 0.7), t, t), Color(1, 1, 1, r.randf()))
	s.pinta(Fundos._serra(r, alt * 0.92, 0.22, 7), pal[0])
	s.em(o, alt * 0.52)
	Motivos.desenha(s, MARCAS[h % MARCAS.size()], pal[3], pal[2], pal[0])
	s.fecha()
	_linhas(s, d.txt.to_upper(), ["Cinzel:wght=700", "Limelight", "LeagueGothic", "PlayfairDisplay:wght=700"][(h / 7) % 4], 0.15, Vector2(1.0, alt * 0.83), 1.6, pal[2], 0.12, 1, func(p: String, y: float, tam: float) -> void:
		s.traco(p, Color(pal[0], 0.85), tam * 0.12)
		s.forma(p, s.linear(Vector2(0, y - tam * 0.75), Vector2(0, y), [[0.0, Color.WHITE], [0.5, pal[2]], [1.0, pal[3]]])))


## O título com a mesma letra da capa, no meio da tela.
static func _titulo(d: Dictionary, w: int, h: int, formato: float) -> Image:
	var e: Dictionary = d.capa.duplicate()
	e.merge({"comp": "letras", "ty": 0.5, "nomes": [], "ficha": [], "estreia": "", "giro": 0.0, "tam": 1.0}, true)
	if e.fmt in ["vertical", "pilha", "pequeno", "caixa"]: e.fmt = "bloco" if e.titulo.length() > 14 else "linha"
	var c := Capa.cores(e)
	var t := Capa._titulo(e)
	var cor: Color = Color("f7f3ea")
	for x in [c[3], c[2]]: if x.get_luminance() > 0.38 and d.capa.get("cor_t", -1) != 4:
		cor = x
		break
	if d.pb: cor = Luz._cinza(cor).lightened(0.2)
	var s := Svg.new()
	var q: Rect2 = t.caixa
	var larg := maxf(q.size.x * 1.24, q.size.y * 1.65 * formato)
	var area := Rect2(q.get_center() - Vector2(larg, larg / formato) * 0.5, Vector2(larg, larg / formato))
	s.borrao(q.get_center(), q.size.x * 0.62, q.size.y * 0.95, Color(cor, 0.16))
	s.abre(t.tr)
	Capa._efeito(s, e, [Color("08080a"), c[1], c[2], c[3]], t, cor, true)
	s.fecha()
	if d.pb: s.troca(func(x: Color) -> Color: return Luz._cinza(x))
	var im := s.imagem(w, h, area, false)
	im.convert(Image.FORMAT_RGBA8)
	return im


## Uma palavra só, do tamanho da tela.
static func _palavra(s: Svg, d: Dictionary, c: Array, o: Vector2) -> void:
	var f := letra(d.era, d.genero)
	s.borrao(o, 1.0, 0.4, Color(c[3], 0.2))
	_linhas(s, d.txt.to_upper(), f, 0.42, o, 1.6, Color("f7f5f0"), 0.05, 1, func(p: String, y: float, tam: float) -> void:
		s.forma(p, s.linear(Vector2(0, y - tam * 0.75), Vector2(0, y), [[0.0, Color.WHITE], [1.0, c[2].lerp(c[3], 0.4)]])))


## Trecho de crítica, com o nome do jornal embaixo.
static func _aspas(s: Svg, d: Dictionary, c: Array, o: Vector2, _alt: float) -> void:
	s.borrao(o, 0.9, 0.26, Color(c[3], 0.12))
	_linhas(s, d.txt, "PlayfairDisplay:wght=700", 0.13, o - Vector2(0, 0.03), 1.6, Color("f7f5f0"), 0.0, 1 if d.txt.length() < 26 else (2 if d.txt.length() < 60 else 3))
	if d.sub != "": _linhas(s, d.sub.to_upper(), "LibreFranklin:wght=700", 0.045, o + Vector2(0, 0.24), 1.5, c[3].lightened(0.25), 0.3)


## Coroas de louro dos festivais, uma ou várias lado a lado. txt: nome; várias separadas por "|".
static func _louros(s: Svg, d: Dictionary, c: Array, alt: float) -> void:
	var v: PackedStringArray = d.txt.split("|")
	var subs: PackedStringArray = d.sub.split("|")
	var n := mini(v.size(), 3)
	var cor: Color = Color("f3ecd8") if d.era != "video" else c[2].lightened(0.3)
	for i in n:
		var o := Vector2(1.0 + (i - (n - 1) * 0.5) * 0.62, alt * 0.5)
		var t := 0.3 if n < 3 else 0.27
		for l in [-1.0, 1.0]:
			var haste := PackedVector2Array()
			for k in 9:
				var a := lerpf(PI * 0.5, -PI * 0.36, k / 8.0)
				var p := o + Vector2(cos(a) * l * t, sin(a) * t * 0.96)
				haste.append(p)
				if k == 0: continue
				var sobe := Vector2(sin(a) * l, -cos(a))   # direção da haste
				for z in [-1.0, 1.0]:
					var ponta: Vector2 = p + (sobe + Vector2(cos(a) * l, sin(a)) * 0.75 * z).normalized() * t * (0.3 - 0.012 * k)
					var meio: Vector2 = p.lerp(ponta, 0.5)
					var abre: Vector2 = (ponta - p).orthogonal() * 0.2
					s.pinta(Svg.curva(PackedVector2Array([p, meio + abre, ponta, meio - abre]), true), cor)
			s.traco(Svg.curva(haste), cor, 0.007)
		if i < subs.size(): _linhas(s, subs[i].to_upper(), "LibreFranklin:wght=600", 0.032, o - Vector2(0, 0.085), t * 1.35, cor, 0.12)
		_linhas(s, v[i].to_upper(), "Cinzel:wght=700", 0.066, o + Vector2(0, 0.03), t * 1.38, cor, 0.02, 1 if v[i].length() < 12 else 2)


## O aviso de classificação que abre a sessão.
static func _classifica(s: Svg, d: Dictionary, alt: float) -> void:
	var n: String = d.txt
	var cor: Color = {"L": Color("0c9447"), "10": Color("0f7dc2"), "12": Color("f8c411"), "14": Color("e67824"), "16": Color("db2827")}.get(n, Color("16161a"))
	s.pinta(Svg.ret(0, 0, 2, alt), Color("0c0d10"))
	var x := 0.42
	var y := alt * 0.5
	s.pinta(Svg.ret(x, y - 0.17, 0.34, 0.34, 0.05), cor)
	if n == "18": s.traco(Svg.ret(x, y - 0.17, 0.34, 0.34, 0.05), Color.WHITE, 0.008)
	_linhas(s, n, "LibreFranklin:wght=800", 0.26, Vector2(x + 0.17, y), 0.3, Color.WHITE)
	var t := "Livre para todos os públicos" if n == "L" else "Não recomendado para menores de %s anos" % n
	var ls := Letras.quebra(t, 2)
	for i in ls.size(): s.pinta(Letras.caminho(ls[i], "LibreFranklin:wght=700", 0.082, Vector2(x + 0.42, y - 0.05 + i * 0.1), 0.0), Color.WHITE)
	if d.sub != "": s.pinta(Letras.caminho(d.sub, "LibreFranklin:wght=500", 0.05, Vector2(x + 0.42, y + 0.15), 0.0), Color("b9bcc6"))
