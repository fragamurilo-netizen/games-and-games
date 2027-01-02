class_name LogoDesign
extends RefCounted
## A ficha do logo que o jogador monta para uma academia, para a organização dele ou para uma liga. Quem desenha é a
## LogoArt. Sem cores próprias o logo veste as cores da casa e acompanha quando elas mudam; sem nome escrito, usa o
## nome dela. A equipe guarda a ficha em `Team.logo_art`, só com o que foi mudado.

const Spec := preload("res://scripts/workshop/design_spec.gd")
const MAX_LAYERS := 8
## A casa de amostra da Oficina, quando o logo não é de ninguém ainda.
const SAMPLE := {"nome": "Vila Forte", "sigla": "VF", "cidade": "São Paulo", "c1": Color("#16171b"), "c2": Color("#d8b25a")}
const INKS := ["fundo", "fundo2", "cor_borda", "cor_simbolo", "cor_faixa", "cor_letra", "cor_contorno"]

## Quem o editor aberto está vestindo, e a ficha da vez: as miniaturas mostram o próprio logo com cada opção.
static var house := SAMPLE
static var now := {}

static var _sheet: Array = []
static var _kinds := {}


static func fields() -> Array:
	if not _sheet.is_empty():
		return _sheet
	var own := func(f: Dictionary) -> Dictionary: return Spec.when(f, "cores", ["proprias"])
	var framed := func(f: Dictionary) -> Dictionary: return Spec.seen(f, func(d: Dictionary) -> bool: return d.get("moldura") != "nenhuma")
	var bordered := func(f: Dictionary) -> Dictionary: return Spec.seen(f, func(d: Dictionary) -> bool: return d.get("moldura") != "nenhuma" and d.get("borda") != "sem")
	var marked := func(f: Dictionary) -> Dictionary: return Spec.seen(f, func(d: Dictionary) -> bool: return String(d.get("simbolo")) != "" or String(d.get("figura")) != "")
	var drawn := func(f: Dictionary) -> Dictionary: return Spec.seen(f, func(d: Dictionary) -> bool: return String(d.get("simbolo")) != "" and String(d.get("figura")) == "")
	var named := func(f: Dictionary) -> Dictionary: return Spec.seen(f, func(d: Dictionary) -> bool: return d.get("montagem") != "simbolo")
	_sheet = [
		# Sempre escrita: a ficha de um logo montado nunca fica vazia, que é como a equipe diz que usa o logo de sempre.
		Spec.always(_mine(Spec.pick("montagem", "Montagem", LogoArt.LAYOUTS, "faixa", "Montagem"), true)),
		Spec.words("nome", "Nome no logo", 26, "Montagem", "Vazio, sai o nome da casa."),
		Spec.words("sigla", "Sigla no logo", 5, "Montagem", "Vazio, sai a sigla da casa. Aparece na sigla grande e, sem símbolo, nos tamanhos pequenos."),
		named.call(Spec.pick("segunda", "Segunda linha", [["nada", "Sem"], ["cidade", "Cidade"], ["propria", "Escrever"]], "nada", "Montagem")),
		Spec.when(Spec.words("linha2", "Texto da segunda linha", 30, "Montagem"), "segunda", ["propria"]),
		_mine(Spec.pick("acabamento", "Acabamento", LogoArt.FINISHES, "volume", "Montagem"), true),

		_symbol("simbolo", "lobo", "Símbolo"),
		drawn.call(_mine(Spec.pick("estilo", "Estilo", [["cores", "Com volume"], ["contorno", "Com contorno"], ["chapado", "Chapado"]], "cores", "Símbolo"), true)),
		Spec.image("figura", "Imagem no lugar do símbolo", "Símbolo"),
		Spec.seen(Spec.pick("figura_fundo", "Fundo da imagem", [["manter", "Manter"], ["tirar", "Tirar o liso"]], "manter", "Símbolo"), func(d: Dictionary) -> bool: return String(d.get("figura")) != ""),
		marked.call(Spec.measured(Spec.num("tam_simbolo", "Tamanho", 0.4, 1.9, 1.0, "Símbolo"), "%", 100.0)),
		marked.call(Spec.num("sx", "Para os lados", -45.0, 45.0, 0.0, "Símbolo")),
		marked.call(Spec.num("sy", "Para cima e para baixo", -45.0, 45.0, 0.0, "Símbolo")),
		marked.call(Spec.measured(Spec.num("giro", "Giro", -180.0, 180.0, 0.0, "Símbolo"), "°")),
		marked.call(Spec.flag("espelhado", "Espelhar", false, "Símbolo")),

		_mine(Spec.pick("moldura", "Formato", LogoArt.FRAMES.keys().map(func(k: String) -> Array: return [k, LogoArt.FRAMES[k][0]]), "escudo", "Moldura"), true),
		framed.call(_mine(Spec.pick("borda", "Borda", LogoArt.BORDERS, "simples", "Moldura"), true)),
		bordered.call(Spec.num("larg_borda", "Largura da borda", 0.0, 1.0, 0.35, "Moldura")),
		framed.call(Spec.num("contorno", "Contorno de fora", 0.0, 1.0, 0.45, "Moldura")),
		framed.call(_mine(Spec.pick("campo", "Divisão do fundo", LogoArt.FIELDS, "liso", "Moldura"), true)),
		framed.call(_mine(Spec.pick("estampa", "Estampa do fundo", [["nenhuma", "Nenhuma"]] + KitArt.MESHES, "nenhuma", "Moldura"), true)),
		_printed(Spec.num("tam_estampa", "Tamanho da estampa", 0.0, 1.0, 0.4, "Moldura")),
		_printed(Spec.num("forca", "Força da estampa", 0.1, 1.0, 0.7, "Moldura")),

		_mine(Spec.pick("letra", "Letra", KitArt.FACES.keys().map(func(k: String) -> Array: return [k, KitArt.FACES[k][0]]), "cartaz", "Letras"), true),
		named.call(Spec.pick("letra2", "Letra da segunda linha", KitArt.FACES.keys().map(func(k: String) -> Array: return [k, KitArt.FACES[k][0]]), "estreita", "Letras")),
		_mine(Spec.pick("efeito", "Efeito", LogoArt.LETTER_FX, "liso", "Letras"), true),
		Spec.measured(Spec.num("tam_nome", "Tamanho", 0.5, 1.6, 1.0, "Letras"), "%", 100.0),
		Spec.num("ny", "Para cima e para baixo", -40.0, 40.0, 0.0, "Letras"),
		Spec.num("espaco", "Espaço entre letras", -0.06, 0.4, 0.02, "Letras"),
		Spec.measured(Spec.num("inclina", "Inclinar", -25.0, 25.0, 0.0, "Letras"), "°"),
		Spec.seen(_mine(Spec.pick("fita", "Faixa do nome", LogoArt.RIBBONS, "dobrada", "Letras"), true), _taped),

		Spec.pick("cores", "Cores", [["casa", "Da casa"], ["proprias", "Próprias"]], "casa", "Cores"),
		Spec.when(Spec.flag("trocadas", "Trocar as duas cores", false, "Cores"), "cores", ["casa"]),
		own.call(Spec.tint("fundo", "Fundo", "#16171b", "Cores")),
		own.call(Spec.tint("fundo2", "Segunda do fundo", "#2c2e36", "Cores")),
		own.call(Spec.tint("cor_borda", "Borda", "#d8b25a", "Cores")),
		own.call(Spec.tint("cor_simbolo", "Símbolo", "#f1f0ec", "Cores")),
		own.call(Spec.tint("cor_faixa", "Cor da faixa", "#d8b25a", "Cores")),
		own.call(Spec.tint("cor_letra", "Letras", "#16171b", "Cores")),
		own.call(Spec.tint("cor_contorno", "Contorno", "#101014", "Cores")),

		Spec.some("enfeites", "Enfeites", LogoArt.EXTRAS, [], 0, "Enfeites"),
		Spec.seen(Spec.measured(Spec.num("estrelas", "Quantas estrelas", 1.0, 7.0, 3.0, "Enfeites", "", 1.0)), func(d: Dictionary) -> bool: return "estrelas" in d.get("enfeites", [])),
		Spec.items("camadas", "Camada", MAX_LAYERS, KINDS.map(func(k: Array) -> Array: return [{"tipo": k[0]}, k[1]]), layer_fields, layer_name, "Enfeites"),
	]
	return _sheet


