class_name RealOrgs
extends RefCounted
## Competições de verdade do Mundo real (3.13.0). Com o Mundo real ligado, cada organização com
## nome real (Cage Warriors, KSW, RIZIN, Jungle Fight...) passa a usar a ficha pesquisada no site
## dela (data/world/competicoes_reais.json): cores, letra, menu, identidade visual, canal, patrocínio,
## formato do nome das noites, numeração, regulamento e estrutura. Fora do Mundo real nada aqui
## responde e o jogo segue com as marcas inventadas. Nada aqui gasta RNG.
##
## Os logos importados ficam em assets/brand/real/<id>.png (cor original), <id>_branco.png (silhueta branca
## para lona, cinturão e marca d'água) e <id>_claro.png (só nos logos escuros: os cinzas invertidos
## para aparecer sobre o painel escuro da TV). Origem de cada um em assets/brand/real/FONTES.md.

const PATH := "res://data/world/competicoes_reais.json"
const LOGO_DIR := "res://assets/brand/real/"
const LETTERING := preload("res://scripts/ui/brand/real_lettering.gd")
## Arquivos verificados após o levantamento da ficha esportiva.
const EXTRA_LOGOS := ["ares", "cagedsteel", "cagetitans", "fen", "fightnights",
	"fightstar", "fury", "levels", "roadfc", "sft", "unified"]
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
	var original := MirrorBrands.real_name(name) if MirrorWorld.active() else name
	var source: Dictionary = (doc().get("orgs", {}) as Dictionary).get(original, {})
	return MirrorBrands.sheet(source) if MirrorWorld.active() else LeagueSheet.worn(source)


## Nome da organização pelo código do elenco (vida.liga_real): o campo "elenco" da ficha ou, sem
## ele, o "id" ("cw", "lfa", "brave"). "" quando nenhuma casa usa o código.
static func name_of_roster(code: String) -> String:
	if code == "":
		return ""
	var orgs: Dictionary = doc().get("orgs", {})
	for nm: String in orgs:
		var e: Dictionary = orgs[nm]
		if String(e.get("elenco", e.get("id", ""))) == code:
			return MirrorBrands.name_of(nm) if MirrorWorld.active() else nm
	return ""


## Ficha de uma identidade (Promotions.identity, ident_of_name, circuit_ident). O UFC fica com a
## identidade própria do jogo: daqui ele só leva o menu e a estrutura.
static func of(ident: Dictionary) -> Dictionary:
	# A casa que está sendo montada na Oficina traz a ficha dela.
	if ident.has("sheet"):
		return ident.sheet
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
	# Destaques extraídos das artes novas. A ficha esportiva e o espelho ficam intactos.
	if k == "destaque" and not e.get("mirror", false) and not "destaque" in e.get("propria", []):
		match String(e.get("id", "")):
			"cagedsteel": return Color("#FD5100")
			"fen": return Color("#E42320")
	var c: Dictionary = e.get("cores", {})
	return Color(String(c[k])) if c.has(k) else fallback


# --- Identidade -------------------------------------------------------------------------------

## As cores da casa na identidade: c1 = destaque do site, c2 = o painel escuro. O UFC não muda.
static func dress(ident: Dictionary) -> Dictionary:
	if ident.is_empty():
		return ident
	var e := of(ident)
	if ident.get("key") == "ufc" and not MirrorWorld.active():
		for it: Array in [["destaque", "c1"], ["painel", "c2"]]:
			if it[0] in e.get("propria", []):
				ident[it[1]] = color(e, it[0])
		return ident
	if e.is_empty():
		return ident
	ident["c1"] = color(e, "destaque", ident.get("c1", Color.RED))
	ident["c2"] = color(e, "painel", ident.get("c2", Color.BLACK))
	ident["real"] = String(e.get("id", ""))
	if e.get("mirror", false) and not e.has("rascunho"):
		ident["name"] = e.alias
		ident["logo"] = e.sigla
		ident["mirror"] = true
	if ident.has("mark"):
		ident["mark"] = mark_dict(e, ident["mark"])
	return ident


