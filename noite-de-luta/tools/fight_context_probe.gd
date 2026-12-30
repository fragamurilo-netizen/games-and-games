extends SceneTree
## Regressões causais: mesmas identidades/sementes, alterando só a condição sob teste.

var failures := 0
var world := GameWorld.new()
var fa: Fighter
var fb: Fighter

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha: ", label)

func engine(seed_value: int = 41) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var e := FightEngine.new()
	e.setup(fa, fb, 3, false, rng)
	e.mods = [{}, {}]
	return e

func _initialize() -> void:
	world.rng.seed = 116
	fa = FighterGenerator.make(world, "M70", 70.0)
	fb = FighterGenerator.make(world, "M70", 70.0)
	_skills()
	_context()
	_contact_and_control()
	_effort_and_defense()
	_feints()
	_submission_fatigue()
	_sustained_grip()
	_panel()
	_presentation()
	_styles_and_transitions()
	_grip_and_patterns()
	_journey()
	_movement()
	print("Sonda contextual: ", failures, " falhas")
	quit(int(failures > 0))

func _skills() -> void:
	var saved := fa.attrs.duplicate()
	for key: String in Fighter.ATTRS:
		fa.attrs[key] = 70.0
	fa.attrs.velocidade = 90.0
	fa.attrs.clinch = 50.0
	var e := engine()
	e.begin_round()
	e.tell_mods = [{}, {}]
	e._base = [{}, {}]
	e.s[0].st = 1.0
	for key: String in FightSkills.KEYS:
		var score := FightSkills.rating(fa, key)
		check(is_equal_approx(score, e._skill(0, key)), "motor em repouso e ficha concordam em " + key)
	check(is_equal_approx(e._skill(0, "entrada") - e._skill(0, "emenda"), 10.0), "entrada rápida, segunda tentativa mais fraca")
	check(FightSkills.mix(30, 99, 99) == 38.0 and FightSkills.mix(90, 10, 10) == 82.0, "limite dos fundamentos de apoio")
	var jab := e._skill(0, "jab")
	e.s[0].legs = 0.95
	check(e._skill(0, "jab") < jab and e._at(0, "maos") == 70.0, "dano nas pernas afeta a distância mesmo com as mãos intactas")
	var entry := e._skill(0, "entrada")
	e.s[0].st = 0.35
	check(e._skill(0, "entrada") < entry, "queda perde eficiência com cansaço")
	fa.attrs = saved


func _contact_and_control() -> void:
	var e := engine()
	e.begin_round()
	var solid := e._contact_quality(0, 0.4, 0.05, true)
	var graze := e._contact_quality(0, 0.4, 0.39, true)
	check(solid > graze, "margem separa raspão de contato limpo")
	e.s[0]["legs"] = 0.9
	check(e._contact_quality(0, 0.4, 0.05, true) < solid, "base machucada reduz transferência")
	e._enter_clinch(1)
	e.cage = true
	e._beat("clinch", 1)
	check(e.beats.back().get("control") == 1 and e.beats.back().get("grip") == "grade", "dono da pegada na grade")
	for pos: String in ["montada", "costas", "lateral"]:
		e.pos = "chao"
		e.top = 0
		for k in 48:
			e.gpos = pos
			e._get_up(1)
			check(e.pos == "chao" and e.gpos in [pos, "meia", "lateral"], "recuperação antes de levantar da posição " + pos)
	for k: String in FightEngine.STRIKES:
		check(FightStage2D.STRIKE.has(k) and FightStage2D.CONTACT.has(k) and FightEngine.STRIKE_NAMES.has(k), "golpe completo " + k)
		var available := false
		for pool: Dictionary in FightEngine.POOL:
			available = available or pool.has(k)
		check(available, "golpe disponível na luta " + k)


func _effort_and_defense() -> void:
	var e := engine()
	var fresh := e._rate(0)
	e._spend(0, 0.03)
	var burst := float(e.s[0]["effort"])
	check(burst > 0.0 and e._rate(0) < fresh, "sequência intensa cobra fôlego")
	var st := float(e.s[0]["st"])
	e._recover_effort(0, 6.0)
	var free := float(e.s[0]["effort"])
	check(free < burst and e.s[0]["st"] == st, "respirar preserva o desgaste acumulado")
	e.pos = "chao"
	e.top = 1
	e.s[0]["effort"] = burst
	e._recover_effort(0, 6.0)
	check(float(e.s[0]["effort"]) > free, "recuperação mais lenta por baixo")
	e.pos = "solto"
	check(e._read_line(0, "head") == 0.0, "guarda inicialmente neutra")
	check(e._read_line(0, "head") < 0.0, "guarda aprende a linha repetida")
	check(e._read_line(0, "body") > 0.0, "variar a linha surpreende")
	e.dist = 0
	e.cage = true
	check(e._defense_for(0, "jab", "head", 0.0) != "back", "grade impede recuo")
	e.cage = false
	check(e._defense_for(0, "jab", "head", 0.0) == "back", "recuo no espaço livre")
	e.between_rounds()
	check(e.s[0]["effort"] == 0.0 and e._read_line(0, "body") == 0.0, "intervalo recupera fôlego e reinicia leitura")

