extends SceneTree
## O rival luta com ritmo? Séries, distância, entradas de queda e pés de cada tipo de atleta na luta jogada.
## godot --headless --path . --script res://tools/rival_ritmo_probe.gd -- [--n=4] [--s=100] [--teto]
## O jogador é um boneco simples: `parado` só olha e `troca` responde com séries curtas. As medidas vêm de
## docs/COMPORTAMENTO_REAL.md: entrada com mais de um golpe, pausa entre elas, mediana de distância e volume por tipo.
const DT := 1.0 / 30.0
const SCHOOL := {"completo": "mma", "pressao": "boxe", "distancia": "dutch_kb", "pressao_chao": "wrestling"}
var checks := 0
var failures := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _initialize() -> void:
	var n := 4
	var secs := 100.0
	var strict := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.get_slice("=", 1))
		elif a.begins_with("--s="):
			secs = float(a.get_slice("=", 1))
		strict = strict or a == "--teto"
	var got := {}
	for type: String in SCHOOL:
		for mode: String in ["parado", "troca"]:
			got["%s %s" % [type, mode]] = _measure(type, mode, n, secs, FightEngine.Level.NORMAL)
	for level: int in [0, FightEngine.Level.TOP]:
		got["nível %d" % level] = _measure("completo", "parado", n, secs, level)
	for key: String in got:
		print("%-20s %s" % [key, _line(got[key])])
	if strict:
		_judge(got)
	print("Ritmo do rival · %d verificações · %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _judge(got: Dictionary) -> void:
	for key: String in got:
		var m: Dictionary = got[key]
		_check(float(m.curto) <= 0.03, "%s: golpe fora do alcance %.2f" % [key, m.curto])
		_check(float(m.entre) >= 0.42 and float(m.entre) <= 0.95, "%s: entre golpes %.2f s" % [key, m.entre])
		if not key.ends_with("troca"):
			# Contra quem anda atrás dele o rival não escolhe a distância sozinho.
			_check(float(m.longe) >= 1.34, "%s: ninguém sai do alcance, p90 %.2f m" % [key, m.longe])
			_check(float(m.depressa) <= 0.14, "%s: corre demais %.2f" % [key, m.depressa])
	_check(float(got["pressao parado"].series) >= 0.45, "Quem pressiona solta um golpe por vez")
	_check(float(got["completo parado"].series) >= 0.25, "O completo solta um golpe por vez")
	_check(float(got["pressao parado"].volume) > float(got["pressao_chao parado"].volume) + 4.0, "Todo tipo tem o mesmo volume")
	_check(float(got["distancia parado"].metros) > float(got["pressao parado"].metros) + 0.08, "Todo tipo luta na mesma distância")
	_check(float(got["pressao_chao troca"].quedas) > float(got["pressao troca"].quedas) + 4.0, "Quem é de chão não procura a queda")
	_check(float(got["pressao_chao troca"].quedas) <= 34.0, "Entrada de queda sem parar")
	_check(float(got["nível 0"].volume) < float(got["nível %d" % FightEngine.Level.TOP].volume), "O nível não muda o ritmo")


func _line(m: Dictionary) -> String:
	return "%4.1f/min · séries %2d%% · entre golpes %.2f s · curto %d%% · mediana %.2f m, p90 %.2f · arma queda %.1f em 15 min · depressa %d%%" % [m.volume,
		100.0 * m.series, m.entre, 100.0 * m.curto, m.metros, m.longe, m.quedas, 100.0 * m.depressa]


func _foe(w: GameWorld, want: String) -> Fighter:
	var last: Fighter = null
	for k in 400:
		last = FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", String(SCHOOL[want]))
		if Archetype.of(last) == want:
			return last
	_check(false, "Sem atleta do tipo " + want)
	return last


func _play(mode: String, e: FightEngine, mind: Dictionary) -> Array:
	mind.wait = float(mind.get("wait", 0.0)) - DT
	if e.pos != "solto":
		if float(mind.wait) > 0.0:
			return [Vector2.ZERO, ""]
		mind.wait = 1.2
		return [Vector2.ZERO, "levantar" if e.pos == "chao" else "soltar"]
	if mode == "parado":
		return [Vector2.ZERO, ""]
	var n := int(mind.get("n", 0))
	if float(mind.wait) <= 0.0 and e.dist > 0:
		mind.n = n + 1
		mind.wait = 0.45 if (n + 1) % 3 != 0 else 2.0
		return [Vector2.ZERO, ["jab", "direto", "gancho", "jab", "chute_baixo"][n % 5]]
	return [Vector2(0.8 if e.dist == 0 else 0.0, 0.0), "guarda" if float(mind.wait) > 0.8 else ""]


func _measure(type: String, mode: String, n: int, secs: float, level: int) -> Dictionary:
	var time := 0.0
	var thrown := 0
	var short := 0
	var shots := 0
	var single := 0
	var many := 0
	var gaps: Array[float] = []
	var metres: Array[float] = []
	var fast := 0
	var steps := 0
	for k in n:
		var w := GameWorld.new()
		w.rng.seed = 40 + k
		var me := k % 2
		var mine := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "boxe")
		var foe := _foe(w, type)
		var e := FightEngine.new()
		e.setup(mine if me == 0 else foe, foe if me == 0 else mine, 3, false, w.rng, {"narrate": true})
		e.set_level(level)
		e.begin_round()
		e.play_rules = true
		e.set_control(me)
		var mind := {}
		var last := -10.0
		var size := 0
		var seen := 0
		while e.round_live and e.t < secs and not e.finished:
			var cmd := _play(mode, e, mind)
			var armed: String = e._pilot._preparing
			e.direct_step(DT, cmd[0], cmd[1])
			if e.pos == "solto":
				shots += int(e._pilot._preparing == "queda" and armed != "queda")
				metres.append(e._pilot._step.metres(e.direct_range))
				steps += 1
				fast += int((e._pilot._step.floor_speed[1 - me] as Vector2).length() > 0.95)
			while seen < e.beats.size():
				var b: Dictionary = e.beats[seen]
				seen += 1
				if String(b.type) != "golpe" or int(b.side) == me or String(b.pos) != "solto":
					continue
				thrown += 1
				short += int(not b.hit and e._pilot._striking.short_of_target(e, 1 - me, String(b.k), String(b.z)))
				if e.t - last <= 1.15:
					gaps.append(e.t - last)
					size += 1
				else:
					single += int(size == 1)
					many += int(size > 1)
					size = 1
				last = e.t
		single += int(size == 1)
		many += int(size > 1)
		time += e.t
	gaps.sort()
	metres.sort()
	return {"volume": thrown / time * 60.0, "series": float(many) / maxi(1, many + single), "entre": gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0,
		"curto": float(short) / maxi(1, thrown), "metros": metres[metres.size() / 2], "longe": metres[metres.size() * 9 / 10],
		"quedas": shots / time * 900.0, "depressa": float(fast) / maxi(1, steps)}
