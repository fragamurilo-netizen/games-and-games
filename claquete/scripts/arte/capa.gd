class_name Capa
extends RefCounted
## Cartazes. Uma ficha simples (dicionário) descreve a capa inteira e monta() a transforma em imagem, em qualquer tamanho e em qualquer thread.
## Medidas em folha de 2 por 3, com y para baixo. Quem aparece no cartaz é sempre o personagem, gente inventada (ver Figurino).

const Gravura := preload("res://scripts/arte/gravuras_acervo.gd")
const Ensaio := preload("res://scripts/arte/ensaio_capa.gd")
const FOLHA := Rect2(0, 0, 2, 3)
const CLAROS := ["formas", "papel", "mapa", "flores", "claro"]
const CHAPADOS := ["serigrafia", "recorte", "duotom", "silhueta"]   ## tratamentos de tinta lisa, sem luz
const DE_PERTO := ["solo", "dupla", "trio", "cabecas", "gigante", "meio", "perfis", "epico", "corpo", "linha", "frente", "rasgo", "fila", "diagonal", "coroa", "cerco", "metades", "fatias", "costas", "carrossel", "dentro", "tv", "espia", "binoculo", "vhs", "mascarado"]
const DISCO := [Vector2(1.0, 1.12), 0.74]
const CURTAS := ["o", "a", "os", "as", "e", "de", "do", "da", "dos", "das", "em", "no", "na", "nos", "nas", "ao", "à", "um", "uma", "com", "sem", "por", "para", "que", "the", "of", "and", "in", "to"]


static func vazia() -> Dictionary:
	return {"pal": "noite", "cores": [], "fundo": "liso", "semente": 1, "h": 1.9, "comp": "solo", "trato": "cinema", "pers": [], "zoom": 1.0, "dx": 0.0, "dy": 0.0, "lado": 1.0,
		"motivo": "", "mt": 0.5, "mx": 1.0, "my": 1.0, "mc": 3, "titulo": "", "fonte": "LeagueGothic", "fmt": "bloco", "efeito": "liso", "cor_t": -1, "tam": 1.0, "ty": 0.8, "giro": 0.0,
		"fonte2": "LeagueGothic", "nomes": [], "frase": "", "ficha": [], "estreia": "", "estudio": "", "selos": [], "textura": "nenhuma", "moldura": "nenhuma", "veu": -1.0, "luz": "nenhuma", "clima": "", "tecnica": "", "escola": ""}


static func cores(e: Dictionary) -> Array:
	var v: Array = e.cores if e.get("cores", []).size() == 4 else Banco.capas.paletas.get(e.pal, Banco.capas.paletas.noite)[1]
	return v.map(func(x): return Color(x))


static func chave(e: Dictionary, w: int) -> String:
	return "capa|%d|%x" % [w, hash(e)]


## Textura pronta para a tela, desenhada em segundo plano.
## Quatro cores novas em harmonia: escuro, meio, claro e destaque. O destaque vem de um ponto oposto, vizinho ou em triângulo na roda.
static func harmonia(r: RandomNumberGenerator) -> Array:
	var h := r.randf()
	var salto: float = [0.5, 0.42, 0.58, 0.333, 0.667, 0.08, -0.08][r.randi() % 7]
	var v := [Color.from_ok_hsl(h, r.randf_range(0.35, 0.8), r.randf_range(0.07, 0.16)), Color.from_ok_hsl(fposmod(h + r.randf_range(-0.06, 0.06), 1.0), r.randf_range(0.4, 0.85), r.randf_range(0.38, 0.56)),
		Color.from_ok_hsl(fposmod(h + salto * 0.5, 1.0), r.randf_range(0.25, 0.7), r.randf_range(0.91, 0.96)), Color.from_ok_hsl(fposmod(h + salto, 1.0), r.randf_range(0.8, 1.0), r.randf_range(0.56, 0.72))]
	return v.map(func(x): return x.to_html(false))


const FONTES_EXTRAS := {
	"tipos": ["Anton", "AbrilFatface", "LeagueGothic", "Ultra", "Rye", "BebasNeue", "Limelight", "PlayfairDisplay:wght=800"],
	"inicial": ["Anton", "AbrilFatface", "Ultra"], "ficha_policial": ["SpecialElite"], "selo": ["AbrilFatface"],
	"taro": ["Cinzel:wght=700"], "jornal": ["UnifrakturCookBold", "PlayfairDisplay:wght=800"],
	"au_palavras": ["LeagueGothic"], "au_termica": ["VT323"], "au_passaporte": ["LibreFranklin:wght=800", "LibreFranklin:wght=500", "SpecialElite", "VT323"],
	"au_ingresso": ["BebasNeue", "LibreFranklin:wght=600"], "au_vinil": ["LibreFranklin:wght=800"], "au_revista": ["AbrilFatface", "Anton", "LibreFranklin:wght=700"], "au_letreiro": ["BebasNeue"], "au_planta": ["Caveat:wght=700"],
	"au_envelope": ["LibreFranklin:wght=800", "SpecialElite"], "au_elevador": ["VT323"], "au_metro": ["LibreFranklin:wght=600"], "au_marquise": ["BebasNeue"], "au_livro": ["LibreFranklin:wght=800", "LibreFranklin:wght=600"], "au_investigacao": ["SpecialElite"],
	"au_barras": ["LibreFranklin:wght=600"], "au_celular": ["LibreFranklin:wght=600", "LibreFranklin:wght=500"], "au_arcade": ["VT323"], "au_cedula": ["AbrilFatface", "LibreFranklin:wght=600", "SpecialElite"], "au_radar": ["VT323"], "au_contato": ["LibreFranklin:wght=600"],
	"au_raiox": ["LibreFranklin:wght=800", "VT323"], "au_arvore": ["AbrilFatface"], "au_figurinha": ["BebasNeue", "LibreFranklin:wght=800"],
	"hq": ["Anton", "Bangers"], "vhs": ["BebasNeue", "Michroma", "Anton"]}


## O carregador de recursos deve resolver as fontes antes de passar o desenho à oficina.
static func fontes(e: Dictionary) -> void:
	Letras.fonte(e.fonte)
	Letras.fonte(e.fonte2)
	if e.frase != "": Letras.fonte("LibreFranklin:wght=500")
	for nome in FONTES_EXTRAS.get(e.comp, []): Letras.fonte(nome)
	if e.get("caixa", "") != "": for nome in ["LibreFranklin:wght=800", "LibreFranklin:wght=700", "LibreFranklin:wght=600", "Michroma"]: Letras.fonte(nome)


static func textura(e: Dictionary, w: int) -> ImageTexture:
	fontes(e)
	return Fabrica.textura(chave(e, w), func(): return monta(e, w))


# ---------------------------------------------------------------- cor

static func duo(c: Array) -> Callable:
	return func(q: Color) -> Color:
		var l := smoothstep(0.02, 0.92, q.get_luminance())
		return c[0].lerp(c[1], l * 2.0) if l < 0.5 else c[1].lerp(c[2], l * 2.0 - 1.0)


static func _trato(nome: String, c: Array) -> Callable:
	match nome:
		"cinema", "pintura":
			var d := duo(c)
			return func(q: Color) -> Color: return q.lerp(d.call(q), 0.3)
		"duotom": return duo(c)
		"pb": return func(q: Color) -> Color:
			var l := smoothstep(0.0, 0.94, q.get_luminance())
			return Color(l, l, l)
		"serigrafia":
			var o := c.duplicate()
			o.sort_custom(func(a, b): return a.get_luminance() < b.get_luminance())
			return func(q: Color) -> Color:
				var l := q.get_luminance()
				return o[0] if l < 0.2 else (o[1] if l < 0.4 else (o[2] if l < 0.62 else o[3]))
		"silhueta": return func(_q: Color) -> Color: return c[0].darkened(0.45)
	return Callable()


static func _lin(x: float) -> float:
	return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)


static func brilho(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)


