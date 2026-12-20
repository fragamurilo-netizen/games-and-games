class_name RecordBook
extends RefCounted
## Livro de recordes do UFC no Mundo real (3.48). Começa com os números de verdade
## (`data/world/recordes_ufc.json`: livro oficial do UFC de 13/12/2026 e, no que ele não traz, a
## Wikipedia) e muda com as lutas da carreira.
##
## O valor de cada atleta é base + carreira:
## - base: o número do livro, se ele está na lista daquele recorde; senão o que as lutas de verdade
##   no UFC dele mostram (`RealBouts`, só de quem tem ficha do UFCStats), sem passar do último da
##   lista (o arquivo tem buracos, o livro manda);
## - carreira: as lutas no UFC dentro do jogo (`Fighter.history` com `tier` 2, que no Mundo real é o
##   UFC; as ligas PFL e ONE têm noites de nível 1).
## Bônus e defesas seguidas não saem do cartel e ficam em `GameWorld.records` (o estado do livro no
## save): `bonus` conta os bônus de cada noite do UFC desde que o livro entrou no save, `d0` guarda
## as defesas de quem era campeão nesse dia e `w0` a semana. `top` é quem tinha o recorde na última
## conta e `log` a lista das quebras (a aba e as notícias leem daqui).
##
## Saves antigos: sem `records`, o livro começa na primeira virada de semana (`after_week`) com quem
## estiver na frente naquela hora, sem notícia. Nada no save muda de formato.

const PATH := "res://data/world/recordes_ufc.json"
const V := 1
## Quantos aparecem em cada recorde na aba.
const SHOW := 5
## Quebras guardadas no save (as mais antigas saem).
const LOG_MAX := 80
const KO := ["KO", "TKO"]
const Directory := preload("res://scripts/systems/ufc_directory.gd")

static var _doc: Dictionary = {}
static var _names_key := ""
static var _names: Dictionary = {}
static var _pre_cache: Dictionary = {}
static var _pre_tally: Dictionary = {}
static var _listed_cache: Dictionary = {}
## Durante um `board`, as lutas de cada atleta no jogo ficam guardadas (a conta corre 12 vezes).
static var _memo: Dictionary = {}
static var _memo_on := false


static func doc() -> Dictionary:
	if _doc.is_empty():
		var raw: Variant = null
		if FileAccess.file_exists(DataDB.WorldMod.path_for(PATH)):
			raw = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for(PATH)))
		_doc = raw if raw is Dictionary else {"recordes": []}
	return _doc


static func defs() -> Array:
	return doc().get("recordes", [])


static func def_of(id: String) -> Dictionary:
	for d: Dictionary in defs():
		if String(d.get("id", "")) == id:
			return d
	return {}


## Data da consulta do livro, para as telas ("13 dez 2026").
static func stamp() -> String:
	return Directory.stamp(String(doc().get("consulta", "")))


## O livro vale para a carreira do Mundo real. No mundo inventado a aba continua com os recordes
## da liga (`Legacy.records`).
static func applies(w: GameWorld) -> bool:
	return w != null and RealWorld.is_real(w)


static func lower_wins(d: Dictionary) -> bool:
	return bool(d.get("menor", false))


## Tempo em segundos como no UFC ("0:05").
static func clock(secs: int) -> String:
	return "%d:%02d" % [secs / 60, secs % 60]


static func value_text(d: Dictionary, v: int) -> String:
	return clock(v) if lower_wins(d) else str(v)


# --- Estado no save ------------------------------------------------------------------------

static func state(w: GameWorld) -> Dictionary:
	if int(w.records.get("v", 0)) < V:
		var d0 := {}
		for div: String in w.champions:
			var fid := int(w.champions[div])
			var f := w.fighter(fid)
			if f != null:
				d0[str(fid)] = f.title_defenses
		w.records = {"v": V, "w0": w.week, "d0": d0, "bonus": {}, "top": {}, "log": []}
	return w.records


# --- Lutas ---------------------------------------------------------------------------------

static func _secs(t: String) -> int:
	var p := t.split(":")
	if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
		return int(p[0]) * 60 + int(p[1])
	return 300