## Marca desenhada (PromoMarks) das promoções reais que ainda não têm logo: palavra nas cores
## do site, sem o símbolo inventado.
static func mark_dict(e: Dictionary, mk: Dictionary) -> Dictionary:
	if e.has("marca"):
		return e.marca
	if e.get("mirror", false):
		return MirrorMarks.mark(e.id)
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

static func _logo_id(e: Dictionary) -> String:
	var id := String(e.get("id", ""))
	return id if id in EXTRA_LOGOS else String(e.get("logo", ""))


static func has_logo(e: Dictionary) -> bool:
	var id := String(e.get("id", ""))
	if LeagueSheet.crest(e) != null:
		return true
	if e.get("mirror", false):
		return MirrorBrands.BRANDS.has(id)
	if id == "ufc":
		return ResourceLoader.exists(OrgMarks._UFC_RED_PATH)
	if id in LETTERING.IDS:
		return true
	var code := _logo_id(e)
	return code != "" and ResourceLoader.exists(LOGO_DIR + code + ".png")


## Original ou letreiro autoral. "escuro" é para TV, "lona" é para
## fundo claro e "branco" é a versão monocromática para tingir.
static func logo(e: Dictionary, variant: String = "cor") -> Texture2D:
	if not has_logo(e):
		return null
	var own := LeagueSheet.crest(e, variant == "branco")
	if own != null:
		return own
	if e.get("mirror", false):
		return MirrorMarks.texture(e.id, variant, e.get("marca", {}))
	var id := String(e.get("id", ""))
	if id in LETTERING.IDS:
		var key := "lettering|" + id + "|" + ("cor" if variant == "escuro" else variant)
		if not _tex.has(key):
			_tex[key] = LETTERING.texture(e, variant)
		return _tex[key]
	var base := LOGO_DIR + _logo_id(e)
	var path := base + ".png"
	if id == "ufc":
		path = OrgMarks._UFC_WHITE_PATH if variant in ["branco", "escuro"] else OrgMarks._UFC_RED_PATH
	elif variant == "branco":
		path = base + "_branco.png"
	elif variant == "escuro" and ResourceLoader.exists(base + "_claro.png"):
		path = base + "_claro.png"
	elif variant == "lona" and ResourceLoader.exists(base + "_escuro.png"):
		path = base + "_escuro.png"
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


## Marcas preparadas para fundo escuro. Em papel e lona claros exigem tinta escura.
const WHITE_LOGOS := ["pfl", "one", "lfa", "efc", "eternal", "cffc", "superior",
	"tuffnuff", "fightnights", "fightstar", "ares", "cw", "thunder", "uwc"]
const GOLD_LOGOS := ["brave", "clanwars", "lux"]


static func _paper(e: Dictionary) -> Array:
	var code := _logo_id(e)
	if code in GOLD_LOGOS:
		return [logo(e, "branco"), Color("#845418")]
	if code in WHITE_LOGOS:
		var ink := color(e, "tinta", Color("#111111"))
		if ink.get_luminance() > 0.35:
			ink = color(e, "painel", Color("#111111"))
		return [logo(e, "branco"), ink]
	return [logo(e, "lona"), Color.WHITE]


static func canvas_logo(e: Dictionary) -> Array:
	if e.get("mirror", false) or LeagueSheet.crest(e) != null:
		return [logo(e, "cor"), Color(1, 1, 1, 0.85)]
	var pair := _paper(e)
	pair[1] = Color(pair[1], 0.85)
	return pair


static func logo_on(e: Dictionary, bg: Color) -> Array:
	if not has_logo(e):
		return []
	if bg.get_luminance() < 0.5:
		return [logo(e, "escuro"), Color.WHITE]
	if e.get("mirror", false) or LeagueSheet.crest(e) != null:
		return [logo(e, "cor"), Color.WHITE]
	return _paper(e)


## O ícone quadrado (quando o site tem um), senão o logo.
static func icon(e: Dictionary) -> Texture2D:
	if e.get("mirror", false) or LeagueSheet.crest(e) != null:
		return logo(e)
	var ic := String(e.get("icone", "fightstar_icone" if e.get("id") == "fightstar" else ""))
	if ic != "" and ResourceLoader.exists(LOGO_DIR + ic + ".png"):
		var path := LOGO_DIR + ic + ".png"
		if not _tex.has(path):
			_tex[path] = load(path)
		return _tex[path]
	return logo(e)


