extends RefCounted
## A coletiva do boxe: depois de assinar e antes de ir ao ringue, o rival fala, o repórter pergunta
## sobre o que ele acabou de dizer e o atleta responde de um de três jeitos (as frases ficam em
## `data/world/coletiva.json`, junto das do MMA):
## - respeitar: cabeça fria, a leitura e a defesa melhoram na noite;
## - provocar: fama agora e mais coração, mas o rival também vem mais motivado;
## - prometer nocaute: fama e potência, com menos fôlego. Depois da luta a promessa é cobrada.
## O efeito entra só na ficha da noite (`pending.red`/`blue`), como a condição da pesagem: os atributos
## da carreira não mudam e a TV reproduz a mesma luta.

const Vozes := preload("res://scripts/systems/combate_vozes.gd")
const FAME := {"respeito": 0, "provocar": 3, "prometer": 2}
const KEPT := 4
const BROKEN := -3
## O que muda na ficha da noite: [meu lado, lado do rival].
const NIGHT := {
	"respeito": [{"qi": 3, "defesa": 2}, {}],
	"provocar": [{"coracao": 3, "qi": -2}, {"coracao": 3, "potencia": 1}],
	"prometer": [{"potencia": 3, "cardio": -4}, {}],
}
const HEAD := {
	"respeito": ["%s fala pouco, aperta a mão do rival e volta para o treino.", "Coletiva sem confusão. %s sai com a cabeça na luta."],
	"provocar": ["A resposta de %s corre as redes e a procura por ingresso aumenta.", "%s provoca, o rival levanta da cadeira e a foto vira capa."],
	"prometer": ["%s promete nocaute. Agora vai ter que cumprir.", "O nocaute prometido por %s vira manchete."],
}


static func open(l) -> bool:
	return not l.pending.is_empty() and l.pending.has("prep") and l.pending.plans.is_empty() and not l.pending.has("press")


static func _book() -> Dictionary:
	return Press._pages().get("boxe", {})


static func _seed(row: Dictionary, tag: String) -> int:
	return absi(hash([row.seed, row.b, tag]))


static func _say(text: String, speaker: Fighter, other: Fighter) -> String:
	return Press._say(I18n.t(text), speaker, other.short_name(), other)


## Como terminou o último encontro dos dois, para quem segura o microfone: 1 venceu, -1 perdeu, 2 empate.
static func _last(l, me: int, rival: int) -> int:
	for item: Dictionary in l.recent(l.div_of(me), me, l.HISTORY_LIMIT):
		if rival in [int(item.a), int(item.b)]:
			if int(item.winner) < 0:
				return 2
			return 1 if (int(item.a) if int(item.winner) == 0 else int(item.b)) == me else -1
	return 0


## As frases que cabem no rival e nesta luta. A história dos dois vem antes do jeito dele.
static func _pool(l) -> Array:
	var row: Dictionary = l.pending
	var me: Fighter = l.w.fighter(row.a)
	var opp: Fighter = l.w.fighter(row.b)
	var lists: Array = []
	match _last(l, me.id, opp.id):
		1: lists = [Press.OPP_REMATCH_LOST]
		-1: lists = [Press.OPP_REMATCH_WON]
		2: lists = [Press.OPP_REMATCH_DRAW]
	if lists.is_empty() and row.title:
		lists = [Press.OPP_CHAMP if l.rank_of(opp.id) == 0 else Press.OPP_CHALLENGER]
	if lists.is_empty():
		lists = [Press.OPP_HOT if Persona.hothead(opp) else (Press.OPP_HUMBLE if Persona.has(opp, "humilde") else (Press.OPP_COLD if Persona.has(opp, "frio") else Press.OPP_PLAIN))]
		if opp.streak >= 3:
			lists.append(Press.OPP_STREAK)
		elif opp.streak < 0:
			lists.append(Press.OPP_AFTER_LOSS)
		if me.streak <= -2:
			lists.append(Press.OPP_SLUMP)
		var gap: int = l.w.age_of(opp) - l.w.age_of(me)
		if gap >= 5 and l.w.age_of(opp) >= 33:
			lists.append(Press.OPP_VET)
		elif gap <= -5 and l.w.age_of(opp) <= 24:
			lists.append(Press.OPP_YOUNG)
	var wanted := {}
	for lst: Array in lists:
		for text: String in lst:
			wanted[text] = true
	var out: Array = (_book().get("frases", []) as Array).filter(func(p: Dictionary) -> bool: return wanted.has(String(p["origem_fala"])))
	# O campeão que ainda não defendeu não fala em defesa anterior.
	if row.title and l.rank_of(opp.id) == 0 and opp.title_defenses == 0:
		out = out.filter(func(p: Dictionary) -> bool: return not String(p["origem_fala"]).begins_with("Já defendi"))
	return out