## As lutas de verdade no UFC de antes do jogo, no formato curto {res, m, r, t, k}.
static func _pre(f: Fighter) -> Array:
	var uid := String(f.vida.get("ufcstats", ""))
	if uid == "":
		return []
	if _pre_cache.has(uid):
		return _pre_cache[uid]
	var out: Array = []
	for b: Array in RealBouts.raw(f):
		if b.size() < 9 or RealBouts.tier_of(String(b[7])) != 2 or RealBouts.week_of(String(b[0])) >= 0:
			continue
		out.append({"res": String(b[1]), "m": String(b[3]), "r": int(b[5]), "t": _secs(String(b[6])), "k": int(b[8])})
	_pre_cache[uid] = out
	return out


static func _pre_count(f: Fighter) -> Dictionary:
	var uid := String(f.vida.get("ufcstats", ""))
	if uid == "":
		return _tally([])
	if not _pre_tally.has(uid):
		_pre_tally[uid] = _tally(_pre(f))
	return _pre_tally[uid]


## As lutas no UFC dentro do jogo (até a semana `upto`, fora ela; -1 para todas).
static func _game(f: Fighter, upto: int = -1) -> Array:
	if _memo_on:
		var mk := "%d|%d" % [f.id, upto]
		if not _memo.has(mk):
			_memo[mk] = _game_raw(f, upto)
		return _memo[mk]
	return _game_raw(f, upto)


static func _game_raw(f: Fighter, upto: int) -> Array:
	var out: Array = []
	for h: Dictionary in f.history:
		if int(h.get("tier", 0)) != 2 or bool(h.get("past", false)):
			continue
		var wk := int(h.get("week", 0))
		if upto >= 0 and wk >= upto:
			continue
		var k := 0
		if bool(h.get("title", false)):
			k = 1
		elif bool(h.get("interim", false)):
			k = 2
		out.append({"res": String(h.get("res", "")), "m": String(h.get("method", "")), "r": int(h.get("round", 3)),
			"t": int(float(h.get("time", 300.0))), "k": k, "def": bool(h.get("defense", false)), "week": wk,
			"event": String(h.get("event", ""))})
	return out


## Contagens de uma lista de lutas.
static func _tally(list: Array) -> Dictionary:
	var c := {"vitorias": 0, "lutas": 0, "finalizacoes": 0, "nocautes": 0, "submissoes": 0, "decisoes": 0, "cinturao": 0,
		"best": 0, "run": 0}
	for e: Dictionary in list:
		c.lutas += 1
		var res := String(e.res)
		if res == "V":
			c.vitorias += 1
			var m := String(e.m)
			if m in KO:
				c.nocautes += 1
				c.finalizacoes += 1
			elif m == "FIN":
				c.submissoes += 1
				c.finalizacoes += 1
			else:
				c.decisoes += 1
			if int(e.k) in [1, 2]:
				c.cinturao += 1
			c.run += 1
			c.best = maxi(c.best, c.run)
		elif res in ["D", "E"]:
			c.run = 0
	return c


# --- Quem é quem ---------------------------------------------------------------------------

static func _fold(name: String) -> String:
	return Directory.fold(name)


static func _original(f: Fighter) -> String:
	var full := (f.first + " " + f.last).strip_edges()
	return MirrorWorld.original(full) if f.vida.has("espelho") else full


static func _fname(f: Fighter) -> String:
	if _memo_on:
		var mk := "n%d" % f.id
		if not _memo.has(mk):
			_memo[mk] = _fold(_original(f))
		return _memo[mk]
	return _fold(_original(f))


## O atleta do mundo com este nome (de preferência o do Mundo real com ficha do UFC).
static func fighter_named(w: GameWorld, name: String) -> Fighter:
	if w == null:
		return null
	var key := "%d|%d" % [w.get_instance_id(), w.fighters.size()]
	if key != _names_key:
		_names.clear()
		for f: Fighter in w.fighters.values():
			var n := _fold(_original(f))
			var prev: Fighter = w.fighter(int(_names.get(n, -1))) if _names.has(n) else null
			if prev == null or _better(f, prev):
				_names[n] = f.id
		_names_key = key
	var original := MirrorWorld.original(name) if MirrorWorld.ready() and MirrorWorld.is_mirror(w) else name
	var fid := int(_names.get(_fold(original), -1))
	return w.fighter(fid) if fid >= 0 else null


