extends SceneTree
## Como cada peso e cada tipo de lutador se comporta no motor, na mesma régua do UFCStats.
## godot --headless --path . --script res://tools/comportamento_probe.gd -- --n=120 --seed=11 [--parte=0/4] [--saida=arquivo.json]
## Uma linha por peso e uma por estilo de jogo: volume, precisão, distância, clinch, chão, quedas,
## controle, finalizações, knockdowns e como a luta acaba. Os números reais ficam em
## tools/comportamento_real.json (UFCStats, 2014 a 2026) e a leitura em docs/COMPORTAMENTO_REAL.md.
## `--parte=k/m` corre uma fatia das categorias e `--pesos=F52,F57` só as pedidas. Somar as fatias: tools/comportamento.py.
## `--real` luta com o elenco do UFC no Mundo real em vez de atletas gerados.

const SUMS := ["sig_att", "sig_land", "head", "body", "legs", "td_att", "td", "sub_att", "ctrl", "kd"]

var acc := {}
## Elenco do UFC no Mundo real, do melhor para o pior (com `--real`).
var real := {}


func add(group: String, key: String, v: float = 1.0) -> void:
	var g: Dictionary = acc.get_or_add(group, {})
	g[key] = float(g.get(key, 0.0)) + v


func _initialize() -> void:
	var n := 120
	var seed_v := 11
	var part := 0
	var parts := 1
	var out := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--parte="):
			part = int(a.substr(8).get_slice("/", 0))
			parts = int(a.substr(8).get_slice("/", 1))
		elif a.begins_with("--saida="):
			out = a.substr(8)
		elif a.begins_with("--pesos="):
			only = a.substr(8).split(",", false)
	var w: GameWorld
	if "--real" in OS.get_cmdline_user_args():
		# Os atletas do Mundo real contra gente da mesma altura no ranking, no lugar dos inventados.
		RealWorld.pending = true
		w = Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
		for f: Fighter in w.fighters.values():
			if f.is_pro() and not f.retired and Promotions.on_roster(w, f):
				(real.get_or_add(f.division, []) as Array).append(f)
		for div: String in real:
			(real[div] as Array).sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.rating > b.rating)
	else:
		w = GameWorld.new()
	w.rng.seed = seed_v + part * 101
	var half := {"gas": 0.5, "cut": 0.5, "tac": 0.5, "men": 0.5}
	var divs := DataDB.divisions().filter(func(d: Dictionary) -> bool: return only.is_empty() or String(d["id"]) in only)
	for di in divs.size():
		if di % parts != part:
			continue
		var d: Dictionary = divs[di]
		for i in n:
			_fight(w, d, 5 if i % 8 == 0 else 3, half)
	if out != "":
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string(JSON.stringify(acc))
		file.close()
	else:
		print("RAW ", JSON.stringify(acc))
	quit()


func _fight(w: GameWorld, d: Dictionary, rounds: int, half: Dictionary) -> void:
	var div := String(d["id"])
	var lvl := w.rng.randf_range(58.0, 84.0)
	var pair: Array[Fighter] = [FighterGenerator.make(w, div, lvl + w.rng.randf_range(-5.0, 5.0)),
		FighterGenerator.make(w, div, lvl + w.rng.randf_range(-5.0, 5.0))]
	if not real.is_empty():
		var list: Array = real.get(div, [])
		if list.size() < 8:
			return
		var k := w.rng.randi_range(0, list.size() - 1)
		pair = [list[k], list[posmod(k + w.rng.randi_range(1, 7), list.size())]]
	var style := [Archetype.of(pair[0]), Archetype.of(pair[1])]
	var e := FightEngine.new()
	e.setup(pair[0], pair[1], rounds, false, w.rng, {"narrate": false, "ko": float(d["ko"]), "adjustments": true, "corner": [half, half]})
	# Tempo e golpes em cada fase, lidos antes e depois de cada passo.
	var phase := [{}, {}]
	while not e.is_over():
		e.begin_round()
		while true:
			var was := e.pos
			var far := e.dist
			var fence := e.cage
			var shift := e.movement
			var who := e.mover
			var t0 := e.t
			var a0 := [int(e.s[0].total.sig_att), int(e.s[1].total.sig_att)]
			var on := e.step_round()
			var dt := e.t - t0
			for side in 2:
				var ph: Dictionary = phase[side]
				ph["s_" + was] = float(ph.get("s_" + was, 0.0)) + dt
				ph["a_" + was] = float(ph.get("a_" + was, 0.0)) + int(e.s[side].total.sig_att) - int(a0[side])
				if was == "solto":
					ph["d%d" % far] = float(ph.get("d%d" % far, 0.0)) + dt
					if fence:
						ph["grade"] = float(ph.get("grade", 0.0)) + dt
					if side == who:
						ph["mv_" + shift] = float(ph.get("mv_" + shift, 0.0)) + dt
			if not on:
				break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			if not e.finished:
				for side in 2:
					e.apply_corner(side)
	var res := e.finalize()
	var m := String(res.method)
	if m == "TKO":
		m = "KO"
	if m not in ["KO", "FIN", "DEC", "EMP"]:
		return
	var last := int(res.round)
	var secs := 300.0 * (last - 1) + float(res.time)
	var won := int(res.winner)
	for side in 2:
		var groups := ["peso:" + div, "tipo:" + String(style[side]), "par:%s>%s" % [_family(style[side]), _family(style[1 - side])], "sexo:" + div.left(1)]
		for g: String in groups:
			add(g, "n")
			add(g, "secs", secs)
			add(g, "m_" + m)
			add(g, "kd_" + m, float(e.s[side].total.kd))
			for k: String in SUMS:
				add(g, k, float(e.s[side].total[k]))
				add(g, "o_" + k, float(e.s[1 - side].total[k]))
			for k: String in phase[side]:
				add(g, k, float(phase[side][k]))
			if won == side:
				add(g, "win")
				add(g, "w_" + m)
			elif won == 1 - side:
				add(g, "l_" + m)
		if m in ["DEC", "EMP"] and e.round_stats.size() == rounds:
			for r in rounds:
				var rs: Dictionary = e.round_stats[r][side]
				var key := "dec%d:%s" % [rounds, div]
				add(key, "n%d" % (r + 1))
				for k: String in ["sig_att", "sig_land", "legs", "td_att", "ctrl", "kd"]:
					add(key, "%s%d" % [k, r + 1], float(rs[k]))
	_situations(w, e, pair, res, m, rounds)
	# Fim por round entre as lutas de três rounds ainda vivas.
	if rounds == 3:
		for r in last:
			add("vivas:" + div, "r%d" % (r + 1))
		if m in ["KO", "FIN"]:
			add("vivas:" + div, "%s%d" % [m, last])
			if m == "KO" and last == 1 and float(res.time) <= 60.0:
				add("vivas:" + div, "KO_min1")


