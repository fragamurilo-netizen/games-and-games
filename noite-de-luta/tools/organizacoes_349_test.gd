extends SceneTree
## Regras e cinturões independentes dos rankings do UFC. Para também montar
## uma carreira, acrescente -- --carreira ao executar a sonda.

var failures := 0


func _check(value: bool, note: String) -> void:
	print(("ok " if value else "FALHA ") + note)
	if not value:
		failures += 1


func _fighter(w: GameWorld, code: String) -> Fighter:
	var f := Fighter.new()
	f.id = w.new_id()
	f.first = "Atleta"
	f.last = str(f.id)
	f.vida = {"real": 1, "liga_real": code}
	f.record.w = 9
	f.division = "M70"
	w.fighters[f.id] = f
	return f


func _initialize() -> void:
	var w := GameWorld.new()
	w.event_counters = {"_real": 1, "_pfl8": 1, "_circuitos_reais": 1}
	RealWorld.activate(true)
	var a := _fighter(w, "ksw")
	var b := _fighter(w, "ksw")
	var ev := Calendar._new_event(w, 5, 0, "KSW 125", "Varsóvia", "POL", 9)
	var bout := Bout.new()
	bout.event_id = ev.id
	bout.id = w.new_id()
	bout.week = ev.week
	bout.a = a.id
	bout.b = b.id
	bout.division = a.division
	bout.belt = RealOrgs.regional_belt(w, ev, a, b)
	w.bouts[bout.id] = bout
	ev.bouts = [bout.id]
	_check(bout.belt == "regional/ksw" and Promotions.circuit_name(bout.belt) == "KSW", "título próprio do KSW")
	_check(RealOrgs.regional_belt(w, ev, a, b).is_empty(), "não repete título vago já marcado")
	Promotions.fit_rounds(w, bout)
	_check(bout.rounds == 5, "KSW em cinco rounds")
	RealOrgs.settle_belt(w, bout, a.id)
	_check(RealOrgs.champion(w, "ksw", a.division) == a, "campeão regional")
	bout.weigh = {"missed": [b.id]}
	RealOrgs.settle_belt(w, bout, b.id)
	_check(RealOrgs.champion(w, "ksw", a.division) == a, "desafiante fora do peso não vence o título")
	bout.weigh = {}
	RealOrgs.settle_belt(w, bout, b.id)
	_check(RealOrgs.champion(w, "ksw", a.division) == b and w.champions.is_empty(), "sucessão independente do UFC")
	bout.weigh = {"missed": [b.id]}
	RealOrgs.settle_belt(w, bout, b.id)
	_check(RealOrgs.champion(w, "ksw", a.division) == null, "campeão fora do peso deixa o título vago")
	ev.name = "RIZIN 56"
	Promotions.fit_rounds(w, bout)
	_check(bout.rounds == 3 and Promotions.rules_for_bout(w, bout).judging == "luta", "RIZIN em três rounds e julgamento global")
	ev.name = "DEEP 132"
	bout.weigh = {"kg": [70.7, 70.8], "limit": 70.3, "missed": [a.id,b.id]}
	var rule := Promotions.rules_for_bout(w, bout)
	_check(rule.get("miss_points", []) == [1,2] and rule.forced and rule.soccer, "DEEP com penalidade escalonada e voto obrigatório")
	bout.division = "F57"
	_check(not Promotions.rules_for_bout(w, bout).soccer, "DEEP feminino sem chute de futebol")
	var count := {"global":0, "africa":0, "mena":0}
	for week in 52:
		Leagues.calendar(w, week)
	for event: FightEvent in w.events.values():
		if event.kind != "vfl":
			continue
		var kind := "africa" if event.name.begins_with("PFL Africa") else ("mena" if event.name.begins_with("PFL MENA") else "global")
		count[kind] += 1
	_check(count == {"global":16, "africa":4, "mena":4}, "calendário dos três circuitos da PFL " + str(count))
	var same := {"nome":"A","sobrenome":"B","chave_ligas":"one:ab"}
	_check(RealWorld._league_key(same) == "one:ab", "homônimo separado do atleta da PFL")
	var submissions := []
	for i in 4:
		submissions.append(["", "V", "", "FIN", "finalização (triângulo)", 2])
	_check(RealWorld._league_style(submissions) == "bjj" and RealWorld._league_style(submissions.slice(0, 1)) == "mma", "base por amostra suficiente")
	a.attrs = {"por_baixo": 60}
	RealWorld._tune_form(a, {"atributos":{"por_baixo": 60}}, submissions)
	_check(a.a("por_baixo") == 60, "atributo manual prevalece")
	RealWorld._tune_form(a, {}, submissions)
	_check(a.a("por_baixo") > 60, "histórico refina a guarda")
	if "--carreira" in OS.get_cmdline_user_args():
		RealWorld.pending = true
		AppSettings.real_ufc = true
		var career := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000.0, 2027)
		Leagues.ensure(career)
		var n := Leagues.roster(career, "vfl").size()
		var champs: Dictionary = Leagues.state(career, "vfl").champ
		_check(n >= 250 and champs.size() == 7 and not champs.has("M61"), "%d atletas e %d títulos da PFL, galo vago" % [n, champs.size()])
		_check(Leagues.champion(career, "vfl", "M66").last == "Shaydullaev", "campeão dos penas da PFL")
		var count_belts := career.cont_belts.size()
		_check(count_belts >= 90, "%d cinturões de outras organizações" % count_belts)
		var matches := career.fighters.values().filter(func(f: Fighter) -> bool: return f.first == "Magomed" and f.last == "Magomedov")
		_check(matches.size() >= 2 and FightHistoryWeb.key_of(matches[0]) != FightHistoryWeb.key_of(matches[1]), "históricos independentes para homônimos")
	print("Organizações · %d falhas" % failures)
	quit(1 if failures else 0)
