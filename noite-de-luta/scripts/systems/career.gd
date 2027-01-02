class_name Career
extends RefCounted
const CompetitionWatch := preload("res://scripts/systems/competition_watch.gd")
const Archive := preload("res://scripts/systems/bout_recording.gd")
const Journal := preload("res://scripts/systems/card_journal.gd")
const Commitments := preload("res://scripts/systems/rival_commitments.gd")
const Impact := preload("res://scripts/systems/career_impact.gd")
const Report := preload("res://scripts/systems/post_fight_report.gd")
const House := preload("res://scripts/systems/house_money.gd")
## O relógio da carreira. Uma semana por vez: as lutas do sábado (as da equipe do jogador são
## jogadas na tela de luta antes de a semana fechar), pesagem, bolsas, ranking, treino,
## finanças, propostas novas e o calendário andando.

const ScaleDesk = preload("res://scripts/systems/scale_desk.gd")

const START_FUNDS := [100000.0, 250000.0, 500000.0]
## Despesas da academia por semana: o fixo (aluguel, luz), por aluno (material, professores de
## turma) e por lutador da equipe (o dia a dia do camp). Lutador de nível alto custa mais:
## sparring melhor, especialistas, viagens (`PER_LEVEL` por ponto de nível acima de 50).
## Aluguel e contas da casa: um piso mais um tanto por ponto de reputação (casa famosa mora em
## endereço melhor). No fundo do poço a conta encolhe, e a academia enxuta consegue respirar.
const RENT := 700.0
const RENT_REP := 25.0
const PER_FIGHTER := 150.0
const PER_LEVEL := 20.0
const PER_STUDENT := 8.0
## Mensalidade de um aluno, por semana. É o que paga a conta de uma academia de verdade: a
## equipe de luta dá nome à casa, e o nome enche o tatame.
const FEE := 36.0
## Juros por semana sobre o caixa negativo, e a dívida a partir da qual os salários atrasam.
const DEBT_RATE := 0.004
const DEBT_BASE := 80000.0
const DEBT_PER_REP := 2500.0


static func new_career(team_name: String, short: String, nation: String, city: String, c1: Color, c2: Color, funds: float, seed_v: int) -> GameWorld:
	var w := WorldGenerator.generate(seed_v)
	var t := Team.new()
	t.id = w.new_id()
	t.name = team_name
	t.short = short if short != "" else WorldGenerator.short_of(team_name)
	t.nation = nation
	t.city = city
	t.color1 = c1
	t.color2 = c2
	t.reputation = 15.0
	t.balance = funds
	t.is_user = true
	w.teams[t.id] = t
	w.user_team_id = t.id
	t.ledger.append({"week": 0, "label": "Caixa inicial", "value": funds})
	Development.seed_local_scene(w)
	w.add_news("equipe", "Nasce a %s, em %s. Hora de montar a equipe." % [t.name, city if city != "" else DataDB.nation_name(nation)], [], true)
	Tutorial.start(w, true)
	Season.ensure(w)
	History.post_briefing(w)
	WorldGenerator.stage = 6
	open_houses(w)
	return w


## No Mundo real as outras organizações já nascem com elenco, contratos e cinturões: a carreira abre
## com os campeões do ONE, da PFL, do KSW e das demais à vista (3.65.0).
static func open_houses(w: GameWorld) -> void:
	if Houses.active(w):
		Leagues.ensure(w)
		Houses.ensure(w)


## Lutas do jogador nesta semana que ainda não foram feitas: as da equipe (empresário) ou as da
## noite da organização (presidente).
static func pending_user_bouts(w: GameWorld) -> Array:
	if w.is_president():
		return Org.pending_bouts(w)
	var out: Array = []
	for f: Fighter in w.user_fighters():
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada" and b.week == w.week and not out.has(b):
			out.append(b)
	return out


# --- Pesagem ------------------------------------------------------------------------------

## Pesagem (uma vez por luta; o resultado fica guardado na luta). Corte grande cobra fôlego e
## queixo; quem passa do limite perde 20% da bolsa para o adversário.
static func weigh_in(w: GameWorld, b: Bout) -> Dictionary:
	if not b.weigh.is_empty():
		return b.weigh
	Promotions.fit_rounds(w, b)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, "pesagem"])
	var rules := Promotions.rules_for_bout(w, b)
	var limit := WeightPlan.scale_limit(b, rules)
	var res := {"kg": [], "night_kg": [], "first_kg": [], "limit": limit, "strict": WeightPlan.strict_limit(b, rules), "missed": [], "mods": [{}, {}], "cut": [], "camp": [], "journey": []}
	# 1.68: rivalidade quente entra no octógono (mais ousadia, menos sangue-frio; ver FightEngine).
	var hg := Rivalry.heat(w, w.fighter(b.a), w.fighter(b.b))
	if hg >= 20.0:
		res["grudge"] = snappedf(hg / 100.0, 0.01)
	# Regras da organização: pesagem na véspera, no mesmo dia (o corte cobra mais na luta) ou com
	# teste de hidratação (corte grande reprova).
	var wrule := String(rules.get("weigh", "vespera"))
	res["schedule"] = wrule
	if b.title or b.interim:
		res["title_at_scale"] = true
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		var team := w.team(f.team_id)
		var nutri := team.staff_quality("nutri") if team != null else 30.0
		# Corte com a dieta de agora (ver WeightPlan).
		var cut := WeightPlan.cut(f, limit)
		res["cut"].append(cut)
		# Cerca de 3% erram o peso (no MMA real, perto de uma luta por card); corte grande, nutricionista
		# fraco e pouca cabeça pesam.
		var o := w.fighter(b.b if i == 0 else b.a)
		# Camp com foco no peso: a dieta começou cedo.
		var relief := Camp.cut_relief(w, f, b)
		var miss_p := clampf((0.03 + (cut - 0.08) * 0.6 - (nutri - 50.0) / 2000.0 - (f.a("qi") - 50.0) / 3000.0) * Persona.weight_k(f) * (1.0 - relief * 0.9) * Facilities.cut_k(team) * WeightPlan.miss_k(f), 0.002, 0.4)
		if wrule == "hidratacao" and cut > 0.08:
			miss_p = clampf(miss_p * 2.0 + (cut - 0.08) * 1.5, 0.002, 0.6)
		var walk := maxf(1.0, WeightPlan.walk_kg(f))
		var kg := minf(walk, limit) - r.randf_range(0.0, 0.4)
		var margin := walk - limit
		if r.randf() < miss_p * smoothstep(0.0, 1.2, margin) and margin >= 0.1:
			kg = limit + minf(margin, r.randf_range(0.3, 2.4))
		kg = snappedf(kg, 0.1)
		# Modo Atleta: a balança sai do peso que ele trouxe do camp e do corte que fez na semana.
		var lived: Dictionary = load("res://scripts/systems/athlete_camp.gd").scale(w, f, b, limit, wrule) if w.role == "atleta" and w.is_user_fighter(f) else {}
		if not lived.is_empty():
			kg = float(lived.kg)
		var report := WeightPlan.recheck(w, b, f, wrule, kg, limit, nutri, relief)
		res["first_kg"].append(kg)
		kg = float(report.kg)
		if kg > limit + 0.001:
			res["missed"].append(f.id)
		res["kg"].append(kg)
		res["night_kg"].append(WeightPlan.night_kg(kg, walk, wrule, nutri / 100.0) - float(report.loss))
		# Corte pesado: fôlego e queixo cobram na luta.
		var harsh := maxf(0.0, cut - 0.1) * (1.0 - nutri / 200.0) * (1.0 - relief) * Facilities.cut_k(team) * WeightPlan.harsh_k(f)
		if wrule == "mesmo_dia":
			harsh = maxf(0.0, cut - 0.06) * 1.6 * (1.0 - nutri / 200.0) * (1.0 - relief)
		elif wrule == "hidratacao":
			harsh *= 0.4
		if not lived.is_empty():
			harsh = float(lived.harsh)
		var m := {}
		harsh += float(report.strain)
		if harsh > 0.0:
			m["cardio"] = -harsh * 90.0
			m["queixo"] = -harsh * 40.0
		# Pequeno demais para a categoria: o tamanho do outro pesa.
		var sm := {} if b.division == "M120" else WeightPlan.size_mods(f, minf(limit, WeightPlan.limit_of(b.division)))
		for k0: String in sm:
			m[k0] = float(m.get(k0, 0.0)) + float(sm[k0])
		# Condição física abaixo de 100%.
		var cond := (100.0 - f.condition) / 100.0
		if cond > 0.0:
			m["cardio"] = float(m.get("cardio", 0.0)) - cond * 22.0
			m["queixo"] = float(m.get("queixo", 0.0)) - cond * 10.0
		# Personalidade na noite grande (frio cresce, nervoso trava, guerreiro aguenta).
		var pm := Persona.fight_mods(f, b.title or b.main_event)
		# Psicólogo do esporte amortece o nervosismo da noite grande.
		var psy := Crew.psych(w, f)
		for k: String in pm:
			var v := float(pm[k])
			if v < 0.0 and psy > 0.0:
				v *= 1.0 - psy / 160.0
			m[k] = float(m.get(k, 0.0)) + v
		# Camp (o que ele treinou para esta luta) e moral.
		var cm := Camp.mods(w, f, o, b)
		for k: String in cm:
			m[k] = float(m.get(k, 0.0)) + float(cm[k])
		var mm := Morale.fight_mods(f)
		for k: String in mm:
			m[k] = float(m.get(k, 0.0)) + float(mm[k])
		# A fase da carreira: quem está voando, quem perdeu o rumo, quem não tem mais o queixo.
		var phase := Fase.fight_mods(f)
		for k: String in phase:
			m[k] = float(m.get(k, 0.0)) + float(phase[k])
		res["camp"].append({"pts": snappedf(Camp.points(w, f, b), 0.1), "focus": Camp.focus_of(w, f, b), "spar": Camp.has_own(w, f, b) and Camp.has_sparring(f)})
		var route := FightJourney.forecast(w, f, b)
		for key: String in route.mods:
			m[key] = float(m.get(key, 0.0)) + float(route.mods[key])
		res["journey"].append(route)
		res["mods"][i] = m
	if res.kg == res.first_kg:
		res.erase("first_kg")
	b.weigh = res
	if not w.is_president() and b.status == "marcada" and b.week == w.week:
		WeightPlan.belt_on_scale(w, b)
	SemanaLuta.balanca(w, b, res)
	return res


