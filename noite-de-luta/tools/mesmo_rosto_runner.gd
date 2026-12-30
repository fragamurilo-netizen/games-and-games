extends Node
## A mesma pessoa em todas as telas. Abre as telas dos quatro modos com carreiras de verdade e
## confere cada retrato de atleta contra a receita única (Portraits.spec_of): mesma semente, mesmo
## tom, mesma idade, mesmo cabelo e barba, mesmo estúdio. Reprova a tela que monta o retrato por conta
## própria, que foi como o boxe mostrou uma pessoa na ficha e outra na coletiva.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=mesmo_rosto_runner

const Ring := preload("res://scripts/systems/boxing_world.gd")
const Athlete := preload("res://scripts/systems/athlete_career.gd")
const SAME := ["eth", "age", "look", "studio", "procedural", "roster", "scan"]
var out_dir := ""
var _bad := {}
var _seen := 0
var _faces := {}
var _screens := 0


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(w: GameWorld, place: String) -> void:
	await _frames(3)
	_screens += 1
	var by_seed := {}
	for f: Fighter in w.fighters.values():
		by_seed[f.face_seed] = f
	var here := 0
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		if not n is Portrait or not (n as Control).is_visible_in_tree():
			continue
		var spec: Dictionary = (n as Portrait)._spec
		if spec.get("photo_only", false) or not spec.has("seed"):
			continue
		var f: Fighter = by_seed.get(int(spec["seed"]))
		if f == null or spec.get("suit", false):
			continue
		here += 1
		_faces[f.face_seed] = true
		var want := Portraits.spec_of(w, f)
		for k: String in SAME:
			if str(spec.get(k)) != str(want.get(k)):
				_bad["%s: %s muda em \"%s\"" % [place, f.display_name(), k]] = true
				break
	_seen += here
	print("%-34s %d retratos" % [place, here])


func _visit(w: GameWorld, role: String, list: Array) -> void:
	for it: Array in list:
		UIManager.push(String(it[0]), it[1])
		await _check(w, "%s, %s" % [role, it[0]])
		UIManager.back()
		await _frames(1)


func _areas(w: GameWorld, role: String) -> void:
	for area: String in UIManager.TABS_BY_ROLE[role]:
		UIManager.switch_area(area)
		await _check(w, "%s, %s" % [role, area])


func _run() -> void:
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(8)
	await _manager()
	await _president()
	await _athlete()
	await _boxing()
	print("mesmo rosto: %d telas, %d retratos, %d pessoas, %d diferenças" % [_screens, _seen, _faces.size(), _bad.size()])
	for k: String in _bad.keys().slice(0, 30):
		print("ERRO ", k)
	GameManager.delete_save()
	get_tree().quit(1 if not _bad.is_empty() or _seen < 200 else 0)


func _quiet(w: GameWorld) -> void:
	GameManager.start_career(w)
	w.tut["on"] = false
	w.tut["skipped"] = true
	w.tut["tips_on"] = false
	w.pops.clear()


func _manager() -> void:
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.is_pro())
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	for i in [2, 5, 9]:
		pros[i].team_id = w.user_team_id
		pros[i].contract = {"cut": 0.2, "fights": 5}
	_quiet(w)
	for i in 12:
		if i > 2 and not w.offers.is_empty():
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
		if not Career.pending_user_bouts(w).is_empty():
			break
	w.pops.clear()
	UIManager.goto("hub")
	await _check(w, "empresario, inicio")
	await _areas(w, "empresario")
	var me: Fighter = w.user_fighters()[0]
	var ev: FightEvent = Calendar.events_in_week(w, w.week - 1)[0] if not Calendar.events_in_week(w, w.week - 1).is_empty() else null
	var list: Array = [["fighter", {"id": me.id}], ["fighter", {"id": pros[0].id}], ["combate", {}], ["results", {}], ["records", {}], ["talentos", {}],
		["academias", {}], ["elencos", {}], ["legacy", {}], ["inbox", {}], ["season", {}], ["hub_world", {}], ["competicao", {}], ["circuito", {}], ["scout", {}]]
	if ev != null:
		list.append(["event", {"id": ev.id}])
	await _visit(w, "empresario", list)


func _president() -> void:
	var w := Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), 20000000, 2027)
	_quiet(w)
	for i in 20:
		if Org.night_this_week(w) != null:
			break
		Career.advance_week(w)
	w.pops.clear()
	UIManager.goto("hub")
	await _check(w, "presidente, inicio")
	await _areas(w, "presidente")
	var ev := Org.night_this_week(w)
	await _visit(w, "presidente", [["org_event", {"id": ev.id}], ["night", {"id": ev.id}], ["combate", {}], ["results", {}], ["records", {}]])


func _athlete() -> void:
	var w := WorldGenerator.generate(2028)
	var pool: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.is_pro() and Athlete.eligible(f))
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	if pool.is_empty() or not Athlete.begin(w, pool[pool.size() / 4]):
		_bad["atleta: a carreira não começou"] = true
		return
	_quiet(w)
	for i in 10:
		var offers: Array = Athlete.offers(w, Athlete.selected(w))
		if not offers.is_empty():
			Athlete.book(w, offers[0])
		Career.advance_week(w)
		if not Career.pending_user_bouts(w).is_empty():
			break
	w.pops.clear()
	UIManager.goto("hub")
	await _check(w, "atleta, inicio")
	await _areas(w, "atleta")
	await _visit(w, "atleta", [["combate", {}], ["results", {}], ["records", {}], ["competicao", {}]])


func _boxing() -> void:
	var path := "user://rosto-boxe-%d.cpb" % Time.get_ticks_usec()
	UIManager.goto("menu")
	UIManager.push("boxing", {"path": path, "seed": 78})
	var home: Variant = UIManager.current()
	var l: Ring = home.league
	await _check(l.w, "boxe, escolha")
	home._navigate("quick")
	await _check(l.w, "boxe, exibição")
	home.group = 2
	home._navigate("choose")
	home._start(l.ladder[2][10])
	for tab: String in ["camp", "gym", "ranking", "tv"]:
		home._navigate(tab)
		await _check(home.league.w, "boxe, %s" % tab)
	home._navigate("camp")
	home._training()
	await _check(home.league.w, "boxe, contrato")
	UIManager.close_modal()
	home._book()
	await _check(home.league.w, "boxe, coletiva")
	DirAccess.remove_absolute(path)
