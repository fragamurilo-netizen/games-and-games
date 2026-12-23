extends "res://tools/career_diary_runner.gd"
## Córner, decisões e publicação do ranking nos dois menus, partindo de save antigo.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --script res://tools/design_shots.gd -- --runner=ranking_detalhes_runner
## Para capturar, retire --headless e passe --capture --out=DIR.
var capture := false


func _clock_checks(w: GameWorld) -> void:
	var a := _sport(w, 75)
	var b := _sport(w, 75)
	var e := FightEngine.new()
	e.setup(a, b, 3, false, w.rng)
	e.round_no = 2
	e.begin_round()
	e.t = 288
	e.corner_balance = [2, -2]
	e.round_stats.back()[0].dmg = 12.0
	var before := w.rng.state
	e._read_clock()
	_check(e._late_risk[0] > 0 and e._late_risk[1] < 0, "Dois assaltos atrás exigem desfecho")
	var pressure := e._late_risk[0]
	e.s[0].rock = 0.6
	e._read_clock()
	_check(e._late_risk[0] < pressure, "Atordoamento reduz a reação")
	e.s[0].rock = 0.0
	e.rules = {"judging": "luta"}
	e._observed = [-2.0, 2.0]
	e._read_clock()
	_check(e._late_risk[0] < 0 and e._late_risk[1] > 0, "Julgamento global admite virada por margem")
	_check(before == w.rng.state, "Córner não consome sorteio do motor")
	e.setup(a, b, 3, false, w.rng)
	_check(e._late_risk == [0.0, 0.0], "Motor reutilizado começa sem pressa residual")
	e.begin_round()
	e._score_round()
	var first := e.cards.duplicate(true)
	e.cards = [[], [], []]
	e.round_stats.back()[0].sig_att = 40
	e.round_stats.back()[0].td_att = 12
	e._score_round()
	_check(first == e.cards, "Apenas tentativas não mudam a papeleta")


func _sport_checks() -> void:
	var w := GameWorld.new()
	var lst := range(1, 31)
	var upset := Rankings.shifted(w, lst, -1, 30, 15, true, false, false, "M70")
	_check(upset.find(30) < 15 and upset.find(30) < upset.find(15), "Zebra contra o 15º entra na lista")
	_check(upset.size() == lst.size() and lst[14] == 15, "Projeção não altera a fila original")
	var close := Rankings.shifted(w, lst, -1, 2, 1, false, true, false, "M70")
	_check(close[0] == 2 and close[1] == 1, "Ultrapassagem entre vizinhos do topo")
	var b := Bout.new()
	b.rounds = 3
	b.result = {"method": "DEC", "winner": 1, "cards": [[27, 30], [27, 30], [26, 30]]}
	_check(Rankings.wide_decision(b), "Vitória ampla no lado azul")
	b.result.cards[1] = [28, 29]
	_check(not Rankings.wide_decision(b), "Um cartão apertado impede bônus de margem ampla")
	var f := Fighter.new()
	f.id = 5
	f.division = "M70"
	w.site = {"p4p0": {"m": [2.0, 5.0]}}
	_check(Combate.p4p_move(w, false, f, 0) == 1, "Movimento sobrevive a IDs decimais no JSON")
	w.champions["M70"] = f.id
	_check(Rankings.rank_at(w, f, "M77") == -1, "Cinturão não muda com o desafiante na superluta")
	w.week = 35
	f.history = [{"week": 30, "opp": 3, "opp_rank": 2, "tier": 2, "div": "M70", "res": "V", "method": "DEC", "wide": true}]
	var claim := Rankings.claim(w, f)
	_check(claim.wins == 1 and claim.best == 2, "Fila do cinturão sobrevive ao arquivamento da luta")
	var original := Rankings.resume_score(w, f, true)
	f.history[0].erase("wide")
	var normal := Rankings.resume_score(w, f, true)
	f.history[0].detail = "decisão majoritária"
	_check(original > normal and normal > Rankings.resume_score(w, f, true), "Margens e decisão majoritária")
	f.history[0].tier = 0
	_check(Rankings.claim(w, f).wins == 0 and Rankings._top_streak(f) == 0, "Vitória regional separada da disputa pelo topo")
	_clock_checks(w)
	_opening_checks()