static func contraste(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


## Brilhos amostrados numa área da imagem, em ordem crescente.
static func _amostra(im: Image, a: Rect2) -> PackedFloat32Array:
	var k := im.get_width() / 2.0
	var v := PackedFloat32Array()
	for i in 14:
		for j in 6:
			var p := (a.position + a.size * Vector2((i + 0.5) / 14.0, (j + 0.5) / 6.0)) * k
			v.append(brilho(im.get_pixel(clampi(int(p.x), 0, im.get_width() - 1), clampi(int(p.y), 0, im.get_height() - 1))))
	v.sort()
	return v


## Contraste da cor com o pior quinto da área.
static func _le(cor: Color, am: PackedFloat32Array) -> float:
	var b := brilho(cor)
	var v := PackedFloat32Array()
	for x in am: v.append(contraste(b, x))
	v.sort()
	return v[am.size() / 5]


## Parte da área em que a cor quase desaparece.
static func _some(cor: Color, am: PackedFloat32Array) -> float:
	var b := brilho(cor)
	var n := 0
	for x in am: if contraste(b, x) < 1.7: n += 1
	return float(n) / am.size()


## Primeira cor que passa do mínimo; se nenhuma passa, a que mais contrasta.
static func _cor(am: PackedFloat32Array, ops: Array, minimo: float) -> Color:
	var melhor: Color = ops[0]
	var mc := 0.0
	for o in ops:
		var q := _le(o, am)
		if q >= minimo: return o
		if q > mc:
			mc = q
			melhor = o
	return melhor


# ---------------------------------------------------------------- composição

## Onde fica cada personagem: [índice, x, y da cabeça, escala (meia cabeça), giro do rosto, corpo inteiro].
static func lugares(comp: String, n: int, h: float) -> Array:
	match comp:
		"solo": return [[0, 1.0, 1.0, 0.38, 14, false]]
		"corpo": return [[0, 1.0, 0.62, 0.124, 8, true]]
		"dupla": return [[1, 1.4, 0.93, 0.29, -16, false], [0, 0.66, 1.06, 0.31, 16, false]]
		"trio": return [[1, 0.42, 0.95, 0.235, 18, false], [2, 1.6, 0.92, 0.235, -18, false], [0, 1.0, 1.12, 0.33, 0, false]]
		"linha":
			var v := []
			var k := 0.1 if n > 4 else 0.108
			for i in n: v.append([i, 1.0 + (i - (n - 1) / 2.0) * (1.62 / maxf(n, 3)), 0.98 - 0.03 * (i % 2), k, (n / 2.0 - i) * 6, true])
			return v
		"cabecas":
			var l := [[5, 1.0, 0.4, 0.17, 10, false], [3, 0.4, 0.62, 0.19, 20, false], [4, 1.62, 0.6, 0.19, -20, false], [1, 0.5, 1.02, 0.245, 18, false], [2, 1.52, 1.0, 0.245, -18, false], [0, 1.0, 1.3, 0.33, 6, false]]
			return l.filter(func(x): return x[0] < n)
		"gigante": return [[0, 1.0, 1.18, 0.96, 0, false]]
		"meio": return [[0, 1.98, 1.22, 0.98, -8, false]]
		"perfis": return [[1, 1.52, 1.02, 0.47, -38, false], [0, 0.48, 1.1, 0.47, 38, false]]
		"rasgo": return [[0, 1.0, 0.98, 0.66, 12, false]]
		"carta": return [[0, 1.0, 0.76, 0.33, 16, false]]
		"epico":
			var l := [[4, 1.62, 0.52, 0.2, -24, false], [3, 0.4, 0.5, 0.2, 24, false], [2, 1.55, 1.02, 0.27, -22, false], [1, 0.45, 1.05, 0.28, 24, false], [0, 1.0, 0.84, 0.4, 10, false]]
			return l.filter(func(x): return x[0] < n)
		"frente": return [[0, 1.0, 1.32, 0.46, 12, false]] if n < 2 or int(h * 1000.0) % 2 == 0 else [[1, 1.38, 1.3, 0.33, -20, false], [0, 0.66, 1.44, 0.36, 18, false]]
		"circulo": return [[0, 1.0, 0.98, 0.42, 14, false]]
		"porta": return [[0, 1.0, 1.96 - 14.6 * 0.052, 0.052, 0, true]]
		"sombra": return [[0, 0.72, 2.1 - 14.6 * 0.066, 0.066, 14, true]]
		"exposicao": return [[0, 1.0, 1.05, 0.56, 32, false]]
		"silhueta": return [[0, 1.0, h + 0.12 - 14.6 * 0.058, 0.058, 0, true]]
	if CapaAutor.tem(comp): return CapaAutor.lugares(comp, n, h)
	return CapaIdeias.lugares(comp, n, h) if not CapaReal.tem(comp) else CapaReal.lugares(comp, n, h)


static func _gente(e: Dictionary) -> Array:
	var v := lugares(e.comp, e.pers.size(), e.h)
	for q in v:
		if e.lado < 0:
			q[1] = 2.0 - q[1]
			q[4] = -q[4]
		q[3] *= e.zoom
		if e.ty < 0.4 and q[5] and e.comp != "silhueta": # título em cima: o elenco desce
			q[2] += 0.36
			q[3] *= 0.88
		var so: Array = e.get("pos", {}).get(q[0], [0.0, 0.0, 1.0])   # ajuste de cada pessoa, feito no ateliê
		q[1] += e.dx + so[0]
		q[2] += e.dy + so[1]
		q[3] *= so[2]
	return v.filter(func(q): return q[0] < e.pers.size())


## Jogo de luzes do rosto para cada luz da capa.
const CENA := {"cinema": "drama", "contra": "quente", "baixo": "terror", "neon": "noite"}


static func _pessoa(p: Dictionary, q: Array, w: int, h: int, fn: Callable, luz := "", lado := 0.0) -> Image:
	var s := Svg.new()
	var op: Dictionary = p.op.duplicate()
	op.fino = q[3] * w > 56.0     # rosto miúdo não precisa de pele ponto a ponto; é também o que deixa rápida a escolha durante a partida
	op.cena = CENA.get(luz, "estudio")
	if lado != 0.0: op.luz = lado
	op.vira = clampf(q[4] + float(op.get("vira", 0)), -40.0, 40.0)
	if not q[5] and op.get("pose", "") in ["aceno", "vitoria", "trofeu", "danca", "aponta", "abraco"]: op.pose = "parado"   # braço erguido atravessaria o quadro
	var c := Corpo.new(s, p.f, op)
	if q[5]: c.desenha()
	else: c.busto()
	if fn.is_valid(): s.troca(fn)
	return s.imagem(w, h, Rect2(-q[1] / q[3], -q[2] / q[3], 2.0 / q[3], 3.0 / q[3]), false)


## Rostos em faixas ou em quadros, cada um com o seu recorte e a sua cor.
static func _paineis(s: Svg, e: Dictionary, c: Array, w := 400) -> Array:
	var rostos := []
	var qs := []
	var n: int = maxi(1, mini(e.pers.size(), 4))
	if e.comp == "olhos":
		n = 1 if e.semente % 3 == 0 else mini(n, 2 + e.semente % 2)
		var alt := [0.5, 0.38, 0.3][n - 1] as float
		for i in n:
			var y := 1.05 + (i - (n - 1) * 0.5) * (alt + 0.14)
			var t: float = 0.05 * e.lado
			qs.append([PackedVector2Array([Vector2(-0.1, y - alt * 0.5 + t), Vector2(2.1, y - alt * 0.5 - t), Vector2(2.1, y + alt * 0.5 - t), Vector2(-0.1, y + alt * 0.5 + t)]), Vector2(1.0, y + 0.02), [1.06, 0.92, 0.8][n - 1], i])
	elif e.comp == "tiras":
		for i in n:
			var y := 0.1 + i * (2.0 / n)
			qs.append([PackedVector2Array([Vector2(-0.1, y + 0.12), Vector2(2.1, y - 0.06), Vector2(2.1, y + 2.0 / n - 0.1), Vector2(-0.1, y + 2.0 / n + 0.08)]), Vector2(0.7 + 0.6 * (i % 2), y + 1.02 / n), 0.86 / n + 0.12, i])
	else:
		var g := [[0.1, 0.1, 1.08, 0.92], [1.24, 0.1, 0.66, 0.92], [0.1, 1.08, 0.66, 0.9], [0.82, 1.08, 1.08, 0.9]]
		for i in 4:
			var r: Array = g[i]
			qs.append([PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[0] + r[2], r[1]), Vector2(r[0] + r[2], r[1] + r[3]), Vector2(r[0], r[1] + r[3])]), Vector2(r[0] + r[2] * 0.5, r[1] + r[3] * 0.5), 0.33, i])
	for q in qs:
		var i: int = q[3]
		var d := Svg.reta(q[0])
		s.pinta(d, [c[3], c[1], c[2], c[0].lightened(0.12)][i % 4])
		var cd := s.corpo.size()
		var dd := s.defs.size()
		s.recorta(d)
		if i < e.pers.size():
			var p: Dictionary = e.pers[i]
			s.em(q[1] + Vector2(0, 0.06 if e.comp != "olhos" else 0.0), q[2] * e.zoom)
			var op: Dictionary = p.op.duplicate()
			op.fino = q[2] * w > 56.0
			op.vira = [16, -18, 12, -10][i % 4] if e.comp != "olhos" else [0, 14, -14][i % 3]
			Corpo.new(s, p.f, op).busto()
			s.fecha()
			rostos.append(Rect2(q[1] - Vector2.ONE * q[2] * 0.8, Vector2.ONE * q[2] * 1.6))
		else:
			s.em(q[1], 0.75)
			Motivos.desenha(s, e.motivo if e.motivo != "" else "estrela", c[0], c[2], c[1])
			s.fecha()
		s.fecha()
		var fn := _trato(e.trato, c)
		if fn.is_valid(): s.troca(fn, cd, dd)
		if e.comp != "olhos": s.traco(d, c[2] if e.comp == "quadrinhos" else c[0], 0.03)
	return rostos


# ---------------------------------------------------------------- montagem

