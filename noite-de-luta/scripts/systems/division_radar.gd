extends RefCounted
## Leitura da carreira, sem guardar pontuação no save. A forma vai da luta
## mais recente à mais antiga, inclusive no arquivo anterior à primeira semana.
const WINDOW := 104
const LIMIT := 5


static func recent(w: GameWorld, f: Fighter) -> Array:
	var out := []
	for source in 2:
		var fights := f.history if source == 0 else PastFights.without_opponent_records(w, f)
		for i in range(fights.size() - 1, -1, -1):
			var h: Dictionary = fights[i]
			var age := w.week - int(h.get("week", PastFights.NONE))
			if age < 0 or age > WINDOW or h.get("res") not in ["V", "D", "E"]:
				continue
			if h.get("div", "") not in ["", f.division]:
				continue
			out.append(h)
			if out.size() == LIMIT:
				return out
	return out


static func read(w: GameWorld, f: Fighter) -> Dictionary:
	var form := recent(w, f)
	var run := 0
	var momentum := 0.0
	for i in form.size():
		var h: Dictionary = form[i]
		var win: bool = h.res == "V"
		if i == run and h.res == form[0].res and h.res != "E":
			run += 1
		if h.res == "E":
			continue
		var stop: bool = h.get("method") in ["KO", "TKO", "FIN"]
		var rank := int(h.get("opp_rank", -1))
		var weight := (1.0 - 0.13 * i) * (1.0 - 0.5 * (w.week - int(h.week)) / WINDOW)
		var value := 1.0
		if stop:
			value += 0.25
		if rank >= 0 and rank <= 15:
			value += 0.4 if win else -0.25
		momentum += weight * (value if win else -value)
	var idle := WINDOW + 1 if form.is_empty() else w.week - int(form[0].week)
	var trend := ""
	if idle <= 52 and run >= 2:
		trend = "up" if form[0].res == "V" else "down"
	# Fama é a base do apelo de bilheteria. O impulso esportivo pode esfriar.
	var buzz := Hype.fame_pull(f.popularity) * 0.8
	if idle <= 52:
		buzz += clampf(momentum * 4.0, -10.0, 20.0)
	if w.rank_of(f) == 0 or w.is_interim(f):
		buzz += 8.0
	return {"fighter": f, "form": form, "run": run, "trend": trend,
		"impact": run + (momentum if trend == "up" else -momentum), "hype": clampi(roundi(buzz), 0, 100)}


static func groups(w: GameWorld, div: String, scope: String) -> Dictionary:
	var result := {"up": [], "down": [], "hype": []}
	for f: Fighter in w.in_division(div):
		if not f.is_pro():
			continue
		if scope != "all":
			var signed := Promotions.on_roster(w, f) if Promotions.ready(w) else Org.eligible(w, f)
			if signed != (scope == "league"):
				continue
		var item := read(w, f)
		if item.trend != "":
			result[item.trend].append(item)
		result.hype.append(item)
	for key: String in result:
		var metric := "hype" if key == "hype" else "impact"
		result[key].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a[metric] != b[metric]:
				return a[metric] > b[metric]
			return a.fighter.id < b.fighter.id)
	return result
