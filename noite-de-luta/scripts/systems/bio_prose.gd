class_name BioProse
extends RefCounted
## As palavras da biografia: transforma uma linha do `CareerLog` em frase ("Quatro meses depois,
## nocauteou Fulano com um cruzado no segundo round, no UFC 68, e ganhou o cinturão dos pesos-leves.").
##
## Um redator por atleta: a escolha das variações sai do número dele e anda em roda, então o texto é
## sempre o mesmo para a mesma carreira e a mesma construção não volta antes de as outras aparecerem.
## Nada aqui sorteia pelo mundo nem grava. A frase nasce em português e sai também em inglês e
## espanhol por `tx` (as chaves "bio|..." de data/i18n); tudo passa por `say`, que veste as marcas do
## mundo espelho.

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
	fem = she
	o = "a" if she else "o"
	ao = "ã" if she else "ão"
	_seed = hash([f.id, f.face_seed, f.root_name()[1]])


## A próxima variação da roda `key` para este atleta.
func pick(key: String, options: Array) -> String:
	var i := int(_wheel.get(key, absi(hash([_seed, key])) % options.size()))
	_wheel[key] = i + 1
	return String(options[i % options.size()])


## A biografia existe inteira neste idioma? Nos outros ela continua em português, sem misturar.
static func told() -> bool:
	return I18n.lang in ["en", "es"]


## Quem é a pessoa do texto que está sendo escrito (escolhe "{he|she}" na tradução).
static var fem := false
static var _forms: RegEx = null
static var _dates: RegEx = null


## A frase `text` no idioma do jogo, já com os `args` no lugar. Na tradução, "{1}", "{2}"... trocam a
## ordem dos trechos (e podem deixar algum de fora) e "{he|she}" escolhe pelo gênero do atleta.
static func tx(text: String, args: Variant = null) -> String:
	var t := text
	if told():
		t = I18n.exact("bio|" + text)
		if t == "":
			t = I18n.exact(text)
		if t == "":
			t = text
			if I18n.log_misses:
				I18n.note_miss("bio|" + text)
		if t.contains("|"):
			if _forms == null:
				_forms = RegEx.create_from_string("\\{([^{}|]*)\\|([^{}|]*)\\}")
			t = _forms.sub(t, "$2" if fem else "$1", true)
	if args == null:
		return t
	var a: Array = args if args is Array else [args]
	if t.contains("{1}") or t.contains("{2}") or t.contains("{3}") or t.contains("{4}"):
		for i in a.size():
			t = t.replace("{%d}" % (i + 1), str(a[i]))
		return t
	return t % a if t.contains("%") else t


## Um texto que vem de fora da biografia (a lesão, o prêmio, a história escrita): traduzido inteiro
## ou como está, nunca pela metade.
static func ext(text: String) -> String:
	if text == "" or not told():
		return text
	if text.contains(" · "):
		return " · ".join(PackedStringArray(Array(text.split(" · ")).map(func(x: String) -> String: return ext(x))))
	var own := I18n.exact("bio|" + text)
	if own != "":
		return tx(text)
	var out := I18n.whole(text)
	# Duas frases coladas ("Começou cedo. Boxe e wrestling"): cada uma por si, se todas têm tradução.
	if out == text and text.contains(". "):
		var parts := PackedStringArray()
		for piece: String in text.split(". "):
			var end := "." if text.contains(piece + ".") else ""
			var t := I18n.whole(piece + end)
			if t == piece + end and piece.count(" ") > 2:
				return _local_dates(text)
			parts.append(t.trim_suffix("."))
		out = ". ".join(parts) + ("." if text.ends_with(".") else "")
	return _local_dates(out)


static func _local_dates(t: String) -> String:
	if _dates == null:
		_dates = RegEx.create_from_string("(\\d{1,2}) (%s) (\\d{4})" % "|".join(PackedStringArray(Fmt.MONTHS)))
	var m := _dates.search(t)
	if m == null:
		return t
	return t.replace(m.get_string(), Fmt.date_short(int(m.get_string(1)), Fmt.MONTHS.find(m.get_string(2)) + 1, int(m.get_string(3))))


## "pesos-leves" / "lightweight" / "peso ligero".
static func div_name(div: String) -> String:
	var n := Matchmaker.division_name(div, true)
	return n.to_lower() if told() else n


## Em inglês a frase da luta pede o sujeito ("he ").
func subject() -> String:
	fem = she
	return ("she " if she else "he ") if I18n.lang == "en" else ""


static func _low(t: String) -> String:
	return t.substr(0, 1).to_lower() + t.substr(1) if told() else t