func _context() -> void:
	var e := engine()
	var fresh := e._rate(0)
	var move := e._at(0, "movimentacao")
	var cardio := e._at(0, "cardio")
	e.s[0]["st"] = 0.2
	check(e._rate(0) < fresh * 0.8, "fadiga reduz ritmo efetivo")
	e.s[0]["st"] = 1.0
	e.s[0]["legs"] = 1.0
	check(e._at(0, "movimentacao") < move - 15, "perna castigada reduz mobilidade")
	e.s[0]["body"] = 1.0
	check(e._at(0, "cardio") < cardio - 10, "corpo castigado reduz cardio")
	e.s[0]["legs"] = 0.0
	e.s[0]["rock"] = 0.6
	e.plans[0]["distancia"] = 2
	check(e._wanted_distance(0) == 0, "abalado busca distância")
	e.s[0]["legs"] = 1.0
	check(e._wanted_distance(0) == 2, "abalado sem perna busca amarrar")
	var kicks := [0, 0]
	for damaged in 2:
		e = engine()
		e.s[0]["legs"] = float(damaged)
		for _k in 1000:
			if e._pick_strike(0, 0).begins_with("chute"):
				kicks[damaged] += 1
	check(kicks[1] < kicks[0], "seleção de golpes respeita a perna ferida")
	print("Chutes em 1000 escolhas, íntegro/ferido: ", kicks)
	var body_hits := [0, 0]
	for target in 2:
		e = engine()
		e.plans[0]["alvo"] = 0 if target == 0 else 2
		for _k in 1000:
			if FightEngine.STRIKES[e._pick_strike(0, 0)]["zone"] == "body":
				body_hits[target] += 1
	check(body_hits[1] > body_hits[0], "plano de alvo muda a seleção")
	# A defesa identificada no motor chega à reação do palco.
	e = engine()
	e.begin_round()
	var defended := false
	for _k in 40:
		if not e._strike(0, 0, false, "jab"):
			var b: Dictionary = e.beats.back()
			if b.get("type", "") == "golpe":
				var stage := FightStage2D.new()
				stage.setup(world, fa, fb)
				check(b.has("def") and stage._defense(b, stage.rigs[1]) == b.get("def"), "motor e animação usam a mesma defesa")
				stage.free()
				defended = true
				break
	check(defended, "amostra encontrou defesa")

func _feints() -> void:
	var opened := [0, 0]
	for reader in 2:
		for k in 200:
			var e := engine(2000 + k)
			e.mods = [{"qi": 35.0 if reader == 0 else -35.0}, {}]
			e.plans[1]["contra"] = 0
			e.begin_round()
			e._feint(0)
			var beat: Dictionary = e.beats.back()
			check(beat["type"] == "finta", "finta cria ação própria")
			if e.s[1]["opening"] > 0.0:
				opened[reader] += 1
				e._strike(0, 0, false, "jab")
				check(e.s[1]["opening"] == 0.0, "abertura vale só o primeiro golpe")
	check(opened[0] > opened[1], "leitura do adversário muda sucesso da finta")
	print("Fintas com leitura alta/baixa em 200 sementes: ", opened)

func _submission_fatigue() -> void:
	# Defensor idêntico e já cansado; só o fôlego de quem tenta finalizar muda.
	var locks := [0, 0]
	var taps := [0, 0]
	for tired in 2:
		for k in 1200:
			var e := engine(16000 + k)
			e.begin_round()
			e.pos = "chao"
			e.top = 0
			e.gpos = "costas"
			e.s[0]["st"] = 1.0 if tired == 0 else 0.15
			e.s[1]["st"] = 0.25
			e._sub_attempt(0, "mata_leao")
			while e._submission != null and e.round_live:
				e.step_round()
			locks[tired] += int(e.s[0]["total"]["sub_lock"])
			if e.finished:
				taps[tired] += 1
	check(locks[0] > locks[1] and taps[0] > taps[1], "atacante cansado sustenta menos finalizações contra o mesmo defensor")
	print("Encaixes/finalizações em 1200 tentativas, descansado/exausto: ", locks, " / ", taps)


