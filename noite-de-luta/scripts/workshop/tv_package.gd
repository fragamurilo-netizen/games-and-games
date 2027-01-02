class_name TvPackage
extends RefCounted
## O pacote de uma transmissão: o placar, o selo do canal, as cores, a letra, as placas de nome, as vinhetas e os
## números do intervalo. Vale no jogo inteiro; uma competição pode ter o seu (LeagueSheet), e o do jogador vence.
## Quem desenha é TvBoards, com a cara resolvida por TvSkin, chamado por EssentialTV; o pacote completo (Opções) herda
## cores, canal, corte e família do placar.

const KIND := "transmissao"
const Boards := preload("res://scripts/ui/fight2d/tv_boards.gd")
const BOARDS := [["barra", "Barra"], ["andares", "Dois andares"], ["pontas", "De ponta a ponta"], ["blocos", "Blocos de cor"], ["retratos", "Com retratos"],
	["medalha", "Medalhão"], ["fio", "Só a letra"], ["relogio", "Só o tempo"]]
const PLATES := [["limpo", "Sem caixa"], ["caixa", "Caixa"], ["fita", "Fita"], ["papel", "Papel"], ["contorno", "Contorno"], ["cartaz", "Gigante"]]
const WIPES := [["lamina", "Lâmina"], ["cortina", "Cortina"], ["iris", "Íris"], ["blocos", "Blocos"], ["persiana", "Persiana"], ["riscos", "Riscos"], ["seco", "Corte seco"]]
const CUTS := [["reto", "Reto"], ["inclinado", "Inclinado"], ["chanfro", "Chanfrado"], ["redondo", "Redondo"]]
const FIGURES := [["golpes", "Golpes certos"], ["precisao", "Precisão"], ["cabeca", "Na cabeça"], ["corpo", "No corpo"], ["pernas", "Nas pernas"], ["knockdowns", "Knockdowns"],
	["quedas", "Quedas"], ["finalizacoes", "Tentativas de finalização"], ["controle", "Controle"]]
## Os modelos dos números do intervalo.
const TABLES := [["faixa", "Faixa no pé"], ["coluna", "Coluna ao lado"], ["tabela", "Tabela no meio"], ["limpo", "Sem caixa"]]
const TAPE := [["cartel", "Cartel"], ["idade", "Idade"], ["altura", "Altura"], ["peso", "Peso"], ["alcance", "Envergadura"], ["cidade", "Cidade"], ["equipe", "Equipe"], ["base", "Base de luta"],
	["nocautes", "Nocautes"], ["finalizacoes", "Finalizações"], ["sequencia", "Sequência"]]
const ABOUT := [["pais", "País"], ["cartel", "Cartel"], ["cidade", "Cidade"], ["equipe", "Equipe"], ["idade", "Idade"], ["altura", "Altura"], ["alcance", "Envergadura"],
	["peso", "Categoria"], ["base", "Base de luta"], ["apelido", "Apelido"]]

static var _fields: Array = []
static var _skins := {}
static var _rev := -1