## Fundo em que o logo original foi feito para aparecer (o selo do diretório).
static func logo_ground(e: Dictionary) -> Color:
	if not e.get("mirror", false) and e.get("id") in ["roadfc", "levels", "unified"]:
		return Color("#F4F5F7")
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


## O nome interno continua estável para a numeração, a busca e os saves antigos.
## A chamada acompanha a principal oficial, inclusive se o presidente trocar o card.
static func main_line(w: GameWorld, ev: FightEvent) -> String:
	for b: Bout in Card.bouts(w, ev):
		if not b.main_event or b.status not in ["marcada", "feita"]:
			continue
		var a := w.fighter(b.a)
		var z := w.fighter(b.b)
		if a == null or z == null:
			return ""
		var names := [a.short_name(), z.short_name()]
		if names[0] == names[1]:
			names = [a.display_name(), z.display_name()]
		var number := 1
		for h: Dictionary in a.history:
			if int(h.get("opp", -1)) == z.id and int(h.get("week", ev.week)) < ev.week and h.get("method") != "SR":
				number += 1
		var line := "%s vs %s" % names + (" %d" % number if number > 1 else "")
		# Depois da criação, o próprio atleta já usa o sobrenome do espelho.
		return MirrorWorld.mask(line) if MirrorWorld.is_mirror(w) and not MirrorWorld.ready() else line
	return ""


## No histórico, a chamada gravada na noite prevalece sobre alterações futuras.
static func history_title(w: GameWorld, entry: Dictionary) -> String:
	var name := String(entry.get("event", ""))
	if entry.has("bill"):
		return String(entry.bill)
	var bout := w.bout(int(entry.get("bout", -1)))
	if bout != null and bout.week == int(entry.get("week", -1)):
		var ev := w.event(bout.event_id)
		if ev != null and name == ev.name:
			return title_of(w, ev)
	return name


## Créditos da simulação, restritos à transmissão real do UFC.
static func announcer(w: GameWorld, ev: FightEvent) -> String:
	if ev == null or MirrorWorld.is_mirror(w) or not RealWorld.is_real(w) or Promotions.org_key(w, ev) != "ufc":
		return ""
	return "Bruce Buffer" if ev.ppv else "Joe Martinez"


static func analyst(w: GameWorld, ev: FightEvent) -> String:
	if ev != null and ev.ppv and ev.nation == "USA" and announcer(w, ev) != "":
		return "Joe Rogan"
	return ""


static func crew(w: GameWorld, ev: FightEvent) -> String:
	var caller := announcer(w, ev)
	if caller == "":
		return ""
	var names := I18n.t("Octógono · %s") % caller
	var desk := analyst(w, ev)
	if desk != "":
		names += "    /    " + I18n.t("Comentários · %s") % desk
	return names


## Nos cartazes que já têm os dois nomes em destaque, exibe apenas a série.
static func title_of(w: GameWorld, ev: FightEvent, with_main := true) -> String:
	var title := _title_of(w, ev, with_main)
	if not MirrorWorld.is_mirror(w):
		return title
	# Os registros antigos podem incluir os atletas no nome salvo. No calendário
	# vivo, main_line já leu os atletas do mundo e só a marca precisa de tradução.
	if ev != null and ev.week >= 0 and MirrorWorld.ready():
		return MirrorBrands.mask(title)
	return MirrorWorld.mask(title)