static func _better(a: Fighter, b: Fighter) -> bool:
	var sa := (2 if String(a.vida.get("ufcstats", "")) != "" else 0) + (1 if RealWorld.is_real_fighter(a) else 0)
	var sb := (2 if String(b.vida.get("ufcstats", "")) != "" else 0) + (1 if RealWorld.is_real_fighter(b) else 0)
	return sa > sb


## A lista do livro de um recorde: {fold do nome: [posição, valor, nome, evento]}.
static func _listed(d: Dictionary) -> Dictionary:
	var lid := String(d.get("id", ""))
	if _listed_cache.has(lid):
		return _listed_cache[lid]
	var out := {}
	var lst: Array = d.get("lideres", [])
	for i in lst.size():
		var it: Array = lst[i]
		var n := _fold(String(it[0]))
		if not out.has(n):
			out[n] = [i, int(it[1]), String(it[0]), String(it[2]) if it.size() > 2 else ""]
	_listed_cache[lid] = out
	return out


static func _floor(d: Dictionary) -> int:
	var lst: Array = d.get("lideres", [])
	return int((lst.back() as Array)[1]) if not lst.is_empty() else 0


# --- Valores -------------------------------------------------------------------------------

## O valor de um atleta num recorde de contagem (base + carreira). `upto` deixa de fora a semana
## dada em diante (para saber como estava antes da rodada). -1 se o recorde não se aplica.
static func value(w: GameWorld, f: Fighter, d: Dictionary, upto: int = -1) -> int:
	var id := String(d.get("id", ""))
	if lower_wins(d):
		return fastest(w, f, d, upto)
	var listed := _listed(d)
	var hit: Array = listed.get(_fname(f), [])
	var game := _game(f, upto)
	if w != null and int(w.records.get("v", 0)) >= V:
		var w0 := int(w.records.get("w0", 0))
		if id == "defesas":
			game = game.filter(func(e: Dictionary) -> bool: return int(e.week) >= w0)
	match id:
		"bonus":
			# upto 0 é o começo do save (sem bônus da carreira).
			var won := int((w.records.get("bonus", {}) as Dictionary).get(str(f.id), 0)) if w != null and upto != 0 else 0
			return (int(hit[1]) if not hit.is_empty() else 0) + won
		"defesas":
			return _defenses(w, f, game, int(hit[1]) if not hit.is_empty() else 0)
		"sequencia":
			var pre := _pre_count(f)
			var best := int(pre.best)
			var run := int(pre.run)
			if not hit.is_empty():
				# A sequência do livro ainda corre se a última luta dele no arquivo é vitória que fecha
				# a maior sequência dele.
				if run > 0 and run == best:
					run = int(hit[1])
				best = int(hit[1])
			else:
				best = mini(best, _floor(d))
				run = mini(run, best)
			for e: Dictionary in game:
				if String(e.res) == "V":
					run += 1
					best = maxi(best, run)
				elif String(e.res) in ["D", "E"]:
					run = 0
			return best
		_:
			var base := int(hit[1]) if not hit.is_empty() else mini(int(_pre_count(f).get(id, 0)), _floor(d))
			return base + int(_tally(game).get(id, 0))


## Maior série de defesas: a do livro, ou a do reinado que corre no jogo (quem era campeão quando o
## livro entrou no save começa com as defesas que tinha).
static func _defenses(w: GameWorld, f: Fighter, game: Array, base: int) -> int:
	var run := int((w.records.get("d0", {}) as Dictionary).get(str(f.id), 0)) if w != null else 0
	var best := maxi(base, run)
	for e: Dictionary in game:
		if int(e.k) != 1:
			continue
		if String(e.res) == "V":
			run = run + 1 if bool(e.get("def", false)) else 0
			best = maxi(best, run)
		elif String(e.res) in ["D", "E"]:
			run = 0
	return best