static func _taped(d: Dictionary) -> bool:
	return d.get("montagem") == "faixa" or d.get("montagem") == "letreiro" and d.get("moldura") != "nenhuma"


static func _printed(f: Dictionary) -> Dictionary:
	return Spec.seen(f, func(d: Dictionary) -> bool: return d.get("estampa") != "nenhuma" and d.get("moldura") != "nenhuma")


## A grade mostra o próprio logo com cada opção.
static func _mine(f: Dictionary, names := false) -> Dictionary:
	f["mini"] = _with.bind(f.k)
	f["nomes"] = names
	f["largo"] = true
	return f


static func _with(v: Variant, k: String) -> Texture2D:
	return LogoArt.texture(now.merged({k: v}, true), house, 128)


static func _symbol(k: String, start: String, group := "") -> Dictionary:
	var f := Spec.pick(k, "Símbolo", ([["", "Sem símbolo", "Formas"]] if group != "" else []) + LogoSymbols.options(), start, group)
	f["mini"] = symbol_tile
	f["colorido"] = true
	return f


static var _tiles := {}


static func symbol_tile(k: String) -> Texture2D:
	if k == "":
		return UIKit.icon("close")
	if not _tiles.has(k):
		var pal := GymLogo.palette(Color("#2a2c33"), Color("#efe9dc"))
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="-54 -54 108 108"><defs><linearGradient id="gls" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.2"/><stop offset="1" stop-color="#000000" stop-opacity="0.15"/></linearGradient></defs>%s</svg>' % LogoSymbols.svg(k, "cores", 96.0, pal, "#2a2c33", "#101014", "t").replace("url(#glst)", "url(#gls)"))
		_tiles[k] = ImageTexture.create_from_image(img)
	return _tiles[k]


