class_name Logotipo
extends RefCounted
## Marca de estúdio em camadas: símbolo, moldura, letras, material, fundo, entrada, efeitos e toque de abertura.
## A marca é {nome, lema, cores: [fundo, principal], logo: {...}}. Marca sem logo continua com o desenho antigo de Vinheta.

const DUR := 4.2
const FONTES := {"LeagueGothic": "Cartaz estreito", "Anton": "Cartaz pesado", "BebasNeue": "Cartaz limpo", "SixCaps": "Bem alta", "Michroma": "Larga e moderna", "Orbitron": "Futuro", "Audiowide": "Corrida", "Cinzel": "Romana", "CinzelDecorative": "Romana de gala",
	"PlayfairDisplay": "Livro clássico", "DMSerifDisplay": "Serifa forte", "AbrilFatface": "Revista", "YesevaOne": "Serifa redonda", "PoiretOne": "Déco fina", "Limelight": "Déco de letreiro", "Federant": "Vienense", "Monoton": "Linhas de néon",
	"Righteous": "Anos 70", "Shrikhand": "Itálica gorda", "Lobster": "Pincel", "Pacifico": "Praia", "GreatVibes": "Caligrafia", "Parisienne": "Caligrafia leve", "KaushanScript": "Pincel rápido", "Caveat": "Letra de mão", "PermanentMarker": "Marcador",
	"CourierPrimeBold": "Máquina de escrever", "SpecialElite": "Máquina gasta", "BlackOpsOne": "Militar", "SairaStencil": "Estêncil", "Rye": "Faroeste", "UnifrakturCookBold": "Gótica", "MetalMania": "Metal", "Creepster": "Terror", "Bangers": "Quadrinhos",
	"Bungee": "Letreiro de rua", "PressStart2P": "Fliperama", "VT323": "Terminal", "Gruppo": "Traço fino", "Megrim": "Origami"}
const FINAS := ["PoiretOne", "Gruppo", "Megrim", "Cinzel", "GreatVibes", "Parisienne", "Caveat", "Michroma", "Orbitron"]
const ANTIGOS := {"iniciais": "Iniciais da casa", "nenhum": "Sem símbolo", "sol_nascente": "Sol nascente", "bobina": "Bobina", "norte": "Estrela do norte", "serra": "Montanhas"}
const MOLDURAS := {"": "Sem", "circulo": "Círculo", "anel": "Anel duplo", "cheio": "Disco cheio", "escudo": "Escudo", "hexagono": "Hexágono", "losango": "Losango", "quadro": "Quadro", "pelicula": "Película", "louros": "Louros de festival", "raios": "Raios",
	"engrenagem": "Selo dentado", "ingresso": "Ingresso", "arco": "Portal", "lente": "Lente", "claquete": "Claquete"}
const ARRANJOS := {"acima": "Símbolo em cima", "lado": "Símbolo ao lado", "abaixo": "Símbolo embaixo", "nome": "Só o nome", "simbolo": "Só o símbolo", "faixa": "Nome numa faixa", "gigante": "Símbolo gigante atrás", "canto": "No canto, discreto", "linhas": "Nome entre linhas"}
const MATERIAIS := {"liso": "Tinta lisa", "ouro": "Ouro", "prata": "Prata", "cobre": "Cobre", "cromo": "Cromo", "rose": "Ouro rosé", "neon": "Néon", "vidro": "Vidro", "gelo": "Gelo", "fogo": "Fogo", "gravura": "Gravado", "contorno": "Só contorno",
	"bloco": "Bloco 3D", "sombra": "Sombra longa", "holograma": "Holograma", "giz": "Giz"}
const FUNDOS := {"liso": "Cor lisa", "degrade": "Degradê", "holofote": "Holofote", "estrelas": "Céu estrelado", "nuvens": "Nuvens ao entardecer", "cortina": "Cortina", "cidade": "Cidade à noite", "grade": "Grade retrô", "mar": "Mar e lua", "serra": "Serra", "raios": "Raios de sol",
	"papel": "Papel antigo", "pelicula": "Película riscada", "aurora": "Aurora", "bokeh": "Luzes desfocadas"}
const ENTRADAS := {"surge": "Surge", "nasce": "Nasce do chão", "zoom": "Cresce", "chega": "Vem de longe", "giro": "Gira", "moeda": "Gira como moeda", "projecao": "Projetor acende", "letras": "Pedaço por pedaço", "varre": "Luz que escreve", "cortina": "Abre do meio",
	"persiana": "Tiras que se encontram", "pousa": "Cai e quica", "falha": "Sinal com defeito", "foco": "Entra em foco"}
const EFEITOS := {"brilho": "Brilho que passa", "faiscas": "Faíscas", "estrelas": "Cintilar", "poeira": "Poeira na luz", "feixes": "Feixes girando", "confete": "Confete", "chuva": "Chuva de ouro", "fumaca": "Fumaça", "relampago": "Relâmpago", "reflexo": "Reflexo no chão",
	"flare": "Reflexo de lente", "riscos": "Riscos de película", "neve": "Neve", "brasas": "Brasas", "anel": "Onda de luz"}
## Cada toque: [nome, [[segundo, instrumento, semitons, volume], ...]]
const TOQUES := {"": ["Sem som", []],
	"fanfarra": ["Fanfarra", [[0.0, "tarola", 0, 0.35], [0.12, "tarola", 0, 0.3], [0.25, "metais", 0, 0.7], [0.55, "metais", 4, 0.7], [0.85, "metais", 7, 0.8], [1.2, "metais", 12, 1.0], [1.2, "metais", 4, 0.7], [1.2, "bumbo", 0, 0.9], [1.2, "prato", 0, 0.5], [1.25, "cordas", 0, 0.6], [1.25, "cordas", 7, 0.6]]],
	"grave": ["Pancada grave", [[0.0, "subida", 0, 0.5], [1.1, "boom", 0, 1.0], [1.1, "braam", 0, 0.75], [2.4, "sino", 0, 0.25]]],
	"sinos": ["Sininhos", [[0.1, "sino", 0, 0.5], [0.35, "sino", 4, 0.5], [0.6, "sino", 7, 0.5], [0.85, "sino", 12, 0.6], [1.35, "sino", 16, 0.5], [1.35, "cordas", 0, 0.35]]],
	"piano": ["Piano de sala", [[0.1, "piano", -12, 0.8], [0.1, "piano", 3, 0.5], [0.7, "piano", 7, 0.6], [1.2, "piano", 10, 0.6], [1.8, "piano", 14, 0.7], [1.8, "piano", -5, 0.6]]],
	"orgao": ["Órgão de cinema", [[0.0, "orgao", 0, 0.6], [0.0, "orgao", 7, 0.5], [0.8, "orgao", 5, 0.6], [0.8, "orgao", 9, 0.5], [1.6, "orgao", 7, 0.7], [1.6, "orgao", 12, 0.7], [1.6, "orgao", 16, 0.5]]],
	"sinte": ["Sintetizador", [[0.0, "sinte", 0, 0.6], [0.18, "sinte", 7, 0.6], [0.36, "sinte", 12, 0.6], [0.54, "sinte", 15, 0.6], [0.72, "sinte", 19, 0.7], [0.9, "sinte", 24, 0.8], [0.9, "baixo", 0, 1.0], [0.9, "bumbo", 0, 0.7], [1.6, "coro", 0, 0.3]]],
	"coro": ["Coro", [[0.0, "coro", 0, 0.6], [0.0, "coro", -5, 0.5], [0.9, "coro", 4, 0.6], [1.6, "coro", 7, 0.7], [1.6, "bumbo", 0, 0.5]]],
	"cordas": ["Cordas em suspense", [[0.0, "cordas", 0, 0.5], [0.5, "cordas", 1, 0.5], [1.0, "cordas", 6, 0.6], [1.7, "pizzicato", 12, 0.8], [1.95, "pizzicato", 0, 0.9]]],
	"projetor": ["Projetor ligando", [[0.0, "projetor", 0, 0.8], [0.9, "projetor", 0, 0.8], [1.5, "tique", 0, 0.7], [1.8, "projetor", 0, 0.6], [2.0, "piano", 7, 0.5]]],
	"pizzicato": ["Pizzicato alegre", [[0.0, "pizzicato", 0, 0.8], [0.2, "pizzicato", 4, 0.8], [0.4, "pizzicato", 7, 0.8], [0.6, "pizzicato", 4, 0.7], [0.8, "pizzicato", 12, 1.0], [1.2, "sino", 12, 0.4]]],
	"trovao": ["Trovão", [[0.0, "estatica", 0, 0.5], [0.35, "boom", -5, 1.0], [0.5, "prato", -12, 0.5], [1.3, "drone", 0, 0.45]]]}
const PADRAO := {"simbolo": "bobina", "moldura": "", "arranjo": "acima", "fonte": "LeagueGothic", "espaco": 0.04, "material": "liso", "fundo": "degrade", "entrada": "surge", "efeitos": [], "toque": "", "destaque": "e8a33c", "caixa": true, "giro": 0.0, "tam": 1.0}
const PALETAS := [["142736", "f1ddbf", "e8a33c"], ["0b0d14", "f4efe4", "d8a83a"], ["2a0a12", "ffe3b0", "d4303c"], ["101a3a", "eaf2ff", "ffb84a"], ["1a0b2e", "ff6ad5", "39e0ff"], ["f1e6cf", "2a1c18", "b3402c"], ["0f2a24", "dff5d8", "ffb347"], ["f4f4f1", "15161a", "e63b2e"],
	["221a3c", "ffd6a0", "ff7a59"], ["0a1f2c", "a8ecff", "ffd166"], ["3a1f10", "ffdca0", "e07b2c"], ["111111", "d8ff3c", "ff3c7e"]]
