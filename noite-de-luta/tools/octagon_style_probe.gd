extends SceneTree
## godot --headless --script res://tools/octagon_style_probe.gd -- --n=32
## Na árvore anterior use o mesmo script por caminho absoluto e --baseline.
## Um índice fixa rival, lado, regras e semente. O atleta usa os atributos
## da própria escola, iguais nas duas versões. Sem filtrar resultado.
## --cases compara uma variável por vez e repete o controle a 30/60/120 Hz.

const SCHOOLS := ["karate", "boxe", "muay_thai", "greco", "wrestling", "bjj"]
const OPPONENTS := ["kickboxing", "wrestling", "muay_thai", "bjj"]
var failures := 0
var baseline := false
var jab_back := 0
var kick_after := 0
var steps := 0
var steps_kick := 0
var full_chain := 0
var wall := 0
var wall_far := 0
var shift := ""
var seed_start := 470010


func check(ok: bool, label: String) -> void:
	if not ok:
		if failures < 6:
			printerr(label)
		failures += 1


func fighter(school: String, id: int) -> Fighter:
	var f := Fighter.new()
	f.id = id
	f.first = "Teste"
	f.last = school
	f.face_seed = id * 691
	f.division = "M77"
	f.base = school
	f.height_cm = 180
	f.reach_cm = 183
	f.natural_kg = 82.0
	f.southpaw = id % 4 == 0
	var bias := Styles.attr_bias(school, "")
	for key: String in Fighter.ATTRS:
		f.attrs[key] = 68.0 + float(bias.get(key, 0.0))
	return f


## Conta o espaço ocupado no início de cada trecho, inclusive quando
## não houve golpe. Inverter quem prensa não é sair da grade.
func _track(e: FightEngine, i: int, m: Dictionary) -> void:
	while not e.is_over():
		e.begin_round()
		var same := 0.0
		var previous := 0
		var longest := 0.0
		var phase_time := Vector3.ZERO
		var free := 0.0
		while e.round_live:
			var from := e.t
			var side := 0 if e.ring or absf(e.space) <= 0.83 else int(signf(e.space))
			var phase := e.pos
			e.step_round()
			if side != 0:
				var time := e.t - from
				m.near += time
				if previous != side:
					phase_time = Vector3.ZERO
					free = 0.0
				var idx := 0 if phase == "solto" else (1 if phase == "clinch" else 2)
				phase_time[idx] += time
				free = free + time if phase == "solto" else 0.0
				m.free = maxf(m.free, free)
				if phase == "solto" and e.pos == "solto" and e._edge(e.mover, side) < 0.0:
					m.regained += 1
					m.fixed += int(absf(e.space) > 0.83)
				same = same + time if side == previous else time
				if same > m.worst:
					m.worst = same
					m.phase_time = phase_time
					m.seed = e.rng.seed
					m.round = e.round_no
				longest = maxf(longest, same)
				if e._edge(i, side) < 0.0:
					m.pinned += time
				if absf(e.space) <= 0.83:
					m.exits += 1
				if phase == "chao" and e.pos == "solto":
					m.rises += 1
					m.stuck += int(absf(e.space) > 0.83)
			previous = side
		m.over += int(longest >= 60.0)
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			if not e.finished:
				for corner in 2:
					e.apply_corner(corner)
	e.finalize()


func duel(school: String, index: int, live: bool, m: Dictionary = {}) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_start + index
	var e := FightEngine.new()
	var a := fighter(school, 511 + 2 * index)
	var b := fighter(OPPONENTS[index % 4], 512 + 2 * index)
	var swap := index % 8 >= 4
	e.setup(b if swap else a, a if swap else b, 3, false, rng,
			{"narrate":live, "capture":live, "adjustments":true, "rules":{"cage":index % 16 != 15}})
	if m.is_empty():
		e.run_all()
	else:
		_track(e, 0 if index % 8 < 4 else 1, m)
	return e


