class_name CareerLog
extends RefCounted
## A carreira luta a luta já lida: o que cada luta valeu para quem lutou. É daqui que saem a
## biografia (`Biography`) e a linha do tempo (`CareerTimeline`), para as duas contarem a mesma
## história.
##
## Junta as lutas de antes do jogo (`PastFights`) e as de dentro (`Fighter.history`) e diz, em cada
## uma: o cartel e a sequência que ele levava, quanto tempo ficou parado, o que aconteceu com o
## cinturão (conquista, defesa, perda, chance perdida), se era revanche, se o adversário era, tinha
## sido ou ainda seria campeão, se foi relâmpago ou no fim, a nota de importância e os fatos que
## cabem numa frase.
##
## Sobre atleta real só entra luta de verdade (com data) ou de dentro da carreira do jogador, a mesma
## regra do `Trivia`: a luta sorteada para completar um cartel nunca vira história.
##
## Consultar não sorteia nada do mundo nem grava. O resultado fica guardado enquanto a semana e o
## número de lutas não mudam.

const NUM_M := ["nenhum", "um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez", "onze", "doze"]
const NUM_F := ["nenhuma", "uma", "duas", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez", "onze", "doze"]
const ORD_M := ["", "primeiro", "segundo", "terceiro", "quarto", "quinto", "sexto", "sétimo", "oitavo", "nono", "décimo"]
const ORD_F := ["", "primeira", "segunda", "terceira", "quarta", "quinta", "sexta", "sétima", "oitava", "nona", "décima"]
const RARE := ["twister", "ezequiel", "omoplata", "botinha", "estrangulamento norte-sul", "chave de calcanhar", "backfist giratório",
	"chute giratório", "joelhada voadora", "anaconda"]
## Mais de dois anos sem lutar pelo cinturão da categoria: o reinado de antes acabou fora do octógono.
const REIGN_GAP := 104
## Pausa que muda uma carreira.
const LAYOFF := 78
const KEEP := 48

static var _cache := {}


## {rows, whole, real, missing, conquests, defenses, shots, failed, best_run, best_end, unbeaten, clean,
## run, divs, orgs}. `whole`: a carreira inteira está nas linhas; `missing`: quantas ficaram de fora.
static func of(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null:
		return {"rows": [], "whole": true, "real": false}
	var key := "%d:%d:%d:%d:%d:%s:%s" % [w.get_instance_id(), w.week, f.fights(), f.history.size(), LeaguePast.rev, f.display_name() + I18n.lang, str(f.record)]
	var hit: Dictionary = _cache.get(f.id, {})
	if String(hit.get("key", "")) == key:
		return hit["log"]
	var log := _build(w, f)
	if _cache.size() > KEEP:
		_cache.clear()
	_cache[f.id] = {"key": key, "log": log}
	return log


static func is_real(w: GameWorld, f: Fighter) -> bool:
	return Trivia._real(w, f)


## As lutas que podem ser contadas, da mais antiga para a mais nova.
static func _source(w: GameWorld, f: Fighter, real: bool) -> Array:
	var all: Array = PastFights.of(w, f) + f.history
	if real:
		all = all.filter(func(h: Dictionary) -> bool: return bool(h.get("real", false)) or not bool(h.get("past", false)))
	return all.filter(func(h: Dictionary) -> bool: return String(h.get("res", "")) != "")


static func _build(w: GameWorld, f: Fighter) -> Dictionary:
	BioProse.fem = f.is_female()
	var real := is_real(w, f)
	var src := _source(w, f, real)
	var whole := src.size() >= f.fights()
	var out := {"rows": [], "whole": whole, "real": real, "missing": maxi(0, f.fights() - src.size()), "conquests": 0, "defenses": 0, "shots": 0, "failed": 0,
		"best_run": 0, "best_end": -1, "unbeaten": 0, "divs": [], "orgs": []}
	var rows: Array = out.rows
	var wins := 0
	var losses := 0
	var draws := 0
	var run := 0
	var clean := true
	var met := {}
	var held := {}
	var once := {}
	var fame := {}
	var notes := _notes(w, f)
	for i in src.size():
		var h: Dictionary = src[i]
		var res := String(h["res"])
		var ev := String(h.get("event", ""))
		var o := w.fighter(int(h.get("opp", -1)))
		if o == f:
			o = null
		var r := {"h": h, "i": i, "res": res, "week": int(h["week"]), "date": day_of(h), "opp": o, "name": String(h.get("opp_name", "")),
			"event": RealOrgs.history_title(w, h), "tier": int(h.get("tier", 0)), "org": org_of(w, ev, int(h.get("tier", 0))), "div": BeltBook.div_of(w, h),
			"kind": kind_of(h), "way": way_of(h), "round": maxi(1, int(h.get("round", 1))), "time": clampi(roundi(float(h.get("time", 0.0))), 0, 300),
			"w0": wins, "l0": losses, "d0": draws, "run0": run, "clean0": clean, "gap": 0, "belt": "", "facts": [], "score": 0.0, "rank": int(h.get("opp_rank", -1)),
			"meet": 1, "prev": "", "star": ""}
		r["age"] = age_at(f, r.date)
		r["secs"] = 300 * (int(r.round) - 1) + int(r.time)
		if i > 0:
			r["gap"] = maxi(0, int(r.week) - int((rows[i - 1] as Dictionary).week))
		# Revanche: a conta é pelo atleta quando ele está no mundo e pelo nome quando não está.
		var who := str(o.id) if o != null else String(r.name)
		if who != "" and r.name != I18n.t("Adversário não identificado"):
			var before: Array = met.get(who, [])
			r["meet"] = before.size() + 1
			if not before.is_empty():
				r["prev"] = String((before.back() as Dictionary).res)
				r["prev_i"] = int((before.back() as Dictionary).i)
			met[who] = before + [r]
		_belt(r, h, held, once, out)
		if o != null:
			if not fame.has(o.id):
				fame[o.id] = _first_belt(w, o)
			var since := int(fame[o.id])
			if since != 99999:
				r["star"] = "ex" if since < int(r.week) else ("futuro" if since > int(r.week) else "")
				r["star_week"] = since
		var mark := "%d-%d" % [int(r.date.year), int(r.date.month)]
		for note: Array in notes.get(mark, []):
			if o != null and String(note[1]) == str(o.id) or String(note[1]) == String(r.name):
				r["note"] = String(note[0])
		if not r.has("note") and String(h.get("note", "")) != "" and not real:
			r["note"] = String(h.note)
		match res:
			"V":
				wins += 1
				run = maxi(run, 0) + 1
			"D":
				losses += 1
				run = mini(run, 0) - 1
				clean = false
			"E":
				draws += 1
				run = 0
		r["run1"] = run
		r["w1"] = wins
		r["l1"] = losses
		r["d1"] = draws
		if clean:
			out.unbeaten = i + 1
		if run > int(out.best_run):
			out.best_run = run
			out.best_end = i
		if String(r.div) != "" and not r.div in out.divs:
			out.divs.append(r.div)
		if String(r.org) != "" and not r.org in out.orgs:
			out.orgs.append(r.org)
		rows.append(r)
	out["clean"] = clean
	out["run"] = run
	_awards(w, f, rows)
	for r: Dictionary in rows:
		_weigh(w, f, r, out)
	return out


# --- Leitura de uma luta -----------------------------------------------------------------

static func day_of(h: Dictionary) -> Dictionary:
	return Trivia._day(h)


static func age_at(f: Fighter, d: Dictionary) -> int:
	return f.age(int(d.year), int(d.month))


## "ko", "sub", "dec", "med" (médico, córner, lesão), "dq", "e" (empate) ou "sr".
static func kind_of(h: Dictionary) -> String:
	var res := String(h.get("res", ""))
	if res == "E":
		return "e"
	if not res in ["V", "D"]:
		return "sr"
	var m := String(h.get("method", ""))
	var t := String(h.get("detail", ""))
	if m == "DQ" or t.begins_with("desclassifica"):
		return "dq"
	if m == "FIN":
		return "sub"
	if m in ["KO", "TKO"]:
		return "med" if t.begins_with("interrup") or t.begins_with("desist") or t.begins_with("les") else "ko"
	return "dec"


## O golpe ou a finalização, sem o desfecho ("nocaute (chute alto)" vira "chute alto").
static func way_of(h: Dictionary) -> String:
	var t := String(h.get("detail", ""))
	if t in ["chutes nas pernas", "golpe no corpo"]:
		return t
	if not t.contains("(") or t.begins_with("decis"):
		return ""
	var way := t.substr(t.find("(") + 1).trim_suffix(")")
	return "" if way == "outra" else way.trim_suffix(", lesão")


## A organização da luta: a liga (UFC ou a do jogo) ou a série do evento, sem número e sem subtítulo.
static func org_of(w: GameWorld, event: String, tier: int) -> String:
	if event == "":
		return ""
	if tier >= 2:
		return w.league_short()
	for o: String in Trivia.ORGS:
		# Há eventos pequenos que usam a sigla ("UFC Venezuela 4") e não são da liga.
		if o == "UFC":
			continue
		if event.begins_with(o + " ") or event.begins_with(o + ":") or event == o:
			return o
	if event.contains("Contender Series"):
		return "Contender Series"
	if event.contains("PFL") or event.begins_with("Professional Fighters League"):
		return "PFL"
	var head := event.get_slice(":", 0).get_slice(" - ", 0).strip_edges()
	var parts := head.split(" ", false)
	while parts.size() > 1 and (parts[-1] as String).is_valid_int():
		parts.remove_at(parts.size() - 1)
	return " ".join(parts)


## A semana em que ele ganhou o primeiro cinturão da liga (99999 se nunca).
static func _first_belt(w: GameWorld, o: Fighter) -> int:
	if o.titles_won <= 0 and int(w.champions.get(o.division, -1)) != o.id:
		return 99999
	for h: Dictionary in PastFights.of(w, o) + o.history:
		if String(h.get("res", "")) == "V" and bool(h.get("title", false)) and int(h.get("tier", 0)) >= 2:
			return int(h["week"])
	return 99999


## O que aconteceu com o cinturão. Um reinado por organização e categoria.
static func _belt(r: Dictionary, h: Dictionary, held: Dictionary, once: Dictionary, out: Dictionary) -> void:
	var res := String(r.res)
	var key := "%s/%s" % [r.org, r.div]
	if bool(h.get("bmf", false)):
		r["belt"] = "bmf" if res == "V" else ("bmf_nao" if res == "D" else "")
		return
	if bool(h.get("final", false)):
		r["belt"] = "final" if res == "V" else ("final_nao" if res == "D" else "")
		return
	if bool(h.get("interim", false)):
		held.erase(key)
		out.shots += 1
		r["belt"] = "interino" if res == "V" else ("interino_nao" if res == "D" else "")
		if res == "V":
			out.conquests += 1
		return
	if not bool(h.get("title", false)):
		return
	var now: Dictionary = held.get(key, {})
	if not now.is_empty() and int(r.week) - int(now.w) > REIGN_GAP and not bool(h.get("defense", false)):
		now = {}
	if res == "V":
		if bool(h.get("defense", false)) or not now.is_empty():
			var n := int(now.get("n", 0)) + 1
			held[key] = {"w": r.week, "n": n}
			r["belt"] = "defesa"
			r["def"] = n
			out.defenses += 1
		else:
			held[key] = {"w": r.week, "n": 0}
			r["belt"] = "reconquista" if once.has(key) else "conquista"
			r["second"] = not once.is_empty() and not once.has(key)
			once[key] = true
			out.conquests += 1
	elif res == "D":
		if now.is_empty() and not bool(h.get("dethroned", false)):
			r["belt"] = "tenta"
			out.shots += 1
			r["shot"] = int(out.get("failed", 0)) + 1
			out["failed"] = int(r.shot)
		else:
			r["belt"] = "perde"
			r["def"] = int(now.get("n", 0))
			held.erase(key)
	elif res == "E" and not now.is_empty():
		held[key] = {"w": r.week, "n": now.n}
		r["belt"] = "empata"


## As frases da história de verdade para as lutas dele: {"ano-mês": [[frase, id ou nome do rival], ...]}.
static func _notes(w: GameWorld, f: Fighter) -> Dictionary:
	var me := History.key_of(w, f)
	var out := {}
	if me == "" or MirrorWorld.is_mirror(w) or not RealWorld.is_real(w):
		return out
	for it: Dictionary in History.fights():
		var t := String(it.get("nota", ""))
		if t == "" or t.contains("não confirmad") or not (String(it.a) == me or String(it.b) == me):
			continue
		t = t.replace(" Round não confirmado.", "")
		var ref := String(it.b if String(it.a) == me else it.a)
		var who := ref.substr(2).get_slice("|", 0) if ref.begins_with("N:") else str(History.id_of(w, ref))
		var k := "%d-%d" % [int(it.d[0]), int(it.d[1])]
		out[k] = (out.get(k, []) as Array) + [[t, who]]
	return out


## Prêmios de fim de ano e memória da liga que caem numa luta dele.
static func _awards(w: GameWorld, f: Fighter, rows: Array) -> void:
	var by := {}
	for r: Dictionary in rows:
		if int(r.week) >= 0:
			by["%d:%d" % [int(r.week), int(r.h.get("opp", -1))]] = r
	if by.is_empty():
		return
	for season: Dictionary in w.awards:
		for it: Dictionary in season.get("items", []):
			if not it.has("a") or not f.id in [int(it.a), int(it.get("b", -1))]:
				continue
			var k := "%d:%d" % [int(it.get("week", -1)), int(it.b) if int(it.a) == f.id else int(it.a)]
			if by.has(k):
				var prize: Array = by[k].get("prizes", [])
				prize.append(BioProse.tx("%s de %d", [BioProse.ext(String(it.title)), int(season.year)]))
				by[k]["prizes"] = prize
	for it: Dictionary in History.classics(w):
		if not f.id in [int(it.a), int(it.b)]:
			continue
		var k2 := "%d:%d" % [int(it.week), int(it.b) if int(it.a) == f.id else int(it.a)]
		if by.has(k2):
			by[k2]["classic"] = String(it.get("note", ""))


# --- Peso e fatos ------------------------------------------------------------------------

static func _fact(r: Dictionary, weight: float, key: String, text: String) -> void:
	r.facts.append([weight, text.substr(0, 1).to_upper() + text.substr(1), key])


## A importância da luta na carreira dele e os fatos que a explicam, do mais forte para o mais fraco.
static func _weigh(w: GameWorld, f: Fighter, r: Dictionary, log: Dictionary) -> void:
	var she := f.is_female()
	var won: bool = r.res == "V"
	var lost: bool = r.res == "D"
	var s := 2.5 if int(r.tier) >= 2 else float(r.tier)
	var x := (r.opp as Fighter).short_name() if r.opp != null else String(r.name)
	match String(r.belt):
		"conquista", "reconquista":
			s += 13.0
		"defesa":
			s += 7.0
		"perde":
			s += 11.0
		"tenta":
			s += 8.5
		"interino", "bmf":
			s += 9.0
		"interino_nao", "bmf_nao":
			s += 6.5
		"final":
			s += 6.0
		"final_nao":
			s += 4.5
		"empata":
			s += 7.0
	if String(r.belt) != "" and int(r.tier) < 2:
		s -= 4.5
	if r.has("prizes"):
		s += 7.0
		var names := PackedStringArray()
		for p: String in r.prizes:
			names.append(p.substr(0, 1).to_lower() + p.substr(1))
		_fact(r, 9.0, "premio", BioProse.tx("A noite entrou na lista de prêmios da liga: %s.", ", ".join(names)))
	if String(r.get("classic", "")) != "":
		s += 4.0
		if not String(r.classic).begins_with("Luta do ano"):
			_fact(r, 7.5, "classico", BioProse.ext(String(r.classic)).trim_suffix(".") + ".")
	if r.has("note"):
		s += 6.0
		_fact(r, 10.0, "nota", BioProse.ext(String(r.note)).trim_suffix(".") + ".")
	# Quem estava do outro lado.
	if String(r.star) == "ex":
		s += 4.0 if won else 1.5
		if not String(r.belt) in ["conquista", "reconquista"]:
			_fact(r, 6.0 if won else 3.5, "estrela", BioProse.tx("%s já tinha sido campe%s.", [x, "ã" if she else "ão"]) if not _reigning(r) else BioProse.tx("%s tinha o cinturão.", x))
	elif String(r.star) == "futuro" and int(r.star_week) <= w.week and int(r.star_week) > int(r.week):
		s += 3.5 if won else 0.5
		_fact(r, 6.5 if won else 4.0, "futuro", BioProse.tx("%s ganharia o cinturão em %d.", [x, int(GameWorld.date_of(int(r.star_week)).year)]) if won else BioProse.tx("%s seria campe%s em %d.", [x, "ã" if she else "ão", int(GameWorld.date_of(int(r.star_week)).year)]))
	if int(r.rank) == 0 and String(r.belt) == "":
		s += 4.0
		_fact(r, 6.0, "campeao", BioProse.tx("%s chegou como %s da categoria.", [x, BioProse.tx("campeã") if she else BioProse.tx("campeão")]))
	elif int(r.rank) >= 1 and int(r.rank) <= 15:
		s += 3.0 if int(r.rank) <= 5 else 1.5
		_fact(r, 4.5 if int(r.rank) <= 5 else 2.5, "ranking", BioProse.tx("%s era %s %dº do ranking.", [x, "a" if she else "o", int(r.rank)]))
	# O que a luta interrompeu ou continuou.
	if lost and bool(r.clean0) and int(r.i) >= 4 and bool(log.whole):
		s += 3.0 + minf(int(r.w0), 15) * 0.35
		_fact(r, 8.0, "invicta", BioProse.tx("Foi a primeira derrota da carreira, depois de %s.", count(int(r.w0), BioProse.tx("vitória"), BioProse.tx("vitórias"))))
	elif lost and int(r.run0) >= 5:
		s += 2.0 + minf(int(r.run0), 12) * 0.25
		_fact(r, 6.5, "serie", BioProse.tx("Acabou ali uma série de %s.", count(int(r.run0), BioProse.tx("vitória"), BioProse.tx("vitórias"))))
	if won and int(r.run0) <= -2:
		s += 0.5 if int(r.run0) == -2 else 1.5 + minf(-int(r.run0), 6) * 0.6
		_fact(r, 3.0 if int(r.run0) == -2 else 6.5, "derrotas", BioProse.tx("Vinha de %s seguidas.", count(-int(r.run0), BioProse.tx("derrota"), BioProse.tx("derrotas"))))
	if won and int(r.run1) in [10, 15, 20, 25]:
		s += 2.0
		_fact(r, 4.0, "seguidas", BioProse.tx("Era a %s vitória seguida.", ordinal(int(r.run1), true)))
	# Revanches.
	if int(r.meet) >= 2:
		s += 1.5
		if won and String(r.prev) == "D":
			s += 3.0
			_fact(r, 7.0, "revanche", BioProse.tx("Era a revanche: na luta anterior, %s tinha vencido.", x))
		elif lost and String(r.prev) == "V":
			_fact(r, 4.0, "devolveu", BioProse.tx("%s devolveu a derrota da luta anterior.", x))
		elif int(r.meet) >= 3:
			_fact(r, 5.0, "trilogia", BioProse.tx("Foi o %s encontro entre %s.", [ordinal(int(r.meet), false), BioProse.tx("as duas") if she else BioProse.tx("os dois")]))
		else:
			_fact(r, 2.5, "conhecido", BioProse.tx("%s já se conheciam de uma luta anterior.", (BioProse.tx("As duas") if she else BioProse.tx("Os dois"))))
	# Como acabou.
	var stopped := String(r.kind) in ["ko", "sub"]
	if stopped and won:
		s += 1.5
	if stopped and int(r.secs) <= 60 and int(r.secs) >= 3:
		s += 3.0 if won else 2.5
		_fact(r, 7.0 if won else 6.0, "relampago", BioProse.tx("Durou %s.", seconds_text(int(r.secs))))
	elif stopped and int(r.round) >= 3 and int(r.time) >= 270 and int(r.time) < 300:
		s += 3.0 if won else 2.0
		_fact(r, 6.5, "fim", BioProse.tx("Faltavam %s para o fim do round.", seconds_text(300 - int(r.time))))
	elif stopped and int(r.round) >= 4:
		s += 1.5
	if String(r.way) in RARE and won:
		s += 2.0
		_fact(r, 4.5, "raro", BioProse.tx("É um desfecho raro no MMA."))
	if String(r.h.get("detail", "")).contains("dividida") or String(r.h.get("detail", "")).contains("dividido"):
		s += 0.8
		_fact(r, 2.0, "dividida", BioProse.tx("Os juízes se dividiram."))
	if int(r.gap) >= LAYOFF:
		s += 2.5
		_fact(r, 6.0 if won else 5.0, "parada", BioProse.tx("Fazia %s que não lutava.", span(int(r.gap))))
	var pf := int(r.h.get("pf", 0))
	if pf >= 88 and won:
		s += 2.0
		_fact(r, 3.5, "atuacao", BioProse.tx("Foi uma das melhores atuações da carreira: nota %d.", pf))
	# Começos.
	if int(r.i) == 0 and bool(log.whole):
		s += 3.0
	if int(r.tier) >= 2 and not (log.rows as Array).slice(0, int(r.i)).any(func(b: Dictionary) -> bool: return int(b.tier) >= 2):
		s += 3.0
		r["debut"] = true
	# O cartel do outro, quando a surpresa está nele.
	var rec := String(r.h.get("opp_rec", "")).split("-")
	if rec.size() >= 2 and rec[0].is_valid_int() and rec[1].is_valid_int():
		var ow := int(rec[0])
		var ol := int(rec[1])
		r["ow"] = ow
		r["ol"] = ol
		if won and ol == 0 and ow >= 9:
			s += 2.5
			_fact(r, 5.5, "invicto", BioProse.tx("%s estava invict%s: %d-0.", [x, "a" if she else "o", ow]))
		elif won and ow >= 20 and ow >= ol * 2:
			s += 1.0
			_fact(r, 2.0, "cartel", BioProse.tx("O cartel de %s era %d-%d.", [x, ow, ol]))
	if String(r.h.get("was", "")) != "":
		s += 3.0
		_fact(r, 9.0, "anulada", BioProse.tx("O resultado foi anulado depois pelo antidoping."))
	r.facts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	r["score"] = s


static func _reigning(r: Dictionary) -> bool:
	return String(r.belt) in ["conquista", "reconquista"] or int(r.rank) == 0


# --- Palavras ----------------------------------------------------------------------------

## "três vitórias", "uma derrota", "14 lutas".
static func count(n: int, one: String, many: String, fem := true) -> String:
	return "%s %s" % [number(n, fem), one if n <= 1 else many]


static func number(n: int, fem := true) -> String:
	return BioProse.tx((NUM_F if fem else NUM_M)[n]) if n >= 0 and n <= 12 else str(n)


static func ordinal(n: int, fem: bool) -> String:
	if n >= 1 and n <= 10:
		return BioProse.tx((ORD_F if fem else ORD_M)[n])
	if I18n.lang == "en":
		return "%d%s" % [n, "th" if floori(n / 10.0) % 10 == 1 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
	return ("%d.%s" if I18n.lang == "es" else "%d%s") % [n, "ª" if fem else "º"]


static func seconds_text(n: int) -> String:
	if n <= 60:
		return "%d %s" % [n, BioProse.tx("segundo") if n == 1 else BioProse.tx("segundos")]
	return "%d:%02d" % [floori(n / 60.0), n % 60]


## "três semanas", "cinco meses", "um ano e dois meses".
static func span(weeks: int) -> String:
	if weeks < 9:
		return count(maxi(1, weeks), BioProse.tx("semana"), BioProse.tx("semanas"))
	var months := roundi(weeks / 4.345)
	var years := floori(months / 12.0)
	months -= years * 12
	var parts := PackedStringArray()
	if years > 0:
		parts.append(count(years, BioProse.tx("ano"), BioProse.tx("anos"), false))
	if months > 0 and years < 4:
		parts.append(count(months, BioProse.tx("mês"), BioProse.tx("meses"), false))
	return BioProse.tx(" e ").join(parts)


static func list(items: Array) -> String:
	if items.size() <= 1:
		return "".join(PackedStringArray(items))
	var last := String(items[-1])
	# "y" vira "e" antes do som de i ("Ruiz e Ibáñez").
	var and_ := " e " if I18n.lang == "es" and (last.begins_with("I") or last.begins_with("Í") or last.begins_with("Hi")) else BioProse.tx(" e ")
	return ", ".join(PackedStringArray(items.slice(0, items.size() - 1))) + and_ + last


## "7-1" ou "7-1-1".
static func rec(win: int, lose: int, draw := 0) -> String:
	return "%d-%d" % [win, lose] + ("-%d" % draw if draw > 0 else "")


## O cartel de hoje ("26-2", com o empate só quando houve).
static func record_of(f: Fighter) -> String:
	return rec(int(f.record.w), int(f.record.l), int(f.record.get("d", 0)))
