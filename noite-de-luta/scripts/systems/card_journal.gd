extends RefCounted
## Cada entrada é gravada somente depois de uma ação real. A tela não resolve,
## remarca nem paga lutas; descobre o próximo passo por IDs persistidos.
const KEY := "card_diary"
const WAIT := "card_diary_pending_pairs"
const MAX_ROWS := 24
const MAX_PENDING := 64
const HORIZON := 8


static func rows(ev: FightEvent) -> Array:
	return ev.report.get(KEY, []) if ev != null else []


static func relevant(w: GameWorld, ev: FightEvent, b: Bout) -> bool:
	return b != null and ev != null and ((w.is_president() and ev.tier == 2) or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)))


static func _pair_key(w: GameWorld, ev: FightEvent, b: Bout) -> String:
	return "%s:%s:%d:%d" % [Promotions.org_key(w,ev), b.division, mini(b.a,b.b), maxi(b.a,b.b)]


static func _names(w: GameWorld, b: Bout) -> String:
	var a := w.fighter(b.a)
	var z := w.fighter(b.b)
	return "%s × %s" % [a.display_name(),z.display_name()] if a != null and z != null else ""


static func write(w: GameWorld, ev: FightEvent, b: Bout, kind: String, cause: String, extras := {}) -> void:
	if ev == null or w.event(ev.id) != ev or b == null:
		return
	var existing := rows(ev)
	var entry := {"at":w.week,"kind":kind,"bout":b.id,"names":_names(w,b),"cause":cause}
	entry.merge(extras, true)
	for old: Dictionary in existing:
		if int(old.get("bout",-1)) == b.id and String(old.get("kind","")) == kind and int(old.get("at",-1)) == w.week \
				and int(old.get("out",-1)) == int(entry.get("out",-1)) and int(old.get("in",-1)) == int(entry.get("in",-1)):
			old.merge(entry,true)
			return
	existing.append(entry)
	ev.report[KEY] = existing.slice(maxi(0, existing.size()-MAX_ROWS))


static func cancelled(w: GameWorld, ev: FightEvent, b: Bout, cause: String) -> void:
	if not relevant(w,ev,b):
		return
	write(w,ev,b,"cancelada",cause)
	var wait: Dictionary = w.support.get(WAIT,{})
	for key: String in wait.keys():
		if int(wait[key].get("at",-1)) < w.week-HORIZON:
			wait.erase(key)
	var key := _pair_key(w,ev,b)
	wait[key] = {"event":ev.id,"bout":b.id,"at":w.week,"date":ev.week,"cause":cause}
	while wait.size() > MAX_PENDING:
		wait.erase(wait.keys().front())
	w.support[WAIT] = wait


static func actual_cancel_cost(ev: FightEvent, bout: int, amount: float, kind: String) -> void:
	for entry: Dictionary in rows(ev):
		if int(entry.get("bout",-1)) == bout and String(entry.get("kind","")) == "cancelada":
			entry["cost"] = amount
			entry["rule"] = kind
			return


static func started_booking(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	if not w.support.has(WAIT):
		return
	var wait: Dictionary = w.support[WAIT]
	var key := _pair_key(w,ev,b)
	if not wait.has(key):
		return
	var old: Dictionary = wait[key]
	wait.erase(key)
	if w.week-int(old.get("at",-99)) > HORIZON:
		return
	var previous := w.event(int(old.get("event",-1)))
	# Só chama de remarcação quando o mesmo par é realmente marcado de novo.
	var link := {"event_next":ev.id,"bout_next":b.id,"date_next":ev.week}
	if previous != null:
		for entry: Dictionary in rows(previous):
			if int(entry.get("bout",-1)) == int(old.bout) and String(entry.get("kind","")) == "cancelada":
				entry.merge(link,true)
				break
	link["date_from"] = int(old.date)
	write(w,ev,b,"remarcada",String(old.cause),link)


static func substitution(w: GameWorld, ev: FightEvent, b: Bout, reason: String, leaving: int, arriving: int, belt_removed: bool) -> void:
	if relevant(w,ev,b) or w.is_user_fighter(w.fighter(leaving)):
		write(w,ev,b,"substituta",reason,{"out":leaving,"in":arriving,"belt_removed":belt_removed})


static func incident_live(w: GameWorld, i: Dictionary) -> bool:
	if bool(i.get("done",false)) or not w.incidents.has(i):
		return false
	var b := w.bout(int(i.get("bout",-1)))
	var ev := w.event(int(i.get("event",-1)))
	return b != null and b.status == "marcada" and ev != null and not ev.closed and not ev.done and b.event_id == ev.id and ev.bouts.has(b.id)
