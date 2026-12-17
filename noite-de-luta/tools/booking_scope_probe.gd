extends SceneTree
## Mesmas fotos de temporada nos dois lados. As mutações marcadas são
## transições controladas de um caso de QA sobre cartas realmente geradas.
const Fixtures := preload("res://scripts/autoload/game_manager.gd")
var folder := ""
var make := false
var require_fix := false
var failures := 0
var result := {}
var seeds := [2027, 2033]


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _copy(w: GameWorld) -> GameWorld:
	return GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))


func _must(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _snapshot(seed_v: int, role: String) -> GameWorld:
	var p := folder.path_join("%s-%d.json" % [role, seed_v])
	if not make:
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		return GameWorld.from_dict(d) if d is Dictionary else null
	var w: GameWorld
	AppSettings.real_ufc = role == "presidente"
	RealWorld.pending = AppSettings.real_ufc
	if role == "presidente":
		w = Org.new_career("UFC", "UFC", "USA", Color.WHITE, Color.BLACK, 40000000.0, seed_v, "Las Vegas", "UFC APEX", true)
		w.delegate_cards = false
	else:
		w = Career.new_career("Academia QA", "AQA", "BRA", "Recife", Color.WHITE, Color.BLACK, 500000.0, seed_v)
		var chosen := {}
		for f: Fighter in w.fighters.values():
			if f.team_id < 0 and not f.retired and f.is_pro() and not Leagues.signed(f) and not Rival.signed(f) \
					and f.level() >= 55 and not chosen.has(f.division) and chosen.size() < 6:
				f.team_id = w.user_team_id
				f.contract = {"cut":0.2,"fights":8}
				chosen[f.division] = true
	for i in 6:
		Career.advance_week(w, true)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(w.to_dict()))
	f.close()
	return _copy(w)