# --- Lutas --------------------------------------------------------------------------------

static func engine_for(w: GameWorld, b: Bout, narrate: bool) -> FightEngine:
	Promotions.fit_rounds(w, b)
	var mods := fight_mods(w, b)
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, "luta"])
	e.setup(w.fighter(b.a), w.fighter(b.b), b.rounds, b.title, r, {"narrate": narrate, "capture": true, "diagnostics": narrate,
		"timeline": narrate or b.title or b.interim or b.main_event or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)), "mods": mods, "ko": float(DataDB.division(b.division).get("ko", 1.0)),
		# A marca vem do calendário salvo. Trocar nomes ou o modo de
		# exibição não muda o motor de uma carreira em andamento.
		"adjustments": Promotions.expanded(w),
		"rules": Promotions.rules_for_bout(w, b), "night_kg": b.weigh.get("night_kg", []), "grudge": float(b.weigh.get("grudge", 0.0)),
		"corner": corner_of(w, b),
		"vitrine": w.event(b.event_id) != null and w.event(b.event_id).kind == "dwcs" and Promotions.expanded(w),
		"missed": (b.weigh.get("missed", []) as Array).map(func(id: Variant) -> int: return 0 if int(id) == b.a else 1)})
	# Cada córner chega com o plano do seu técnico, que lê as tendências do outro conforme a
	# qualidade dele (FightTells). O plano que o jogador monta entra por cima (set_plan).
	for i in 2:
		e.set_plan(i, FightTells.coach_plan(w, e.f[i], e.f[1 - i], b))
	return e


## Os dois córneres desta luta (ver FightCorner): quanto cada um rende no intervalo.
static func corner_of(w: GameWorld, b: Bout) -> Array:
	return [b.a, b.b].map(func(id: int) -> Dictionary: return FightEngine.Corner.quality(w.team(w.fighter(id).team_id)))


## Pesagem, camp e moral (guardados na pesagem) mais o que a coletiva deixou (Press): o que cada
## lado leva para a luta além dos atributos.
static func fight_mods(w: GameWorld, b: Bout) -> Array:
	var wi := weigh_in(w, b)
	var mods: Array = []
	var pm := Press.fight_mods(w, b)
	var promo := SemanaLuta.mods(w, b)
	var rust := Ritmo.mods(w, b)
	var mem := Memoria.mods(w, b)
	for i in 2:
		var m: Dictionary = ((wi.get("mods", [{}, {}]) as Array)[i] as Dictionary).duplicate()
		for k: String in promo[i]:
			m[k] = float(m.get(k, 0.0)) + float(promo[i][k])
		for k: String in rust[i]:
			m[k] = float(m.get(k, 0.0)) + float(rust[i][k])
		for k: String in mem[i]:
			m[k] = float(m.get(k, 0.0)) + float(mem[i][k])
		for k: String in pm[i]:
			m[k] = float(m.get(k, 0.0)) + float(pm[i][k])
		var interview := ScaleDesk.fight_adjustment(b, b.a if i == 0 else b.b)
		for k: String in interview:
			m[k] = float(m.get(k, 0.0)) + float(interview[k])
		mods.append(m)
	return mods


## O que decide uma luta além dos lutadores e do sorteio dela (fixo por luta): o que cada lado leva
## (`fight_mods`) e o plano que o técnico de cada um monta. Serve para conferir se uma luta corrida
## antes ainda vale.
static func fight_inputs(w: GameWorld, b: Bout) -> Array:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	return [fight_mods(w, b), FightTells.coach_plan(w, fa, fb, b), FightTells.coach_plan(w, fb, fa, b), corner_of(w, b)]


static func simulate(w: GameWorld, b: Bout) -> void:
	if b == null or b.status != "marcada":
		return
	var e := engine_for(w, b, false)
	var res := e.run_all()
	resolve(w, b, res, e)