## Devolve {img, titulo (área), rostos, contraste, letra (altura da menor linha do título), nomes_c}.
static func monta(e: Dictionary, w: int) -> Dictionary:
	if e.get("caixa", "") != "":   # a mesma capa, agora como objeto
		var chapa := e.duplicate()
		chapa.erase("caixa")
		var info := monta(chapa, w)
		info.img = Caixa.monta(info.img, e, e.caixa)
		return info
	if not Mirins.capa_cabe(e.comp) and e.pers.any(func(q): return float(q.op.get("idade", 30)) < 18.0):   # nem escolhendo à mão
		e = e.duplicate()
		e.comp = "linha" if e.pers.size() >= 3 else ("dupla" if e.pers.size() == 2 else "solo")
	if CapaReal.tem(e.comp): return CapaReal.monta(e, w)
	if CapaAutor.tem(e.comp): return CapaAutor.monta(e, w)
	var h := int(w * 1.5)
	var c := cores(e)
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	var rostos := []
	var quem := []
	var s := Svg.new()
	var ideia: bool = CapaIdeias.tem(e.comp)
	var paineis: bool = e.comp in ["tiras", "quadrinhos", "olhos"] or e.comp in CapaIdeias.PAINEIS
	if ideia and paineis: rostos = CapaIdeias.paineis(s, e, c, w)
	elif paineis:
		s.pinta(Svg.ret(0, 0, 2, 3), c[0])
		if e.comp == "olhos":
			s.pinta(Svg.ret(0, 0, 2, 3), c[0].darkened(0.35))
			s.borrao(Vector2(1.0, 1.05), 1.5, 1.2, Color(c[1], 0.5))
		rostos = _paineis(s, e, c, w)
	else:
		Fundos.desenha(s, e.fundo, c, e.semente, e.h, clampi(w, 90, 400))
		if e.comp == "sombra": _parede(s, c, e.lado)
	var im := s.imagem(w, h, FOLHA, false)
	im.convert(Image.FORMAT_RGBA8)
	var tudo := Rect2i(0, 0, w, h)
	var ms: bool = e.motivo != "" and not ideia and not paineis
	if ideia and not paineis: CapaIdeias.fundo(im, e, c, w, h)
	if ms and e.comp != "motivo" and e.comp != "exposicao": _motivo(im, e, c, w, h)
	var luz: String = e.get("luz", "nenhuma")
	if e.trato in CHAPADOS: luz = "nenhuma"
	var t := _titulo(e)
	var info := {}
	if luz != "nenhuma" and e.comp in DE_PERTO: # o cenário recua e a luz vem de trás do elenco
		Luz.desfoca(im, 0.012 if e.comp != "epico" else 0.005)
		var br := Svg.new()
		br.borrao(Vector2(1.0 + 0.25 * e.lado, 0.85), 1.25, 1.35, Color(c[2] if luz != "neon" else c[3], 0.4 if not e.fundo in CLAROS else 0.15))
		if e.comp != "gigante": br.borrao(Vector2(1.0 + 0.15 * e.lado, 0.7), 0.6, 0.65, Color(c[2].lerp(c[3], 0.25), 0.42 if not e.fundo in CLAROS else 0.1))
		im.blend_rect(br.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if e.comp == "circulo": _disco(im, c, w, h)
	elif e.comp == "porta": _porta(im, e, c, w, h)
	elif e.comp == "frente": _letreiro(im, e, c, t, w, h, r, info, null, 1)
	var cena: Image
	if e.comp == "janela":   # a paisagem vai para dentro das letras; a folha fica lisa
		cena = im
		im = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		im.fill(folha_lisa(cena, c))
	if e.comp == "exposicao" and e.pers.size() > 0:
		rostos = _exposicao(im, e, c, w, h)
	elif e.comp == "carta" and e.pers.size() > 0:
		rostos = _carta(im, e, c, w, h)
	elif not paineis:
		var fn := _trato("silhueta" if e.comp == "silhueta" else e.trato, c)
		var n := 0
		var lg := _gente(e)
		if e.comp == "frente": # a cabeça cobre só o pé da última linha do título
			var falta: float = t.caixa.end.y - t.alts[-1] * (0.3 if t.alts.size() > 1 else 0.12) - (lg[-1][2] - lg[-1][3] * 1.12)
			for q in lg: q[2] = clampf(q[2] + falta, 0.9, 1.75)
		for q in lg:
			if e.comp in ["cabecas", "trio", "dupla", "epico"] and n > 0: _mancha(im, Vector2(q[1], q[2] + q[3] * 1.4), Vector2(q[3] * 3.4, q[3] * 3.8), Color(c[0], 0.6), w, h)
			elif e.comp == "silhueta":
				var am := _amostra(im, Rect2(q[1] - 0.12, q[2], 0.24, q[3] * 13.0))
				if am[am.size() / 2] < 0.16: _mancha(im, Vector2(q[1], q[2] + q[3] * 6.0), Vector2(q[3] * 9.0, q[3] * 11.0), Color(c[2] if am[-1] < 0.5 else c[3], 0.95), w, h)
			var p := _pessoa(e.pers[q[0]], q, w, h, fn, luz, _lado(e, q))
			if luz != "nenhuma": Luz.banha(p, "contra" if e.comp in ["silhueta", "porta"] else luz, c, Vector2(q[1], q[2]) * w * 0.5, q[3] * w * 0.5, _lado(e, q), e.trato == "pb", 1.0 if e.comp != "epico" or n == lg.size() - 1 else 0.9)
			if e.comp == "circulo": _no_disco(p, w, h)
			elif e.comp == "sombra": _sombra(im, e, c, q, w, h)
			if e.trato == "recorte" and e.comp != "silhueta":
				var b := p.duplicate()
				b.adjust_bcs(0.0, -1.0, 1.0)
				var gr := maxi(1, int(w * 0.011))
				for a in 12:
					im.blend_rect(b, tudo, Vector2i((Vector2.from_angle(TAU * a / 12.0) * gr).round()))
			im.blend_rect(p, tudo, Vector2i.ZERO)
			rostos.append(Rect2(q[1] - 0.8 * q[3], q[2] - 0.9 * q[3], 1.6 * q[3], 2.0 * q[3]))
			quem.append(q[0])
			n += 1
	if e.comp == "epico" and quem.size(): _chao(im, e, c, w, h, luz)
	if ms and e.comp in ["motivo", "exposicao"]: _motivo(im, e, c, w, h)
	info.merge({"rostos": rostos, "quem": quem, "titulo": t.caixa})
	if e.get("clima", "") != "" and e.comp not in ["janela", "olhos", "tiras", "quadrinhos", "rasgo", "carta"]:
		var ar := Svg.new()
		Luz.clima(ar, e.clima, c, r, FOLHA, e.lado)
		im.blend_rect(ar.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if e.trato == "pintura": Luz.pintura(im, rostos)
	if luz != "nenhuma" and e.comp not in ["janela", "rasgo", "carta"]:
		Luz.fulgor(im, 0.66, 0.42)
		Luz.vinheta(im, c[0].darkened(0.4), 0.55 if e.fundo not in CLAROS and e.comp not in CapaIdeias.LISAS else 0.12)
	if ideia: CapaIdeias.depois(im, e, c, t, w, h)
	var tec: String = e.get("tecnica", "")
	if tec not in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	if e.comp == "rasgo": _rasgo(im, c, minf(t.caixa.position.y - 0.13, 2.3), e.semente, w, h)
	elif e.comp == "carta": _tarja(im, t.caixa, c, w, h)
	_letreiro(im, e, c, t, w, h, r, info, cena, 0 if e.comp != "frente" else 2)
	if tec in Impressao.TUDO: Impressao.aplica(im, tec, c, e.semente)
	_acaba(im, e, c, w, h, r)
	info.vista = _vista(im)
	info.img = im
	return info


## O que sobra da capa vista de longe: [contraste de luz, contraste de cor, quanto o centro se destaca das bordas].
static func _vista(im: Image) -> Array:
	var q: Image = im.duplicate()
	q.resize(24, 36, Image.INTERPOLATE_LANCZOS)
	var a := q.get_data()
	var som := [Vector3.ZERO, Vector3.ZERO]
	var n := [0, 0]
	var qd := Vector3.ZERO
	for y in 36:
		for x in 24:
			var i := (y * 24 + x) * 4
			var v := Vector3(a[i] * 0.299 + a[i + 1] * 0.587 + a[i + 2] * 0.114, (a[i] - a[i + 1]) * 0.5, (a[i + 2] - (a[i] + a[i + 1]) * 0.5) * 0.5) / 255.0
			var k := 0 if x > 5 and x < 18 and y > 6 and y < 26 else 1
			som[k] += v
			n[k] += 1
			qd += v * v
	var med: Vector3 = (som[0] + som[1]) / 864.0
	var va := qd / 864.0 - med * med
	return [sqrt(maxf(va.x, 0.0)), sqrt(maxf(va.y + va.z, 0.0)), (som[0] / n[0]).distance_to(som[1] / n[1])]


## Cor lisa que mais contrasta com a paisagem que vai aparecer dentro das letras.
static func folha_lisa(cena: Image, c: Array) -> Color:
	var q: Image = cena.duplicate()
	q.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	var b := brilho(q.get_pixel(0, 0))
	return c[2] if contraste(b, brilho(c[2])) > contraste(b, brilho(c[0])) else c[0]


## Carta de baralho: duas figuras, uma de cabeça para baixo, cada metade com as suas cores.
static func _carta(im: Image, e: Dictionary, c: Array, w: int, h: int) -> Array:
	var q: Array = _gente(e)[0]
	var troca := [c[1].darkened(0.25), c[0], c[2], c[3]]
	var s := Svg.new()
	Fundos.desenha(s, e.fundo, troca, e.semente + 1, e.h, clampi(w, 90, 400))
	var baixo := s.imagem(w, h, FOLHA, false)
	baixo.convert(Image.FORMAT_RGBA8)
	var outra: Dictionary = e.pers[1] if e.pers.size() > 1 else {"f": e.pers[0].f, "op": e.pers[0].op.merged({"expr": "furia"}, true)}
	im.blend_rect(_pessoa(e.pers[0], q, w, h, _trato(e.trato, c)), Rect2i(0, 0, w, h), Vector2i.ZERO)
	baixo.blend_rect(_pessoa(outra, q, w, h, _trato(e.trato, troca)), Rect2i(0, 0, w, h), Vector2i.ZERO)
	baixo.rotate_180()
	im.blit_rect(baixo, Rect2i(0, h / 2, w, h - h / 2), Vector2i(0, h / 2))
	var r := Rect2(q[1] - 0.8 * q[3], q[2] - 0.9 * q[3], 1.6 * q[3], 2.0 * q[3])
	return [r, Rect2(Vector2(2, 3) - r.end, r.size)]


## Faixa lisa que atravessa a folha atrás do título.
static func _tarja(im: Image, a: Rect2, c: Array, w: int, h: int) -> void:
	var s := Svg.new()
	var q := a.grow(0.1)
	s.pinta(Svg.ret(0, q.position.y - 0.03, 2, q.size.y + 0.06), c[3])
	s.pinta(Svg.ret(0, q.position.y, 2, q.size.y), c[0].darkened(0.2))
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Papel rasgado cobrindo a parte de baixo a partir de y.
static func _rasgo(im: Image, c: Array, y: float, semente: int, w: int, h: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var t := r.randf_range(-0.13, 0.13)
	var v := 0.0
	for i in 41:
		var x := -0.05 + i * 0.0525
		v = v * 0.7 + r.randfn(0.0, 0.016)
		var o := y + t * (x - 1.0) + v + r.randfn(0.0, 0.006)
		a.append(Vector2(x, o - r.randf_range(0.018, 0.05)))
		b.append(Vector2(x, o))
	var s := Svg.new()
	for k in [[0.05, 0.1], [0.03, 0.16], [0.012, 0.24]]:
		var z := PackedVector2Array()
		for q in a: z.append(q - Vector2(0, k[0]))
		z.append_array([Vector2(2.1, 3.1), Vector2(-0.1, 3.1)])
		s.pinta(Svg.reta(z), Color(0, 0, 0, k[1]))
	for q in [[a, Color("fbf8f0")], [b, c[2].lerp(Color("f3ecdc"), 0.35)]]:
		var z: PackedVector2Array = q[0].duplicate()
		z.append_array([Vector2(2.1, 3.1), Vector2(-0.1, 3.1)])
		s.pinta(Svg.reta(z), q[1])
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


static func _motivo(im: Image, e: Dictionary, c: Array, w: int, h: int) -> void:
	var s := Svg.new()
	if Gravura.desenha(s, e, c):
		im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)
		return
	if e.comp == "motivo" and e.get("ideia_visual", "") in Ensaio.NOMES:
		Ensaio.desenha(s, e, c)
		im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)
		return
	s.em(Vector2(e.mx, e.my), e.mt)
	var a: Color = c[clampi(e.mc, 0, 3)]
	Motivos.desenha(s, e.motivo, a, c[2] if e.mc != 2 else c[3], c[0])
	s.fecha()
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Mancha macia que separa quem está na frente do que está atrás.
static func _mancha(im: Image, o: Vector2, t: Vector2, cor: Color, w: int, h: int) -> void:
	var s := Svg.new()
	s.borrao(o, t.x, t.y, cor)
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Dupla exposição: a paisagem aparece dentro da pessoa.
static func _exposicao(im: Image, e: Dictionary, c: Array, w: int, h: int) -> Array:
	var q: Array = _gente(e)[0]
	var g := duo([c[0], c[1], c[2]])
	var p := _pessoa(e.pers[0], q, w, h, func(x: Color) -> Color: return g.call(x).lerp(c[2], 0.12))
	p.convert(Image.FORMAT_RGBA8)
	var s := Svg.new()
	Fundos.desenha(s, "claro", c, e.semente)
	var a := im.get_data()
	var b := p.get_data()
	im.blit_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)
	im.blend_rect(p, Rect2i(0, 0, w, h), Vector2i.ZERO)
	# a cena entra por cima do corpo, leve no rosto e quase opaca embaixo
	for y in h:
		var v: float = (y * 2.0 / w - q[2]) / q[3]
		var k := int(255.0 * (lerpf(0.42, 0.58, clampf(v + 1.0, 0, 1)) if v < 0.0 else lerpf(0.58, 0.97, clampf(v / 2.2, 0, 1))))
		for i in range(y * w * 4 + 3, (y + 1) * w * 4 + 3, 4): a[i] = b[i] * k / 255
	im.blend_rect(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, a), Rect2i(0, 0, w, h), Vector2i.ZERO)
	return [Rect2(q[1] - 0.8 * q[3], q[2] - 0.9 * q[3], 1.6 * q[3], 2.0 * q[3])]


## De que lado a luz bate em cada pessoa: quem está virado para o centro recebe de frente.
static func _lado(e: Dictionary, q: Array) -> float:
	if e.comp in ["dupla", "perfis", "trio", "cabecas", "epico"] and absf(q[1] - 1.0) > 0.2: return signf(1.0 - q[1])
	return e.lado


## Montagem de cinema: as cabeças se dissolvem numa paisagem com o elenco pequeno na linha do chão.
static func _chao(im: Image, e: Dictionary, c: Array, w: int, h: int, luz: String) -> void:
	var y0 := 1.28
	var y1 := 1.72
	var hz := 2.02
	var s := Svg.new()
	Fundos.desenha(s, e.fundo if e.fundo not in ["liso", "claro", "raios", "listras", "formas", "leque", "espiral", "papel", "mapa", "flores", "janela", "xadrez"] else "montanhas", c, e.semente + 9, hz)
	var b := s.imagem(w, h, FOLHA, false)
	b.convert(Image.FORMAT_RGBA8)
	var d := b.get_data()
	for y in h:
		var a := int(255.0 * smoothstep(y0, y1, y * 2.0 / w))
		for i in range(y * w * 4 + 3, (y + 1) * w * 4 + 3, 4): d[i] = a
	b = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	var n: int = mini(e.pers.size(), 3)
	var k := 0.026
	for i in n:
		var x: float = 1.0 + (i - (n - 1) * 0.5) * 0.22 + 0.2 * float(e.lado)
		var p: Dictionary = e.pers[i].duplicate()
		p.op = p.op.duplicate()
		p.op.pose = ["heroi", "sentinela", "uma_mao"][i % 3]
		var g := _pessoa(p, [i, x, hz + 0.05 - 14.6 * k, k, 0, true], w, h, func(q: Color) -> Color: return c[0].darkened(0.3).lerp(q, 0.25))
		Luz.banha(g, "contra", c, Vector2(x, hz - 14.6 * k) * w * 0.5, k * w * 0.5, e.lado, e.trato == "pb")
		b.blend_rect(g, Rect2i(0, 0, w, h), Vector2i.ZERO)
	var br := Svg.new()
	br.borrao(Vector2(1.0 + 0.2 * e.lado, hz - 0.12), 0.75, 0.3, Color(c[2].lerp(c[3], 0.4), 0.55))
	im.blend_rect(br.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)
	im.blend_rect(b, Rect2i(0, 0, w, h), Vector2i.ZERO)