## Finalização mais rápida de um atleta (segundos no 1º round), do livro ou da carreira; 0 se não há.
static func fastest(w: GameWorld, f: Fighter, d: Dictionary, upto: int = -1) -> int:
	var want: Array = KO if String(d.get("id", "")) == "ko_rapido" else ["FIN"]
	var hit: Array = _listed(d).get(_fname(f), [])
	var best := int(hit[1]) if not hit.is_empty() else 0
	for e: Dictionary in _game(f, upto):
		if String(e.res) == "V" and String(e.m) in want and int(e.r) == 1 and int(e.t) > 0:
			if best == 0 or int(e.t) < best:
				best = int(e.t)
	return best


static func _better_value(d: Dictionary, a: int, b: int) -> bool:
	if lower_wins(d):
		return a > 0 and (b <= 0 or a < b)
	return a > b


# --- Quadro --------------------------------------------------------------------------------

## Uma linha: {name, value, text, fid, base, delta, retired, event, listed}.
static func _row(w: GameWorld, d: Dictionary, name: String, base: int, f: Fighter, event: String = "", upto: int = -1) -> Dictionary:
	var v := base
	if f != null:
		v = value(w, f, d, upto)
	var start := value(w, f, d, 0) if f != null else base
	if MirrorWorld.ready() and MirrorWorld.is_mirror(w):
		if f == null:
			name = MirrorWorld.athlete(name)
		event = RealBouts.shown_event(event)
	return {"name": f.display_name() if f != null else name, "value": v, "text": value_text(d, v),
		"fid": f.id if f != null else -1, "base": base, "start": start, "changed": v != start,
		"retired": f.retired if f != null else true, "event": event, "listed": base > 0}


## Os recordes como estão agora: [{def, rows}], cada um com até `SHOW` linhas (empates no último
## lugar entram). Sem mundo, o livro como veio. `active` deixa só quem está na ativa no jogo.
static func board(w: GameWorld, active: bool = false, upto: int = -1) -> Array:
	var out: Array = []
	_memo_on = true
	_memo.clear()
	var pool := _pool(w)
	for d: Dictionary in defs():
		out.append({"def": d, "rows": rows(w, d, active, upto, pool)})
	_memo_on = false
	_memo.clear()
	return out


## Quem pode entrar num recorde: os do livro e os atletas do mundo com luta no UFC.
static func _pool(w: GameWorld) -> Array:
	if w == null:
		return []
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if not _pre(f).is_empty():
			out.append(f)
			continue
		for h: Dictionary in f.history:
			if int(h.get("tier", 0)) == 2 and not bool(h.get("past", false)):
				out.append(f)
				break
	return out


static func rows(w: GameWorld, d: Dictionary, active: bool = false, upto: int = -1, pool: Array = []) -> Array:
	var seen := {}
	var all: Array = []
	for it: Array in d.get("lideres", []):
		var f := fighter_named(w, String(it[0]))
		var key := _fold(String(it[0]))
		if seen.has(key):
			continue
		seen[key] = true
		if f != null:
			seen["#%d" % f.id] = true
		if active and (f == null or f.retired):
			continue
		all.append(_row(w, d, String(it[0]), int(it[1]), f, String(it[2]) if it.size() > 2 else "", upto))
	if w != null:
		if pool.is_empty():
			pool = _pool(w)
		for f: Fighter in pool:
			if seen.has("#%d" % f.id) or (active and f.retired):
				continue
			var v := value(w, f, d, upto)
			if v <= 0:
				continue
			var r := _row(w, d, "", 0, f, "", upto)
			if lower_wins(d):
				r["event"] = _fast_event(f, d)
			all.append(r)
	var low := lower_wins(d)
	all = all.filter(func(r: Dictionary) -> bool: return int(r.value) > 0)
	# Ordem estável: valor e, no empate, a ordem do livro (quem chegou antes).
	for i in all.size():
		(all[i] as Dictionary)["i"] = i
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.value) != int(b.value):
			return int(a.value) < int(b.value) if low else int(a.value) > int(b.value)
		return int(a.i) < int(b.i))
	var cut := mini(SHOW, all.size())
	while cut < all.size() and int((all[cut] as Dictionary).value) == int((all[cut - 1] as Dictionary).value) and cut < SHOW + 3:
		cut += 1
	return all.slice(0, cut)


