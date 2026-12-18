class_name RealOrgs
extends RefCounted
## Competições de verdade do Mundo real (3.13.0). Com o Mundo real ligado, cada organização com
## nome real (Cage Warriors, KSW, RIZIN, Jungle Fight...) passa a usar a ficha pesquisada no site
## dela (data/world/competicoes_reais.json): cores, letra, menu, logo oficial, canal, patrocínio,
## formato do nome das noites, numeração, regulamento e estrutura. Fora do Mundo real nada aqui
## responde e o jogo segue com as marcas inventadas. Nada aqui gasta RNG.
##
## Os logos ficam em assets/brand/real/<id>.png (cor original), <id>_branco.png (silhueta branca
## para lona, cinturão e marca d'água) e <id>_claro.png (só nos logos escuros: os cinzas invertidos
## para aparecer sobre o painel escuro da TV). Origem de cada um em assets/brand/real/FONTES.md.

const PATH := "res://data/world/competicoes_reais.json"
const LOGO_DIR := "res://assets/brand/real/"
## Família do placar de TV (CompetitionTV) pelo nome usado na ficha.
const TV := {"escudo": 0, "ouro": 1, "bilhete": 2, "asas": 3, "faixa": 4, "medalha": 5, "fina": 6}
## O que cada aba do menu mostra.
const TABS := ["eventos", "campeoes", "atletas", "regras", "sobre"]
const STAGE := {"octogono": "Octógono", "gaiola": "Gaiola", "circular": "Gaiola circular", "ringue": "Ringue com cordas",
	"decagono": "Gaiola de 10 lados", "hexagono": "Gaiola de 6 lados"}

static var _doc: Dictionary = {}
static var _tex := {}


static func doc() -> Dictionary:
	if _doc.is_empty():
		_doc = DataDB._load(PATH)
	return _doc


static func active() -> bool:
	return RealWorld.active()


## Ficha da organização pelo nome usado no jogo ("KSW", "Cage Warriors", "ONE Championship").
static func of_name(name: String) -> Dictionary:
	if not active() or name == "":
		return {}
	return ((doc().get("orgs", {}) as Dictionary).get(name, {}) as Dictionary)


## Nome da organização pelo código do elenco (vida.liga_real): o campo "elenco" da ficha ou, sem
## ele, o "id" ("cw", "lfa", "brave"). "" quando nenhuma casa usa o código.
static func name_of_roster(code: String) -> String:
	if code == "":
		return ""
	var orgs: Dictionary = doc().get("orgs", {})
	for nm: String in orgs:
		var e: Dictionary = orgs[nm]
		if String(e.get("elenco", e.get("id", ""))) == code:
			return nm
	return ""


## Ficha de uma identidade (Promotions.identity, ident_of_name, circuit_ident). O UFC fica com a
## identidade própria do jogo: daqui ele só leva o menu e a estrutura.
static func of(ident: Dictionary) -> Dictionary:
	if not active() or ident.is_empty():
		return {}
	var key := String(ident.get("key", ""))
	if key in ["org", "rival", "reality", "lgc"]:
		return {}
	if key == "ufc":
		return of_name("UFC")
	return of_name(String(ident.get("name", "")))


static func has(ident: Dictionary) -> bool:
	return not of(ident).is_empty()


static func color(e: Dictionary, k: String, fallback: Color = Color.BLACK) -> Color:
	var c: Dictionary = e.get("cores", {})
	return Color(String(c[k])) if c.has(k) else fallback


# --- Identidade -------------------------------------------------------------------------------

## As cores da casa na identidade: c1 = destaque do site, c2 = o painel escuro. O UFC não muda.
static func dress(ident: Dictionary) -> Dictionary:
	if ident.is_empty() or String(ident.get("key", "")) == "ufc":
		return ident
	var e := of(ident)
	if e.is_empty():
		return ident
	ident["c1"] = color(e, "destaque", ident.get("c1", Color.RED))
	ident["c2"] = color(e, "painel", ident.get("c2", Color.BLACK))
	ident["real"] = String(e.get("id", ""))
	if ident.has("mark"):
		ident["mark"] = mark_dict(e, ident["mark"])
	return ident