## Parede lisa com um facho de luz, onde a sombra vai crescer.
static func _parede(s: Svg, c: Array, lado: float) -> void:
	s.forma(Svg.ret(0, 0, 2, 3), s.linear(Vector2.ZERO, Vector2(0, 3), [[0.0, c[0]], [0.5, c[0].lerp(c[1], 0.7)], [0.7, c[1]], [0.705, c[0].lerp(c[1], 0.25)], [1.0, c[0].darkened(0.3)]]))
	s.borrao(Vector2(1.0 + 0.2 * lado, 1.15), 1.15, 1.25, Color(c[2].lerp(c[3], 0.35), 0.85))
	s.borrao(Vector2(1.0 + 0.2 * lado, 1.1), 0.7, 0.85, Color(c[2], 0.75))
	s.borrao(Vector2(0.85, 2.2), 1.0, 0.14, Color(c[2].lerp(c[3], 0.4), 0.4))


## A sombra é maior que a pessoa e faz outra coisa.
static func _sombra(im: Image, e: Dictionary, c: Array, q: Array, w: int, h: int) -> void:
	var p: Dictionary = (e.pers[1] if e.pers.size() > 1 else e.pers[0]).duplicate()
	p.op = p.op.duplicate()
	p.op.pose = ["abraco", "vitoria", "heroi", "danca"][e.semente % 4]
	p.op.erase("vira")
	var k := 0.128
	var x: float = q[1] + 0.42 * e.lado
	var g := _pessoa(p, [0, x, 2.18 - 14.6 * k, k, 0, true], w, h, func(_z: Color) -> Color: return c[0].darkened(0.35))
	Luz.desfoca(g, 0.006)
	var d := g.get_data()
	for y in h:
		var a := int(222.0 * (1.0 - smoothstep(2.05, 2.15, y * 2.0 / w)))
		for i in range(y * w * 4 + 3, (y + 1) * w * 4 + 3, 4): d[i] = d[i] * a >> 8
	im.blend_rect(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Tudo escuro, menos a abertura por onde se vê o cenário. A forma muda com a semente.
static func _porta(im: Image, e: Dictionary, c: Array, w: int, h: int) -> void:
	var base := 1.98
	var f := ""
	var m := 0.42
	match int(e.semente) % 4:
		0:
			m = 0.36
			f = Svg.ret(1.0 - m, 0.72, m * 2.0, base - 0.72)
		1:
			m = 0.3
			var a := PackedVector2Array()
			for i in 33:
				var g := lerpf(PI * 0.68, PI * 2.32, i / 32.0)
				a.append(Vector2(1.0, 1.08) + Vector2(cos(g), sin(g)) * 0.52)
			a.append(Vector2(1.0 + m * 1.35, base))
			a.append(Vector2(1.0 - m * 1.35, base))
			f = Svg.reta(a)
		2:
			m = 0.62
			var a := PackedVector2Array([Vector2(1.0 - m, base)])
			for i in 25: a.append(Vector2(1.0, 1.22) + Vector2(-cos(PI * i / 24.0) * m, -sin(PI * i / 24.0) * 0.7))
			a.append(Vector2(1.0 + m, base))
			f = Svg.reta(a)
		_:
			m = 0.3
			f = Svg.reta(PackedVector2Array([Vector2(0.86, 0.3), Vector2(1.2, 0.24), Vector2(1.12, 0.9), Vector2(1.34, 1.5), Vector2(1.3, base), Vector2(0.7, base), Vector2(0.74, 1.6), Vector2(0.92, 1.0)]))
	var s := Svg.new()
	var esc: Color = c[0].darkened(0.45)
	s.borrao(Vector2(1.0, 1.5), 0.75, 0.95, Color(c[2].lerp(c[3], 0.3), 0.55))
	s.forma(Svg.ret(-0.1, -0.1, 2.2, 3.2) + f, s.linear(Vector2(0, 0), Vector2(0, 3), [[0.0, esc], [0.7, c[0].darkened(0.2)], [0.72, esc.lerp(c[1], 0.1)], [1.0, esc]]), 1.0, 'fill-rule="evenodd"')
	for k in [[0.09, 0.1], [0.05, 0.16], [0.02, 0.4]]: s.traco(f, Color(c[2].lerp(c[3], 0.4), k[1]), k[0])
	var luz := PackedVector2Array([Vector2(1.0 - m, base), Vector2(1.0 + m, base), Vector2(1.0 + m * 2.5, 3.0), Vector2(1.0 - m * 2.5, 3.0)])
	s.forma(Svg.reta(luz), s.linear(Vector2(0, base), Vector2(0, 2.95), [[0.0, Color(c[2].lerp(c[3], 0.35), 0.85)], [0.6, Color(c[3], 0.25)], [1.0, Color(c[3], 0.0)]]))
	s.forma(Svg.reta(PackedVector2Array([Vector2(0.95, base), Vector2(1.05, base), Vector2(1.17, 2.95), Vector2(0.83, 2.95)])), s.linear(Vector2(0, base), Vector2(0, 2.9), [[0.0, Color(esc, 0.95)], [1.0, Color(esc, 0.0)]]))
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Folha lisa com o cenário só dentro de um disco, de onde a pessoa escapa pela frente.
static func _disco(im: Image, c: Array, w: int, h: int) -> void:
	var s := Svg.new()
	var liso: Color = c[2] if im.get_pixel(w / 2, h / 3).get_luminance() < 0.5 else c[0]
	s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.oval(DISCO[0], DISCO[1], DISCO[1]), liso, 'fill-rule="evenodd"')
	s.traco(Svg.oval(DISCO[0], DISCO[1] + 0.045, DISCO[1] + 0.045), c[3], 0.014)
	im.blend_rect(s.imagem(w, h, FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


static func _no_disco(p: Image, w: int, h: int) -> void:
	var d := p.get_data()
	var k := w * 0.5
	var o: Vector2 = DISCO[0] * k
	var raio: float = DISCO[1] * k
	for y in range(int(o.y), h):
		var dy := y + 0.5 - o.y
		var m := sqrt(maxf(0.0, raio * raio - dy * dy)) if dy < raio else 0.0
		for x in w:
			var f := clampf(m - absf(x + 0.5 - o.x) + 0.5, 0.0, 1.0)
			if f < 1.0:
				var i := (y * w + x) * 4 + 3
				d[i] = int(d[i] * f)
	p.set_data(w, h, false, Image.FORMAT_RGBA8, d)


# ---------------------------------------------------------------- título

static func _linhas(e: Dictionary) -> PackedStringArray:
	var t: String = e.titulo.strip_edges()
	if e.fonte.get_slice(":", 0) not in ["Pacifico", "GreatVibes", "Caveat", "UnifrakturCookBold"]: t = t.to_upper()
	if t == "": return PackedStringArray([" "])
	var n := t.length()
	match e.fmt:
		"linha", "vertical", "pequeno": return Letras.quebra(t, 1 if n <= 22 else 2)
		"arco": return Letras.quebra(t, 1 if n <= 16 else 2)
		"bloco" when CapaReal.tem(e.comp) or CapaAutor.tem(e.comp): return Letras.quebra(t, 1 if n <= 11 else (2 if n <= 30 else 3))
		"pilha", "escada": return Letras.quebra(t, clampi(t.split(" ", false).size(), 1, 4))
	return Letras.quebra(t, 1 if n <= 8 else (2 if n <= 20 else (3 if n <= 36 else 4)))


## Contornos de cada linha e a área que o título ocupa, já no lugar.
static func _titulo(e: Dictionary, desenhar := true) -> Dictionary:
	var ls := _linhas(e)
	var f: String = e.fonte
	var fmt: String = e.fmt
	var tam: float = e.tam
	var esp := 0.0
	if fmt == "pequeno": esp = 0.32
	elif fmt == "linha": esp = 0.06
	var larg := 1.74 * minf(tam, 1.08)
	var cx := []
	for l in ls: cx.append(Letras.tinta(l, f, esp))
	var ks := []
	match fmt:
		"bloco":
			for q in cx: ks.append(minf(larg / q.size.x, (0.62 if e.comp != "janela" else 1.1) * tam / q.size.y))
			# palavra de ligação sozinha na linha sai pequena, entre as que importam
			if ls.size() > 2: for i in ls.size(): if ls[i].to_lower() in CURTAS: ks[i] = minf(ks[i], 0.15 * tam / cx[i].size.y)
		"pequeno": ks = _iguais(cx, 1.3 * tam, 0.1 * tam)
		"vertical": ks = _iguais(cx, 2.05 * tam, 0.3 * tam)
		"arco": ks = _iguais(cx, 1.6 * tam, 0.36 * tam)
		"caixa": ks = _iguais(cx, 1.45 * tam, 0.3 * tam)
		"linha": ks = _iguais(cx, larg, 0.42 * tam)
		_: ks = _iguais(cx, larg * 0.86, 0.36 * tam)
	var vao := 0.055 * (1.0 if fmt != "pequeno" else 1.6)
	# embaixo do título ficam a ficha técnica e a data; em cima, os nomes
	var teto := 0.12 if e.nomes.is_empty() else (0.27 if e.moldura not in ["branca", "deco"] else 0.31)
	if e.moldura == "arco": teto = 0.29 if e.nomes.is_empty() else 0.43
	var chao := 2.9 - (0.15 if e.estreia != "" else 0.0) - (0.24 if e.ficha.size() > 0 else 0.0) - (0.06 if e.moldura in ["branca", "deco", "pelicula"] else 0.0)
	if e.frase != "" and e.ty > 0.5 and (e.comp in ["epico", "porta", "sombra", "circulo"] or CapaIdeias.tem(e.comp) or CapaReal.tem(e.comp) or CapaAutor.tem(e.comp)):
		chao -= 0.115
	var maximo := (chao - teto) * (0.42 if e.comp not in ["letras", "vista", "silhueta", "motivo"] else (0.72 if e.comp == "letras" else 0.5))
	if e.comp in ["tiras", "quadrinhos"]: maximo = 0.56
	elif CapaReal.tem(e.comp): maximo = CapaReal.TITULO[e.comp][1]
	elif CapaAutor.tem(e.comp): maximo = CapaAutor.TITULO[e.comp][1]
	elif CapaIdeias.tem(e.comp): maximo = CapaIdeias.TITULO[e.comp][1]
	elif e.comp == "janela": maximo = (chao - teto) * 0.84
	elif e.comp == "rasgo": maximo = 0.62
	elif e.comp == "carta": maximo = 0.5
	elif e.comp == "olhos": maximo = 0.68
	elif e.comp in ["epico", "circulo", "porta", "sombra"]: maximo = 0.46 if e.comp == "epico" else 0.56
	elif e.comp == "silhueta" and e.ty < 0.5: maximo = maxf(e.h - 0.9 - teto, 0.4)
	var alt := -vao
	for i in ls.size(): alt += cx[i].size.y * ks[i] + vao
	if alt > maximo and fmt != "vertical":
		var enc := (maximo - vao * (ls.size() - 1)) / (alt - vao * (ls.size() - 1))
		for i in ks.size(): ks[i] *= enc
		alt = maximo
	var maior := 0.0
	for i in ls.size(): maior = maxf(maior, cx[i].size.x * ks[i])
	var meio := Vector2(1.0, clampf(float(e.ty) * 3.0, minf(teto + alt * 0.5, 1.5), maxf(chao - alt * 0.5, 1.5)))
	var y := meio.y - alt * 0.5
	var ds := []
	var alts := []
	var areas := []
	for i in ls.size():
		var q: Rect2 = cx[i]
		var k: float = ks[i]
		var x := meio.x - q.size.x * k * 0.5
		if fmt == "pilha" or e.get("alinhar", "") == "esq": x = 0.10
		elif e.get("alinhar", "") == "dir": x = 1.90 - q.size.x * k
		elif fmt == "escada": x = clampf(meio.x - maior * 0.5 + i * 0.13, 0.08, maxf(0.08, 1.92 - q.size.x * k))
		var pos := Vector2(x - q.position.x * k, y - q.position.y * k)
		var cur := Callable()
		if fmt == "arco":
			var raio := 2.3
			var base := y + q.size.y * k
			cur = func(v: Vector2) -> Vector2:
				var a := (v.x - meio.x) / raio
				var dist := raio + base - v.y
				return Vector2(meio.x + sin(a) * dist, base + raio * 0.94 - cos(a) * dist)
		if desenhar: ds.append(Letras.caminho(ls[i], f, k, pos, 0.0, esp, cur))
		areas.append(Rect2(x, y, q.size.x * k, q.size.y * k))
		alts.append(q.size.y * k)
		y += q.size.y * k + vao
	var caixa: Rect2 = areas[0]
	for a in areas: caixa = caixa.merge(a)
	var giro: float = e.giro
	if fmt == "escada" and giro == 0.0: giro = -6.0
	if fmt == "vertical":
		# O eixo vertical passa pelo centro da tinta, mesmo com alinhamento lateral.
		var o := Vector2(maxf(0.28, 0.105 + alt * 0.5), (teto + chao) * 0.5)
		var escala := minf(1.0, (chao - teto) / maxf(maior, 0.001))
		var centro := caixa.get_center()
		var lados := Vector2(alt, maior) * escala
		caixa = Rect2(o - lados * 0.5, lados)
		for i in alts.size(): alts[i] *= escala
		return {"d": ds, "areas": areas, "alts": alts, "caixa": caixa, "tr": 'transform="translate(%s) rotate(-90) scale(%s) translate(%s)"' % [Svg.pt(o), Svg.g(escala), Svg.pt(-centro)]}
	return {"d": ds, "areas": areas, "alts": alts, "caixa": caixa, "tr": "" if giro == 0.0 else 'transform="rotate(%s %s)"' % [Svg.g(giro), Svg.pt(meio)]}


static func _iguais(cx: Array, larg: float, alt: float) -> Array:
	var m := 0.0
	var a := 0.0
	for q in cx:
		m = maxf(m, q.size.x)
		a = maxf(a, q.size.y)
	var k := minf(larg / m, alt / a)
	return cx.map(func(_q): return k)


## A transformação do SVG usa o centro da folha em x, inclusive ao alinhar à esquerda.
static func area_titulo(e: Dictionary, a: Rect2) -> Rect2:
	var giro := -6.0 if e.fmt == "escada" and e.giro == 0.0 else float(e.giro)
	if e.fmt == "vertical" or giro == 0: return a
	var angulo := deg_to_rad(giro)
	var r := Vector2.RIGHT.rotated(angulo).abs()
	var lado := r * a.size.x + Vector2(r.y, r.x) * a.size.y
	var eixo := Vector2(1.0, a.get_center().y)
	return Rect2(eixo + (a.get_center() - eixo).rotated(angulo) - lado * 0.5, lado)


static func _dentro(a: Rect2) -> Rect2:
	return a.intersection(Rect2(0.02, 0.02, 1.96, 2.96))


static func _letreiro(im: Image, e: Dictionary, c: Array, t: Dictionary, w: int, h: int, r: RandomNumberGenerator, info: Dictionary, cena: Image = null, parte := 0) -> void:
	var tudo := Rect2i(0, 0, w, h)
	var area := _dentro(area_titulo(e, t.caixa))
	var claro: bool = (e.fundo in CLAROS and e.comp not in ["tiras", "quadrinhos", "olhos", "janela", "carta", "sombra", "porta", "circulo"]) or e.comp in ["exposicao", "rasgo"] or (e.comp == "circulo" and brilho(im.get_pixel(int(w * 0.04), h / 2)) > 0.3) or (cena != null and brilho(im.get_pixel(0, 0)) > 0.3)
	var ideia: bool = CapaIdeias.tem(e.comp) or CapaReal.tem(e.comp) or CapaAutor.tem(e.comp)
	if ideia:
		var a0 := _amostra(im, area)
		claro = a0[a0.size() / 2] > 0.3
	var ops := [c[3], c[2], c[0], Color.WHITE] if not claro else [c[3], c[0], c[2], Color.BLACK]
	var antes := _amostra(im, area)
	var cor: Color = c[clampi(e.cor_t, 0, 3)] if e.cor_t >= 0 and e.cor_t < 4 else (Color.WHITE if e.cor_t == 4 else _cor(antes, ops, 3.0))
	# véu: garante leitura embaixo do título e da ficha técnica
	var veu: float = e.veu
	if veu < 0.0:
		var gente_embaixo: bool = e.comp in ["solo", "dupla", "trio", "cabecas", "gigante", "meio", "perfis", "exposicao", "epico"]
		veu = 0.96 if gente_embaixo else (0.0 if _le(cor, antes) > 3.4 else 0.75)
		if e.comp == "epico": veu = 0.62
		if CapaReal.tem(e.comp): veu = 0.0 if e.comp in ["real_branco", "real_dupla_exposicao", "real_fotograma"] else (0.55 if _le(cor, antes) > 4.0 else 0.92)
		elif CapaAutor.tem(e.comp): veu = 0.0 if e.comp in CapaAutor.SEM_VEU else (0.6 if _le(cor, antes) > 4.0 else 0.94)
		elif ideia: veu = 0.9 if e.comp in CapaIdeias.COM_VEU else 0.0
		if e.efeito in ["faixa"] or e.fmt == "caixa": veu *= 0.7 if gente_embaixo else 0.0
	if veu > 0.0 and parte != 2:
		var vs := Svg.new()
		var vc: Color = c[2] if claro else c[0].darkened(0.25)
		var embaixo: bool = e.ty > 0.5
		if e.comp in ["solo", "dupla", "trio", "cabecas", "gigante", "meio", "perfis", "exposicao", "corpo", "linha"] or embaixo:
			var y0 := clampf((area.position.y if embaixo else 2.45) - 0.5, 1.2, 2.5)
			vs.forma(Svg.ret(0, y0, 2, 3 - y0), vs.linear(Vector2(0, y0), Vector2(0, minf(y0 + 0.75, 2.9)), [[0.0, Color(vc, 0.0)], [0.55, Color(vc, veu * 0.75)], [1.0, Color(vc, veu)]]))
		if not embaixo and e.fmt != "vertical":
			vs.forma(Svg.ret(0, 0, 2, area.end.y + 0.5), vs.linear(Vector2(0, 0), Vector2(0, area.end.y + 0.5), [[0.0, Color(vc, veu)], [0.6, Color(vc, veu * 0.7)], [1.0, Color(vc, 0.0)]]))
		im.blend_rect(vs.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if e.nomes.size() > 0 and parte != 1:
		var tn := 0.22 if e.moldura in ["branca", "deco"] else 0.17
		var ab := _amostra(im, Rect2(0.1, tn - 0.09, 1.8, 0.11))
		var melhor := maxf(_le(c[2], ab), _le(c[0], ab))
		if melhor < 3.6:
			var ns := Svg.new()
			var ca: Color = c[0].darkened(0.3) if _le(c[2], ab) >= _le(c[0], ab) * 0.7 else c[2].lightened(0.2)
			ns.forma(Svg.ret(0, 0, 2, 0.62), ns.linear(Vector2.ZERO, Vector2(0, 0.62), [[0.0, Color(ca, 0.85)], [0.4, Color(ca, 0.6)], [1.0, Color(ca, 0.0)]]))
			im.blend_rect(ns.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if (e.ficha.size() > 0 or e.estreia != "") and parte != 1:
		var ab := _amostra(im, Rect2(0.2, 2.6, 1.6, 0.3))
		if maxf(_le(c[2], ab), _le(c[0], ab)) < 4.0:
			var ns := Svg.new()
			var ca: Color = c[0].darkened(0.3) if _le(c[2], ab) >= _le(c[0], ab) * 0.7 else c[2].lightened(0.2)
			ns.forma(Svg.ret(0, 2.25, 2, 0.75), ns.linear(Vector2(0, 2.25), Vector2(0, 3), [[0.0, Color(ca, 0.0)], [0.42, Color(ca, 0.75)], [1.0, Color(ca, 0.92)]]))
			im.blend_rect(ns.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if parte == 2:
		var y := Svg.new()
		_textos(y, im, e, c, t, info)
		im.blend_rect(y.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
		return
	var am := _amostra(im, area)
	if e.cor_t < 0: cor = _cor(am, ops, 3.6)
	if e.comp != "tipos" and e.veu < 0.0 and e.efeito not in ["contorno", "faixa", "dupla", "tijolo"] and e.fmt != "caixa" and _some(cor, am) > 0.05:
		var o: Color = c[0].darkened(0.3) if brilho(cor) > 0.25 else c[2].lightened(0.2)
		_mancha(im, area.get_center(), area.size * 0.95, Color(o, 0.9), w, h)
		am = _amostra(im, area)
		if e.cor_t < 0: cor = _cor(am, ops, 3.6)
	# Em faixa, bloco de tinta ou caixa, o fundo da letra é o papel opaco do efeito.
	var papel: bool = e.efeito in ["faixa", "tijolo"] or e.fmt == "caixa"
	if papel and not cena and e.comp != "tipos":
		am = _fundos(cor, c, e.efeito, t.d.size())
	info.contraste = _le(cor, am)
	info.letra = t.alts.min() if t.alts.size() else 0.1
	info.cor = cor
	var s := Svg.new()
	s.abre(t.tr)
	if cena: for x in t.d: s.pinta(x, Color.WHITE)
	elif e.comp != "tipos": _efeito(s, e, c, t, cor, brilho(cor) > 0.3)
	s.fecha()
	var ti := s.imagem(w, h, FOLHA, false)
	if cena: # recorta a paisagem pelo desenho das letras
		ti.convert(Image.FORMAT_RGBA8)
		var a := cena.get_data()
		var b := ti.get_data()
		var lisa := im.get_pixel(0, 0)
		var clara := brilho(lisa) > 0.3
		var vai: Color = c[0] if clara else c[3]   # onde a paisagem se confunde com a folha, puxa para o outro lado
		var ref := lisa.get_luminance() * 256.0
		for i in range(3, a.size(), 4):
			a[i] = b[i]
			if b[i] == 0: continue
			var l := (a[i - 3] * 77 + a[i - 2] * 150 + a[i - 1] * 29) / 256.0
			var falta := clampf(1.0 - (ref - l if clara else l - ref) / 105.0, 0.0, 1.0)
			if falta > 0.0:
				a[i - 3] = int(lerpf(a[i - 3], vai.r8, falta * 0.9))
				a[i - 2] = int(lerpf(a[i - 2], vai.g8, falta * 0.9))
				a[i - 1] = int(lerpf(a[i - 1], vai.b8, falta * 0.9))
		ti = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, a)
		var meio: Image = cena.get_region(Rect2i(0, int(t.caixa.position.y * w * 0.5), w, maxi(1, int(t.caixa.size.y * w * 0.5))))
		meio.resize(8, 8, Image.INTERPOLATE_LANCZOS)
		var ct := 0.0
		for i in 64: ct += contraste(brilho(meio.get_pixel(i % 8, i / 8)), brilho(im.get_pixel(0, 0)))
		info.contraste = ct / 64.0
	if e.efeito == "carimbo":
		var a := Rect2i((t.caixa.position * w / 2.0).floor(), (t.caixa.size * w / 2.0).ceil())
		for i in int(a.get_area() * 0.014):
			var z := 1 + (r.randi() % 3) * w / 320
			ti.fill_rect(Rect2i(a.position.x + r.randi() % maxi(a.size.x, 1), a.position.y + r.randi() % maxi(a.size.y, 1), z, 1 + r.randi() % maxi(z, 1)), Color(0, 0, 0, 0))
	im.blend_rect(ti, tudo, Vector2i.ZERO)
	if parte == 1: return
	# resto dos textos
	var x := Svg.new()
	_textos(x, im, e, c, t, info)
	im.blend_rect(x.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)


static func _desloca(s: Svg, d: String, v: Vector2, cor: Color) -> void:
	s.pinta(d, cor, 'transform="translate(%s)"' % Svg.pt(v))


static func _papel(cor: Color, c: Array, alterna: bool) -> Color:
	var base: Color = c[0].darkened(0.3) if brilho(cor) > 0.3 else c[2].lightened(0.2)
	if alterna: base = base.lerp(c[1], 0.4)
	if contraste(brilho(cor), brilho(base)) >= 4.5: return base
	return Color.BLACK if brilho(cor) > 0.179 else Color.WHITE


static func _fundos(cor: Color, c: Array, efeito: String, linhas: int) -> PackedFloat32Array:
	var v := PackedFloat32Array([brilho(_papel(cor, c, false))])
	if efeito == "faixa" and linhas > 1: v.append(brilho(_papel(cor, c, true)))
	return v


static func _efeito(s: Svg, e: Dictionary, c: Array, t: Dictionary, cor: Color, clara: bool) -> void:
	var opo: Color = c[0].darkened(0.3) if clara else c[2].lightened(0.2)
	if e.efeito in ["faixa", "tijolo"] or e.fmt == "caixa": opo = _papel(cor, c, false)
	if e.fmt == "caixa":
		var q: Rect2 = t.caixa.grow(0.085)
		s.pinta(Svg.ret(q.position.x, q.position.y, q.size.x, q.size.y), opo)
		s.traco(Svg.ret(q.position.x + 0.025, q.position.y + 0.025, q.size.x - 0.05, q.size.y - 0.05), cor, 0.012)
	for i in t.d.size():
		var d: String = t.d[i]
		var a: float = t.alts[i]
		var q: Rect2 = t.areas[i]
		match e.efeito:
			"sombra":
				_desloca(s, d, Vector2(a * 0.055, a * 0.06), Color(opo, 0.85))
				s.pinta(d, cor)
			"contorno":
				s.traco(d, opo, minf(a * 0.15, 0.07))
				s.pinta(d, cor)
			"vazado": s.traco(d, cor, clampf(a * 0.045, 0.01, 0.022))
			"extrusao":
				for k in range(9, 0, -1): _desloca(s, d, Vector2(-a * 0.014, a * 0.018) * k, opo.lerp(c[1], 0.25) if k > 1 else opo)
				s.pinta(d, cor)
			"faixa":
				s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.1, q.position.y - 0.035), Vector2(2.1, q.position.y - 0.035), Vector2(2.1, q.end.y + 0.035), Vector2(-0.1, q.end.y + 0.035)])), opo if i % 2 == 0 else _papel(cor, c, true))
				s.pinta(d, cor)
			"duas": s.pinta(d, cor if i % 2 == 0 else (Color.WHITE if clara else c[0]).lerp(c[2] if clara else c[1], 0.6))
			"neon":
				var g: Color = c[3] if clara else c[2]
				for k in [[0.34, 0.1], [0.2, 0.16], [0.1, 0.35]]: s.traco(d, Color(g, k[1]), a * k[0])
				s.traco(d, g.lightened(0.25), clampf(a * 0.075, 0.014, 0.035))
				s.traco(d, Color(1, 1, 1, 0.95), clampf(a * 0.028, 0.006, 0.013))
			"ouro", "metal", "fogo", "gelo":
				var p: Array = {"ouro": [Color("fff1b8"), Color("d9a53a"), Color("8a5a17"), Color("f3cf6d")], "metal": [Color("f5f8fb"), Color("8c98a6"), Color("39424e"), Color("d5dde6")],
					"fogo": [Color("fff3b0"), Color("ffb52e"), Color("d9321a"), Color("7d0f12")], "gelo": [Color("ffffff"), Color("bfe6f7"), Color("5aa9d0"), Color("e2f6ff")]}[e.efeito]
				s.traco(d, Color(p[2].darkened(0.65), 0.95), minf(a * 0.09, 0.05))
				s.forma(d, s.linear(Vector2(0, q.position.y), Vector2(0, q.end.y), [[0.0, p[0]], [0.46, p[1]], [0.54, p[2]], [1.0, p[3]]]))
			"cromo":
				s.traco(d, Color("0a1030"), minf(a * 0.13, 0.065))
				s.traco(d, Color("dfe9ff"), minf(a * 0.05, 0.024))
				s.forma(d, s.linear(Vector2(0, q.position.y), Vector2(0, q.end.y), [[0.0, Color("2b57c9")], [0.3, Color("9fd0ff")], [0.47, Color("ffffff")], [0.5, Color("3a1a3a")], [0.62, Color("8a3a6a")], [0.82, Color("ffb35c")], [1.0, Color("fff3c0")]]))
			"longa":
				for k in range(22, 0, -1): _desloca(s, d, Vector2(a, a) * 0.032 * k, c[1].darkened(0.2) if clara else c[1].lightened(0.25))
				s.pinta(d, cor)
			"fio":
				s.pinta(d, cor)
				s.recorta(d)
				s.traco(d, opo, a * 0.13)
				s.traco(d, cor, a * 0.07)
				s.fecha()
			"degrade":
				_desloca(s, d, Vector2(a * 0.03, a * 0.035), Color(opo, 0.7))
				s.forma(d, s.linear(Vector2(0, t.caixa.position.y), Vector2(0, t.caixa.end.y), [[0.0, cor], [0.35, cor], [1.0, (c[3] as Color).lerp(cor, 0.12)]]))
			"papel":
				for k in [[0.05, 0.12], [0.032, 0.18], [0.018, 0.25]]: _desloca(s, d, Vector2(a * k[0], a * k[0] * 1.5), Color(0, 0, 0, k[1]))
				s.pinta(d, cor if i % 2 == 0 or absf(brilho(c[3]) - brilho(cor)) > 0.35 else c[3])
				s.traco(d, Color(1, 1, 1, 0.3), 0.004)
			"giz":
				for k in 5: s.traco(d, Color(cor, 0.75), 0.007 + 0.003 * (k % 2), 'transform="translate(%s) rotate(%s %s)"' % [Svg.pt(Vector2(sin(k * 2.3 + i), cos(k * 3.1 + i)) * a * 0.028), Svg.g(sin(k * 1.7 + i) * 0.7), Svg.pt(q.get_center())])
				s.pinta(d, Color(cor, 0.35))
			"pontilhado":
				_desloca(s, d, Vector2(a * 0.045, a * 0.05), Color(c[3].darkened(0.45), 0.95))
				s.pinta(d, opo.lerp(c[3], 0.55) if not clara else c[3].darkened(0.25))
				s.traco(d, opo, clampf(a * 0.07, 0.012, 0.04))
				var passo := clampf(a * 0.13, 0.03, 0.07)
				s.traco(d, Color("fff4c4"), clampf(a * 0.055, 0.01, 0.028), 'stroke-dasharray="0.1 %s"' % Svg.f(passo))
			"fantasma":
				_desloca(s, d, Vector2(-a * 0.06, a * 0.02), Color(c[3], 0.85))
				_desloca(s, d, Vector2(a * 0.055, -a * 0.025), Color(c[1].lightened(0.15), 0.8))
				s.pinta(d, cor)
			"tijolo":
				s.pinta(Svg.ret(q.position.x - a * 0.16, q.position.y - a * 0.13, q.size.x + a * 0.32, q.size.y + a * 0.26), opo)
				s.pinta(d, cor)
			"aceso":
				for k in [[0.6, 0.05], [0.4, 0.08], [0.24, 0.12], [0.12, 0.2]]: s.traco(d, Color(c[3], k[1]), a * k[0])
				s.pinta(d, cor.lerp(Color.WHITE if clara else cor, 0.5))
			"listrado":
				_desloca(s, d, Vector2(a * 0.04, a * 0.045), Color(opo, 0.8))
				s.pinta(d, cor)
				s.recorta(d)
				for k in 5: s.pinta(Svg.ret(q.position.x - 0.1, q.position.y + q.size.y * (0.42 + k * 0.125), q.size.x + 0.2, q.size.y * (0.02 + k * 0.016)), opo)
				s.fecha()
			"costura":   # feltro com pesponto
				_desloca(s, d, Vector2(a * 0.03, a * 0.04), Color(opo, 0.7))
				s.traco(d, cor, a * 0.09)
				s.pinta(d, cor)
				s.traco(d, opo.lerp(cor, 0.25), clampf(a * 0.022, 0.005, 0.012), 'stroke-dasharray="%s %s"' % [Svg.f(a * 0.07), Svg.f(a * 0.055)])
			"escorre":   # tinta fresca que desce
				s.pinta(d, cor)
				for k in int(q.size.x / 0.085):
					var h0 := absi(hash([e.semente, i, k]))
					var x0 := q.position.x + 0.05 + k * 0.085 + (h0 % 40) * 0.001
					var y0 := q.end.y - a * 0.1
					var fim := y0 + a * (0.16 + (h0 / 7 % 60) * 0.008)
					var lg := a * (0.022 + (h0 / 11 % 10) * 0.0025)
					if h0 % 3 == 0: continue
					s.recorta(Svg.ret(0, q.position.y, 2, 3))
					s.traco(Svg.reta(PackedVector2Array([Vector2(x0, y0), Vector2(x0, fim)]), false), cor, lg)
					s.pinta(Svg.oval(Vector2(x0, fim), lg * 0.8, lg * 1.15), cor)
					s.fecha()
			"eco":       # ondas em volta da letra
				for k in range(5, 0, -1): s.traco(d, (c[3] if k % 2 else opo) as Color, a * 0.075 * k)
				s.pinta(d, cor)
			"corte":     # a letra partida ao meio, fora do lugar
				var meio := q.position.y + q.size.y * 0.52
				var desvio := a * 0.075
				for k in 2:
					s.recorta(Svg.ret(-0.2, q.position.y - 0.1 if k == 0 else meio + a * 0.018, 2.4, q.size.y * 0.52 + 0.1 - a * 0.018 if k == 0 else q.size.y))
					_desloca(s, d, Vector2(desvio if k else -desvio * 0.3, 0), cor)
					s.fecha()
			"aquarelado":
				for k in 4: _desloca(s, d, Vector2(sin(k * 2.1 + i), cos(k * 1.3)) * a * 0.022, Color(cor.lerp(c[3], 0.15 * k), 0.4))
				s.forma(d, s.linear(Vector2(q.position.x, 0), Vector2(q.end.x, 0), [[0.0, cor], [0.4, cor.lerp(c[3], 0.35)], [0.7, cor], [1.0, cor.lerp(c[3], 0.5)]]), 0.85)
			"dupla":
				s.traco(d, opo, minf(a * 0.3, 0.13))
				s.traco(d, c[3] if absf(brilho(c[3]) - brilho(cor)) > 0.12 else c[1], minf(a * 0.2, 0.088))
				s.traco(d, opo, minf(a * 0.09, 0.04))
				s.pinta(d, cor)
			_: s.pinta(d, cor)


