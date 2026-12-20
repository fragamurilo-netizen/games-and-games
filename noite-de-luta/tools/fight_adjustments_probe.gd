extends SceneTree
## Compara os dois modos com os mesmos pares, regras e sementes de luta.
## godot --headless --script res://tools/fight_adjustments_probe.gd -- --n=360

var errors := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("Falha · ", label)
		errors += 1


func duel(a: Fighter, b: Fighter, count: int, enabled: bool, live: bool) -> FightEngine:
	var engine := FightEngine.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = count + 458001
	var ko := float(DataDB.division(a.division).get("ko", 1.0))
	engine.setup(a, b, 5 if count % 10 == 0 else 3, false, dice, {"narrate":live, "capture":live, "adjustments":enabled, "ko":ko})
	engine.run_all()
	return engine


func _situations() -> void:
	var w := GameWorld.new()
	w.rng.seed = 113
	var a := FighterGenerator.make(w, "M70", 75.0)
	var b := FighterGenerator.make(w, "M70", 75.0)
	for fighter: Fighter in [a, b]:
		w.fighters[fighter.id] = fighter
	var ev := FightEvent.new()
	ev.id = w.new_id()
	w.events[ev.id] = ev
	var bout := Bout.new()
	bout.id = w.new_id()
	bout.event_id = ev.id
	bout.division = "M70"
	bout.a = a.id
	bout.b = b.id
	bout.weigh = {"mods":[{}, {}]}
	w.bouts[bout.id] = bout
	var classic := Career.engine_for(w, bout, false)
	check(classic.adjustments.is_empty(), "save clássico iniciou leitura avançada")
	w.event_counters["_real"] = 1
	check(Career.engine_for(w, bout, false).adjustments.is_empty(), "save legado mudou de motor")
	w.event_counters["_ufc_full"] = 1
	var e := Career.engine_for(w, bout, true)
	check(e.adjustments.size() == 2, "dois córneres na carreira expandida")
	w.event_counters["_mirror"] = 1
	check(Career.engine_for(w, bout, false).adjustments.size() == 2, "carreira espelho")
	if e.adjustments.size() != 2:
		return
	e.begin_round()
	e.set_plan(0, FightPlan.DEFAULT)
	e.set_plan(1, FightPlan.DEFAULT)
	var mine := e.adjustments[0]
	var rival := e.adjustments[1]
	var original := e.rng.state
	var pace := e._rate(0)
	var shot := e._shot_window(0, false)
	var link := e._shot_window(0, true)
	# Um chute ainda não é padrão. Uma sequência de chutes baixos é.
	rival.strike("legs", true, false)
	e._adjust_standing()
	check(mine.guard == Vector3.ZERO, "leitura prematura")
	for i in 12:
		rival.strike("legs", true, false)
		mine.strike("head" if i < 6 else "body", i >= 6, false)
	for i in 3:
		mine.takedown(false, true)
	e.t = 20.0
	e._adjust_standing()
	check(mine.guard.z < 0.0 and mine.guard.y > 0.0, "proteger perna deve expor o tronco")
	check(mine.target.x < 1.0 and mine.target.y > 1.0, "variar diante de golpes bloqueados")
	check(e._shot_window(0, false)<shot and e._shot_window(0, true)>link, "preparação da queda")
	var shift := mine.guard
	e.t = 20.01
	e._adjust_standing()
	check(mine.guard == shift and e.rng.state == original, "ação retrospectiva ou sorteio extra")
	check(mine.cue(20.1).is_empty(), "comentário repetido")
	rival.decay(200.0, true)
	for i in 13:
		rival.strike("head", true, i < 4)
	e.t = 221.0
	e._adjust_standing()
	check(mine.guard.x < 0.0 and mine.guard.z > 0.0, "abandono de padrão vencido")
	check(e._rate(0) < pace, "não reagiu aos contragolpes")
	var fixed := FightPlan.DEFAULT.merged({"jogo":0, "alvo":1}, true)
	e.set_plan(0, fixed)
	e._adjust_standing()
	check(mine.prepare == 0.0 and mine.target == Vector3.ONE and e.plans[0] == fixed, "instrução do córner")
	var before := e._rate(0)
	var previous := mine.gesture_time(true)
	mine.defend("slip")
	check(mine.gesture_time(true) < previous, "tempo da resposta em vídeo")
	check(e._rate(0) > before, "esquiva não abre iniciativa")
	mine.decay(4.0, false)
	check(mine.opening == 0.0, "janela de resposta sobreviveu ao clinch")
	var steady := FightEngine.Adjustment.new()
	var burst := FightEngine.Adjustment.new()
	for i in 9:
		steady.spend(0.012, 0.03)
		steady.decay(8.0, true)
		burst.spend(0.012, minf(i*0.14, 1.0))
	check(burst.load > steady.load and burst.fatigue_limit > steady.fatigue_limit, "rajadas sem custo")
	# Mesmo desgaste, objetivos diferentes no último minuto.
	burst.assess(0.0, FightPlan.DEFAULT, Vector3.ZERO, 0.0, 0.82, 0.233, 0.0, {})
	var protect := burst.rate
	burst.assess(25.0, FightPlan.DEFAULT, Vector3.ZERO, 0.0, 0.82, 0.233, 1.0, {})
	check(burst.rate > protect, "último minuto sem reação de quem precisa virar")
	steady.read_guard(Vector3(0.0, 0.0, 11.0), 0.85)
	burst.read_guard(Vector3(0.0, 0.0, 11.0), 0.35)
	check(steady.guard.z < burst.guard.z and steady.guard.x > burst.guard.x, "QI e custo de proteger um alvo")
	var saved_load := burst.load
	burst.interval()
	check(burst.load < saved_load and burst.fatigue_limit > 0.0, "recuperação entre rounds")
	print("Linha prevista ", shift, " · carga espaçada ", steady.load, " · carga em rajada ", saved_load)
	e.setup(a, b, 3, false, RandomNumberGenerator.new(), {"narrate":false})
	check(e.adjustments.is_empty(), "memória de outro combate")
	# Os atributos e o plano são idênticos, só o vínculo com o jogador muda.
	a.team_id = 91
	b.team_id = 92
	w.user_team_id = a.team_id
	var pro := Career.engine_for(w, bout, false)
	pro.run_all()
	w.user_team_id = b.team_id
	var rival_side := Career.engine_for(w, bout, false)
	rival_side.run_all()
	check(pro.result == rival_side.result and pro.rng.state == rival_side.rng.state, "vantagem por equipe")