static func fields() -> Array:
	if _fields.is_empty():
		var D := DesignSpec
		var faces := TvSkin.FACES.keys().map(func(k: String) -> Array: return [k, TvSkin.FACES[k][0]])
		var aside := BOARDS.map(func(b: Array) -> String: return b[0]).filter(func(k: String) -> bool: return k != "pontas")
		var named := BOARDS.map(func(b: Array) -> String: return b[0]).filter(func(k: String) -> bool: return k != "relogio")
		_fields = [
			_drawn(D.pick("placar", "Modelo", BOARDS, "barra", "Placar")),
			D.pick("altura", "Altura", [["baixo", "Embaixo"], ["alto", "No alto"]], "baixo", "Placar"),
			D.when(D.pick("lado", "Lado", [["esquerda", "Esquerda"], ["meio", "Meio"], ["direita", "Direita"]], "meio", "Placar"), "placar", aside),
			D.num("tamanho", "Tamanho", 0.75, 1.5, 1.0, "Placar"),
			_drawn(D.pick("corte", "Corte das placas", CUTS, "reto", "Placar")),
			_drawn(D.pick("acabamento", "Acabamento", [["luz", "Com luz"], ["brilho", "Brilhante"], ["chapado", "Chapado"]], "luz", "Placar")),
			D.when(D.num("vidro", "Opacidade", 0.2, 1.0, 0.88, "Placar"), "placar", ["barra", "andares", "pontas", "medalha", "retratos", "relogio"]),
			D.when(D.pick("nomes", "Nomes", [["sobrenome", "Sobrenome"], ["inteiro", "Nome inteiro"], ["sigla", "Três letras"]], "sobrenome", "Placar"), "placar", named),
			D.when(D.pick("bandeira", "Bandeira", [["volta", "No começo do round"], ["sempre", "Sempre"], ["nunca", "Nunca"]], "volta", "Placar"), "placar", named),
			D.when(D.flag("posicao", "Posição no ranking", false, "Placar"), "placar", named),
			D.pick("round", "Round", [["curto", "R2"], ["inteiro", "Round 2"], ["conta", "2/5"], ["tracos", "Traços"]], "curto", "Placar"),
			D.pick("relogio", "Relógio", [["desce", "Para trás"], ["sobe", "Para a frente"]], "desce", "Placar"),
			D.pick("entra", "Como entra", [["abre", "Abre do relógio"], ["desliza", "Desliza da borda"], ["acende", "Acende"], ["direto", "Direto"]], "abre", "Placar"),
			D.flag("aba", "Aba com o nome do round", true, "Placar"),

			D.pick("selo", "Selo", [["marca", "Marca da casa"], ["canal", "Nome do canal"], ["imagem", "Imagem"], ["nada", "Nenhum"]], "marca", "Canal"),
			D.words("canal", "Nome do canal", 22, "Canal", "Vazio usa o da competição."),
			D.when(D.image("imagem", "Imagem", "Canal"), "selo", ["imagem"]),
			D.when(D.pick("quando", "Aparece", [["volta", "No começo do round"], ["sempre", "Sempre"]], "volta", "Canal"), "selo", ["marca", "canal", "imagem"]),
			D.when(D.pick("canto", "Canto", [["alto_d", "Alto, à direita"], ["alto_e", "Alto, à esquerda"], ["baixo_d", "Embaixo, à direita"], ["baixo_e", "Embaixo, à esquerda"]], "alto_d", "Canal"), "selo", ["marca", "canal", "imagem"]),
			D.when(D.num("selo_tam", "Tamanho", 0.6, 2.2, 1.0, "Canal"), "selo", ["marca", "canal", "imagem"]),
			D.when(D.num("selo_forca", "Opacidade", 0.2, 1.0, 0.62, "Canal"), "selo", ["marca", "canal", "imagem"]),
			D.when(D.flag("ao_vivo", "Ao vivo", false, "Canal"), "selo", ["marca", "canal", "imagem"]),
			D.words("oferece", "Oferecimento", 24, "Canal", "Sai no replay e nos números do intervalo."),

			D.tint("fundo", "Fundo", _hex(TvSkin.NIGHT), "Cores"),
			D.tint("placa", "Placa", _hex(TvSkin.PLATE), "Cores"),
			D.tint("texto", "Letra", _hex(TvSkin.SNOW), "Cores"),
			D.pick("assina", "Cor que assina", [["liga", "Da competição"], ["propria", "Outra"]], "liga", "Cores"),
			D.when(D.always(D.tint("casa", "Qual cor", "#e2231a", "Cores")), "assina", ["propria"]),
			D.tint("destaque", "Cinturão", _hex(TvSkin.GOLD), "Cores"),
			D.tint("alerta", "Últimos segundos", _hex(TvSkin.LATE), "Cores"),
			D.tint("vermelho", "Corner vermelho", _hex(UIColors.CORNER_RED), "Cores"),
			D.tint("azul", "Corner azul", _hex(UIColors.CORNER_BLUE), "Cores"),

			_drawn(D.pick("letra", "Letra", faces, "jogo", "Letra")),
			_drawn(D.pick("numero", "Números", [["igual", "Igual à letra"]] + faces, "igual", "Letra")),
			D.pick("caixa", "Caixa", [["alta", "TUDO ALTO"], ["normal", "Como se escreve"]], "alta", "Letra"),
			D.num("espaco", "Espaço entre letras", -0.03, 0.22, 0.0, "Letra"),
			D.num("inclina", "Inclinação", 0.0, 0.32, 0.0, "Letra"),

			_drawn(D.pick("placa_nome", "Placa", PLATES, "limpo", "Nomes")),
			D.pick("nome_lado", "Lado", [["canto", "Cada um no seu"], ["esquerda", "Esquerda"], ["meio", "Meio"], ["direita", "Direita"]], "canto", "Nomes"),
			D.num("nome_tam", "Tamanho", 0.7, 1.4, 1.0, "Nomes"),
			D.some("nome_mostra", "Embaixo do nome", ABOUT, ["pais", "cartel"], 0, "Nomes"),
			D.flag("nome_rank", "Posição em cima do nome", true, "Nomes"),
			D.measured(D.num("nome_tempo", "Tempo na tela", 2.0, 8.0, 4.2, "Nomes", "", 0.1), " s", 1.0, 1),
			D.words("locutor", "Locutor", 28, "Nomes", "Vazio usa o da noite."),
			D.words("arbitro", "Árbitro", 28, "Nomes", "Vazio usa o da noite."),

			D.pick("vinheta", "Vinheta", WIPES, "lamina", "Cortes"),
			D.when(D.pick("vinheta_cor", "Fundo", [["escura", "Escuro"], ["casa", "Cor que assina"], ["clara", "Claro"]], "escura", "Cortes"), "vinheta", ["lamina", "cortina", "iris", "blocos", "persiana", "riscos"]),
			D.when(D.flag("vinheta_marca", "Marca no meio", true, "Cortes"), "vinheta", ["lamina", "cortina", "iris", "blocos", "persiana", "riscos"]),
			D.when(D.measured(D.num("vinheta_tempo", "Duração", 0.35, 1.6, 0.55, "Cortes", "", 0.05), " s", 1.0, 2), "vinheta", ["lamina", "cortina", "iris", "blocos", "persiana", "riscos"]),
			D.pick("replay_estilo", "Aviso de replay", [["etiqueta", "Etiqueta"], ["moldura", "Moldura"], ["tarja", "Tarja"]], "etiqueta", "Cortes"),
			D.words("replay", "Palavra do replay", 14, "Cortes", "Vazio usa REPLAY."),

			D.some("numeros", "Quais números", FIGURES, ["golpes", "quedas", "controle"], 0, "Intervalo"),
			_drawn(D.pick("numeros_estilo", "Modelo", TABLES, "faixa", "Intervalo")),
			D.measured(D.num("numeros_tempo", "Tempo na tela", 2.0, 9.0, 5.0, "Intervalo", "", 0.1), " s", 1.0, 1),
			D.pick("papeleta", "Notas dos juízes", [["caixas", "Lado a lado"], ["lista", "Em lista"]], "caixas", "Intervalo"),
			D.num("legenda_tam", "Tamanho da legenda", 0.8, 1.6, 1.0, "Intervalo"),
			D.flag("legenda_caixa", "Legenda com fundo", false, "Intervalo"),

			D.some("ficha", "O que compara", TAPE, ["cartel", "idade", "altura", "peso", "alcance"], 0, "Confronto"),
			D.pick("ficha_fundo", "Fundo", [["bandeira", "Bandeiras"], ["corner", "Cor dos corners"], ["liso", "Liso"]], "bandeira", "Confronto"),
			D.num("ficha_luz", "Luz do corner", 0.0, 2.0, 1.0, "Confronto"),
		]
	return _fields