## Marca desenhada (PromoMarks) das promoções reais que ainda não têm logo: palavra nas cores
## do site, sem o símbolo inventado.
static func mark_dict(e: Dictionary, mk: Dictionary) -> Dictionary:
	var out := mk.duplicate()
	out["f"] = "palavra"
	out["c1"] = color(e, "painel").to_html(false)
	out["c2"] = color(e, "destaque").to_html(false)
	out["c3"] = color(e, "destaque").to_html(false)
	out["ink"] = "#FFFFFF"
	return out


## Pacote de identidade (OrgLook) a partir da ficha.
static func look(out: Dictionary, e: Dictionary) -> void:
	var accent := color(e, "destaque", Color.WHITE)
	var panel := color(e, "painel", Color("#111111"))
	out["accent"] = accent
	out["panel"] = panel
	out["stripe"] = color(e, "destaque2", accent) if color(e, "destaque2", accent).get_luminance() > 0.08 else accent
	if String(e.get("corte", "")) != "":
		out["cut"] = String(e["corte"])
	if String(e.get("textura", "")) != "":
		out["pattern"] = String(e["textura"])
	# Sem canal ou lema pesquisado, nada inventado: o que era do circuito fictício sai.
	out["channel"] = String(e.get("canal", ""))
	out["motto"] = String(e.get("lema", ""))
	var belt: Array = e.get("cinturao", [])
	if belt.size() >= 4:
		out["belt"] = {"strap": Color(String(belt[0])), "metal": Color(String(belt[1])), "gem": Color(String(belt[2])), "plate": String(belt[3])}
	else:
		var plate := String((out.get("belt", {}) as Dictionary).get("plate", "redonda"))
		out["belt"] = {"strap": panel.darkened(0.35), "metal": Color("#D4B15A"), "gem": accent, "plate": plate}
	out["real"] = e
	out["letra"] = e.get("letra", [])
	if e.has("tv"):
		out["tv"] = String(e["tv"])


## Letra dos títulos: a Saira mais parecida com a letra do site (peso, largura, inclinação).
static func font(e: Dictionary) -> Font:
	var spec: Array = e.get("letra", [])
	if spec.size() < 2:
		return null
	var k := "F|%s" % str(spec)
	if not _tex.has(k):
		var f := BrandLogo.saira(float(spec[0]), float(spec[1]))
		var slant := float(spec[2]) if spec.size() > 2 else 0.0
		if slant != 0.0:
			f.variation_transform = Transform2D(Vector2(1, 0), Vector2(slant, 1), Vector2.ZERO)
		_tex[k] = f
	return _tex[k]


# --- Logos ------------------------------------------------------------------------------------

static func has_logo(e: Dictionary) -> bool:
	return String(e.get("logo", "")) != "" and ResourceLoader.exists(LOGO_DIR + String(e["logo"]) + ".png")


## O logo oficial: "cor" (original), "branco" (silhueta) ou "escuro" (o que aparece sobre fundo
## escuro: o original, ou a versão de cinzas invertidos dos logos pretos).
static func logo(e: Dictionary, variant: String = "cor") -> Texture2D:
	if not has_logo(e):
		return null
	var base := LOGO_DIR + String(e["logo"])
	var path := base + ".png"
	match variant:
		"branco":
			path = base + "_branco.png"
		"escuro":
			if ResourceLoader.exists(base + "_claro.png"):
				path = base + "_claro.png"
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## Logos brancos (feitos para fundo escuro): na lona clara saem na cor do painel da casa.
const WHITE_LOGOS := ["pfl", "one", "lfa", "efc", "eternal", "cffc", "superior", "tuffnuff"]