static func _cabe(s: Svg, txt: String, f: String, tam: float, pos: Vector2, larg: float, cor: Color, espaco := 0.0) -> float:
	if txt == "": return 0.0
	var q := Letras.largura(txt, f, tam, espaco)
	if q > larg: tam *= larg / q
	s.pinta(Letras.caminho(txt, f, tam, pos, 0.5, espaco), cor)
	return minf(q, larg)


static func _textos(s: Svg, im: Image, e: Dictionary, c: Array, t: Dictionary, info: Dictionary) -> void:
	var f2: String = e.fonte2
	var ops := [c[2], Color.WHITE, c[0], Color.BLACK]
	var tit := area_titulo(e, t.caixa)
	var usa := [] # áreas já ocupadas por texto
	# nomes do elenco
	var topo := 0.17
	if e.moldura in ["branca", "deco", "preta", "ferrovia", "losangos", "cinta", "ondas"]: topo = 0.23
	elif e.moldura in ["arco", "cantos", "dupla", "estrelas"]: topo = 0.25 if e.moldura != "arco" else 0.36
	var n: int = mini(e.nomes.size(), 4)
	if n > 0:
		var cn := _cor(_amostra(im, Rect2(0.1, topo - 0.09, 1.8, 0.11)), ops, 3.5)
		var tam := 0.115 if n <= 2 else 0.098
		var cel := 1.76 / n
		for i in n: tam = minf(tam, tam * (cel - 0.07) / maxf(Letras.largura(e.nomes[i].to_upper(), f2, tam, 0.05), 0.01)) if Letras.largura(e.nomes[i].to_upper(), f2, tam, 0.05) > cel - 0.07 else tam
		for i in n: s.pinta(Letras.caminho(e.nomes[i].to_upper(), f2, tam, Vector2(0.12 + cel * (i + 0.5), topo), 0.5, 0.05), cn)
		info.nomes_tam = tam
		usa.append(Rect2(0.1, topo - 0.1, 1.8, 0.12))
	# frase
	if e.frase != "":
		var yf := tit.position.y - 0.07 if e.ty > 0.5 and e.fmt != "vertical" else 2.46
		if e.ty < 0.4 and e.fmt != "vertical" and e.comp in ["silhueta", "vista", "motivo", "real_branco", "real_imensidao"]: yf = tit.end.y + 0.13
		if e.efeito in ["faixa", "contorno", "neon", "dupla", "tijolo"] or e.fmt == "caixa": yf -= 0.06
		if (e.comp in ["epico", "porta", "sombra", "circulo"] or CapaIdeias.tem(e.comp) or CapaReal.tem(e.comp) or CapaAutor.tem(e.comp)) and e.ty > 0.5: yf = tit.end.y + 0.1   # em cima do título está a cena
		elif e.fmt == "arco" and e.ty > 0.5: yf -= 0.05 + tit.size.y * 0.12
		var cf := _cor(_amostra(im, Rect2(0.2, yf - 0.07, 1.6, 0.09)), ops, 3.5)
		_cabe(s, e.frase, "LibreFranklin:wght=500", 0.062, Vector2(1, yf), 1.6, cf, 0.02)
	# selos de festival
	if e.selos.size() > 0:
		var m: int = mini(e.selos.size(), 3)
		var ys := 0.4 if e.ty > 0.5 else 2.28
		for i in m: _selo(s, Vector2(1.0 + (i - (m - 1) / 2.0) * 0.58, ys), e.selos[i], _cor(_amostra(im, Rect2(0.3, ys - 0.1, 1.4, 0.2)), ops, 3.0))
	# ficha técnica e estreia
	var base := 2.9 if e.moldura not in ["branca", "deco", "pelicula"] else 2.85
	if e.fmt != "vertical" and tit.end.y > 2.62: base = 0.0
	if base > 0.0:
		var ce := _cor(_amostra(im, Rect2(0.2, base - 0.1, 1.6, 0.12)), [c[3], c[2], c[0], Color.WHITE], 3.2)
		if e.estreia != "":
			_cabe(s, e.estreia.to_upper(), f2, 0.105, Vector2(1, base), 1.6, ce, 0.08)
			base -= 0.13
		if e.ficha.size() > 0:
			var espaco: float = base - (tit.end.y if e.ty > 0.5 and e.fmt != "vertical" else 2.4) - 0.04
			if e.frase != "" and (e.comp in ["epico", "porta", "sombra", "circulo"] or CapaIdeias.tem(e.comp) or CapaReal.tem(e.comp) or CapaAutor.tem(e.comp)): espaco -= 0.1
			_ficha(s, e.ficha, base, minf(espaco, 0.27), _cor(_amostra(im, Rect2(0.2, base - 0.18, 1.6, 0.18)), ops, 3.5))


