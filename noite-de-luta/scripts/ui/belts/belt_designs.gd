class_name BeltDesigns
extends RefCounted
## Que cinturão cada casa entrega: o desenho da placa (arquivos de `data/modelagem/cinturoes`), os dois
## metais, o esmalte, as pedras, o couro e as bandeiras. As cores saem do pacote da casa (OrgLook); aqui fica o
## que é escolha de ourives. As casas sem linha própria (a organização do jogador, os mods, os circuitos do
## mundo clássico) recebem um desenho pelo formato de placa do pacote.
##
## A chave é o código da casa em `competicoes_reais.json`, igual nas duas edições; a edição da loja usa STORE.

## Reflexo do metal em luz linear e a aspereza do polimento.
const METALS := {
	"ouro": Vector4(1.0, .605, .185, .16), "ouro_claro": Vector4(1.0, .70, .30, .15), "ouro_velho": Vector4(.84, .47, .145, .22),
	"rosa": Vector4(.98, .58, .42, .16), "cobre": Vector4(.93, .44, .26, .20), "bronze": Vector4(.66, .37, .16, .24),
	"prata": Vector4(.93, .92, .90, .15), "aco": Vector4(.55, .56, .59, .22), "negro": Vector4(.115, .118, .13, .17), "chumbo": Vector4(.26, .27, .30, .24),
}

## Mundo real: desenho, metal da peça, segundo metal e, quando precisa, esmalte e pedra.
const REAL := {
	"ufc": ["legado", "ouro", "prata", "#08080A", "#F4F7FF"],
	"pfl": ["liga", "ouro", "prata", "#0B0A0D", "#B3132A"],
	"one": ["real", "ouro_claro", "prata", "#0C0A0A", "#C8102E"],
	"cw": ["louro", "ouro", "negro", "#0B0B0C", "#F2E52A"],
	"jungle": ["sol", "prata", "ouro", "#3A0508", "#DD1111"],
	"lfa": ["liga", "ouro_velho", "negro", "#0D0A09", "#FF3A2D"],
	"efc": ["barra", "ouro", "chumbo", "#0B0B0B", "#EA492E"],
	"brave": ["mundial", "ouro_claro", "prata", "#0B0D12", "#F4F7FF"],
	"eternal": ["deco", "ouro_claro", "prata", "#0A0F2A", "#B12028"],
	"ksw": ["brasao", "ouro", "prata", "#4A0508", "#C70B0B"],
	"fen": ["jaula", "ouro", "aco", "#0B0B0B", "#E42320"],
	"oktagon": ["colmeia", "ouro", "negro", "#0A0A0B", "#FFD100"],
	"aca": ["corrente", "ouro_velho", "chumbo", "#0E0A0E", "#F71735"],
	"eagle": ["asas", "ouro", "prata", "#0B0B0D", "#F4F7FF"],
	"rizin": ["presa", "ouro", "prata", "#0A0A0A", "#FF1A1A"],
	"deep": ["deco", "ouro", "negro", "#0B0B0B", "#FF4B33"],
	"roadfc": ["mare", "ouro", "prata", "#330709", "#E03A2F"],
	"superior": ["cume", "ouro", "prata", "#0B0B0B", "#D90F1E"],
	"uaew": ["mundial", "ouro", "prata", "#03173F", "#2B6BFF"],
	"shooto": ["louro", "ouro", "prata", "#0B0B0B", "#E30613"],
	"thunder": ["sol", "ouro", "negro", "#0C0C0D", "#EAA51A"],
	"future": ["colmeia", "ouro_claro", "aco", "#04121C", "#00B2FF"],
	"imortal": ["brasao", "ouro_claro", "prata", "#0B0B0B", "#F4F7FF"],
	"fury": ["corrente", "cobre", "chumbo", "#0B0B0B", "#E4572E"],
	"cffc": ["mundial", "ouro_velho", "prata", "#071026", "#CC3B3B"],
	"tuffnuff": ["xerife", "ouro", "prata", "#04103A", "#FFCD2A"],
	"cagetitans": ["jaula", "ouro", "aco", "#050E1B", "#FFE21A"],
	"contenders": ["louro", "ouro_claro", "prata", "#2E0608", "#E30613"],
	"cagedsteel": ["jaula", "aco", "cobre", "#0E1012", "#FD5100"],
	"clanwars": ["brasao", "ouro_velho", "prata", "#0A1A10", "#DD3333"],
	"rcc": ["barra", "ouro", "aco", "#0B0B0B", "#D7262E"],
	"ares": ["louro", "ouro", "negro", "#0B0B0B", "#F4F7FF"],
	"welovemma": ["barra", "ouro", "negro", "#0B0B0B", "#D7262E"],
	"fmd": ["corrente", "ouro", "negro", "#0B0B0B", "#E30613"],
	"lux": ["sol", "ouro_claro", "ouro", "#0B0B0B", "#F4F7FF"],
	"uwc": ["colmeia", "ouro", "negro", "#0B0B0B", "#C8F02D"],
	"tko": ["mundial", "ouro", "prata", "#260507", "#E30613"],
	"hex": ["colmeia", "prata", "negro", "#14082E", "#A855F7"],
	"alash": ["sol", "ouro", "prata", "#00303C", "#00AFCA"],
	"wwfc": ["brasao", "ouro", "prata", "#071B45", "#FFD500"],
	"levels": ["deco", "cobre", "negro", "#0B0B0B", "#FF6B00"],
	"unified": ["barra", "ouro", "prata", "#0F0F12", "#D7192A"],
	"fightnights": ["jaula", "ouro", "negro", "#0E0E10", "#E30613"],
	"fightstar": ["liga", "ouro_claro", "negro", "#0E0E11", "#F4F7FF"],
	"sft": ["barra", "ouro", "prata", "#0E0E10", "#E31E24"],
}