func count(e: FightEngine, i: int, m: Dictionary, school: String, index: int) -> void:
	var s: Dictionary = e.result.stats[i]
	var mins := (float(e.result.round) - 1.0) * 5.0 + float(e.result.time) / 60.0
	m.mins += mins
	m.press += s.pressure
	m.shots += s.td_att
	m.ctrl += s.ctrl
	m.sub += s.sub_att
	var last := {}
	var prev := {}
	for b: Dictionary in e.beats:
		check(not e.ring or not b.cage, "Grade no ringue")
		if b.cage:
			wall += 1
			m.events += 1
			wall_far += int(absf(b.space) < 0.829)
		if b.get("step_back", false):
			check(b.get("def") == "back" and b.dist == 0 and b.move == "recuar" and not b.hit, "Recuo divergente")
		if b.side == i:
			match b.type:
				"golpe":
					if b.pos == "solto":
						m.strikes += 1
						if String(b.k).begins_with("jab") and b.get("def") == "back":
							jab_back += 1
							steps += int(b.get("step_back", false))
						if String(b.k).begins_with("chute") and b.dist == 0 and last.get("def") == "back" and last.side == i and last.r == b.r and last.t == b.t and String(last.k).begins_with("jab"):
							kick_after += 1
							if last.get("step_back", false):
								steps_kick += 1
								if prev.get("measure", false) and prev.side == i and prev.t == b.t:
									full_chain += 1
									if shift.is_empty():
										shift = "%s × %s · semente %d · R%d %.2f s · lances %d–%d · %s e %s" % [school, OPPONENTS[index % 4], seed_start + index, b.r, b.t, prev.id, b.id, last.k, b.k]
						m.jabs += int(String(b.k).begins_with("jab"))
						m.kicks += int(String(b.k).begins_with("chute"))
						m.long += int(b.dist == 0)
						m.short += int(b.dist == 2)
				"finta":
					if b.get("measure", false):
						check(b.z == "head" and b.pos == "solto" and b.dist != 2 and not b.has("hit") and not b.has("impulse"), "Medição virou impacto")
						m.measure += 1
						m.read += int(not b.ok)
				"clinch":
					if not b.get("switch", false):
						m.tie += 1
				"gnp":
					m.ground += 1
		elif b.type == "golpe" and b.get("ctr", false) and last.get("measure", false) and last.side == i and b.r == last.r and b.t == last.t:
			m.counter += 1
		prev = last
		last = b


