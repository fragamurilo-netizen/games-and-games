extends SceneTree
## A vida fora do tatame andando sozinha: começa uma carreira de atleta, responde cada mensagem (sorteio próprio ou
## sempre a mesma opção), aceita lutas e confere o que não pode acontecer. Com --log mostra as conversas.
## godot --headless --path . --script res://tools/atleta_vida_probe.gd -- --semanas=104 --semente=3 [--opcao=0] [--log]
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const Manager := preload("res://scripts/systems/athlete_manager.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Book := preload("res://scripts/systems/athlete_story_book.gd")

var bad := 0


func _initialize() -> void:
	var weeks := 40
	var seed_now := 3
	var fixed := -1
	var show_log := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.get_slice("=", 1))
		elif a.begins_with("--semente="):
			seed_now = int(a.get_slice("=", 1))
		elif a.begins_with("--opcao="):
			fixed = int(a.get_slice("=", 1))
		elif a == "--log":
			show_log = true
	var w := _world(seed_now)
	var r := RandomNumberGenerator.new()
	r.seed = seed_now * 977
	var pool: Array = w.fighters.values().filter(func(x: Fighter) -> bool: return Mode.eligible(x) and x.is_pro() and w.age_of(x) <= 24 and x.fights() <= 8 and x.level() >= 50)
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var f: Fighter = pool[seed_now % pool.size()]
	_check(Mode.begin(w, f), "começa a carreira")
	print("%s, %d anos, nível %d, %s" % [f.display_name(), w.age_of(f), f.level(), f.record_text()])
	print("gente: ", ", ".join(People.all(w).map(func(p: Dictionary) -> String: return "%s (%s, %d)" % [p.name, People.role_name(p), int(p.bond)])))
	var seen := {}
	var stories := 0
	for i in weeks:
		if f.retired:
			break
		for p: Dictionary in Story.inbox(w):
			for k in 4:
				var opts := Story.options(w, f, p)
				if opts.is_empty():
					break
				var free := range(opts.size()).filter(func(n: int) -> bool: return String(opts[n].off) == "")
				if free.is_empty():
					break
				var n: int = free[mini(fixed, free.size() - 1)] if fixed >= 0 else free[r.randi() % free.size()]
				Story.answer(w, f, p, n)
			if r.randf() < 0.4:
				var tops := Story.topics(w, f, p).filter(func(t: Dictionary) -> bool: return String(t.k) != "fim" and float(t.get("cost", 0.0)) <= Story.wallet(w, f))
				if not tops.is_empty():
					Story.talk(w, f, p, String(tops[r.randi() % tops.size()].k))
		if Manager.of(w).is_empty() and w.week % 20 == 6:
			var cands := Manager.candidates(w, f)
			if not cands.is_empty():
				Manager.hire(w, f, cands[r.randi() % cands.size()])
		var offers := Mode.offers(w, f)
		if not offers.is_empty() and r.randf() < 0.6:
			Mode.book(w, offers[r.randi() % offers.size()])
		if String(w.athlete.activity) == "livre" and r.randf() < 0.25:
			w.athlete.activity = ["familia", "midia", "fisio"][r.randi() % 3]
		for d: Dictionary in Decisions.of_fighter(w, f.id):
			Decisions.resolve(w, int(d.id), r.randi() % (d.o as Array).size())
		Career.advance_week(w, true)
		for id: String in Story.finished(w):
			if not seen.has(id) or int(seen[id]) != int(Story.finished(w)[id]):
				seen[id] = int(Story.finished(w)[id])
				stories += 1
		_sane(w, f)
		if i == 0:
			print("support: ", w.support)
	var js := JSON.stringify(w.to_dict())
	var back := GameWorld.from_dict(JSON.parse_string(js))
	_check(JSON.stringify(back.athlete).length() > 100 and (back.athlete.get("gente", []) as Array).size() == People.all(w).size(), "o save guarda as pessoas")
	if show_log:
		for p: Dictionary in People.all(w):
			if (p.get("chat", []) as Array).is_empty():
				continue
			print("\n== %s · %s · vínculo %d%s" % [p.name, People.role_name(p), int(p.bond), " · saiu" if bool(p.get("gone", false)) else ""])
			for row: Dictionary in p.chat:
				print("  [%3d] %s%s%s" % [int(row.w) - int(w.athlete.start), "            EU: " if row.has("m") else "", Story.words(f, p, row), "  <proposta>" if row.has("o") else ""])
	print("\n%d semanas, %d histórias encerradas, %d tipos de %d, %s, moral %d, casa %d, bolso %s, fundo %s, conversa %d KB" % [weeks, stories, seen.size(), Book.STORIES.size(), f.record_text(), int(f.morale), Story.home_tier(w), Fmt.money(Fortuna.cash(f)), Fmt.money(w.user_team().balance), JSON.stringify(w.athlete.gente).length() / 1024])
	print("histórias: ", ", ".join(seen.keys()))
	print("RESULTADO: %s" % ("ok" if bad == 0 else "%d falhas" % bad))
	quit(0 if bad == 0 else 1)


func _world(seed_now: int) -> GameWorld:
	RealWorld.pending = false
	MirrorWorld.pending = false
	return WorldGenerator.generate(20270 + seed_now)


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FALHA: ", what)


func _sane(w: GameWorld, f: Fighter) -> void:
	for p: Dictionary in People.all(w):
		_check(float(p.bond) >= 0.0 and float(p.bond) <= 100.0, "vínculo fora da faixa: %s" % p.name)
		for row: Dictionary in (p.get("chat", []) as Array).slice(-3):
			var t := Story.words(f, p, row)
			_check(not t.contains("#") and not t.contains("{") and not t.contains("[") and t != "", "marca sobrando: %s" % t)
	for fio: Dictionary in Story.threads(w):
		_check(w.week - int(fio.wk) < 90, "história parada: %s/%s" % [fio.id, fio.s])