const MODELOS := [
	["Era de ouro", ["1a0d08", "ffe3a8", "d8a83a"], {"simbolo": "estrela", "moldura": "louros", "fonte": "Limelight", "material": "ouro", "fundo": "holofote", "entrada": "nasce", "efeitos": ["feixes", "brilho"], "toque": "fanfarra"}],
	["Superprodução", ["070a16", "dfe9ff", "4a8cff"], {"simbolo": "planeta", "fonte": "Cinzel", "espaco": 0.12, "material": "cromo", "fundo": "estrelas", "entrada": "chega", "efeitos": ["flare", "brilho", "anel"], "toque": "grave"}],
	["Casa de autor", ["f3efe6", "17181b", "c43c2c"], {"simbolo": "iniciais", "moldura": "circulo", "arranjo": "lado", "fonte": "DMSerifDisplay", "espaco": 0.0, "fundo": "liso", "entrada": "foco", "toque": "piano"}],
	["Néon da madrugada", ["12081f", "ff4fc8", "35e6ff"], {"simbolo": "palmeira", "moldura": "circulo", "fonte": "Righteous", "material": "neon", "fundo": "grade", "entrada": "falha", "efeitos": ["reflexo"], "toque": "sinte"}],
	["Terror", ["0a0a0c", "d9d4c8", "a3151c"], {"simbolo": "corvo", "fonte": "Creepster", "material": "giz", "fundo": "holofote", "entrada": "falha", "efeitos": ["fumaca", "relampago"], "toque": "trovao"}],
	["Desenho animado", ["2f9be0", "fff6da", "ffb51f"], {"simbolo": "balao", "moldura": "cheio", "fonte": "Bangers", "espaco": 0.05, "material": "bloco", "fundo": "raios", "entrada": "pousa", "efeitos": ["confete"], "toque": "pizzicato"}],
	["Faroeste", ["3a1c0e", "ffdca0", "c9632a"], {"simbolo": "cavalo", "moldura": "engrenagem", "fonte": "Rye", "material": "gravura", "fundo": "serra", "entrada": "surge", "efeitos": ["poeira"], "toque": "cordas"}],
	["Cineclube", ["efe3c8", "2b1e19", "a8442c"], {"simbolo": "projetor", "arranjo": "linhas", "fonte": "CourierPrimeBold", "espaco": 0.08, "fundo": "papel", "entrada": "projecao", "efeitos": ["riscos"], "toque": "projetor"}],
	["Romance", ["3b1630", "ffd9dc", "ff8fa3"], {"simbolo": "rosa", "arranjo": "acima", "fonte": "GreatVibes", "espaco": 0.0, "caixa": false, "material": "rose", "fundo": "bokeh", "entrada": "varre", "efeitos": ["estrelas"], "toque": "cordas"}],
	["Ficção científica", ["04121a", "bff4ff", "19d3c5"], {"simbolo": "atomo", "moldura": "hexagono", "arranjo": "lado", "fonte": "Orbitron", "espaco": 0.1, "material": "holograma", "fundo": "aurora", "entrada": "persiana", "efeitos": ["brilho"], "toque": "sinte"}],
	["Grande teatro", ["4a0a12", "ffe6b8", "e3b04a"], {"simbolo": "mascara", "moldura": "arco", "fonte": "CinzelDecorative", "material": "ouro", "fundo": "cortina", "entrada": "cortina", "efeitos": ["brilho", "poeira"], "toque": "orgao"}],
	["Rua e asfalto", ["17181c", "f5f1e6", "ffcf1f"], {"simbolo": "megafone", "arranjo": "faixa", "fonte": "PermanentMarker", "espaco": 0.0, "material": "sombra", "fundo": "cidade", "entrada": "persiana", "toque": "grave"}],
	["Mar aberto", ["0a2038", "f2f7ff", "7fd0ff"], {"simbolo": "farol", "fonte": "PoiretOne", "espaco": 0.14, "material": "prata", "fundo": "mar", "entrada": "nasce", "efeitos": ["reflexo", "estrelas"], "toque": "sinos"}],
	["Documentário", ["f7f7f5", "141518", "0f7a6c"], {"simbolo": "olho", "arranjo": "canto", "fonte": "BebasNeue", "espaco": 0.03, "fundo": "liso", "entrada": "varre", "toque": "piano"}],
	["Fliperama", ["0c0c24", "ffe14a", "ff3c7e"], {"simbolo": "robo", "fonte": "PressStart2P", "espaco": 0.0, "material": "bloco", "fundo": "grade", "entrada": "letras", "efeitos": ["faiscas"], "toque": "sinte"}],
	["Fogo e aço", ["100a08", "ffd9a0", "ff6a1f"], {"simbolo": "chama", "moldura": "escudo", "fonte": "BlackOpsOne", "material": "fogo", "fundo": "holofote", "entrada": "chega", "efeitos": ["brasas", "flare"], "toque": "grave"}],
	["Festival", ["10131c", "f4e6c0", "d8b25a"], {"simbolo": "folha", "moldura": "louros", "arranjo": "acima", "fonte": "PlayfairDisplay", "espaco": 0.05, "material": "ouro", "fundo": "bokeh", "entrada": "surge", "efeitos": ["chuva"], "toque": "coro"}],
	["Inverno", ["1c3048", "f4fbff", "a8dcff"], {"simbolo": "floco", "moldura": "lente", "fonte": "Michroma", "espaco": 0.08, "material": "gelo", "fundo": "nuvens", "entrada": "foco", "efeitos": ["neve"], "toque": "sinos"}]]


static func simbolos() -> Dictionary:
	return ANTIGOS.merged(Motivos.TODOS)


static func completo(l: Dictionary) -> Dictionary:
	return l.merged(PADRAO)


## Devolve {cores, logo} de um modelo pronto.
static func modelo(nome: String) -> Dictionary:
	for x in MODELOS:
		if x[0] == nome: return {"cores": [x[1][0], x[1][1]], "logo": completo(x[2].merged({"destaque": x[1][2]}))}
	return {}


## Logo inteiro no dado. Campo listado em travas fica como está em antes.
static func sortear(r: RandomNumberGenerator, antes := {}, travas := []) -> Dictionary:
	var de := func(v: Array) -> Variant: return v[r.randi() % v.size()]
	var pal: Array = de.call(PALETAS)
	var l := {"simbolo": de.call(simbolos().keys().filter(func(k): return k != "nenhum")), "moldura": de.call(MOLDURAS.keys()) if r.randf() < 0.6 else "", "arranjo": de.call(["acima", "acima", "acima", "lado", "lado", "abaixo", "linhas", "faixa", "gigante"]),
		"fonte": de.call(FONTES.keys()), "espaco": snappedf(r.randf_range(0.0, 0.12), 0.01), "material": de.call(MATERIAIS.keys()), "fundo": de.call(FUNDOS.keys()), "entrada": de.call(ENTRADAS.keys()), "efeitos": [], "toque": de.call(TOQUES.keys().slice(1)), "destaque": pal[2],
		"caixa": true, "giro": 0.0, "tam": 1.0}
	if l.fonte in ["GreatVibes", "Parisienne", "Pacifico", "Lobster", "KaushanScript", "Caveat", "UnifrakturCookBold"]: l.merge({"caixa": false, "espaco": 0.0}, true)
	for i in r.randi_range(0, 2):
		var e: String = de.call(EFEITOS.keys())
		if e not in l.efeitos: l.efeitos.append(e)
	if Color(pal[0]).get_luminance() > 0.6:   # fundo claro pede tinta que apareça sobre ele
		l.material = de.call(["liso", "sombra", "contorno", "gravura", "cobre"])
		l.fundo = de.call(["liso", "papel", "raios"])
	var velho: Dictionary = antes.get("logo", {})
	for k in travas: if velho.has(k): l[k] = velho[k]
	var cores: Array = antes.cores.duplicate() if "cores" in travas and antes.has("cores") else [pal[0], pal[1]]
	if "cores" in travas: l.destaque = velho.get("destaque", l.destaque)
	return {"cores": cores, "logo": l}


# ---------------------------------------------------------------- camadas desenhadas

static func iniciais(nome: String) -> String:
	var v := ""
	for p in nome.split(" ", false):
		if p.to_lower() in ["de", "da", "do", "dos", "das", "e", "the", "of", "and", "&"]: continue
		v += p.left(1).to_upper()
		if v.length() == 3: break
	return v if v else "F"


static func _texto(d: Dictionary, l: Dictionary) -> String:
	var n := str(d.get("nome", ""))
	return n.to_upper() if l.caixa else n


## O nome quebra em duas linhas quando é comprido e o arranjo é apertado.
static func _linhas(d: Dictionary, l: Dictionary) -> Array:
	var n := _texto(d, l)
	var p := n.split(" ", false)
	if p.size() < 2 or n.length() < (11 if l.arranjo in ["lado", "canto"] else 19): return [n]
	var melhor := 1
	for i in range(1, p.size()):
		if absi(" ".join(p.slice(0, i)).length() * 2 - n.length()) < absi(" ".join(p.slice(0, melhor)).length() * 2 - n.length()): melhor = i
	return [" ".join(p.slice(0, melhor)), " ".join(p.slice(melhor))]


