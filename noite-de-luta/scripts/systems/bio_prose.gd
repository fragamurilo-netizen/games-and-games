class_name BioProse
extends RefCounted
## As palavras da biografia: transforma uma linha do `CareerLog` em frase ("Quatro meses depois,
## nocauteou Fulano com um cruzado no segundo round, no UFC 68, e ganhou o cinturão dos pesos-leves.").
##
## Um redator por atleta: a escolha das variações sai do número dele e anda em roda, então o texto é
## sempre o mesmo para a mesma carreira e a mesma construção não volta antes de as outras aparecerem.
## Nada aqui sorteia pelo mundo nem grava. O texto é só em português (pedido do dono) e tudo passa
## por `say`, que veste as marcas do mundo espelho.

const FEM_WAYS := ["joelhada", "cotovelada", "meia-lua", "guilhotina", "kimura", "anaconda", "americana", "omoplata", "botinha", "chave"]
const CHOKES := ["mata-leão", "guilhotina", "triângulo", "katagatame", "d'arce", "anaconda", "ezequiel", "estrangulamento norte-sul"]

var w: GameWorld
var f: Fighter
var she := false
var o := "o"
var ao := "ão"
var _seed := 0
var _wheel := {}


func _init(world: GameWorld, who: Fighter) -> void:
	w = world
	f = who
	she = f.is_female()
	o = "a" if she else "o"
	ao = "ã" if she else "ão"
	_seed = hash([f.id, f.face_seed, f.root_name()[1]])


## A próxima variação da roda `key` para este atleta.
func pick(key: String, options: Array) -> String:
	var i := int(_wheel.get(key, absi(hash([_seed, key])) % options.size()))
	_wheel[key] = i + 1
	return String(options[i % options.size()])


static func say(text: String) -> String:
	# Nome que termina em ponto ("Jr.") no fim da frase não pede outro.
	return I18n.in_world(text.replace("..", ".").replace(",,", ","))


## Primeira letra maiúscula, ponto no fim.
static func close(text: String) -> String:
	var t := text.strip_edges()
	if t == "":
		return ""
	t = t.substr(0, 1).to_upper() + t.substr(1)
	return t if t.right(1) in [".", "!", "?", "”"] else t + "."


# --- Datas -------------------------------------------------------------------------------

## "março de 2012"
static func month_of(d: Dictionary) -> String:
	return "%s de %d" % [Fmt.month_full(int(d.month)).to_lower(), int(d.year)]


## "15 de março de 2012" (sem o dia quando ele não é conhecido).
static func day_text(d: Dictionary) -> String:
	return month_of(d) if int(d.get("day", 0)) <= 0 else "%d de %s" % [int(d.day), month_of(d)]


## A passagem de tempo desde a última luta contada.
func since(from: Dictionary, r: Dictionary) -> String:
	if from.is_empty():
		return "Em %s, " % month_of(r.date)
	var gap := int(r.week) - int(from.week)
	if gap <= 0:
		return "Na mesma noite, " if str(from.date) == str(r.date) else "Na mesma semana, "
	if int(r.gap) >= CareerLog.LAYOFF:
		return "Depois de %s sem lutar, " % CareerLog.span(int(r.gap))
	if gap == 1:
		return "Na semana seguinte, "
	if gap <= 9:
		return "%s semanas depois, " % _cap(CareerLog.number(gap))
	if gap > 104:
		return "Em %s, " % month_of(r.date)
	var later := "%s depois, " % _cap(CareerLog.span(gap))
	if int(r.date.year) != int((from.date as Dictionary).year):
		return pick("tempo", [later, "Em %s, " % month_of(r.date), "Já em %d, " % int(r.date.year), later])
	return pick("tempo2", [later, "Em %s, " % Fmt.month_full(int(r.date.month)).to_lower(), ""])


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


# --- A luta em frase ---------------------------------------------------------------------