func _opening_checks() -> void:
	var w := GameWorld.new()
	var f := Fighter.new()
	f.id = w.new_id()
	f.vida["real"] = 1
	w.fighters[f.id] = f
	var name := String(DataDB._load(RealWorld.UFC_RANKINGS).p4p.M[0].ficha)
	f.first = name
	Rankings._seed_p4p(w)
	var first := Rankings._p4p_parts(w, f, f.rating, 1)
	_check(first.score == 75.0 and first.weight == 1.0, "Painel oficial abre a lista")
	f.first = "Renomeado"
	w.week = 26
	var later := Rankings._p4p_parts(w, f, f.rating, 1)
	_check(later.opening == 37.5 and later.weight == 0.5, "Nome editado preserva a posição inicial")
	for i in 3:
		f.history.append({"week": i + 2, "tier": 2, "opp": 400 + i, "method": "DEC", "res": "V"})
	var current := Rankings._p4p_parts(w, f, f.rating, 1)
	_check(current.opening == 0.0 and current.results > 0.0, "Terceira luta encerra a influência inicial")


func _list_checks(w: GameWorld) -> void:
	for sex: String in ["m", "f"]:
		var list := Rankings.p4p(w, sex)
		var site := Combate.p4p(w, sex == "f")
		_check(list.size() == 15 and site.size() == list.size(), "Top 15 completo " + sex)
		var last := INF
		for i in site.size():
			var f: Fighter = site[i]
			_check(list[i] == f.id and f.sex == sex, "Mesmo P4P no Combate e na liga " + sex)
			var parts := Rankings.p4p_details(w, f)
			var total := float(parts.standing + parts.results + parts.streak + parts.titles + parts.idle + parts.opening)
			_check(is_equal_approx(total, parts.score) and total <= last, "Ordem pelos componentes publicados " + sex)
			last = total


func _shot(label: String) -> void:
	if not capture:
		return
	for frame in 480:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_check(img.save_png(out_dir.path_join(label + ".png")) == OK, "Captura " + label)


func _ready() -> void:
	if GameManager.any_save():
		push_error("Reserve um perfil vazio para este teste.")
		get_tree().quit(1)
		return
	capture = "--capture" in OS.get_cmdline_user_args()
	if not capture:
		Portraits.process_mode = Node.PROCESS_MODE_DISABLED
	_sport_checks()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(4)
	await UIManager.screens_ready()
	var w := _fixture("empresario")
	if w == null:
		get_tree().quit(1)
		return
	Tutorial.skip(w)
	GameManager.use_slot(3)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _frames(4)
	_list_checks(w)
	UIManager.push("rankings", {"div": "M70"})
	await _frames(6)
	_fit("Ranking da categoria")
	if await _tap("Critérios"):
		await _shot("criterios")
		await _tap("Fechar")
	if await _pick("Peso por peso"):
		_fit("Peso por peso")
		await _shot("peso-por-peso")
		if await _tap("Ver pontos"):
			await _shot("pontos")
			await _tap_prefix("#2 ")
			await _tap("Fechar")
		await _pick("Feminino")
		_fit("Peso por peso feminino")
		await _shot("feminino")
	UIManager.close_all_modals()
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(3)
	main.queue_free()
	await _frames(3)
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	print("Classificação e fim de luta · %d verificações · %d falhas" % [checks, fails])
	get_tree().quit(1 if fails else 0)


## 3.92: no celular a categoria e o sexo ficam na folha aberta pelo nome da categoria.
func _pick(text: String) -> bool:
	var picker := UIManager.current().find_child("DivisionPicker", true, false) as Button
	if picker != null:
		picker.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	var ok: bool = await _tap(text)
	UIManager.close_all_modals()
	await get_tree().process_frame
	await get_tree().process_frame
	return ok