## Proporção do letreiro, largura por altura, com a folga do brilho.
static func proporcao(d: Dictionary, l: Dictionary) -> float:
	var v := _linhas(d, l)
	var w := 0.0
	for x in v: w = maxf(w, Letras.forma(x, l.fonte, 1.0, l.espaco).w)
	return (w + 0.5) / (1.12 * v.size() + 0.34)


static func _chave(d: Dictionary, l: Dictionary, parte: String, px: int) -> String:
	var v := [parte, px, l.material, d.cores, l.destaque]
	if parte == "simbolo": v += [l.simbolo, l.moldura, l.giro, iniciais(str(d.get("nome", ""))) if l.simbolo == "iniciais" else "", l.fonte if l.simbolo == "iniciais" else ""]
	else: v += [_linhas(d, l), l.fonte, l.espaco, l.arranjo == "canto" or l.arranjo == "lado"]
	return "logo|%s" % hash(v)


static func camada(d: Dictionary, parte: String, px := 512) -> ImageTexture:
	var l := completo(d.logo)
	if parte == "nome" and l.arranjo == "faixa":   # sobre a faixa, a tinta é a que mais aparece
		var f := Color(l.destaque).get_luminance()
		if absf(Color(d.cores[0]).get_luminance() - f) > absf(Color(d.cores[1]).get_luminance() - f): d = d.merged({"cores": [d.cores[1], d.cores[0]]}, true)
		if l.material in ["gravura", "vidro", "contorno", "neon", "holograma", "giz"]: l.material = "liso"
	var copia := {"nome": str(d.get("nome", "")), "cores": d.cores.duplicate(), "logo": l}
	return Fabrica.textura(_chave(copia, l, parte, px), func(): return Logotipo._camada(copia, l, parte, px))


static func _camada(d: Dictionary, l: Dictionary, parte: String, px: int) -> Image:
	var s := Svg.new()
	var im: Image
	var a := Color.WHITE
	var b := Color(0.62, 0.62, 0.62)
	var e := Color(0.34, 0.34, 0.34)
	if parte == "simbolo":
		var k := _moldura(s, l.moldura)
		s.em(Vector2(0, k[1]), k[0], float(l.giro))
		if k[2]:   # disco cheio: o símbolo sai na cor do fundo
			a = Color(0.08, 0.08, 0.08); b = Color(0.45, 0.45, 0.45); e = Color(0.75, 0.75, 0.75)
		_simbolo(s, l, d, a, b, e)
		s.fecha()
		im = s.imagem(px * 2, px * 2, Rect2(-0.8, -0.8, 1.6, 1.6))
	else:
		var v := _linhas(d, l)
		var prop := proporcao(d, l)
		var alto := 1.12 * v.size() + 0.34
		var lado: bool = l.arranjo in ["lado", "canto"]
		for i in v.size():
			var g := Letras.caminho(v[i], l.fonte, 1.0, Vector2(-prop * alto * 0.5 + 0.25 if lado else 0.0, 0.98 + 1.12 * i), 0.0 if lado else 0.5, l.espaco)
			s.pinta(g, a)
			if l.fonte in FINAS and l.material not in ["liso", "contorno"]: s.traco(g, a, 0.03)   # traço fino some no metal; engorda um pouco
		var h := int(px * 0.3 * v.size())
		var w := mini(int(h * prop), px * 3)
		im = s.imagem(w * 2, int(w / prop) * 2, Rect2(-prop * alto * 0.5, 0, prop * alto, alto))
	# desenha no dobro e reduz: o relevo sai liso e as letras finas não falham
	var r := _material(im, l.material, Color(d.cores[1]), Color(l.destaque), Color(d.cores[0]), parte == "nome")
	r.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	if parte == "nome" and l.arranjo != "faixa" and l.fundo not in ["liso", "papel"]: r = _apoio(r, Color(d.cores[0]))
	r.fix_alpha_edges()
	return r


## Halo macio atrás das letras, na cor do fundo: segura a leitura sobre cidade, grade e luzes.
static func _apoio(im: Image, fundo: Color) -> Image:
	var w := im.get_width()
	var h := im.get_height()
	var c := fundo.darkened(0.55) if fundo.get_luminance() < 0.5 else fundo.lightened(0.6)
	var d := _borra(im, 3).get_data()
	for i in range(0, d.size(), 4):
		d[i] = int(c.r * 255); d[i + 1] = int(c.g * 255); d[i + 2] = int(c.b * 255); d[i + 3] = mini(200, int(d[i + 3] * 1.5))
	var r := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	r.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return r


static func _borra(im: Image, vezes: int) -> Image:
	var q := im.duplicate() as Image
	for i in vezes: q.shrink_x2()
	q.resize(im.get_width(), im.get_height(), Image.INTERPOLATE_CUBIC)
	return q


static func _simbolo(s: Svg, l: Dictionary, d: Dictionary, a: Color, b: Color, e: Color) -> void:
	match str(l.simbolo):
		"nenhum": pass
		"iniciais":
			var t := iniciais(d.nome)
			var w: float = Letras.forma(t, l.fonte, 1.0).w
			var k := minf(1.05, 1.0 / maxf(w, 0.1))
			s.pinta(Letras.caminho(t, l.fonte, k, Vector2(0, k * 0.36), 0.5), a)
		"sol_nascente":
			for i in 13:
				var dir := Vector2.from_angle(PI + i * PI / 12.0)
				s.traco(Svg.reta(PackedVector2Array([dir * 0.33, dir * 0.52]), false), a, 0.035)
			s.pinta("M-0.27 0A0.27 0.27 0 0 1 0.27 0Z", a)
			for i in 4: s.pinta(Svg.ret(-0.5 + i * 0.075, 0.07 + i * 0.11, 1.0 - i * 0.15, 0.045, 0.02), a if i % 2 == 0 else b)
		"bobina":
			var f := Svg.oval(Vector2.ZERO, 0.5, 0.5)
			for i in 5: f += " " + Svg.oval(Vector2.from_angle(-PI / 2 + i * TAU / 5) * 0.3, 0.13, 0.13)
			s.pinta(f + " " + Svg.oval(Vector2.ZERO, 0.055, 0.055), a, 'fill-rule="evenodd"')
		"norte":
			var p := PackedVector2Array()
			for i in 16: p.append(Vector2.from_angle(i * PI / 8 - PI / 2) * (0.55 if i % 4 == 0 else (0.3 if i % 2 == 0 else 0.11)))
			s.pinta(Svg.reta(p), a)
		"serra":
			s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.55, 0.34), Vector2(-0.08, -0.42), Vector2(0.38, 0.34)])), a)
			s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.05, 0.34), Vector2(0.24, -0.14), Vector2(0.56, 0.34)])), b)
			s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.08, -0.42), Vector2(-0.2, -0.22), Vector2(-0.1, -0.27), Vector2(-0.03, -0.18), Vector2(0.03, -0.25)])), e)
		var x: Motivos.desenha(s, x, a, b, e)


