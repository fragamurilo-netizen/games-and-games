extends SceneTree
## godot --headless --path . --script res://tools/style_match_probe.gd -- --n=12 --seed=270
## A ficha de teste independe das safras de atletas do mundo. Cada par tem
## sua própria semente, então uma luta mais curta não muda a amostra seguinte.
const BASES := ["boxe", "muay_thai", "dutch_kb", "karate", "wrestling", "bjj"]
const RIVALS := ["boxe", "karate", "wrestling"]
var failures := 0


func _check(valid: bool, what: String) -> void:
	if not valid:
		if failures < 5:
			push_error(what)
		failures += 1


func _make(base: String, id: int) -> Fighter:
	var f := Fighter.new()
	f.id = id
	f.first = "Teste"
	f.last = base
	f.face_seed = id * 137
	f.division = "M77"
	f.base = base
	f.height_cm = 180
	f.reach_cm = 182
	f.natural_kg = 82.0
	f.southpaw = id % 4 == 0
	var bias := Styles.attr_bias(base, "")
	for key: String in Fighter.ATTRS:
		f.attrs[key] = 67.0 + float(bias.get(key, 0.0))
	return f


func _match(a: Fighter, b: Fighter, seed_v: int, watch: bool, rules: Dictionary) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var e := FightEngine.new()
	e.setup(a, b, 3, false, rng, {"narrate":watch, "rules":rules})
	e.run_all()
	return e


func _measure(row: Dictionary, e: FightEngine, side: int, elbows: bool) -> void:
	var result := e.result
	var minutes := (int(result.round) - 1) * 5.0 + float(result.time) / 60.0
	var stat: Dictionary = result.stats[side]
	row.minutes += minutes
	row.attempts += stat.sig_att
	row.landed += stat.sig_land
	row.td += stat.td_att
	var previous := ""
	var t_prev := -1.0
	var last_round := 0
	var last_guard := ""
	for b: Dictionary in e.beats:
		if b.type != "golpe" or b.side != side:
			continue
		var k := String(b.k)
		_check(elbows or not k in FightEngine.ELBOWS, "Cotovelada proibida")
		_check(FightEngine.STRIKES.has(k), "Golpe sem ficha")
		if b.pos != "solto":
			continue
		row.stand += 1
		row.kick += int(k.begins_with("chute"))
		row.jab += int(k.begins_with("jab"))
		row.school += int(bool(b.get("sc", false)))
		row.counter += int(bool(b.get("ctr", false)))
		row.long += int(int(b.get("ci", -1)) >= 3)
		if previous != "" and last_round == b.r:
			if not last_guard.is_empty():
				row.guarded += 1
				row.change += int(b.z != last_guard)
			if int(b.get("ci", -1)) > 0:
				row.follow += 1
				row.same += int(k == previous and not k.begins_with("jab"))
			elif b.t != t_prev:
				row.gaps += 1
				row.quick += int(float(b.t) - t_prev < 3.2)
		previous = k
		last_guard = b.z if b.get("def", "") in ["check", "block", "cover", "parry"] else ""
		t_prev = b.t
		last_round = b.r