# --- Camadas -----------------------------------------------------------------------------------

const KINDS := [["texto", "Texto"], ["simbolo", "Símbolo"], ["bandeira", "Bandeira"], ["imagem", "Imagem"]]


static func layer_fields(l: Dictionary) -> Array:
	var kind: Variant = l.get("tipo")
	if not kind is String:
		return []
	if _kinds.has(kind):
		return _kinds[kind]
	var ink := Spec.tint("cor", "Cor", "#f1f0ec")
	var ink2 := Spec.tint("cor2", "Segunda cor", "#101014")
	var edge := Spec.num("borda", "Contorno", 0.0, 1.0, 0.0)
	var out := []
	var size_ := 0.5
	match kind:
		"texto":
			size_ = 0.2
			out = [Spec.words("txt", "Texto", 24, "", "Vazio, sai a sigla da casa."), Spec.pick("letra", "Letra", KitArt.FACES.keys().map(func(k: String) -> Array: return [k, KitArt.FACES[k][0]]), "cartaz").merged({"mini": ShortsDesign.tile.bind("letra")}), ink,
				Spec.num("espaco", "Espaço entre letras", -0.15, 0.6, 0.0), Spec.measured(Spec.num("inclina", "Inclinar", -30.0, 30.0, 0.0), "°"), Spec.num("arco", "Curvar", -160.0, 160.0, 0.0), edge, ink2]
		"simbolo":
			out = [_symbol("simbolo", "f:estrela"), Spec.pick("estilo", "Estilo", [["cores", "Com volume"], ["contorno", "Com contorno"], ["chapado", "Chapado"]], "contorno"), ink, ink2]
		"bandeira":
			size_ = 0.3
			out = [Spec.pick("pais", "País", ShortsDesign._nations().filter(func(n: Array) -> bool: return n[0] != ""), "BRA").merged({"mini": ShortsDesign.tile.bind("pais"), "nomes": true}),
				Spec.pick("recorte", "Recorte", [["inteira", "Inteira"], ["circulo", "Círculo"], ["escudo", "Escudo"], ["rasgada", "Rasgada"]], "inteira"), edge, ink2]
		"imagem":
			out = [Spec.image("img", "Imagem"), Spec.pick("fundo", "Fundo da imagem", [["manter", "Manter"], ["tirar", "Tirar o liso"]], "manter")]
		_:
			return []
	var type := Spec.pick("tipo", "Tipo", [[kind, kind]], kind)
	type["fixo"] = true
	out.push_front(type)
	out.append_array([Spec.measured(Spec.num("x", "Para os lados", 0.0, 100.0, 50.0)), Spec.measured(Spec.num("y", "De cima para baixo", 0.0, 100.0, 30.0)),
		Spec.measured(Spec.num("tam", "Tamanho", 0.06, 2.0, size_), "%", 100.0), Spec.num("larg", "Largura", 0.3, 2.5, 1.0), Spec.measured(Spec.num("giro", "Giro", -180.0, 180.0, 0.0), "°"),
		Spec.num("alfa", "Opacidade", 0.05, 1.0, 1.0), Spec.flag("oculta", "Esconder", false)])
	_kinds[kind] = out
	return out


