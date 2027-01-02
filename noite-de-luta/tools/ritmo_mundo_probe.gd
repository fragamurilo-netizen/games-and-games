extends SceneTree
## Ritmo de carreira do Mundo real contra o UFC de verdade: espera entre lutas, lutas por ano, idade, quem entra, quem
## sai e depois de quantas derrotas, revanches e troca de peso. Réguas em tools/ritmo_real.json (docs/COMPORTAMENTO_REAL.md).
##
##   godot --headless --path . --script res://tools/ritmo_mundo_probe.gd -- [--anos=4] [--semente=7] [--papel=presidente] [--arq=saida.json]

const OUT := "user://ritmo_mundo.json"


func _initialize() -> void:
	var years := 4
	var seed_v := 7
	var path := ""
	var role := "empresario"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anos="):
			years = int(a.substr(7))
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
		elif a.begins_with("--arq="):
			path = a.substr(6)
		elif a.begins_with("--papel="):
			role = a.substr(8)
	RealWorld.pending = true
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("T", "T", "USA", Color.RED, Color.WHITE, Org.START_FUNDS[1], seed_v)
	else:
		w = Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	Rankings.rebuild(w)
	var t0 := Time.get_ticks_msec()
	var fights: Array = []
	var moves: Array = []
	var inside := _inside(w)
	var start := inside.keys()
	var yearly: Array = [_photo(w, inside)]
	var ranks: Array = []
	# Lutas anunciadas e o que mudou nelas antes da noite: [semana, "troca" ou "cai", semanas que faltavam, quem saiu, quem entrou].
	var told := {}
	var announced := 0
	var changes: Array = []
	for i in years * 52:
		for wk in range(w.week, w.week + 11):
			for ev: FightEvent in Calendar.events_in_week(w, wk):
				if ev.tier == 2:
					for bid: int in ev.bouts:
						var b0 := w.bout(bid)
						if b0 != null and b0.status == "marcada" and not told.has(bid):
							told[bid] = [b0.a, b0.b, wk]
							announced += 1
		var live: Array = []
		for ev: FightEvent in Calendar.events_in_week(w, w.week):
			if ev.tier != 2:
				continue
			for bid: int in ev.bouts:
				var b := w.bout(bid)
				if b != null and b.status == "marcada":
					var fa := w.fighter(b.a)
					var fb := w.fighter(b.b)
					live.append([b, ev, [w.age_of(fa), fa.streak, w.rank_of(fa), fa.division], [w.age_of(fb), fb.streak, w.rank_of(fb), fb.division]])
		Career.advance_week(w, true)
		for row: Array in live:
			var b: Bout = row[0]
			if b.status != "feita":
				moves.append([w.week - 1, "caiu", b.a, b.b, b.status])
				continue
			fights.append([w.week - 1, (row[1] as FightEvent).id, b.a, b.b, int(b.result.get("winner_id", -1)), String(b.result.get("method", "")), int(b.title), b.division, row[2], row[3], b.short_notice, b.rounds,
				(row[1] as FightEvent).nation, w.fighter(b.a).nation, w.fighter(b.b).nation, int((row[1] as FightEvent).ppv)])
		for bid: int in told.keys():
			var b1 := w.bout(bid)
			var was: Array = told[bid]
			if b1 == null or b1.status == "cancelada":
				changes.append([w.week, "cai", int(was[2]) - w.week, -1, -1])
				told.erase(bid)
				continue
			for x: int in [b1.a, b1.b]:
				if x != int(was[0]) and x != int(was[1]):
					changes.append([w.week, "troca", int(was[2]) - w.week, int(was[0]) if b1.b == int(was[1]) or b1.a == int(was[1]) else int(was[1]), x])
			told[bid] = [b1.a, b1.b, was[2]]
			if b1.status == "feita":
				told.erase(bid)
		var now := _inside(w)
		for id: int in now:
			if not inside.has(id):
				var f := w.fighter(id)
				moves.append([w.week, "entra", id, w.age_of(f), f.fights(), int(f.record.w), int(f.record.l), f.division])
		for id: int in inside:
			if not now.has(id):
				var f := w.fighter(id)
				moves.append([w.week, "sai", id, w.age_of(f) if f != null else -1, f.streak if f != null else 0, int(f.retired) if f != null else -1, inside[id]])
			elif String(now[id]) != String(inside[id]):
				moves.append([w.week, "peso", id, String(inside[id]), String(now[id])])
		inside = now
		if (i + 1) % 52 == 0:
			yearly.append(_photo(w, inside))
		if i % 4 == 0:
			ranks.append([w.week, _board(w)])
	var data := {"seed": seed_v, "years": years, "start": start, "fights": fights, "moves": moves, "yearly": yearly, "ranks": ranks, "announced": announced, "changes": changes}
	var out := FileAccess.open(path if path != "" else OUT, FileAccess.WRITE)
	out.store_string(JSON.stringify(data))
	out.close()
	print("ritmo do mundo: %d anos, %d lutas no UFC, %d entradas e saídas, %d s" % [years, fights.size(), moves.size(), (Time.get_ticks_msec() - t0) / 1000])
	quit()


func _inside(w: GameWorld) -> Dictionary:
	var d := {}
	for f: Fighter in w.fighters.values():
		if f.is_pro() and not f.retired and Promotions.on_roster(w, f):
			d[f.id] = f.division
	return d


func _photo(w: GameWorld, inside: Dictionary) -> Dictionary:
	var ages: Array = []
	var wait: Array = []
	for id: int in inside:
		var f := w.fighter(id)
		ages.append(w.age_of(f))
		wait.append(w.week - f.last_fight_week if "last_fight_week" in f else -1)
	return {"week": w.week, "n": inside.size(), "ages": ages, "wait": wait}


func _board(w: GameWorld) -> Dictionary:
	var d := {}
	for div: Dictionary in DataDB.divisions():
		var id := String(div.id)
		d[id] = [int(w.champions.get(id, -1))] + (w.rankings.get(id, []) as Array).slice(0, 15)
	return d