static func _fast_event(f: Fighter, d: Dictionary) -> String:
	var want: Array = KO if String(d.get("id", "")) == "ko_rapido" else ["FIN"]
	var best := 0
	var ev := ""
	for e: Dictionary in _game(f):
		if String(e.res) == "V" and String(e.m) in want and int(e.r) == 1 and (best == 0 or int(e.t) < best):
			best = int(e.t)
			ev = String(e.event)
	return ev


# --- Virada da semana ----------------------------------------------------------------------

## Depois das lutas da semana (antes de `w.week` subir): conta os bônus das noites do UFC, vê se
## alguém quebrou, ampliou ou igualou um recorde e dá a notícia.
static func after_week(w: GameWorld, evs: Array) -> void:
	if not applies(w) or defs().is_empty():
		return
	var st := state(w)
	var who := {}
	var bonus_def := def_of("bonus")
	var bonus_before := {}
	for ev: FightEvent in evs:
		if ev.tier != 2 or not ev.done:
			continue
		var bon: Dictionary = ev.report if ev.report.has("fotn") else Org.auto_bonuses(w, ev)
		var got: Array = []
		var fb := w.bout(int(bon.get("fotn", -1)))
		if fb != null:
			got.append_array([fb.a, fb.b])
		for fid: Variant in bon.get("potn", []):
			got.append(int(fid))
		var bonus: Dictionary = st.bonus
		for fid: int in got:
			var bf := w.fighter(fid)
			if bf != null and not bonus_before.has(fid) and not bonus_def.is_empty():
				bonus_before[fid] = value(w, bf, bonus_def)
			bonus[str(fid)] = int(bonus.get(str(fid), 0)) + 1
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b != null and b.status == "feita":
				who[b.a] = true
				who[b.b] = true
	if who.is_empty():
		return
	var top: Dictionary = st.top
	for d: Dictionary in defs():
		var id := String(d.id)
		if not top.has(id):
			# Primeira conta neste save: quem estava na frente antes desta semana, sem notícia.
			var before := rows(w, d, false, w.week)
			if before.is_empty():
				continue
			top[id] = {"v": int(before[0].value), "fid": int(before[0].fid), "name": String(before[0].name), "tied": []}
		var cur: Dictionary = top[id]
		for fid: int in who:
			var f := w.fighter(fid)
			if f == null:
				continue
			var v := value(w, f, d)
			if v <= 0:
				continue
			var old := int(cur.v)
			if _better_value(d, v, old):
				var kind := "amplia" if int(cur.fid) == f.id else "quebra"
				_log(w, st, d, f, v, kind, String(cur.name), old)
				cur["v"] = v
				cur["fid"] = f.id
				cur["name"] = f.display_name()
				cur["tied"] = []
			elif v == old and int(cur.fid) != f.id and not (cur.get("tied", []) as Array).has(str(f.id)):
				var was := int(bonus_before.get(fid, v)) if id == "bonus" else value(w, f, d, w.week)
				if was != v:
					_log(w, st, d, f, v, "iguala", String(cur.name), old)
					(cur["tied"] as Array).append(str(f.id))


static func _log(w: GameWorld, st: Dictionary, d: Dictionary, f: Fighter, v: int, kind: String, prev: String, old: int) -> void:
	var log: Array = st.log
	log.append({"week": w.week, "id": String(d.id), "fid": f.id, "name": f.display_name(), "v": v, "kind": kind,
		"prev": prev, "old": old})
	if log.size() > LOG_MAX:
		st["log"] = log.slice(log.size() - LOG_MAX)
	w.add_news("liga", line(d, kind, f.display_name(), v, prev, old), [f.id], true)


## A frase de uma quebra ("Jim Miller chega a 29 e amplia o recorde de mais vitórias do UFC").
static func line(d: Dictionary, kind: String, name: String, v: int, prev: String, old: int) -> String:
	var what := String(d.get("titulo", "")).to_lower()
	var org := Promotions.top_short()
	var vt := value_text(d, v)
	match kind:
		"amplia":
			return "%s chega a %s e amplia o recorde de %s do %s." % [name, vt, what, org]
		"iguala":
			return "%s chega a %s e iguala %s no recorde de %s do %s." % [name, vt, prev, what, org]
		_:
			return "%s chega a %s e passa %s (%s) no recorde de %s do %s." % [name, vt, prev, value_text(d, old), what, org]
