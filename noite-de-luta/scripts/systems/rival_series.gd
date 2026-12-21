extends RefCounted
## Retrospecto editorial. Inclui o arquivo publicado, sem criar rivalidades ou
## alterar o histórico que o motor usa para permitir uma revanche.
static func _valid(h: Dictionary) -> bool:
	return h.get("res") in ["V","D","E"] and h.get("method") not in ["SR","NC"] and not h.get("overturned", false)


static func fights(w: GameWorld, a: Fighter, b: Fighter) -> Array:
	var out := []
	# A mesma luta pode vir de duas fichas ou ter nomes de evento diferentes.
	var days := {}
	for f: Fighter in [a, b]:
		var other := b if f == a else a
		for raw: Array in RealBouts.before_game(w, f):
			if raw.size() <= 9 or RealBouts.opponent(w, String(raw[9])) != other:
				continue
			var h := RealBouts.entry(w, f, raw)
			if not _valid(h) or days.has(h.event_date):
				continue
			days[h.event_date] = true
			if f != a:
				h.res = {"V":"D","D":"V","E":"E"}[h.res]
			out.append(h)
	for h: Dictionary in a.history:
		if int(h.get("opp",-1)) == b.id and int(h.get("week",0)) <= w.week and _valid(h):
			out.append(h)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.week) < int(y.week))
	return out


static func read(w: GameWorld, a: Fighter, b: Fighter) -> Dictionary:
	var history := fights(w, a, b)
	var wins := 0
	var losses := 0
	for h: Dictionary in history:
		wins += int(h.res == "V")
		losses += int(h.res == "D")
	var n := history.size()
	var leader := a if wins > losses else b
	var trailer := b if wins > losses else a
	var score := "%d × %d" % [wins, losses]
	var title := ""
	var line := ""
	if n > 0:
		if wins == losses:
			title = I18n.t("Série empatada") if wins else I18n.t("Sem vencedor")
			line = I18n.t("Vale o desempate")
		elif maxi(wins, losses) >= 2 and mini(wins, losses) == 0:
			title = I18n.t("Freguesia") if maxi(wins, losses) >= 3 else I18n.t("Nêmesis")
			line = I18n.t("%s é algoz de %s") % [leader.short_name(), trailer.short_name()]
			if maxi(wins, losses) >= 3:
				line = I18n.t("%s é freguesa de %s" if trailer.is_female() else "%s é freguês de %s") % [trailer.short_name(), leader.short_name()]
		else:
			title = I18n.t("Vantagem de %s") % leader.short_name()
			line = I18n.t("Revanche em jogo") if n == 1 else I18n.t("%s lidera a série") % leader.short_name()
	var next := I18n.t("Revanche") if n == 1 else (I18n.t("Trilogia") if n == 2 else I18n.t("%dª luta") % (n + 1))
	return {"history":history,"score":score,"wins":wins,"losses":losses,"draws":n-wins-losses,"title":title,"line":line,"next":next if n else I18n.t("Luta")}


## Pares com ao menos dois confrontos documentados, inclusive na semana inicial.
static func pairs(w: GameWorld) -> Array:
	var seen := {}
	var out := []
	for f: Fighter in w.fighters.values():
		var counts := {}
		for h: Dictionary in f.history:
			if _valid(h):
				var id := int(h.get("opp",-1))
				counts[id] = int(counts.get(id,0)) + 1
		for raw: Array in RealBouts.before_game(w, f):
			if raw.size() <= 9 or raw[1] not in ["V","D","E"] or raw[3] in ["SR","NC"]:
				continue
			var o := RealBouts.opponent(w, String(raw[9]))
			if o != null:
				counts[o.id] = int(counts.get(o.id,0)) + 1
		for id: int in counts:
			var other := w.fighter(id)
			if other == null or other == f or counts[id] < 2:
				continue
			var key := Vector2i(mini(f.id,id), maxi(f.id,id))
			if seen.has(key):
				continue
			seen[key] = true
			var series := read(w, f, other)
			if series.history.size() >= 2:
				out.append([f,other,series])
	out.sort_custom(func(a: Array, b: Array) -> bool:
		if a[2].history.size() != b[2].history.size():
			return a[2].history.size() > b[2].history.size()
		return a[2].history.back().week > b[2].history.back().week)
	return out