## Aplica o resultado: cartel, histórico, bolsas, ranking, cinturão, lesões e notícias.
static func resolve(w: GameWorld, b: Bout, res: Dictionary, e: FightEngine) -> void:
	# O retorno ao card não reaplica um resultado encerrado.
	if b == null or b.status != "marcada":
		return
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var side := int(res.get("winner", -1))
	var winner_id := -1 if side < 0 else (b.a if side == 0 else b.b)
	var method := String(res.get("method", "DEC"))
	if w.is_president():
		Org.lock_sales(w, w.event(b.event_id))
	b.result = res.duplicate(true)
	b.result["winner_id"] = winner_id
	b.status = "feita"
	if e != null and e.reel != null:
		b.reel = e.reel.pack()
	# Luta jogada: o que o rival aprendeu de quem jogou vira fita para o próximo adversário estudar.
	if e != null:
		for i in 2:
			if e.minds[i] != null and not e.minds[i].off:
				var tape: Dictionary = e.minds[i].tape()
				if not tape.is_empty():
					e.f[1 - i].vida["fita"] = tape
	# Luta da equipe do jogador: o porquê do resultado, do lado dele (ver FightReading).
	if e != null and not w.is_president():
		var my_side := 0 if w.is_user_fighter(fa) else (1 if w.is_user_fighter(fb) else -1)
		if my_side >= 0:
			var why := FightReading.explain(e, my_side)
			if not why.is_empty():
				b.result["why"] = why
	var ev := w.event(b.event_id)
	# Preserva também a luta pulada. Não guardar décadas de laudos de toda a base regional.
	var my_card := w.is_president() and ev != null and ev.tier == 2
	b.home_reel = my_card or w.is_user_fighter(fa) or w.is_user_fighter(fb)
	if e != null and (e.narrate or b.home_reel or b.title or b.lg == "vfl:f"):
		Archive.capture(w, b, e)
	var before_rank := Impact.capture(w,b) if Impact.applies(w,ev,b) else []
	var before_report := Report.start(w, b, ev, not before_rank.is_empty())
	var defense_before := Impact.next_defense(w,b.division) if my_card and not b.title and not b.interim else {}
	var featured := b.title or b.interim or b.main_event or b.home_reel
	if e != null and not e.round_damage.is_empty() and (e.narrate or featured):
		b.result["damage"] = e.round_damage
	# Números de cada round, como na ficha do UFCStats (a tela da luta mostra round a round). Só nas
	# lutas que alguém vai rever: não guardar décadas de números de toda a base regional.
	if e != null and featured and not e.round_stats.is_empty():
		b.result["rstats"] = compact_rounds(e.round_stats)
	if e != null and not e.timeline.is_empty():
		b.result["timeline"] = e.timeline
	var champ_before := int(w.champions.get(b.division, -1))
	var ra := Rankings.rank_at(w, fa, b.division)
	var rb := Rankings.rank_at(w, fb, b.division)
	var wide := Rankings.wide_decision(b)
	# Lugar no card e rivalidade como estavam antes da luta.
	var slot := Card.slot(w, ev, b)
	var heat_before := Rivalry.heat(w, fa, fb)
	var dethroned := false
	if b.title and winner_id >= 0 and champ_before >= 0 and champ_before != winner_id and b.has(champ_before):
		var old := w.fighter(champ_before)
		dethroned = old != null and old.title_defenses >= 1
	# Como cada um chegou à primeira luta dentro do jogo (amarra as lutas de antes: PastFights).
	for pf: Fighter in [fa, fb]:
		if pf.history.is_empty() and pf.pre_week < -900 and pf.last_fight_week > -900:
			pf.pre_week = pf.last_fight_week
			pf.pre_streak = pf.streak
	# Para o site Combate: posição no ranking e vantagem de rating de antes da luta.
	b.result["ra"] = ra
	b.result["rb"] = rb
	b.result["edge"] = snappedf(fa.rating - fb.rating, 1.0)
	Rankings.apply_result(w, b)
	var bill := RealOrgs.title_of(w, ev) if ev != null and ev.tier == 2 and ev.name.begins_with("UFC ") else ""
	for i in 2:
		var f := fa if i == 0 else fb
		var o := fb if i == 0 else fa
		var won := winner_id == f.id
		var res_code := "SR" if method == "SR" else ("E" if winner_id < 0 else ("V" if won else "D"))
		var rec := f.record
		if res_code == "SR":
			rec["nc"] = int(rec.get("nc", 0)) + 1
		elif res_code == "E":
			rec["d"] = int(rec["d"]) + 1
		elif won:
			rec["w"] = int(rec["w"]) + 1
			var k := "ko_w" if method in ["KO", "TKO"] else ("sub_w" if method == "FIN" else "dec_w")
			rec[k] = int(rec[k]) + 1
		else:
			rec["l"] = int(rec["l"]) + 1
			var k2 := "ko_l" if method in ["KO", "TKO"] else ("sub_l" if method == "FIN" else "dec_l")
			rec[k2] = int(rec[k2]) + 1
			# Derrota atrasa os desafios para cima (LEATHER).
			f.challenge_lock = w.week + 8
		f.history.append({"week": w.week, "opp": o.id, "opp_rank": rb if i == 0 else ra, "opp_name": o.display_name(), "res": res_code, "method": method,
			"detail": String(res.get("detail", "")), "round": int(res.get("round", b.rounds)), "time": float(res.get("time", 300.0)),
			"event": ev.name if ev != null else "", "title": b.title, "tier": ev.tier if ev != null else 0, "bout": b.id,
			"pf": Evolution.fight_score(e, i, won, method)})
		if bill != "" and bill != ev.name:
			(f.history.back() as Dictionary)["bill"] = bill
		if wide:
			(f.history.back() as Dictionary)["wide"] = true
		if dethroned:
			(f.history.back() as Dictionary)["dethroned"] = true
		# 3.48: defesa do cinturão (o livro de recordes conta as defesas seguidas por aqui).
		if b.title and won and champ_before == f.id:
			(f.history.back() as Dictionary)["defense"] = true
		if b.interim:
			(f.history.back() as Dictionary)["interim"] = true
		if b.bmf:
			(f.history.back() as Dictionary)["bmf"] = true
		# 3.31: a categoria da luta, para separar a disputa numa categoria vizinha das lutas na dele.
		(f.history.back() as Dictionary)["div"] = b.division
		f.last_fight_week = w.week
		f.bout_id = -1
		if f.contract.has("fights"):
			f.contract["fights"] = int(f.contract["fights"]) - 1
		# Fama: ganhar (e ganhar bonito) dá nome; perder tira um pouco.
		var tier := ev.tier if ev != null else 0
		if won:
			# Quem luta no alto do card (e em TV de alcance maior) fica famoso mais rápido.
			var seen := Card.fame_k(slot) * (TVDeal.fame_k(w) if tier == 2 else 1.0)
			# Quanto mais perto do teto do ranking, mais difícil crescer (ver Fame).
			Fame.add(w, f, (1.5 + tier * 1.5 + (2.0 if method != "DEC" else 0.0) + (8.0 if b.title else (4.0 if b.interim else 0.0))) * Persona.fame_k(f, method != "DEC") * seen)
			# Quem ainda não tem apelido pode ganhar um da torcida pelo jeito de vencer.
			Apelido.after_win(w, f, method)
		elif res_code == "D":
			# Derrota de nome grande pesa mais do que derrota de desconhecido.
			f.popularity = maxf(1.0, f.popularity - (1.0 + f.popularity * 0.035))
		var st: Dictionary = e.s[i] if e != null else {}
		Health.after_fight(w, f, b, st, res_code, method, int(res.get("round", b.rounds)), float(res.get("time", 300.0)))
		AttrModel.after_fight(w, f, o, st, e.s[1 - i] if e != null else {}, res_code, method, int(res.get("round", b.rounds)))
		Repute.after_fight(w, f, o, b, res_code, method)
		WeightPlan.after_fight(w, f)
		var tot: Dictionary = st.get("total", {})
		var grappled := float(tot.get("ctrl", 0.0)) + float(e.s[1 - i]["total"].get("ctrl", 0.0) if e != null else 0.0) > 120.0
		FighterGenerator.battle_marks(f, w.rng, float(st.get("cut", 0.0)), res_code == "D" and method in ["KO", "TKO"], grappled)
		Morale.after_fight(w, f, b, res_code, method, champ_before, ra if i == 0 else rb, rb if i == 0 else ra)
		Fase.after_fight(w, f, o, b, res_code, method, champ_before, ra if i == 0 else rb, rb if i == 0 else ra)
		if (b.weigh.get("missed", []) as Array).has(f.id):
			Morale.bump(w, f, -4.0, "Não bateu o peso")
		# Rival: ganhar vale mais, perder dói mais. Nome grande nas preliminares fica contrariado.
		if heat_before >= Rivalry.NAMED and res_code in ["V", "D"]:
			Morale.bump(w, f, 3.0 if won else -3.0, "Venceu o rival" if won else "Perdeu para o rival")
		var r_me := ra if i == 0 else rb
		if slot == "prelim" and tier == 2 and r_me >= 0 and r_me <= 10:
			Morale.bump(w, f, -3.0, "Lutou nas preliminares")
		f.camp = {}
	if b.result.has("damage"):
		b.result["medical"] = [fa.suspension, fb.suspension]
	Press.after_fight(w, b, winner_id, method)
	ScaleDesk.close(w, b, winner_id, method)
	_pay(w, b, winner_id)
	_reputation(w, b, winner_id, ra, rb)
	_news(w, b, winner_id, method, champ_before, ra, rb, bill)
	Rivalry.after_fight(w, b, winner_id, champ_before, ra, rb)
	Vida.after_fight(w, b, winner_id, champ_before)
	# Exame antidoping dos dois (pode anular o resultado e devolver o cinturão).
	var ev_t := w.event(b.event_id)
	Doping.after_fight(w, b, ev_t.tier if ev_t != null else 0)
	# Contratos: cinturão continental, Contender Series, substituto e a sequência no UFC.
	Promotions.after_fight(w, b, winner_id)
	Leagues.after_fight(w, b, winner_id)
	Legacy.on_bout(w, b, e)
	CareerStats.on_bout(w, b, res, e)
	CareerStats.check_marks(w, fa, b)
	CareerStats.check_marks(w, fb, b)
	Season.on_bout(w, b, winner_id, method, ra, rb, champ_before)
	if w.is_user_fighter(fa) or w.is_user_fighter(fb):
		Achievements.check(w)
	if not before_rank.is_empty():
		b.result["career_impact"] = {"before":before_rank,"after":Impact.capture(w,b)}
		if my_card and not b.title and not b.interim:
			var current := Impact.next_defense(w,b.division)
			var older := int(defense_before.get("candidate",-1))
			var newer := int(current.get("candidate",-1))
			if older != newer:
				b.result["career_impact"]["defense"] = [older,newer]
		if bool(b.result.get("overturned",false)) or String(b.result.get("method","")) in ["NC","SR"]:
			Journal.write(w,ev,b,"anulada","Resultado revisto pela comissão; não é uma vitória no ranking.")
	# Luta feita: os ajustes da noite não servem mais (só quem errou o peso fica guardado).
	b.weigh.erase("mods")
	b.weigh.erase("camp")
	b.weigh.erase("journey")
	Report.complete(w, b, before_report)
	Commitments.on_result(w,b)
	Memoria.depois(w, b, winner_id, method)
	if not w.played_this_week.has(b.id):
		w.played_this_week.append(b.id)
	# A noite do Contender Series fecha com a última luta do jogador nela: as outras correm e os contratos saem todos juntos.
	if ev != null and ev.kind == "dwcs" and (w.is_user_fighter(fa) or w.is_user_fighter(fb)):
		ContenderSeries.close(w, ev)