static func _drawn(f: Dictionary) -> Dictionary:
	f["mini"] = tile.bind(f.k)
	f["nomes"] = true
	return f


static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)


static func presets() -> Array:
	return [
		["sabado", "Sábado à noite", {"placar": "andares", "altura": "alto", "lado": "esquerda", "letra": "manchete", "fundo": "#101a3c", "placa": "#1b2a5e", "destaque": "#f6c445", "assina": "propria", "casa": "#f6c445",
			"placa_nome": "caixa", "vinheta": "cortina", "bandeira": "sempre", "round": "inteiro", "canal": "CANAL DA LUTA", "selo": "canal", "quando": "sempre", "selo_forca": 0.85}],
		["arena", "Arena", {"placar": "pontas", "tamanho": 1.08, "letra": "forte", "assina": "propria", "casa": "#ff5a1f", "bandeira": "sempre", "round": "tracos", "placa_nome": "fita", "vinheta": "riscos", "vinheta_cor": "casa"}],
		["madrugada", "Madrugada", {"corte": "inclinado", "letra": "tecnica", "inclina": 0.14, "fundo": "#120a2a", "placa": "#25124d", "texto": "#f3ecff", "destaque": "#ffd166", "assina": "propria", "casa": "#22e1d4",
			"vermelho": "#ff2f6d", "azul": "#3a6bff", "placa_nome": "caixa", "vinheta": "persiana", "numeros_estilo": "tabela", "acabamento": "brilho", "espaco": 0.03}],
		["jornal", "Jornal", {"fundo": "#e9e5da", "placa": "#f7f4ec", "texto": "#1b1a17", "letra": "fina", "vidro": 0.97, "assina": "propria", "casa": "#b3122a", "destaque": "#a8791c", "alerta": "#b3122a", "espaco": 0.04,
			"placa_nome": "papel", "vinheta": "cortina", "vinheta_cor": "clara", "round": "inteiro", "nome_mostra": ["pais", "cartel", "idade"], "papeleta": "lista"}],
		["blocos", "Blocos", {"placar": "blocos", "letra": "larga", "nomes": "sigla", "bandeira": "sempre", "acabamento": "chapado", "placa_nome": "fita", "vinheta": "blocos", "round": "conta", "numeros_estilo": "tabela", "vidro": 1.0}],
		["ouro", "Noite de cinturão", {"placar": "medalha", "corte": "redondo", "letra": "manchete", "fundo": "#0c0a06", "placa": "#17130a", "texto": "#f8efd9", "destaque": "#e9bd55", "assina": "propria", "casa": "#e9bd55", "espaco": 0.05,
			"placa_nome": "caixa", "nome_lado": "meio", "posicao": true, "vinheta": "iris", "numeros": ["golpes", "knockdowns", "quedas", "controle"]}],
		["sem_caixa", "Sem caixa", {"placar": "fio", "placa_nome": "contorno", "vinheta": "seco", "selo_forca": 0.4, "numeros_estilo": "limpo", "entra": "acende", "vidro": 0.62}],
		["retratos", "Cara a cara", {"placar": "retratos", "letra": "forte", "corte": "chanfro", "posicao": true, "placa_nome": "caixa", "vinheta": "riscos", "numeros_estilo": "coluna",
			"numeros": ["golpes", "precisao", "cabeca", "corpo", "pernas", "quedas", "controle"], "numeros_tempo": 6.0}],
		["tempo", "Só o tempo", {"placar": "relogio", "altura": "alto", "lado": "direita", "corte": "redondo", "selo": "nada", "round": "tracos", "placa_nome": "limpo", "numeros": [], "vinheta": "seco"}],
		["praia", "Verão", {"corte": "redondo", "letra": "aberta", "caixa": "normal", "fundo": "#0b4f5c", "placa": "#0f6f7d", "texto": "#fff8ea", "destaque": "#ffd25a", "assina": "propria", "casa": "#ff9a3c", "vermelho": "#f2545b", "azul": "#2b6fd6",
			"vidro": 0.92, "placa_nome": "caixa", "vinheta": "iris", "vinheta_cor": "casa", "bandeira": "sempre", "nome_mostra": ["apelido", "cidade"]}],
		["fita", "Fita de locadora", {"placar": "andares", "altura": "baixo", "lado": "esquerda", "letra": "tecnica", "espaco": 0.06, "fundo": "#0a0a0a", "placa": "#141414", "texto": "#e9f2c8", "destaque": "#f0d44a", "vidro": 0.55,
			"relogio": "sobe", "placa_nome": "contorno", "vinheta": "persiana", "replay": "DE NOVO", "selo": "canal", "canal": "FITA 04", "quando": "sempre", "ao_vivo": true, "acabamento": "chapado", "entra": "direto", "numeros_estilo": "limpo"}],
		["ginasio", "Ginásio", {"placar": "andares", "altura": "alto", "lado": "direita", "letra": "aberta", "caixa": "normal", "fundo": "#f2f2ee", "placa": "#ffffff", "texto": "#17202c", "vidro": 1.0, "assina": "propria", "casa": "#1f8a4c",
			"destaque": "#a87a12", "alerta": "#c22f2f", "placa_nome": "papel", "vinheta": "cortina", "vinheta_cor": "casa", "round": "conta", "nome_mostra": ["equipe", "cidade"], "selo": "nada", "papeleta": "lista", "entra": "desliza"}],
		["telao", "Telão", {"placar": "pontas", "altura": "alto", "tamanho": 1.42, "letra": "cartaz", "placa_nome": "cartaz", "nome_lado": "meio", "vinheta": "blocos", "vinheta_cor": "casa", "assina": "propria", "casa": "#e2231a",
			"numeros_estilo": "tabela", "legenda_tam": 1.35, "legenda_caixa": true, "replay_estilo": "tarja"}],
		["samba", "Festa", {"placar": "blocos", "corte": "inclinado", "letra": "cartaz", "inclina": 0.1, "fundo": "#0c3b22", "placa": "#14532d", "texto": "#fdf6d8", "destaque": "#ffd000", "assina": "propria", "casa": "#ffd000", "vermelho": "#d7263d", "azul": "#1b4de4",
			"acabamento": "brilho", "placa_nome": "fita", "nome_mostra": ["apelido", "cartel"], "vinheta": "riscos", "vinheta_cor": "casa", "replay": "OLHA AÍ", "replay_estilo": "moldura"}],
	]


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func names() -> Array:
	return Workshop.options(KIND)


