extends SceneTree
## Isola a seleção de armas. Ambas as versões têm os outros ajustes do
## circuito expandido. godot --headless --script res://tools/weapon_reads_probe.gd -- --n=480
const Weapons := preload("res://scripts/systems/weapon_reads.gd")
var errors := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		if errors < 8:
			printerr("Falha · ", message)


func _engine(a: Fighter, b: Fighter, seed_v: int, enabled: bool, live: bool = false) -> FightEngine:
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 458001
	e.setup(a, b, 5 if seed_v % 10 == 0 else 3, false, rng, {"adjustments": true, "weapon_reads": enabled,
		"narrate": live, "capture": live, "ko": float(DataDB.division(a.division).get("ko", 1.0))})
	return e


## Mesma ficha e mesmos sorteios. Muda apenas a base ou o que o lutador viu.
func _choice(a: Fighter, b: Fighter, opposite: bool, punished: bool, tired: bool) -> Dictionary:
	var e := _engine(a, b, 923, true)
	e.begin_round()
	e.set_plan(0, FightPlan.DEFAULT.merged({"base": 1}, true))
	e.set_plan(1, FightPlan.DEFAULT.merged({"base": 2 if opposite else 1}, true))
	var read := e.weapons[0]
	if punished:
		for i in 6:
			read.observe(Weapons.ARC, "head", false, "slip", false)
			read.punish()
		for i in 2:
			read.feedback("single", false)
	if tired:
		e.s[0].st = 0.19
	var initial := e.rng.state
	e._adjust_standing()
	check(initial == e.rng.state, "Sorteio durante a leitura")
	var out := {"rear": 0, "arc": 0, "jab": 0, "single": 0, "high": 0}
	for i in 2000:
		var move := e._pick_strike(0, 1)
		var index := Weapons.family(move, FightEngine.STRIKES[move])
		out.rear += int(index in [Weapons.CROSS, Weapons.BODY_KICK])
		out.arc += int(index == Weapons.ARC)
		out.jab += int(index == Weapons.JAB)
		out.high += int(index == Weapons.HIGH_KICK)
		out.single += int(e._pick_td(0, false) == "single")
	return out


func _situations() -> void:
	var w := GameWorld.new()
	w.rng.seed = 476
	var a := FighterGenerator.make(w, "M70", 75.0, 28, false, "BRA", "mma")
	var b := FighterGenerator.make(w, "M70", 72.0, 29, false, "BRA", "wrestling")
	a.base2 = "wrestling"
	a.attrs.qi = 85
	var control := _choice(a, b, false, false, false)
	var open := _choice(a, b, true, false, false)
	var danger := _choice(a, b, false, true, false)
	var tired := _choice(a, b, false, false, true)
	print("Mesma base ", control, " · opostas ", open, " · punido ", danger, " · cansado ", tired)
	check(open.rear > control.rear * 1.1 and open.single > control.single, "Bases opostas")
	check(danger.arc < control.arc * 0.79 and danger.single < control.single, "Insistência após defesa")
	check(tired.jab > control.jab and tired.high < control.high, "Gasto com chutes altos")
	var e := _engine(a, b, 33, true)
	e.begin_round()
	var read := e.weapons[0]
	read.observe(Weapons.LOW, "legs", true, "", false)
	check(read.entry(1, 1.0, 1.0) == 0.0, "Mergulho com o pé no ar")
	read.observe(Weapons.CROSS, "head", false, "block", false)
	check(read.chained and read.entry(1, 1.0, 1.0) > 0.7, "Chute, direto na guarda e troca de nível")
	check(read.entry(1, 0.18, 1.0) < 0.2, "Queda sem gás")
	e.set_plan(0, FightPlan.DEFAULT.merged({"jogo": 0}, true))
	var state := e.rng.state
	check(not e._switch_level(0, true) and not e._switch_level(0, false) and state == e.rng.state, "Plano em pé")
	read.observe(Weapons.ARC, "head", false, "back", false)
	check(read.entry(1, 1.0, 1.0) == 0.0, "Rival fora de alcance")
	read.rest()
	check(read.last < 0 and read.high == 0.0 and read.tries[Weapons.LOW] < 1.0, "Intervalo")
	e.setup(a, b, 3, false, RandomNumberGenerator.new(), {"narrate": false})
	check(e.weapons.is_empty(), "Motor clássico herdou leituras")