static func _title_of(w: GameWorld, ev: FightEvent, with_main: bool) -> String:
	if ev == null:
		return ""
	if w == null or ev.week < 0:
		return ev.name
	var series := MirrorBrands.unmask(ev.name) if MirrorWorld.is_mirror(w) else ev.name
	var ufc := ev.tier == 2 and series.begins_with("UFC ") and Promotions.org_key(w, ev) == "ufc"
	if not ufc and not active():
		return ev.name
	var e := of_name("UFC") if ufc and active() else ({} if ufc else of(Promotions.identity(w, ev)))
	if not ufc and (e.is_empty() or e.get("historica", false)):
		return ev.name
	var id := "ufc" if ufc else String(e.get("id", ""))
	var digits := ev.name.substr(ev.name.rstrip("0123456789").length())
	if digits.is_empty():
		return ev.name
	var base := event_title(e, ev.name, ev.city)
	var main := main_line(w, ev) if with_main else ""
	# O formato que o jogador escreveu vale do jeito que está.
	if "evento" in e.get("propria", []):
		return event_title(e, ev.name, ev.city).strip_edges().trim_suffix(":") + (": " + main if main != "" else "")
	match id:
		"ufc":
			main = main.replace(" vs ", " vs. ")
			if series.begins_with("UFC Fight Night "):
				if main != "":
					return "UFC Fight Night: " + main
				return "UFC Fight Night" if ev.city == "" else "UFC Fight Night · " + ev.city
		"pfl":
			var phase := Leagues.stage_of(ev)
			var city := "PFL " + ev.city if ev.city != "" else "PFL"
			if phase != "" and series.contains("World Tournament"):
				var leg := "Finais" if phase == "f" else String(Leagues.STAGE_NAMES[phase])
				var cup := "World Cup" if MirrorWorld.is_mirror(w) else "World Tournament"
				return "%s · %s %d · %s" % [city, cup, int(GameWorld.date_of(ev.week).year), I18n.t(leg)]
			var tour := series.rstrip("0123456789 ").strip_edges()
			base = tour + " · " + ev.city if tour in ["PFL MENA", "PFL Africa"] else city
		"one":
			# A série mensal e as edições numeradas possuem contadores distintos.
			base = ev.name
		"oktagon":
			if main == "" and ev.city != "":
				return base + ": " + ev.city
		"lfa", "lux":
			return base + (" – " + ev.city if ev.city != "" else "")
		"eternal":
			return ("Coral Fight" if MirrorWorld.is_mirror(w) else "Eternal") + " %s" % digits + (": " + ev.city if ev.city != "" else "")
		"unified":
			base = "Unified MMA " + digits
		"fmd":
			base = ("Lotus Circuit " if MirrorWorld.is_mirror(w) else "FMD") + digits
		"cw", "deep", "rizin", "roadfc", "jungle", "efc", "brave", "shooto", "thunder", "superior", "clanwars", "welovemma", "hex", "uaew", "uwc":
			return base.trim_suffix(": ")
	return base + (": " + main if main != "" else "")