## " with a head kick", " con una patada alta": a chave "com GOLPE" quando o golpe pede frase própria;
## senão o nome do golpe com o artigo.
static func _way_abroad(way: String) -> String:
	var own := I18n.exact("bio|com " + way)
	if own != "":
		return " " + own
	var t := I18n.whole(way)
	if t == way and I18n.log_misses:
		I18n.note_miss("bio|com " + way)
	t = t.substr(0, 1).to_lower() + t.substr(1) if not t.begins_with("Ezekiel") else t
	var head := t.get_slice(" ", 0)
	if I18n.lang == "en":
		if t.ends_with("s"):
			return " with " + t
		return " with %s %s" % ["an" if t.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a", t]
	if head.ends_with("s"):
		return " con " + t
	return " con %s %s" % ["una" if head.ends_with("a") or head.ends_with("ión") else "un", t]


const _PAST_EN := ["won", "got", "left", "became", "fell", "had", "was", "went", "began", "said", "made", "took", "lost", "put", "gave", "sold", "bought", "set", "ran", "paid", "brought", "came", "hit", "spent", "told", "did"]
const _PAST_ES := ["fue", "se", "tuvo", "hizo", "dijo", "puso", "dio", "estuvo", "vino", "fueron"]


## "In March 2012, he got married in Recife." ou, quando o texto não começa pelo verbo, "March 2012: ...".
static func _dated_abroad(d: Dictionary, text: String) -> String:
	var verb := text.get_slice(" ", 0).to_lower().trim_suffix(",").trim_suffix(":")
	var low := text.substr(0, 1).to_lower() + text.substr(1)
	if I18n.lang == "en":
		if verb in _PAST_EN or verb.ends_with("ed"):
			return close("In %s, %s %s" % [month_of(d), "she" if fem else "he", low])
	elif verb in _PAST_ES or verb.ends_with("ó"):
		return close("En %s, %s" % [month_of(d), low])
	return close("%s: %s" % [month_of(d), text])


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
	if I18n.lang == "en":
		return "%s %d" % [month_name(int(d.month)), int(d.year)]
	return "%s de %d" % [month_name(int(d.month)), int(d.year)]


## "março" / "March" / "marzo". A biografia só existe em português, inglês e espanhol.
static func month_name(m: int) -> String:
	return tx(Fmt.MONTHS_FULL[clampi(m, 1, 12) - 1])


## "15 de março de 2012" (sem o dia quando ele não é conhecido).
static func day_text(d: Dictionary) -> String:
	if int(d.get("day", 0)) <= 0:
		return month_of(d)
	if I18n.lang == "en":
		return "%s %d, %d" % [month_name(int(d.month)), int(d.day), int(d.year)]
	return "%d de %s" % [int(d.day), month_of(d)]


## A passagem de tempo desde a última luta contada.
func since(from: Dictionary, r: Dictionary) -> String:
	if from.is_empty():
		return tx("Em %s, ", month_of(r.date))
	var gap := int(r.week) - int(from.week)
	if gap <= 0:
		return tx("Na mesma noite, ") if str(from.date) == str(r.date) else tx("Na mesma semana, ")
	if int(r.gap) >= CareerLog.LAYOFF:
		return tx("Depois de %s sem lutar, ", CareerLog.span(int(r.gap)))
	if gap == 1:
		return tx("Na semana seguinte, ")
	if gap <= 9:
		return tx("%s semanas depois, ", _cap(CareerLog.number(gap)))
	if gap > 104:
		return tx("Em %s, ", month_of(r.date))
	var later := tx("%s depois, ", _cap(CareerLog.span(gap)))
	if int(r.date.year) != int((from.date as Dictionary).year):
		return pick("tempo", [later, tx("Em %s, ", month_of(r.date)), tx("Já em %d, ", int(r.date.year)), later])
	return pick("tempo2", [later, tx("Em %s, ", month_name(int(r.date.month))), ""])


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


# --- A luta em frase ---------------------------------------------------------------------

## " com um chute alto", " com uma guilhotina", " com socos no chão" ("" sem o golpe).
static func with_way(r: Dictionary) -> String:
	var way := String(r.way)
	if way == "" or not String(r.kind) in ["ko", "sub"]:
		return ""
	if told():
		return _way_abroad(way)
	var head := way.get_slice(" ", 0)
	if head.ends_with("s"):
		return " com " + way
	return " com %s %s" % ["uma" if head in FEM_WAYS else "um", way]


## "no UFC 316", "at UFC 316" ou "(LFA 181)", sem o subtítulo com os nomes.
func at_event(r: Dictionary, paren := true) -> String:
	var name := event_name(r)
	if name == "":
		return ""
	if in_league(r):
		return tx("no %s", name)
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
	return tx("por decisão") if d in ["", "decisão"] else tx("por ") + ext(d)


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
						return pick("vko0", [tx("nocauteou %s"), tx("venceu %s por nocaute")]) % x
					return pick("vko", [tx("nocauteou %s%s"), tx("parou %s%s"), tx("nocauteou %s%s"), tx("derrubou %s%s")]) % [x, com]
				"sub":
					if com != "" and detail.begins_with("finalização técnica") and String(r.way) in CHOKES:
						return tx("apagou %s%s", [x, com])
					if com == "":
						return pick("vsub0", [tx("finalizou %s"), tx("venceu %s por finalização")]) % x
					return pick("vsub", [tx("finalizou %s%s"), tx("pegou %s%s"), tx("finalizou %s%s"), tx("fez %s desistir%s")]) % [x, com]
				"med":
					if detail.begins_with("desist"):
						return tx("venceu %s, que não voltou do corner", x)
					if detail.begins_with("les"):
						return tx("venceu %s, que se machucou", x)
					return tx("venceu %s por %s", [x, _low(ext(detail))])
				"dq":
					return tx("venceu %s por desclassificação", x)
				_:
					return pick("vdec", [tx("venceu %s %s"), tx("bateu %s %s"), tx("ganhou de %s %s"), tx("superou %s %s")]) % [x, _judges(r)]
		"D":
			match String(r.kind):
				"ko":
					if com == "":
						return tx("foi nocautead%s por %s", [o, x])
					return tx(pick("dko", ["foi nocautead%s por %s%s", "foi parad%s por %s%s"]), [o, x, com])
				"sub":
					if com == "":
						return tx("foi finalizad%s por %s", [o, x])
					return tx(pick("dsub", ["foi finalizad%s por %s%s", "foi peg%s por %s%s"]), [o, x, com])
				"med":
					if detail.begins_with("desist"):
						return tx("não voltou do corner contra %s", x)
					if detail.begins_with("les"):
						return tx("se machucou e perdeu para %s", x)
					return tx("perdeu para %s por %s", [x, _low(ext(detail))])
				"dq":
					return tx("perdeu para %s por desclassificação", x)
				_:
					return pick("ddec", [tx("perdeu para %s %s"), tx("caiu diante de %s %s"), tx("perdeu para %s %s")]) % [x, _judges(r)]
		"E":
			return tx("empatou com %s", x) + (" (%s)" % ext(detail) if detail.begins_with("empate ") else "")
	if String(r.h.get("was", "")) != "":
		return tx("teve a luta com %s anulada pelo antidoping", x)
	var why := detail.get_slice("(", 1).trim_suffix(")") if detail.contains("(") else ""
	return tx("viu a luta com %s terminar sem resultado%s", [x, " (%s)" % ext(why) if why != "" else ""])


## " no segundo round", " em 36 segundos", " depois de cinco rounds".
static func when(r: Dictionary) -> String:
	if String(r.kind) in ["ko", "sub", "med", "dq"]:
		if int(r.secs) <= 60 and int(r.secs) >= 3:
			return tx(" em %s", CareerLog.seconds_text(int(r.secs)))
		return tx(" no %s round", CareerLog.ordinal(int(r.round), false))
	if String(r.kind) == "dec" and int(r.round) >= 5:
		return tx(" depois de %s rounds", CareerLog.number(int(r.round), false))
	return ""


## " dos pesos-leves" ("" quando a categoria não está registrada).
func of_div(r: Dictionary) -> String:
	if int(r.tier) < 2:
		return tx(" da organização")
	return tx(" dos %s", div_name(String(r.div))) if String(r.div) != "" else ""


## O que a luta fez com o cinturão, para colar no fim da frase.
func belt_end(r: Dictionary) -> String:
	var div := of_div(r)
	match String(r.belt):
		"conquista":
			if bool(r.get("second", false)):
				return tx(" e ganhou outro cinturão, o%s", div) if div != "" else tx(" e ganhou mais um cinturão")
			return tx(pick("ganha", [" e ganhou o cinturão%s", " e conquistou o cinturão%s"]), div)
		"reconquista":
			return tx(" e recuperou o cinturão%s", div)
		"defesa":
			var n := int(r.get("def", 1))
			if n == 1:
				return tx(" e fez a primeira defesa do cinturão")
			return pick("defende", [tx(" e manteve o cinturão pela %s vez"), tx(" e fez a %s defesa do cinturão")]) % CareerLog.ordinal(n, true)
		"perde":
			var had := int(r.get("def", 0))
			return tx(" e perdeu o cinturão%s%s", [div, tx(", depois de %s", CareerLog.count(had, tx("defesa"), tx("defesas"))) if had > 0 else ""])
		"tenta":
			return tx(" na disputa do cinturão%s", div)
		"empata":
			return tx(" e continuou com o cinturão")
		"interino":
			return tx(" e ficou com o cinturão interino%s", div)
		"interino_nao":
			return tx(" na disputa do cinturão interino%s", div)
		"bmf":
			return tx(" e ficou com o cinturão BMF")
		"bmf_nao":
			return tx(" na disputa do cinturão BMF")
		"final":
			return tx(" e venceu a final do %s", ("The Ultimate Fighter" if String(r.event).contains("Ultimate Fighter") else tx("torneio")))
		"final_nao":
			return tx(" na final do %s", ("The Ultimate Fighter" if String(r.event).contains("Ultimate Fighter") else tx("torneio")))
	if bool(r.h.get("title", false)) and String(r.res) in ["E", "SR"]:
		return tx(" na disputa do cinturão%s", div)
	return ""


## A frase inteira da luta, começando por `lead` (a passagem de tempo, já com vírgula).
func fight(r: Dictionary, lead := "", event := true) -> String:
	var t := act(r) + when(r)
	var belt := belt_end(r)
	var place := at_event(r) if event else ""
	# "na disputa do cinturão" completa o verbo; "e ganhou o cinturão" vem depois do evento.
	if belt != "" and not belt.begins_with(tx(" e ")):
		t += belt
		belt = ""
	if place.begins_with("(") or place != "" and told():
		t += " " + place
	elif place != "":
		t += ", %s" % place + ("," if belt != "" else "")
	return close(lead + subject() + t + belt)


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
		parts.append("%s %s%s%s" % ([pick("resto", [tx("venceu"), tx("bateu"), tx("passou por")]), _names(wins), alike, "," if alike != "" and wins.size() < rows.size() else ""]))
	if not kept.is_empty():
		parts.append(tx("defendeu o cinturão contra %s", _names(kept)))
	if not falls.is_empty():
		parts.append(tx("perdeu para %s", _names(falls)))
	if not ties.is_empty():
		parts.append(tx("empatou com %s", _names(ties)))
	if not void_.is_empty():
		parts.append(tx("teve sem resultado a luta com %s", _names(void_)))
	var lead := pick("entre", [tx("No caminho, "), tx("Nesse meio-tempo, "), tx("Entre uma e outra, ")]) if between else pick("tambem", [tx("Nesse período, também "), tx("Também "), tx("Na mesma fase, ")])
	if rows.size() == 1 and between:
		lead = pick("um", [tx("Depois, "), tx("No caminho, ")])
	return close(lead + CareerLog.list(parts))


static func _names(rows: Array) -> String:
	var out: Array = []
	var seen := {}
	for r: Dictionary in rows:
		seen[r.name] = int(seen.get(r.name, 0)) + 1
	for name: String in seen:
		out.append(name if int(seen[name]) == 1 else tx("%s (%s vezes)", [name, CareerLog.number(int(seen[name]))]))
	return CareerLog.list(out)


func _same_way(rows: Array) -> String:
	if rows.size() < 2:
		return ""
	var word := (tx("os dois") if rows.size() == 2 else tx("todos")) if not she else (tx("as duas") if rows.size() == 2 else tx("todas"))
	for k: String in ["ko", "sub", "dec"]:
		if rows.all(func(r: Dictionary) -> bool: return String(r.kind) == k):
			return tx(", %s por %s", [word, {"ko": tx("nocaute"), "sub": tx("finalização"), "dec": tx("decisão")}[k]])
	if rows.size() >= 3 and rows.all(func(r: Dictionary) -> bool: return String(r.kind) in ["ko", "sub", "med"]):
		return tx(", %s antes do fim", word)
	return ""


# --- Vida fora das lutas -------------------------------------------------------------------

## Um acontecimento do registro da vida ("Casou em Recife.") com a data na frente.
static func dated(week: int, text: String) -> String:
	var d := GameWorld.date_of(week)
	if told():
		return _dated_abroad(d, text)
	var verb := text.get_slice(" ", 0).to_lower().trim_suffix(",")
	var joins := verb in ["disse", "foi", "fez", "diz", "deu", "pôs", "abre", "entra", "pega", "anuncia", "gostou"] or verb.ends_with("ou") or verb.ends_with("eu") or verb.ends_with("iu")
	if joins:
		return close("em %s, %s" % [month_of(d), text.substr(0, 1).to_lower() + text.substr(1)])
	return close(("em %s, %s" if text.contains(": ") else "%s: %s") % [month_of(d), text.substr(0, 1).to_lower() + text.substr(1)])
