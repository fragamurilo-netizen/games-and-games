class_name LeagueSheet
extends RefCounted
## A ficha de uma competição feita pelo jogador: nome, marca, cinturão, palco, regras, noites e transmissão.
##
## No mundo fictício ela mora no pacote do jogador (a linha da liga, `ficha` para o que a linha não tem), e vai com ele
## para as outras carreiras e para quem instalar. No Mundo real fica neste aparelho (`FILE`) e troca só o que se vê e as
## regras. Grava-se só o que difere da ficha de fábrica: o que o jogo melhorar depois continua chegando.
##
## Quem usa é RealOrgs: `worn` e `dress` devolvem a ficha da casa com a do jogador por cima, com os mesmos campos de sempre.

const KIND := "competicao"
const FILE := "user://oficina/ligas.json"
## O que a linha do pacote já tinha antes desta ficha: [campo daqui, campo da linha].
const ROW := [["nome", "nome"], ["sigla", "sigla"], ["lema", "lema"], ["canal", "canal"], ["painel", "painel"], ["destaque", "cor"]]
const RULES := {"palco": "palco", "cotovelos": "cotovelos", "joelho_chao": "joelho_chao", "chute_chao": "chute_chao", "julgamento": "julgamento",
	"pesagem": "pesagem", "video": "var", "ponto_peso": "ponto_peso", "cartao": "cartao"}
const STAGES := [["octogono", "Octógono"], ["hexagono", "Hexágono"], ["decagono", "Decágono"], ["circular", "Gaiola circular"], ["gaiola", "Gaiola"], ["ringue", "Ringue com cordas"]]
const CUTS := [["inclinada", "Inclinado"], ["reta", "Reto"], ["chanfro", "Chanfrado"], ["ponta", "Em ponta"]]
const PATTERNS := [["riscos", "Riscos"], ["grade", "Grade"], ["raios", "Raios"], ["colmeia", "Colmeia"], ["ondas", "Ondas"], ["estrelas", "Estrelas"],
	["losangos", "Losangos"], ["listras", "Listras"], ["pontos", "Pontos"]]
const BOARDS := [["escudo", "Escudo"], ["ouro", "Ouro"], ["bilhete", "Bilhete"], ["asas", "Asas"], ["faixa", "Faixa"], ["medalha", "Medalha"], ["fina", "Fina"]]
const ROUNDS := [[1, "1"], [2, "2"], [3, "3"], [4, "4"], [5, "5"]]

static var _fields: Array = []
static var _rev := -1
static var _own := {}
static var _loaded := false
static var _worn := {}
static var _names := {}
static var _names_re: RegEx
static var _crests := {}
static var _said := {}