func _initialize() -> void:
	_situations()
	if errors:
		quit(1)
		return
	var n := 120
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = maxi(1, int(arg.substr(4)))
	var world := GameWorld.new()
	world.rng.seed = 60419
	var divisions := DataDB.divisions()
	var totals := []
	for i in 2:
		totals.append({"ko": 0, "sub": 0, "dec": 0, "red": 0, "att": 0, "hits": 0, "td": 0, "shots": 0,
			"gas": 0.0, "minutes": 0.0, "counters": 0, "head": 0, "body": 0, "legs": 0})
	var changed := 0
	var results: PackedStringArray = []
	var profiles: Array = [{}, {}]
	for k in n:
		var div: Dictionary = divisions[k % divisions.size()]
		var lvl := world.rng.randf_range(52.0, 83.0)
		var a := FighterGenerator.make(world, String(div.id), lvl + world.rng.randf_range(-5.0, 5.0))
		var b := FighterGenerator.make(world, String(div.id), lvl + world.rng.randf_range(-5.0, 5.0))
		var base := ""
		for mode in 2:
			var e := duel(a, b, k, mode == 1, false)
			var r := e.result
			var line := str([r.method, r.winner, r.round, r.time, e.rng.state, r.stats])
			if mode == 0:
				base = line
				results.append(line)
			elif base != line:
				changed += 1
			if mode == 1 and k < 6:
				var live := duel(a, b, k, true, true)
				check(live.result == r and live.rng.state == e.rng.state and live.round_stats == e.round_stats,
					"ritmo e sorteio com ou sem transmissão")
				for clip: Array in live.reel.pack():
					for beat: Dictionary in FightEngine.Reel.unpack(clip):
						if beat.type in ["golpe", "gnp"]:
							check(beat.cadence >= 88 and beat.cadence <= 137, "duração fora da escala do replay")
			var elapsed := ((float(r.round)-1.0)*300.0+float(r.time))/60.0
			var t: Dictionary = totals[mode]
			t.minutes += elapsed
			t.red += int(r.winner == 0)
			t.ko += int(r.method in ["KO", "TKO"])
			t.sub += int(r.method == "FIN")
			t.dec += int(r.method in ["DEC", "EMP"])
			for side in 2:
				var st: Dictionary = r.stats[side]
				t.att += st.sig_att
				t.hits += st.sig_land
				t.shots += st.td_att
				t.td += st.td
				t.gas += e.s[side].st
				for field: String in ["counters", "head", "body", "legs"]:
					t[field] += st[field]
				var style := Archetype.of(e.f[side])
				var v: Vector4 = profiles[mode].get(style, Vector4.ZERO)
				profiles[mode][style] = v+Vector4(elapsed, st.sig_att, st.td_att, st.counters)
		if k % 60 == 59:
			print("Pares · ", k + 1)
	for i in 2:
		var t: Dictionary = totals[i]
		if t.att == 0:
			continue
		print("%s · %d combates · KO/TKO %.2f%% · FIN %.2f%% · DEC/EMP %.2f%% · vermelhos %.2f%%" % [
			"Clássico" if i == 0 else "Adaptativo", n, t.ko * 100.0 / n, t.sub * 100.0 / n,
			t.dec * 100.0 / n, t.red * 100.0 / n])
		print("%.2f min · %.3f tentativas/min · precisão %.2f%% · entradas %.2f/15 min · precisão de quedas %.2f%%" % [
			t.minutes / n, 0.5 * t.att / t.minutes, t.hits * 100.0 / t.att, t.shots * 7.5 / t.minutes,
			t.td * 100.0 / maxi(1, t.shots)])
		print("Gás restante %.3f · cabeça %d · corpo %d · pernas %d · respostas %d" % [
			t.gas * 0.5 / n, t.head, t.body, t.legs, t.counters])
	for key: String in profiles[0]:
		var prior: Vector4 = profiles[0][key]
		var now: Vector4 = profiles[1][key]
		print("%s · %.1f min · tentativas/min %.2f → %.2f · entradas/15 min %.2f → %.2f · contras/15 min %.2f → %.2f" % [
			key, now.x, prior.y / prior.x, now.y / now.x,
			15.0 * prior.z / prior.x, 15.0 * now.z / now.x, 15.0 * prior.w / prior.x, 15.0 * now.w / now.x])
	if n >= 360:
		var old: Dictionary = totals[0]
		var current: Dictionary = totals[1]
		for method in ["ko", "sub", "dec", "red"]:
			check(absi(int(current[method])-int(old[method])) <= n*0.08, "desvio na distribuição de "+method)
		var pace: float = (current.att*old.minutes)/(old.att*current.minutes)
		check(0.90 < pace and pace < 1.10, "volume de tentativas")
		check(changed > n / 2, "leitura desativada")
	print("Clássico ", results[0].sha256_text().left(16), " lote ", ("\n".join(results)).sha256_text().left(16), " alterações ", changed, " falhas ", errors)
	quit(1 if errors > 0 else 0)
