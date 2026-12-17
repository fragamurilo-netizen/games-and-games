extends Node
## Godot headless, com XDG_DATA_HOME/XDG_CONFIG_HOME descartáveis:
## godot --headless --path . --script res://tools/design_shots.gd -- \
##   --runner=ufc_opening_week_runner --out=/tmp/qa-ufc --perfil-descartavel

const OPENING_KEY := "_ufc_rank_open_week"
const LONG_IDLE := ["Yair Rodríguez", "Miranda Maverick", "Julianna Peña", "Raquel Pennington"]
var out_dir := ""
var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", what)
	return ok


func _athlete(w: GameWorld, full_name: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if f.display_name().strip_edges() == full_name:
			return f
	return null


func _top(w: GameWorld) -> Dictionary:
	var rows := {}
	for div: String in DataDB._load(RealWorld.UFC_RANKINGS).categorias:
		rows[div] = [w.champions.get(div, -1)] + (w.rankings.get(div, []) as Array).slice(0, 15)
	return rows


func _dates(w: GameWorld) -> Dictionary:
	var dates := {}
	for name: String in LONG_IDLE:
		var f := _athlete(w, name)
		if f != null:
			dates[f.id] = f.last_fight_week
	return dates


func _continue() -> bool:
	GameManager.close_career()
	UIManager.goto("menu")
	for i in 60:
		await get_tree().process_frame
		for b: Button in get_tree().root.find_children("*", "Button", true, false):
			if b.text.to_lower() == "continuar" and not b.disabled and b.is_visible_in_tree():
				b.pressed.emit()
				for j in 120:
					await get_tree().process_frame
					if GameManager.world != null and UIManager.current().screen_name == "hub":
						return true
				return false
	return false


func _filters(w: GameWorld) -> void:
	# Os controles mexem apenas em uma cópia descartável, não no elenco/snapshot usado no save.
	var clone := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var ids: Array = (w.rankings["M66"] as Array).slice(0, 4)
	clone.fighter(ids[0]).retired = true
	clone.fighter(ids[1]).record = {"w":0,"l":0,"d":0,"nc":0}
	clone.fighter(ids[2]).promo["rv"] = "teste"
	clone.fighter(ids[3]).promo.clear()
	Rankings.rebuild(clone)
	_check(not clone.rankings["M66"].has(ids[0]), w.role + " · aposentado fora")
	_check(not clone.rankings["M66"].has(ids[1]), w.role + " · amador fora")
	_check(not clone.rankings["M66"].has(ids[2]), w.role + " · contrato rival fora")
	_check(clone.rank_of(clone.fighter(ids[3])) > 15, w.role + " · sem contrato fora do painel")


func _official(president: bool) -> void:
	RealWorld.pending = true
	var w: GameWorld
	if president:
		w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000.0, 8, "Las Vegas", "", true)
	else:
		w = Career.new_career("Academia QA", "QA", "BRA", "Recife", Color.RED, Color.BLUE, 250000.0, 2027)
	var label := w.role + " · "
	var before := _top(w)
	var dates := _dates(w)
	_check(RealWorld.is_real(w) and Promotions.expanded(w) and int(w.event_counters.get(OPENING_KEY, -1)) == 0,
		label + "procedência da abertura oficial")
	_check(dates.size() == LONG_IDLE.size(), label + "quatro datas históricas disponíveis")
	for name: String in LONG_IDLE:
		var f := _athlete(w, name)
		_check(f != null and w.rank_of(f) in range(1, 16) and w.week - f.last_fight_week > Rankings.IDLE_OUT
			and Org.eligible(w, f), label + name + " publicado e elegível sem inventar atividade")
	Rankings.rebuild(w)
	Rankings.rebuild(w)
	_check(_top(w) == before and _dates(w) == dates, label + "dois rebuilds sem perder quadro ou datas")
	_filters(w)

	GameManager.use_slot(2 if president else 1)
	Tutorial.skip(w)
	GameManager.start_career(w)
	var rng_before := w.rng.state
	var cash := w.user_team().balance
	if not _check(await _continue(), label + "clicou Continuar e abriu o Início"):
		return
	var resumed: GameWorld = GameManager.world
	Rankings.rebuild(resumed)
	_check(resumed.week == 0 and resumed.role == w.role and _top(resumed) == before and _dates(resumed) == dates
		and resumed.rng.state == rng_before and resumed.user_team().balance == cash,
		label + "Continue conserva o painel, o histórico, o caixa e o sorteio")

	# Um controle marcado a partir do save de QA. A Presidência preenche cards adiantados;
	# para não confundir a proteção por uma luta agendada com a proteção da semana inaugural,
	# retire uma luta pelo sistema do jogo e mantenha a atleta fora de novas marcações na sonda.
	var subject := _athlete(resumed, "Miranda Maverick")
	if not _check(subject != null, label + "controle de inatividade disponível"):
		return
	var scheduled := resumed.bout(subject.bout_id)
	if scheduled != null:
		Career.cancel_bout(resumed, scheduled, "controle descartável de agenda")
	subject.rest_until = maxi(subject.rest_until, resumed.week + 4)
	var original_date := subject.last_fight_week
	_check(subject.bout_id < 0 and resumed.rank_of(subject) in range(1, 16), label + "sem luta mas no painel publicado")
	Career.advance_week(resumed, true)
	_check(resumed.week == 1 and not resumed.event_counters.has(OPENING_KEY), label + "virada real encerra exceção")
	var rank := resumed.rank_of(subject)
	print(label, subject.display_name(), " · semana ", resumed.week, " · posição ", rank,
		" · agenda ", subject.bout_id, " · última luta ", subject.last_fight_week)
	_check(subject.bout_id < 0 and subject.last_fight_week == original_date and rank > 15,
		label + "poda de inatividade voltou sem mudar a data histórica")
	var after := _top(resumed)
	if not _check(await _continue(), label + "clicou Continuar após semana 1"):
		return
	_check(GameManager.world.week == 1 and _top(GameManager.world) == after
		and not GameManager.world.event_counters.has(OPENING_KEY), label + "não reabre a exceção ao carregar")


