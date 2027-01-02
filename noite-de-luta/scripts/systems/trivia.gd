class_name Trivia
extends RefCounted
## Curiosidades, recordes pessoais e o almanaque do elenco (4.22).
##
## Sobre atleta real só entra o que é verdade: a ficha publicada, a carreira de verdade
## (`RealBouts`), o que aconteceu dentro da carreira do jogador e os fatos escritos à mão em
## `data/world/curiosidades.json`, com a fonte de cada um. As lutas antigas que o jogo sorteia para
## completar um cartel nunca viram curiosidade. "Nunca" e "sempre" só valem com a carreira inteira.
##
## Consultar não sorteia nem grava. As contas do elenco ficam guardadas por semana.

const Splits := preload("res://scripts/systems/fight_splits.gd")
const Stats := preload("res://scripts/systems/fighter_stats.gd")
const Book := preload("res://scripts/systems/athlete_book.gd")
const PATH := "res://data/world/curiosidades.json"
## Último dia de cada signo, de janeiro a dezembro.
const SIGNS := [[20, "Capricórnio"], [18, "Aquário"], [20, "Peixes"], [20, "Áries"], [20, "Touro"], [20, "Gêmeos"],
	[22, "Câncer"], [22, "Leão"], [22, "Virgem"], [22, "Libra"], [21, "Escorpião"], [21, "Sagitário"]]
## Jeitos raros de ganhar: detalhe da súmula e como se diz.
const RARE := {
	"twister": "twister", "ezequiel": "ezequiel", "omoplata": "omoplata", "botinha": "botinha",
	"estrangulamento norte-sul": "estrangulamento norte-sul", "chave de calcanhar": "chave de calcanhar",
	"chave de joelho": "chave de joelho", "americana": "americana", "anaconda": "anaconda",
	"backfist giratório": "backfist giratório", "chute giratório": "chute giratório",
	"joelhada voadora": "joelhada voadora", "chutes nas pernas": "chutes na perna",
}
const ORGS := ["Bellator", "PFL", "Strikeforce", "PRIDE", "WEC", "ONE", "RIZIN", "KSW", "Cage Warriors", "Invicta", "LFA",
	"DREAM", "Affliction", "EliteXC", "World Series of Fighting", "M-1", "ACB", "ACA", "Oktagon", "Jungle Fight", "Shooto", "Pancrase", "DEEP",
	"Eagle FC", "BRAVE CF", "UAE Warriors", "Titan FC", "CFFC", "King of the Cage", "Road FC"]
## A ficha publicada às vezes traz o estado ou a província no lugar da cidade.
const NOT_TOWN := ["Dagestan", "Chechnya", "Liaoning", "Vojvodina", "Xinjiang", "Sichuan", "Heilongjiang", "Inner Mongolia",
	"Santiago Metropolitan Region", "Hawaii", "California", "Texas", "Florida", "Bavaria", "Punjab", "Queensland"]
const TOWNS := {"London": "Londres", "New York": "Nova York", "Philadelphia": "Filadélfia", "Mexico City": "Cidade do México", "Seoul": "Seul",
	"Brasilia": "Brasília", "Moscow": "Moscou", "Tokyo": "Tóquio", "Warsaw": "Varsóvia", "Prague": "Praga", "Belgrade": "Belgrado", "Rome": "Roma",
	"Milan": "Milão", "Beijing": "Pequim", "Shanghai": "Xangai", "Havana": "Havana", "Wlodawa": "Włodawa", "Dushanbe": "Duchambe", "Beirut": "Beirute"}

static var _doc := {}
static var _born := {}
static var _cast := {}
static var _cast_key := ""
static var _shelf: Array = []
static var _shelf_key := ""


# --- Fontes ------------------------------------------------------------------------------

static func written(w: GameWorld, f: Fighter) -> Array:
	if MirrorWorld.is_mirror(w) or not _real(w, f):
		return []
	if _doc.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = raw if raw is Dictionary else {"atletas": {}}
	var it: Dictionary = (_doc["atletas"] as Dictionary).get(RealPhotos.slug_of(f), {})
	# O nascimento evita que um homônimo receba a história de outro.
	if it.is_empty() or int(it.get("nasc", f.birth_year)) != f.birth_year:
		return []
	return it.get("fatos", [])


static func _real(w: GameWorld, f: Fighter) -> bool:
	return RealWorld.is_real(w) and (RealWorld.is_real_fighter(f) or History.is_legend(w, f))


## A ficha publicada pelo identificador do UFCStats ({} para quem não tem).
static func sheet(f: Fighter) -> Dictionary:
	if _born.is_empty():
		_born["_"] = {}
		var all := Book.published()
		for key: String in all:
			if (all[key] as Dictionary).has("ufcstats"):
				_born[String(all[key].ufcstats)] = all[key]
	return _born.get(String(f.vida.get("ufcstats", "-")), {})


## Nascimento completo [ano, mês, dia]. O de um atleta real vem da ficha publicada, quando ela bate com
## a do jogo; o de um fictício sai sempre igual, tirado do número dele.
static func birth(w: GameWorld, f: Fighter) -> Array:
	if not _real(w, f):
		return [f.birth_year, f.birth_month, 1 + absi(hash([f.id, f.face_seed, "dia"])) % 28]
	var p := String(sheet(f).get("nascimento", "")).split("-")
	if p.size() != 3 or int(p[0]) != f.birth_year or int(p[1]) != f.birth_month:
		return []
	return [int(p[0]), int(p[1]), int(p[2])]


static func sign_of(month: int, day: int) -> String:
	return String(SIGNS[month - 1 if day <= int(SIGNS[month - 1][0]) else month % 12][1])