func _initialize() -> void:
	var n := 32
	for arg in OS.get_cmdline_user_args():
		if arg == "--baseline":
			baseline = true
		elif arg.begins_with("--n="):
			n = maxi(1, int(arg.substr(4)))
		elif arg.begins_with("--seed="):
			seed_start = int(arg.substr(7))
	if "--cases" in OS.get_cmdline_user_args():
		_situations()
		if "--sample" not in OS.get_cmdline_user_args():
			print("Divergências ", failures)
			quit(int(failures > 0))
			return
	print("Versão ", ProjectSettings.get_setting("application/config/version"), " · ", n, " lutas por escola · sementes ", seed_start, "–", seed_start + n - 1)
	print("Percentuais dos golpes em pé sem clinch · ações e segundos por 15 minutos de combate")
	print("escola          min      %longa   %curta     %jab   %chute    medir    lida   contra    pres.s   clinch   queda     ctrl.s   golpes_chão   fin")
	var track_only := "--wall" in OS.get_cmdline_user_args()
	var rows := {}
	for school: String in SCHOOLS:
		var m := {"mins":0.0, "strikes":0, "long":0, "short":0, "jabs":0, "kicks":0, "measure":0,
			"free":0.0, "phase_time":Vector3.ZERO, "regained":0, "fixed":0, "seed":0, "round":0,
			"near":0.0, "pinned":0.0, "exits":0, "rises":0, "stuck":0, "events":0, "over":0, "worst":0.0,
			"read":0, "counter":0, "press":0.0, "tie":0, "shots":0, "ctrl":0.0, "ground":0, "sub":0}
		for i in n:
			var e := duel(school, i, not track_only, m)
			if track_only:
				continue
			count(e, 0 if i % 8 < 4 else 1, m, school, i)
			if i % 8 == 0:
				var quiet := duel(school, i, false)
				check(e.result == quiet.result and e.cards == quiet.cards and e.rng.state == quiet.rng.state, "Luta sem transmissão divergiu")
		if track_only:
			_print_phase(school, m)
			continue
		var pct := 100.0 / maxf(1.0, float(m.strikes))
		var rate := 15.0 / float(m.mins)
		print("%-12s %6.1f   %7.2f  %7.2f  %7.2f  %7.2f   %6.2f  %6.2f  %6.2f   %7.2f  %7.2f  %6.2f   %8.2f    %8.2f    %5.2f" % [
			school, m.mins, pct*m.long, pct*m.short, pct*m.jabs, pct*m.kicks, rate*m.measure, rate*m.read,
			rate*m.counter, rate*m.press, rate*m.tie, rate*m.shots, rate*m.ctrl, rate*m.ground, rate*m.sub])
		rows[school] = m
	if track_only:
		quit()
		return
	print("Faixa junto à grade · |espaço| > 0,83 · tempo dos dois, tempo de costas e saídas por 15 min. Os demais números são totais.")
	print("escola       perto.s   costas.s  saídas  eventos  levantou livre  continuou perto  rounds com ≥60s do mesmo lado  máximo.s")
	for school: String in SCHOOLS:
		var row: Dictionary = rows[school]
		var rate := 15.0 / float(row.mins)
		print("%-12s %7.1f   %7.1f   %5.2f   %6d    %7d          %7d               %8d                      %6.1f" % [
			school, rate*row.near, rate*row.pinned, rate*row.exits, row.events, row.rises, row.stuck, row.over, row.worst])
	print("Sequência mais longa junto à grade sem inversão · duração em cada fase e máximo consecutivo em pé na amostra")
	for school: String in SCHOOLS:
		_print_phase(school, rows[school])
	print("Nas ", n * SCHOOLS.size(), " lutas · ações marcadas junto à grade ", wall, " · longe dela (|espaço| < 0,829) ", wall_far)
	print("Jab com defesa back (inclusive falta de alcance) ", jab_back, " · chute longo na sequência ", kick_after)
	if not baseline:
		print("Passos defensivos efetivos ", steps, " · chute longo em seguida ", steps_kick, " · sequência completa com medição prévia ", full_chain)
		if not shift.is_empty():
			print("Exemplo · ", shift)
		check(wall_far == 0, "Contato com grade sem deslocamento")
	if not baseline and n >= 24:
		check(steps_kick > 0, "Sem chute após o passo defensivo")
		check(float(rows.karate.measure) / rows.karate.mins > float(rows.greco.measure) / rows.greco.mins, "Mão da frente sem efeito de estilo")
		check(float(rows.karate.long) / rows.karate.strikes > float(rows.greco.long) / rows.greco.strikes, "Sem distinção de distância")
		check(float(rows.greco.tie) / rows.greco.mins > float(rows.karate.tie) / rows.karate.mins, "Sem distinção de clinch")
		check(float(rows.wrestling.shots) / rows.wrestling.mins > float(rows.boxe.shots) / rows.boxe.mins, "Sem distinção de queda")
		check(float(rows.bjj.sub) / rows.bjj.mins > float(rows.boxe.sub) / rows.boxe.mins, "Sem distinção de finalização")
		var counters := 0
		for row: Dictionary in rows.values():
			counters += row.counter
		check(counters > 0, "Ninguém respondeu à mão da frente")
	print("Divergências ", failures)
	quit(int(failures > 0))


## Mesma ficha, plano e semente. Só a envergadura muda entre as duas lutas.
func _fixture(span: int) -> FightEngine:
	var a := fighter("kickboxing", 507)
	a.reach_cm = span
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_start
	var e := FightEngine.new()
	e.setup(a, fighter("greco", 514), 3, false, rng, {"adjustments":true, "capture":true})
	e.set_plan(0, FightPlan.DEFAULT)
	e.begin_round()
	return e


