extends RefCounted
## Fotografia da decisão aplicada. Não roda a luta, não altera o mundo e nunca
## toma a categoria atual do atleta como a categoria da luta.
const Impact := preload("res://scripts/systems/career_impact.gd")


static func _main(ev: FightEvent, b: Bout) -> bool:
	return ev != null and ev.tier == 2 and ev.kind not in ["vfl", "zen"] and not b.lg.begins_with("vfl") and not b.lg.begins_with("zen") and b.belt.is_empty()


static func _belt_kind(ev: FightEvent, b: Bout) -> String:
	if ev == null or b.division.is_empty() or DataDB.division(b.division).is_empty():
		return ""
	if ev.kind == "zen" and b.lg == "zen:t":
		return "zen"
	if ev.kind == "vfl" and b.lg == "vfl:f":
		return "season"
	if ev.tier == 1 and not b.belt.is_empty() and not b.lg.begins_with("zen") and not b.lg.begins_with("vfl"):
		return "continental"
	if not _main(ev, b):
		return ""
	if b.title:
		return "main"
	if b.interim:
		return "interim"
	return "bmf" if b.bmf else ""


static func _held(w: GameWorld, b: Bout, kind: String) -> int:
	match kind:
		"main":
			return int(w.champions.get(b.division, -1))
		"interim":
			return int(w.interim.get(b.division, -1))
		"bmf":
			return int(w.bmf.get("id", -1))
		"continental":
			return int(w.cont_belts.get(Promotions.cont_key(b.belt, b.division), -1))
		"zen", "season":
			var lg: Dictionary = w.leagues.get("zen" if kind == "zen" else "vfl", {})
			return int((lg.get("champ", {}) as Dictionary).get(b.division, -1))
	return -1


static func _defenses(w: GameWorld, b: Bout, kind: String, holder: int) -> int:
	# O contador cumulativo ora existente vale para o reinado principal do
	# próprio peso. Em superluta, não reaproveita a contagem de outra divisão.
	var f := w.fighter(holder)
	return f.title_defenses if kind == "main" and f != null and f.division == b.division else -1


static func start(w: GameWorld, b: Bout, ev: FightEvent, diary_rank: bool) -> Dictionary:
	var data := {}
	if _main(ev, b) and not diary_rank:
		data["rank"] = Impact.capture(w, b)
	var kind := _belt_kind(ev, b)
	if not kind.is_empty():
		data["belt"] = [kind, _held(w, b, kind)]
	return data


static func complete(w: GameWorld, b: Bout, data: Dictionary) -> void:
	if data.is_empty():
		return
	var snap := {}
	if data.has("rank"):
		snap["rank"] = [data["rank"], Impact.capture(w, b)]
	if data.has("belt"):
		var old: Array = data["belt"]
		var kind: String = old[0]
		var after := _held(w, b, kind)
		snap["belt"] = [kind, int(old[1]), after, _defenses(w, b, kind, after)]
	b.result["post_fight"] = snap


static func voided(b: Bout) -> bool:
	return bool(b.result.get("overturned", false)) or String(b.result.get("method", "")) in ["SR", "NC"]


static func _track(raw: Variant) -> bool:
	return raw is Array and raw.size() == 2 and raw[0] is Array and raw[1] is Array \
		and raw[0].size() >= 2 and raw[1].size() >= 2


static func ranks(b: Bout, side: int) -> Array:
	var data: Dictionary = b.result.get("post_fight", {})
	var saved: Variant = data.get("rank")
	var diary: Dictionary = b.result.get("career_impact", {})
	if not _track(saved) and diary.has("before") and diary.has("after"):
		var candidate: Array = [diary["before"], diary["after"]]
		if _track(candidate):
			saved = candidate
	if not _track(saved) or side < 0 or side > 1:
		return []
	var a: Variant = saved[0][side]
	var d: Variant = saved[1][side]
	if not (a is Array and a.size() == 2 and d is Array and d.size() == 2):
		return []
	return [a, d]


static func rank_label(pos: Array, f: Fighter) -> String:
	if int(pos[0]) == 0:
		return "Campeã" if f.is_female() else "Campeão"
	if bool(pos[1]):
		return "Interina" if f.is_female() else "Interino"
	return "#%d" % int(pos[0]) if int(pos[0]) > 0 else "Sem ranking"


static func movement(row: Array, annulled: bool = false) -> Dictionary:
	if row.size() != 2:
		return {"key":"unknown", "text":"Sem registro da luta"}
	var a: int = int(row[0][0])
	var d: int = int(row[1][0])
	if annulled:
		return {"key":"void", "text":"Resultado revisto; sem atribuir movimento"}
	if a == d and bool(row[0][1]) == bool(row[1][1]):
		return {"key":"same", "text":"Sem mudança" if a >= 0 or bool(row[1][1]) else "Sem ranking nos dois momentos"}
	if d == 0 or (bool(row[1][1]) and not bool(row[0][1])):
		return {"key":"belt", "text":"Mudou o status de campeão"}
	if a == 0 or bool(row[0][1]):
		return {"key":"belt", "text":"Mudou o status de campeão"}
	if a < 0:
		return {"key":"entry", "text":"Entrou no ranking"}
	if d < 0:
		return {"key":"exit", "text":"Saiu do ranking"}
	var delta := a - d
	return {"key":"up" if delta > 0 else "down", "text":"↑ %d" % delta if delta > 0 else "↓ %d" % -delta}


static func _title_name(w: GameWorld, b: Bout, kind: String) -> String:
	var div := Matchmaker.division_name(b.division)
	match kind:
		"main":
			return "Cinturão · %s · %s" % [w.league_name(), div]
		"interim":
			return "Interino · %s · %s" % [w.league_name(), div]
		"bmf":
			return "Cinturão BMF · %s" % w.league_name()
		"continental":
			return "Cinturão · %s · %s" % [Promotions.circuit_name(b.belt), div]
		"zen":
			return "Cinturão · %s · %s" % [Leagues.name_of("zen"), div]
		"season":
			return "Título da temporada · %s · %s" % [Leagues.name_of("vfl"), div]
	return ""


static func title(w: GameWorld, b: Bout) -> Dictionary:
	var kind := _belt_kind(w.event(b.event_id), b)
	if kind.is_empty():
		return {}
	var data: Dictionary = b.result.get("post_fight", {})
	var snap: Variant = data.get("belt")
	var current := _held(w, b, kind)
	var past: bool = snap is Array and snap.size() == 4 and snap[0] == kind
	var row := {"label":_title_name(w, b, kind), "kind":kind, "after":int(snap[2]) if past else -1,
		"current":current, "defenses":int(snap[3]) if past else -1,
		"current_defenses":_defenses(w, b, kind, current), "events":[], "known":past, "void":voided(b)}
	if not past or bool(row.void):
		return row
	var old := int(snap[1])
	var after := int(snap[2])
	var win := int(b.result.get("winner_id", -1))
	var events: Array = row.events
	if after >= 0 and after == win and b.has(after) and (b.title_for < 0 or b.title_for == after or kind in ["continental", "zen", "season"]):
		events.append(["defended" if old == after else "won", after])
		if b.has(old) and old != after:
			events.append(["lost", old])
	elif old >= 0 and old == after and b.has(after):
		events.append(["retained", after])
	return row