## " com um chute alto", " com uma guilhotina", " com socos no chão" ("" sem o golpe).
static func with_way(r: Dictionary) -> String:
	var way := String(r.way)
	if way == "" or not String(r.kind) in ["ko", "sub"]:
		return ""
	var head := way.get_slice(" ", 0)
	if head.ends_with("s"):
		return " com " + way
	return " com %s %s" % ["uma" if head in FEM_WAYS else "um", way]


## "no UFC 316" ou "(LFA 181)", sem o subtítulo com os nomes.
func at_event(r: Dictionary, paren := true) -> String:
	var name := event_name(r)
	if name == "":
		return ""
	if in_league(r):
		return "no " + name
	return "(%s)" % name if paren else ""


static func event_name(r: Dictionary) -> String:
	var name := String(r.event)
	var head := name.get_slice(":", 0).get_slice(" - ", 0).get_slice(" – ", 0).strip_edges()
	# "UFC: The Ultimate Fighter 13 Finale": a sigla sozinha não diz a noite.
	name = head if head.length() > 4 or head == name else name.substr(head.length()).lstrip(":-– ")
	return name if name.length() <= 44 else name.substr(0, name.rfind(" ", 42)) + "…"


func in_league(r: Dictionary) -> bool:
	var name := event_name(r)
	return int(r.tier) >= 2 and (name.begins_with("UFC ") or name.begins_with(w.league_short() + " "))


static func _judges(r: Dictionary) -> String:
	var d := String(r.h.get("detail", "")).replace(" (luta inteira)", "")
	return "por decisão" if d in ["", "decisão"] else "por " + d


## O verbo com o adversário e o modo, sem data nem evento.
func act(r: Dictionary) -> String:
	var x := String(r.name)
	var com := with_way(r)
	var detail := String(r.h.get("detail", ""))
	match String(r.res):
		"V":
			match String(r.kind):
				"ko":
					if com == "":
						return pick("vko0", ["nocauteou %s", "venceu %s por nocaute"]) % x
					return pick("vko", ["nocauteou %s%s", "parou %s%s", "nocauteou %s%s", "derrubou %s%s"]) % [x, com]
				"sub":
					if com != "" and detail.begins_with("finalização técnica") and String(r.way) in CHOKES:
						return "apagou %s%s" % [x, com]
					if com == "":
						return pick("vsub0", ["finalizou %s", "venceu %s por finalização"]) % x
					return pick("vsub", ["finalizou %s%s", "pegou %s%s", "finalizou %s%s", "fez %s desistir%s"]) % [x, com]
				"med":
					if detail.begins_with("desist"):
						return "venceu %s, que não voltou do corner" % x
					if detail.begins_with("les"):
						return "venceu %s, que se machucou" % x
					return "venceu %s por %s" % [x, detail]
				"dq":
					return "venceu %s por desclassificação" % x
				_:
					return pick("vdec", ["venceu %s %s", "bateu %s %s", "ganhou de %s %s", "superou %s %s"]) % [x, _judges(r)]
		"D":
			match String(r.kind):
				"ko":
					if com == "":
						return "foi nocautead%s por %s" % [o, x]
					return pick("dko", ["foi nocautead%s por %s%s", "foi parad%s por %s%s"]) % [o, x, com]
				"sub":
					if com == "":
						return "foi finalizad%s por %s" % [o, x]
					return pick("dsub", ["foi finalizad%s por %s%s", "foi peg%s por %s%s"]) % [o, x, com]
				"med":
					if detail.begins_with("desist"):
						return "não voltou do corner contra %s" % x
					if detail.begins_with("les"):
						return "se machucou e perdeu para %s" % x
					return "perdeu para %s por %s" % [x, detail]
				"dq":
					return "perdeu para %s por desclassificação" % x
				_:
					return pick("ddec", ["perdeu para %s %s", "caiu diante de %s %s", "perdeu para %s %s"]) % [x, _judges(r)]
		"E":
			return "empatou com %s" % x + (" (%s)" % detail if detail.begins_with("empate ") else "")
	if String(r.h.get("was", "")) != "":
		return "teve a luta com %s anulada pelo antidoping" % x
	var why := detail.get_slice("(", 1).trim_suffix(")") if detail.contains("(") else ""
	return "viu a luta com %s terminar sem resultado%s" % [x, " (%s)" % why if why != "" else ""]