func _manager(w: GameWorld) -> Dictionary:
	# Clona as campanhas e mantém o mesmo ponto da temporada para A/B.
	var z := _copy(w)
	z.offers.clear()
	var n := 0
	var valid := 0
	var paths := {}
	var found := {}
	var first := {}
	var fixtures := {}
	var by_tier := {}
	var changed := []
	for f: Fighter in z.user_fighters():
		if not Matchmaker.bookable(z, f) or Leagues.signed(f) or Rival.signed(f) or z.rank_of(f) == 0:
			continue
		var offers := Matchmaker._offer_set(z, f)
		var distinct := {}
		for o: Dictionary in offers:
			n += 1
			var ev := z.event(int(o.event))
			var opponent := z.fighter(int(o.opp))
			var why := Matchmaker.offer_reason(z, o)
			var path := String(o.get("path","single"))
			paths[path] = int(paths.get(path,0))+1
			if why == "":
				var tier := str(ev.tier)
				by_tier[tier] = 1 + int(by_tier.get(tier,0))
				valid += 1
				if first.is_empty():
					first = o.duplicate(true)
			else:
				changed.append(why)
			_must(not distinct.has(opponent.id), "Repetiu adversário no mesmo lote")
			distinct[opponent.id] = true
		if not offers.is_empty():
			found[str(f.id)] = offers.size()
	# Uma oferta concreta em card desta temporada, não um dicionário fabricado.
	if not first.is_empty():
		var fresh := _copy(z)
		fresh.offers.append(first.duplicate(true))
		var before := fresh.bouts.size()
		var r := Matchmaker.accept_offer(fresh, first)
		fixtures["aceite"] = r.is_empty() and fresh.bouts.size() == before + 1
		var replay := _copy(z)
		replay.offers.append(first.duplicate(true))
		replay.offers.clear() # o mesmo efeito do botão Recusar todas.
		var restored := _copy(replay)
		before = restored.bouts.size()
		r = Matchmaker.accept_offer(restored, first)
		fixtures["recusa_sobrevive_reabrir"] = r != "" and restored.bouts.size() == before
		var changed_card := _copy(z)
		var e := changed_card.event(int(first.event))
		e.closed = true
		fixtures["card_fechado"] = Matchmaker.offer_reason(changed_card, first)
		var ex := _copy(z)
		var o := ex.fighter(int(first.opp))
		o.league = {"o":"vfl","n":2,"s":ex.week,"pay":10000.0}
		fixtures["exclusivo_convite"] = Matchmaker.offer_reason(ex, first)
		o.retired = true
		fixtures["aposentado"] = Matchmaker.offer_reason(ex, first)
		# Procure um desafio inicialmente válido entre atletas e cartas deste
		# calendário, incluindo ranking e distância reais nesta semente.
		var ref := {}
		for mine: Fighter in z.user_fighters():
			if not Matchmaker.bookable(z,mine) or not mine.is_pro():
				continue
			for foe: Fighter in z.in_division(mine.division):
				if Matchmaker.challenge_block_reason(z, mine, foe) == "":
					ref = {"mine":mine.id,"target":foe.id}
					break
			if not ref.is_empty():
				break
		if not ref.is_empty():
			var mine := z.fighter(int(ref.mine))
			var foe := z.fighter(int(ref.target))
			fixtures["desafio_base"] = [mine.id, foe.id, z.rank_of(mine), z.rank_of(foe)]
			var exclusive := _copy(z)
			var ex_foe := exclusive.fighter(foe.id)
			ex_foe.league = {"o":"zen","n":3,"s":exclusive.week,"pay":10000.0}
			fixtures["exclusivo_desafio"] = Matchmaker.challenge_block_reason(exclusive, exclusive.fighter(mine.id), ex_foe)
			var none := _copy(z)
			for closed: FightEvent in none.events.values():
				if closed.week >= none.week and closed.week <= none.week + 10:
					closed.done = true
			var rng := none.rng.state
			var count := none.bouts.size()
			var trying := Matchmaker.challenge(none, none.fighter(mine.id), none.fighter(foe.id))
			fixtures["zero_calendario"] = {"texto":trying.text, "estado_igual":none.rng.state==rng and none.bouts.size()==count, "ok":trying.ok}
	if require_fix:
		_must(n >= 1 and valid == n, "Empresário perdeu as opções válidas ou manteve inválidas")
		for k: String in ["aceite","recusa_sobrevive_reabrir"]:
			_must(bool(fixtures.get(k, false)), "Empresário: " + k)
		for k: String in ["card_fechado","exclusivo_convite","aposentado","exclusivo_desafio"]:
			_must(String(fixtures.get(k, "")) != "", "Empresário: " + k)
		_must(bool(fixtures.get("zero_calendario",{}).get("estado_igual",false)), "Sem data deve parar antes do sorteio")
	return {"total":n,"valid":valid,"paths":paths,"diversidade_evento":by_tier,"atletas":found,"witness":first,"edge":fixtures,"invalid":changed}


