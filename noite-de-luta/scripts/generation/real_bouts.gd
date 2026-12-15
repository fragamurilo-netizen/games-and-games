class_name RealBouts
extends RefCounted
## As lutas de verdade no UFC de cada atleta do Mundo real (`data/world/lutas_ufc.json`, feito por
## `tools/lutas_ufc.py` a partir do UFCStats). `PastFights` usa esta lista no lugar das lutas da liga
## reconstruídas: data, adversário, evento, método, round e tempo de verdade. As lutas fora do UFC
## continuam sorteadas, mas sempre antes da estreia (ou depois da saída, para quem deixou o UFC).
##
## Cada item do arquivo: [data AAAA-MM-DD, V/D/E/SR, adversário, método, detalhe, round, m:ss,
## evento, cinturão 0/1, identificador do adversário no UFCStats].

const PATH := "res://data/world/lutas_ufc.json"

static var _data: Dictionary = {}
static var _index_key := ""
static var _index: Dictionary = {}


static func _doc() -> Dictionary:
	if _data.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = raw if raw is Dictionary else {"_": []}
	return _data


## As lutas no UFC de um atleta real, da mais antiga para a mais nova ([] para os demais).
static func raw(f: Fighter) -> Array:
	if f == null or not RealWorld.is_real_fighter(f):
		return []
	var uid := String(f.vida.get("ufcstats", ""))
	if uid == "":
		return []
	var v: Variant = _doc().get(uid, [])
	return v if v is Array else []


static func has(f: Fighter) -> bool:
	return not raw(f).is_empty()


## A semana do jogo de uma data "AAAA-MM-DD".
static func week_of(day: String) -> int:
	var p := day.split("-")
	if p.size() < 3:
		return -99999
	return History._raw_week(int(p[0]), int(p[1]), int(p[2]))


## A semana da última luta no UFC (-99999 se não houver).
static func last_week(f: Fighter) -> int:
	var l := raw(f)
	return -99999 if l.is_empty() else week_of(String((l.back() as Array)[0]))


## As lutas de antes do jogo (semana negativa e antes da primeira luta dentro do jogo).
static func before_game(w: GameWorld, f: Fighter) -> Array:
	var cut := 0
	if not f.history.is_empty():
		cut = mini(cut, int((f.history[0] as Dictionary).get("week", 0)))
	var out: Array = []
	for b: Array in raw(f):
		var wk := week_of(String(b[0]))
		if wk < cut:
			out.append(b)
	return out


## Resultado e tipo de cada luta, como no cartel (`ko_w`, `sub_l`, `d`, `nc`...).
static func count_key(b: Array) -> String:
	var res := String(b[1])
	if res == "E":
		return "d"
	if res == "SR":
		return "nc"
	var m := String(b[3])
	var kind := "ko" if m in ["KO", "TKO"] else ("sub" if m == "FIN" else "dec")
	return kind + ("_w" if res == "V" else "_l")


## O adversário no mundo do jogo, pelo identificador do UFCStats (null se não estiver).
static func opponent(w: GameWorld, uid: String) -> Fighter:
	if uid == "":
		return null
	var key := "%d|%d" % [w.get_instance_id(), w.fighters.size()]
	if key != _index_key:
		_index.clear()
		for o: Fighter in w.fighters.values():
			var u := String(o.vida.get("ufcstats", ""))
			if u != "":
				_index[u] = o.id
		_index_key = key
	return w.fighter(int(_index.get(uid, -1))) if _index.has(uid) else null


## Uma luta do arquivo no formato de `Fighter.history` (como em `PastFights`).
static func entry(w: GameWorld, f: Fighter, b: Array) -> Dictionary:
	var wk := week_of(String(b[0]))
	var o := opponent(w, String(b[9]) if b.size() > 9 else "")
	var t := String(b[6]).split(":")
	var secs := 300.0
	if t.size() == 2 and t[0].is_valid_int() and t[1].is_valid_int():
		secs = float(int(t[0]) * 60 + int(t[1]))
	var method := String(b[3])
	if not method in ["KO", "TKO", "FIN", "DEC", "EMP", "SR"]:
		method = "DEC"
	return {"method": method, "detail": String(b[4]), "round": int(b[5]), "time": secs, "week": wk,
		"opp": o.id if o != null else -1, "opp_name": o.display_name() if o != null else String(b[2]),
		"opp_nation": o.nation if o != null else "", "res": String(b[1]), "event": String(b[7]), "tier": 2,
		"title": int(b[8]) == 1, "bout": -1, "past": true, "real": true}


## Quem ainda luta no UFC chega ao jogo com a última luta na data de verdade.
static func settle(f: Fighter) -> void:
	var lw := last_week(f)
	if lw > -99999 and lw < 0:
		f.last_fight_week = lw