static func _pay(w: GameWorld, b: Bout, winner_id: int) -> void:
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		var p := b.purse_of(fid)
		var total := float(p["show"]) + (float(p["win"]) if winner_id == fid else 0.0)
		# Pontos de pay-per-view do campeão e da estrela da luta principal (Fortuna).
		var ppv := Fortuna.ppv_bonus(w, b, fid)
		if ppv > 0.0:
			b.result["ppv_" + str(fid)] = ppv
			total += ppv
		# Uma única bolsa é transferida. Dois erros viram peso combinado sem multa.
		var other := b.other(fid)
		total += WeightPlan.fine(b, other) - WeightPlan.fine(b, fid)
		var team := w.team(f.team_id)
		Fortuna.earn(w, f, total * (1.0 - (float(f.contract.get("cut", 0.2)) if team != null else 0.0)))
		Pedidos.after_fight(w, f, total)
		if team != null:
			var cut := float(f.contract.get("cut", 0.2))
			var label := "%s vs %s" % [f.short_name(), w.fighter(other).short_name()]
			team.add_money(w.week, label, total * cut)
			if team.is_user:
				Season.bump(w, "purse", total * cut)
				if winner_id == fid:
					Business.on_win(w, f)
				if w.role == "atleta":
					preload("res://scripts/systems/athlete_money.gd").on_bout(w, b, f)
				else:
					House.on_bout(w, b, f, winner_id == fid)


static func _reputation(w: GameWorld, b: Bout, winner_id: int, ra: int, rb: int) -> void:
	var ev := w.event(b.event_id)
	var tier := ev.tier if ev != null else 0
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		var team := w.team(f.team_id)
		if team == null:
			continue
		var r_opp := rb if fid == b.a else ra
		var gain := 0.0
		if winner_id == fid:
			gain = 0.6 + tier * 0.9 + (1.5 if r_opp >= 0 and r_opp <= 15 else 0.0) + (5.0 if b.title else 0.0)
		elif winner_id >= 0:
			gain = -0.4 - tier * 0.3
		# Equipe grande ganha pouco com vitória pequena.
		gain *= 1.2 - team.reputation / 120.0
		team.reputation = clampf(team.reputation + gain, 1.0, 100.0)


static func _news(w: GameWorld, b: Bout, winner_id: int, method: String, champ_before: int, ra: int, rb: int, bill := "") -> void:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ev := w.event(b.event_id)
	var event_name := bill if bill != "" else (ev.name if ev != null else "")
	var mine := w.is_user_fighter(fa) or w.is_user_fighter(fb)
	var detail := String(b.result.get("detail", ""))
	var how := "%s no %dº round" % [detail, int(b.result.get("round", 1))] if method != "DEC" and method != "EMP" else detail
	how = I18n.t(how)
	if method == "SR":
		if mine or b.title or b.main_event:
			w.add_news("resultado", "%s vs %s termina sem resultado %s: %s." % [fa.display_name(), fb.display_name(), Pauta.at(event_name), detail.trim_prefix("sem resultado (").trim_suffix(")")], [fa.id, fb.id], mine or b.title)
		return
	if winner_id < 0:
		if mine or b.title:
			w.add_news("resultado", "%s e %s empatam %s." % [fa.display_name(), fb.display_name(), Pauta.at(event_name)], [fa.id, fb.id], b.title)
		return
	var wf := w.fighter(winner_id)
	var lf := w.fighter(b.other(winner_id))
	if b.title and b.title_for >= 0 and b.title_for != winner_id:
		w.add_news("cinturao", "%s vence %s por %s, mas o cinturão dos %s segue vago: %s não bateu o peso." % [wf.display_name(), lf.display_name(), how, Matchmaker.division_name(b.division, true), "ela" if wf.is_female() else "ele"], [wf.id, lf.id], true)
		return
	var more := Pauta.wire(w, b, wf, lf)
	if b.title:
		if champ_before == winner_id:
			w.add_news("cinturao", Pauta.say([I18n.t("%s defende o cinturão dos %s: vence %s por %s.") % [wf.display_name(), Matchmaker.division_name(b.division, true), lf.display_name(), how], more]), [wf.id, lf.id], true)
		else:
			w.add_news("cinturao", Pauta.say(["%s! %s vence %s por %s e leva o cinturão dos %s." % ["Nova campeã" if wf.is_female() else "Novo campeão", wf.display_name(), lf.display_name(), how, Matchmaker.division_name(b.division, true)], more]), [wf.id, lf.id], true)
		return
	var rw := ra if winner_id == b.a else rb
	var rl := rb if winner_id == b.a else ra
	var upset := rl >= 1 and (rw < 0 or rw - rl >= 8)
	if mine:
		w.add_news("resultado", Pauta.say(["%s vence %s por %s %s." % [wf.display_name(), lf.display_name(), how, Pauta.at(event_name)], more]), [wf.id, lf.id], true)
	elif upset and rl <= 15:
		w.add_news("resultado", Pauta.say(["Zebra %s: %s (%s) derruba %s (#%d) por %s." % [Pauta.at(event_name), wf.display_name(), "sem ranking" if rw < 0 else "#%d" % rw, lf.display_name(), rl, how], more]), [wf.id, lf.id])
	elif ev != null and ev.tier == 2 and b.main_event:
		w.add_news("resultado", Pauta.say(["Na luta principal %s, %s vence %s por %s." % ["d" + Pauta.at(event_name).substr(1) if I18n.is_pt() else Pauta.at(event_name), wf.display_name(), lf.display_name(), how], more]), [wf.id, lf.id])


## Quem quer saber de cada noite assim que ela fecha (WeekTrip). A conta corre em outra thread: o aviso vai para a principal com os
## valores já copiados, [[luta, vencedor, método, round], ...].
static var on_night := Callable()


