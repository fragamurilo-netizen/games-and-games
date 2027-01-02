class_name Trajetoria
extends RefCounted
## O caminho de cada um até o MMA, como na vida real: o lutador de seleção nacional (wrestling,
## judô, boxe, taekwondo), o wrestler universitário americano, o veterano de estádio do muay thai e
## do kickboxing, o faixa-preta que competia de kimono, o prodígio que treina desde criança, quem
## chegou tarde vindo de outro esporte e quem veio da rua. O caminho mexe nos pontos fortes (o
## wrestler de seleção derruba e não é derrubado, mas troca mal; quem veio do futebol tem corpo e
## fôlego, e menos técnica) sem mudar o nível, e escreve a parte da história antes do MMA (Bio).
## Fica em `Fighter.path` como "tipo:prestígio" (0 nacional, 1 continental, 2 mundial). Sorteio
## próprio do lutador: não mexe no `w.rng`.

const KINDS := ["selecao", "universitario", "estadio", "faixa_preta", "prodigio", "tardio", "rua", "academia"]

## Pontos somados na geração (a soma de cada linha fica perto de zero: muda o perfil, não o nível).
const MODS := {
	"selecao_agarre": {"queda": 7, "def_queda": 6, "por_cima": 3, "cardio": 2, "maos": -4, "chutes": -5, "por_baixo": -3, "finalizacao": -3, "defesa": -2},
	"selecao_judo": {"queda": 6, "def_queda": 5, "clinch": 3, "forca": 1, "maos": -4, "chutes": -5, "por_baixo": -2, "defesa": -2},
	"selecao_boxe": {"maos": 7, "defesa": 4, "movimentacao": 3, "chutes": -5, "queda": -3, "def_queda": -2, "por_baixo": -3, "finalizacao": -2},
	"selecao_chute": {"chutes": 7, "movimentacao": 4, "velocidade": 1, "maos": -2, "queda": -4, "def_queda": -2, "por_baixo": -3, "clinch": -2},
	"universitario": {"queda": 6, "def_queda": 5, "por_cima": 3, "cardio": 3, "chutes": -6, "maos": -3, "finalizacao": -3, "por_baixo": -3, "defesa": -2},
	"estadio": {"chutes": 5, "clinch": 5, "maos": 3, "defesa": 2, "queda": -4, "def_queda": -3, "por_baixo": -5, "finalizacao": -3},
	"faixa_preta": {"por_baixo": 5, "finalizacao": 6, "def_finalizacao": 4, "maos": -4, "chutes": -4, "defesa": -3, "queda": -2, "potencia": -2},
	"prodigio": {"qi": 3, "defesa": 2, "movimentacao": 2, "forca": -3, "cardio": -2, "potencia": -2},
	"tardio": {"forca": 5, "cardio": 4, "potencia": 2, "maos": -3, "chutes": -3, "finalizacao": -3, "por_baixo": -3, "qi": -3},
	"rua": {"coracao": 4, "potencia": 2, "maos": 1, "defesa": -4, "qi": -2, "def_finalizacao": -2},
}

const GRAPPLE := ["wrestling", "greco", "folkstyle", "kurash", "bokh", "kushti", "laamb", "sambo", "combat_sambo", "shuai_jiao"]
const STADIUM := ["muay_thai", "lethwei", "kickboxing", "dutch_kb", "sanda", "kyokushin", "savate", "kudo"]
const BELT := ["bjj", "nogi", "luta_livre", "catch"]
## Artes com seleção nacional e Jogos Olímpicos.
const OLYMPIC := ["wrestling", "greco", "judo", "boxe", "taekwondo"]


static func _group(base: String) -> String:
	if base in GRAPPLE:
		return "agarre"
	if base in ["judo", "sumo"]:
		return "judo"
	if base == "boxe":
		return "boxe"
	if base in ["taekwondo", "karate", "kenpo"]:
		return "chute"
	if base in STADIUM:
		return "estadio"
	if base in BELT:
		return "faixa"
	return "mma"


