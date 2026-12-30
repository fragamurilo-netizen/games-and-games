extends SceneTree
## Arcos de carreira do Mundo real: anda N anos, grava cada luta profissional e uma foto anual de cada
## atleta, e mede subida, auge, fase e queda. `--arq` guarda os dados crus em JSON para comparar versões.
##
##   godot --headless --path . --script res://tools/arcos_carreira_probe.gd -- [--anos=3] [--semente=2027] [--arq=saida.json]


func _initialize() -> void:
	var years := 3
	var seed_v := 2027
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anos="):
			years = int(a.substr(7))
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
		elif a.begins_with("--arq="):
			path = a.substr(6)
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	Rankings.rebuild(w)
	var fights: Array = []
	var shots: Array = [_shot(w)]
	var belts: Array = []
	var champs := w.champions.duplicate()
	for i in years * 52:
		var live: Array = []
		for ev: FightEvent in Calendar.events_in_week(w, w.week):
			for bid: int in ev.bouts:
				var b := w.bout(bid)
				if b == null or b.status != "marcada":
					continue
				var fa := w.fighter(b.a)
				var fb := w.fighter(b.b)
				if fa.is_pro() and fb.is_pro():
					live.append([b, ev.tier, _side(w, fa), _side(w, fb)])
		Career.advance_week(w, true)
		for row: Array in live:
			var b: Bout = row[0]
			if b.status != "feita":
				continue
			var win := int(b.result.get("winner_id", -1))
			fights.append([w.week - 1, row[1], 0 if win == b.a else (1 if win == b.b else -1), String(b.result.get("method", "")), int(b.title), row[2], row[3]])
		for div: String in w.champions:
			if int(w.champions[div]) != int(champs.get(div, -1)):
				belts.append([w.week, div, int(champs.get(div, -1)), int(w.champions[div])])
		champs = w.champions.duplicate()
		if (i + 1) % 26 == 0:
			shots.append(_shot(w))
	if path != "":
		var out := FileAccess.open(path, FileAccess.WRITE)
		out.store_string(JSON.stringify({"seed": seed_v, "years": years, "fights": fights, "shots": shots, "belts": belts}))
		out.close()
	_report(fights, shots, belts, years)
	_phases(w, years)
	quit()


## Fases e sensações: quantos vivem cada uma agora, quantas começaram por ano e como a sensação terminou.
func _phases(w: GameWorld, years: int) -> void:
	var now := {}
	var began := {}
	var sens := {}
	var pros := 0
	for f: Fighter in w.fighters.values():
		var inside := Promotions.on_roster(w, f)
		if f.is_pro() and not f.retired:
			pros += 1
		if not f.retired and f.vida.has("fase"):
			var k := String(f.vida.fase.k)
			now[k] = int(now.get(k, 0)) + 1
		for row: Array in f.vida.get("arco", []):
			var key := "%s:%s" % [row[1], row[2]]
			var c: Array = began.get(key, [0, 0])
			c[0] += 1
			c[1] += int(inside)
			began[key] = c
		if f.vida.has("sens"):
			var st := String(f.vida.sens.st)
			var names: Array = sens.get(st, [])
			names.append("%s (%d, %s)" % [f.short_name(), w.age_of(f), f.record_text()])
			sens[st] = names
	print("em fase agora, de %d profissionais: %s" % [pros, now])
	var keys := began.keys()
	keys.sort()
	print("começaram por ano (mundo / hoje no UFC): ", "  ".join(keys.map(func(k: String) -> String: return "%s %.1f/%.1f" % [k, float(began[k][0]) / years, float(began[k][1]) / years])))
	for st: String in sens:
		print("sensações %s: %d · %s" % [st, sens[st].size(), ", ".join(sens[st].slice(0, 8))])


func _side(w: GameWorld, f: Fighter) -> Array:
	return [f.id, w.age_of(f), f.level(), f.streak, w.rank_of(f), int(f.record.ko_l), f.fights()]