## O logo pintado na lona clara e a tinta dele.
static func canvas_logo(e: Dictionary) -> Array:
	if String(e.get("logo", "")) in WHITE_LOGOS:
		return [logo(e, "branco"), Color(color(e, "painel", Color("#111111")), 0.8)]
	return [logo(e, "cor"), Color(1, 1, 1, 0.85)]


## O logo que aparece sobre o fundo `bg` e a tinta dele: sobre fundo escuro, o original (ou a
## versão clara dos logos pretos); sobre fundo claro, o original, e os logos brancos na tinta do site.
static func logo_on(e: Dictionary, bg: Color) -> Array:
	if not has_logo(e):
		return []
	if bg.get_luminance() < 0.5:
		return [logo(e, "escuro"), Color.WHITE]
	if String(e.get("logo", "")) in WHITE_LOGOS:
		return [logo(e, "branco"), color(e, "tinta", Color("#111111"))]
	return [logo(e, "cor"), Color.WHITE]


## O ícone quadrado (quando o site tem um), senão o logo.
static func icon(e: Dictionary) -> Texture2D:
	var ic := String(e.get("icone", ""))
	if ic != "" and ResourceLoader.exists(LOGO_DIR + ic + ".png"):
		var path := LOGO_DIR + ic + ".png"
		if not _tex.has(path):
			_tex[path] = load(path)
		return _tex[path]
	return logo(e)


## Fundo em que o logo original foi feito para aparecer (o selo do diretório).
static func logo_ground(e: Dictionary) -> Color:
	if String(e.get("logo_fundo", "")) != "":
		return Color(String(e["logo_fundo"]))
	return color(e, "painel", Color("#111111"))


# --- Noites -----------------------------------------------------------------------------------

## O nome da noite como a casa escreve ("CW 218: Dublin", "XTB KSW 125", "RIZIN.55"). O nome
## guardado no save continua "Cage Warriors 218".
static func event_title(e: Dictionary, ev_name: String, city: String) -> String:
	var fmt := String(e.get("evento", ""))
	if fmt == "":
		return ev_name
	var digits := ev_name.substr(ev_name.rstrip("0123456789").length())
	if digits == "":
		return ev_name
	# {n3}: a casa escreve o número com três dígitos ("LUX 065", "ROAD FC 080").
	return fmt.format({"n": digits, "n3": digits.pad_zeros(3), "cidade": city})


static func hashtag(e: Dictionary, ev_name: String) -> String:
	var fmt := String(e.get("hashtag", ""))
	var digits := ev_name.substr(ev_name.rstrip("0123456789").length())
	return fmt.format({"n": digits, "n3": digits.pad_zeros(3)}) if fmt != "" and digits != "" else ""


## O nome da noite para a tela (Mundo real) a partir de uma noite qualquer.
static func title_of(w: GameWorld, ev: FightEvent) -> String:
	if ev == null or not active():
		return ev.name if ev != null else ""
	var e := of(Promotions.identity(w, ev))
	return event_title(e, ev.name, ev.city) if not e.is_empty() else ev.name


## A próxima noite numerada de uma organização (0: a numeração do jogo).
static func number_of(name: String) -> int:
	return int(((doc().get("orgs", {}) as Dictionary).get(name, {}) as Dictionary).get("numero", 0))



## Onde a organização real monta a noite: sorteio próprio pelos pesos de `cidades` (as cidades
## das noites de 2025/2026), para o sorteio do mundo andar igual. Vazio: a cidade do jogo.
static func pick_city(name: String, seed_v: int) -> Array:
	var list: Array = ((doc().get("orgs", {}) as Dictionary).get(name, {}) as Dictionary).get("cidades", [])
	if list.is_empty():
		return []
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var total := 0.0
	for c: Array in list:
		total += float(c[2])
	var x := r.randf() * total
	for c: Array in list:
		x -= float(c[2])
		if x <= 0.0:
			return [String(c[0]), String(c[1])]
	return [String((list.back() as Array)[0]), String((list.back() as Array)[1])]

