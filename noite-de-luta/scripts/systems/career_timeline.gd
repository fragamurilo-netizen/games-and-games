class_name CareerTimeline
extends RefCounted
## A linha do tempo da carreira: cada luta, cinturão, troca de equipe, mudança de peso, lesão, fase,
## momento da vida e prêmio no seu ano, do começo no amador até hoje. Junta o `CareerLog` (as lutas)
## com o `CareerLife` (o resto) e marca o que é destaque. A tela é a `CareerTimelineKit`.
##
## Só lê: não sorteia no mundo nem grava.

const Profile := preload("res://scripts/generation/generated_profile.gd")
## Marcos que as lutas não contam sozinhas (cinturão, defesa e sequência já aparecem nelas).
const MARKS := ["v10", "v20", "v30", "ko10", "fin10", "main1", "top15", "top5"]
const BIG_FIGHT := 8.0
const BIG_LIFE := 6.5


## Tudo, do mais antigo para o mais novo: [{week, date, year, kind, title, text, tone, big, row}].
## kind: "luta", "amador", "marca" ou um dos tipos do `CareerLife`.
static func items(w: GameWorld, f: Fighter) -> Array:
	var log := CareerLog.of(w, f)
	var p := BioProse.new(w, f)
	var league := w.league_short()
	var out: Array = []
	var rows: Array = log.rows
	if f.vida.has("circuito") and not bool(log.real) and not RealWorld.is_real_fighter(f) and not History.is_pre_game(w, f):
		var am := Profile.amateur_stage(f, PastFights.of(w, f) + f.history)
		if not am.is_empty():
			_add(out, int(am.week), GameWorld.date_of(int(am.week)), "amador", BioProse.ext(String(am.title)), BioProse.ext(String(am.text)), "", true)
	var abroad := _abroad(w, f, log)
	var tops := _tops(rows)
	for r: Dictionary in rows:
		var title := {"V": BioProse.tx("Vitória"), "D": BioProse.tx("Derrota"), "E": BioProse.tx("Empate")}.get(String(r.res), BioProse.tx("Sem resultado")) as String
		var big := float(r.score) >= BIG_FIGHT or bool(r.get("debut", false)) or int(r.i) == 0
		if r.i == abroad and not big:
			title = BioProse.tx("Vitória no circuito internacional")
			big = true
		elif big:
			title = Biography.tag_of(r, league)
			if int(r.i) == 0 and title == BioProse.tx("A estreia"):
				title = BioProse.tx("Estreia no profissional")
		elif tops.has(int(r.i)):
			big = true
		var text := p.fight(r)
		var more := BioProse.facts(r, 2 if big else 1, 4.5, ["relampago"] if int(r.secs) <= 60 else [])
		_add(out, int(r.week), r.date, "luta", title, text + (" " + more if more != "" else ""), Biography._tone(r), big, r)
	if int(log.best_run) >= 5:
		var end: Dictionary = rows[int(log.best_end)]
		_add(out, int(end.week), end.date, "marca", BioProse.tx("%s seguidas", BioProse._cap(CareerLog.count(int(log.best_run), BioProse.tx("vitória"), BioProse.tx("vitórias")))), BioProse.tx("A maior sequência da carreira."), "good", true)
	for m: Array in f.marks:
		if int(m[1]) >= 0 and String(m[0]) in MARKS:
			_add(out, int(m[1]), GameWorld.date_of(int(m[1])), "marca", BioProse.ext(CareerStats.mark_name(String(m[0]))), "", "good", String(m[0]) in ["top5", "v20", "v30"])
	for e: Dictionary in CareerLife.of(w, f):
		_add(out, int(e.week), GameWorld.date_of(int(e.week)), String(e.kind), String(e.title), String(e.text), String(e.tone), float(e.weight) >= BIG_LIFE or e.kind == "fase")
	for i in out.size():
		out[i]["at"] = i
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.week) < int(b.week) if int(a.week) != int(b.week) else int(a.at) < int(b.at))
	return out


## A luta que mais pesou em cada ano que não teve nenhuma de destaque: a linha do tempo não pula anos
## em que o atleta lutou.
static func _tops(rows: Array) -> Dictionary:
	var best := {}
	for r: Dictionary in rows:
		var y := int(r.date.year)
		if not best.has(y) or float(r.score) > float(best[y].score):
			best[y] = r
	var out := {}
	for y: int in best:
		out[int(best[y].i)] = true
	return out


static func _add(out: Array, week: int, date: Dictionary, kind: String, title: String, text: String, tone: String, big: bool, row := {}) -> void:
	out.append({"week": week, "date": date, "year": int(date.year), "kind": kind, "title": BioProse.say(title), "text": BioProse.say(text), "tone": tone, "big": big, "row": row})


## A primeira vitória sobre alguém de outro país num circuito maior, antes do jogo (-1 sem ela).
## Adversário de outro país não quer dizer viagem para o exterior.
static func _abroad(w: GameWorld, f: Fighter, log: Dictionary) -> int:
	if bool(log.real) or not f.vida.has("circuito") or History.is_pre_game(w, f):
		return -1
	for r: Dictionary in log.rows:
		if r.res != "V" or int(r.tier) < 1:
			continue
		var nation := String(r.h.get("opp_nation", (r.opp as Fighter).nation if r.opp != null else ""))
		if nation != "" and nation != f.nation:
			return int(r.i)
	return -1


## Os tipos de cada filtro da tela.
static func fits(item: Dictionary, filter: String) -> bool:
	match filter:
		"destaques":
			return bool(item.big)
		"lutas":
			return item.kind == "luta"
		"vida":
			return item.kind != "luta"
	return true


## Os anos com alguma coisa no filtro: [{year, age, rec, fights, items}], do mais antigo ao mais novo.
static func years(w: GameWorld, f: Fighter, filter := "tudo") -> Array:
	var by := {}
	for r: Dictionary in CareerLog.of(w, f).rows:
		var y := int(r.date.year)
		var t: Array = by.get(y, [0, 0, 0])
		var i := ["V", "D", "E"].find(String(r.res))
		if i >= 0:
			t[i] += 1
		by[y] = t
	var out: Array = []
	for it: Dictionary in items(w, f):
		if not fits(it, filter):
			continue
		if out.is_empty() or int(out.back().year) != int(it.year):
			var t: Array = by.get(int(it.year), [0, 0, 0])
			out.append({"year": int(it.year), "age": int(it.year) - f.birth_year, "rec": CareerLog.rec(t[0], t[1], t[2]) if by.has(int(it.year)) else "", "items": []})
		out.back().items.append(it)
	return out
