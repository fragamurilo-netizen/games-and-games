extends "res://tools/loja_shots_runner.gd"
## O trailer "uma carreira em um minuto": segue um atleta fictício da contratação ao cinturão, na edição da loja.
## Mesmo uso de loja_shots_runner.gd com --video. As lutas têm a semente escolhida para sair vitória, derrota e volta
## por cima; --j1=, --j2= e --j3= dizem os quadros a gravar de cada uma. Sem eles, só lista os lances.

const PLOT := [true, false, true]


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "escuro"
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	var w: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": false, "role": "empresario",
		"name": "Equipe Nova Era", "short": "ENE", "nation": "BRA", "city": "São Paulo", "arena": "Arena Paulista",
		"c1": Color("#B3262E"), "c2": Color("#F1F0EC"), "funds": 1, "seed": 2027})
	GameManager.start_career(w)
	Tutorial.skip(w)
	w.tut = {"on": false, "skipped": true, "tips_on": false}
	var f := _hero(w)
	print("atleta: %d %s, %s, posição %d" % [f.id, f.display_name(), f.division, w.rank_of(f)])
	w.pops.clear()
	if _want("mercado"):
		UIManager.goto("market")
		await _roll("mercado", 3.2, 260)
	if _want("ficha"):
		UIManager.goto("fighter", {"id": f.id})
		await _roll("ficha", 3.2, 200)
	f.team_id = w.user_team_id
	f.contract = {"cut": 0.2, "fights": 8}
	for n in PLOT.size():
		var b := _next(w, f)
		if b == null:
			push_error("sem a luta %d" % (n + 1))
			break
		Career.weigh_in(w, b)
		var s := _seed_for(w, b, f, bool(PLOT[n]))
		w.seed = s
		print("luta %d: %s x %s, semente %d" % [n + 1, w.fighter(b.a).display_name(), w.fighter(b.b).display_name(), s])
		if _want("plano%d" % (n + 1)):
			UIManager.goto("hub")
			UIManager.push("fight_plan", {"bout": b.id})
			await _roll("plano%d" % (n + 1), 3.2, 260)
		if _want("luta%d" % (n + 1)):
			await _bout_reel(w, b, n + 1)
		var e := Career.engine_for(w, b, true)
		while not e.finished and e.round_no < e.rounds:
			e.run_round()
		if b.status == "marcada":
			Career.resolve(w, b, e.result, e)
		w.pops.clear()
		if _want("resultado%d" % (n + 1)):
			UIManager.goto("hub")
			UIManager.push("fight", {"bout": b.id, "fresh": true})
			await _roll("resultado%d" % (n + 1), 3.2, 200)
		UIManager.goto("hub")
		await _frames(3)
	if _want("carreira"):
		UIManager.goto("fighter", {"id": f.id, "tab": "carreira"})
		await _roll("carreira", 3.2, 500)
	if _want("cinturoes"):
		UIManager.goto("titles", {"division": f.division})
		await _roll("cinturoes", 3.2, 0)
	GameManager.delete_save()
	get_tree().quit()


func _hero(w: GameWorld) -> Fighter:
	var best: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.team_id == w.user_team_id or f.retired or w.rank_of(f) < 12 or w.rank_of(f) > 40 or w.year() - f.birth_year > 28 or f.nation != "BRA":
			continue
		if best == null or f.level() > best.level():
			best = f
	return best


func _next(w: GameWorld, f: Fighter) -> Bout:
	for i in 60:
		var mine := Career.pending_user_bouts(w).filter(func(b: Bout) -> bool: return f.id in [b.a, b.b])
		if not mine.is_empty():
			w.pops.clear()
			return mine[0]
		for o: Dictionary in w.offers.duplicate():
			if int(o.fighter) == f.id and Matchmaker.accept_offer(w, o) == "":
				break
		Career.advance_week(w, true)
	return null


## A semente em que o atleta vence por nocaute ou finalização (ou perde) no primeiro round.
func _seed_for(w: GameWorld, b: Bout, f: Fighter, win: bool) -> int:
	var fallback := 1
	for s in range(1, 90):
		w.seed = s
		var e := Career.engine_for(w, b, true)
		e.run_round()
		if not e.finished:
			continue
		var side := 0 if b.a == f.id else 1
		if (int(e.result.get("winner", -1)) == side) != win:
			continue
		fallback = s
		if String(e.result.get("method", "")) in ["KO", "TKO"] and e.t > 12.0 and e.t < 75.0:
			return s
	return fallback


func _bout_reel(w: GameWorld, b: Bout, n: int) -> void:
	var spans := _arg("j%d" % n, "")
	var last := int(spans.get_slice("-", spans.get_slice_count("-") - 1)) + 1 if spans != "" else 5200
	await _film_bout(w, b, "luta%d" % n, spans, last)
	await _frames(2)