## As lutas que podem ser citadas: {rows, whole}. `whole`: a carreira inteira está aqui.
static func career(w: GameWorld, f: Fighter) -> Dictionary:
	var rows := Splits.log_of(w, f)
	if not _real(w, f):
		return {"rows": rows, "whole": rows.size() >= f.fights() - int(f.record.get("nc", 0))}
	rows = rows.filter(func(h: Dictionary) -> bool: return bool(h.get("real", false)) or not bool(h.get("past", false)))
	return {"rows": rows, "whole": RealWorld.is_real_fighter(f) and RealBouts.full(RealBouts.key_of(f)) and rows.size() >= f.fights() - int(f.record.get("nc", 0))}


static func _day(h: Dictionary) -> Dictionary:
	if h.has("event_date"):
		var p := String(h.event_date).split("-")
		if p.size() == 3:
			return {"year": int(p[0]), "month": int(p[1]), "day": int(p[2])}
	return GameWorld.date_of(int(h.get("week", 0)), 5)


static func _serial(d: Dictionary) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 0, "minute": 0, "second": 0}) / 86400)


static func _span(days: int) -> String:
	var months := roundi(days / 30.44)
	var years := floori(months / 12.0)
	months -= years * 12
	var out := Fmt.plural(years, "ano", "anos") if years > 0 else ""
	if months > 0:
		out += (_t(" e ") if out != "" else "") + Fmt.plural(months, "mês", "meses")
	return out


static func _month_in(m: int) -> String:
	return Fmt.month_full(m) if I18n.lang in ["en", "de"] else Fmt.month_full(m).to_lower()


static func _clock(sec: int) -> String:
	if sec < 60:
		return Fmt.plural(sec, "segundo", "segundos")
	return "%d:%02d" % [floori(sec / 60.0), sec % 60]


static func _names(list: Array) -> String:
	list = list.map(func(s: Variant) -> String: return _t(String(s)))
	if list.size() <= 1:
		return "".join(list)
	return ", ".join(list.slice(0, list.size() - 1)) + _t(" e ") + String(list[-1])


static func _detail(h: Dictionary) -> String:
	var t := String(h.get("detail", ""))
	return t.get_slice("(", 1).trim_suffix(")") if t.contains("(") else ""


## O elenco da liga nesta semana, já separado para as comparações.
static func cast(w: GameWorld) -> Dictionary:
	var key := "%d:%d:%d" % [w.get_instance_id(), w.week, w.fighters.size()]
	if key == _cast_key:
		return _cast
	_cast_key = key
	var out := {"all": [], "div": {}, "nation": {}, "last": {}, "nick": {}, "city": {}, "day": {}, "born": {}}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or not Stats.in_league(w, f):
			continue
		out.all.append(f)
		_into(out.div, f.division, f)
		_into(out.nation, f.nation, f)
		_into(out.last, f.last.to_lower(), f)
		_into(out.born, f.birth_year * 12 + f.birth_month, f)
		if f.nickname.length() >= 3:
			_into(out.nick, f.nickname.to_lower().trim_prefix("the ").strip_edges(), f)
		var town := _town(w, f)
		if town != "":
			_into(out.city, town, f)
		var b := birth(w, f)
		if not b.is_empty():
			_into(out.day, "%d/%d" % [b[2], b[1]], f)
	_cast = out
	return out


static func _into(d: Dictionary, key: Variant, f: Fighter) -> void:
	if not d.has(key):
		d[key] = []
	(d[key] as Array).append(f)


## A cidade como chave de comparação. Nos Estados Unidos o estado entra, porque os nomes se repetem.
static func _town(w: GameWorld, f: Fighter) -> String:
	if not _real(w, f):
		return f.city
	var parts := String(sheet(f).get("cidade", "")).split(", ", false)
	if parts.size() < 2 or parts[0].begins_with("State of") or parts[0].begins_with("Republic") or parts[0] in NOT_TOWN or (parts[0].length() <= 3 and parts[0] == parts[0].to_upper()):
		return ""
	return parts[0] + ("|" + parts[1] if f.nation == "USA" and parts.size() >= 3 else "")


static func _town_name(key: String) -> String:
	var name := key.get_slice("|", 0)
	return _t(String(TOWNS.get(name, name)))


# --- Curiosidades ------------------------------------------------------------------------

## [{k, g, t, w}, ...] da melhor para a mais comum, alternando os assuntos.
static func of(w: GameWorld, f: Fighter, limit := 24) -> Array:
	BioProse.fem = f.is_female()
	var list: Array = []
	var hand := written(w, f)
	for i in hand.size():
		_put(list, "mao%d" % i, "vida", String(hand[i]), 12.0 - i * 0.4)
	var log := career(w, f)
	_from_log(w, f, log, list)
	_from_record(f, log, list)
	_from_people(w, f, list)
	_from_body(w, f, list)
	_from_birth(w, f, log, list)
	_from_book(w, f, list)
	_from_music(w, f, list)
	return _mix(list, limit)


## A frase no idioma do jogo, já com os dados. Em inglês e espanhol segue a biografia ("bio|frase",
## gênero e ordem próprios); nos outros, o catálogo comum, que também pode mudar a ordem.
static func _t(text: String, args: Variant = null) -> String:
	if BioProse.told():
		return BioProse.tx(text, args)
	var t := I18n.t(text)
	if args == null:
		return t
	var a: Array = args if args is Array else [args]
	if t.contains("{1}") or t.contains("{2}") or t.contains("{3}"):
		for i in a.size():
			t = t.replace("{%d}" % (i + 1), str(a[i]))
		return t
	return t % a


static func _put(list: Array, key: String, group: String, text: String, weight: float) -> void:
	list.append({"k": key, "g": group, "t": text, "w": weight})


## Cada assunto já usado perde força, para as primeiras não falarem todas da mesma coisa.
static func _mix(list: Array, limit: int) -> Array:
	var out: Array = []
	var used := {}
	var left := list.duplicate()
	while not left.is_empty() and out.size() < limit:
		var best := 0
		var top := -INF
		for i in left.size():
			var it: Dictionary = left[i]
			var v := float(it.w) - 2.2 * int(used.get(it.g, 0))
			if v > top + 0.0001:
				top = v
				best = i
		var pick: Dictionary = left.pop_at(best)
		used[pick.g] = int(used.get(pick.g, 0)) + 1
		out.append(pick)
	return out


