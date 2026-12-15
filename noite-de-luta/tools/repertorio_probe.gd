extends SceneTree
## Fidelidade do repertório individual (RealRep): os atletas reais com seis lutas ou mais no
## UFC lutam no motor contra adversários da mesma categoria, e a sonda compara, atleta a atleta,
## o que o jogo produz com os números do UFCStats: ritmo, alvos (cabeça, corpo, perna), quedas,
## finalizações tentadas, controle e knockdowns. Mostra a correlação de cada medida no elenco
## (1 = o jogo ordena os atletas igual à vida real; 0 = nenhuma relação).
## godot --headless --path . --script res://tools/repertorio_probe.gd [-- --lutas=10 --min=6 --nomes]
## Não usa RealRep para escolher nem para medir, então roda também numa versão anterior.

const REAL_REP := "res://data/world/repertorio_real.json"


func _initialize() -> void:
	var per := 10
	var min_n := 6
	var names := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lutas="):
			per = int(a.substr(8))
		elif a.begins_with("--min="):
			min_n = int(a.substr(6))
		elif a == "--nomes":
			names = true
	var rep: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REAL_REP))
	var sample: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/ufc_sample.json"))
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_div := {}
	var chosen: Array = []
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f):
			continue
		(by_div.get_or_add(f.division, []) as Array).append(f)
		var id := String(f.vida.get("ufcstats", ""))
		if rep.has(id) and sample.has(id) and int((sample[id] as Dictionary).get("n", 0)) >= min_n:
			chosen.append(f)
	chosen.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2027
	var keys := ["ritmo", "cabeca", "corpo", "perna", "quedas", "finalizacoes", "controle", "knockdowns"]
	var real := {}
	var game := {}
	for k: String in keys:
		real[k] = []
		game[k] = []
	var e := FightEngine.new()
	for f: Fighter in chosen:
		var pool: Array = by_div[f.division]
		var acc := {"s": 0.0, "sig_att": 0.0, "head": 0.0, "body": 0.0, "legs": 0.0, "td_att": 0.0, "sub_att": 0.0, "ctrl": 0.0, "kd": 0.0}
		for n in per:
			var o: Fighter = pool[rng.randi() % pool.size()]
			while o == f:
				o = pool[rng.randi() % pool.size()]
			var r := RandomNumberGenerator.new()
			r.seed = hash([f.id, o.id, n, "repertorio"])
			e.setup(f, o, 3, false, r, {"narrate": false})
			var res := e.run_all()
			var st: Dictionary = (res["stats"] as Array)[0]
			acc.s += (float(res.round) - 1.0) * 300.0 + float(res.time)
			for k: String in ["sig_att", "head", "body", "legs", "td_att", "sub_att", "ctrl", "kd"]:
				acc[k] += float(st.get(k, 0.0))
		var land: float = maxf(1.0, acc.head + acc.body + acc.legs)
		var mins: float = acc.s / 60.0
		game.ritmo.append(acc.sig_att / mins)
		game.cabeca.append(acc.head / land)
		game.corpo.append(acc.body / land)
		game.perna.append(acc.legs / land)
		game.quedas.append(acc.td_att / mins * 15.0)
		game.finalizacoes.append(acc.sub_att / mins * 15.0)
		game.controle.append(acc.ctrl / acc.s)
		game.knockdowns.append(acc.kd / mins * 15.0)
		var d: Dictionary = sample[String(f.vida.ufcstats)]
		var z: Array = rep[String(f.vida.ufcstats)]["z"]
		var rm := float(d.s) / 60.0
		real.ritmo.append(float(d.sig_att) / rm)
		real.cabeca.append(float(z[0]))
		real.corpo.append(float(z[1]))
		real.perna.append(float(z[2]))
		real.quedas.append(float(d.td_att) / rm * 15.0)
		real.finalizacoes.append(float(d.sub) / rm * 15.0)
		real.controle.append(float(d.ctrl) / float(d.s))
		real.knockdowns.append(float(d.kd) / rm * 15.0)
		if names:
			print("%-26s ritmo %4.1f/%4.1f  perna %3d%%/%3d%%  quedas %3.1f/%3.1f  final. %3.1f/%3.1f" % [f.display_name(),
				real.ritmo.back(), game.ritmo.back(), roundi(real.perna.back() * 100.0), roundi(game.perna.back() * 100.0),
				real.quedas.back(), game.quedas.back(), real.finalizacoes.back(), game.finalizacoes.back()])
	print("repertorio_probe: %d atletas, %d lutas cada" % [chosen.size(), per])
	var total := 0.0
	for k: String in keys:
		var c := _corr(real[k], game[k])
		total += c
		print("  %-13s correlação %5.2f   média real %6.2f   média jogo %6.2f" % [k, c, _mean(real[k]), _mean(game[k])])
	print("  média das correlações %.2f" % (total / keys.size()))
	quit(0)


func _mean(a: Array) -> float:
	var s := 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, a.size())


## Correlação de postos (Spearman): só a ordem importa, não a escala do jogo.
func _corr(a: Array, b: Array) -> float:
	var ra := _ranks(a)
	var rb := _ranks(b)
	var ma := _mean(ra)
	var mb := _mean(rb)
	var num := 0.0
	var da := 0.0
	var db := 0.0
	for i in ra.size():
		num += (ra[i] - ma) * (rb[i] - mb)
		da += pow(ra[i] - ma, 2)
		db += pow(rb[i] - mb, 2)
	return num / maxf(1e-9, sqrt(da * db))


func _ranks(a: Array) -> Array:
	var idx: Array = range(a.size())
	idx.sort_custom(func(x: int, y: int) -> bool: return a[x] < a[y])
	var r: Array = []
	r.resize(a.size())
	for n in idx.size():
		r[idx[n]] = float(n)
	return r