## Bloco condensado de créditos: rótulos miúdos, nomes altos.
static func _ficha(s: Svg, itens: Array, base: float, alt: float, cor: Color) -> void:
	if alt < 0.07: return
	var f := "LeagueGothic:wdth=75"
	var k := 0.074
	var ls := [[]]
	var x := 0.0
	for q in itens:
		var a := Letras.largura(q[0].to_upper(), f, k * 0.62, 0.04)
		var b := Letras.largura(q[1].to_upper(), f, k, 0.04)
		if x + a + b > 1.62 and x > 0.0:
			ls.append([])
			x = 0.0
		ls[-1].append([q[0].to_upper(), q[1].to_upper(), a, b])
		x += a + b + 0.055
	while ls.size() * k * 1.16 > alt and ls.size() > 1: ls.pop_back()
	for i in ls.size():
		var tot := -0.04
		for q in ls[i]: tot += q[2] + q[3] + 0.055
		var px := 1.0 - tot * 0.5
		var y := base - (ls.size() - 1 - i) * k * 1.16
		for q in ls[i]:
			s.pinta(Letras.caminho(q[0], f, k * 0.62, Vector2(px, y), 0.0, 0.04), Color(cor, 0.85))
			px += q[2] + 0.015
			s.pinta(Letras.caminho(q[1], f, k, Vector2(px, y), 0.0, 0.04), cor)
			px += q[3] + 0.04