static func _from_log(w: GameWorld, f: Fighter, log: Dictionary, list: Array) -> void:
	var rows: Array = log.rows
	if rows.size() < 2:
		return
	var she := f.is_female()
	var whole: bool = log.whole
	var wins: Array = rows.filter(func(h: Dictionary) -> bool: return h.res == "V")
	var losses: Array = rows.filter(func(h: Dictionary) -> bool: return h.res == "D")
	# Vitória relâmpago.
	var quick := {}
	for h: Dictionary in wins:
		if String(h.method) in ["KO", "TKO", "FIN"] and int(h.round) == 1 and roundi(float(h.time)) >= 3 and (quick.is_empty() or float(h.time) < float(quick.time)):
			quick = h
	if not quick.is_empty() and float(quick.time) <= 45.0:
		_put(list, "relampago", "luta", _t("Já ganhou uma luta em %s, contra %s, em %d.", [_clock(roundi(float(quick.time))), quick.opp_name, int(_day(quick).year)]), 9.8 - float(quick.time) * 0.06)
	var early := wins.filter(func(h: Dictionary) -> bool: return int(h.round) == 1 and not String(h.method) in ["DEC", "DQ"]).size()
	if early >= 4 and early * 2 >= wins.size() and whole:
		_put(list, "primeiro", "luta", _t("%d das %d vitórias saíram no primeiro round.", [early, wins.size()]), 5.6 + 1.6 * early / wins.size())
	# Mais de uma luta no mesmo dia (torneios).
	var days := {}
	var years := {}
	for h: Dictionary in rows:
		var d := _day(h)
		var k := _serial(d)
		if h.has("event_date"):
			days[k] = (days.get(k, []) as Array) + [h]
		years[int(d.year)] = int(years.get(int(d.year), 0)) + 1
	for k: int in days:
		if (days[k] as Array).size() >= 2 and String(days[k][0].event) == String(days[k][1].event):
			var many := (days[k] as Array).size()
			_put(list, "noite", "luta", _t("Lutou %s na mesma noite, em %d.", [_t("duas vezes") if many == 2 else _t("%d vezes", many), int(_day(days[k][0]).year)]), 9.0 + many * 0.3)
			break
	var busy := 0
	for y: int in years:
		if int(years[y]) >= 5 and int(years[y]) > int(years.get(busy, 0)):
			busy = y
	if busy > 0:
		_put(list, "ano", "luta", _t("Lutou %d vezes só em %d.", [int(years[busy]), busy]), 4.6 + 0.35 * int(years[busy]))
	# Pausas, sequências e voltas por cima.
	var gap := 0
	var after := {}
	var twice := false
	for i in range(1, rows.size()):
		var pause := _serial(_day(rows[i])) - _serial(_day(rows[i - 1]))
		if pause > gap:
			gap = pause
			after = rows[i]
		twice = twice or (rows[i].res == "D" and rows[i - 1].res == "D")
	if whole and gap >= 550:
		_put(list, "pausa", "tempo", _t("Ficou %s sem uma luta de MMA e %s em %d.", [_span(gap), _t(String({"V": "voltou com vitória", "D": "perdeu na volta"}.get(after.res, "voltou com empate"))), int(_day(after).year)]), 5.4 + minf(gap / 365.0, 6.0) * 0.4)
	if whole and losses.size() >= 3 and not twice:
		_put(list, "duas", "cartel", _t("Perdeu %d vezes na carreira e nunca duas seguidas.", losses.size()), 6.6 + minf(losses.size(), 8) * 0.2)
	if whole and rows[0].res == "D" and wins.size() >= 8:
		_put(list, "estreia", "cartel", _t("Perdeu a estreia no profissional. Depois dela, já ganhou %d.", wins.size()), 7.0)
	# Adversários.
	var by := {}
	var nations := {}
	var champs: Array = []
	var known := true
	for h: Dictionary in rows:
		var key := String(h.opp_name)
		by[key] = (by.get(key, []) as Array) + [h]
		var o := w.fighter(int(h.get("opp", -1)))
		if o != null:
			nations[o.nation] = true
			if h.res == "V" and o.titles_won > 0 and not o.display_name() in champs:
				champs.append(o.display_name())
		if h.res == "D" and (o == null or o.titles_won <= 0):
			known = false
	for name: String in by:
		var met: Array = by[name]
		if name == "" or name == _t("Adversário não identificado"):
			continue
		var won := met.filter(func(h: Dictionary) -> bool: return h.res == "V").size()
		var lost := met.filter(func(h: Dictionary) -> bool: return h.res == "D").size()
		if met.size() >= 3:
			var tally := _t("e ganhou todas") if won == met.size() else (_t("e perdeu todas") if lost == met.size() else "")
			if tally == "":
				var bits: Array = []
				for it: Array in [[won, "vitória", "vitórias"], [lost, "derrota", "derrotas"], [met.size() - won - lost, "empate", "empates"]]:
					if int(it[0]) > 0:
						bits.append(Fmt.plural(it[0], it[1], it[2]))
				tally = _t("com %s", _names(bits))
			_put(list, "serie" + name, "rival", _t("Já enfrentou %s %d vezes %s." if won == met.size() or lost == met.size() else "Já enfrentou %s %d vezes, %s.", [name, met.size(), tally]), 7.2 + met.size() * 0.2)
		elif met.size() == 2 and met[0].res == "D" and met[1].res == "V":
			var y0 := int(_day(met[0]).year)
			var y1 := int(_day(met[1]).year)
			_put(list, "troco" + name, "rival", _t("Perdeu para %s em %d e deu o troco no mesmo ano.", [name, y0]) if y0 == y1 else _t("Perdeu para %s em %d e deu o troco em %d.", [name, y0, y1]), 6.4)
	if whole and losses.size() >= 2 and known:
		_put(list, "socampeao", "rival", _t("Só perdeu para quem já teve cinturão."), 8.6)
	if champs.size() >= 2:
		_put(list, "campeoes", "rival", _t("Já venceu %s, %s.", [_names(champs.slice(0, 4)), I18n.t("todas donas de cinturão em algum momento" if she else "todos donos de cinturão em algum momento")]), 6.6 + minf(champs.size(), 5) * 0.35)
	if nations.size() >= 7:
		_put(list, "paises", "rival", _t("Já enfrentou gente de pelo menos %d países.", nations.size()), 4.2 + nations.size() * 0.1)
	# Como as lutas acabam.
	var ways := {}
	for h: Dictionary in wins:
		var t := _detail(h)
		if String(h.method) == "FIN" and not t in ["", "outra"]:
			ways[t] = int(ways.get(t, 0)) + 1
		elif RARE.has(t):
			ways[t] = int(ways.get(t, 0)) + 1
		if RARE.has(t) and bool(h.get("real", not h.get("past", false))):
			_put(list, "raro" + t, "golpe", _t("Já ganhou por %s, contra %s, em %d.", [I18n.t(String(RARE[t])), h.opp_name, int(_day(h).year)]), 7.6 if t in ["twister", "ezequiel", "omoplata", "backfist giratório"] else 6.2)
	var kinds := ways.keys().filter(func(t: String) -> bool: return not t in ["backfist giratório", "chute giratório", "joelhada voadora", "chutes nas pernas"])
	kinds.sort_custom(func(a: String, b: String) -> bool: return int(ways[a]) > int(ways[b]) if int(ways[a]) != int(ways[b]) else a < b)
	if kinds.size() >= 4:
		_put(list, "variedade", "golpe", _t("Já finalizou de %d jeitos diferentes: %s.", [kinds.size(), _names(kinds)]), 6.4 + kinds.size() * 0.3)
	for t: String in kinds:
		if int(ways[t]) >= 5:
			_put(list, "marca" + t, "golpe", _t("Tem %d vitórias por %s.", [int(ways[t]), _t(t)]), 5.4 + int(ways[t]) * 0.2)
	var split := rows.filter(func(h: Dictionary) -> bool: return String(h.get("detail", "")) == "decisão dividida")
	if split.size() >= 3:
		var kept := split.filter(func(h: Dictionary) -> bool: return h.res == "V").size()
		_put(list, "dividida", "cartel", _t("Os juízes já se dividiram em %d lutas dela: ganhou %d." if she else "Os juízes já se dividiram em %d lutas dele: ganhou %d.", [split.size(), kept]), 4.8 + split.size() * 0.3)
	# Tempo de trabalho.
	var total := 0
	var longest := 0
	for h: Dictionary in rows:
		total += Splits.seconds(h)
		longest += int(int(h.round) >= 5)
	if whole and rows.size() >= 8:
		var mean := roundi(float(total) / rows.size())
		if mean <= 285:
			_put(list, "curtas", "tempo", _t("As lutas duram, em média, %s. Menos de um round.", _clock(mean)), 7.0)
		elif not rows.any(func(h: Dictionary) -> bool: return String(h.method) in ["DEC", "EMP"]):
			_put(list, "juizes", "tempo", _t("Nenhuma das %d lutas chegou à decisão dos juízes.", rows.size()), 8.4)
		elif total >= 4 * 3600:
			_put(list, "horas", "tempo", _t("Somando todas as lutas, já passou mais de %d horas lutando.", floori(total / 3600.0)), 4.6)
	if longest >= 4:
		_put(list, "cinco", "tempo", _t("Já foi ao quinto round %d vezes.", longest), 4.8 + longest * 0.15)
	# Eventos.
	for h: Dictionary in rows:
		var ev := String(h.get("event", ""))
		for n: String in ["UFC 1", "UFC 100", "UFC 200", "UFC 300"]:
			if ev == n or ev.begins_with(n + ":"):
				_put(list, n, "evento", _t("Lutou no %s, contra %s.", [n, h.opp_name]), 6.5)
	var belts := {}
	for h: Dictionary in rows:
		if String(h.get("div", "")) != "":
			belts[String(h.div)] = true
	if belts.size() >= 3:
		_put(list, "pesos", "corpo", _t("Já lutou em %d categorias: %s.", [belts.size(), _names(belts.keys().map(func(d: String) -> String: return Matchmaker.division_short(d).to_lower()))]), 6.8)
	var orgs: Array = []
	for o: String in ORGS:
		if rows.any(func(h: Dictionary) -> bool: return h.has("event_date") and (String(h.event).begins_with(o + " ") or String(h.event).begins_with(o + ":"))):
			orgs.append(o)
	if orgs.size() >= 3 and not MirrorWorld.is_mirror(w):
		_put(list, "ligas", "evento", _t("Também já lutou em %s.", _names(orgs.slice(0, 5))), 5.2 + orgs.size() * 0.2)
	_dates(w, f, rows, list)