## Mantém fichas, planos e sorteios iguais para isolar a leitura do rival.
## A comparação com versões anteriores funciona mesmo sem essas memórias.
func _adaptation() -> void:
	var e := FightEngine.new()
	if not e.has_method("_shot_window"):
		return
	var me := _make("dutch_kb", 47)
	var other := _make("wrestling", 48)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1414
	e.setup(me, other, 3, false, rng, {"narrate":false})
	e.set_plan(0, FightPlan.DEFAULT)
	e.begin_round()
	var n := 1600
	var targets := [0, 0, 0]
	var kicks := [0, 0, 0]
	for scenario in 3:
		rng.seed = 747
		e.get("_denied")[0] = Vector3(0, 0, 1) if scenario == 1 else Vector3.ZERO
		e._level_threat[1] = 1.0 if scenario == 2 else 0.0
		for trial in n:
			var pick := e._pick_strike(0, 1)
			targets[scenario] += int(FightEngine.STRIKES[pick].zone == "legs")
			kicks[scenario] += int(pick.begins_with("chute"))
	print("Chutes após ameaça de queda %.1f%% → %.1f%%. Ataques à perna após defesa persistente %.1f%% → %.1f%%" % [
		100.0 * kicks[0] / n, 100.0 * kicks[2] / n, 100.0 * targets[0] / n, 100.0 * targets[1] / n])
	_check(targets[1] < targets[0], "A linha repetidamente defendida manteve a mesma frequência")
	_check(kicks[2] < kicks[0], "A ameaça de queda não reduziu o uso de chutes")
	var initial := float(e.call("_shot_window", 1, false))
	e.get("_stuffed")[1] = 1.0
	var denied := float(e.call("_shot_window", 1, false))
	_check(denied < initial and denied < float(e.call("_shot_window", 1, true)), "Entrada repetida sem preparação")
	var rest := e._rate(0)
	var normal := 0.0
	var tired := 0.0
	rng.seed = 535
	for j in 240:
		normal += e._next_action_delay()
	e.s[0].st = 0.25
	e.s[0].effort = 0.75
	rng.seed = 535
	for j in 240:
		tired += e._next_action_delay()
	print("Intervalo médio com um atleta exausto %.2fs → %.2fs" % [normal / 240.0, tired / 240.0])
	_check(rest > e._rate(0) and tired > normal, "A exaustão não reduziu a iniciativa e o ritmo")
	e.setup(other, me, 3, false, rng, {"narrate":false})
	_check(e.get("_stuffed")[1] == 0.0 and e.get("_denied")[0] == Vector3.ZERO and e._sk[0].is_empty(), "Memória ou pesos vazaram entre lutas")


func _initialize() -> void:
	_adaptation()
	var n := 12
	var seed_v := 270
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = maxi(1, int(arg.substr(4)))
		elif arg.begins_with("--seed="):
			seed_v = int(arg.substr(7))
	var rows := []
	for key in BASES + ["total"]:
		rows.append({"base":key, "attempts":0, "landed":0, "minutes":0.0, "td":0, "stand":0, "jab":0,
			"kick":0, "school":0, "counter":0, "long":0, "follow":0, "same":0, "gaps":0, "quick":0,
			"guarded":0, "change":0})
	for i in BASES.size():
		var row: Dictionary = rows[i]
		for j in RIVALS.size():
			for rep in n:
				var a := _make(BASES[i], 1 + rep * 2)
				var b := _make(RIVALS[j], 2 + rep * 2)
				var side := rep % 2
				var blue := b if side else a
				var red := a if side else b
				var bout_seed := seed_v + i * 100003 + j * 1013 + rep
				var rules := {"elbows":rep % 4 != 0, "cage":rep % 5 != 0}
				var e := _match(blue, red, bout_seed, true, rules)
				if rep == 0:
					var silent := _match(blue, red, bout_seed, false, rules)
					_check(silent.result == e.result and silent.rng.state == e.rng.state, "Divergência entre transmissão e simulação")
				_measure(row, e, side, rules.elbows)
		for field in row:
			if field != "base":
				rows[-1][field] += row[field]
	print("Arte · tent/min · acertos/min · quedas tentadas/15 · jab% · chute% · sequência treinada% · contra% · 4º ou 5º% · repetição% · intervalo curto% · mudou alvo%")
	for row: Dictionary in rows:
		var stand := maxf(1, row.stand)
		var mins := maxf(0.01, row.minutes)
		print("%-12s %.2f %.2f %.2f %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f" % [row.base,
			row.attempts / mins, row.landed / mins, 15.0 * row.td / mins,
			100.0 * row.jab / stand, 100.0 * row.kick / stand, 100.0 * row.school / stand,
			100.0 * row.counter / stand, 100.0 * row.long / stand, 100.0 * row.same / maxf(1, row.follow),
			100.0 * row.quick / maxf(1, row.gaps), 100.0 * row.change / maxf(1, row.guarded)])
	print("Lutas %d, semente %d, falhas %d" % [n * BASES.size() * RIVALS.size(), seed_v, failures])
	quit(int(failures > 0))