func _matches(n: int) -> void:
	var world := GameWorld.new()
	world.rng.seed = 60419
	var divisions := DataDB.divisions()
	var results := []
	for mode in 2:
		results.append({"ko": 0, "sub": 0, "dec": 0, "red": 0, "att": 0, "land": 0, "td": 0, "shots": 0, "minutes": 0.0})
	var prepared := 0
	var improvised := 0
	var chained := 0
	var changed := 0
	for i in n:
		var d: Dictionary = divisions[i % divisions.size()]
		var level := world.rng.randf_range(52.0, 83.0)
		var a := FighterGenerator.make(world, d.id, level + world.rng.randf_range(-5.0, 5.0))
		var b := FighterGenerator.make(world, d.id, level + world.rng.randf_range(-5.0, 5.0))
		var previous := {}
		for mode in 2:
			var e := _engine(a, b, i, mode == 1)
			var r := e.run_all()
			if mode == 0:
				previous = r
			else:
				changed += int(previous != r)
				if i < 12:
					var live := _engine(a, b, i, true, true)
					check(live.run_all() == r and live.rng.state == e.rng.state and live.round_stats == e.round_stats, "Transmissão divergiu da simulação")
			for read in e.weapons:
				prepared += read.prepared
				improvised += read.improvised
				chained += read.kick_entries
			var out: Dictionary = results[mode]
			out.minutes += (float(r.round) - 1.0) * 5.0 + float(r.time) / 60.0
			out.red += int(r.winner == 0)
			out.ko += int(r.method in ["KO", "TKO"])
			out.sub += int(r.method == "FIN")
			out.dec += int(r.method in ["DEC", "EMP"])
			for st: Dictionary in r.stats:
				out.att += st.sig_att
				out.land += st.sig_land
				out.td += st.td
				out.shots += st.td_att
		if i % 120 == 119:
			print("Pares ", i + 1)
	for mode in 2:
		var t: Dictionary = results[mode]
		print("%s · KO/TKO %.2f%% · FIN %.2f%% · DEC %.2f%% · vermelho %.2f%% · %.2f min · tentativas/min %.3f · precisão %.2f%% · quedas tentadas/15 min %.2f · precisão %.2f%%" % [
			"Atual" if mode else "Anterior", t.ko * 100.0 / n, t.sub * 100.0 / n, t.dec * 100.0 / n, t.red * 100.0 / n,
			t.minutes / n, 0.5 * t.att / t.minutes, t.land * 100.0 / t.att, t.shots * 7.5 / t.minutes, t.td * 100.0 / maxi(1, t.shots)])
	print("Preparadas por golpes ", prepared, " · improvisadas ", improvised, " · chute e mão ", chained, " · resultados ou estatísticas diferentes ", changed)
	if n >= 360:
		for key: String in ["ko", "sub", "dec", "red"]:
			check(absi(results[0][key] - results[1][key]) <= 0.08 * n, "Variação de " + key)
		var ratio: float = results[0].minutes / results[1].minutes
		check(absf(results[1].att * ratio / results[0].att - 1.0) < 0.10, "Volume de golpes")
		check(absf(results[1].shots * ratio / results[0].shots - 1.0) < 0.15, "Volume de entradas")
		check(changed > n * 0.5 and improvised > n * 0.03 and chained > 0, "Poucas transições de iniciativa")


func _initialize() -> void:
	_situations()
	var n := 120
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = maxi(1, int(arg.substr(4)))
	if errors == 0:
		_matches(n)
	print("Escolha de armas · falhas ", errors)
	quit(int(errors > 0))