## " no segundo round", " em 36 segundos", " depois de cinco rounds".
static func when(r: Dictionary) -> String:
	if String(r.kind) in ["ko", "sub", "med", "dq"]:
		if int(r.secs) <= 60 and int(r.secs) >= 3:
			return " em %s" % CareerLog.seconds_text(int(r.secs))
		return " no %s round" % CareerLog.ordinal(int(r.round), false)
	if String(r.kind) == "dec" and int(r.round) >= 5:
		return " depois de %s rounds" % CareerLog.number(int(r.round), false)
	return ""


## " dos pesos-leves" ("" quando a categoria não está registrada).
func of_div(r: Dictionary) -> String:
	if int(r.tier) < 2:
		return " da organização"
	return " dos %s" % Matchmaker.division_name(String(r.div), true) if String(r.div) != "" else ""


## O que a luta fez com o cinturão, para colar no fim da frase.
func belt_end(r: Dictionary) -> String:
	var div := of_div(r)
	match String(r.belt):
		"conquista":
			if bool(r.get("second", false)):
				return " e ganhou outro cinturão, o%s" % div if div != "" else " e ganhou mais um cinturão"
			return pick("ganha", [" e ganhou o cinturão%s", " e conquistou o cinturão%s"]) % div
		"reconquista":
			return " e recuperou o cinturão%s" % div
		"defesa":
			var n := int(r.get("def", 1))
			if n == 1:
				return " e fez a primeira defesa do cinturão"
			return pick("defende", [" e manteve o cinturão pela %s vez", " e fez a %s defesa do cinturão"]) % CareerLog.ordinal(n, true)
		"perde":
			var had := int(r.get("def", 0))
			return " e perdeu o cinturão%s%s" % [div, ", depois de %s" % CareerLog.count(had, "defesa", "defesas") if had > 0 else ""]
		"tenta":
			return " na disputa do cinturão%s" % div
		"empata":
			return " e continuou com o cinturão"
		"interino":
			return " e ficou com o cinturão interino%s" % div
		"interino_nao":
			return " na disputa do cinturão interino%s" % div
		"bmf":
			return " e ficou com o cinturão BMF"
		"bmf_nao":
			return " na disputa do cinturão BMF"
		"final":
			return " e venceu a final do %s" % ("The Ultimate Fighter" if String(r.event).contains("Ultimate Fighter") else "torneio")
		"final_nao":
			return " na final do %s" % ("The Ultimate Fighter" if String(r.event).contains("Ultimate Fighter") else "torneio")
	if bool(r.h.get("title", false)) and String(r.res) in ["E", "SR"]:
		return " na disputa do cinturão%s" % div
	return ""


## A frase inteira da luta, começando por `lead` (a passagem de tempo, já com vírgula).
func fight(r: Dictionary, lead := "", event := true) -> String:
	var t := act(r) + when(r)
	var belt := belt_end(r)
	var place := at_event(r) if event else ""
	# "na disputa do cinturão" completa o verbo; "e ganhou o cinturão" vem depois do evento.
	if belt != "" and not belt.begins_with(" e "):
		t += belt
		belt = ""
	if place.begins_with("("):
		t += " " + place
	elif place != "":
		t += ", %s" % place + ("," if belt != "" else "")
	return close(lead + t + belt)


## Até `limit` fatos da luta com peso mínimo `least`, sem os que a frase já contou.
static func facts(r: Dictionary, limit := 1, least := 4.5, skip: Array = []) -> String:
	var out := PackedStringArray()
	for it: Array in r.facts:
		if out.size() >= limit or float(it[0]) < least:
			break
		if not String(it[2]) in skip:
			out.append(String(it[1]))
	return " ".join(out)