static func _tell_night(w: GameWorld, ev: FightEvent) -> void:
	var rows: Array = []
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.status == "feita":
			rows.append([b.id, b.winner(), String(b.result.get("method", "")), int(b.result.get("round", 0))])
	on_night.call_deferred(ev.id, rows)


static func cancel_bout(w: GameWorld, b: Bout, reason: String, out_id: int = -1) -> void:
	if b == null or b.status != "marcada":
		return
	var had_belt := b.title or b.interim
	var prior_a := b.a
	var prior_b := b.b
	# Quem sai de uma luta do UFC que importa vira notícia (a da equipe do jogador já sai abaixo).
	var ev0 := w.event(b.event_id)
	var fa0 := w.fighter(b.a)
	var fb0 := w.fighter(b.b)
	var gone0 := w.fighter(out_id)
	if gone0 != null:
		Memoria.desistiu(w, b, out_id)
	if ev0 != null and ev0.tier == 2 and gone0 != null and fa0 != null and fb0 != null and not w.is_user_fighter(fa0) and not w.is_user_fighter(fb0) \
			and (b.main_event or b.title or w.rank_of(fa0) >= 0 or w.rank_of(fb0) >= 0):
		var stay0 := fb0 if gone0.id == fa0.id else fa0
		w.add_news("baixa", "%s está fora do %s: %s. %s espera um substituto." % [gone0.display_name(), ev0.name, reason.replace(gone0.display_name() + " ", ""), stay0.display_name()], [gone0.id, stay0.id], b.title or b.main_event)
	# Luta do UFC a poucas semanas: a organização tenta um substituto antes de cancelar.
	if out_id >= 0:
		var gone := w.fighter(out_id)
		if gone != null and gone.bout_id == b.id:
			gone.bout_id = -1
		if Promotions.replace(w, b, out_id):
			var newcomer := b.a if b.a != prior_a and b.a != prior_b else b.b
			Combate.withdrawn(w, b, out_id, prior_b if out_id == prior_a else prior_a, reason, newcomer, had_belt and not (b.title or b.interim))
			Journal.substitution(w,ev0,b,reason,out_id,newcomer,had_belt and not (b.title or b.interim))
			Commitments.on_change(w,b,reason + " O adversário do acordo não é mais o mesmo.")
			return
	b.status = "cancelada"
	var ev := w.event(b.event_id)
	# Sem `out_id`, o motivo ainda diz quem saiu ("Fulano não bateu o peso").
	var left := out_id
	if left < 0:
		left = prior_a if fa0 != null and reason.begins_with(fa0.display_name()) else (prior_b if fb0 != null and reason.begins_with(fb0.display_name()) else -1)
	if left >= 0:
		Combate.withdrawn(w, b, left, prior_b if left == prior_a else prior_a, reason, -1, had_belt)
	Journal.cancelled(w,ev,b,reason)
	Commitments.on_change(w,b,reason.trim_suffix(".") + ".",reason == "decisão da organização" and out_id < 0)
	for inc: Dictionary in w.incidents:
		if int(inc.get("bout",-1)) == b.id and not bool(inc.get("done",false)):
			inc["done"] = true
			inc["outcome"] = "cancelada"
	if ev != null:
		ev.bouts.erase(b.id)
		if b.main_event and Calendar.ufc_calendar(w) and ev.tier == 2 and not (ev.done or ev.closed):
			Card.ensure_main(w, ev)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if f != null and f.bout_id == b.id:
			f.bout_id = -1
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if w.is_user_fighter(fa) or w.is_user_fighter(fb) or b.title:
		w.add_news("equipe", "Luta cancelada: %s vs %s. %s." % [fa.display_name(), fb.display_name(), reason], [fa.id, fb.id], true)


# --- Semana -------------------------------------------------------------------------------

## Medição da virada de semana por parte (tools/perf_probe.gd liga `prof_on`): ms somados em
## `prof` e lutas simuladas por nível em `prof_n`. Desligado, cada marca custa só o teste.
static var prof_on := false
static var prof: Dictionary = {}
static var prof_n: Dictionary = {}


static func _lap(k: String, t: int) -> int:
	if not prof_on:
		return 0
	var now := Time.get_ticks_usec()
	prof[k] = float(prof.get(k, 0.0)) + float(now - t) / 1000.0
	return now


## As lutas da semana que ninguém assiste: monta os motores na ordem (a montagem lê o mundo) e
## corre todos de uma vez no WorkerThreadPool. Devolve {id da luta: [motor já terminado, o que
## entrou nele (`fight_inputs`)]}. Com menos de quatro núcleos (ou `parallel_fights` desligado),
## devolve vazio e cada luta corre na hora, como antes. O resultado do mundo é o mesmo nos dois
## jeitos (a impressão digital confere).
static var parallel_fights := OS.get_processor_count() >= 4
## Lutas já corridas numa thread só nesta sessão. A máquina do GDScript guarda o tipo de cada conta
## sem tipo na primeira vez que ela roda, e duas threads chegando juntas nessa primeira vez podem ler
## o tipo já gravado com a função ainda vazia e derrubar o jogo (sinal 11 visto no CI na 3.49). As
## primeiras lutas de cada sessão correm uma depois da outra e esquentam o motor; só depois a
## semana usa as threads. O resultado é o mesmo nos dois jeitos.
static var _warm_fights := 0
const WARM_FIGHTS := 60


static func _run_week_fights(w: GameWorld, evs: Array, auto: bool) -> Dictionary:
	var out := {}
	if not parallel_fights:
		return out
	var engines: Array = []
	for ev: FightEvent in evs:
		var org_night := w.is_president() and ev.tier == 2
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			var mine := org_night or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))
			if mine and not auto:
				continue
			var e := engine_for(w, b, false)
			out[bid] = [e, fight_inputs(w, b)]
			engines.append(e)
	if engines.size() < 2:
		return {}
	if _warm_fights < WARM_FIGHTS:
		for e: FightEngine in engines:
			e.run_all()
		_warm_fights += engines.size()
		return out
	var job := func(i: int) -> void:
		(engines[i] as FightEngine).run_all()
	var gid := WorkerThreadPool.add_group_task(job, engines.size(), -1, true, "lutas da semana")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	return out


const MarketWatch := preload("res://scripts/systems/athlete_market_read.gd")


## Os números de cada round só com as chaves que a tela da luta usa (FightHud.totals_panel).
const ROUND_KEYS: Array[String] = ["sig_att", "sig_land", "head", "body", "legs", "kd", "td_att", "td", "sub_att", "ctrl", "clean", "glance", "hurt", "pressure", "escapes", "sub_lock", "counters", "linked", "intercepts", "turns", "rides"]


static func compact_rounds(round_stats: Array) -> Array:
	var out: Array = []
	for rs: Array in round_stats:
		var pair: Array = []
		for side in 2:
			var d := {}
			for k: String in ROUND_KEYS:
				# Só o que aconteceu, em inteiro: o save cresce com cada luta guardada e a ficha lê
				# a chave que falta como zero.
				var v := roundi(float((rs[side] as Dictionary).get(k, 0.0)))
				if v != 0:
					d[k] = v
			pair.append(d)
		out.append(pair)
	return out


## Uma previsão de alta pode mudar depois da assinatura. Antes da pesagem
## o presidente ainda pode trocar o atleta. Os demais cards caem pelo fluxo
## normal. Nunca reservar outro nome às cegas se os dois estiverem lesionados.
static func _check_injuries(w: GameWorld) -> void:
	for ev: FightEvent in Calendar.events_in_week(w, w.week):
		for id: int in ev.bouts.duplicate():
			var b := w.bout(id)
			if b == null or b.status != "marcada":
				continue
			for fid: int in [b.a, b.b]:
				var f := w.fighter(fid)
				if f == null or f.injury.is_empty():
					continue
				if w.is_president() and ev.tier == 2 and not ev.closed:
					# Um peso combinado resolve a balança, mas não dá alta médica.
					for incident: Dictionary in FightWeek.pending(w, ev):
						if int(incident.bout) == b.id and incident.kind != "lesao":
							incident.done = true
							incident.outcome = "lesao"
					if not FightWeek.has_incident(w, b.id):
						FightWeek.injury(w, b, f, f.injury.get("name", "Lesão"), "antes da pesagem")
				else:
					cancel_bout(w, b, "%s continua em tratamento" % f.display_name())
				break