func _sustained_grip() -> void:
	# Mesmo encaixe, mesma resposta e mesmo fôlego. Só o antebraço muda.
	var taps := [0, 0]
	for tired in 2:
		for k in 400:
			var e := engine(47000 + k)
			e.begin_round()
			e.pos = "chao"
			e.top = 0
			e.gpos = "costas"
			e._grip_load[0] = 0.15 if tired == 0 else 0.88
			var hold := FightEngine.Submission.new()
			hold.attacker = 0
			hold.sid = "mata_leao"
			hold.next = 1
			hold.count = 2
			hold.hazard = 0.39
			hold.response = "apertar"
			e._submission = hold
			e.step_round()
			taps[tired] += int(e.finished)
	check(taps[0] > taps[1], "a pegada perde força com a sobrecarga do antebraço")
	print("Finalizações no último ajuste em 400 encaixes, antebraço descansado/sobrecarregado: ", taps)


func _panel() -> void:
	var before := world.rng.state
	var panel := FightJudges.panel(91)
	check(world.rng.state == before and panel == FightJudges.panel(91), "painel não consome RNG de carreira")
	var ids := {}
	for j: Dictionary in panel:
		ids[j["id"]] = true
	check(ids.size() == 3, "três juízes distintos")
	var e := engine()
	var b := Bout.new()
	b.result = e.run_all()
	b.status = "feita"
	var restored := Bout.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	check(restored.result["judges"] == b.result["judges"], "IDs e perfis persistem pelo JSON")
	check(FightHud.judge_names(restored) == e.judges.map(func(j: Dictionary): return j["name"]), "cartões mostram quem julgou")
	var old := Bout.new()
	check(FightHud.judge_names(old).size() == 3, "fallback de resultado antigo")
	# Reuso do motor não acrescenta cartões ou juízes da luta anterior.
	var r := RandomNumberGenerator.new()
	r.seed = 41
	e.setup(fa, fb, 3, false, r)
	check(e.cards == [[], [], []] and e.judges.size() == 3 and e.round_no == 0, "reuso limpa a luta")
	# Domínio sem ameaça não vira 10–8; finalização profunda supera volume inefetivo.
	var red := e._blank_stats()
	var blue := e._blank_stats()
	red["sig_att"] = 80
	red["ctrl"] = 220.0
	blue["sub_lock"] = 2
	e.round_stats.append([red, blue])
	e._score_round()
	check(e.cards.all(func(c: Array): return c.back() == [9, 10]), "grappling efetivo precede volume e controle")

func _presentation() -> void:
	var expected := {}
	for mode in 3:
		AppSettings.injuries = mode
		var e := engine(76)
		var result := e.run_all()
		if mode == 0:
			expected = result
		else:
			check(expected == result, "preferência de ferimentos não altera luta")
	AppSettings.injuries = 0
	var stage := FightStage2D.new()
	var before := world.rng.state
	stage.setup(world, fa, fb)
	check(world.rng.state == before, "staff e arena não consomem RNG de carreira")
	var ev := FightEvent.new()
	ev.tier = 0
	stage.set_event(world, ev)
	check(stage.production == 0, "produção regional")
	ev.tier = 2
	stage.set_event(world, ev)
	check(stage.production == 2, "produção da liga")
	var hit := {"r": 1, "t": 1.0, "type": "golpe", "side": 0, "pos": "solto", "g": "", "top": -1, "cage": false,
		"dist": 1, "k": "jab_passo", "z": "head", "hit": true, "dmg": 0.4}
	stage._start(hit)
	check(stage._stat[0]["a"] == 0, "placar não antecipa o contato")
	stage._settle_strike()
	stage._settle_strike()
	check(stage._stat[0]["g"] == 1 and stage._stat[0]["a"] == 1, "pular registra o golpe ativo só uma vez")
	var miss := hit.duplicate()
	miss["hit"] = false
	stage._apply_state(miss, true)
	check(stage._live_value(stage._stat[0], "pct") == "50%", "precisão inclui tentativa pulada")
	var athlete: Rig2D = stage.rigs[0]
	athlete.gasp = 0.77
	var frame := stage._frame(1.0 / 30)
	athlete.gasp = 0.0
	stage._apply_frame(frame)
	check(is_equal_approx(athlete.gasp, 0.77), "respiração preservada no replay")
	# Trinta segundos de gravação não podem manter trinta segundos de dicionários.
	for k in 900:
		stage._record(1.0 / 30)
	check(stage._hist.size() <= 160 and stage._history_seconds < 4.24, "replay com memória limitada")
	stage.announce(false)
	check(stage._ann_on, "anúncio pode esperar a interrupção na fila")
	var medical := {"r": 1, "t": 300.0, "type": "fim", "side": 0, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1, "m": "TKO", "medical": true}
	stage._start(medical)
	check(stage._method == "medical" and stage._slowmo <= 0.0, "interrupção médica sem queda de nocaute")
	stage._end_t = 4.0
	stage._tick_announce(0.1)
	check(stage._ann >= 0.0, "anúncio médico não se perde na fila")
	stage.free()