static func layer_name(l: Dictionary) -> String:
	match String(l.tipo):
		"texto":
			return "“%s”" % l.txt if String(l.txt) != "" else I18n.t("Sigla")
		"simbolo":
			return Spec.shown(Spec.field(layer_fields(l), "simbolo"), l.simbolo)
		"bandeira":
			return Spec.shown(Spec.field(layer_fields(l), "pais"), l.pais)
	return I18n.t("Imagem")


# --- Ficha -------------------------------------------------------------------------------------

static func clean(raw: Variant) -> Dictionary:
	var out := Spec.trim(fields(), raw)
	return out if out.is_empty() or out.has("montagem") else out.merged({"montagem": "faixa"})


static func full(raw: Variant) -> Dictionary:
	return Spec.full(fields(), raw)


## Passou às cores próprias: elas começam nas da casa.
static func settle(d: Dictionary, k := "") -> void:
	if k == "cores" and d.cores == "proprias" and INKS.all(func(c: String) -> bool: return d[c] == Spec.field(fields(), c).ini):
		d.merge(inks(d), true)


## As cores que a LogoArt dá a esta ficha nesta casa, escritas.
static func inks(d: Dictionary) -> Dictionary:
	var was := d.merged({"cores": "casa"}, true)
	var c := LogoArt.colors(was, house)
	var ground: Color = c.fita if _taped(d) else c.campo
	return {"fundo": "#" + c.campo.to_html(false), "fundo2": "#" + c.campo2.to_html(false), "cor_borda": "#" + c.borda.to_html(false), "cor_simbolo": "#" + c.marca.to_html(false),
		"cor_faixa": "#" + c.fita.to_html(false), "cor_letra": "#" + LogoArt._letter(c, ground, [c.campo if _taped(d) else c.borda]).to_html(false), "cor_contorno": "#" + c.contorno.to_html(false)}


static func thumb(data: Dictionary, px: Vector2i) -> Texture2D:
	return LogoArt.texture(data, house, px.y)


## O logo de sempre de uma equipe, passado para a ficha: é de onde o editor parte quando ela ainda não tem um montado.
static func from_classic(t: Team) -> Dictionary:
	var style := GymLogo.style_of(t)
	if GymLogo.is_league(style):
		return full({"montagem": "sigla", "simbolo": "", "moldura": {"liga_escudo": "escudo", "liga_faixa": "inclinada", "liga_circulo": "circulo", "liga_losango": "losango", "liga_hexagono": "hexagono",
			"liga_sprint": "inclinada", "liga_podio": "placa", "liga_ponte": "placa", "liga_falco": "cavaleiro", "liga_sol": "sol", "liga_anel": "oval"}.get(style, "octogono")})
	var made: Array = {"selo": ["selo", "circulo"], "brasao": ["faixa", "escudo"], "mascote": ["embaixo", "nenhuma"], "hexagono": ["simbolo", "hexagono"], "octogono": ["faixa", "octogono"],
		"monograma": ["sigla", "escudo_curvo"], "asas": ["faixa", "cavaleiro"], "raio": ["dentro", "hexagono_deitado"], "vitoria": ["faixa", "escudo_reto"], "arena": ["selo", "selo"], "sol": ["selo", "sol"],
		"placa": ["dentro", "placa"]}.get(style, ["faixa", "escudo"])
	return full({"montagem": made[0], "moldura": made[1], "simbolo": GymLogo.icon_of(t), "enfeites": ["asas"] if style == "asas" else []})


# --- Ideias ------------------------------------------------------------------------------------