func _ordinary(w: GameWorld, label: String) -> void:
	var f := w.fighter((w.rankings["M66"] as Array)[2])
	var id := f.id
	# Um controle de inatividade conhecido, com substituto disponível e sem luta marcada.
	f.last_fight_week = -90
	f.bout_id = -1
	f.rating = -1000
	_check(not w.event_counters.has(OPENING_KEY) and w.rank_of(f) == 3, label + " · fora do quadro inaugural")
	Rankings.rebuild(w)
	_check(w.rank_of(w.fighter(id)) > 15, label + " · inatividade removida já na semana 0")


func _nonofficial() -> void:
	RealWorld.pending = false
	_ordinary(WorldGenerator.generate(2027), "fictício")
	RealWorld.pending = true
	_ordinary(WorldGenerator.generate(2027, false), "presidência de liga não UFC")
	AppSettings.real_ufc = false
	RealWorld.pending = true
	_ordinary(WorldGenerator.generate(2027), "nome real desligado")
	AppSettings.real_ufc = true
	if _check(RealWorld.import_file(RealWorld.BUNDLED) == "" and RealWorld.has_user_file(),
			"arquivo importado pelo fluxo real, no perfil descartável"):
		RealWorld.pending = true
		var imported := WorldGenerator.generate(2027)
		_check(RealWorld.is_real(imported) and not Promotions.expanded(imported), "elenco importado permanece mundo real, sem snapshot oficial")
		_ordinary(imported, "elenco importado")
	RealWorld.reset_file()


func _ready() -> void:
	if not "--perfil-descartavel" in OS.get_cmdline_user_args() or GameManager.any_save() or RealWorld.has_user_file():
		print("Use um perfil descartável, sem saves ou elenco importado, com --perfil-descartavel.")
		get_tree().quit(1)
		return
	OS.low_processor_usage_mode = false
	AppSettings.intro = false
	AppSettings.real_ufc = true
	AppSettings.reduce_motion = true
	Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.size = Vector2i(320, 720)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await UIManager.screens_ready()
	await _official(false)
	await _official(true)
	GameManager.close_career()
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	_nonofficial()
	print("UFC ABERTURA: %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)
