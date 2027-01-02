extends SceneTree
## As viradas da carreira de atleta, sem tela: mudar de peso, sair da luta, corte e volta, revanche, despedida, o que
## vem depois, voltar a lutar e passar a vida para um aluno.
## godot --headless --path . --script res://tools/viradas_probe.gd -- --mundo=arq [--semente=3]
var bad := 0
var w: GameWorld
var f: Fighter
var Mode: GDScript
var Turns: GDScript
var Story: GDScript
var People: GDScript


func check(ok: bool, what: String) -> bool:
	print(("ok    " if ok else "FALHA ") + what)
	bad += int(not ok)
	return ok


func _initialize() -> void:
	_run.call_deferred()


## Conversas novas desde a última vez; responde a tudo com a opção `i`.
func talks(i := 0) -> void:
	for fio: Dictionary in Story.threads(w).duplicate():
		if int(fio.get("ask", -1)) < 0:
			continue
		var p: Dictionary = People.by_id(w, int(fio.get("quem", fio.p)))
		var rows: Array = Story.options(w, f, p)
		if i < rows.size():
			print("    ", fio.id, " · ", p.get("name"), ": ", rows[i].t)
			Story.answer(w, f, p, i)


func weeks(n: int, until := Callable()) -> void:
	for i in n:
		if until.is_valid() and until.call():
			return
		Career.advance_week(w, true)