## Combinações que funcionam: [id, nome, ficha, cores próprias [fundo, segunda, borda, símbolo, faixa, letra]]. Nas
## ideias para uma casa vale só a ficha, com as cores dela; na Oficina cada uma sai com as suas.
const READY := [
	["matilha", "Matilha", {"simbolo": "lobo", "moldura": "escudo"}, ["#14161c", "#272b36", "#c9ced6", "#dfe4ea", "#c8102e", "#ffffff"]],
	["selo_ouro", "Selo de ouro", {"montagem": "selo", "simbolo": "felino", "moldura": "circulo", "segunda": "cidade", "borda": "dupla"}, ["#101013", "#1b1b20", "#d9ae4f", "#e9c66b", "#d9ae4f", "#f3dca0"]],
	["octogono", "Jaula", {"montagem": "dentro", "simbolo": "punhos", "moldura": "octogono", "estampa": "grade", "tam_estampa": 0.25, "forca": 0.55, "borda": "dupla"}, ["#b0141c", "#7b0d14", "#f2efe8", "#ffffff", "#101014", "#ffffff"]],
	["so_bicho", "Só o bicho", {"montagem": "embaixo", "simbolo": "gorila", "moldura": "nenhuma", "letra": "larga"}, ["#f2b705", "#a87c00", "#ffffff", "#f2b705", "#f2b705", "#ffffff"]],
	["letreiro", "Letreiro", {"montagem": "letreiro", "simbolo": "touro", "moldura": "nenhuma", "letra": "larga", "inclina": 10.0, "efeito": "cortada"}, ["#e04a1b", "#8f2a0c", "#ffffff", "#e04a1b", "#e04a1b", "#ffffff"]],
	["dojo", "Dojo", {"montagem": "selo", "simbolo": "torii", "estilo": "chapado", "moldura": "circulo", "acabamento": "chapado", "borda": "fio", "larg_borda": 0.1, "letra": "fina", "segunda": "cidade"}, ["#f3ece0", "#c8102e", "#16171b", "#c8102e", "#c8102e", "#f3ece0"]],
	["brasao", "Brasão antigo", {"simbolo": "leao", "moldura": "escudo_reto", "campo": "quartos", "enfeites": ["louros"], "fita": "curva", "letra": "jornal"}, ["#1d2f5e", "#0f1b3a", "#d2a847", "#e8cd8b", "#d2a847", "#101c3a"]],
	["monograma", "Monograma", {"montagem": "sigla", "simbolo": "", "moldura": "hexagono", "borda": "dupla", "letra": "larga", "efeito": "sombra"}, ["#0d3b2e", "#072219", "#e6d9b0", "#e6d9b0", "#e6d9b0", "#f5ecd0"]],
	["campeoes", "Campeões", {"montagem": "faixa", "simbolo": "m:cinturao", "moldura": "escudo_curvo", "enfeites": ["estrelas"], "estrelas": 3.0, "campo": "raiado"}, ["#5b0f14", "#3a080c", "#d9ae4f", "#f0cf7e", "#14100a", "#f0cf7e"]],
	["gasto", "Ringue velho", {"montagem": "selo", "simbolo": "luva", "estilo": "contorno", "moldura": "circulo", "acabamento": "antigo", "segunda": "cidade", "letra": "estreita"}, ["#e9dfc8", "#3a2a1c", "#3a2a1c", "#8e2a1e", "#8e2a1e", "#e9dfc8"]],
	["bordado", "Patch bordado", {"montagem": "dentro", "simbolo": "aguia", "moldura": "quadrado", "borda": "costura", "acabamento": "bordado"}, ["#223a2c", "#16271d", "#e0c37a", "#f1ead6", "#e0c37a", "#f1ead6"]],
	["asas", "Asas", {"montagem": "faixa", "simbolo": "caveira", "moldura": "cavaleiro", "enfeites": ["asas"], "letra": "cartaz"}, ["#111114", "#2a2a30", "#b9bec7", "#f2f2ee", "#8f1119", "#ffffff"]],
	["raio", "Raio", {"montagem": "sigla", "simbolo": "raio", "moldura": "hexagono_deitado", "campo": "diagonal", "letra": "tecnica", "inclina": 12.0}, ["#1233c9", "#0a1c78", "#ffd21f", "#ffd21f", "#ffd21f", "#ffffff"]],
	["fogo", "Em chamas", {"montagem": "simbolo", "simbolo": "fenix", "moldura": "chama", "borda": "simples"}, ["#c3260f", "#7c1305", "#ffb62e", "#ffe7a8", "#ffb62e", "#3a0a02"]],
	["lado", "Ao lado", {"montagem": "lado", "simbolo": "elmo", "moldura": "escudo", "segunda": "cidade", "letra": "tecnica"}, ["#23252c", "#14151a", "#d20a0a", "#f4f4f2", "#d20a0a", "#ffffff"]],
	["cinturao", "Placa de campeão", {"montagem": "dentro", "simbolo": "coroa", "moldura": "cinturao", "borda": "rebites", "larg_borda": 0.5, "efeito": "metal"}, ["#1a1408", "#3a2c10", "#d8a93f", "#f6dc95", "#d8a93f", "#f6dc95"]],
	["samurai", "Samurai", {"montagem": "faixa", "simbolo": "kabuto", "moldura": "circulo", "campo": "raiado", "fita": "rasgada", "letra": "estreita"}, ["#b3121d", "#7f0c14", "#f5efe2", "#f5efe2", "#16171b", "#f5efe2"]],
	["mares", "Maré", {"montagem": "selo", "simbolo": "tubarao", "moldura": "flor", "segunda": "cidade"}, ["#0b4f6c", "#07303f", "#e8f1f2", "#e8f1f2", "#20a4b8", "#ffffff"]],
	["fera", "Espinhos", {"montagem": "faixa", "simbolo": "javali", "moldura": "garra", "fita": "inclinada", "inclina": 8.0}, ["#2b1b12", "#4a2c1c", "#e07a1f", "#f3e3cf", "#e07a1f", "#1b0f08"]],
	["estandarte", "Estandarte", {"montagem": "dentro", "simbolo": "espadas", "moldura": "bandeira", "campo": "pala", "enfeites": ["coroa"], "letra": "jornal"}, ["#4b1d6b", "#2f1044", "#d9b968", "#f0e1b6", "#d9b968", "#f0e1b6"]],
	["viking", "Viking", {"montagem": "selo", "simbolo": "viking", "moldura": "engrenagem", "larg_borda": 0.2, "letra": "cartaz"}, ["#2d3742", "#1a2129", "#aeb9c4", "#e9eef2", "#aeb9c4", "#ffffff"]],
	["minimo", "Mínimo", {"montagem": "simbolo", "simbolo": "faixa_preta", "estilo": "chapado", "moldura": "circulo", "acabamento": "chapado", "borda": "sem", "contorno": 0.0}, ["#16171b", "#16171b", "#f1f0ec", "#f1f0ec", "#f1f0ec", "#16171b"]],
	["serpente", "Serpente", {"montagem": "embaixo", "simbolo": "cobra", "moldura": "losango", "borda": "dupla", "segunda": "cidade"}, ["#123d1e", "#0a2412", "#9bd13c", "#d7f28f", "#9bd13c", "#e9f7c8"]],
	["tribal", "Tribal", {"montagem": "faixa", "simbolo": "t:tribal", "estilo": "chapado", "moldura": "pontudo", "acabamento": "chapado"}, ["#e7e2d6", "#c9c1ae", "#1b1b1e", "#1b1b1e", "#1b1b1e", "#e7e2d6"]],
	["ferro", "Ferro", {"montagem": "letreiro", "simbolo": "haltere", "moldura": "octogono", "fita": "reta", "letra": "estreita", "borda": "rebites", "larg_borda": 0.45}, ["#3b3f46", "#23262b", "#f2b705", "#f5f5f2", "#f2b705", "#16171b"]],
	["escorpiao", "Ferrão", {"montagem": "dentro", "simbolo": "escorpiao", "moldura": "ponta_baixo", "letra": "estreita"}, ["#d98e04", "#a86a00", "#16171b", "#16171b", "#16171b", "#16171b"]],
]
## Bichos e coisas que os nomes pedem além dos que o GymLogo conhece.
const WORDS := {"gorila": ["gorila", "gorilla", "kong", "silverback"], "javali": ["javali", "boar", "wild hog"], "carneiro": ["carneiro", "ram ", "rams", "bode", "goat"],
	"morcego": ["morcego", "bat ", "bats", "noite", "night", "vampir"], "aranha": ["aranha", "spider", "viúva", "widow"], "ninja": ["ninja", "shinobi", "sombra", "shadow"],
	"viking": ["viking", "nórd", "nord", "norse", "odin", "thor"], "caveira": ["caveira", "skull", "morte", "death", "bope"], "trofeu": ["campe", "champion"],
	"haltere": ["ferro", "iron", "força", "strength", "cross"], "martelo": ["martelo", "hammer", "molot"], "torii": ["dojo", "karate", "karatê", "judô", "judo", "aikido"],
	"ancora": ["porto", "port ", "âncora", "anchor", "marin", "navy"], "faixa_preta": ["jiu", "bjj", "gracie", "grappling", "faixa"], "mao": ["muay", "thai"], "luva": ["boxe", "boxing"]}