# --- As lutas que não ganham frase própria -------------------------------------------------

## "Venceu também Fulano, Beltrano e Sicrano, todos por nocaute, e perdeu para Outro."
func rest(rows: Array, between := false) -> String:
	if rows.is_empty():
		return ""
	var wins := rows.filter(func(r: Dictionary) -> bool: return r.res == "V" and r.belt != "defesa")
	var kept := rows.filter(func(r: Dictionary) -> bool: return r.res == "V" and r.belt == "defesa")
	var falls := rows.filter(func(r: Dictionary) -> bool: return r.res == "D")
	var ties := rows.filter(func(r: Dictionary) -> bool: return r.res == "E")
	var void_ := rows.filter(func(r: Dictionary) -> bool: return not r.res in ["V", "D", "E"])
	var parts := PackedStringArray()
	if not wins.is_empty():
		var alike := _same_way(wins)
		parts.append("%s %s%s%s" % [pick("resto", ["venceu", "bateu", "passou por"]), _names(wins), alike, "," if alike != "" and wins.size() < rows.size() else ""])
	if not kept.is_empty():
		parts.append("defendeu o cinturão contra %s" % _names(kept))
	if not falls.is_empty():
		parts.append("perdeu para %s" % _names(falls))
	if not ties.is_empty():
		parts.append("empatou com %s" % _names(ties))
	if not void_.is_empty():
		parts.append("teve sem resultado a luta com %s" % _names(void_))
	var lead := pick("entre", ["No caminho, ", "Nesse meio-tempo, ", "Entre uma e outra, "]) if between else pick("tambem", ["Nesse período, também ", "Também ", "Na mesma fase, "])
	if rows.size() == 1 and between:
		lead = pick("um", ["Depois, ", "No caminho, "])
	return close(lead + CareerLog.list(parts))


static func _names(rows: Array) -> String:
	var out: Array = []
	var seen := {}
	for r: Dictionary in rows:
		seen[r.name] = int(seen.get(r.name, 0)) + 1
	for name: String in seen:
		out.append(name if int(seen[name]) == 1 else "%s (%s vezes)" % [name, CareerLog.number(int(seen[name]))])
	return CareerLog.list(out)


func _same_way(rows: Array) -> String:
	if rows.size() < 2:
		return ""
	var word := ("os dois" if rows.size() == 2 else "todos") if not she else ("as duas" if rows.size() == 2 else "todas")
	for k: String in ["ko", "sub", "dec"]:
		if rows.all(func(r: Dictionary) -> bool: return String(r.kind) == k):
			return ", %s por %s" % [word, {"ko": "nocaute", "sub": "finalização", "dec": "decisão"}[k]]
	if rows.size() >= 3 and rows.all(func(r: Dictionary) -> bool: return String(r.kind) in ["ko", "sub", "med"]):
		return ", %s antes do fim" % word
	return ""


# --- Vida fora das lutas -------------------------------------------------------------------

## Um acontecimento do registro da vida ("Casou em Recife.") com a data na frente.
static func dated(week: int, text: String) -> String:
	var d := GameWorld.date_of(week)
	var verb := text.get_slice(" ", 0).to_lower().trim_suffix(",")
	var joins := verb in ["disse", "foi", "fez", "diz", "deu", "pôs", "abre", "entra", "pega", "anuncia", "gostou"] or verb.ends_with("ou") or verb.ends_with("eu") or verb.ends_with("iu")
	if joins:
		return close("em %s, %s" % [month_of(d), text.substr(0, 1).to_lower() + text.substr(1)])
	return close(("em %s, %s" if text.contains(": ") else "%s: %s") % [month_of(d), text.substr(0, 1).to_lower() + text.substr(1)])