## Louros de festival com o texto no meio. txt: "MELHOR FILME|FESTIVAL|2027".
static func _selo(s: Svg, o: Vector2, txt: String, cor: Color) -> void:
	for l in [-1.0, 1.0]:
		for i in 7:
			var a := lerpf(1.35, -0.75, i / 6.0)
			var p := o + Vector2(l * cos(a) * 0.245, sin(a) * 0.17)
			s.corpo.append('<path d="%s" fill="%s" transform="rotate(%s %s)"/>' % [Svg.oval(p, 0.012, 0.034), Svg.hexa(cor), Svg.g(rad_to_deg(a) * l + l * 25.0), Svg.pt(p)])
	var ls := txt.to_upper().split("|")
	for i in ls.size(): _cabe(s, ls[i], "LeagueGothic", 0.066 if i == 0 else 0.05, o + Vector2(0, (i - (ls.size() - 1) / 2.0) * 0.062 + 0.02), 0.39, cor, 0.03)


# ---------------------------------------------------------------- acabamento

static func _acaba(im: Image, e: Dictionary, c: Array, w: int, h: int, r: RandomNumberGenerator) -> void:
	var tudo := Rect2i(0, 0, w, h)
	var s := Svg.new()
	match e.moldura:
		"branca": s.forma(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.ret(0.075, 0.075, 1.85, 2.85), Svg.hexa(Color("f4f0e6")), 1.0, 'fill-rule="evenodd"')
		"fina": s.traco(Svg.ret(0.055, 0.055, 1.89, 2.89), c[2], 0.012)
		"deco":
			s.traco(Svg.ret(0.06, 0.06, 1.88, 2.88), c[2], 0.022)
			s.traco(Svg.ret(0.1, 0.1, 1.8, 2.8), c[2], 0.008)
			for q in [[0.06, 0.06, 1, 1], [1.94, 0.06, -1, 1], [0.06, 2.94, 1, -1], [1.94, 2.94, -1, -1]]:
				for k in 3: s.traco(Svg.reta(PackedVector2Array([Vector2(q[0] + q[2] * (0.1 + k * 0.05), q[1]), Vector2(q[0] + q[2] * (0.1 + k * 0.05), q[1] + q[3] * (0.2 - k * 0.05)), Vector2(q[0], q[1] + q[3] * (0.2 - k * 0.05))]), false), c[2], 0.01)
		"dupla":
			s.traco(Svg.ret(0.05, 0.05, 1.9, 2.9), c[2], 0.02)
			s.traco(Svg.ret(0.085, 0.085, 1.83, 2.83), c[2], 0.006)
		"preta": s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.ret(0.075, 0.075, 1.85, 2.85), Color("0c0c0e"), 'fill-rule="evenodd"')
		"ferrovia":
			s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.ret(0.11, 0.11, 1.78, 2.78), c[0], 'fill-rule="evenodd"')
			for k in 16:
				var x := 0.115 + k * 0.111
				for y in [0.025, 2.915]: s.traco(Svg.reta(PackedVector2Array([Vector2(x, y + 0.06), Vector2(x, y), Vector2(x + 0.08, y), Vector2(x + 0.08, y + 0.06), Vector2(x + 0.035, y + 0.06), Vector2(x + 0.035, y + 0.03)]), false), c[2], 0.01)
			for k in 25:
				var y := 0.115 + k * 0.111
				for x in [0.025, 1.915]: s.traco(Svg.reta(PackedVector2Array([Vector2(x + 0.06, y), Vector2(x, y), Vector2(x, y + 0.08), Vector2(x + 0.06, y + 0.08), Vector2(x + 0.06, y + 0.035), Vector2(x + 0.03, y + 0.035)]), false), c[2], 0.01)
		"cinta":
			for y in [0.0, 2.93]: s.pinta(Svg.ret(0, y, 2, 0.07), c[3])
			for y in [0.082, 2.906]: s.pinta(Svg.ret(0, y, 2, 0.012), c[3])
		"ondas":
			var o := ""
			for k in 21: for y in [0.0, 3.0]: o += Svg.oval(Vector2(k * 0.1, y), 0.056, 0.056)
			for k in 31: for x in [0.0, 2.0]: o += Svg.oval(Vector2(x, k * 0.1), 0.056, 0.056)
			s.pinta(o, Color("f4f0e6"))
			s.traco(Svg.ret(0.09, 0.09, 1.82, 2.82), c[2], 0.008)
		"cantos":
			for q in [[0.06, 0.06, 1, 1], [1.94, 0.06, -1, 1], [0.06, 2.94, 1, -1], [1.94, 2.94, -1, -1]]:
				s.traco(Svg.reta(PackedVector2Array([Vector2(q[0] + q[2] * 0.36, q[1]), Vector2(q[0], q[1]), Vector2(q[0], q[1] + q[3] * 0.36)]), false), c[2], 0.018)
				s.traco(Svg.curva(PackedVector2Array([Vector2(q[0] + q[2] * 0.3, q[1] + q[3] * 0.03), Vector2(q[0] + q[2] * 0.12, q[1] + q[3] * 0.05), Vector2(q[0] + q[2] * 0.12, q[1] + q[3] * 0.12), Vector2(q[0] + q[2] * 0.05, q[1] + q[3] * 0.12), Vector2(q[0] + q[2] * 0.03, q[1] + q[3] * 0.3)])), c[2], 0.009)
				s.pinta(Svg.oval(Vector2(q[0] + q[2] * 0.08, q[1] + q[3] * 0.08), 0.022, 0.022), c[2])
		"arco":
			var a := PackedVector2Array([Vector2(0.09, 2.92)])
			for k in 25: a.append(Vector2(1.0 - cos(PI * k / 24.0) * 0.91, 0.6 - sin(PI * k / 24.0) * 0.52))
			a.append(Vector2(1.91, 2.92))
			s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.reta(a), c[2], 'fill-rule="evenodd"')
			s.traco(Svg.reta(a), c[0], 0.016)
		"estrelas":
			for k in 11: for y in [0.055, 2.945]:
				s.pinta(Svg.reta(PackedVector2Array(range(10).map(func(j): return Vector2(0.1 + k * 0.18, y) + Vector2.from_angle(-PI / 2 + TAU * j / 10.0) * (0.04 if j % 2 == 0 else 0.017)))), c[3])
		"fita_crepe":
			for q in [[0.12, 0.1, -42.0], [1.88, 0.1, 42.0], [0.12, 2.9, 42.0], [1.88, 2.9, -42.0]]:
				s.em(Vector2(q[0], q[1]), 1.0, q[2])
				s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.22, -0.06), Vector2(0.22, -0.07), Vector2(0.21, -0.03), Vector2(0.23, 0.0), Vector2(0.21, 0.03), Vector2(0.22, 0.06), Vector2(-0.22, 0.07), Vector2(-0.21, 0.02), Vector2(-0.23, -0.01)])), Color("e8d9a6", 0.88))
				s.pinta(Svg.ret(-0.21, -0.02, 0.42, 0.025), Color(1, 1, 1, 0.18))
				s.fecha()
		"losangos":
			s.traco(Svg.ret(0.09, 0.09, 1.82, 2.82), c[2], 0.008)
			for k in 19: for y in [0.045, 2.955]: s.pinta(Svg.reta(PackedVector2Array([Vector2(0.1 + k * 0.1 - 0.035, y), Vector2(0.1 + k * 0.1, y - 0.03), Vector2(0.1 + k * 0.1 + 0.035, y), Vector2(0.1 + k * 0.1, y + 0.03)])), c[2] if k % 2 else c[3])
			for k in 28: for x in [0.045, 1.955]: s.pinta(Svg.reta(PackedVector2Array([Vector2(x - 0.03, 0.15 + k * 0.1), Vector2(x, 0.115 + k * 0.1), Vector2(x + 0.03, 0.15 + k * 0.1), Vector2(x, 0.185 + k * 0.1)])), c[2] if k % 2 else c[3])
		"pelicula":
			for x in [0.0, 1.88]:
				s.pinta(Svg.ret(x, 0, 0.12, 3), Color("0c0c0e"))
				for i in 16: s.pinta(Svg.ret(x + 0.03, 0.05 + i * 0.188, 0.06, 0.09, 0.015), Color("f1ede2"))
	match e.textura:
		"papel":
			for i in 7: s.borrao(Vector2(r.randf() * 2, r.randf() * 3), r.randf_range(0.2, 0.7), r.randf_range(0.2, 0.6), Color(Color("7a5a30"), r.randf_range(0.05, 0.14)), r.randf() * 180)
			for q in [[1.0, -0.05, 1.5, 0.25], [1.0, 3.05, 1.5, 0.25], [-0.05, 1.5, 0.2, 2.0], [2.05, 1.5, 0.2, 2.0]]: s.borrao(Vector2(q[0], q[1]), q[2], q[3], Color(Color("4a3216"), 0.4))
		"dobras":
			for y in [0.75, 1.5, 2.25]:
				s.forma(Svg.ret(0, y - 0.03, 2, 0.06), s.linear(Vector2(0, y - 0.03), Vector2(0, y + 0.03), [[0.0, Color(0, 0, 0, 0)], [0.45, Color(0, 0, 0, 0.2)], [0.5, Color(1, 1, 1, 0.4)], [0.62, Color(1, 1, 1, 0.1)], [1.0, Color(1, 1, 1, 0)]]))
			s.forma(Svg.ret(0.97, 0, 0.06, 3), s.linear(Vector2(0.97, 0), Vector2(1.03, 0), [[0.0, Color(0, 0, 0, 0)], [0.45, Color(0, 0, 0, 0.18)], [0.5, Color(1, 1, 1, 0.38)], [0.62, Color(1, 1, 1, 0.08)], [1.0, Color(1, 1, 1, 0)]]))
			for q in 26: s.pinta(Svg.oval(Vector2(r.randfn(1.0, 0.02) if q % 2 else r.randf() * 2, r.randf() * 3 if q % 2 else [0.75, 1.5, 2.25][q % 3] + r.randfn(0, 0.01)), r.randf_range(0.004, 0.012), r.randf_range(0.004, 0.01)), Color("f1ebdd", 0.8))
		"riscos":
			for i in 40:
				var x := r.randf() * 2
				var y := r.randf() * 3
				s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x + r.randfn(0, 0.02), y + r.randf_range(0.05, 0.7))]), false), Color(1, 1, 1, r.randf_range(0.1, 0.4)), r.randf_range(0.004, 0.009))
		"tecido":
			var d := ""
			var d2 := ""
			for i in 150: d += Svg.ret(0, i * 0.02, 2, 0.006)
			for i in 100: d2 += Svg.ret(i * 0.02, 0, 0.006, 3)
			s.pinta(d, Color(0, 0, 0, 0.16))
			s.pinta(d2, Color(1, 1, 1, 0.12))
		"madeira":
			for i in 46:
				var y := i * 0.066 + r.randfn(0, 0.012)
				var v := PackedVector2Array()
				for k in 7: v.append(Vector2(k * 0.35 - 0.05, y + r.randfn(0, 0.013)))
				s.traco(Svg.curva(v), Color(Color("2c1808"), r.randf_range(0.06, 0.24)), r.randf_range(0.004, 0.016))
			for i in 3: s.pinta(Svg.ret(0, 0.75 * (i + 1), 2, 0.012), Color(0, 0, 0, 0.35))
		"respingo":
			for i in 70:
				var q := Vector2(r.randf() * 2, r.randf() * 3)
				var k := absf(r.randfn(0, 0.014)) + 0.003
				s.pinta(Svg.oval(q, k, k), Color([c[3], c[0], c[2]][i % 3], 0.75))
			for i in 4:
				var q := Vector2(r.randf() * 2, r.randf() * 3)
				s.pinta(Svg.oval(q, 0.045, 0.045), Color(c[3], 0.7))
				for k in 7: s.pinta(Svg.oval(q + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.06, 0.13), 0.011, 0.011), Color(c[3], 0.7))
		"umidade":
			for i in 4:
				var q := Vector2(r.randf() * 2, r.randf() * 3)
				var k := r.randf_range(0.2, 0.55)
				var v := PackedVector2Array()
				for j in 11: v.append(q + Vector2.from_angle(TAU * j / 11.0) * k * r.randf_range(0.8, 1.15))
				s.pinta(Svg.curva(v, true), Color(Color("8a6330"), 0.1))
				s.traco(Svg.curva(v, true), Color(Color("6b4518"), 0.28), 0.014)
			s.borrao(Vector2(1.0, 3.0), 1.5, 0.4, Color(Color("4a3216"), 0.4))
		"muro":
			for y in 20: for x in 6:
				var ox := (0.18 if y % 2 else 0.0) + x * 0.36
				s.traco(Svg.ret(ox - 0.18, y * 0.152, 0.36, 0.152), Color(0, 0, 0, 0.12), 0.012)
			for i in 9:
				var x := r.randf() * 2
				var y := r.randf() * 2.6
				s.traco(Svg.curva(PackedVector2Array([Vector2(x, y), Vector2(x + r.randfn(0, 0.05), y + 0.2), Vector2(x + r.randfn(0, 0.08), y + r.randf_range(0.3, 0.6))])), Color(1, 1, 1, 0.16), r.randf_range(0.01, 0.03))
				s.traco(Svg.curva(PackedVector2Array([Vector2(x + 0.02, y), Vector2(x + 0.02 + r.randfn(0, 0.05), y + 0.2), Vector2(x + r.randfn(0, 0.08), y + 0.5)])), Color(0, 0, 0, 0.18), 0.01)
		"tramas":
			var d := ""
			for i in 125: d += Svg.ret(0, i * 0.024, 2, 0.01)
			s.pinta(d, Color(0, 0, 0, 0.22))
			for i in 3: s.pinta(Svg.ret(0, r.randf() * 2.9, 2, r.randf_range(0.02, 0.06)), Color(1, 1, 1, 0.09))
		"gasta":
			var cp := Color("efe7d5")
			for q in [[0.0, 0.0], [2.0, 0.0], [0.0, 3.0], [2.0, 3.0]]:
				var v := PackedVector2Array([Vector2(q[0], q[1])])
				var kx := 1.0 if q[0] < 1 else -1.0
				var ky := 1.0 if q[1] < 1 else -1.0
				var tam := r.randf_range(0.08, 0.2)
				for j in 6: v.append(Vector2(q[0] + kx * tam * (1.0 - j / 5.0) + kx * r.randf() * 0.02, q[1] + ky * tam * j / 5.0 + ky * r.randf() * 0.02))
				s.pinta(Svg.reta(v), cp)
			for i in 90:
				var b := r.randi() % 4
				var q: Vector2 = [Vector2(r.randf() * 2, 0), Vector2(r.randf() * 2, 3), Vector2(0, r.randf() * 3), Vector2(2, r.randf() * 3)][b]
				s.pinta(Svg.oval(q, r.randf_range(0.004, 0.022), r.randf_range(0.004, 0.022)), cp)
			for i in 30: s.traco(Svg.reta(PackedVector2Array([Vector2(r.randf() * 2, r.randf() * 3), Vector2(r.randf() * 2, r.randf() * 3)]).slice(0, 2), false), Color(cp, 0.05), 0.004)
		"pontos":
			var d := ""
			for i in 60:
				for j in 40: d += Svg.oval(Vector2(j * 0.05 + (0.025 if i % 2 else 0.0), i * 0.05), 0.009, 0.009)
			s.pinta(d, Color(c[0], 0.32))
	if not s.corpo.is_empty(): im.blend_rect(s.imagem(w, h, FOLHA, false), tudo, Vector2i.ZERO)
	if e.textura in ["grao", "papel", "riscos", "umidade", "gasta", "muro"]:
		var g := _grao()
		for y in range(0, h, 256):
			for x in range(0, w, 256): im.blend_rect(g, Rect2i(0, 0, 256, 256), Vector2i(x, y))