## Fecha a semana. As lutas do jogador desta semana já têm de estar feitas (ou são simuladas
## aqui, se `auto` = true).
static func advance_week(w: GameWorld, auto: bool = false) -> void:
	Ritmo.vira(w)
	var watched := MarketWatch.snapshot(w)
	# Também cobre uma partida antiga aberta diretamente na semana da luta.
	_check_injuries(w)
	var t := Time.get_ticks_usec() if prof_on else 0
	if w.is_president():
		# Imprevistos da semana que o presidente não decidiu saem pelo padrão antes das lutas.
		for ev0: FightEvent in Calendar.events_in_week(w, w.week):
			if ev0.tier == 2:
				FightWeek.resolve_default(w, ev0)
		ContenderSeries.resolve_default(w)
		t = _lap("fechar as noites", t)
	var week_evs := Calendar.events_in_week(w, w.week)
	# Pesagem na véspera: a de todas as lutas da semana sai antes da primeira luta. (Antes saía na
	# hora de cada luta, e o camp de quem lutava mais tarde mudava com o resultado do colega de
	# equipe que lutou antes na mesma noite.)
	for ev: FightEvent in week_evs:
		for bid: int in ev.bouts:
			var wb := w.bout(bid)
			if wb == null or wb.status != "marcada":
				continue
			var house := (w.is_president() and ev.tier == 2) or w.is_user_fighter(w.fighter(wb.a)) or w.is_user_fighter(w.fighter(wb.b))
			if auto or not house:
				weigh_in(w, wb)
	# As lutas que o mundo simula sozinho correm ao mesmo tempo (uma por núcleo): o motor de cada uma
	# já está montado e tem sorteio próprio, então o resultado é o mesmo da fila. O que cada luta muda
	# no mundo (cartel, ranking, lesões, notícias) entra depois, na ordem de sempre (`resolve`).
	var ran := _run_week_fights(w, week_evs, auto)
	t = _lap("lutas (motor)", t)
	for ev: FightEvent in week_evs:
		var org_night := w.is_president() and ev.tier == 2
		for bid: int in ev.bouts.duplicate():
			var b := w.bout(bid)
			if b == null or b.status != "marcada":
				continue
			var mine := org_night or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))
			if mine and not auto:
				# Com o córner delegado, o assistente resolve a luta da casa na virada da semana.
				if not org_night and Assistant.on(w, "lutas"):
					Assistant.fight(w, b)
				continue
			var done := false
			if ran.has(bid):
				# A luta já correu com o mundo do começo da semana. Se nada do que entra no motor
				# mudou desde então (pesagem, coletiva, plano dos técnicos), o resultado é o mesmo da
				# fila e vale; se mudou, corre de novo agora.
				var e: FightEngine = ran[bid][0]
				if fight_inputs(w, b) == ran[bid][1]:
					resolve(w, b, e.result, e)
					done = true
				elif prof_on:
					prof_n["luta refeita"] = int(prof_n.get("luta refeita", 0)) + 1
			if not done:
				simulate(w, b)
			if prof_on:
				prof_n["luta nível %d" % ev.tier] = int(prof_n.get("luta nível %d" % ev.tier, 0)) + 1
				t = _lap("lutas nível %d" % ev.tier, t)
		ev.done = true
		if on_night.is_valid():
			_tell_night(w, ev)
		if ev.kind == "dwcs":
			ContenderSeries.close(w, ev, true)
		if org_night:
			FightWeek.resolve_default(w, ev)
		# Presidente que deixou a semana andar sem fechar a noite: os bônus saem pela sugestão.
		if org_night and not ev.closed:
			Org.close_event(w, ev, Org.auto_bonuses(w, ev))
		elif not w.is_president() and ev.tier >= 1:
			_night_bonuses(w, ev)
		t = _lap("fechar as noites", t)
	# Livro de recordes do UFC no Mundo real: bônus da noite e quebras de recorde da semana.
	RecordBook.after_week(w, week_evs)
	_finances(w)
	t = _lap("finanças", t)
	Development.week(w)
	if w.role == "atleta":
		preload("res://scripts/systems/athlete_career.gd").finish_week(w)
	t = _lap("treino e idade", t)
	_contracts(w)
	preload("res://scripts/systems/house_projects.gd").week(w, week_evs)
	t = _lap("contratos", t)
	w.week += 1
	preload("res://scripts/systems/form_watch.gd").publish(w)
	w.played_this_week = []
	# Virada do ano: prêmios, Hall da Fama e o visual de todo mundo.
	var y_now := w.year()
	if int(GameWorld.date_of(w.week - 1)["year"]) < y_now:
		Legacy.year_end(w, y_now - 1)
		Season.year_end(w, y_now - 1)
		Fortuna.year_end(w, y_now - 1)
		if w.role != "atleta":
			RoleSwap.year_end(w, y_now - 1)
		Rival.year_end(w, y_now - 1)
		t = _lap("virada do ano", t)
	Commitments.week(w)
	Rival.week(w)
	Reality.week(w)
	Legacy.ensure_season(w)
	t = _lap("legado", t)
	Promotions.ensure(w)
	Leagues.ensure(w)
	Houses.ensure(w)
	t = _lap("elenco do UFC", t)
	if w.week % 4 == 0:
		Promotions.month(w)
		Leagues.month(w)
		Houses.month(w)
		Fortuna.month(w)
		Social.month(w)
		Development.month(w)
		if w.role != "atleta":
			home_prospects(w)
		StaffMarket.refresh(w)
		Vida.month(w)
		Fase.month(w)
		Signing.cpu_signings(w)
		Signing.cpu_moves(w)
		Scouting.month(w)
		UfcPath.month(w)
		t = _lap("mês (elenco, base, mercado, vida)", t)
	Scouting.week(w)
	t = _lap("olheiros", t)
	Vida.week(w)
	t = _lap("vida", t)
	_vacate_idle_champions(w)
	t = _lap("campeões parados", t)
	# Semana da luta: quem corta peso demais pode parar no hospital (ver WeightPlan).
	WeightPlan.fight_week(w)
	t = _lap("peso", t)
	Doping.week(w)
	t = _lap("doping", t)
	Crew.week(w)
	t = _lap("equipe técnica", t)
	Rankings.rebuild(w)
	# Ranking depois da noite, na luta (para a setinha de quanto cada um subiu ou caiu).
	for ev: FightEvent in week_evs:
		if ev.done:
			Rankings.stamp_event(w, ev)
	t = _lap("ranking", t)
	Rivalry.week(w)
	t = _lap("rivalidades", t)
	Titles.week(w)
	Houses.week(w)
	Bmf.week(w)
	Superfight.week(w)
	t = _lap("cinturões", t)
	TVDeal.week(w)
	t = _lap("TV", t)
	CareerStats.weekly_marks(w)
	t = _lap("marcas de carreira", t)
	if w.week % CareerStats.SAMPLE_WEEKS == 0:
		CareerStats.sample_all(w)
		t = _lap("amostra de carreira", t)
	Calendar.ensure_events(w)
	t = _lap("calendário", t)
	Leagues.book(w)
	t = _lap("ligas rivais", t)
	Matchmaker.book_cpu(w)
	t = _lap("casar lutas (CPU)", t)
	_check_injuries(w)
	if w.is_president():
		Org.delegate_fill(w)
		FightWeek.roll(w)
	else:
		Matchmaker.user_offers(w)
	t = _lap("propostas e card da liga", t)
	_trim(w)
	t = _lap("limpeza", t)
	var ut := w.user_team()
	if ut != null:
		ut.log_week()
	t = _lap("limpeza", t)
	Season.week(w)
	t = _lap("temporada", t)
	Achievements.check(w)
	t = _lap("conquistas", t)
	# Cenário com objetivo: cumpriu, passou do prazo ou segue (Scenarios).
	Scenarios.week(w)
	# Plano de carreira de cada lutador da equipe: cumpriu, venceu ou segue (CareerPlan).
	CareerPlan.week(w)
	t = _lap("cenário", t)
	# Anúncio, redes, bastidores, treino aberto e coletiva das lutas marcadas: cada atleta do seu jeito.
	SemanaLuta.week(w)
	# Quem para por uma temporada avisa, e quem volta vira assunto.
	Ritmo.week(w)
	Memoria.semana(w)
	Publico.semana(w)
	t = _lap("semana da luta", t)
	# O que os atletas postaram na semana (Social).
	Social.week(w)
	t = _lap("redes sociais", t)
	# O que os atletas têm a dizer: pedidos da equipe (ou do elenco) e as queixas do resto do mundo.
	Pedidos.week(w)
	t = _lap("pedidos", t)
	# A edição da semana do site Combate.
	Combate.week(w)
	t = _lap("Combate", t)
	# O assistente toca o que foi delegado, já com a semana nova na mesa.
	if w.role != "atleta":
		Assistant.run(w)
	t = _lap("assistente", t)
	# Decisões vencidas saem pela padrão; quem terminou o descanso avisa que pode marcar luta.
	Decisions.week(w)
	t = _lap("decisões", t)
	Vida.clear_ask(w)
	Health.notify_free(w)
	MarketWatch.notify_changes(w, watched)
	CompetitionWatch.week(w)
	OrgWatch.week(w)
	t = _lap("decisões", t)
	Inbox.scan(w)
	t = _lap("caixa de entrada", t)