func _styles_and_transitions() -> void:
	var actions := {}
	var guards := {}
	for style: String in ["boxe", "muay_thai", "wrestling", "bjj", "judo", "karate"]:
		fa.base = style
		fa.base2 = ""
		var rig := Rig2D.from_fighter(world, fa, 1.0)
		guards[rig.guard] = true
		for k in 12:
			var e := engine(500 + k)
			e.run_all()
			for beat: Dictionary in e.beats:
				actions[beat["type"]] = int(actions.get(beat["type"], 0)) + 1
	# Cenários de guarda específicos: o plano sugerido pode preferir levantar em toda a amostra.
	for k in 40:
		var e := engine(9000 + k)
		e.begin_round()
		e.pos = "chao"
		e.top = 0
		e.gpos = "guarda" if k % 2 == 0 else "montada"
		e._sweep(1) if k % 2 == 0 else e._recover(1)
		for beat: Dictionary in e.beats:
			actions[beat["type"]] = int(actions.get(beat["type"], 0)) + 1
	check(guards.size() == 6, "seis bases visuais distintas")
	for action: String in ["finta", "golpe", "queda", "clinch", "passa", "raspa", "repoe", "levanta", "fin"]:
		check(actions.has(action), "fluxo completo: " + action)
	print("Ações observadas: ", actions)


func _grip_and_patterns() -> void:
	var e := engine(2341)
	e.begin_round()
	e._enter_clinch(0)
	e.cage = true
	e._tick_clinch(3.0)
	check(e._grip_load[1] > e._grip_load[0] and e._grip_load[0] > 0.0, "apoio na grade alivia a pegada")
	e._beat("clinch", 0)
	var shown: Array = e.beats.back()["grip_load"]
	e.pos = "solto"
	e.dist = 0
	e._recover_effort(1, 1.0)
	check(e._grip_load[1] < shown[1], "recuperação sem alterar o lance gravado")
	e._patterns[1]["troca"] = 2.0
	var before := float(e._grip_load[0])
	e.between_rounds()
	check(e._grip_load[0] < before and e._patterns[1]["troca"] > 0.0 and e._patterns[1]["troca"] < 2.0,
		"intervalo recupera a pegada e preserva parte da leitura")
	check(e.anticipated_sequence(0) == "troca" and e.anticipated_sequence(1).is_empty(),
		"leitura do córner pertence ao lado que repetiu a combinação")
	var repertoire := {}
	fa.base2 = ""
	fa.gift = ""
	for base: String in Styles.bases():
		fa.base = base
		var combos: Array = Styles.profile(fa)["combos"]
		check(not combos.is_empty(), base + " sem repertório")
		for c: Dictionary in combos:
			check(c.parts.size() == c.s.size() and c.range_mask > 0, base + " sem distância ou etapas")
			for step: Array in c.parts:
				check(FightEngine.STRIKES.has(step[0]), base + " golpe desconhecido " + step[0])
				repertoire[step[0]] = true
			if c.elbows:
				e.prof[0] = {"combos":[c]}
				e.dist = int(c.get("d", [0])[0])
				e.rules = {"elbows":false}
				for trial in 20:
					check(e._school_combo(0, 5).is_empty(), base + " cotovelo proibido")
	for k: String in ["jab_recuo", "direto_passo", "gancho_longo", "cruzado_corpo", "overhand_frente",
			"chute_lateral_passo", "chute_redondo_frente", "chute_baixo_recuo", "joelhada_diagonal", "cotovelada_volta"]:
		check(repertoire.has(k), "técnica ausente das sequências " + k)