## Pesos de cada caminho para a arte, a cultura, a idade e o nível.
static func _weights(f: Fighter, level: float, age: int, amateur: bool, by_talent: bool = true) -> Dictionary:
	var g := _group(f.base)
	var cu := String(f.look.get("cu", "")).split("+")[0]
	var el := 0.6 + 0.8 * FighterGenerator.elite_t(level)
	var w := {"academia": 1.0, "prodigio": 0.18, "rua": 0.1}
	match g:
		"agarre", "judo":
			w["selecao"] = (0.9 if cu in ["dag", "chech", "ge", "cauc", "kz", "uz", "mn", "ir", "persian", "tr", "az", "am"] else 0.55) * el
			w["prodigio"] = 0.35
			if f.base == "folkstyle" or f.nation == "USA":
				w["universitario"] = 1.4 * el
				w["selecao"] = float(w["selecao"]) * 0.3
		"boxe":
			w["selecao"] = 0.45 * el
			w["rua"] = 0.4
		"chute":
			w["selecao"] = 0.5 * el
			w["prodigio"] = 0.45
		"estadio":
			w["estadio"] = (2.6 if f.nation == "THA" or cu == "th" else 0.9) * el
			w["rua"] = 0.2
		"faixa":
			w["faixa_preta"] = 0.9
			w["prodigio"] = 0.3
			w["tardio"] = 0.3
		_:
			w["tardio"] = 0.45
			w["rua"] = 0.3
	# Prodígio é quem tem talento de sobra (o nível de hoje ou o teto): o veterano de cartel
	# negativo que nunca passou do circuito regional não foi um.
	if by_talent:
		w["prodigio"] = float(w["prodigio"]) * clampf((maxf(level, f.potential) - 54.0) / 16.0, 0.06, 1.7)
	# Quem chegou tarde precisa ter idade para isso.
	if age < (23 if amateur else 26):
		w.erase("tardio")
	if f.is_female():
		w["rua"] = float(w.get("rua", 0.0)) * 0.5
	return w


## Sorteia o caminho na geração e mexe nos atributos. `level`: o nível alvo de quem nasce agora.
static func assign(f: Fighter, rng: RandomNumberGenerator, level: float, age: int, amateur: bool, generated: bool = false) -> void:
	var pool := _weights(f, level, age, amateur)
	if generated:
		# Nem todo americano do judô ou do sambo passou pela NCAA.
		if age < 22 or f.base not in ["wrestling", "folkstyle", "greco"]:
			pool.erase("universitario")
		if age < 21 or f.base not in ["bjj", "luta_livre"]:
			pool.erase("faixa_preta")
		if age < 20 or f.base not in ["muay_thai", "kickboxing", "dutch_kb", "lethwei", "savate", "sanda"]:
			pool.erase("estadio")
		if age < 20 or f.base not in OLYMPIC + ["sambo", "combat_sambo", "karate", "kurash", "shuai_jiao"]:
			pool.erase("selecao")
	var kind := String(RngUtil.weighted_key(rng, pool))
	# Prestígio: o que ganhou antes do MMA cresce com o talento (o teto) e um pouco de sorte.
	var t := clampf((maxf(level, f.potential) - 55.0) / 35.0 + rng.randf_range(-0.25, 0.25), 0.0, 1.0)
	var pres := 2 if t > 0.72 else (1 if t > 0.38 else 0)
	if generated and kind in ["selecao", "universitario", "estadio", "faixa_preta"]:
		# O teto de um prospecto ainda não é um resultado internacional.
		var achievement := 2 if level >= 75.0 and age >= 24 else (1 if level >= 60.0 and age >= 22 else 0)
		pres = mini(pres, achievement)
	f.path = "%s:%d" % [kind, pres]
	var key := kind
	if kind == "selecao":
		key = "selecao_" + _group(f.base)
		if not MODS.has(key):
			key = "selecao_agarre"
	var mods: Dictionary = MODS.get(key, {})
	if mods.is_empty():
		return
	var lv0 := float(f.level())
	var k_pres := 0.8 + 0.2 * float(pres)
	for a: String in mods:
		f.attrs[a] = clampf(float(f.attrs.get(a, 50.0)) + float(mods[a]) * rng.randf_range(0.75, 1.2) * k_pres, FighterGenerator.ATTR_MIN, FighterGenerator.ATTR_MAX)
	# Devolve o nível de antes: o caminho muda o perfil, não o tamanho do lutador.
	var diff := lv0 - float(f.level())
	for a: String in f.attrs:
		f.attrs[a] = roundf(clampf(float(f.attrs[a]) + diff * float(AttrModel.LEVEL_SHARE.get(a, 1.0)), FighterGenerator.ATTR_MIN, FighterGenerator.ATTR_MAX))