static func current() -> String:
	return Workshop.current(KIND)


static func use(key: String) -> void:
	Workshop.use(KIND, key)


## O que vale numa luta desta competição: o pacote do jogador ou o dela. Vazio é a transmissão do jogo.
static func look(league := {}) -> Dictionary:
	var own := Workshop.now(KIND)
	if own.is_empty():
		var theirs: Variant = league.get("transmissao")
		if theirs is Dictionary:
			own = theirs
		elif theirs is String:
			own = Workshop.find(KIND, theirs).get("dados", {})
	return own


static func skin(league := {}) -> TvSkin:
	if _rev != Workshop.rev:
		_rev = Workshop.rev
		_skins.clear()
	var key: Variant = league.get("transmissao", "")
	if not _skins.has(key):
		_skins[key] = TvSkin.of(clean(look(league)))
	return _skins[key]


static var _seals := {}


## A imagem do selo, quando o pacote tem uma.
static func seal(s: TvSkin) -> Texture2D:
	var id := String(s.pick("imagem", ""))
	if id == "" or s.pick("selo", "marca") != "imagem":
		return null
	if not _seals.has(id):
		var img := WorkshopImages.picture(id)
		_seals[id] = ImageTexture.create_from_image(img) if img != null else null
	return _seals[id]


## O pacote completo da TV (Opções, Imagem) com as cores, o canal e a família deste.
static func dress(tv: RefCounted, s: TvSkin) -> void:
	if not s.own:
		return
	tv.panel = s.night.lerp(s.plate, 0.5)
	if s.has_house:
		tv.stripe = s.house
		tv.accent = s.house
	tv.cut = {"reto": "reta", "inclinado": "inclinada", "chanfro": "chanfro", "redondo": "ponta"}[s.cut]
	tv.style = {"barra": 4, "andares": 2, "pontas": 3, "blocos": 1, "retratos": 0, "medalha": 5, "fio": 6, "relogio": 6}[s.board]
	tv.title_font = s.font(TvSkin.HEAVY)
	tv.small = s.font(TvSkin.MID)
	tv.number = s.font(TvSkin.NUM)
	if String(s.pick("canal", "")) != "":
		tv.channel = s.say(String(s.d.canal))