func _journey() -> void:
	var w := GameWorld.new()
	w.rng.seed = 7723
	w.week = 79
	var team := Team.new()
	team.id = 7
	team.city = "Tóquio"
	team.nation = "JPN"
	team.balance = 5000.0
	w.user_team_id = team.id
	w.teams[team.id] = team
	var a := FighterGenerator.make(w, "M70", 70.0)
	a.team_id = team.id
	w.fighters[a.id] = a
	var card := FightEvent.new()
	card.id = 33
	card.week = 80
	card.city = "Cidade do México"
	card.nation = "MEX"
	w.events[card.id] = card
	var b := Bout.new()
	b.id = 101
	b.event_id = card.id
	b.week = card.week
	b.a = a.id
	b.b = a.id + 1
	w.bouts[b.id] = b
	a.bout_id = b.id
	a.camp = Camp.blank(b, 73)
	var normal := FightJourney.forecast(w, a, b)
	check(normal.shift == 9.0 and normal.elevation == 2240 and normal.can_adapt, "menor diferença de fuso, sede e origem da equipe")
	check(FightJourney.zone_gap("", "?", card) == 0.0, "sem penalizar origem desconhecida")
	a.camp.early = true
	b.short_notice = a.id
	var substitute := FightJourney.forecast(w, a, b)
	check(not substitute.early and substitute.mods.cardio < normal.mods.cardio and Camp.weekly_cost(w, a) == 0.0, "substituto sem reserva")
	b.short_notice = -1
	var price := FightJourney.price(w, a)
	w.week -= 3
	check(Camp.weekly_cost(w, a) == 0.0 and Camp.remaining_cost(w, a) == price, "reserva não multiplica pelas semanas")
	w.week += 3
	check(Camp.weekly_cost(w, a) == price and price > 0, "cotação inclui hospedagem")
	Camp.week(w, a, team)
	check(team.balance == 5000.0 - price and Camp.weekly_cost(w, a) == 0.0, "viagem paga uma só vez")
	w.week = b.week
	var adapted := FightJourney.forecast(w, a, b)
	check(adapted.early and adapted.mods.cardio > normal.mods.cardio and adapted.mods.altitude < normal.mods.altitude, "reduz fuso e altitude na pesagem")
	check(not FightJourney.summary(adapted).is_empty(), "resumo do corner")
	w.week -= 1
	team.balance = 0.0
	a.camp.erase("arrived")
	Camp.week(w, a, team)
	w.week += 1
	check(not FightJourney.forecast(w, a, b).early and team.balance == 0.0, "sem saldo, sem viagem nem dívida")
	a.camp.place = "altitude"
	check(FightJourney.forecast(w, a, b).city == team.city, "troca após o último treino não vale")
	a.history = [{"week": 52, "round": 5, "time": 300}, {"week": 74, "round": 3, "time": 90}, {"week": 77, "round": 1, "time": 30, "method": "KO", "res": "D"}, {"week": 80}]
	var load := FightJourney.recent(a, b.week)
	check(load.count == 2 and is_equal_approx(load.minutes, 12.0) and load.load > 12.0, "tempo efetivo e recuperação em 26 semanas")
	var rival := FightEvent.new()
	rival.id = 44
	rival.city = card.city
	rival.week = card.week
	rival.bouts = [1]
	w.events[rival.id] = rival
	var overlap := Venue.competition(w, card, card.city)
	rival.week += 1
	check(overlap > Venue.competition(w, card, card.city) and Venue.competition(w, card, card.city) > 0.0, "disputa por bilheteria")
	rival.week += 1
	check(Venue.competition(w, card, card.city) == 0.0, "eventos separados")


func _movement() -> void:
	var e := engine()
	e.begin_round()
	var speed := e._at(0, "velocidade")
	e._rust[0] = 1.0
	check(e._at(0, "velocidade") < speed, "retorno sem ritmo")
	e.t = 235.0
	check(e._at(0, "velocidade") == speed, "ritmo recuperado")
	e._base[0]["movimentacao"] = 15.0
	e._base[1]["movimentacao"] = 99.0
	e.movement = "cortar"
	e.space = 0.85
	e.lane = 0.11
	e._lane_goal = -0.85
	e._next_pivot = e.t + 8.0
	e._footwork(2.0)
	check(e.lane < 0.0 and e.angle_edge < 0.0 and e.space < 0.6 and e.s[1].total.escapes == 1, "saída lateral vence o corte")
	e._footwork(2.5)
	check(e.s[0].total.pressure == 2.5 and e.s[1].total.escapes == 1, "segundos sob pressão e saída sem duplicar")
	var stats: Array = Bout._pack_stats(e.s[0].total)
	for n in [13, 16, 18]:
		var fields := stats.slice(0, n)
		check(fields.size() == n and Bout._pack_stats(Bout._unpack_stats(fields)) == fields, "estatísticas do save, %d campos" % n)