static func fields() -> Array:
	# Os pacotes de TV, filtros e câmeras do jogador entram nas listas.
	if _fields.is_empty() or _rev != Workshop.rev:
		_rev = Workshop.rev
		var D := DesignSpec
		var belts: Array = [["", "Da casa"]]
		for m: Dictionary in BeltDesigns.models():
			belts.append([m.id, m.name])
		_fields = [
			D.words("nome", "Nome da liga", 40, "Marca"),
			D.words("sigla", "Sigla", 10, "Marca"),
			D.words("lema", "Lema", 60, "Marca"),
			D.made("logo", "Logo montado", "logo", "Marca"),
			D.seen(D.image("escudo", "Escudo em imagem", "Marca"), func(d: Dictionary) -> bool: return (d.get("logo", {}) as Dictionary).is_empty()),
			D.tint("painel", "Cor escura", "#101216", "Marca"),
			D.tint("destaque", "Cor principal", "#D20A0A", "Marca"),
			D.tint("listra", "Segunda cor", "#D4B15A", "Marca"),
			D.pick("corte", "Corte das placas", CUTS, "reta", "Marca"),
			D.pick("textura", "Estampa", PATTERNS, "riscos", "Marca"),
			D.num("peso", "Peso da letra", 400, 900, 850, "Marca", "", 10),
			D.num("largura", "Largura da letra", 62, 125, 96, "Marca", "", 1),
			D.num("inclina", "Inclinação", -0.2, 0.2, 0.0, "Marca", "", 0.01),

			D.pick("modelo", "Modelo", belts, "", "Cinturão"),
			D.tint("couro", "Couro", "#141416", "Cinturão"),
			D.tint("metal", "Metal", "#D4B15A", "Cinturão"),
			D.tint("pedra", "Pedras", "#D20A0A", "Cinturão"),
			D.flag("dois", "Segundo metal", false, "Cinturão"),
			D.when(D.tint("metal2", "Qual metal", "#C7CDD2", "Cinturão"), "dois", [true]),
			D.seen(D.flag("pintado", "Esmalte de outra cor", false, "Cinturão"), func(d: Dictionary) -> bool: return String(d.modelo) != ""),
			D.seen(D.tint("esmalte", "Esmalte", "#101A2E", "Cinturão"), func(d: Dictionary) -> bool: return String(d.modelo) != "" and bool(d.pintado)),

			D.pick("palco", "Palco", STAGES, "octogono", "Regras"),
			D.pick("rounds", "Rounds", ROUNDS, 3, "Regras"),
			D.pick("rounds_principal", "Luta principal", ROUNDS, 3, "Regras"),
			D.pick("rounds_titulo", "Cinturão", ROUNDS, 5, "Regras"),
			D.flag("cotovelos", "Cotoveladas", true, "Regras"),
			D.flag("joelho_chao", "Joelhada na cabeça no chão", false, "Regras"),
			D.flag("chute_chao", "Chute de futebol e pisão", false, "Regras"),
			D.pick("julgamento", "Juízes avaliam", [["round", "Cada round"], ["luta", "A luta inteira"]], "round", "Regras"),
			D.pick("empate", "Empate", [["vale", "Pode empatar"], ["titulo", "Nunca em título"], ["nunca", "Nunca"]], "vale", "Regras"),
			D.pick("pesagem", "Pesagem", [["vespera", "Na véspera"], ["mesmo_dia", "No mesmo dia"], ["hidratacao", "Com teste de hidratação"]], "vespera", "Regras"),
			D.flag("ponto_peso", "Perde ponto se não bater o peso", false, "Regras"),
			D.flag("video", "Revisão em vídeo", false, "Regras"),
			D.flag("cartao", "Cartão amarelo", false, "Regras"),

			D.words("evento", "Nome da noite", 40, "Noites", "{n} é o número, {n3} o número com três casas e {cidade} a cidade."),
			D.words("patrocinio", "Patrocinador", 24, "Noites"),
			D.items("cidades", "Cidades", 20, [[{"cidade": "São Paulo", "pais": "BRA"}, "Cidade"]], city, func(it: Dictionary) -> String: return String(it.cidade), "Noites"),

			D.words("canal", "Canal", 40, "Transmissão"),
			D.pick("tv", "Placar da casa", BOARDS, "faixa", "Transmissão"),
			D.creation("transmissao", "Pacote de TV", "transmissao", "Transmissão"),
			D.creation("filtro", "Filtro", "filtro", "Transmissão"),
			D.creation("camera", "Câmeras", "camera", "Transmissão"),
		].map(D.always)
	return _fields