## Lutas em datas marcantes: aniversário, virada do ano, sexta-feira 13.
static func _dates(w: GameWorld, f: Fighter, rows: Array, list: Array) -> void:
	var b := birth(w, f)
	var eves: Array = []
	var fridays: Array = []
	for h: Dictionary in rows:
		if not h.has("event_date") and bool(h.get("past", false)):
			continue
		var d := _day(h)
		if not b.is_empty() and int(d.month) == b[1] and int(d.day) == b[2]:
			_put(list, "aniversario", "data", _t("Lutou no dia em que fez %d anos e %s.", [int(d.year) - b[0], _end(h)]), 9.4)
		elif int(d.month) == 12 and int(d.day) == 31:
			eves.append(h)
		elif int(d.day) == 13 and int(Time.get_datetime_dict_from_unix_time(_serial(d) * 86400).weekday) == 5:
			fridays.append(h)
	if eves.size() == 1:
		_put(list, "virada", "data", _t("Passou o último dia de %d lutando e %s.", [int(_day(eves[0]).year), _end(eves[0])]), 6.8)
	elif eves.size() > 1:
		_put(list, "virada", "data", _t("Já lutou %d vezes num 31 de dezembro.", eves.size()), 7.2 + eves.size() * 0.1)
	if fridays.size() == 1:
		_put(list, "sexta13", "data", _t("Lutou numa sexta-feira 13, em %d, e %s.", [int(_day(fridays[0]).year), _end(fridays[0])]), 6.6)
	elif fridays.size() > 1:
		_put(list, "sexta13", "data", _t("Já lutou %d vezes numa sexta-feira 13.", fridays.size()), 7.0)


