class_name MirrorBrands
extends RefCounted
## Identidade das ligas do mundo espelhado. A conversão é explícita: cada chamador
## escolhe o mundo, inclusive durante a criação de uma carreira antes de ativá-la.

# edicao_loja: inicio
const SERIES := {
	"UFC Fight Night": "VANTA Nightfall", "Contender Series": "VANTA Prospect Series",
	"PFL World Tournament": "SCL World Cup", "ONE Fight Night": "KAI Prime",
	"ONE Friday Fights": "KAI Friday Clash", "Road to UFC": "Road to VANTA",
	"UFC APEX": "VANTA Forum", "Meta APEX": "VANTA Forum",
}

## Código esportivo → nome no catálogo, nome espelhado, letreiro, linha secundária,
## forma, símbolo, painel, destaque e modelo de placar. O código nunca é salvo como sigla.
const BRANDS := {
	"ufc": ["UFC", "VANTA", "VANTA", "WORLD COMBAT", "palavra", "estrela", "#07172F", "#18D9D0", "faixa"],
	"pfl": ["Professional Fighters League", "Summit Combat League", "SCL", "SUMMIT", "escudo", "montanhas", "#261139", "#FF7747", "asas"],
	"one": ["ONE Championship", "KAI Championship", "KAI", "CHAMPIONSHIP", "palavra", "sol_disco", "#19142B", "#FF4D77", "medalha"],
	"cw": ["Cage Warriors", "Iron Ward", "WARD", "IRON", "escudo", "torres", "#152339", "#CCE842", "asas"],
	"jungle": ["Jungle Fight", "Onça Combat", "ONÇA", "COMBAT", "placa", "garras", "#102E26", "#FBC43F", "medalha"],
	"lfa": ["LFA", "Forge Alliance", "FORGE", "ALLIANCE", "hexagono", "bigorna", "#1C2238", "#FF633D", "faixa"],
	"efc": ["EFC", "Kudu Fighting", "KUDU", "FIGHTING", "losango", "chifres", "#183033", "#FBD983", "bilhete"],
	"brave": ["Brave CF", "Dune Crown", "DUNE", "CROWN", "circulo", "coroa", "#372314", "#FFC560", "medalha"],
	"eternal": ["Eternal MMA", "Coral Fight", "CORAL", "FIGHT", "octogono", "onda", "#102942", "#4CC6E8", "fina"],
	"ksw": ["KSW", "Husar Liga", "HUSAR", "LIGA", "placa", "asa", "#220E23", "#FC4359", "faixa"],
	"fen": ["FEN", "Bastion MMA", "BST", "BASTION", "escudo", "muralha", "#221617", "#E88A51", "ouro"],
	"oktagon": ["Oktagon MMA", "Volt Arena", "VOLT", "ARENA", "hexagono", "raio", "#17162D", "#AEE53B", "bilhete"],
	"aca": ["ACA", "Taiga Combat", "TAIGA", "COMBAT", "escudo", "pinheiros", "#08211C", "#72D69C", "asas"],
	"eagle": ["Eagle FC", "Orlan Pro", "ORLAN", "PRO", "placa", "falcao", "#1C242F", "#B1BAE7", "faixa"],
	"rizin": ["RIZIN", "KIBA", "KIBA", "JAPAN", "palavra", "sabres", "#1B2142", "#F94733", "fina"],
	"deep": ["DEEP", "RYUSEI", "RYUSEI", "JAPAN", "losango", "brilho", "#151C41", "#47D5EA", "medalha"],
	"roadfc": ["Road FC", "Haneul FC", "HNL", "HANEUL", "circulo", "sol_disco", "#2E0F26", "#F0619B", "escudo"],
	"superior": ["Superior Challenge", "Fjord Trials", "FJORD", "TRIALS", "hexagono", "machado", "#10202F", "#63B8FF", "asas"],
	"uaew": ["UAE Warriors", "Falaj Combat", "FALAJ", "COMBAT", "octogono", "falcao", "#172F25", "#F6C15F", "medalha"],
	"shooto": ["Shooto Brasil", "Arena Candeia", "ACD", "CANDEIA", "circulo", "arvore", "#22214C", "#ECB860", "bilhete"],
	"thunder": ["Thunder Fight", "Raio Sul", "RS", "RAIO SUL", "losango", "raio", "#111B4C", "#FFE345", "faixa"],
	"future": ["Future FC", "Pulso Novo", "PN", "PULSO NOVO", "placa", "zigue", "#0D3436", "#60E4B3", "fina"],
	"imortal": ["Imortal FC", "Liga Valente", "LV", "VALENTE", "octogono", "coroa", "#28142C", "#EA5B51", "escudo"],
	"fury": ["Fury FC", "Dustline FC", "DUST", "LINE", "palavra", "cacto", "#382012", "#FBAC45", "bilhete"],
	"cffc": ["CFFC", "Atlantic Clash", "ATL", "CLASH", "escudo", "bussola", "#0F2043", "#2FC4E4", "asas"],
	"tuffnuff": ["Tuff-N-Uff", "Rebel Nine", "R9", "REBEL", "circulo", "estrela", "#2B213F", "#E759AC", "medalha"],
	"cagetitans": ["Cage Titans", "Harbor Kings", "HK", "HARBOR KINGS", "placa", "coroa", "#101E36", "#EBB85B", "ouro"],
	"contenders": ["Contenders", "Oak Circle", "OAK", "CIRCLE", "circulo", "arvore", "#202C1E", "#9CD945", "fina"],
	"cagedsteel": ["Caged Steel", "Anvil Cage", "ANVIL", "CAGE", "hexagono", "bigorna", "#16212B", "#E94F34", "escudo"],
	"clanwars": ["Clan Wars", "Clover Clash", "CC", "CLOVER CLASH", "octogono", "trevo", "#0F302C", "#79E1A4", "faixa"],
	"rcc": ["RCC", "Ural Strike", "URAL", "STRIKE", "losango", "montanhas", "#291629", "#E081CC", "fina"],
	"ares": ["Ares FC", "Lion Combat", "LION", "COMBAT", "escudo", "garras", "#201735", "#EBA86A", "ouro"],
	"welovemma": ["We Love MMA", "Eisenring", "EISEN", "RING", "palavra", "grade", "#101827", "#EC5342", "asas"],
	"fmd": ["Full Metal Dojo", "Lotus Circuit", "LOTUS", "CIRCUIT", "losango", "folhas", "#142E3A", "#E9719B", "medalha"],
	"lux": ["Lux Fight League", "Sol de Combate", "SOL", "DE COMBATE", "circulo", "inti", "#351511", "#FFAD3A", "ouro"],
	"uwc": ["UWC Mexico", "Arena Nopal", "NOPAL", "ARENA", "escudo", "cacto", "#103425", "#76DF68", "escudo"],
	"tko": ["TKO MMA", "Northpine", "NP", "NORTHPINE", "hexagono", "pinheiros", "#251422", "#FA4755", "bilhete"],
	"hex": ["Hex Fight Series", "Reef Series", "REEF", "SERIES", "octogono", "onda", "#102639", "#54D6BD", "asas"],
	"alash": ["Alash Pride", "Steppe Crown", "SC", "STEPPE CROWN", "circulo", "shanyrak", "#121739", "#6ADCF5", "medalha"],
	"wwfc": ["WWFC", "Tryzub League", "TRYZUB", "LEAGUE", "hexagono", "chevron", "#14285D", "#FFCC3A", "faixa"],
	"levels": ["Levels Fight League", "Delta Combat", "DELTA", "COMBAT", "losango", "delta", "#1E2032", "#FF6841", "fina"],
	"unified": ["Unified MMA", "Polar Circuit", "POLAR", "CIRCUIT", "circulo", "bussola", "#142746", "#5ED9EE", "bilhete"],
	"fightnights": ["Fight Nights", "Neva Fight", "NEVA", "FIGHT", "octogono", "sabres", "#2C1221", "#F05B79", "asas"],
	"fightstar": ["FightStar", "Lancet MMA", "LANCET", "MMA", "placa", "brilho", "#252038", "#9C87FF", "faixa"],
	"sft": ["SFT", "Liga Mandacaru", "LM", "MANDACARU", "escudo", "cacto", "#2E2313", "#E7B750", "ouro"],
}