static func city(_it: Dictionary) -> Array:
	var lands := (DataDB.nations_doc().nations as Dictionary).keys().map(func(k: String) -> Array: return [k, DataDB.nation_name(k)])
	lands.sort_custom(func(a: Array, b: Array) -> bool: return String(a[1]).naturalnocasecmp_to(b[1]) < 0)
	return [DesignSpec.words("cidade", "Cidade", 30), DesignSpec.pick("pais", "País", lands, "BRA"),
		DesignSpec.num("vezes", "Com que frequência", 1, 12, 3, "", "", 1)]


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func presets() -> Array:
	return [
		["dourada", "Noite dourada", {"painel": "#17120A", "destaque": "#E8B64C", "listra": "#F4E3B2", "corte": "reta", "textura": "raios", "peso": 760, "largura": 78, "inclina": 0.0,
			"modelo": "colar", "couro": "#14100A", "metal": "#E2B552", "pedra": "#F2F2F0", "tv": "ouro"}],
		["neon", "Neon", {"painel": "#0C0820", "destaque": "#FF2E88", "listra": "#2EE6FF", "corte": "ponta", "textura": "grade", "peso": 900, "largura": 120, "inclina": 0.14,
			"modelo": "corrente", "couro": "#0A0716", "metal": "#C9CED8", "pedra": "#FF2E88", "tv": "fina"}],
		["ringue", "Ringue do Oriente", {"painel": "#0B0B0D", "destaque": "#E3231C", "listra": "#C9A54C", "corte": "reta", "textura": "raios", "peso": 900, "largura": 100, "inclina": 0.0,
			"modelo": "sol", "couro": "#0A0A0A", "metal": "#D4B15A", "pedra": "#E3231C", "tv": "faixa", "palco": "ringue", "rounds": 3, "rounds_principal": 3, "rounds_titulo": 3,
			"joelho_chao": true, "chute_chao": true, "julgamento": "luta", "cartao": true}],
		["antiga", "Anos 90", {"painel": "#101010", "destaque": "#C4161C", "listra": "#E9E4D4", "corte": "inclinada", "textura": "listras", "peso": 880, "largura": 74, "inclina": 0.1,
			"modelo": "jaula", "couro": "#1A1411", "metal": "#C7CDD2", "pedra": "#C4161C", "tv": "bilhete", "palco": "octogono", "rounds": 1, "rounds_principal": 1, "rounds_titulo": 2,
			"joelho_chao": true, "chute_chao": true, "julgamento": "luta"}],
		["gelo", "Norte gelado", {"painel": "#0D1B2A", "destaque": "#8ED6FF", "listra": "#F3FAFF", "corte": "chanfro", "textura": "losangos", "peso": 820, "largura": 92, "inclina": 0.0,
			"modelo": "cume", "couro": "#0B1420", "metal": "#D7DEE6", "pedra": "#63B8FF", "tv": "asas"}],
		["selva", "Selva", {"painel": "#0C2018", "destaque": "#F6C23C", "listra": "#57C785", "corte": "inclinada", "textura": "ondas", "peso": 900, "largura": 108, "inclina": 0.08,
			"modelo": "presa", "couro": "#14241A", "metal": "#D9B45A", "pedra": "#2FA866", "tv": "medalha"}],
		["areia", "Coroa do deserto", {"painel": "#2A1B10", "destaque": "#F0B760", "listra": "#FFF1D6", "corte": "ponta", "textura": "estrelas", "peso": 700, "largura": 84, "inclina": 0.0,
			"modelo": "sol", "couro": "#22150C", "metal": "#E6BE6A", "pedra": "#1FA3A3", "tv": "medalha"}],
		["preto", "Preto e branco", {"painel": "#0A0A0A", "destaque": "#F5F5F5", "listra": "#8C8C8C", "corte": "reta", "textura": "pontos", "peso": 600, "largura": 112, "inclina": 0.0,
			"modelo": "deco", "couro": "#0A0A0A", "metal": "#C7CDD2", "pedra": "#F5F5F5", "tv": "fina"}],
		["industria", "Aço e faísca", {"painel": "#16191D", "destaque": "#FF6A1F", "listra": "#B7BEC6", "corte": "chanfro", "textura": "colmeia", "peso": 850, "largura": 118, "inclina": 0.0,
			"modelo": "colmeia", "couro": "#14161A", "metal": "#AEB6BF", "pedra": "#FF6A1F", "tv": "escudo", "palco": "hexagono"}],
		["classica", "Nobre arte", {"painel": "#0B1A33", "destaque": "#C9A24B", "listra": "#F2EBDD", "corte": "reta", "textura": "riscos", "peso": 560, "largura": 88, "inclina": 0.0,
			"modelo": "louro", "couro": "#5A0F16", "metal": "#E0B858", "pedra": "#F2F2F0", "tv": "ouro"}],
	]


# --- De quem é ---------------------------------------------------------------------------------

## O mundo em que se está mexendo: o da carreira aberta ou o escolhido em Opções.
static func mirror() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var gm := tree.root.get_node_or_null(^"/root/GameManager") if tree != null else null
	var w: GameWorld = gm.get("world") if gm != null else null
	return MirrorWorld.is_mirror(w) if w != null and RealWorld.is_real(w) else not AppSettings.world_real