static var _ruido: Image
static var _trava := Mutex.new()


static func _grao() -> Image:
	_trava.lock()
	if _ruido == null:
		var r := RandomNumberGenerator.new()
		r.seed = 4
		var a := PackedByteArray()
		a.resize(256 * 256 * 4)
		for i in 256 * 256:
			var v := 255 if r.randf() < 0.5 else 0
			a[i * 4] = v; a[i * 4 + 1] = v; a[i * 4 + 2] = v
			a[i * 4 + 3] = int(absf(r.randfn(0, 8)))
		_ruido = Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, a)
	_trava.unlock()
	return _ruido


static func familia(x: Dictionary, w: int) -> ImageTexture:
	fontes(x.e)
	return Fabrica.textura("familia|%d|%x" % [w, hash(x)], func(): return {"img": peca(x, w)})


## Muda a imposição sem esticar nem amputar o cartaz. Nas telas largas a arte e a letra
## têm espaços próprios. O arquivo guarda a matriz de cada variante, não imagens enormes.
static func peca(x: Dictionary, w: int) -> Image:
	if x.midia == "cinema": return monta(x.e, w).img
	var h := roundi(w / x.aspecto)
	var c := cores(x.e)
	var s := Svg.new()
	var l := float(x.aspecto) * 3.0
	var horizontal: bool = x.aspecto >= 1.0
	s.forma(Svg.ret(0, 0, l, 3), s.linear(Vector2.ZERO, Vector2(l, 3), [[0.0, c[1]], [1.0, c[0].darkened(0.38)]]))
	var e: Dictionary = x.e
	if horizontal:
		var meio := Vector2((l + 2.0) * 0.5, 1.43)
		var larg := l - 2.22
		var linhas := Letras.quebra(String(e.titulo).to_upper(), clampi(ceili(e.titulo.length() / maxf(7.0, larg * 6.0)), 1, 4))
		_cabe(s, e.estudio.to_upper(), e.fonte2, 0.14, Vector2(meio.x, 0.48), larg, c[2], 0.06)
		for i in linhas.size():
			_cabe(s, linhas[i], e.fonte, 0.43, meio + Vector2(0, (i - (linhas.size() - 1) * 0.5) * 0.41 + 0.15), larg, c[2])
		s.pinta(Svg.ret(meio.x - larg * 0.26, 2.455, larg * 0.52, 0.014), c[3])
		_cabe(s, e.estreia.to_upper(), e.fonte2, 0.144, Vector2(meio.x, 2.72), larg, c[2], 0.035)
	else:
		for lado in [0.05, l - 0.06]: s.pinta(Svg.ret(lado, 0.04, 0.01, 2.92), c[3])
	var im := s.imagem(w, h, Rect2(0, 0, l, 3), false)
	im.convert(Image.FORMAT_RGBA8)
	var cartaz: Image = monta(e, floori(h / 1.5)).img
	im.blit_rect(cartaz, Rect2i(Vector2i.ZERO, cartaz.get_size()), Vector2i(0 if horizontal else (w - cartaz.get_width()) / 2, 0))
	return im