## Marcas sem calendário no jogo, presentes nas fichas de lutas antigas.
const ARCHIVE := {
	"Pride Fighting Championships":"Raikou Fighting Series", "Pride":"Raikou",
	"World Extreme Cagefighting":"Iron Gate Combat", "WEC":"IGC",
	"Strikeforce":"Blitz League", "Bellator MMA":"Imperial MMA", "Bellator":"Imperial",
	"Pancrase":"Tora Pro", "The Ultimate Fighter":"House of Vanta", "TUF":"HOV",
}

const SHORTS := {
	"PFL": "pfl", "ONE": "one", "CW": "cw", "JUNGLE": "jungle",
	"BRAVE": "brave", "ETERNAL": "eternal", "OKTAGON": "oktagon", "LUX": "lux",
	"UWC": "uwc", "FMD": "fmd", "FSC": "fightstar", "LFL": "levels"
}
const LOOSE := {"VANTA Fight Night":"VANTA Nightfall", "SCL World Tournament":"SCL World Cup",
	"KAI Fight Night":"KAI Prime", "KAI Friday Fights":"KAI Friday Clash",
	"Ultimate Fighting Championship":"Vanta World Combat", "Dana White's Contender Series":"VANTA Prospect Series",
	"DWCS":"VPS", "XTB KSW":"Husar Liga", "Future MMA":"Pulso Novo", "ONEFC":"KAI"}
