extends SceneTree
## As organizações do Mundo real ano a ano: elenco, cinturões, disputas, entradas e saídas do UFC e a
## curva de idade. Sem argumento roda um ano.
##
##   godot --headless --path . --script res://tools/organizacoes_probe.gd -- [--anos=5] [--semente=2027] [--presidente] [--casas=ksw,aca] [--semanas=20]

const MAIN := ["ksw", "aca", "oktagon", "rizin", "one", "pfl", "cw", "lfa", "brave", "jungle", "uaew", "efc", "eternal", "deep", "fury"]
var _age_w := {}


func _initialize() -> void:
	var years := 1
	var pres := false
	var seed_v := 2027
	var houses: Array = MAIN
	var weeks := 52
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anos="):
			years = int(a.substr(7))
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
		elif a.begins_with("--casas="):
			houses = Array(a.substr(8).split(","))
		elif a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a == "--presidente":
			pres = true
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	if pres:
		w.role = "presidente"
	Rankings.rebuild(w)
	_report(w, houses, {}, {}, 0)
	for y in years:
		var nights := {}
		var belts := {}
		var before := {}
		var level0 := {}
		for f: Fighter in w.fighters.values():
			if not f.retired:
				before[f.id] = _home(w, f)
				level0[f.id] = f.level()
		var t0 := Time.get_ticks_msec()
		_age_w = {}
		for i in weeks:
			var night_bouts: Array = []
			for ev: FightEvent in Calendar.events_in_week(w, w.week):
				var code: String = "ufc" if ev.tier == 2 else ({"vfl": "pfl", "zen": "one", "dwcs": "dwcs"}.get(ev.kind, RealOrgs.host_code(ev)))
				nights[code] = int(nights.get(code, 0)) + 1
				for bid: int in ev.bouts:
					var b := w.bout(bid)
					if b != null and b.status == "marcada" and (b.title or b.belt != "" or b.lg in ["zen:t", "vfl:f"]):
						belts[code] = int(belts.get(code, 0)) + 1
					if b != null and b.status == "marcada" and w.fighter(b.a).is_pro() and w.fighter(b.b).is_pro():
						night_bouts.append([b, "ufc" if ev.tier == 2 else "fora"])
			Career.advance_week(w, true)
			for row: Array in night_bouts:
				var b: Bout = row[0]
				var win := int(b.result.get("winner_id", -1))
				if b.status != "feita" or win < 0:
					continue
				for fid: int in [b.a, b.b]:
					var f := w.fighter(fid)
					if f == null:
						continue
					var k := "%s%d" % [row[1], clampi((w.age_of(f) - 25) / 3, -1, 4) if w.age_of(f) >= 25 else -1]
					var s: Array = _age_w.get(k, [0, 0])
					s[0] += 1
					s[1] += 1 if fid == win else 0
					_age_w[k] = s
		print("\n=== ANO %d (%d s) semana %d" % [y + 1, (Time.get_ticks_msec() - t0) / 1000, w.week])
		_report(w, houses, nights, belts, y + 1)
		_transit(w, before)
		_curve(w, level0)
		_books(w)
		for g: String in ["ufc", "fora"]:
			var line := "  vitórias por idade (%s; real UFC: 58 55 52 48 43 38): " % g
			for k in range(-1, 5):
				var s: Array = _age_w.get("%s%d" % [g, k], [0, 0])
				line += " %s %d%% (%d) " % [["≤24", "25-27", "28-30", "31-33", "34-36", "37+"][k + 1], roundi(100.0 * s[1] / maxi(1, s[0])), s[0]]
			print(line)
	quit()