static func presets() -> Array:
	return READY.map(func(r: Array) -> Array:
		var d: Dictionary = (r[2] as Dictionary).duplicate(true)
		d["cores"] = "proprias"
		for i in 6:
			d[["fundo", "fundo2", "cor_borda", "cor_simbolo", "cor_faixa", "cor_letra"][i]] = r[3][i]
		return [r[0], r[1], d])


## Os símbolos que o nome da casa pede, do mais certo ao mais livre.
static func symbols_for(name_: String) -> Array:
	var n := " " + name_.to_lower() + " "
	var out := []
	for book: Dictionary in [WORDS, GymLogo.ICON_WORDS]:
		for k: String in book:
			if (book[k] as Array).any(func(w: String) -> bool: return n.contains(w)):
				out.append(k)
	return out


## `n` logos prontos para a casa, com as cores dela. A mesma semente devolve os mesmos.
static func suggest(casa: Dictionary, n: int, seed_value: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d" % [casa.get("nome", ""), seed_value])
	var wanted := symbols_for(String(casa.get("nome", "")))
	var common := LogoSymbols.BEASTS + LogoSymbols.DRAWN_BEASTS + ["punhos", "luva", "espadas", "elmo", "kabuto", "raio", "coroa", "m:cinturao", "torii", "viking", "ninja", "caveira", "mao"]
	common = common.filter(func(k: String) -> bool: return k not in wanted)
	var order := range(READY.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	var out := []
	for i in n:
		var d: Dictionary = (READY[order[i % order.size()]][2] as Dictionary).duplicate(true)
		# Metade com o símbolo que o nome pede; a outra metade abre o leque.
		if String(d.get("simbolo", "x")) != "":
			if not wanted.is_empty() and i % 2 == 0:
				d.simbolo = wanted[(i / 2) % wanted.size()]
			elif seed_value > 0 or r.randf() < 0.5:
				d.simbolo = common[r.randi() % common.size()]
		if r.randf() < 0.3:
			d["trocadas"] = true
		if d.get("segunda") == "cidade" and String(casa.get("cidade", "")) == "":
			d.erase("segunda")
		if i >= order.size() or r.randf() < 0.25:
			d["letra"] = ["cartaz", "estreita", "larga", "tecnica"][r.randi() % 4]
		out.append(clean(d))
	return out


static func shuffle(group: String, rng: RandomNumberGenerator, was: Dictionary) -> Dictionary:
	var d := was.duplicate(true)
	var idea := full(suggest(house, 1, rng.randi())[0])
	var also: Array = {"Montagem": ["montagem", "acabamento"], "Símbolo": ["simbolo", "estilo"], "Moldura": ["moldura", "borda", "larg_borda", "campo", "estampa", "tam_estampa", "forca"],
		"Letras": ["letra", "efeito", "fita", "inclina"], "Enfeites": ["enfeites", "estrelas"]}.get(group, [])
	for k: String in also:
		d[k] = idea[k]
	if group == "Letras":
		d.letra = KitArt.FACES.keys()[rng.randi() % KitArt.FACES.size()]
		d.efeito = LogoArt.LETTER_FX[rng.randi() % LogoArt.LETTER_FX.size()][0]
	if group == "Cores":
		if d.cores == "casa":
			d.trocadas = not d.trocadas
		else:
			var p: Array = READY[rng.randi() % READY.size()][3]
			for i in 6:
				d[INKS[[0, 1, 2, 3, 4, 5][i]]] = p[i]
	if group == "Símbolo" and d.figura != "":
		d.figura = ""
	return d