# --- Regulamento ------------------------------------------------------------------------------

## As regras da casa por cima das regras do jogo (Promotions.rules).
static func apply_rules(r: Dictionary, e: Dictionary) -> Dictionary:
	var rg: Dictionary = e.get("regras", {})
	if rg.is_empty():
		return r
	var stage := String(rg.get("palco", "octogono"))
	r["cage"] = stage != "ringue"
	r["circle"] = stage == "circular" and bool(r.get("circle", true))
	if stage == "circular" and not bool(r.get("cage", true)):
		r["circle"] = false
	r["stage"] = stage
	r["elbows"] = bool(rg.get("cotovelos", true))
	r["ground_knees"] = bool(rg.get("joelho_chao", false))
	r["soccer"] = bool(rg.get("chute_chao", false))
	r["judging"] = String(rg.get("julgamento", "round"))
	r["weigh"] = String(rg.get("pesagem", "vespera"))
	r["name"] = String(rg.get("nome", r.get("name", "")))
	r["var"] = bool(rg.get("var", false))
	r["miss_point"] = bool(rg.get("ponto_peso", false))
	r["card"] = bool(rg.get("cartao", false))
	r["no_draw"] = bool(rg.get("sem_empate", false))
	# Decisão obrigatória em qualquer luta (DEEP): juiz nunca dá empate.
	r["forced"] = bool(rg.get("decisao_obrigatoria", false))
	r["rounds"] = rg.get("rounds", [3, 5])
	r["extra"] = rg.get("extra", [])
	r["real"] = String(e.get("id", ""))
	return r


## Frases do regulamento real, além das que o jogo já escreve.
static func rule_lines(r: Dictionary) -> Array:
	var out: Array = []
	if bool(r.get("soccer", false)):
		out.append("Chute de futebol e pisão em quem está no chão")
	if bool(r.get("miss_point", false)):
		out.append("Quem perde o peso começa com 1 ponto a menos")
	if bool(r.get("var", false)):
		out.append("Árbitro pode rever o lance no vídeo")
	if bool(r.get("card", false)):
		out.append("Cartão amarelo por falta ou passividade")
	if bool(r.get("forced", false)):
		out.append("Juízes sempre apontam um vencedor")
	elif bool(r.get("no_draw", false)):
		out.append("Disputa de título não termina empatada")
	var rounds: Array = r.get("rounds", [])
	if rounds.size() >= 2:
		if int(rounds[0]) == int(rounds[1]):
			out.append("%d rounds de 5 minutos, com ou sem cinturão" % int(rounds[0]))
		else:
			out.append("%d rounds; %d na disputa de cinturão" % [int(rounds[0]), int(rounds[1])])
		if rounds.size() >= 3 and int(rounds[2]) != int(rounds[0]):
			out.append("Luta principal em %d rounds, mesmo sem cinturão" % int(rounds[2]))
	return out


## Quantos rounds a luta tem pelo regulamento da casa: [normal, título, luta principal sem
## título]. Cinturão, interino e BMF contam como título. As lutas das ligas (PFL e ONE no
## jogo) seguem o formato da temporada. 0: sem regulamento real, fica o que o jogo marcou.
static func rounds_for(r: Dictionary, b: Bout) -> int:
	var rounds: Array = r.get("rounds", [])
	if String(r.get("real", "")) == "" or rounds.is_empty() or b.lg != "":
		return 0
	if b.title or b.interim or b.bmf or b.belt != "":
		return int(rounds[1]) if rounds.size() >= 2 else int(rounds[0])
	if b.main_event and rounds.size() >= 3:
		return int(rounds[2])
	return int(rounds[0])


## Onde a luta acontece, com o nome que o site usa.
static func stage_name(r: Dictionary) -> String:
	if r.has("stage"):
		return String(STAGE.get(String(r["stage"]), "Octógono"))
	return "Gaiola circular" if r.get("circle", false) else ("Octógono" if bool(r.get("cage", true)) else "Ringue com cordas")