## Devolve [escala do símbolo, deslocamento, símbolo vazado].
static func _moldura(s: Svg, qual: String) -> Array:
	var a := Color.WHITE
	var b := Color(0.62, 0.62, 0.62)
	match qual:
		"circulo":
			s.traco(Svg.oval(Vector2.ZERO, 0.68, 0.68), a, 0.05)
			return [0.86, 0.0, false]
		"anel":
			s.traco(Svg.oval(Vector2.ZERO, 0.7, 0.7), a, 0.035)
			s.traco(Svg.oval(Vector2.ZERO, 0.6, 0.6), b, 0.016)
			return [0.78, 0.0, false]
		"cheio":
			s.pinta(Svg.oval(Vector2.ZERO, 0.7, 0.7), a)
			return [0.88, 0.0, true]
		"escudo":
			var d := Svg.curva(PackedVector2Array([Vector2(-0.6, -0.62), Vector2(-0.6, -0.62), Vector2(0, -0.7), Vector2(0.6, -0.62), Vector2(0.6, -0.62), Vector2(0.58, 0.1), Vector2(0.32, 0.5), Vector2(0, 0.74), Vector2(0, 0.74), Vector2(-0.32, 0.5), Vector2(-0.58, 0.1), Vector2(-0.6, -0.62)]), true)
			s.traco(d, a, 0.06)
			return [0.76, -0.06, false]
		"hexagono", "losango":
			var n := 6 if qual == "hexagono" else 4
			var p := PackedVector2Array()
			for i in n: p.append(Vector2.from_angle(-PI / 2 + i * TAU / n) * 0.73)
			s.traco(Svg.reta(p), a, 0.05, 'stroke-linejoin="round"')
			return [0.8 if n == 6 else 0.62, 0.0, false]
		"quadro":
			s.traco(Svg.ret(-0.64, -0.64, 1.28, 1.28, 0.16), a, 0.055)
			return [0.86, 0.0, false]
		"pelicula":
			var d := Svg.ret(-0.7, -0.62, 1.4, 1.24, 0.05) + " " + Svg.ret(-0.5, -0.5, 1.0, 1.0, 0.03)
			for l in [-0.65, 0.54]:
				for i in 6: d += " " + Svg.ret(l, -0.55 + i * 0.193, 0.11, 0.1, 0.02)
			s.pinta(d, a, 'fill-rule="evenodd"')
			return [0.78, 0.0, false]
		"louros":
			for l in [-1.0, 1.0]:
				for i in 9:
					var ang := deg_to_rad(82.0 - i * 17.5)
					var q := Vector2(cos(ang) * l, sin(ang)) * 0.62
					var t := Vector2(sin(ang) * l, -cos(ang))
					for lado in [-1.0, 1.0]:
						var n: Vector2 = Vector2(cos(ang) * l, sin(ang)) * lado
						s.pinta(Svg.curva(PackedVector2Array([q, q, q + t * 0.05 + n * 0.06, q + t * 0.16 + n * 0.075, q + t * 0.16 + n * 0.075, q + t * 0.09 + n * 0.015, q]), true), a if lado > 0 else b)
			return [0.72, -0.02, false]
		"raios":
			for i in 24: s.pinta(Svg.reta(PackedVector2Array([Vector2.from_angle(TAU * i / 24.0 - 0.05) * 0.54, Vector2.from_angle(TAU * i / 24.0) * (0.77 if i % 2 else 0.67), Vector2.from_angle(TAU * i / 24.0 + 0.05) * 0.54])), a if i % 2 else b)
			return [0.78, 0.0, false]
		"engrenagem":
			var p := PackedVector2Array()
			for i in 48: p.append(Vector2.from_angle(TAU * i / 48.0) * (0.75 if i % 2 else 0.68))
			s.pinta(Svg.reta(p) + " " + Svg.oval(Vector2.ZERO, 0.6, 0.6), a, 'fill-rule="evenodd"')
			s.traco(Svg.oval(Vector2.ZERO, 0.555, 0.555), b, 0.014)
			return [0.76, 0.0, false]
		"ingresso":
			var d := "M-0.74 -0.48H0.74V-0.13A0.13 0.13 0 0 0 0.74 0.13V0.48H-0.74V0.13A0.13 0.13 0 0 0 -0.74 -0.13Z"
			s.traco(d, a, 0.05, 'stroke-linejoin="round"')
			return [0.7, 0.0, false]
		"arco":
			s.traco("M-0.56 0.68V-0.08A0.56 0.56 0 0 1 0.56 -0.08V0.68Z", a, 0.05, 'stroke-linejoin="round"')
			s.traco("M-0.47 0.59V-0.08A0.47 0.47 0 0 1 0.47 -0.08V0.59Z", b, 0.016, 'stroke-linejoin="round"')
			return [0.7, 0.06, false]
		"lente":
			s.traco(Svg.oval(Vector2.ZERO, 0.69, 0.69), a, 0.07)
			for i in 40:
				var v := Vector2.from_angle(TAU * i / 40.0)
				s.traco(Svg.reta(PackedVector2Array([v * 0.61, v * (0.55 if i % 5 else 0.51)]), false), b, 0.012)
			return [0.74, 0.0, false]
		"claquete":
			s.traco(Svg.ret(-0.68, -0.34, 1.36, 1.02, 0.06), a, 0.05)
			for i in 5: s.pinta(Svg.reta(PackedVector2Array([Vector2(-0.68 + i * 0.28, -0.42), Vector2(-0.56 + i * 0.28, -0.66), Vector2(-0.42 + i * 0.28, -0.66), Vector2(-0.54 + i * 0.28, -0.42)])), a)
			return [0.7, 0.17, false]
	return [1.18, 0.0, false]


# ---------------------------------------------------------------- material

const METAIS := {"ouro": ["fff8df", "ffd45f", "9c5510", "ffcf52", "e09a26"], "prata": ["ffffff", "ccd5de", "56616d", "eaf0f5", "98a3ae"], "cobre": ["ffe6d4", "e08c58", "6f2e15", "f2a679", "b05228"],
	"cromo": ["ffffff", "7fb8ea", "16283c", "f3e2c8", "a48f78"], "rose": ["fff0ea", "f3b8a6", "8a4540", "f7cbbb", "d18f82"], "gelo": ["ffffff", "c8ecff", "5a9cc8", "e8f8ff", "9cd0f0"], "fogo": ["fffbd0", "ffd23c", "ff8a14", "f0400c", "8c1206"]}


static func _rampa(v: Array, t: float) -> Color:
	var x := clampf(t, 0.0, 0.9999) * (v.size() - 1)
	return v[int(x)].lerp(v[int(x) + 1], x - int(x))


## Recebe o desenho em tons de cinza (claro é a cor principal, escuro é o detalhe) e devolve pintado.
static func _material(im: Image, qual: String, c1: Color, c2: Color, fundo: Color, texto := false) -> Image:
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	if qual in ["bloco", "sombra"]: return _bloco(_tinta(im, c1, c2, fundo), qual, c1, c2, w, h)
	if qual == "liso": return _tinta(im, c1, c2, fundo)
	var nivel := 2 if h < 400 else 3
	var bx := _borra(im, nivel).get_data()
	var fr := im.get_data()
	var sai := PackedByteArray(); sai.resize(w * h * 4)
	var usado := im.get_used_rect()
	var topo := float(usado.position.y)
	var alto := maxf(1.0, usado.size.y)
	var ramp: Array = METAIS.get(qual, METAIS.prata).map(func(x): return Color(x))
	if texto and qual in METAIS:   # na letra, a faixa escura do metal fica mais clara para o nome não rachar ao meio
		ramp[2] = ramp[2].lerp(ramp[3], 0.5)
	var funda := 0.32 if texto else 0.6
	var brilho := _borra(im, nivel + 2).get_data() if qual == "neon" else PackedByteArray()
	var ruido := FastNoiseLite.new()
	ruido.seed = 7
	ruido.frequency = 0.09 if qual == "giz" else 0.018
	for y in h:
		var v := (y - topo) / alto
		for x in w:
			var i := (y * w + x) * 4
			var al := fr[i + 3] / 255.0
			if al <= 0.004 and qual != "neon": continue
			var tom := fr[i] / 255.0
			var x0 := i - 4 if x > 0 else i
			var x1 := i + 4 if x < w - 1 else i
			var y0 := i - w * 4 if y > 0 else i
			var y1 := i + w * 4 if y < h - 1 else i
			var nx := (bx[x0 + 3] - bx[x1 + 3]) / 255.0 * (6.0 if nivel == 2 else 10.0)
			var ny := (bx[y0 + 3] - bx[y1 + 3]) / 255.0 * (6.0 if nivel == 2 else 10.0)
			var luz := clampf(-nx * 0.55 - ny * 0.83, -1.0, 1.0)
			luz = -luz   # o gradiente aponta para dentro; a luz vem de cima, à esquerda
			var c: Color
			match qual:
				"neon":
					var hh := bx[i + 3] / 255.0
					var tubo := al * clampf(1.0 - maxf(0.0, hh - 0.72) * 4.6, 0.0, 1.0)
					var nu := clampf((tubo - 0.45) * 1.8, 0.0, 1.0)
					var cor := c1 if tom > 0.75 else c2
					c = cor.lerp(Color.WHITE, nu * 0.85)
					al = clampf(maxf(tubo * 1.25, brilho[i + 3] / 255.0 * 0.62), 0.0, 1.0)
				"vidro":
					c = c1.lerp(c2, 0.5 * (1.0 - tom)).lerp(Color.WHITE, clampf(luz * 1.2, 0.0, 1.0) * 0.9 + (0.28 if v < 0.48 else 0.0))
					al *= clampf(0.42 + absf(luz) * 0.9 + (0.14 if v < 0.48 else 0.0), 0.0, 1.0)
				"gravura":
					c = c1.lerp(fundo, 0.28).lerp(c2, 0.35 * (1.0 - tom))
					c = c.darkened(clampf(luz, 0.0, 1.0) * (0.45 if texto else 0.75)).lerp(Color.WHITE, clampf(-luz, 0.0, 1.0) * 0.6)
				"contorno":
					c = c1 if tom > 0.75 else c2
					al *= smoothstep(0.93, 0.8, bx[i + 3] / 255.0)
				"holograma":
					c = Color.from_hsv(fposmod(float(x) / w * 1.3 + v * 0.5 + nx * 0.35 + ny * 0.2, 1.0), 0.38, 1.0).lerp(Color.WHITE, clampf(luz, 0.0, 1.0) * 0.8).darkened(clampf(-luz, 0.0, 1.0) * 0.45 + 0.2 * (1.0 - tom))
				"giz":
					var z := ruido.get_noise_2d(x * 3.0, y * 3.0) + 0.55 * ruido.get_noise_2d(x * 9.0 + 40.0, y * 2.0)
					c = c1 if tom > 0.5 else c2
					al *= clampf(0.86 + z * 1.7, 0.12, 1.0)
				"fogo":
					var z := ruido.get_noise_2d(x * 1.6, y * 0.7 + 60.0)
					c = _rampa(ramp, clampf(v * 0.92 + z * 0.35, 0.0, 1.0)).lerp(Color(1, 0.98, 0.8), clampf(luz, 0.0, 1.0) * 0.8).darkened(clampf(-luz, 0.0, 1.0) * 0.5 + 0.3 * (1.0 - tom))
				_:
					var z := 0.04 * sin(x * 0.02 + v * 3.0)
					c = _rampa(ramp, clampf(v * 0.86 + 0.07 - ny * 0.22 + z, 0.0, 1.0))
					c = c.lerp(ramp[0], clampf(luz, 0.0, 1.0) * 0.85).darkened(clampf(-luz, 0.0, 1.0) * funda)
					c = c.darkened(0.55 * (1.0 - tom))
			sai[i] = int(clampf(c.r, 0, 1) * 255); sai[i + 1] = int(clampf(c.g, 0, 1) * 255); sai[i + 2] = int(clampf(c.b, 0, 1) * 255); sai[i + 3] = int(clampf(al, 0, 1) * 255)
	var r := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, sai)
	r.fix_alpha_edges()
	return r