static func _end(h: Dictionary) -> String:
	if BioProse.told():
		return BioProse.tx(String({"V": "ganhou (só)", "D": "perdeu (só)"}.get(h.res, "empatou (só)")))
	return I18n.t(String({"V": "ganhou", "D": "perdeu"}.get(h.res, "empatou")))


static func _from_record(f: Fighter, _log: Dictionary, list: Array) -> void:
	if not f.is_pro():
		var a := f.amateur
		if int(a.get("w", 0)) + int(a.get("l", 0)) >= 3:
			_put(list, "amador", "cartel", _t("Tem %s no amador e ainda não estreou no profissional.", Fmt.plural(int(a.w) + int(a.l), "luta", "lutas")), 4.0)
		return
	var rec := f.record
	var she := f.is_female()
	var wins := int(rec.w)
	var losses := int(rec.l)
	if wins >= 6 and int(rec.dec_w) == 0:
		_put(list, "semjuiz", "cartel", _t("Nenhuma das %d vitórias precisou dos juízes.", wins), 8.2)
	if wins >= 6 and int(rec.ko_w) == wins:
		_put(list, "soko", "cartel", _t("Todas as %d vitórias foram por nocaute.", wins), 9.0)
	elif wins >= 6 and int(rec.sub_w) == wins:
		_put(list, "sofin", "cartel", _t("Todas as %d vitórias foram por finalização.", wins), 9.0)
	if losses >= 2 and f.fights() >= 15 and int(rec.ko_l) + int(rec.sub_l) == 0:
		_put(list, "parado", "cartel", _t("Em %d lutas, nunca perdeu antes do tempo acabar.", f.fights()), 7.8)
	elif losses >= 1 and f.fights() >= 15 and int(rec.ko_l) == 0:
		_put(list, "semko", "cartel", _t("Em %d lutas, nunca foi %s.", [f.fights(), _t("nocauteada") if she else _t("nocauteado")]), 5.6)
	elif losses >= 1 and f.fights() >= 15 and int(rec.sub_l) == 0:
		_put(list, "semfin", "cartel", _t("Em %d lutas, nunca foi %s.", [f.fights(), _t("finalizada") if she else _t("finalizado")]), 5.4)
	if int(rec.ko_w) >= 4 and int(rec.ko_w) == int(rec.sub_w):
		_put(list, "igual", "cartel", _t("Tem o mesmo número de nocautes e de finalizações: %d de cada.", int(rec.ko_w)), 5.8)
	if int(rec.d) >= 2:
		_put(list, "empates", "cartel", _t("Já terminou %d lutas empatadas.", int(rec.d)), 5.6)


static func _from_people(w: GameWorld, f: Fighter, list: Array) -> void:
	var c := cast(w)
	var she := f.is_female()
	var inside := not f.retired and Stats.in_league(w, f)
	var other := func(o: Fighter) -> bool: return o != f
	var called := func(o: Fighter) -> String: return o.display_name()
	var land := _t(DataDB.nation_name(f.nation))
	var mates: Array = c.nation.get(f.nation, [])
	if inside and mates.size() == 1:
		_put(list, "pais", "origem", _t("É o único nome do elenco que luta por este país: %s.", land), 8.0)
	elif inside and mates.size() <= 4:
		_put(list, "pais", "origem", _t("Só %d atletas do elenco lutam por este país: %s.", [mates.size(), land]), 5.6)
	elif inside and mates.filter(func(o: Fighter) -> bool: return o.division == f.division).size() == 1:
		_put(list, "pais", "origem", _t("Na categoria, ninguém mais luta por este país: %s.", land), 5.0)
	elif not inside and mates.is_empty():
		_put(list, "pais", "origem", _t("Este país não tem ninguém no elenco do %s hoje: %s.", [w.league_name(), land]), 4.4)
	var town := _town(w, f)
	if town != "":
		var near: Array = (c.city.get(town, []) as Array).filter(other)
		if near.size() in [1, 2, 3]:
			_put(list, "cidade", "origem", _t("É da mesma cidade que %s: %s.", [_names(near.map(called)), _town_name(town)]), 6.8)
		elif near.size() > 3 and inside:
			_put(list, "cidade", "origem", _t("%s tem %d atletas no elenco. É %s.", [_town_name(town), near.size() + 1, I18n.t("uma delas" if she else "um deles")]), 5.8)
		elif near.size() > 3:
			near.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
			_put(list, "cidade", "origem", _t("É da mesma cidade que %s: %s.", [_names(near.slice(0, 2).map(called)), _town_name(town)]), 5.4)
	var kin: Array = c.last.get(f.last.to_lower(), [])
	var rest := kin.filter(other)
	if inside and kin.size() >= 4:
		_put(list, "sobrenome", "nome", _t("O elenco tem %d atletas com o sobrenome %s.", [kin.size(), f.last]), 5.2 + minf(kin.size(), 12) * 0.12)
	elif rest.size() in [1, 2, 3]:
		_put(list, "sobrenome", "nome", _t("Divide o sobrenome com %s.", _names(rest.map(called))), 4.4)
	var nick: Array = (c.nick.get(f.nickname.to_lower().trim_prefix("the ").strip_edges(), []) as Array).filter(other)
	if f.nickname.length() >= 3 and not nick.is_empty():
		_put(list, "apelido", "nome", _t("Divide o apelido “%s” com %s.", [f.nickname, _names(nick.slice(0, 3).map(called))]), 7.4)
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ != null and champ != f and not f.retired:
		var gap := (f.birth_year * 12 + f.birth_month) - (champ.birth_year * 12 + champ.birth_month)
		if gap == 0:
			_put(list, "geracao", "idade", _t("Nasceu no mesmo mês e no mesmo ano que %s, %s da categoria.", [champ.display_name(), _t("campeã") if she else _t("campeão")]), 7.2)
		elif absi(gap) >= 72:
			_put(list, "geracao", "idade", _t("Tem %d anos a %s que %s, %s da categoria.", [floori(absi(gap) / 12.0), _t("menos") if gap > 0 else _t("mais"), champ.display_name(), _t("campeã") if she else _t("campeão")]), 3.4 + absi(gap) * 0.01)
	var same: Array = (c.born.get(f.birth_year * 12 + f.birth_month, []) as Array).filter(func(o: Fighter) -> bool: return o != f and o != champ)
	if not same.is_empty():
		same.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
		_put(list, "turma", "idade", _t("Nasceu no mesmo mês e no mesmo ano que %s.", (same[0] as Fighter).display_name()), 3.8)
	if not inside:
		return
	# Sequência em andamento.
	if f.streak >= 4:
		var better: Array = (c.all as Array).filter(func(o: Fighter) -> bool: return o != f and o.streak >= f.streak)
		if better.is_empty():
			_put(list, "sequencia", "cartel", _t("Tem a maior sequência de vitórias do elenco hoje: %d.", f.streak), 8.8)
		elif not better.any(func(o: Fighter) -> bool: return o.division == f.division):
			_put(list, "sequencia", "cartel", _t("Tem a maior sequência de vitórias da categoria hoje: %d.", f.streak), 6.8)