# edicao_loja: fim
static var _codes := {}
static var _forward := {}
static var _reverse := {}
static var _article: RegEx
static var _names: RegEx
static var _aliases: RegEx


static func short(id: String) -> String:
	return String(BRANDS[id][2]) if BRANDS.has(id) else id


static func _index() -> void:
	if _names != null:
		return
	for id: String in BRANDS:
		var row: Array = BRANDS[id]
		_codes[row[0]] = id
		_codes[row[1]] = id
		_codes[row[2]] = id
		_forward[row[0]] = row[1]
		_reverse[row[1]] = row[0]
	for abbreviation: String in SHORTS:
		var code := String(SHORTS[abbreviation])
		_codes[abbreviation] = code
		_forward[abbreviation] = short(code)
		_reverse[short(code)] = abbreviation
	for brand: String in ARCHIVE:
		_forward[brand] = ARCHIVE[brand]
		_reverse[ARCHIVE[brand]] = brand
	for real: String in SERIES:
		_forward[real] = SERIES[real]
		if not _reverse.has(SERIES[real]):
			_reverse[SERIES[real]] = real
	_forward.merge(LOOSE)
	_aliases = _pattern(_reverse)
	_names = _pattern(_forward)


static func name_of(original: String) -> String:
	_index()
	return String(_forward.get(original, original))


static func real_name(alias: String) -> String:
	_index()
	var id := String(_codes.get(alias, ""))
	return String(BRANDS[id][0]) if id != "" else String(_reverse.get(alias, alias))


static func _pattern(table: Dictionary) -> RegEx:
	for term: String in table.keys():
		if term != term.to_upper():
			table[term.to_upper()] = String(table[term]).to_upper()
	var words := table.keys()
	words.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	# Siglas também aparecem em caixa alta, sem engolir pedaços de nomes
	# de atleta, nem a palavra "one" no meio de uma frase em inglês.
	return RegEx.create_from_string("\\b(?:\\Q" + "\\E|\\Q".join(words) + "\\E)\\b")


static func _apply(text: String, regex: RegEx, table: Dictionary) -> String:
	var start := 0
	var result := ""
	for hit: RegExMatch in regex.search_all(text):
		result += text.substr(start, hit.get_start() - start) + String(table[hit.get_string()])
		start = hit.get_end()
	return result + text.substr(start) if start > 0 else text


static func mask(text: String) -> String:
	_index()
	return feminine(_apply(text, _names, _forward))


## Os textos dizem "o UFC"; a liga do mundo fictício é "a VANTA".
static func feminine(text: String) -> String:
	if I18n.lang != I18n.DEFAULT or not text.contains(" VANTA"):
		return text
	if _article == null:
		_article = RegEx.create_from_string("\\b(?:(?:d|n|pel|D|N|Pel)?o|O|ao|Ao) VANTA\\b")
	var start := 0
	var result := ""
	for hit: RegExMatch in _article.search_all(text):
		var word := hit.get_string().get_slice(" ", 0)
		var swap: String = {"ao":"à", "Ao":"À", "O":"A"}.get(word, word.left(-1) + "a")
		result += text.substr(start, hit.get_start() - start) + swap + " VANTA"
		start = hit.get_end()
	return result + text.substr(start) if start > 0 else text


static func unmask(text: String) -> String:
	_index()
	return _apply(text, _aliases, _reverse)

## A ficha esportiva conserva id, elenco, datas, sede e regulamento. O que muda
## é o que o público vê no site, na televisão, na arena e no cinturão.
static var _sheets := {}
const _PLATES := {"placa":"hexagono", "escudo":"escudo", "circulo":"redonda", "hexagono":"hexagono",
	"losango":"losango", "octogono":"octogono", "palavra":"estrela"}