## Cor lisa: claro vira a principal, meio-tom vira o destaque, escuro vira o fundo.
static func _tinta(im: Image, c1: Color, c2: Color, fundo: Color) -> Image:
	var d := im.get_data()
	var tab := []
	for t in 256:
		var x := t / 255.0
		var c := fundo.lerp(c2, smoothstep(0.05, 0.6, x)) if x < 0.6 else c2.lerp(c1, smoothstep(0.64, 0.98, x))
		tab.append([int(c.r * 255), int(c.g * 255), int(c.b * 255)])
	for i in range(0, d.size(), 4):
		if d[i + 3] == 0: continue
		var c: Array = tab[d[i]]
		d[i] = c[0]; d[i + 1] = c[1]; d[i + 2] = c[2]
	var r := Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)
	r.fix_alpha_edges()
	return r


static func _bloco(face: Image, qual: String, c1: Color, c2: Color, w: int, h: int) -> Image:
	var lado := face.duplicate() as Image
	var d := lado.get_data()
	var c := c2 if qual == "bloco" else Color(0, 0, 0)
	for i in range(0, d.size(), 4):
		d[i] = int(c.r * 255); d[i + 1] = int(c.g * 255); d[i + 2] = int(c.b * 255)
		if qual == "sombra": d[i + 3] = int(d[i + 3] * 0.5)
	lado = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	var sai := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var n := maxi(4, int(h * (0.055 if qual == "bloco" else 0.11)))
	if qual == "bloco":
		var escuro := lado.duplicate() as Image
		escuro.adjust_bcs(0.55, 1.0, 1.0)
		for i in range(n, 0, -1): sai.blend_rect(escuro if i > n * 0.55 else lado, Rect2i(0, 0, w, h), Vector2i(i * 2 / 3, i))
		sai.blend_rect(face, Rect2i(0, 0, w, h), Vector2i.ZERO)
	else:
		var massa := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		var cheio := face.duplicate() as Image
		cheio.adjust_bcs(0.0, 1.0, 1.0)
		for i in range(n, 0, -1): massa.blend_rect(cheio, Rect2i(0, 0, w, h), Vector2i(i, i))
		var q := massa.get_data()
		for y in h:
			for x in w:
				var i := (y * w + x) * 4 + 3
				q[i] = int(q[i] * 0.42)
		sai = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, q)
		sai.blend_rect(face, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return sai


# ---------------------------------------------------------------- cena

static func _ac(i: int, k: int) -> float:
	return float(absi(hash(i * 7919 + k * 104729)) % 10007) / 10007.0


## Tudo pronto para desenhar neste tamanho? Usado por quem grava ou fotografa.
static func pronto(d: Dictionary, larg: float) -> bool:
	var px := 512 if larg > 420 else 256
	var l := completo(d.logo)
	return (l.simbolo == "nenhum" or camada(d, "simbolo", px).get_width() > 8) and camada(d, "nome", px).get_width() > 8


static func desenha(c: Control, d: Dictionary, a: Rect2, t: float) -> void:
	var l := completo(d.logo)
	var cores := [Color(d.cores[0]), Color(d.cores[1]), Color(l.destaque)]
	_fundo(c, l.fundo, cores, a, t)
	var ef: Array = l.efeitos
	if "feixes" in ef: _feixes(c, cores, a, t)
	var px := 512 if a.size.x > 420 else 256
	var arr: String = l.arranjo
	if a.size.x < 96 and l.simbolo != "nenhum": arr = "simbolo"
	elif l.simbolo == "nenhum" and arr in ["acima", "abaixo", "lado", "simbolo", "gigante", "canto"]: arr = "nome"
	var tem_nome := arr != "simbolo"
	var tem_sim: bool = l.simbolo != "nenhum" and arr not in ["nome"]
	var o := a.get_center()
	var H := minf(a.size.y, a.size.x * 0.62)
	var prop := proporcao(d, l) if tem_nome else 1.0
	var tam: float = l.tam
	var rs := Rect2()   # símbolo
	var rn := Rect2()   # nome
	var lema := o.y + H * 0.4
	var lx := o.x
	var ancora := HORIZONTAL_ALIGNMENT_CENTER
	var nl := _linhas(d, l).size() if tem_nome else 1
	var caixa := func(centro: Vector2, alto: float, largo: float) -> Rect2:
		var x := minf(alto * prop, largo)
		return Rect2(centro - Vector2(x, x / prop) * 0.5, Vector2(x, x / prop))
	match arr:
		"nome", "linhas", "faixa":
			var alto := H * (0.34 if nl == 1 else 0.5) * tam
			var cy := o.y - H * 0.02
			if tem_sim:
				rs = Rect2(o - Vector2(H * 0.17, H * 0.47), Vector2.ONE * H * 0.34)
				cy = o.y + H * 0.08
				alto *= 0.85
			rn = caixa.call(Vector2(o.x, cy), alto, a.size.x * 0.84)
			lema = rn.end.y + H * 0.075
		"simbolo":
			rs = Rect2(o - Vector2.ONE * H * 0.42 * tam, Vector2.ONE * H * 0.84 * tam)
			lema = o.y + H * 0.46
		"lado", "canto":
			var k := (0.46 if arr == "lado" else 0.26) * tam
			var ls := H * k
			var ln := minf(ls * 0.62 * (1.0 if nl == 1 else 1.35) * prop, a.size.x * 0.86 - ls)
			var x := o.x - (ls + ln) * 0.5 if arr == "lado" else a.position.x + a.size.x * 0.05
			var y := o.y - H * 0.04 if arr == "lado" else a.end.y - a.size.y * 0.17
			rs = Rect2(x, y - ls * 0.5, ls, ls)
			rn = Rect2(x + ls * 0.98, y - ln / prop * 0.5, ln, ln / prop)
			lema = maxf(rn.end.y, y) + H * 0.055
			lx = rn.position.x + rn.size.y * 0.1
			ancora = HORIZONTAL_ALIGNMENT_LEFT
		"gigante":
			rs = Rect2(o - Vector2.ONE * H * 0.56, Vector2.ONE * H * 1.12)
			rn = caixa.call(o, H * (0.36 if nl == 1 else 0.52) * tam, a.size.x * 0.88)
			lema = rn.end.y + H * 0.07
		_:
			var cima := arr == "acima"
			var lado := H * 0.5 * tam
			var alto := H * (0.25 if nl == 1 else 0.4) * tam
			rs = Rect2(o.x - lado * 0.5, o.y - H * 0.46 if cima else o.y + H * 0.42 - lado, lado, lado)
			rn = caixa.call(Vector2(o.x, o.y + H * 0.19 if cima else o.y - H * 0.25), alto, a.size.x * 0.86)
			lema = rn.end.y + H * 0.06
	if tem_sim:
		var u := clampf(t / 1.35, 0.0, 1.0)
		var alfa := 0.22 if arr == "gigante" else 1.0
		if "reflexo" in ef and arr != "gigante": _reflexo(c, camada(d, "simbolo", px), rs, rn.end.y if tem_nome else rs.end.y, u)
		_poe(c, camada(d, "simbolo", px), rs, l.entrada, u, t, cores, alfa, 1)
		if "brilho" in ef and arr != "gigante": _brilho(c, camada(d, "simbolo", px), rs, (t - 1.7) / 0.8)
	if tem_nome:
		var u := clampf((t - 0.45) / 1.25, 0.0, 1.0)
		if arr == "faixa":
			var k := smoothstep(0.0, 1.0, clampf(t / 0.7, 0.0, 1.0))
			c.draw_rect(Rect2(o.x - a.size.x * 0.5 * k, rn.position.y - H * 0.015, a.size.x * k, rn.size.y + H * 0.03), Color(cores[2], 0.92))
		if arr == "linhas":
			for y in [rn.position.y - H * 0.02, rn.end.y + H * 0.02]:
				var k := smoothstep(0.2, 1.5, t) * rn.size.x * 0.5
				c.draw_line(Vector2(o.x - k, y), Vector2(o.x + k, y), cores[1], maxf(1.0, H * 0.006), true)
		if "reflexo" in ef: _reflexo(c, camada(d, "nome", px), rn, rn.end.y, u)
		_poe(c, camada(d, "nome", px), rn, l.entrada, u, t, cores, 1.0, 2)
		if "brilho" in ef: _brilho(c, camada(d, "nome", px), rn, (t - 1.9) / 0.9)
	var frase := str(d.get("lema", ""))
	if frase and a.size.x > 150:
		var f: Font = Ui.forte
		var fs := maxi(7, int(H * 0.05))
		var larg := a.size.x * 0.86
		var w := f.get_string_size(frase, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		fs = maxi(6, int(fs * minf(1.0, larg / maxf(w, 1.0))))
		var cor := Color(cores[1], smoothstep(1.5, 2.3, t) * 0.92)
		c.draw_string(f, Vector2(lx if ancora == HORIZONTAL_ALIGNMENT_LEFT else o.x - larg * 0.5, minf(lema + fs * 0.4, a.end.y - fs * 0.4)), frase, ancora, larg, fs, cor)
	for e in ef: _efeito(c, e, cores, a, t, rn if tem_nome else rs, rs if tem_sim else rn)


## Uma camada entrando. u vai de 0 a 1; em 1 a camada está parada no lugar.
static func _poe(c: Control, tx: Texture2D, r: Rect2, mov: String, u: float, t: float, cores: Array, alfa: float, k: int) -> void:
	if tx.get_width() < 8 or u <= 0.0: return
	var e := 1.0 - pow(1.0 - u, 3.0)
	var o := r.get_center()
	var tt := tx.get_size()
	if u >= 1.0:
		c.draw_texture_rect(tx, r, false, Color(1, 1, 1, alfa))
		return
	match mov:
		"nasce": c.draw_texture_rect(tx, Rect2(r.position + Vector2(0, r.size.y * 0.7 * (1.0 - e)), r.size), false, Color(1, 1, 1, alfa * e))
		"zoom", "chega":
			var x := lerpf(0.35, 1.0, 1.0 + 2.4 * pow(u - 1.0, 3.0) + 1.4 * pow(u - 1.0, 2.0)) if mov == "zoom" else lerpf(3.2, 1.0, e)
			c.draw_texture_rect(tx, Rect2(o - r.size * 0.5 * x, r.size * x), false, Color(1, 1, 1, alfa * smoothstep(0.0, 0.5, u)))
		"giro":
			c.draw_set_transform(o, (e - 1.0) * TAU * (1.0 if k == 1 else 0.06), Vector2.ONE * lerpf(0.5, 1.0, e))
			c.draw_texture_rect(tx, Rect2(-r.size * 0.5, r.size), false, Color(1, 1, 1, alfa * smoothstep(0.0, 0.4, u)))
			c.draw_set_transform(Vector2.ZERO)
		"moeda":
			var x := absf(cos((1.0 - e) * PI * (3.0 if k == 1 else 1.0))) if k == 1 or u < 1.0 else 1.0
			x = maxf(0.03, x)
			var s := lerpf(0.65, 1.0, x)
			c.draw_texture_rect(tx, Rect2(o.x - r.size.x * 0.5 * x, r.position.y, r.size.x * x, r.size.y), false, Color(s, s, s, alfa * smoothstep(0.0, 0.25, u)))
		"projecao":
			var fonte := Vector2(o.x, r.end.y + r.size.y * 3.0)
			var luz := e * (0.85 + 0.15 * sin(t * 47.0))
			c.draw_colored_polygon(PackedVector2Array([fonte, r.position, Vector2(r.end.x, r.position.y)]), Color(cores[1], 0.12 * sin(u * PI)))
			c.draw_texture_rect(tx, r, false, Color(1, 1, 1, alfa * luz))
		"letras":
			var n := 18
			for i in n:
				var q := clampf((u * 1.6 - float(i) / n * 0.6) / 1.0, 0.0, 1.0)
				q = 1.0 - pow(1.0 - q, 3.0)
				if q <= 0.0: continue
				c.draw_texture_rect_region(tx, Rect2(r.position.x + r.size.x * i / n, r.position.y - r.size.y * 0.5 * (1.0 - q), r.size.x / n + 0.5, r.size.y), Rect2(tt.x * i / n, 0, tt.x / n, tt.y), Color(1, 1, 1, alfa * q))
		"varre":
			var x := smoothstep(0.0, 1.0, u)
			c.draw_texture_rect_region(tx, Rect2(r.position, Vector2(r.size.x * x, r.size.y)), Rect2(0, 0, tt.x * x, tt.y), Color(1, 1, 1, alfa))
			for i in 8: c.draw_circle(Vector2(r.position.x + r.size.x * x, o.y + r.size.y * 0.22 * sin(u * 26.0)), r.size.y * (0.05 + i * 0.035), Color(cores[2].lightened(0.5), 0.12))
		"cortina":
			var x := maxf(0.01, e)
			c.draw_texture_rect_region(tx, Rect2(o.x - r.size.x * 0.5 * x, r.position.y, r.size.x * x, r.size.y), Rect2(tt.x * 0.5 * (1.0 - x), 0, tt.x * x, tt.y), Color(1, 1, 1, alfa))
		"persiana":
			var n := 9
			for i in n: c.draw_texture_rect_region(tx, Rect2(r.position.x + (1.0 - e) * r.size.x * (0.9 if i % 2 else -0.9), r.position.y + r.size.y * i / n, r.size.x, r.size.y / n + 0.5), Rect2(0, tt.y * i / n, tt.x, tt.y / n), Color(1, 1, 1, alfa * e))
		"pousa":
			var y := absf(cos(u * PI * 2.5)) * pow(1.0 - u, 1.6)
			c.draw_texture_rect(tx, Rect2(r.position - Vector2(0, y * r.size.y * 2.2), r.size), false, Color(1, 1, 1, alfa * smoothstep(0.0, 0.12, u)))
		"falha":
			var passo := int(t * 22.0)
			var f := pow(1.0 - u, 0.8)
			for i in 10:
				var x := (_ac(passo * 10 + i, k) - 0.5) * r.size.x * 0.3 * f
				var para := Rect2(r.position.x + x, r.position.y + r.size.y * i / 10.0, r.size.x, r.size.y / 10.0 + 0.5)
				var de := Rect2(0, tt.y * i / 10.0, tt.x, tt.y / 10.0)
				c.draw_texture_rect_region(tx, Rect2(para.position + Vector2(r.size.x * 0.02 * f, 0), para.size), de, Color(1, 0.1, 0.2, alfa * 0.5 * f))
				c.draw_texture_rect_region(tx, Rect2(para.position - Vector2(r.size.x * 0.02 * f, 0), para.size), de, Color(0.1, 0.9, 1, alfa * 0.5 * f))
				if _ac(passo * 3 + i, 5) < 0.35 + u: c.draw_texture_rect_region(tx, para, de, Color(1, 1, 1, alfa))
		"foco":
			var f := (1.0 - e) * r.size.y * 0.35
			for i in 12: c.draw_texture_rect(tx, Rect2(r.position + Vector2.from_angle(TAU * i / 12.0) * f, r.size), false, Color(1, 1, 1, alfa * lerpf(0.05, 0.16, e)))
			c.draw_texture_rect(tx, r, false, Color(1, 1, 1, alfa * e * e))
		_: c.draw_texture_rect(tx, r, false, Color(1, 1, 1, alfa * smoothstep(0.0, 1.0, u)))


static func _brilho(c: Control, tx: Texture2D, r: Rect2, p: float) -> void:
	if p <= 0.0 or p >= 1.0 or tx.get_width() < 8: return
	var tt := tx.get_size()
	var n := 40
	for i in n:
		var d := absf(float(i) / n - lerpf(-0.15, 1.15, p))
		if d > 0.12: continue
		c.draw_texture_rect_region(tx, Rect2(r.position.x + r.size.x * i / n, r.position.y, r.size.x / n + 0.5, r.size.y), Rect2(tt.x * i / n, 0, tt.x / n, tt.y), Color(3.2, 3.0, 2.6, 0.9 * (1.0 - d / 0.12)))


static func _reflexo(c: Control, tx: Texture2D, r: Rect2, chao: float, u: float) -> void:
	if tx.get_width() < 8: return
	var tt := tx.get_size()
	var n := 12
	var base := chao + (chao - r.end.y)
	for i in n:   # tiras de baixo para cima, cada vez mais apagadas
		var alto := r.size.y * 0.55 / n
		var k := 1.0 - float(i) / n
		var fonte := Rect2(0, tt.y * (1.0 - 0.55 * float(i + 1) / n), tt.x, tt.y * 0.55 / n)
		c.draw_texture_rect_region(tx, Rect2(r.position.x, base + i * alto - r.size.y * 0.09, r.size.x, alto + 0.5), fonte, Color(1, 1, 1, 0.26 * k * u))


# ---------------------------------------------------------------- fundos

static func _dg(c: Control, a: Rect2, cima: Color, baixo: Color) -> void:
	c.draw_polygon(PackedVector2Array([a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]), PackedColorArray([cima, cima, baixo, baixo]))


## Clarão redondo em leque, com a borda transparente. Um polígono só, sem degraus.
static func _clarao(c: Control, a: Rect2, o: Vector2, raio: float, cor: Color, achata := 1.0) -> void:
	var n := 40
	for i in n:
		var p := PackedVector2Array([o, o + Vector2.from_angle(TAU * i / n) * raio * Vector2(1, achata), o + Vector2.from_angle(TAU * (i + 1) / n) * raio * Vector2(1, achata)])
		for j in 3: p[j] = p[j].clamp(a.position, a.end)
		if absf((p[1] - p[0]).cross(p[2] - p[0])) < 0.5: continue
		c.draw_polygon(p, PackedColorArray([cor, Color(cor, 0), Color(cor, 0)]))


static func _fundo(c: Control, qual: String, k: Array, a: Rect2, t: float) -> void:
	var f: Color = k[0]
	var W := a.size.x
	var H := a.size.y
	var P := a.position
	c.draw_rect(a, f)
	match qual:
		"degrade": _dg(c, a, f.lightened(0.1), f.darkened(0.45))
		"holofote":
			_dg(c, a, f.darkened(0.3), f.darkened(0.6))
			_clarao(c, a, a.get_center() - Vector2(0, H * 0.06), H * 0.95, Color(f.lerp(k[2], 0.45).lightened(0.12), 0.85 * smoothstep(0.0, 0.8, t)))
		"estrelas":
			_dg(c, a, f.darkened(0.5), f.lightened(0.06))
			_clarao(c, a, P + Vector2(W * 0.72, H * 0.3), H * 0.8, Color(k[2], 0.16))
			for i in 110:
				var p := P + Vector2(fposmod(_ac(i, 1) + t * 0.004 * (1 + i % 3), 1.0) * W, _ac(i, 2) * H)
				c.draw_circle(p, H * (0.0012 + 0.0035 * pow(_ac(i, 3), 4.0)), Color(1, 1, 1, 0.35 + 0.6 * absf(sin(t * (1.0 + _ac(i, 4) * 2.0) + i))))
		"nuvens":
			_dg(c, a, f, f.lerp(k[2], 0.75).lightened(0.15))
			for i in 16:
				var x := fposmod(_ac(i, 1) + t * 0.012 * (1.0 + _ac(i, 2)), 1.2) - 0.1
				var y := 0.45 + 0.5 * _ac(i, 3)
				_clarao(c, a, P + Vector2(x * W, y * H), H * (0.16 + 0.2 * _ac(i, 4)), Color(k[2].lerp(Color.WHITE, 0.55 + 0.3 * (1.0 - y)), 0.34), 0.42)
		"cortina":
			var n := 22
			for i in n:
				var x := P.x + W * i / n
				var w := W / n
				var e := 0.5 + 0.5 * sin(t * 0.8 + i * 0.7)
				var c1 := f.lightened(0.16 + 0.05 * e)
				var c2 := f.darkened(0.62)
				c.draw_polygon(PackedVector2Array([Vector2(x, P.y), Vector2(x + w * 0.45, P.y), Vector2(x + w * 0.45, a.end.y), Vector2(x, a.end.y)]), PackedColorArray([c2, c1, c1.darkened(0.45), c2]))
				c.draw_polygon(PackedVector2Array([Vector2(x + w * 0.45, P.y), Vector2(x + w, P.y), Vector2(x + w, a.end.y), Vector2(x + w * 0.45, a.end.y)]), PackedColorArray([c1, c2, c2, c1.darkened(0.45)]))
			_clarao(c, a, a.get_center(), H * 0.85, Color(k[2], 0.22))
			_dg(c, Rect2(P, Vector2(W, H * 0.14)), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
		"cidade":
			_dg(c, a, f.darkened(0.45), f.lerp(k[2], 0.3))
			_clarao(c, a, P + Vector2(W * 0.5, H * 0.95), H * 0.9, Color(k[2], 0.28), 0.5)
			for camada_ in 2:
				var x := 0.0
				var i := camada_ * 50
				while x < 1.0:
					var w := 0.035 + 0.045 * _ac(i, 1)
					var h := (0.14 + 0.24 * _ac(i, 2)) * (1.25 if camada_ == 0 else 0.8)
					var r := Rect2(P.x + x * W, a.end.y - h * H, minf(w * W, W * (1.0 - x)), h * H)
					var pr := f.darkened(0.35 if camada_ == 0 else 0.7)
					c.draw_rect(r, pr)
					var jw := maxf(2.0, W * 0.006)
					for jy in int(r.size.y / (jw * 2.4)):
						for jx in int(r.size.x / (jw * 1.9)):
							if _ac(i * 40 + jy * 9 + jx, 3 + int(t * 0.4 + jx * 0.3) % 2) < 0.4: c.draw_rect(Rect2(r.position + Vector2(jw * (0.5 + jx * 1.9), jw * (1.0 + jy * 2.4)), Vector2(jw, jw * 1.2)), Color(k[2].lightened(0.3), 0.55 if camada_ else 0.3))
					x += w
					i += 1
		"grade":
			var hz := P.y + H * 0.62
			_dg(c, Rect2(P, Vector2(W, H * 0.62)), f.darkened(0.4), f.lerp(k[1], 0.35))
			var o := Vector2(P.x + W * 0.5, hz - H * 0.1)
			var r := H * 0.3
			var n := clampi(int(r * 1.2), 40, 220)
			for i in n:
				var y := -r + 2 * r * i / n
				if o.y + y > hz or (y > 0.0 and fposmod(y / r * 7.0, 1.0) < 0.3): continue
				var x := sqrt(maxf(0.0, r * r - y * y))
				c.draw_rect(Rect2(o.x - x, o.y + y, x * 2, 2 * r / n + 0.2), Color(k[2].lerp(k[1], float(i) / n), 0.62))
			c.draw_rect(Rect2(P.x, hz, W, H * 0.38), f.darkened(0.55))
			for i in 19: c.draw_line(Vector2(P.x + W * 0.5 + (i - 9) * W * 0.022, hz), Vector2(clampf(P.x + W * 0.5 + (i - 9) * W * 0.19, P.x, a.end.x), a.end.y if absf((i - 9) * 0.19) <= 0.5 else hz + H * 0.38 * (0.5 - absf(i - 9) * 0.022) / (absf(i - 9) * 0.168)), Color(k[1], 0.55), maxf(1.0, H * 0.003), true)
			for i in 9:
				var y := pow((i + fposmod(t * 0.7, 1.0)) / 9.0, 2.2)
				c.draw_line(Vector2(P.x, hz + H * 0.38 * y), Vector2(a.end.x, hz + H * 0.38 * y), Color(k[1], 0.2 + 0.5 * y), maxf(1.0, H * 0.003), true)
		"mar":
			var hz := P.y + H * 0.66
			_dg(c, Rect2(P, Vector2(W, H * 0.66)), f.darkened(0.45), f.lerp(k[2], 0.4))
			var lua := P + Vector2(W * 0.5, H * 0.3)
			_clarao(c, a, lua, H * 0.7, Color(k[1], 0.3))
			c.draw_circle(lua, H * 0.24, Color(k[1].lerp(k[2], 0.25), 0.26), true, -1, true)
			_dg(c, Rect2(P.x, hz, W, H * 0.34), f.lerp(k[2], 0.28), f.darkened(0.6))
			for i in 60:
				var y := pow(_ac(i, 1), 1.6)
				var x := (_ac(i, 2) - 0.5) * (0.24 + y * 0.5) + 0.012 * sin(t * 1.4 + i)
				var w := W * (0.012 + 0.05 * y) * (0.5 + _ac(i, 3))
				c.draw_line(Vector2(P.x + W * (0.5 + x) - w, hz + H * 0.33 * y + 2), Vector2(P.x + W * (0.5 + x) + w, hz + H * 0.33 * y + 2), Color(k[1], 0.12 + 0.3 * absf(sin(t * 1.5 + i * 2.1))), maxf(1.0, H * 0.004 * (0.5 + y)))
		"serra":
			_dg(c, a, f.lerp(k[2], 0.25), f.lerp(k[2], 0.8).lightened(0.12))
			_clarao(c, a, P + Vector2(W * 0.5, H * 0.62), H * 0.7, Color(k[1], 0.55))
			for m in 3:
				var p := PackedVector2Array([Vector2(P.x, a.end.y)])
				for i in 13: p.append(Vector2(P.x + W * i / 12.0, P.y + H * (0.6 + 0.13 * m - (0.15 - 0.02 * m) * _ac(i, m + 1))))
				p.append(a.end)
				c.draw_colored_polygon(p, f.lerp(k[2], 0.42 - 0.2 * m).darkened(0.12 + 0.2 * m))
		"raios":
			var o := a.get_center()
			var n := 18
			for i in n:
				var a0 := TAU * i / n + t * 0.08
				var p := PackedVector2Array([o, _borda(a, o, a0), _borda(a, o, a0 + PI / n)])
				if absf((p[1] - p[0]).cross(p[2] - p[0])) > 1.0: c.draw_colored_polygon(p, Color(k[1] if f.get_luminance() < 0.5 else k[2], 0.16))
			_clarao(c, a, o, H * 0.6, Color(f.lightened(0.4), 0.5))
		"papel":
			for i in 90:
				var p := P + Vector2(_ac(i, 1) * W, _ac(i, 2) * H)
				c.draw_line(p, p + Vector2.from_angle(_ac(i, 3) * TAU) * H * 0.03, Color(k[1], 0.05), 1.0)
			for i in 5: _clarao(c, a, P + Vector2(_ac(i, 5) * W, _ac(i, 6) * H), H * (0.2 + 0.2 * _ac(i, 7)), Color(k[2], 0.07))
			var m := H * 0.05
			c.draw_rect(Rect2(P + Vector2(m, m), a.size - Vector2(m, m) * 2), Color(k[1], 0.45), false, maxf(1.0, H * 0.004))
			c.draw_rect(Rect2(P + Vector2(m, m) * 1.25, a.size - Vector2(m, m) * 2.5), Color(k[1], 0.25), false, 1.0)
		"pelicula":
			_clarao(c, a, a.get_center(), H, Color(f.lightened(0.3), 0.6))
			for i in 4: c.draw_line(Vector2(P.x + W * _ac(i + int(t * 7.0) * 4, 1), P.y), Vector2(P.x + W * _ac(i + int(t * 7.0) * 4, 1), a.end.y), Color(k[1], 0.12), 1.0)
			var fh := H * 0.085
			for y in [P.y, a.end.y - fh]:
				c.draw_rect(Rect2(P.x, y, W, fh), Color(0.03, 0.03, 0.04))
				var n := 22
				for i in n: c.draw_rect(Rect2(P.x + W * i / n + W * 0.012, y + fh * 0.25, W / n * 0.48, fh * 0.5), Color(k[1], 0.75))
		"aurora":
			_dg(c, a, f.darkened(0.4), f)
			for i in 4:
				var cor: Color = k[2] if i % 2 == 0 else k[1]
				var ant := Vector2.ZERO
				for x in 25:
					var y := H * (0.3 + 0.1 * i + 0.12 * sin(x * 0.35 + i * 1.7 + t * 0.6) + 0.05 * sin(x * 0.9 - t))
					var p := P + Vector2(W * x / 24.0, y)
					if x: c.draw_polygon(PackedVector2Array([Vector2(ant.x, maxf(P.y, ant.y - H * 0.3)), Vector2(p.x, maxf(P.y, p.y - H * 0.3)), p, ant]), PackedColorArray([Color(cor, 0), Color(cor, 0), Color(cor, 0.2), Color(cor, 0.2)]))
					ant = p
		"bokeh":
			_dg(c, a, f.darkened(0.35), f.lightened(0.05))
			for i in 26:
				var p := P + Vector2(_ac(i, 1) * W, fposmod(_ac(i, 2) - t * 0.012 * (1 + i % 3), 1.0) * H)
				var r := H * (0.025 + 0.085 * _ac(i, 3))
				p = p.clamp(P + Vector2(r, r), a.end - Vector2(r, r))
				var cor := Color(k[2 if i % 3 else 1], 0.08 + 0.14 * absf(sin(t * 0.7 + i)))
				c.draw_circle(p, r, cor, true, -1, true)
				c.draw_arc(p, r, 0, TAU, 28, Color(cor, cor.a * 1.3), 1.0, true)


## Ponto em que um raio saindo de o encontra a borda do quadro.
static func _borda(a: Rect2, o: Vector2, ang: float) -> Vector2:
	var v := Vector2.from_angle(ang)
	var kx := INF if absf(v.x) < 0.0001 else ((a.end.x if v.x > 0 else a.position.x) - o.x) / v.x
	var ky := INF if absf(v.y) < 0.0001 else ((a.end.y if v.y > 0 else a.position.y) - o.y) / v.y
	return o + v * minf(kx, ky)


# ---------------------------------------------------------------- efeitos

static func _feixes(c: Control, k: Array, a: Rect2, t: float) -> void:
	var u := smoothstep(0.0, 1.0, t)
	for i in 4:
		var o := Vector2(a.position.x + a.size.x * [0.08, 0.36, 0.64, 0.92][i], a.end.y)
		var g := -PI / 2 + 0.5 * sin(t * 0.6 + i * 1.9)
		var alvo := _borda(a, o - Vector2(0, 1), g)
		var alvo2 := _borda(a, o - Vector2(0, 1), g + 0.16)
		if absf((alvo - o).cross(alvo2 - o)) < 1.0: continue
		c.draw_polygon(PackedVector2Array([o, alvo, alvo2]), PackedColorArray([Color(k[1], 0.34 * u), Color(k[1], 0.02), Color(k[1], 0.02)]))


static func _efeito(c: Control, e: String, k: Array, a: Rect2, t: float, r: Rect2, rs: Rect2) -> void:
	var H := a.size.y
	var W := a.size.x
	var P := a.position
	var dentro := func(p: Vector2) -> bool: return a.has_point(p)
	match e:
		"faiscas":
			for i in 46:
				var ini := 0.5 + _ac(i, 1) * 1.6
				var x := t - ini
				if x < 0.0 or x > 1.0: continue
				var o := Vector2(lerpf(r.position.x, r.end.x, _ac(i, 2)), r.end.y)
				var p := o + Vector2((_ac(i, 3) - 0.5) * W * 0.35 * x, -H * (0.4 + 0.5 * _ac(i, 4)) * x + H * 0.75 * x * x)
				if dentro.call(p): c.draw_line(p, (p - Vector2((_ac(i, 3) - 0.5) * W * 0.02, -H * 0.02 * (1.0 - 2.5 * x))).clamp(P, a.end), Color(k[2].lightened(0.4), 1.0 - x), maxf(1.0, H * 0.006), true)
		"estrelas":
			for i in 9:
				var x := sin(t * 2.4 + i * 1.7)
				if x < 0.3 or t < 1.2: continue
				var p := Vector2(lerpf(r.position.x, r.end.x, _ac(i, 1)), lerpf(rs.position.y, r.end.y, _ac(i, 2)))
				var z := H * 0.05 * (x - 0.3)
				for v in [Vector2(z, 0), Vector2(0, z), Vector2(z, z) * 0.4, Vector2(z, -z) * 0.4]: c.draw_line(p - v, p + v, Color(1, 1, 1, 0.9 * (x - 0.3)), maxf(1.0, H * 0.004), true)
		"poeira", "neve", "brasas", "chuva":
			for i in {"poeira": 60, "neve": 110, "brasas": 60, "chuva": 90}[e]:
				var v: float = {"poeira": 0.015, "neve": 0.16, "brasas": -0.22, "chuva": 0.4}[e] * (0.5 + _ac(i, 4))
				var p := P + Vector2(fposmod(_ac(i, 1) + 0.02 * sin(t * 1.3 + i), 1.0) * W, fposmod(_ac(i, 2) + t * v, 1.0) * H)
				var z := H * (0.002 + 0.005 * _ac(i, 3))
				var some := smoothstep(0.0, 0.8, t)
				match e:
					"neve": c.draw_circle(p, z * 1.2, Color(1, 1, 1, 0.75 * some))
					"poeira": c.draw_circle(p, z * 0.8, Color(k[1], 0.35 * absf(sin(t + i)) * some))
					"brasas": c.draw_circle(p, z, Color(k[2].lerp(Color("ffe08a"), _ac(i, 5)), (p.y - P.y) / H * 0.9 * some))
					"chuva": c.draw_rect(Rect2(p, Vector2(z * 1.6, z * 1.6 * absf(sin(t * 5.0 + i)) + 0.6)).intersection(a), Color(Color("ffd76a").lerp(Color("fff6d0"), _ac(i, 5)), 0.85 * some))
		"confete":
			if t < 1.0: return
			for i in 80:
				var x := t - 1.0
				var p := Vector2(P.x + _ac(i, 1) * W + sin(x * 3.0 + i) * H * 0.02, P.y + H * (-0.2 * _ac(i, 2) + x * (0.25 + 0.4 * _ac(i, 3))))
				if not dentro.call(p): continue
				c.draw_rect(Rect2(p, Vector2(H * 0.014, H * 0.009 * (0.3 + absf(cos(x * 6.0 + i))))).intersection(a), Color.from_hsv(_ac(i, 5), 0.7, 1.0))
		"fumaca":
			for i in 14: _clarao(c, a, P + Vector2(fposmod(_ac(i, 1) + t * 0.03 * (0.5 + _ac(i, 2)), 1.3) * W - W * 0.15, H * (0.86 + 0.1 * sin(t * 0.5 + i))), H * (0.24 + 0.16 * _ac(i, 3)), Color(k[1], 0.1 * smoothstep(0.0, 1.0, t)), 0.6)
		"relampago":
			var x := fposmod(t, 9.0)
			var f := maxf(exp(-pow((x - 0.42) * 14.0, 2.0)), 0.7 * exp(-pow((x - 0.62) * 18.0, 2.0)))
			if f > 0.02:
				c.draw_rect(a, Color(0.85, 0.9, 1.0, 0.6 * f))
				var p := Vector2(P.x + W * 0.78, P.y)
				for i in 8:
					var q := p + Vector2((_ac(i, 1) - 0.55) * W * 0.08, H * 0.09)
					c.draw_line(p, q, Color(1, 1, 1, f), H * 0.008, true)
					p = q
		"flare":
			var u := clampf((t - 0.9) / 1.6, 0.0, 1.0)
			var f := sin(u * PI)
			if f > 0.01:
				var p := Vector2(lerpf(r.position.x, r.end.x, u), r.position.y + r.size.y * 0.35)
				_clarao(c, a, p, H * 0.3 * f, Color(k[2].lightened(0.6), 0.9 * f))
				_clarao(c, a, p, W * 0.5 * f, Color(k[2].lightened(0.4), 0.55 * f), 0.025)
				for i in 4: c.draw_circle((a.get_center() * 2.0 - p).lerp(p, i * 0.28).clamp(P + Vector2.ONE * H * 0.06, a.end - Vector2.ONE * H * 0.06), H * (0.02 + 0.012 * i), Color(k[1 + i % 2], 0.13 * f), true, -1, true)
		"riscos":
			var q := int(t * 12.0)
			for i in 3: if _ac(q + i, 1) < 0.6: c.draw_line(Vector2(P.x + W * _ac(q * 3 + i, 2), P.y), Vector2(P.x + W * _ac(q * 3 + i, 2), a.end.y), Color(k[1], 0.22), 1.0)
			for i in 6: c.draw_circle(P + Vector2(W * _ac(q * 5 + i, 3), H * _ac(q * 5 + i, 4)), H * 0.004 * (1.0 + 2.0 * _ac(q + i, 5)), Color(k[1], 0.35))
		"anel":
			var u := clampf((t - 1.1) / 1.1, 0.0, 1.0)
			if u > 0.0 and u < 1.0:
				var o := rs.get_center()
				var raio := minf(H * 0.08 + H * 0.9 * u, H * 0.98)
				for i in 48:
					var p := o + Vector2.from_angle(TAU * i / 48.0) * raio
					var p2 := o + Vector2.from_angle(TAU * (i + 1) / 48.0) * raio
					if dentro.call(p) and dentro.call(p2): c.draw_line(p, p2, Color(k[2].lightened(0.3), 0.8 * (1.0 - u)), H * 0.014 * (1.0 - u) + 1.0, true)