## O vínculo regional é uma preferência esportiva. Contratos exclusivos têm precedência.
static func roster_code(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or not f.is_pro() or Rival.signed(f):
		return ""
	if Promotions.on_roster(w, f):
		return "ufc"
	match Leagues.org_of(f):
		"zen": return "one"
		"vfl": return "pfl"
	var org := String(f.vida.get("liga_real", ""))
	return "" if org in ["one", "pfl", "ufc"] else org


static func host_code(ev: FightEvent) -> String:
	if ev == null or ev.kind != "" or ev.tier >= 2 or not active():
		return ""
	var e := of_name(Promotions._series(ev))
	return String(e.get("elenco", e.get("id", "")))


## As casas regionais usam uma chave própria no livro de cinturões do save.
## Mantém isolados os títulos do UFC, das ligas e dos circuitos continentais.
const BELT_PREFIX := "regional/"
## As seis casas que guardam o cinturão na chave do circuito continental (saves anteriores).
const CONFED_BELT := {"cw": "UEFA", "lfa": "CONCACAF", "jungle": "CONMEBOL", "efc": "CAF", "brave": "AFC", "eternal": "OFC"}


static func belt_key(code: String, div: String) -> String:
	return Promotions.cont_key(String(CONFED_BELT.get(code, BELT_PREFIX + code)), div)


static func champion(w: GameWorld, code: String, div: String) -> Fighter:
	var f := w.fighter(int(w.cont_belts.get(belt_key(code, div), -1)))
	return f if f != null and f.division == div and roster_code(w, f) == code else null


## Quando duas fichas da casa se encontram, a defesa do campeão tem
## prioridade. Uma vaga só abre disputa entre profissionais experientes.
static func regional_belt(w: GameWorld, ev: FightEvent, a: Fighter, b: Fighter) -> String:
	if ev.tier != 0 or not w.event_counters.has("_circuitos_reais") or a.division != b.division:
		return ""
	var code := host_code(ev)
	if code.is_empty() or not belt_key(code, a.division).begins_with(BELT_PREFIX):
		return ""
	if roster_code(w, a) != code or roster_code(w, b) != code:
		return ""
	var champ := champion(w, code, a.division)
	if champ != null:
		return BELT_PREFIX + code if champ == a or champ == b else ""
	if mini(int(a.record.w), int(b.record.w)) < 5 or mini(a.streak, b.streak) < 0:
		return ""
	for event: FightEvent in w.events.values():
		if event.done or event.tier != 0 or event.week < w.week or host_code(event) != code:
			continue
		for bout: Bout in Card.bouts(w, event):
			if bout.division == a.division and bout.belt == BELT_PREFIX + code and bout.status == "marcada":
				return ""
	return BELT_PREFIX + code


## Um desafiante acima do peso não leva o título. O campeão nessa situação
## perde a posse na balança, mesmo se vencer ou terminar empatado.
static func settle_belt(w: GameWorld, b: Bout, winner: int) -> void:
	var key := Promotions.cont_key(b.belt, b.division)
	var previous := int(w.cont_belts.get(key, -1))
	var missed: Array = b.weigh.get("missed", [])
	if previous in missed:
		w.cont_belts.erase(key)
	if winner < 0 or winner in missed or not b.has(winner) or b.result.get("method") == "SR" or b.result.get("overturned", false):
		return
	var f := w.fighter(winner)
	var code := b.belt.trim_prefix(BELT_PREFIX)
	if f == null or roster_code(w, f) != code:
		return
	w.cont_belts[key] = winner
	var rival := w.fighter(b.other(winner))
	var text := "%s %s o cinturão do %s (%s)." % [f.display_name(), "defende" if previous == winner else "conquista",
		name_of_roster(code), Matchmaker.division_name(b.division, true)]
	w.add_news("cinturao", text, [winner, b.other(winner)], w.is_user_fighter(f) or (rival != null and w.is_user_fighter(rival)))


## A próxima noite numerada de uma organização (0: a numeração do jogo).
static func number_of(name: String) -> int:
	if MirrorWorld.active():
		name = MirrorBrands.real_name(name)
	return int(((doc().get("orgs", {}) as Dictionary).get(name, {}) as Dictionary).get("numero", 0))



## Onde a organização real monta a noite: sorteio próprio pelos pesos de `cidades` (as cidades
## das noites de 2025/2026), para o sorteio do mundo andar igual. Vazio: a cidade do jogo.
static func pick_city(name: String, seed_v: int) -> Array:
	if MirrorWorld.active():
		name = MirrorBrands.real_name(name)
	var source: Dictionary = (doc().get("orgs", {}) as Dictionary).get(name, {})
	var list: Array = LeagueSheet.towns(LeagueSheet.of(String(source.get("id", "")), MirrorWorld.active())) if not source.is_empty() else []
	if list.is_empty():
		list = source.get("cidades", [])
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
	if "palco" in e.get("propria", []):
		r["circle"] = stage == "circular"
	r["propria"] = "chute_chao" in e.get("propria", []) or "ponto_peso" in e.get("propria", [])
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
	# O jogador escreveu os rounds desta casa: valem também nas lutas da temporada (PFL e ONE).
	r["rounds_own"] = ["rounds", "rounds_titulo", "rounds_principal"].any(func(k: String) -> bool: return k in e.get("propria", []))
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
	if String(r.get("real", "")) == "" or rounds.is_empty() or b.lg != "" and not r.get("rounds_own", false):
		return 0
	if b.title or b.interim or b.bmf or b.belt != "" or b.lg in ["zen:t", "vfl:f"]:
		return int(rounds[1]) if rounds.size() >= 2 else int(rounds[0])
	if b.main_event and rounds.size() >= 3:
		return int(rounds[2])
	return int(rounds[0])


## Onde a luta acontece, com o nome que o site usa.
static func stage_name(r: Dictionary) -> String:
	if r.has("stage"):
		return String(STAGE.get(String(r["stage"]), "Octógono"))
	return "Gaiola circular" if r.get("circle", false) else ("Octógono" if bool(r.get("cage", true)) else "Ringue com cordas")