func _home(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return "parou"
	if not f.is_pro():
		return "amador"
	var c := RealOrgs.roster_code(w, f)
	return c if c != "" else "livre"


func _champ(w: GameWorld, code: String, div: String) -> Fighter:
	if code == "one":
		return Leagues.champion(w, "zen", div)
	if code == "pfl":
		return Leagues.champion(w, "vfl", div)
	if code == "ufc":
		return w.fighter(int(w.champions.get(div, -1)))
	return RealOrgs.champion(w, code, div)


func _report(w: GameWorld, houses: Array, nights: Dictionary, belts: Dictionary, _y: int) -> void:
	var by := {}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		var c := _home(w, f)
		if not by.has(c):
			by[c] = []
		by[c].append(f)
	for code: String in ["ufc"] + houses + ["livre"]:
		var lst: Array = by.get(code, [])
		var lv := 0.0
		var age := 0.0
		var idle := 0
		for f: Fighter in lst:
			lv += f.level()
			age += w.age_of(f)
			idle += 1 if w.week - f.last_fight_week > 52 else 0
		var champs := 0
		var divs := 0
		var clv := 0.0
		for d: Dictionary in DataDB.divisions():
			var n := lst.filter(func(f: Fighter) -> bool: return f.division == String(d.id)).size()
			if n >= 4:
				divs += 1
			var ch := _champ(w, code, String(d.id)) if code != "livre" else null
			if ch != null:
				champs += 1
				clv += ch.level()
		print("%-8s elenco %3d  nível %4.1f  idade %4.1f  parados %3d  pesos(4+) %2d  campeões %2d (nível %4.1f)  noites %2d  disputas %2d" % [code, lst.size(),
			lv / maxi(1, lst.size()), age / maxi(1, lst.size()), idle, divs, champs, clv / maxi(1, champs), int(nights.get(code, 0)), int(belts.get(code, 0))])


func _transit(w: GameWorld, before: Dictionary) -> void:
	var into := {}
	var out := {}
	var n_in := 0
	var n_out := 0
	for f: Fighter in w.fighters.values():
		var a := String(before.get(f.id, "novo"))
		var b := _home(w, f)
		if a == b:
			continue
		if b == "ufc":
			into[a] = int(into.get(a, 0)) + 1
			n_in += 1
		if a == "ufc":
			out[b] = int(out.get(b, 0)) + 1
			n_out += 1
	print("entraram no UFC %d %s\nsaíram do UFC %d %s" % [n_in, str(into), n_out, str(out)])
	var kinds := {}
	for row: Dictionary in Promotions.movements(w):
		if w.week - int(row.week) > 52:
			continue
		var k := "%s · %s" % [row.kind, String(row.reason).split(" · ")[0].left(28)]
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("  mercado: ", kinds)
	var dw := [0, 0]
	for ev: FightEvent in w.events.values():
		if ev.kind == "dwcs" and ev.done and w.week - ev.week <= 52:
			dw[0] += 1
			dw[1] += ev.bouts.size()
	print("  Contender Series: %d noites, %d lutas" % dw)


func _curve(w: GameWorld, level0: Dictionary) -> void:
	var sums := {}
	var champ_age := 0.0
	var champ_n := 0
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or not level0.has(f.id):
			continue
		var band := clampi(w.age_of(f) / 2 * 2, 18, 42)
		var s: Array = sums.get(band, [0, 0.0, 0.0])
		s[0] += 1
		s[1] += f.level() - int(level0[f.id])
		s[2] += f.level()
		sums[band] = s
	for id: int in w.champions.values():
		var c := w.fighter(id)
		if c != null:
			champ_age += w.age_of(c)
			champ_n += 1
	var keys := sums.keys()
	keys.sort()
	print("  idade: n / ganho no ano / nível  ", "  ".join(keys.map(func(k: int) -> String: return "%d: %d/%+.2f/%.0f" % [k, sums[k][0], sums[k][1] / sums[k][0], sums[k][2] / sums[k][0]])), "  · campeões do UFC %.1f anos" % (champ_age / maxi(1, champ_n)))


## O livro das casas (Houses): elenco contra o alvo, cinturões, reinados fechados no ano e mercado.
func _books(w: GameWorld) -> void:
	if not Houses.active(w):
		return
	var tot := {}
	for code: String in Houses.codes():
		var lvl := Houses.level_of(code)
		var goal := 0
		for n: Variant in (Houses.spec(code).alvo as Dictionary).values():
			goal += int(n)
		var st := Houses.book(w, code)
		var ended := {}
		var length: Array = []
		var defs := 0
		for div: String in st["hist"]:
			for r: Dictionary in st["hist"][div]:
				if w.week - int(r.f) <= 52:
					ended[r.m] = int(ended.get(r.m, 0)) + 1
					length.append(int(r.f) - int(r.s))
					defs += int(r.d)
		var moves := {}
		for m: Dictionary in Houses.movements(w, code):
			if w.week - int(m.w) <= 52:
				moves[m.k] = int(moves.get(m.k, 0)) + 1
		var divs := Houses.divisions(w, code)
		var held := divs.filter(func(d: String) -> bool: return Houses.champion(w, code, d) != null).size()
		length.sort()
		var line := "%d %-10s %3d/%3d  cinturões %2d/%2d  interinos %d  fim %s  duração %s  defesas %d  mercado %s" % [lvl, code, Houses.roster(w, code).size(), goal, held, divs.size(), (st["int"] as Dictionary).size(), str(ended), str(length[length.size() / 2]) if not length.is_empty() else "-", defs, str(moves)]
		if lvl <= 2:
			print(line)
		var t: Array = tot.get(lvl, [0, 0, 0, 0])
		t[0] += Houses.roster(w, code).size()
		t[1] += goal
		t[2] += held
		t[3] += divs.size()
		tot[lvl] = t
	print("  níveis {nível: [elenco, alvo, campeões, categorias]} ", tot)
	print("  notícias de cinturão no ano: ", w.news.filter(func(n: Dictionary) -> bool: return String(n.get("kind", n.get("k", ""))) == "cinturao" and w.week - int(n.get("week", n.get("w", 0))) <= 52).size())