## Edição da loja: desenhos originais para as casas inventadas.
const STORE := {
	"ufc": ["eclipse", "ouro_claro", "negro", "#04060A", "#18D9D0"],
	"pfl": ["cume", "ouro", "prata", "#150A22", "#FF7747"],
	"one": ["mare", "ouro_claro", "prata", "#2A0A1E", "#FF4D77"],
	"cw": ["brasao", "ouro_velho", "aco", "#0B1728", "#CCE842"],
	"jungle": ["presa", "ouro", "ouro_claro", "#06211A", "#FBC43F"],
	"lfa": ["barra", "cobre", "chumbo", "#12141E", "#FF633D"],
	"efc": ["sol", "ouro", "bronze", "#0E2A2C", "#FBD983"],
	"brave": ["mundial", "ouro_claro", "ouro_velho", "#241006", "#FFC560"],
	"eternal": ["mare", "ouro", "prata", "#06324A", "#4CC6E8"],
	"ksw": ["asas", "ouro", "prata", "#3A0814", "#FC4359"],
	"fen": ["brasao", "bronze", "aco", "#1C0E0E", "#E88A51"],
	"oktagon": ["colmeia", "prata", "negro", "#0C0B1C", "#AEE53B"],
	"aca": ["louro", "ouro_velho", "prata", "#06281C", "#72D69C"],
	"eagle": ["asas", "prata", "aco", "#121A26", "#B1BAE7"],
	"rizin": ["presa", "ouro", "negro", "#0C0D1A", "#F94733"],
	"deep": ["deco", "ouro_claro", "prata", "#0A1236", "#47D5EA"],
	"roadfc": ["mare", "rosa", "prata", "#2A0820", "#F0619B"],
	"superior": ["cume", "prata", "aco", "#08182A", "#63B8FF"],
	"uaew": ["mundial", "ouro", "ouro_claro", "#0A2A1C", "#F6C15F"],
	"shooto": ["sol", "ouro_claro", "ouro", "#151338", "#ECB860"],
	"thunder": ["deco", "ouro", "negro", "#0A1138", "#FFE345"],
	"future": ["colmeia", "ouro_claro", "aco", "#06302C", "#60E4B3"],
	"imortal": ["louro", "ouro", "prata", "#35081C", "#EA5B51"],
	"fury": ["xerife", "ouro_velho", "prata", "#24120A", "#FBAC45"],
	"cffc": ["mundial", "ouro", "prata", "#06163A", "#2FC4E4"],
	"tuffnuff": ["corrente", "rosa", "negro", "#160A22", "#E759AC"],
	"cagetitans": ["corrente", "ouro", "aco", "#0A1428", "#EBB85B"],
	"contenders": ["louro", "ouro_claro", "bronze", "#12260E", "#9CD945"],
	"cagedsteel": ["jaula", "aco", "cobre", "#0C1218", "#E94F34"],
	"clanwars": ["brasao", "ouro", "prata", "#052A1E", "#79E1A4"],
	"rcc": ["barra", "ouro_velho", "aco", "#180C1A", "#E081CC"],
	"ares": ["sol", "ouro", "prata", "#1E0E38", "#EBA86A"],
	"welovemma": ["corrente", "aco", "chumbo", "#0A0F18", "#EC5342"],
	"fmd": ["mare", "ouro_claro", "ouro", "#0A2A34", "#E9719B"],
	"lux": ["sol", "ouro", "cobre", "#3A0A06", "#FFAD3A"],
	"uwc": ["deco", "ouro", "bronze", "#08301C", "#76DF68"],
	"tko": ["cume", "ouro", "prata", "#1C0A18", "#FA4755"],
	"hex": ["mare", "prata", "ouro", "#06302E", "#54D6BD"],
	"alash": ["mundial", "ouro_claro", "prata", "#0A1640", "#6ADCF5"],
	"wwfc": ["brasao", "ouro_claro", "ouro", "#0A1E4A", "#FFCC3A"],
	"levels": ["liga", "ouro", "chumbo", "#10121E", "#FF6841"],
	"unified": ["jaula", "prata", "aco", "#08203A", "#5ED9EE"],
	"fightnights": ["jaula", "rosa", "negro", "#22081A", "#F05B79"],
	"fightstar": ["liga", "prata", "ouro", "#160F34", "#9C87FF"],
	"sft": ["xerife", "ouro", "bronze", "#1E1408", "#E7B750"],
}

