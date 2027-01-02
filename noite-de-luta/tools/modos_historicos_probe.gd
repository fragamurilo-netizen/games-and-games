extends SceneTree
## Os motores das Lutas históricas, do Reinado e do Grand Prix numa noite só, sem abrir tela.
## Monta as 386 noites, abre lutas no round decisivo e joga reinados e torneios inteiros no automático.
## bash tools/ci_run.sh historicos-motor res://tools/modos_historicos_probe.gd -- [--ficticio] [--so=noites|inicio|reinado|torneio] [--segundos=12]
## Rode com XDG_DATA_HOME descartável.

var _bad := 0
var _seconds := 12.0
var Historic: GDScript
var Roster: GDScript
var Reign: GDScript
var Night: GDScript
var Cup: GDScript
var Show: GDScript


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_bad += 1
		printerr("FALHOU: ", text)


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5)
		elif a.begins_with("--segundos="):
			_seconds = float(a.substr(11))
	AppSettings.world_real = not "--ficticio" in OS.get_cmdline_user_args()
	Historic = load("res://scripts/systems/historic_fights.gd")
	Roster = load("res://scripts/systems/exhibition_roster.gd")
	Reign = load("res://scripts/systems/reign_run.gd")
	Night = load("res://scripts/systems/fight_night.gd")
	Cup = load("res://scripts/systems/cup_run.gd")
	Show = load("res://scripts/systems/exhibition_show.gd")
	await Roster.ensure(self)
	RealWorld.sync(Roster.world())
	if only in ["", "noites"]:
		_nights()
	if only in ["", "inicio"]:
		_late()
	if only in ["", "reinado"]:
		_reigns()
	if only in ["", "torneio"]:
		_cups()
	print("Modos históricos, motor · %d falhas" % _bad)
	quit(1 if _bad > 0 else 0)


# --- As 386 noites -------------------------------------------------------------------------------

func _nights() -> void:
	var rows: Array = Historic.rows()
	_check(rows.size() == (History.doc().lutas as Array).size(), "Toda luta da história tem a sua noite")
	var gap := 0
	for row: Dictionary in rows:
		var w: GameWorld = Historic.night(row, 0)
		var b: Bout = w.bouts.values()[0]
		var pair := [w.fighter(b.a), w.fighter(b.b)]
		for f: Fighter in pair:
			_check(w.age_of(f) >= 18 and w.age_of(f) <= 50, "%s: %s com %d anos" % [row.key, f.display_name(), w.age_of(f)])
			_check(f.display_name().strip_edges() != "", "%s: atleta sem nome" % row.key)
		_check(pair[0].is_female() == pair[1].is_female(), "%s: homem contra mulher" % row.key)
		_check(row.open or pair[0].division == row.div, "%s: categoria trocada" % row.key)
		_check(row.end > 0 and row.end <= int(row.rounds) * 300, "%s: acaba fora da luta" % row.key)
		gap = maxi(gap, absi(pair[0].level() - pair[1].level()))
		for side in 2:
			_check((Historic.goals(row, side) as Array).size() == Historic.GOALS, "%s: três objetivos do lado %d" % [row.key, side])
		if MirrorWorld.active():
			for ref: String in [row.a, row.b]:
				_check(Historic.full_name(ref) != Historic._name(ref), "%s: nome verdadeiro no mundo fictício" % row.key)
	_check(gap <= ceili(Historic.SPREAD) + 1, "Nenhum lado vira castigo (diferença de nível %d)" % gap)
	print("noites: ", rows.size(), ", maior diferença de nível ", gap)


# --- A luta que abre no meio ---------------------------------------------------------------------