## As casas que se editam neste mundo: [[código, nome], ...], as maiores primeiro.
static func houses(fict: bool) -> Array:
	var out := []
	for name: String in RealOrgs.doc().get("orgs", {}):
		var e: Dictionary = RealOrgs.doc().orgs[name]
		if not fict:
			out.append([String(e.id), named(name)])
		elif MirrorBrands.BRANDS.has(e.id):
			out.append([String(e.id), ModPacks.sign(String(MirrorBrands.BRANDS[e.id][1]))])
	return out


static func _source(id: String) -> Dictionary:
	for e: Dictionary in (RealOrgs.doc().get("orgs", {}) as Dictionary).values():
		if e.get("id", "") == id:
			return e
	return {}


## A ficha da casa como o jogo a traz, sem nada do jogador nem de pacote.
static func factory(id: String, fict: bool) -> Dictionary:
	var e := _source(id)
	if fict:
		return MirrorBrands.plain_sheet(e)
	# O nome que se lê no jogo ("KSW"), e não o da razão social.
	return e.merged({"alias": (RealOrgs.doc().orgs as Dictionary).find_key(e)}) if not e.is_empty() else e


## A ficha que vale agora.
static func now(id: String, fict: bool) -> Dictionary:
	return MirrorBrands.sheet(_source(id)) if fict else worn(_source(id))


## O que o jogador já mudou nesta casa.
static func of(id: String, fict: bool) -> Dictionary:
	if not fict:
		_read()
		return _own.get(id, {})
	var row := ModPacks.league(id)
	var out: Dictionary = (row.get("ficha", {}) as Dictionary).duplicate(true)
	for pair: Array in ROW:
		if row.has(pair[1]):
			out[pair[0]] = row[pair[1]]
	return out


## A criação que descreve uma casa inteira: o editor abre com ela.
static func taken(id: String, fict: bool) -> Dictionary:
	return described(factory(id, fict)).merged(of(id, fict), true)


static func described(e: Dictionary) -> Dictionary:
	var c: Dictionary = e.get("cores", {})
	var belt: Array = e.get("cinturao", [])
	var letter: Array = e.get("letra", [])
	var rg: Dictionary = e.get("regras", {})
	var out := {"nome": String(e.get("alias", e.get("completo", ""))), "sigla": String(e.get("sigla", "")), "lema": String(e.get("lema", "")), "canal": String(e.get("canal", "")),
		"painel": c.get("painel", "#101216"), "destaque": c.get("destaque", "#D20A0A"), "listra": c.get("destaque2", c.get("destaque", "#D4B15A")),
		"corte": e.get("corte", "reta"), "textura": e.get("textura", "riscos"), "tv": e.get("tv", "faixa"), "evento": String(e.get("evento", "")),
		"patrocinio": String(e.get("patrocinio", "")) if e.get("patrocinio") != null else ""}
	if letter.size() > 1:
		out.merge({"peso": letter[0], "largura": letter[1], "inclina": letter[2] if letter.size() > 2 else 0.0})
	if belt.size() > 2:
		out.merge({"couro": belt[0], "metal": belt[1], "pedra": belt[2]})
	for k: String in RULES:
		if rg.has(RULES[k]):
			out[k] = rg[RULES[k]]
	var n: Array = rg.get("rounds", [3, 5])
	out.merge({"rounds": n[0], "rounds_titulo": n[1], "rounds_principal": n[2] if n.size() > 2 else n[0],
		"empate": "nunca" if rg.get("decisao_obrigatoria", false) else ("titulo" if rg.get("sem_empate", false) else "vale")})
	out["cidades"] = (e.get("cidades", []) as Array).map(func(t: Array) -> Dictionary: return {"cidade": t[0], "pais": t[1], "vezes": t[2]})
	return clean(DesignSpec.full(fields(), out))


# --- Vestir ------------------------------------------------------------------------------------