## Circuitos do mundo clássico e as casas do próprio jogo (chave do OrgLook).
const HOUSES := {
	"lgc": ["jaula", "ouro", "prata", "#0A0A0D", "#C8102E"],
	"dwcs": ["xerife", "prata", "ouro", "#0B0B0C", "#E2BF45"],
	"UEFA": ["brasao", "ouro", "prata", "#0A1842", "#2F5BD3"],
	"CONMEBOL": ["cume", "ouro", "prata", "#05301A", "#1FB26A"],
	"CONCACAF": ["liga", "prata", "ouro", "#0C1538", "#E63946"],
	"AFC": ["mare", "ouro_claro", "prata", "#3C0614", "#2BAE8C"],
	"CAF": ["sol", "ouro_velho", "bronze", "#2A1408", "#E07A10"],
	"OFC": ["mundial", "prata", "ouro", "#06384A", "#E9E3C9"],
	"rival": ["corrente", "ouro", "negro", "#0B0C10", "#F4F7FF"],
	"reality": ["jaula", "ouro", "negro", "#0B0B0D", "#E2BF45"],
}

## As quatro entidades do boxe, na ordem de BoxingWorld.BODIES.
const BOXING := [["colar", "ouro", "prata", "#06240F", "#1C9A3C"], ["louro", "ouro", "prata", "#3A0608", "#D94A3D"],
	["mundial", "ouro_claro", "prata", "#071A40", "#3F8FE0"], ["sol", "ouro", "prata", "#062A1C", "#3FB68B"]]

## Os desafios do mais duro da casa (Bmf).
const TOUGHEST := ["pesado", "chumbo", "negro", "#050506", "#F4F7FF"]
const TOUGHEST_STORE := ["bravura", "chumbo", "negro", "#060608", "#18D9D0"]

## Formato de placa do pacote -> desenhos possíveis; o nome da casa escolhe entre eles.
const BY_PLATE := {"redonda": ["louro", "sol", "mundial"], "octogono": ["jaula", "corrente"], "escudo": ["brasao", "asas"], "losango": ["deco", "presa"],
	"hexagono": ["colmeia", "cume"], "estrela": ["xerife", "liga"], "one": ["mare"], "pfl": ["liga"]}

## Bandeiras em volta da placa. As oito do UFC são os países dos primeiros campeões da marca.
const FLAGS := {"legado": ["USA", "BRA", "CAN", "NED", "BLR", "POL", "ENG", "IRL"], "mundial": ["USA", "BRA", "ENG", "JPN", "RUS", "MEX", "NGA", "AUS", "KOR", "POL"]}