## Lugar numa medida da lista: quantos têm mais (ou menos) e quantos empatam.
static func _place(list: Array, f: Fighter, read: Callable, high: bool) -> Array:
	var mine := float(read.call(f))
	var ahead := 0
	var tied := 0
	for o: Fighter in list:
		if o == f:
			continue
		var v := float(read.call(o))
		if is_equal_approx(v, mine):
			tied += 1
		elif (v > mine) == high:
			ahead += 1
	return [ahead, tied]


static func _from_body(w: GameWorld, f: Fighter, list: Array) -> void:
	var c := cast(w)
	var she := f.is_female()
	var gap := f.reach_cm - f.height_cm
	if gap >= 12:
		_put(list, "bracos", "corpo", _t("De braços abertos, mede %d cm a mais do que a altura.", gap), 5.2 + (gap - 12) * 0.25)
	elif gap <= -4:
		_put(list, "bracos", "corpo", _t("De braços abertos, mede %d cm a menos do que a altura.", -gap), 5.6 - gap * 0.15)
	if f.retired or not Stats.in_league(w, f):
		return
	var here: Array = c.div[f.division]
	var sexes: Array = (c.all as Array).filter(func(o: Fighter) -> bool: return o.is_female() == she)
	var tall := func(o: Fighter) -> int: return o.height_cm
	var arm := func(o: Fighter) -> int: return o.reach_cm
	var born := func(o: Fighter) -> int: return o.birth_year * 12 + o.birth_month
	# [medida, maior?, no elenco, na categoria, valor]
	for it: Array in [
			[tall, true, "mais %s do elenco" % ("alta" if she else "alto"), "mais %s da categoria" % ("alta" if she else "alto"), Fmt.height(f.height_cm)],
			[tall, false, "mais %s do elenco" % ("baixa" if she else "baixo"), "mais %s da categoria" % ("baixa" if she else "baixo"), Fmt.height(f.height_cm)],
			[born, false, "mais %s do elenco" % ("velha" if she else "velho"), "mais %s da categoria" % ("velha" if she else "velho"), _t("%d anos", w.age_of(f))],
			[born, true, "mais %s do elenco" % ("nova" if she else "novo"), "mais %s da categoria" % ("nova" if she else "novo"), _t("%d anos", w.age_of(f))]]:
		var all := _place(sexes, f, it[0], it[1])
		var art := _t("a (artigo)" if she else "o (artigo)") if I18n.lang == "es" else ("a" if she else "o")
		var group := "idade" if it[0] == born else "corpo"
		var name := String(it[2]).get_slice(" ", 1)
		if all == [0, 0] and sexes.size() >= 40:
			_put(list, name, group, _t("É %s %s%s: %s.", [art, _t(String(it[2])), _t(" entre as mulheres") if she else "", it[4]]), 9.2)
			continue
		var mine := _place(here, f, it[0], it[1])
		if here.size() >= 10 and mine == [0, 0]:
			_put(list, name, group, _t("É %s %s: %s.", [art, _t(String(it[3])), it[4]]), 7.4)
		elif here.size() >= 20 and mine[0] == 1 and mine[1] == 0:
			_put(list, name, group, _t("É %s %s %s: %s.", [art, _t("segunda") if she else _t("segundo"), _t(String(it[3])), it[4]]), 5.2)
	var wide := _place(here, f, arm, true)
	if here.size() >= 10 and wide == [0, 0]:
		_put(list, "maiorbraco", "corpo", _t("Tem a maior envergadura da categoria: %d cm.", f.reach_cm), 7.6)
	var short := _place(here, f, arm, false)
	if here.size() >= 10 and short == [0, 0]:
		_put(list, "menorbraco", "corpo", _t("Tem a menor envergadura da categoria: %d cm.", f.reach_cm), 7.0)
	var lefts := here.filter(func(o: Fighter) -> bool: return o.southpaw).size()
	if f.southpaw and here.size() >= 20 and lefts * 4 <= here.size():
		_put(list, "canhota", "corpo", _t("Luta de canhota. Só %d dos %d da categoria fazem isso.", [lefts, here.size()]) if not she else _t("Luta de canhota. Só %d das %d da categoria fazem isso.", [lefts, here.size()]), 4.4)