## A ficha da casa com a do jogador por cima. `propria` lista o que ele mudou.
static func dress(e: Dictionary, data: Dictionary) -> Dictionary:
	if data.is_empty() or e.is_empty():
		return e
	var out := e.duplicate(true)
	var got := func(k: String) -> bool: return data.has(k)
	out["propria"] = data.keys()
	for k: String in ["lema", "canal", "patrocinio", "evento", "corte", "textura", "tv", "transmissao", "filtro", "camera", "escudo", "sigla"]:
		if data.has(k) and (String(data[k]) != "" or k in ["lema", "patrocinio"]):
			out[k] = data[k]
	if data.get("logo") is Dictionary and not (data.logo as Dictionary).is_empty():
		out["logo_art"] = data.logo
	if String(data.get("nome", "")) != "":
		out["completo"] = data.nome
	var c: Dictionary = out.get_or_add("cores", {})
	if data.has("painel"):
		c.merge({"painel": data.painel, "barra": data.painel}, true)
		var dark := Color(String(data.painel)).get_luminance() < 0.4
		if Color(String(c.get("fundo", "#FFFFFF"))).get_luminance() < 0.5:
			c["fundo"] = data.painel
			c["tinta"] = "#FFFFFF" if dark else "#111111"
		elif dark:
			c["tinta"] = data.painel
	if data.has("destaque"):
		c["destaque"] = data.destaque
		c["destaque2"] = data.destaque
	if data.has("listra"):
		c["destaque2"] = data.listra
	if ["peso", "largura", "inclina"].any(got):
		var was: Array = out.get("letra", [850, 96, 0.0])
		out["letra"] = [data.get("peso", was[0]), data.get("largura", was[1]), data.get("inclina", was[2] if was.size() > 2 else 0.0)]
	if ["couro", "metal", "pedra"].any(got):
		var was: Array = out.get("cinturao", [])
		if was.size() < 4:
			was = [Color(String(c.get("painel", "#101216"))).darkened(0.35).to_html(false), "#D4B15A", c.get("destaque", "#D20A0A"), "redonda"]
		out["cinturao"] = [data.get("couro", was[0]), data.get("metal", was[1]), data.get("pedra", was[2]), was[3]]
		out["cinturao_cor"] = ",".join(PackedStringArray(["metal", "pedra"].filter(got)))
	if String(data.get("modelo", "")) != "":
		out["cinturao_modelo"] = data.modelo
	if data.get("dois", false):
		out["cinturao_metal2"] = data.get("metal2", "#C7CDD2")
	if data.get("pintado", false):
		out["cinturao_esmalte"] = data.get("esmalte", "#101A2E")
	_rule(out, data)
	if data.get("cidades", []) is Array and not (data.get("cidades", []) as Array).is_empty():
		out["cidades"] = towns(data)
	return out


static func towns(data: Dictionary) -> Array:
	return (data.get("cidades", []) as Array).filter(func(t: Dictionary) -> bool: return String(t.get("cidade", "")) != "") \
		.map(func(t: Dictionary) -> Array: return [t.cidade, t.get("pais", "BRA"), t.get("vezes", 3)])


static func _rule(out: Dictionary, data: Dictionary) -> void:
	var got := func(k: String) -> bool: return data.has(k)
	var own := RULES.keys().any(got) or ["rounds", "rounds_principal", "rounds_titulo", "empate"].any(got)
	if not own:
		return
	var rg: Dictionary = out.get_or_add("regras", {"nome": "Regras unificadas", "rounds": [3, 5]})
	for k: String in RULES:
		if data.has(k):
			rg[RULES[k]] = data[k]
	var n: Array = rg.get("rounds", [3, 5])
	rg["rounds"] = [int(data.get("rounds", n[0])), int(data.get("rounds_titulo", n[1])), int(data.get("rounds_principal", n[2] if n.size() > 2 else data.get("rounds", n[0])))]
	if data.has("empate"):
		rg["sem_empate"] = data.empate == "titulo"
		rg["decisao_obrigatoria"] = data.empate == "nunca"
	rg["nome"] = "Regras da casa"
	# As frases de fábrica falam do regulamento antigo.
	rg["extra"] = []


## A ficha do Mundo real, com o que o jogador mudou nela.
static func worn(source: Dictionary) -> Dictionary:
	_read()
	var id := String(source.get("id", ""))
	if not _own.has(id):
		return source
	if not _worn.has(id):
		_worn[id] = dress(source, _own[id])
	return _worn[id]