## [tipo, prestígio]. Save antigo sem caminho: deduz um (só para o texto), sem mexer em nada.
static func of(f: Fighter) -> Array:
	if f.path != "":
		var p := f.path.split(":")
		return [p[0], int(p[1]) if p.size() > 1 else 0]
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.root_name()[0], f.root_name()[1], "trajetoria"])
	var kind := String(RngUtil.weighted_key(r, _weights(f, float(f.level()), 30, false, false)))
	var t := clampf((f.potential - 55.0) / 35.0 + r.randf_range(-0.25, 0.25), 0.0, 1.0)
	return [kind, 2 if t > 0.72 else (1 if t > 0.38 else 0)]


## A arte como palavra de frase ("judô", "luta greco-romana"), com chave de tradução própria.
static func art_word(base: String) -> String:
	return String((Bio.doc().get("art_words", {}) as Dictionary).get(base, Styles.name(base).to_lower()))


## O esporte de antes de quem chegou tarde, pela terra (futebol no Brasil, futebol americano nos
## EUA, rúgbi na Oceania).
static func sport(f: Fighter, rng: RandomNumberGenerator) -> String:
	var tab: Dictionary = Bio.doc().get("late_sports", {})
	var cu := String(f.look.get("cu", "")).split("+")[0]
	var w: Dictionary = tab.get(f.nation, tab.get(cu, tab.get("*", {"futebol": 1.0})))
	return String(RngUtil.weighted_key(rng, w))


## A frase do que ele fez antes do MMA ("" para quem seguiu o caminho comum da academia).
## `start_age`: a idade em que começou (para quem chegou tarde, a de agora manda).
static func line(f: Fighter, rng: RandomNumberGenerator, debut: int) -> String:
	var tp := of(f)
	var kind := String(tp[0])
	var pres := int(tp[1])
	var d: Dictionary = (Bio.doc().get("paths", {}) as Dictionary).get(kind, {})
	if d.is_empty():
		return ""
	var pool: Array = []
	if d.has("by_pres"):
		pool = ((d["by_pres"] as Array)[clampi(pres, 0, (d["by_pres"] as Array).size() - 1)] as Array).duplicate()
	else:
		pool = (d.get("lines", []) as Array).duplicate()
	if kind == "selecao" and pres == 2 and f.base in OLYMPIC:
		pool.append_array(d.get("olympic", []))
	if kind == "estadio" and (f.nation == "THA" or String(f.look.get("cu", "")).begins_with("th")):
		pool = (d.get("thai", pool) as Array).duplicate()
	if pool.is_empty():
		return ""
	var n := 0
	match kind:
		"estadio":
			n = [rng.randi_range(14, 35), rng.randi_range(36, 80), rng.randi_range(80, 190)][pres]
			if not (f.nation == "THA" or String(f.look.get("cu", "")).begins_with("th")):
				n = int(n * 0.45) + 8
		"prodigio":
			n = rng.randi_range(8, 12)
		"tardio":
			n = clampi(debut - rng.randi_range(2, 4), 20, 27)
		"universitario":
			n = rng.randi_range(2, 4)
	var t := String(pool[rng.randi() % pool.size()])
	var fem := f.is_female()
	return t.format({"art": art_word(f.base), "n": n, "sport": sport(f, rng), "city": f.city if f.city != "" else DataDB.nation_name(f.nation),
		"o": "a" if fem else "o", "ao": "ã" if fem else "ão", "ele": "ela" if fem else "ele", "dele": "dela" if fem else "dele"})