func _situations() -> void:
	var e := _fixture(192)
	var short_arm: Variant = _fixture(171).adjustments[0]
	var read: Variant = e.adjustments[0]
	var initial: float = read.probe_rate(0)
	check(initial > short_arm.probe_rate(0) and initial > read.probe_rate(1) and read.probe_rate(2) == 0.0, "Envergadura e distância")
	read.probes = 4.0
	read.refused = 3.0
	var repeated: float = read.probe_rate(0)
	read.decay(150.0, true)
	check(repeated < initial and read.probe_rate(0) > repeated, "Adaptação à mão previsível")
	print("Tendência de medição na longa · envergadura 171 cm %.3f · 192 cm %.3f · após insistência %.3f" % [short_arm.probe_rate(0), initial, repeated])
	var fresh: float = e.call("_tie_chance", 1)
	e._grip_load[1] = 0.85
	check(e.call("_tie_chance", 1) < fresh, "Fadiga de pegada não reduziu a entrada")
	e._grip_load[1] = 0.0
	e._enter_clinch(1)
	e.call("_press_tie", 1, 0.20)
	check(not e.cage and e.space < 0.0, "Clinch do centro direto para a grade")
	e.space = -0.825
	e.call("_press_tie", 1, 0.20)
	check(e.cage and e.space < -0.83, "Entrada perto da grade")
	e.pos = "chao"
	e.top = 0
	e.gpos = "meia"
	e.space = 0.8
	e.cage = false
	e._contest_ground(1, "sobe", true)
	check(e.cage and e._hip_space > 0.0 and e.top == 0 and e.pos == "chao", "Saída parcial sem subida automática")
	e.pin_edge = 0.35
	var first: float = e.call("_pass_chance", 0, 0.4)
	read.frames = 4.0
	var later: float = e.call("_pass_chance", 0, 0.4)
	check(later < first, "Passador não reagiu às pontes do adversário")
	print("Tendência de passagem na meia-guarda · primeira ponte %.3f · após insistência %.3f" % [first, later])
	e.call("_free_stand", 1)
	check(not e.cage and absf(e.space) < 0.83 and e.pos == "solto", "Subida livre manteve a posição de queda")
	e.space = 1.0
	e.cage = true
	e._enter_clinch(0)
	e._switch_clinch(1)
	check(e.cage and e.space < -0.83 and e.space > -1.0, "Inversão sem alívio da pressão")
	e._break_tie(0, "grade", 0.9)
	check(not e.cage and absf(e.space) < 0.83, "Giro não saiu da grade")
	e.space = 1.0
	e.cage = true
	e.pos = "chao"
	e.top = 0
	e.gpos = "guarda"
	e.ground_idle = 80.0
	e.ground_warned = true
	e._watch_ground(0.5, false)
	check(e.pos == "solto" and not e.cage and absf(e.space) < 0.83, "Árbitro separou sem criar distância")
	var reference := []
	for hz in [30, 60, 120]:
		e = _fixture(192)
		e.set_control(0)
		for frame in hz * 4:
			e.direct_step(1.0 / hz, Vector2.ZERO, "finta" if frame == 0 else "")
		var marked := false
		for b: Dictionary in e.beats:
			if b.type == "finta" and b.side == 0:
				marked = b.get("measure", false) and not b.has("hit")
				break
		check(marked, "Medição direta não foi registrada")
		var sample := [e.beats, e.rng.state, e.direct_state()]
		if reference.is_empty():
			reference = sample
		else:
			check(sample == reference, "Controle em %d Hz divergiu" % hz)
	print("Controle direto · 4 segundos a 30, 60 e 120 Hz · ", reference[0].size(), " eventos")


func _print_phase(school: String, m: Dictionary) -> void:
	var parts: Vector3 = m.phase_time
	print("%-11s %d R%d · total %.1fs (em pé %.1fs, clinch %.1fs, chão %.1fs) · máximo só em pé %.1fs · continuaram perto após retomar a iniciativa %d/%d" % [school, m.seed, m.round, m.worst, parts.x, parts.y, parts.z, m.free, m.fixed, m.regained])