# --- Miniaturas ----------------------------------------------------------------------------------

const SAMPLE := {"a": "SILVA", "b": "ROCHA", "r": 2, "clock": "3:07", "rounds": 3, "dur": 300, "accent": Color("#D20A0A"), "na": "BRA", "nb": "USA", "ranks": ["C", "3"],
	"full": ["Davi Silva", "Caio Rocha"], "faces": [null, null], "gas": [0.85, 0.6], "burst": [0.7, 0.9]}
static var _tiles := {}


static func _ground(pen: SvgPen, view: Vector2) -> void:
	pen.draw_rect(Rect2(Vector2.ZERO, view), Color("#23262c"))
	pen.body += '<path d="M0 %.0fL%.0f %.0fL%.0f %.0fL0 %.0fZ" fill="#8d9298"/>' % [view.y * 0.66, view.x, view.y * 0.58, view.x, view.y, view.y]
	pen.draw_circle(Vector2(view.x * 0.38, view.y * 0.30), view.y * 0.065, Color("#4b4f57"))
	pen.draw_circle(Vector2(view.x * 0.62, view.y * 0.30), view.y * 0.065, Color("#4b4f57"))
	for side: float in [0.38, 0.62]:
		pen.draw_colored_polygon(PackedVector2Array([Vector2(view.x * side - view.y * 0.10, view.y * 0.38), Vector2(view.x * side + view.y * 0.10, view.y * 0.38),
			Vector2(view.x * side + view.y * 0.09, view.y * 0.80), Vector2(view.x * side - view.y * 0.09, view.y * 0.80)]), Color("#4b4f57"))