static func _from_birth(w: GameWorld, f: Fighter, log: Dictionary, list: Array) -> void:
	var c := cast(w)
	var she := f.is_female()
	var b := birth(w, f)
	if not b.is_empty():
		var twins: Array = (c.day.get("%d/%d" % [b[2], b[1]], []) as Array).filter(func(o: Fighter) -> bool: return o != f)
		if b[1] == 2 and b[2] == 29:
			_put(list, "bissexto", "data", _t("Nasceu num 29 de fevereiro: só faz aniversário no dia certo a cada quatro anos."), 9.6)
		elif not twins.is_empty():
			_put(list, "gemeos", "data", _t("Faz aniversário no mesmo dia que %s: %d de %s.", [_names(twins.slice(0, 3).map(func(o: Fighter) -> String: return o.display_name())), b[2], _month_in(b[1])]), 5.6)
		_put(list, "signo", "data", _t("Nasceu em %d de %s. É de %s.", [b[2], _month_in(b[1]), _t(sign_of(b[1], b[2]))]), 3.0)
	var rows: Array = log.rows
	if not log.whole or rows.is_empty():
		return
	var d := _day(rows[0])
	var age := int(d.year) - f.birth_year - int(int(d.month) < f.birth_month)
	if age <= 17 and age >= 13:
		_put(list, "cedo", "idade", _t("Estreou no profissional com %d anos.", age), 7.6)
	elif age >= 29:
		_put(list, "tarde", "idade", _t("Só estreou no profissional aos %d anos.", age), 6.6)
	if f.retired or not Stats.in_league(w, f):
		return
	var kid: Fighter = null
	for id: int in (w.rankings.get(f.division, []) as Array).slice(0, 15):
		var o := w.fighter(id)
		if o != null and o != f and (kid == null or o.birth_year * 12 + o.birth_month > kid.birth_year * 12 + kid.birth_month):
			kid = o
	if kid != null:
		var then := int(d.year) - kid.birth_year - int(int(d.month) < kid.birth_month)
		if then <= 11 and then >= 0:
			_put(list, "crianca", "idade", _t("Quando estreou no profissional, em %d, %s tinha %s.", [int(d.year), kid.display_name(), Fmt.plural(then, "ano", "anos") if then > 0 else _t("menos de um ano")]), 6.0 + (11 - then) * 0.2)


static func _from_book(w: GameWorld, f: Fighter, list: Array) -> void:
	for r: Dictionary in book(w, f).slice(0, 2):
		_put(list, "livro" + String(r.id), "livro", _t("%s na história do UFC: %s, com %s.", [r.title, _t("%dº lugar", int(r.pos) + 1), r.text]), 9.0 - float(r.pos) * 0.3)


static func _from_music(w: GameWorld, f: Fighter, list: Array) -> void:
	if not _real(w, f) or MirrorWorld.is_mirror(w):
		return
	var it: Array = (EntranceMusic._data()["atletas"] as Dictionary).get(EntranceMusic.key_of("%s %s" % [f.first, f.last]), [])
	if it.size() >= 2:
		_put(list, "musica", "vida", _t("Já entrou para lutar ao som de “%s” (%s).", [it[0], it[1]]), 8.0)


# --- Recordes ----------------------------------------------------------------------------

## O livro da semana, que custa caro para montar: um só para todas as fichas abertas.
static func _board(w: GameWorld) -> Array:
	var key := "%d:%d" % [w.get_instance_id(), w.week]
	if key != _shelf_key:
		_shelf = RecordBook.board(w)
		_shelf_key = key
	return _shelf


## Lugares dele no livro de recordes do UFC: [{id, title, pos, text}, ...].
static func book(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	if not RecordBook.applies(w):
		return out
	for it: Dictionary in _board(w):
		var d: Dictionary = it.def
		for r: Dictionary in it.rows:
			if int(r.fid) != f.id:
				continue
			var ahead := (it.rows as Array).filter(func(o: Dictionary) -> bool:
				return int(o.value) != int(r.value) and (int(o.value) < int(r.value)) == RecordBook.lower_wins(d)).size()
			out.append({"id": d.id, "title": I18n.t(String(d.titulo)), "pos": ahead, "text": String(r.text)})
			break
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.pos) < int(b.pos))
	return out


## Os recordes da própria carreira: [[nome, valor, detalhe], ...].
static func personal(w: GameWorld, f: Fighter) -> Array:
	var log := career(w, f)
	var rows: Array = log.rows
	var out: Array = []
	if rows.is_empty():
		return out
	var quick := {}
	var run := 0
	var best := 0
	var best_end := {}
	var years := {}
	var most := {}
	var gap := 0
	var gap_end := {}
	var total := 0
	for i in rows.size():
		var h: Dictionary = rows[i]
		total += Splits.seconds(h)
		if h.res == "V":
			run += 1
			if run > best:
				best = run
				best_end = h
			if String(h.method) in ["KO", "TKO", "FIN"] and Splits.seconds(h) >= 3 and (quick.is_empty() or Splits.seconds(h) < Splits.seconds(quick)):
				quick = h
		elif h.res in ["D", "E"]:
			run = 0
		var y := int(_day(h).year)
		years[y] = int(years.get(y, 0)) + 1
		var st: Variant = h.get("st")
		if st is Array and (st as Array).size() >= 8 and (most.is_empty() or int(st[0]) > int(most.st[0])):
			most = h
		if i > 0:
			var pause := _serial(_day(h)) - _serial(_day(rows[i - 1]))
			if pause > gap:
				gap = pause
				gap_end = h
	if not quick.is_empty():
		var sec := Splits.seconds(quick)
		out.append([I18n.t("Vitória mais rápida"), _clock(sec) if sec < 300 else "R%d %s" % [int(quick.round), _clock(int(quick.time))], "%s · %d" % [quick.opp_name, int(_day(quick).year)]])
	if best >= 2:
		out.append([I18n.t("Maior sequência"), I18n.t("%d vitórias") % best, I18n.t("até %d") % int(_day(best_end).year)])
	if not most.is_empty():
		out.append([I18n.t("Mais golpes numa luta"), str(int(most.st[0])), "%s · %d" % [most.opp_name, int(_day(most).year)]])
	if log.whole and rows.size() >= 3:
		var busy := 0
		for y: int in years:
			if busy == 0 or int(years[y]) > int(years[busy]) or (int(years[y]) == int(years[busy]) and y > busy):
				busy = y
		if int(years[busy]) >= 2:
			out.append([I18n.t("Ano mais cheio"), I18n.t("%d lutas") % int(years[busy]), str(busy)])
		if gap >= 180:
			out.append([I18n.t("Maior pausa"), _span(gap), I18n.t("voltou em %d") % int(_day(gap_end).year)])
		out.append([I18n.t("Tempo lutando"), I18n.t("%d h %02d min") % [floori(total / 3600.0), floori(total / 60.0) % 60] if total >= 3600 else I18n.t("%d min") % floori(total / 60.0), Fmt.plural(rows.size(), "luta", "lutas")])
	return out