func _late() -> void:
	var until := Time.get_ticks_msec() + roundi(_seconds * 1000.0)
	var done := 0
	var right := 0
	for row: Dictionary in Historic.rows().filter(func(r: Dictionary) -> bool: return Historic.late_round(r) >= 3):
		if Time.get_ticks_msec() > until:
			break
		if done % 3 != 0 and not row.behind:
			done += 1
			continue
		var w: GameWorld = Historic.night(row, 0, true, done)
		var b: Bout = w.bouts.values()[0]
		var e: FightEngine = Night.engine(w, b, true)
		var at: int = Historic.late_round(row)
		# A luta para no intervalo anterior. O sino do round decisivo toca já com o jogador.
		_check(e.round_no == at - 1, "%s: abriu depois do round %d, era do %d" % [row.key, e.round_no, at - 1])
		var lead := 0
		for card: Array in e.cards:
			_check(card.size() == at - 1, "%s: cartão com %d rounds" % [row.key, card.size()])
			lead += signi(card.reduce(func(sum: int, r: Array) -> int: return sum + int(r[0]) - int(r[1]), 0))
		if row.behind:
			right += 1 if lead < 0 else 0
			_check(lead < 0, "%s: quem virou precisa chegar atrás nos cartões" % row.key)
		var res := e.run_all()
		_check(res.has("method") and int(res.round) >= at, "%s: a luta termina depois de abrir" % row.key)
		done += 1
	print("lutas abertas no meio: ", done, ", com virada de cartão: ", right)
	_check(done > 0, "Alguma luta abriu no round decisivo")


# --- Reinados no automático ----------------------------------------------------------------------

func _reigns() -> void:
	var until := Time.get_ticks_msec() + roundi(_seconds * 1000.0)
	var held := []
	var n := 0
	while Time.get_ticks_msec() < until:
		var div: String = ["M70", "M77", "F57", "M120", "M61", "M84"][n % 6]
		var champ: Fighter = Roster.champion("ufc", div)
		if champ == null:
			champ = Roster.fighters("ufc", div)[0]
		var run: Variant = Reign.create(champ, "ufc", 400 + n)
		for guard in 40:
			if run.state.over != "":
				break
			_check(not (run.state.offers as Array).is_empty(), "Sempre há desafiante (%s, defesa %d)" % [div, run.state.defs])
			if (run.state.offers as Array).is_empty():
				break
			for offer: Dictionary in run.state.offers:
				_check(int(offer.weeks) > 0 and int(offer.weeks) <= 110, "%s: %d semanas de espera" % [div, offer.weeks])
			var pick := guard % (run.state.offers as Array).size()
			var w: GameWorld = run.card_for(pick)
			var b: Bout = w.bouts.values()[0]
			var e: FightEngine = Night.engine(w, b, false)
			Night.settle(w, b, e, e.run_all())
			var before := int(run.state.defs)
			var kept: bool = run.record(w)
			_check(kept == (int(run.state.defs) > before or run.state.over == ""), "A conta das defesas bate")
		held.append(int(run.state.defs))
		n += 1
	held.sort()
	print("reinados: ", n, ", defesas ", held)
	_check(n > 0, "Algum reinado correu até o fim")


# --- Grand Prix numa noite só --------------------------------------------------------------------

func _cups() -> void:
	var until := Time.get_ticks_msec() + roundi(_seconds * 1000.0)
	var nights := 0
	var swapped := 0
	var through := 0
	var worn := 0
	while Time.get_ticks_msec() < until:
		var div: String = ["M70", "M120", "F57", "M77"][nights % 4]
		var size: int = [8, 4, 16][nights % 3]
		var me: Fighter = Roster.fighters("ufc", div)[3]
		var field: Array = Cup.field("ufc", div, size, me)
		var show: Dictionary = Show.plan("ufc")
		show.rounds = [3, 1, 3, 5][nights % 4]
		var run: Variant = Cup.create("gp", field, me, show, 1000 + nights, true, Cup.reserves("ufc", div, field))
		for guard in 20:
			if run.finished():
				break
			var open: Array = run.state.stages[run.stage()].filter(func(m: Dictionary) -> bool: return not m.has("w"))
			if run.stage() > 0:
				for i: int in [open[0].a, open[0].b]:
					through += 1
					worn += int(Night.wear_of(run.body(i)) > 0.05)
			run.simulate(open[0])
		_check(run.finished(), "A noite termina com um campeão (%s, %d atletas)" % [div, size])
		_check((run.state.swaps as Array).all(func(row: Array) -> bool: return int(row[0]) != int(run.state.me)), "O médico nunca tira o jogador")
		_check((run.state.swaps as Array).size() <= Cup.RESERVES, "Só entram os reservas que existem")
		swapped += (run.state.swaps as Array).size()
		nights += 1
	print("noites de Grand Prix: ", nights, ", reservas que entraram: ", swapped, ", entradas com marca da luta anterior: ", worn, " de ", through)
	_check(nights > 0 and worn > 0, "O dano passa de uma luta para a outra")