## Quanta gente quer treinar na academia: cresce com a reputação (o nome da casa) e com o apoio
## da cidade.
static func student_demand(w: GameWorld) -> int:
	var t := w.user_team()
	if t == null or w.is_president():
		return 0
	var v := Season.value_of(w) if not w.support.is_empty() else 50.0
	return int(clampf(round((60.0 + t.reputation * 2.2 + (v - 50.0) * 0.8) * Facilities.demand_k(t) * Business.price_demand_k(w) * House.demand_k(w)), SOLO * 0.6, 520.0))


## Quantos alunos a casa consegue atender: o dono dá conta de `SOLO` sozinho e cada profissional
## do staff abre mais turmas e serviços (os melhores atendem mais gente).
const SOLO := 45.0

static func student_capacity(w: GameWorld) -> int:
	var t := w.user_team()
	if t == null:
		return 0
	var cap := SOLO + Facilities.student_room(t)
	for s: Dictionary in t.staff:
		if String(s["role"]) != "assistente":
			cap += 25.0 + float(s.get("quality", 50.0)) * 0.4
	return int(round(cap))


## Alunos pagantes: a procura, até onde a casa atende.
static func students(w: GameWorld) -> int:
	return mini(student_demand(w), student_capacity(w))


static func tuition(w: GameWorld) -> float:
	return float(students(w)) * FEE * Facilities.fee_k(w.user_team()) * Business.price_fee_k(w)


## O que os atletas da equipe pagam por semana para treinar aqui (o que cada um topou no contrato).
static func athlete_fees(w: GameWorld) -> float:
	var s := 0.0
	for f: Fighter in w.user_fighters():
		s += float(f.contract.get("fee", 0.0))
	return s


## Patrocínio pessoal de um atleta por semana: cresce com a fama (quem ninguém conhece não tem).
static func sponsor_of(f: Fighter) -> float:
	if not f.is_pro() or f.popularity < 15.0:
		return 0.0
	# Imagem e respeito mexem no patrocínio (ver Repute): querido e respeitado vende mais marca.
	return snappedf(50.0 * pow(f.popularity / 10.0, 1.8) * Repute.sponsor_k(f), 10.0)


## A comissão do empresário sobre os patrocínios de todos os atletas da equipe, por semana.
static func sponsor_commission(w: GameWorld) -> float:
	var s := 0.0
	for f: Fighter in w.user_fighters():
		s += sponsor_of(f) * float(f.contract.get("cut", 0.2))
	return snappedf(s * Facilities.media_k(w.user_team()), 1.0)


## A parte do empresário nas publis dos atletas nas redes (Social.publi), pela mesma comissão.
static func publi_commission(w: GameWorld) -> float:
	var s := 0.0
	for f: Fighter in w.user_fighters():
		s += Social.publi(f) * float(f.contract.get("cut", 0.2))
	return snappedf(s, 1.0)


## Quanto um lutador da equipe custa por semana no dia a dia do camp.
static func fighter_cost(f: Fighter) -> float:
	return PER_FIGHTER + PER_LEVEL * maxf(0.0, float(f.level()) - 50.0)


## Aluguel e despesas da semana (sem os salários do staff).
static func upkeep(w: GameWorld) -> float:
	var camp := 0.0
	for f: Fighter in w.user_fighters():
		camp += fighter_cost(f)
	return rent(w) + PER_STUDENT * float(students(w)) + camp + Facilities.upkeep(w.user_team())


static func rent(w: GameWorld) -> float:
	return snappedf((RENT + RENT_REP * w.user_team().reputation) * House.rent_k(w), 10.0)


## O que a academia ganha ou perde por semana antes das bolsas: mensalidades e patrocínio menos
## despesas e salários.
static func weekly_net(w: GameWorld) -> float:
	var t := w.user_team()
	if t == null:
		return 0.0
	return tuition(w) + athlete_fees(w) + sponsor_commission(w) + publi_commission(w) + Season.sponsor(w) + Business.net(w) - upkeep(w) - t.weekly_wages() - Doping.program_cost(w)


## Dívida a partir da qual o banco aperta: os salários atrasam e o staff começa a sair.
static func debt_limit(w: GameWorld) -> float:
	var t := w.user_team()
	return DEBT_BASE + (t.reputation if t != null else 0.0) * DEBT_PER_REP


static func _finances(w: GameWorld) -> void:
	if w.role == "atleta":
		return
	if w.is_president():
		Org.weekly(w)
		return
	var t := w.user_team()
	if t == null:
		return
	t.add_money(w.week, "Mensalidades dos alunos", tuition(w))
	var af := athlete_fees(w)
	if af > 0.0:
		t.add_money(w.week, "Mensalidades dos atletas", af)
	var sc := sponsor_commission(w)
	if sc > 0.0:
		t.add_money(w.week, "Comissão nos patrocínios dos atletas", sc)
	var pc := publi_commission(w)
	if pc > 0.0:
		t.add_money(w.week, "Comissão nas publis dos atletas", pc)
	t.add_money(w.week, "Aluguel e despesas da academia", -upkeep(w))
	Facilities.week(w)
	var wages := t.weekly_wages()
	if wages > 0.0:
		t.add_money(w.week, "Salários do staff", -wages)
	# Com a cidade do lado, o comércio local ajuda a pagar a conta (ver Season).
	var sp := Season.sponsor(w)
	if sp > 0.0:
		t.add_money(w.week, "Patrocínio do comércio local", sp)
		Season.bump(w, "sponsor", sp)
	# Turmas, loja e patrocínio da academia (ver Business).
	Business.week(w)
	House.week(w)
	_debt(w, t)


## Caixa negativo cobra juros; passando do limite do banco, os salários atrasam e, de quatro em
## quatro semanas, o profissional mais caro do staff vai embora.
static func _debt(w: GameWorld, t: Team) -> void:
	if t.balance >= 0.0:
		return
	var fee := snappedf(-t.balance * DEBT_RATE, 10.0)
	if fee > 0.0:
		t.add_money(w.week, "Juros da dívida", -fee)
	if -t.balance < debt_limit(w) or w.week % 4 != 0:
		return
	if t.staff.is_empty():
		_bailout(w, t)
		return
	var out: Dictionary = t.staff[0]
	for s: Dictionary in t.staff:
		if float(s["wage"]) > float(out["wage"]):
			out = s
	StaffMarket.leave(w, out)
	if String(out["role"]) == "assistente":
		Assistant.log_line(w, "Saiu com os salários atrasados.", -1, "academia")
	w.add_news("equipe", "Salários atrasados: %s deixou a %s. A dívida passou do limite do banco (%s)." % [String(out["name"]), t.name, Fmt.money(debt_limit(w))], [], true)