func _president(w: GameWorld) -> Dictionary:
	var n := 0
	var v := 0
	var tested := 0
	var titled := 0
	var tags := {}
	var id_pairs := []
	var event_for := -1
	var full_suggestions := -1
	var underway_suggestions := -1
	var source_count := 0
	var rank_example := {}
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week < w.week + 4 or ev.week > w.week + 14 or ev.done or ev.bouts.size() >= ev.slots:
			continue
		var old := w.rng.state
		var rows := MatchIdeas.board(w,ev,8,"",true,Calendar.ufc_calendar(w))
		_must(w.rng.state == old, "Consultar sugestão presidencial gastou o sorteio")
		if rows.is_empty():
			continue
		n += rows.size()
		tested += 1
		for row: Dictionary in rows:
			var a: Fighter = row.a
			var b: Fighter = row.b
			if bool(row.rate.title):
				titled += 1
			if Org.book_reason(w,ev,a,b) == "" and (not bool(row.rate.title) or Org.title_reason(w,a,b) == ""):
				v += 1
			id_pairs.append([a.id,b.id,ev.id])
			for tag: Array in row.rate.tags:
				var lab := String(tag[0])
				tags[lab] = int(tags.get(lab, 0)) + 1
		if event_for < 0:
			event_for = ev.id
			source_count = rows.size()
			var save := _copy(w)
			var loaded := save.event(ev.id)
			var rows_again := MatchIdeas.board(save,loaded,8,"",true,Calendar.ufc_calendar(save))
			var same := rows.map(func(row: Dictionary) -> Array: return [row.a.id,row.b.id,row.rate.title]) \
				== rows_again.map(func(row: Dictionary) -> Array: return [row.a.id,row.b.id,row.rate.title])
			_must(same,"Board muda o julgamento sem mudar a temporada após save")
			var real_slots := loaded.slots
			loaded.slots = loaded.bouts.size()
			full_suggestions = MatchIdeas.board(save,loaded,8,"",true,Calendar.ufc_calendar(save)).size()
			loaded.slots = real_slots
			loaded.report["sales"] = {}
			underway_suggestions = MatchIdeas.board(save,loaded,8,"",true,Calendar.ufc_calendar(save)).size()
			for dd: Dictionary in Promotions.divisions(w):
				var rr := Org.roster(w, String(dd.id))
				for a: Fighter in rr:
					if w.rank_of(a) < 1 or w.rank_of(a) > 5:
						continue
					for b: Fighter in rr:
						if b.id <= a.id or w.rank_of(b) < 1 or w.rank_of(b) > 5 or Org.book_reason(w,ev,a,b) != "":
							continue
						var rate := MatchIdeas.rate(w,ev,a,b)
						rank_example = {"a":a.id,"b":b.id,"ranks":[w.rank_of(a),w.rank_of(b)],
							"labels":rate.tags.map(func(t: Array) -> String: return String(t[0])),
							"tem_eliminatoria_oficial":Org.Eliminators.active(w,a.division),"valendo_cinturao":rate.title}
						break
					if not rank_example.is_empty():
						break
				if not rank_example.is_empty():
					break
		if tested >= 4:
			break
	if require_fix:
		_must(tested >= 1 and n > 0 and v == n, "Presidência perdeu as opções válidas ou manteve inválidas")
		_must(full_suggestions == 0 and underway_suggestions == 0 and source_count > 0, "Card cheio ou em andamento deve mostrar zero sugestões")
		_must(not rank_example.is_empty() and not ("Eliminatória pelo cinturão" in rank_example.labels),
			"Top 5 comuns não são promessa registrada")
	return {"noites":tested,"total":n,"valid":v,"belt":titled,"tags":tags,"witness_ids":id_pairs,
		"full_case":{"event":event_for,"normal":source_count,"cheio":full_suggestions,"iniciado":underway_suggestions},"ranking":rank_example}


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			folder = arg.substr(6)
		elif arg == "--make":
			make = true
		elif arg == "--require":
			require_fix = true
	if folder.is_empty() or not OS.get_user_data_dir().contains("CagePulse-booking-aa6c04f2"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	for role: String in ["empresario", "presidente"]:
		for seed_v: int in seeds:
			var w := _snapshot(seed_v,role)
			if w == null:
				_must(false,"Fixture local ausente")
				continue
			RealWorld.sync(w)
			AppSettings.real_ufc = role == "presidente"
			var row := _president(w) if w.is_president() else _manager(w)
			row["week"] = w.week
			result["%s-%d" % [role,seed_v]] = row
			print("BOOKING_CASE ", role, " ", seed_v, " ", w.week, " ", row.total, " sugestões / ", row.valid, " válidas")
	var file := FileAccess.open(folder.path_join("depois.json" if require_fix else "antes.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t"))
	file.close()
	print("BOOKING failures=", failures)
	quit(1 if failures else 0)