## Nome de cada modelo, para quem escolhe um (ver models).
const NAMES := {"jaula": "Jaula", "corrente": "Corrente", "brasao": "Brasão", "asas": "Asas", "louro": "Louros", "sol": "Sol", "mundial": "Mundial",
	"deco": "Art déco", "presa": "Presas", "colmeia": "Colmeia", "cume": "Cume", "xerife": "Estrela", "liga": "Liga", "mare": "Maré", "barra": "Barra",
	"eclipse": "Eclipse", "bravura": "Bravura", "colar": "Medalhões", "legado": "Octógono", "pesado": "Peso-pesado", "real": "Coroa"}

static var _cache := {}


## Os modelos que existem nesta edição: [{id, name}]. Três só vão na edição pessoal.
static func models() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in NAMES:
		if BeltForge.has(id):
			out.append({"id": id, "name": NAMES[id]})
	return out


## O que foi mudado no cinturão pela ficha da casa. Com `cinturao_modelo` (um id de models) a ficha manda em tudo: o
## couro, o metal e a pedra saem de `cinturao`, e `cinturao_metal2` e `cinturao_esmalte` são opcionais.
static func edits(look: Dictionary) -> Dictionary:
	var sheet: Dictionary = look.get("real", {})
	var out := {}
	for k: String in ["cinturao_modelo", "cinturao_cor", "cinturao_metal2", "cinturao_esmalte"]:
		if not String(sheet.get(k, "")).is_empty():
			out[k] = String(sheet[k])
	return out


## O cinturão da casa: {id, a, b, enamel, stone, strap, thread, flags}. `kind` "duro" é o desafio BMF; "boxe0" a
## "boxe3" são as entidades do boxe.
static func of(look: Dictionary, kind := "") -> Dictionary:
	var belt: Dictionary = look.get("belt", {})
	var mirror := MirrorWorld.active()
	var own := edits(look) if kind.is_empty() else {}
	var key := "%s|%s|%s|%s|%s|%s" % [look.get("key", ""), look.get("name", ""), kind, mirror, str(belt), str(own)]
	if _cache.has(key):
		return _cache[key]
	var row := _row(look, kind, mirror)
	var id := String(row[0])
	if not BeltForge.has(id):
		# Os desenhos que lembram cinturões reais não vão na edição da loja.
		id = "jaula" if BeltForge.has("jaula") else ""
	var strap: Color = belt.get("strap", Color("#141416"))
	var out := {"id": id, "a": METALS[row[1]], "b": METALS[row[2]], "enamel": _deep(Color(String(row[3]))), "stone": Color(String(row[4])),
		"strap": strap, "flags": FLAGS.get(id, [])}
	if kind == "duro":
		out.word = "BRV" if mirror else "BMF"
	# Um mod pode trocar tudo isto na ficha da casa.
	for k: String in ["design", "metal_a", "metal_b"]:
		if not belt.has(k):
			continue
		if k == "design" and BeltForge.has(String(belt[k])):
			out.id = String(belt[k])
		elif METALS.has(belt[k]):
			out["a" if k == "metal_a" else "b"] = METALS[belt[k]]
	if own.has("cinturao_modelo"):
		if BeltForge.has(own.cinturao_modelo):
			out.id = own.cinturao_modelo
			out.flags = FLAGS.get(out.id, [])
		var gem: Color = belt.get("gem", out.stone)
		out.a = metal(belt.get("metal", Color("#D4B15A")))
		out.stone = gem
		out.enamel = _deep(Color(String(own.cinturao_esmalte)) if own.has("cinturao_esmalte") else enamel(gem))
	elif own.has("cinturao_cor"):
		# Só a cor mudou: o desenho da casa fica.
		if "metal" in own.cinturao_cor:
			out.a = metal(belt.get("metal", Color("#D4B15A")))
		if "pedra" in own.cinturao_cor:
			out.stone = belt.get("gem", out.stone)
			out.enamel = _deep(enamel(out.stone))
	if own.has("cinturao_metal2"):
		out.b = metal(Color(String(own.cinturao_metal2)))
	_cache[key] = out
	return out