## Fundo do poço: dívida acima do limite e ninguém mais no staff. Um investidor da cidade
## assume a dívida e a casa recomeça com o caixa mínimo; o nome da academia sai arranhado.
const BAILOUT_CASH := 20000.0

static func _bailout(w: GameWorld, t: Team) -> void:
	var debt := -t.balance
	t.add_money(w.week, "Investidor local assume a dívida", debt + BAILOUT_CASH)
	t.reputation = maxf(minf(t.reputation, 8.0), t.reputation - 2.0)
	w.life["bailout"] = float(w.life.get("bailout", 0.0)) + 1.0
	Season.nudge(w, -2.0, "Academia socorrida por um investidor")
	w.add_news("equipe", "A %s quebrou: um investidor da cidade assumiu a dívida de %s e a academia recomeça com %s em caixa. O nome da casa sai arranhado." % [t.name, Fmt.money(debt), Fmt.money(BAILOUT_CASH)], [], true)


## Fim de contrato: os da CPU renovam quase sempre; os do jogador avisam (renovação no perfil).
## Bônus da noite (Luta da Noite e Performance da Noite) nas noites de circuito e da liga: o atleta
## leva o bônus e o empresário, a comissão dele. Só os da equipe do jogador viram dinheiro aqui.
const NIGHT_BONUS := [0.0, 10000.0, 50000.0]

static func _night_bonuses(w: GameWorld, ev: FightEvent) -> void:
	var t := w.user_team()
	if t == null:
		return
	var bon := Org.auto_bonuses(w, ev)
	var paid: Array = []
	var fb := w.bout(int(bon.get("fotn", -1)))
	if fb != null:
		for fid: int in [fb.a, fb.b]:
			paid.append([fid, "Luta da noite"])
	for fid in bon.get("potn", []):
		paid.append([int(fid), "Performance da noite"])
	var amount: float = NIGHT_BONUS[clampi(ev.tier, 0, 2)]
	for it: Array in paid:
		var f := w.fighter(int(it[0]))
		if f == null or not w.is_user_fighter(f):
			continue
		var com := amount * float(f.contract.get("cut", 0.2))
		t.add_money(w.week, "%s: %s" % [String(it[1]), f.short_name()], com)
		f.popularity = clampf(f.popularity + 2.0, 0.0, 100.0)
		if w.role == "atleta":
			Fortuna.earn(w, f, amount - com)
			w.add_news("equipe", "%s recebe %s por %s." % [f.display_name(), Fmt.money(amount), it[1]], [f.id], true)
			continue
		w.add_news("equipe", "%s leva o bônus de %s em %s: %s, e %s de comissão para a %s." % [f.display_name(), String(it[1]), ev.name, Fmt.money(amount), Fmt.money(com), t.name], [f.id], true)


## Mensal: aluno da casa que pegou gosto e quer competir. Quanto mais gente no tatame, mais
## chance; nasce na cidade da academia e assina com ela fácil ("cria da casa").
static func home_prospects(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null or w.is_president():
		return
	# A turma infantil forma gente; a feminina traz mais mulheres para competir (ver Business).
	var kids := 0.12 if Business.class_open(w, "kids") else 0.0
	if w.rng.randf() >= clampf(float(students(w)) / 260.0 + kids, 0.05, 0.85):
		return
	var fem_k := 0.9 if Business.class_open(w, "fem") else 0.35
	var divs: Array = DataDB.divisions()
	var ws: Array = []
	for d: Dictionary in divs:
		ws.append(float(d.get("count", 60)) * (fem_k if String(d.get("sex", "m")) == "f" else 1.0))
	var div := String((divs[maxi(0, RngUtil.weighted_index(w.rng, ws))] as Dictionary)["id"])
	var f := FighterGenerator.make(w, div, w.rng.randf_range(38.0, 54.0), w.rng.randi_range(18, 23), true, t.nation)
	if t.city != "":
		f.city = t.city
	f.from_gym = t.id
	w.fighters[f.id] = f
	w.add_news("equipe", "Cria da casa: %s, %d anos, treina como aluno na %s e quer competir. Está no mercado." % [f.display_name(), w.age_of(f), t.name], [f.id], true)


static func _contracts(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.retired or f.team_id < 0 or not f.contract.has("fights") or int(f.contract["fights"]) > 0:
			continue
		if w.is_user_fighter(f):
			if not f.contract.has("warned"):
				f.contract["warned"] = true
				w.add_news("equipe", "O contrato de %s acabou. Renove no perfil dele antes que outra academia leve." % f.display_name(), [f.id], true)
			elif w.rng.randf() < 0.12 and f.bout_id < 0:
				Signing.release(w, f, false, "fim_contrato")
				w.add_news("equipe", "Sem renovação, %s deixou a equipe." % f.display_name(), [f.id], true)
		elif w.rng.randf() < 0.75:
			f.contract["fights"] = w.rng.randi_range(3, 6)
		elif f.bout_id < 0:
			Alumni.left(w, f, "fim_contrato")
			f.team_id = -1
			f.contract = {}


static func _vacate_idle_champions(w: GameWorld) -> void:
	for div: String in w.champions:
		var c := w.fighter(int(w.champions[div]))
		if c != null and (c.retired or w.week - c.last_fight_week > 60) and c.bout_id < 0:
			var why := "aposentadoria" if c.retired else "%d semanas sem lutar e sem luta marcada" % (w.week - c.last_fight_week)
			Org.record_vacate(w, div, c, why)
			w.champions[div] = -1
			w.add_news("cinturao", "O cinturão dos %s está vago: %s %s." % [Matchmaker.division_name(div, true), c.display_name(), "se aposentou" if c.retired else "passou %d semanas sem lutar" % (w.week - c.last_fight_week)], [c.id], true)


## Tira do save o que não serve mais: eventos e lutas antigas sem a equipe do jogador.
static func _trim(w: GameWorld) -> void:
	if w.week % 8 != 0:
		return
	# Orçamento para diagnóstico completo. Reconstrução visual, destaques
	# por round, números e cartões sobrevivem à saída da fita detalhada.
	var tapes := []
	for bout: Bout in w.bouts.values():
		if bout.result.has("tape"):
			tapes.append(bout)
	if tapes.size() > 12:
		tapes.sort_custom(func(a: Bout, b: Bout): return a.week < b.week if a.week != b.week else a.id < b.id)
		for j in tapes.size() - 12:
			tapes[j].drop_diagnostics()
	for e: FightEvent in w.events.values():
		if e.week >= w.week - 30:
			continue
		# As noites da liga do presidente ficam inteiras por dois anos.
		if w.is_president() and e.tier == 2 and e.week >= w.week - 104:
			continue
		# Nas noites antigas ficam as lutas da equipe e, por cinco anos, as de cinturão e finais de
		# temporada. O resto do card sai do save, e os aposentados que só apareciam ali também
		# podem sair (ver Legacy).
		var stay: Array = []
		for bid: int in e.bouts:
			var b := w.bout(bid)
			if b == null:
				continue
			var retained: bool = b.title or (b.lg == "vfl:f" and b.status == "feita") or b.result.get("watched", false)
			if not w.is_president() and b.home_reel:
				retained = true
			if w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)) or (retained and e.week >= w.week - 260):
				stay.append(bid)
			else:
				w.bouts.erase(bid)
		if stay.is_empty():
			w.events.erase(e.id)
		else:
			e.bouts = stay
	for b: Bout in w.bouts.values():
		if b.status == "cancelada" and b.week < w.week - 4:
			w.bouts.erase(b.id)