## Quem está na frente, quem derrubou, quem sofreu knockdown e quem é mais velho: o que cada um faz no round seguinte.
## Quem levou o round sai da conta de docs/COMPORTAMENTO_REAL.md (golpes certos, knockdown, queda, controle).
func _situations(w: GameWorld, e: FightEngine, pair: Array[Fighter], res: Dictionary, m: String, rounds: int) -> void:
	var last := int(res.round)
	var won := int(res.winner)
	for side in 2:
		var ahead := 0
		var age := w.age_of(pair[side])
		for r in mini(last, e.round_stats.size()):
			var me: Dictionary = e.round_stats[r][side]
			var you: Dictionary = e.round_stats[r][1 - side]
			var groups := ["idade:%s" % ("ate_27" if age <= 27 else ("28_30" if age <= 30 else ("31_33" if age <= 33 else ("34_36" if age <= 36 else "37_mais"))))]
			if rounds == 3 and r == 2:
				groups.append("frente:%d" % ahead)
			if r in [1, 2]:
				var old: Dictionary = e.round_stats[r - 1][side]
				var hit: Dictionary = e.round_stats[r - 1][1 - side]
				groups.append("kd_sofrido:%s" % ("sim" if int(hit.kd) > 0 else "nao"))
				groups.append("queda:%s" % ("derrubou" if int(old.td) > 0 else ("errou" if int(old.td_att) > 0 else "nao_tentou")))
				var body := int(hit.body)
				groups.append("corpo:%s" % ("0_1" if body <= 1 else ("2_4" if body <= 4 else ("5_8" if body <= 8 else ("9_14" if body <= 14 else "15_mais")))))
			if not real.is_empty():
				groups.append("atleta:%s" % pair[side].display_name())
			if not real.is_empty():
				_athlete(pair[side], me, r, rounds)
			for g: String in groups:
				add(g, "n")
				add(g, "min", (float(res.time) if r == last - 1 else 300.0) / 60.0)
				for k: String in ["sig_att", "sig_land", "td_att", "td", "ctrl", "kd", "sub_att", "legs", "body"]:
					add(g, k, float(me[k]))
				if r == last - 1 and m == "KO":
					add(g, "ganha_ko" if won == side else "leva_ko")
				if r == last - 1:
					add(g, "fim")
					add(g, "vence", float(won == side))
			var edge := float(me.sig_land) - float(you.sig_land) + 8.0 * (float(me.kd) - float(you.kd)) + (float(me.ctrl) - float(you.ctrl)) / 8.0 + 2.0 * (float(me.td) - float(you.td))
			ahead += int(edge > 0.0)


static func _family(id: String) -> String:
	match id:
		"pressao", "contragolpe", "nocauteador", "distancia", "sprawl", "brigador":
			return "trocador"
		"pressao_chao", "controle":
			return "agarrador"
		"finalizador":
			return "finalizador"
	return "misto"


## O hábito medido no UFC ao lado do que ele fez no jogo, para `tools/comportamento.py --atletas` comparar um a um.
func _athlete(who: Fighter, me: Dictionary, r: int, _rounds: int) -> void:
	var g := "atleta:" + who.display_name()
	var c := Conduta.luta(who)
	for k: String in ["volume", "quedas", "fin", "controle", "perna", "corpo", "inicio", "fim"]:
		add(g, "u_" + k, float(c[k]))
	add(g, "u_n", float(c["n"]))
	if r == 0 or r >= 2:
		add(g, "r1_att" if r == 0 else "r3_att", float(me.sig_att))
		add(g, "r1_n" if r == 0 else "r3_n")