const _BROADCAST := {
	"ufc":["Vanta World Combat", "Vanta Live", "Toda luta tem seu preço", "NORTHLINE"],
	"pfl":["Summit Combat League", "Summit Network", "Um torneio, um campeão", "LUMEN"],
	"one":["KAI Championship", "KAI Sports", "A luta inteira conta", "HOSHI"],
	"rizin":["KIBA Fighting Federation", "KIBA Live", "Tradição entre as cordas", "MIRAI"]
}


## A ficha da casa com o que os pacotes e o jogador mudaram nela.
static func sheet(source: Dictionary) -> Dictionary:
	var id := String(source.get("id", ""))
	if not BRANDS.has(id):
		return source
	if not _sheets.has(id):
		_sheets[id] = LeagueSheet.dress(plain_sheet(source, ModPacks.league(id)), LeagueSheet.of(id, true))
	return _sheets[id]


static func plain_sheet(source: Dictionary, own := {}) -> Dictionary:
	var id := String(source.get("id", ""))
	var e := source.duplicate(true)
	var row: Array = BRANDS[id]
	var name := String(row[1])
	var sigla := short(id)
	var panel := String(own.get("painel", row[6]))
	var accent := String(own.get("cor", row[7]))
	var format := String(row[8])
	var seal := String(row[4])
	var plate := String(_PLATES.get(seal, "octogono"))
	var logo := sigla.to_lower().replace("ç", "c")
	var media: Array = _BROADCAST.get(id, [name, sigla + " TV", "", ""])
	if id == "ufc":
		plate = "octogono"
	elif id == "one":
		plate = "redonda"
	var gold := "#F3CB76" if format in ["ouro", "medalha", "faixa"] else "#D1AC62"
	var dark := id in _BROADCAST or format in ["medalha", "asas", "bilhete"]
	var palette := {"fundo":panel if dark else "#F3F5F9", "barra":panel, "tinta":"#F5F7FF" if dark else panel,
		"destaque":accent, "destaque2":accent, "painel":panel}
	var titles := {"ufc":[900,90,-0.09], "pfl":[860,100,0.0], "one":[800,90,0.0], "rizin":[900,84,-0.16]}
	var schedule := {"cw":name+" {n} · {cidade}", "rizin":sigla+" {n3}", "lux":name+" {n3}",
		"roadfc":name+" {n3}", "deep":name+" {n} · Rising Stars"}
	e.merge({"mirror":true, "alias":name, "completo":media[0], "sigla":sigla, "canal":media[1],
		"lema":media[2], "patrocinio":media[3], "site":logo + ".arena", "tema":"escuro" if dark else "claro",
		"logo":"mirror/" + id, "logo_fundo":"#F3F5F9", "cores":palette, "letra":titles.get(id,[820,90,0]),
		"cinturao":[panel, gold, accent, plate], "tv":format, "corte":{"escudo":"chanfro","losango":"ponta",
		"placa":"inclinada","palavra":"chanfro"}.get(seal,"reta"), "textura":"grade" if dark else "ondas",
		"hashtag":"#" + sigla + "{n}", "evento":schedule.get(id, name+" {n}"),
		"menu":[["Eventos","eventos"],["Campeões","campeoes"],["Atletas","atletas"],["Regras","regras"],["Sobre","sobre"]]}, true)
	if id == "ufc":
		e.menu[1][0] = "Rankings"
	for key: String in ["icone", "fontes", "botao"]:
		e.erase(key)
	# Notícias e nomes de lutadores dos sites reais não podem aparecer na ficha.
	# Os fatos desta versão são sobre os formatos de disputa, não os antigos campeões.
	e["estrutura"] = {
		"ufc":["Numerações separadas para os grandes eventos e a série Nightfall",
			"Uma vitória no VANTA Prospect Series pode render um contrato",
			"Lutas principais e disputas de cinturão em cinco rounds"],
		"pfl":["A chave da World Cup é eliminatória", "O vencedor de cada categoria leva o título da temporada"],
		"one":["A KAI Prime tem numeração própria", "Os juízes avaliam o combate inteiro"],
		"rizin":["O combate acontece no ringue de quatro lados"]
	}.get(id, [])
	var rules: Dictionary = e.get("regras", {})
	if not rules.is_empty():
		rules.nome = mask(String(rules.get("nome","Regras unificadas")))
		rules.extra = (rules.get("extra", []) as Array).map(func(item: String) -> String: return mask(item))
	if own.has("lema"):
		e.lema = own.lema
	if own.has("canal"):
		e.canal = own.canal
	return e