func _run() -> void:
	await process_frame
	Mode = load("res://scripts/systems/athlete_career.gd")
	Turns = load("res://scripts/systems/athlete_turns.gd")
	Story = load("res://scripts/systems/athlete_story.gd")
	People = load("res://scripts/systems/athlete_people.gd")
	var seed_v := 3
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--semente="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--mundo="):
			path = a.get_slice("=", 1)
	if path != "" and FileAccess.file_exists(path):
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
	else:
		w = Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	w.teams.erase(w.user_team_id)
	w.user_team_id = -1
	w.role = "atleta"
	for c: Fighter in w.fighters.values():
		if c.bout_id < 0 and c.injury.is_empty() and Mode.eligible(c) and c.team_id >= 0 and Promotions.on_roster(w, c) and c.fights() >= 8 and w.age_of(c) in [28, 29, 30, 31, 32] and WeightPlan.neighbor(c, 1) != "" and w.rank_of(c) != 0:
			f = c
			break
	if not check(f != null and Mode.begin(w, f), "Carreira com %s, %s" % [f.display_name(), f.record_text()]):
		quit(1)
		return
	weeks(1)
	# --- Peso
	f.vida.erase("cats")
	for c: Dictionary in Turns.classes(w, f):
		print("  ", c.div, " corte ", snappedf(c.cut, 0.001), " entra ", c.enter, " campeão ", c.champ.display_name() if c.champ != null else "-", " ", Turns.move_block(w, f, c.div))
	if f.bout_id >= 0:
		Turns.pull_out(w, f, "corpo")
	var up := WeightPlan.neighbor(f, 1)
	var kg := f.natural_kg
	check(Turns.move(w, f, up, true) == "" and f.division == up, "Subiu para %s" % up)
	check(Turns.move_block(w, f, WeightPlan.neighbor(f, -1)) != "", "Não troca de novo em seguida")
	talks()
	weeks(13)
	check(f.natural_kg > kg, "Ganhou massa: %.1f para %.1f" % [kg, f.natural_kg])
	# --- Sair da luta
	var book := func() -> bool:
		for o: Dictionary in Mode.offers(w, f):
			if f.bout_id < 0:
				Mode.book(w, o)
		talks()
		return f.bout_id >= 0
	weeks(30, book)
	if check(f.bout_id >= 0, "Luta marcada"):
		var foe := w.fighter(w.bout(f.bout_id).other(f.id))
		var resp := f.popularity
		check(Turns.pull_out(w, f, "cabeca") == "" and f.bout_id < 0, "Saiu da luta com %s, calor %.0f" % [foe.display_name(), Rivalry.heat(w, f, foe)])
		talks()
		# --- Revanche
		Turns.want(w, foe.id)
		var got := [false]
		weeks(24, func() -> bool:
			got[0] = Mode.offers(w, f).any(func(o: Dictionary) -> bool: return bool(o.get("revanche", false)))
			return got[0])
		print("  revanche procurada: ", "apareceu" if got[0] else "não apareceu em 24 semanas", " ", resp)
	# --- Corte
	if f.bout_id >= 0:
		Turns.pull_out(w, f, "corpo")
	Promotions.release(w, f, "dispensa")
	weeks(1)
	check(Turns.state(w).has("corte"), "Cortado: faltam %s" % [Turns.way_back(w, f)])
	talks()
	weeks(6)
	talks()
	f.history.append({"week": w.week, "res": "V", "tier": 1, "opp": -1, "bout": -1})
	f.history.append({"week": w.week, "res": "V", "tier": 1, "opp": -1, "bout": -1})
	check(Turns.way_back(w, f)[0] == 0, "Duas vitórias fora bastam")
	f.history.pop_back()
	f.history.pop_back()
	f.promo.erase("ex")
	Promotions.sign_up(w, f, "ranking", 4)
	weeks(1)
	check(Turns.state(w).has("volta") or not Promotions.on_roster(w, f), "De volta ao elenco")
	talks()
	# --- Despedida
	check(Turns.knock(w, f) and not f.retired, "A dúvida fica com ele")
	Turns.announce(w, f)
	f.rest_until = mini(f.rest_until, w.week)
	weeks(40, book)
	if check(f.bout_id >= 0, "Última luta marcada"):
		var b := w.bout(f.bout_id)
		weeks(1)
		print("  bolsa da despedida: ", b.purse_of(f.id))
		weeks(30, func() -> bool:
			talks()
			return b.week <= w.week or f.bout_id < 0)
		if f.bout_id == b.id:
			Career.weigh_in(w, b)
			Career.simulate(w, b)
		check(Turns.due(w, f) or b.status != "feita", "Falta tirar as luvas: %s" % b.status)
	if f.bout_id < 0:
		Turns.stop(w, f)
	check(f.retired, "Parou: %s" % [Turns.state(w).get("fim", {})])
	weeks(2)
	check(f.retired and Mode.selected(w) == f, "O mundo segue com ele parado")
	# --- Depois
	w.user_team().balance = 80000.0
	Turns.choose(w, f, "academia")
	check(f.vida.has("casa_dele"), "Abriu a %s" % f.vida.get("gym", "-"))
	print("  voltar agora: ", Turns.back_block(w, f))
	weeks(12)
	if Turns.back_block(w, f) == "":
		check(Turns.come_back(w, f) == "" and not f.retired, "Voltou a lutar")
		weeks(1)
		Turns.stop(w, f)
		Turns.choose(w, f, "academia")
	else:
		print("  sem volta: ", Turns.back_block(w, f))
	var rows: Array = Turns.heirs(w, f)
	print("  herdeiros: ", rows.map(func(o: Fighter) -> String: return "%s %d %s %s" % [o.display_name(), w.age_of(o), o.division, o.record_text()]))
	if check(rows.size() > 0, "Tem quem siga"):
		var old := f
		check(Turns.pass_on(w, old, rows[0]), "Passou a vida para %s" % rows[0].display_name())
		f = Mode.selected(w)
		check(f == rows[0] and not w.athlete.legado.is_empty(), "Nova carreira, legado: %s" % [w.athlete.legado])
		check(String(People.one(w, "tecnico").name) == old.display_name(), "O ex-lutador está no canto")
		weeks(6)
		check(String(People.one(w, "tecnico").name) == old.display_name(), "Seis semanas depois ele continua lá")
		var copy := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
		check(Mode.selected(copy) != null and copy.athlete.has("legado"), "O save guarda o legado")
	print("RESULTADO ", "ok" if bad == 0 else "FALHOU")
	quit(1 if bad > 0 else 0)