## O quadro inteiro em miniatura: o placar e a placa de nome por cima de uma luta.
static func thumb(data: Dictionary, px: Vector2i) -> Texture2D:
	var key := "%s|%s" % [JSON.stringify(data).md5_text(), px]
	if _tiles.has(key):
		return _tiles[key]
	var s := TvSkin.of(clean(data))
	var view := Vector2(400, 400.0 * px.y / px.x)
	var pen := SvgPen.new()
	_ground(pen, view)
	_board(pen, view, s, 0.86)
	var out := pen.image(view, px * 2)
	if _tiles.size() > 120:
		_tiles.clear()
	_tiles[key] = out
	return out


static func _board(pen: SvgPen, view: Vector2, s: TvSkin, u: float) -> void:
	# Uma miniatura sem pacote mostra a barra do jogo, desenhada pelo mesmo caminho.
	if not s.own:
		s = TvSkin.new()
		s.own = true
		s.d = DesignSpec.defaults(fields())
	Boards.score(pen, view.x, view.y, SAMPLE, s, u * s.size, 1.0, false, Vector2.ZERO)


## Uma opção numa grade do editor.
static func tile(v: Variant, k: String) -> Texture2D:
	var key := "%s=%s" % [k, v]
	if _tiles.has(key):
		return _tiles[key]
	var pen := SvgPen.new()
	var view := Vector2(200, 128)
	match k:
		"placar":
			view = Vector2(400, 256)
			_ground(pen, view)
			_board(pen, view, TvSkin.of({"placar": v, "fundo": "#0e1014"}), 0.9)
		"corte":
			var s := TvSkin.of({"corte": v, "fundo": "#0e1014"})
			var whole := Rect2(24, 44, 152, 40)
			s.slice(pen, whole, Rect2(24, 44, 76, 40), 1.1, Color("#f1f0ec"))
			s.slice(pen, whole, Rect2(100, 44, 76, 40), 1.1, Color("#8b8f99"))
		"acabamento":
			var s := TvSkin.of({"acabamento": v, "fundo": "#0e1014"})
			s.slice(pen, Rect2(24, 34, 152, 60), Rect2(24, 34, 152, 60), 1.4, Color("#c23b36"))
		"numeros_estilo":
			view = Vector2(560, 358)
			_ground(pen, view)
			var s := TvSkin.of({"numeros_estilo": v, "fundo": "#0e1014"})
			Boards.stats(pen, view.x, view.y, ["SILVA", "ROCHA"], [["GOLPES", "23", "14", 23, 14], ["QUEDAS", "1", "0", 1, 0], ["CONTROLE", "1:12", "0:20", 72, 20]], "ROUND 1", Vector2(1, 0), 0.0, [], s, 1.2 if v != "faixa" else 0.78)
		"letra", "numero":
			var s := TvSkin.of({"letra": "jogo" if v == "igual" else v, "fundo": "#0e1014"})
			if k == "letra":
				s.centre(pen, TvSkin.HEAVY, Rect2(0, 0, 200, 128), "ABC", 92, Color("#f1f0ec"))
			else:
				s.centre(pen, TvSkin.NUM, Rect2(0, 0, 200, 128), "3:07", 78, Color("#f1f0ec") if v != "igual" else Color("#8b8f99"))
		"placa_nome":
			view = Vector2(440, 282)
			_ground(pen, view)
			var s := TvSkin.of({"placa_nome": v, "fundo": "#0e1014"})
			Boards.lower(pen, view.x, view.y, Vector2(1, 0), UIColors.CORNER_RED, "Davi Silva", "Brasil   ·   12–3", false, 0.0, "#3", "BRA", Color.TRANSPARENT, s, 1.0)
		_:
			return null
	_tiles[key] = pen.image(view, Vector2i(200, 128) * 2 if view.x > 200.0 else Vector2i(200, 128))
	return _tiles[key]
