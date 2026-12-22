extends RefCounted
## Posições históricas, sem usar a divisão atual como substituta, e fila esportiva
## com a mesma prioridade e as mesmas regras usadas para enviar propostas.


static func applies(w: GameWorld, ev: FightEvent, b: Bout) -> bool:
	return ev != null and b != null and ev.tier == 2 and not b.lg.begins_with("vfl") and not b.lg.begins_with("zen") \
		and (w.is_president() or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)))


static func position(w: GameWorld, fid: int, div: String) -> Array:
	if int(w.champions.get(div,-1)) == fid:
		return [0,false]
	var n: int = (w.rankings.get(div,[]) as Array).find(fid)
	return [n+1 if n >= 0 else -1,int(w.interim.get(div,-1)) == fid]


static func capture(w: GameWorld, b: Bout) -> Array:
	return [position(w,b.a,b.division), position(w,b.b,b.division)]


static func next_defense(w: GameWorld, div: String) -> Dictionary:
	var champ := w.fighter(int(w.champions.get(div,-1)))
	if not w.is_president() or champ == null or not Org.eligible(w,champ) or Titles.interim_of(w,div) != null or Org.title_booked(w,div) != null:
		return {}
	var priority := Org.Eliminators.priority(w,div)
	for other: Fighter in Rankings.title_queue(w,div,15):
		if not Org.eligible(w,other) or other == champ or (priority >= 0 and other.id != priority):
			continue
		if Org.division_reason(w,champ,other,"title").is_empty():
			return {"champ":champ.id,"candidate":other.id,"priority":other.id == priority,"rank":w.rank_of(other)}
	return {}


static func dates(w: GameWorld, a: Fighter, b: Fighter, mode: String) -> Array:
	return Org.upcoming_events(w).filter(func(e: FightEvent) -> bool:
		return Org.division_date_reason(w,e,a,b,mode).is_empty())