## Esta casa tem alguma coisa do jogador que aparece? O UFC do Mundo real só sai da identidade de fábrica assim.
static func touched(id: String) -> bool:
	_read()
	return _own.has(id)


## O pacote visual do UFC real: só o que foi mudado passa por cima do de fábrica.
static func paint(out: Dictionary, e: Dictionary) -> void:
	var mine: Array = e.get("propria", [])
	var was := out.duplicate()
	var sheet := e.duplicate()
	if not ["peso", "largura", "inclina"].any(func(k: String) -> bool: return k in mine):
		sheet.erase("letra")
	RealOrgs.look(out, sheet)
	for it: Array in [["accent", ["destaque"]], ["panel", ["painel"]], ["stripe", ["listra", "destaque"]], ["cut", ["corte"]], ["pattern", ["textura"]], ["channel", ["canal"]],
			["motto", ["lema"]], ["belt", ["couro", "metal", "pedra", "modelo"]], ["tv", ["tv"]]]:
		if not (it[1] as Array).any(func(k: String) -> bool: return k in mine):
			if was.has(it[0]):
				out[it[0]] = was[it[0]]
			else:
				out.erase(it[0])


## A casa de uma liga, para o desenho do logo montado (LogoArt).
static func who(e: Dictionary) -> Dictionary:
	var c: Dictionary = e.get("cores", {})
	var towns_: Array = e.get("cidades", [])
	return {"nome": String(e.get("completo", "")), "sigla": String(e.get("sigla", "")), "cidade": String(towns_[0][0]) if not towns_.is_empty() else String(e.get("cidade", "")),
		"c1": Color(String(c.get("painel", "#101216"))), "c2": Color(String(c.get("destaque", "#D20A0A")))}


## O escudo que o jogador pôs, ou nulo. `white`: a versão de uma cor só, para a lona e a marca-d'água.
static func crest(e: Dictionary, white := false) -> Texture2D:
	if e.get("logo_art") is Dictionary and not (e.logo_art as Dictionary).is_empty():
		return LogoArt.texture(e.logo_art, who(e), 512, 2, false, white)
	var image := String(e.get("escudo", ""))
	if image == "":
		return null
	var key := image + ("|b" if white else "")
	if not _crests.has(key):
		var img := WorkshopImages.picture(image)
		if img != null:
			img = img.duplicate()
			img.convert(Image.FORMAT_RGBA8)
			if white:
				WorkshopImages.clear_ground(img)
				for y in img.get_height():
					for x in img.get_width():
						img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
			img.generate_mipmaps()
		_crests[key] = ImageTexture.create_from_image(img) if img != null else null
	return _crests[key]


# --- Ensaio ------------------------------------------------------------------------------------

## A identidade de uma ficha que ainda não vale em lugar nenhum, para o palco da Oficina. `id`: a casa que ela veste.
static func rehearse(data: Dictionary, id := "", fict := true) -> Dictionary:
	var e := factory(id, fict) if id != "" else {"id": "oficina", "site": "", "cores": {}, "regras": {"nome": "Regras unificadas", "rounds": [3, 5]}}
	e = dress(e, DesignSpec.full(fields(), data))
	e["rascunho"] = true
	var title := String(data.get("nome", ""))
	var short := String(data.get("sigla", ""))
	title = title if title != "" else I18n.t("Sua liga")
	short = short if short != "" else I18n.t("LIGA")
	if e.has("alias"):
		e["alias"] = title
	e["completo"] = title
	e["sigla"] = short
	var c: Dictionary = e.cores
	var seal := MirrorMarks.mark(id) if fict and id != "" else {"sub": "", "f": {"inclinada": "placa", "chanfro": "escudo", "ponta": "losango"}.get(e.corte, "circulo"), "m": "cinturao", "mc": "c3",
		"ink": "#FFFFFF", "r1": title, "r2": "MMA"}
	seal.merge({"s": short, "c1": c.painel, "c2": c.destaque, "c3": c.destaque}, true)
	e["marca"] = seal
	return {"key": "oficina", "name": title, "logo": short, "c1": Color(String(c.destaque)), "c2": Color(String(c.painel)), "mark": seal, "sheet": e, "mirror": e.get("mirror", false)}


# --- Guardar -----------------------------------------------------------------------------------