func _shot(w: GameWorld) -> Dictionary:
	var rows := {}
	for f: Fighter in w.fighters.values():
		if f.is_pro() and (not f.retired or f.retired_week >= 0):
			rows[f.id] = [w.age_of(f), f.level(), w.rank_of(f) if Promotions.on_roster(w, f) else -1, f.streak, snappedf(f.popularity, 0.1), int(f.retired), int(Promotions.on_roster(w, f)), f.fights(), snappedf(f.potential, 0.1)]
	return {"w": w.week, "f": rows}


func _report(fights: Array, shots: Array, belts: Array, years: int) -> void:
	const BANDS := [[0, 24], [25, 27], [28, 30], [31, 33], [34, 36], [37, 99]]
	const REAL_W := [58, 55, 52, 48, 43, 38]
	const REAL_KO := [10, 13, 15, 17, 22, 25]
	var line := ""
	for k in BANDS.size():
		var n := 0
		var v := 0
		var ko := 0
		for r: Array in fights:
			if int(r[1]) != 2 or int(r[2]) < 0:
				continue
			for s in 2:
				var side: Array = r[5 + s]
				if int(side[1]) < int(BANDS[k][0]) or int(side[1]) > int(BANDS[k][1]):
					continue
				n += 1
				if int(r[2]) == s:
					v += 1
				elif String(r[3]) in ["KO", "TKO"]:
					ko += 1
		line += "  %d-%d: vence %.0f (%d) cai por nocaute %.0f (%d) n %d\n" % [BANDS[k][0], BANDS[k][1], 100.0 * v / maxi(1, n), REAL_W[k], 100.0 * ko / maxi(1, n), REAL_KO[k], n]
	print("UFC por idade, simulado (real):\n" + line)
	var run := {}
	for r: Array in fights:
		if int(r[1]) != 2 or int(r[2]) < 0:
			continue
		for s in 2:
			var st := clampi(int(r[5 + s][3]), -4, 5)
			var c: Array = run.get(st, [0, 0])
			c[0] += 1
			c[1] += int(int(r[2]) == s)
			run[st] = c
	var keys := run.keys()
	keys.sort()
	print("vence com a sequência de antes: ", "  ".join(keys.map(func(k: int) -> String: return "%+d: %.0f%% (%d)" % [k, 100.0 * run[k][1] / run[k][0], run[k][0]])))
	# Variação de nível em um ano e troca do top 15.
	var d := []
	var stay := 0
	var tot := 0
	var young := 0
	for i in range(2, shots.size(), 2):
		var a: Dictionary = shots[i - 2].f
		var b: Dictionary = shots[i].f
		for id: int in b:
			var now: Array = b[id]
			if int(now[2]) >= 0 and int(now[2]) <= 15 and int(now[5]) == 0:
				tot += 1
				var was: Array = a.get(id, [])
				if not was.is_empty() and int(was[2]) >= 0 and int(was[2]) <= 15:
					stay += 1
				elif int(now[0]) <= 26:
					young += 1
			if a.has(id) and int(now[5]) == 0 and int(now[6]) == 1:
				d.append(int(now[1]) - int(a[id][1]))
	d.sort()
	if not d.is_empty():
		print("nível em um ano no UFC: p5 %+d  p25 %+d  mediana %+d  p75 %+d  p95 %+d" % [d[int(d.size() * 0.05)], d[int(d.size() * 0.25)], d[d.size() / 2], d[int(d.size() * 0.75)], d[int(d.size() * 0.95)]])
		print("top 15: %.0f%% continua um ano depois; estreantes no top 15 com até 26 anos por ano: %.1f" % [100.0 * stay / maxi(1, tot), float(young) / years])
	print("cinturões que mudaram de dono por ano: %.1f" % (float(belts.filter(func(x: Array) -> bool: return int(x[3]) >= 0 and int(x[2]) != int(x[3])).size()) / years))