## Uma cor qualquer como metal polido: a luz que ele devolve em cada canal. O claro reflete quase tudo; o escuro
## continua escuro, mas ainda brilha.
static func metal(c: Color) -> Vector4:
	var l := c.srgb_to_linear()
	var top := maxf(.001, maxf(l.r, maxf(l.g, l.b)))
	var k := clampf(top * 1.55, .11, 1.0) / top
	return Vector4(l.r * k, l.g * k, l.b * k, lerpf(.20, .155, smoothstep(.1, .8, top)))


## O esmalte colorido perde luz dentro do verniz: sobe o tom sem clarear os pretos.
static func _deep(c: Color) -> Color:
	return Color.from_hsv(c.h, c.s, clampf(c.v * 2.0, 0.0, .50)) if c.s > .45 and c.v > .09 else c


## O pacote de uma das entidades do boxe (índice de BoxingWorld.BODIES); o jeito dela é "boxe%d".
static func boxing(k: int) -> Dictionary:
	var body: Array = preload("res://scripts/systems/boxing_world.gd").BODIES[k]
	var c := Color("#" + String(body[2]))
	return {"key": "boxe", "name": String(body[1]), "word": String(body[0]), "c1": c, "accent": c, "ident": {},
		"belt": {"strap": Color.from_hsv(c.h, minf(1.0, c.s * 1.1), .30) if k > 0 else Color("#0D3A1C"), "metal": Color("#D4B15A"), "gem": c, "plate": "redonda"}}


## O cinturão que o atleta tem: {look, kind, info}, ou vazio. O dono do desafio do mais duro da casa leva o dele.
static func held(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null:
		return {}
	var champ := w.rank_of(f) == 0
	if not champ and Bmf.holder(w) != f:
		return {}
	var info := {"name": f.last if not f.last.is_empty() else f.first, "nation": f.nation}
	if champ:
		info.merge({"division": Matchmaker.division_name(f.division), "wins": f.title_defenses})
	return {"look": OrgLook.top(w), "kind": "" if champ else "duro", "info": info}


## Completa o que vai gravado: as bandeiras em volta da placa e a sigla de quem não tem emblema.
static func inscription(info: Dictionary, style: Dictionary) -> Dictionary:
	var out := info.duplicate()
	if not out.has("countries") and not (style.flags as Array).is_empty():
		out.countries = style.flags
	if style.has("word") and not out.has("word"):
		out.word = style.word
	return out


static func _row(look: Dictionary, kind: String, mirror: bool) -> Array:
	if kind == "duro":
		return TOUGHEST_STORE if mirror or not BeltForge.has("pesado") else TOUGHEST
	if kind.begins_with("boxe"):
		return BOXING[clampi(int(kind.trim_prefix("boxe")), 0, BOXING.size() - 1)]
	var code := String((look.get("real", {}) as Dictionary).get("id", ""))
	var key := String(look.get("key", ""))
	if code.is_empty() and key == "ufc" and Promotions.licensed():
		code = "ufc"
	var table: Dictionary = STORE if mirror else REAL
	if table.has(code):
		return table[code]
	if HOUSES.has(key):
		return HOUSES[key]
	return _free(look)


## Casa sem linha escrita: o pacote dá o formato e as cores.
static func _free(look: Dictionary) -> Array:
	var belt: Dictionary = look.get("belt", {})
	var gem: Color = belt.get("gem", look.get("accent", Color("#C8102E")))
	var metal: Color = belt.get("metal", Color("#D4B15A"))
	var hsh := absi(String(look.get("name", "")).hash())
	var set_: Array = BY_PLATE.get(String(belt.get("plate", "redonda")), BY_PLATE.redonda)
	var silver := metal.s < .16
	var first: String = "prata" if silver else ["ouro", "ouro_claro", "ouro_velho"][(hsh / 7) % 3]
	var second: String = (["ouro", "aco", "negro"] if silver else ["prata", "aco", "negro"])[(hsh / 3) % 3]
	return [set_[hsh % set_.size()], first, second, "#" + enamel(gem).to_html(false), "#" + gem.to_html(false)]


## Esmalte que deixa a marca de ouro legível: a cor da casa bem fechada, ou preto quando ela é clara demais.
static func enamel(c: Color) -> Color:
	if c.s < .25 or c.v < .12 or (c.h > .07 and c.h < .20):
		return Color("#0B0B0D")
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.15), .24)