# --- Almanaque ---------------------------------------------------------------------------

## Os extremos do elenco de hoje: [{title, rows: [{f, value}]}, ...].
static func almanac(w: GameWorld, show := 3) -> Array:
	var c := cast(w)
	var all: Array = c.all
	var men: Array = all.filter(func(f: Fighter) -> bool: return not f.is_female())
	var women: Array = all.filter(func(f: Fighter) -> bool: return f.is_female())
	var out: Array = []
	var born := func(f: Fighter) -> float: return -(f.birth_year * 12.0 + f.birth_month)
	var years := func(f: Fighter) -> String: return I18n.t("%d anos") % w.age_of(f)
	var tall := func(f: Fighter) -> float: return f.height_cm + f.reach_cm * 0.001
	var tall_txt := func(f: Fighter) -> String: return Fmt.height(f.height_cm)
	var streak := func(f: Fighter) -> float: return f.streak
	var idle := func(f: Fighter) -> float: return w.week - f.last_fight_week if f.fights() > 0 and f.last_fight_week > -900 else -1.0
	for it: Array in [
			["Os mais velhos", all, born, years],
			["Os mais novos", all, func(f: Fighter) -> float: return -float(born.call(f)), years],
			["Mais lutas na carreira", all, func(f: Fighter) -> float: return f.fights(), func(f: Fighter) -> String: return str(f.fights())],
			["Maior sequência hoje", all, streak, func(f: Fighter) -> String: return I18n.t("%d vitórias") % f.streak],
			["Há mais tempo sem lutar", all, idle, func(f: Fighter) -> String: return _span((w.week - f.last_fight_week) * 7)],
			["Os mais altos", men, tall, tall_txt],
			["Os mais baixos", men, func(f: Fighter) -> float: return -f.height_cm - f.reach_cm * 0.001, tall_txt],
			["As mais altas", women, tall, tall_txt],
			["Braço maior que a altura", all, func(f: Fighter) -> float: return f.reach_cm - f.height_cm, func(f: Fighter) -> String: return "+%d cm" % (f.reach_cm - f.height_cm)],
			["Mais nocautes, sem perder por um", all, func(f: Fighter) -> float: return int(f.record.ko_w) if int(f.record.ko_l) == 0 else -1, func(f: Fighter) -> String: return str(int(f.record.ko_w))],
			["Mais finalizações na carreira", all, func(f: Fighter) -> float: return int(f.record.sub_w), func(f: Fighter) -> String: return str(int(f.record.sub_w))]]:
		var get_v: Callable = it[2]
		var order: Array = (it[1] as Array).filter(func(f: Fighter) -> bool: return float(get_v.call(f)) != -1.0)
		order.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			var x := float(get_v.call(a))
			var y := float(get_v.call(b))
			return x > y if not is_equal_approx(x, y) else a.id < b.id)
		var rows: Array = order.slice(0, show).map(func(f: Fighter) -> Dictionary: return {"f": f, "value": (it[3] as Callable).call(f)})
		if not rows.is_empty():
			out.append({"title": I18n.t(it[0]), "rows": rows})
	return out


## Frases soltas do elenco: sobrenome e apelido repetidos, cidade com mais gente e aniversários.
static func crowd(w: GameWorld) -> Array:
	var c := cast(w)
	var out: Array = []
	var top := func(d: Dictionary) -> String:
		var best := ""
		for k: String in d:
			if best == "" or (d[k] as Array).size() > (d[best] as Array).size() or ((d[k] as Array).size() == (d[best] as Array).size() and k < best):
				best = k
		return best
	var last: String = top.call(c.last)
	if last != "" and (c.last[last] as Array).size() >= 3:
		out.append([I18n.t("Sobrenome mais comum"), (c.last[last][0] as Fighter).last, c.last[last]])
	var nick: String = top.call(c.nick)
	if nick != "" and (c.nick[nick] as Array).size() >= 2:
		out.append([I18n.t("Apelido mais repetido"), "“%s”" % (c.nick[nick][0] as Fighter).nickname, c.nick[nick]])
	var town: String = top.call(c.city)
	if town != "" and (c.city[town] as Array).size() >= 3:
		out.append([I18n.t("Cidade com mais gente"), _town_name(town), c.city[town]])
	var month: Array = (c.all as Array).filter(func(f: Fighter) -> bool: return f.birth_month == w.month())
	month.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity if a.popularity != b.popularity else a.id < b.id)
	if not month.is_empty():
		out.append([I18n.t("Fazem aniversário este mês"), str(month.size()), month])
	return out