static func _read() -> void:
	if _loaded:
		return
	_loaded = true
	_own = {}
	if not FileAccess.file_exists(FILE):
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if raw is Dictionary:
		for id: Variant in raw:
			if id is String and not _source(id).is_empty():
				var data := clean(raw[id])
				if not data.is_empty():
					_own[id] = data


## A ficha `data` passa a valer na casa `id`; vazia, a de fábrica volta. Devolve o motivo da recusa ou "".
static func put_on(id: String, data: Dictionary, fict: bool, w: GameWorld = null) -> String:
	var plain := described(factory(id, fict))
	var mine := {}
	var good := clean(data)
	for k: String in good:
		if k in ["nome", "sigla", "evento", "canal"] and String(good[k]) == "":
			continue
		if not plain.has(k) or str(plain[k]) != str(good[k]) and not DesignSpec.same(plain[k], good[k]):
			mine[k] = good[k]
	var why := ""
	if fict:
		why = AthleteEdit.in_step(w, _to_pack.bind(id, mine)) if w != null else _to_pack(id, mine)
	else:
		_read()
		if mine.is_empty():
			_own.erase(id)
		else:
			_own[id] = mine
		DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		if file == null or not file.store_string(JSON.stringify(_own)):
			why = ModPacks.NO_ROOM
	ModPacks.refresh()
	if w != null:
		for b: Bout in w.bouts.values():
			if b.status == "marcada" and w.event(b.event_id) != null and String(RealOrgs.of(Promotions.identity(w, w.event(b.event_id))).get("id", "")) == id:
				Promotions.fit_rounds(w, b)
	return why


static func _to_pack(id: String, mine: Dictionary) -> String:
	var pack := ModBuilder.working()
	if pack == "":
		return "Remova um pacote antes de criar outro."
	if not ModPacks.takes(ModPacks.installed(pack), "ligas"):
		ModPacks.set_part(pack, "ligas", true)
	var code := String(MirrorBrands.BRANDS[id][2])
	var row := {}
	var rest := mine.duplicate()
	for pair: Array in ROW:
		if rest.has(pair[0]) and String(rest[pair[0]]) != "":
			row[pair[1]] = rest[pair[0]]
			rest.erase(pair[0])
	var why := ModBuilder.edit(pack, "ligas", code, row)
	if why != "":
		return why
	if not ModBuilder.dress(pack, code, KIND, portable(pack, rest)):
		return "" if rest.is_empty() else ModPacks.NO_ROOM
	return ""


## Num pacote, o filtro, as câmeras e a transmissão do jogador vão junto: o "meu:" daqui não existe em outro aparelho.
static func portable(pack: String, data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	for kind: String in ["transmissao", "filtro", "camera"]:
		if String(out.get(kind, "")).begins_with("meu:"):
			var row := Workshop.find(kind, out[kind])
			var key := ModBuilder.add_creation(pack, kind, row.nome, row.dados) if not row.is_empty() else ""
			if key != "":
				out[kind] = "pacote:%s/%s" % [pack, key]
	return out


## Os nomes mudaram ou um pacote entrou: tudo é lido de novo no próximo uso.
static func forget() -> void:
	_worn = {}
	_crests = {}
	_names = {}
	_names_re = null
	_said = {}
	_loaded = false


# --- O nome no Mundo real ----------------------------------------------------------------------

## Como no pacote de mods, o nome da casa troca só na tela: o save e as regras continuam com o de origem.
static func named(text: String) -> String:
	_read()
	if _own.is_empty():
		return text
	if _names_re == null:
		for name: String in RealOrgs.doc().get("orgs", {}):
			var e: Dictionary = RealOrgs.doc().orgs[name]
			var to := String((_own.get(e.id, {}) as Dictionary).get("nome", ""))
			if to != "":
				_names[name] = to
				_names[String(e.get("completo", name))] = to
		_names_re = MirrorBrands._pattern(_names) if not _names.is_empty() else RegEx.new()
	if _names.is_empty():
		return text
	if not _said.has(text):
		if _said.size() >= 4096:
			_said.clear()
		_said[text] = MirrorBrands._apply(text, _names_re, _names)
	return _said[text]