static func _page(l) -> Dictionary:
	var row: Dictionary = l.pending
	var s := _seed(row, "fala")
	var way := String(l.w.fighter(row.b).look.bx_style)
	var style := (_book().get("estilos", []) as Array).filter(func(p: Dictionary) -> bool: return String(p["estilo"]) == way and int(row.rounds) >= int(p.get("rounds", 0)))
	var pool := _pool(l)
	# Quatro em dez falam do próprio jeito de lutar.
	if not style.is_empty() and (pool.is_empty() or s % 10 < 4):
		pool = style
	return pool[(s / 10) % pool.size()] if not pool.is_empty() else {}


## {diz, quem, pergunta, opts: [{key, title, quote, icon, fx}]} (vazio sem coletiva).
static func talk(l) -> Dictionary:
	if l.pending.is_empty():
		return {}
	var page := _page(l)
	if page.is_empty():
		return {}
	var me: Fighter = l.w.fighter(l.pending.a)
	var opp: Fighter = l.w.fighter(l.pending.b)
	var answers: Dictionary = (_book()["respostas"] as Dictionary)[String(page["tema"])]
	var opts: Array = []
	for o: Array in [["respeito", "Respeitar", "shield", "respeito", [["Leitura", true], ["Defesa", true]]],
			["provocar", "Provocar", "bolt", "provocar", [["Fama", true], ["Coração", true], ["Leitura", false], ["Rival mais motivado", false]]],
			["prometer", "Prometer nocaute", "glove", "ko", [["Fama", true], ["Potência", true], ["Gás", false], ["Cobrança depois", false]]]]:
		var pool: Array = answers[o[3]]
		opts.append({"key": o[0], "title": o[1], "icon": o[2], "fx": o[4], "quote": _say(String(pool[_seed(l.pending, String(o[0])) % pool.size()]), me, opp)})
	return {"diz": _say(String(page["diz"]), opp, me), "quem": Vozes.name_of(String(page["quem"])), "pergunta": _say(String(page["pergunta"]), opp, opp), "opts": opts}


static func pick(l, key: String) -> Dictionary:
	if not open(l) or not NIGHT.has(key):
		return {}
	var said := talk(l)
	var quote := ""
	for o: Dictionary in said.get("opts", []):
		if o["key"] == key:
			quote = o["quote"]
	if quote == "":
		return {}
	var row: Dictionary = l.pending
	var me: Fighter = l.w.fighter(row.a)
	for side in 2:
		var sheet: Dictionary = row.red if side == 0 else row.blue
		var mods: Dictionary = NIGHT[key][side]
		for attr: String in mods:
			var ix := Fighter.ATTRS.find(attr)
			sheet.attrs[ix] = clampf(float(sheet.attrs[ix]) + int(mods[attr]), 25.0, 99.0)
	me.popularity = clampf(me.popularity + int(FAME[key]), 3, 100)
	var heads: Array = HEAD[key]
	row.press = {"k": key, "ol": said["diz"], "ask": said["pergunta"], "by": said["quem"], "q": quote,
		"r": _say(String(heads[_seed(row, "manchete") % heads.size()]), me, me)}
	return row.press


## A promessa cobrada: cumprir rende fama, falhar custa. A frase entra no resultado.
static func settle(row: Dictionary, outcome: Dictionary, me: Fighter) -> void:
	if not row.has("press") or row.press.k != "prometer":
		return
	var kept: bool = outcome.winner == 0 and outcome.method in ["KO", "TKO"]
	me.popularity = clampf(me.popularity + (KEPT if kept else BROKEN), 3, 100)
	row.press.kept = kept


static func valid(p: Variant) -> bool:
	if not p is Dictionary or not NIGHT.has(p.get("k")) or not p.get("kept", false) is bool:
		return false
	for key in ["ol", "ask", "by", "q", "r"]:
		if not p.get(key) is String or p[key].length() > 400:
			return false
	return true
