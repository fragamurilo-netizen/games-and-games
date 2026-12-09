extends SceneTree
## Sonda dos atributos: como eles se distribuem por categoria, sexo, idade e arte, quanto cada
## lutador é "pontudo" e como a carreira anda (ganho por ano dos jovens, queda dos veteranos).
## godot --headless --path . --script res://tools/attr_probe.gd -- [--weeks=0] [--seed=2027]

const K := ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa", "queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "def_finalizacao", "forca", "velocidade", "cardio", "queixo", "coracao", "qi"]


func _initialize() -> void:
	var weeks := 0
	var sd := 2027
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			sd = int(a.substr(7))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, sd)
	var snap0 := {}
	for f: Fighter in w.fighters.values():
		snap0[f.id] = [f.level(), f.attrs.duplicate(), f.age(w.year(), w.month())]
	for _i in weeks:
		Career.advance_week(w, true)
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired)
	print("ativos %d semanas %d" % [act.size(), weeks])
	_by_div(w, act)
	_by_age(w, act.filter(func(f: Fighter) -> bool: return f.is_pro()))
	_by_family(act)
	_spikes(act)
	_body(act)
	if weeks > 0:
		_growth(w, snap0, weeks)
	quit()


func _m(arr: Array, k: String) -> float:
	if arr.is_empty():
		return 0.0
	var s := 0.0
	for f: Fighter in arr:
		s += f.level() if k == "lvl" else f.a(k)
	return s / arr.size()


func _row(label: String, arr: Array, keys: Array) -> String:
	var t := "%-14s n=%4d" % [label, arr.size()]
	for k: String in keys:
		t += " %s=%5.1f" % [k.substr(0, 5), _m(arr, k)]
	return t


func _by_div(w: GameWorld, act: Array) -> void:
	print("\n== CATEGORIA (profissionais) ==")
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var arr := act.filter(func(f: Fighter) -> bool: return f.division == div and f.is_pro())
		print(_row(div, arr, ["lvl", "potencia", "velocidade", "cardio", "forca", "queixo", "movimentacao"]))


func _by_age(w: GameWorld, pros: Array) -> void:
	print("\n== IDADE (profissionais) ==")
	for b: Array in [[18, 22], [23, 25], [26, 28], [29, 31], [32, 34], [35, 37], [38, 45]]:
		var arr := pros.filter(func(f: Fighter) -> bool:
			var a := f.age(w.year(), w.month())
			return a >= int(b[0]) and a <= int(b[1]))
		print(_row("%d-%d" % b, arr, ["lvl", "velocidade", "cardio", "potencia", "queixo", "qi", "maos"]))


func _by_family(act: Array) -> void:
	print("\n== ARTE DE BASE ==")
	var by := {}
	for f: Fighter in act:
		if not by.has(f.base):
			by[f.base] = []
		by[f.base].append(f)
	for b: String in by:
		var arr: Array = by[b]
		if arr.size() < 20:
			continue
		print(_row(b, arr, ["lvl", "maos", "chutes", "queda", "finalizacao", "por_baixo", "forca"]))


func _spikes(act: Array) -> void:
	print("\n== FORMA DO LUTADOR ==")
	var sd := 0.0
	var top90 := 0
	var low30 := 0
	var spread := 0.0
	var top := act.filter(func(f: Fighter) -> bool: return f.level() >= 75)
	for f: Fighter in act:
		var vals: Array = []
		for k: String in K:
			vals.append(f.a(k))
		var mu := 0.0
		for v: float in vals:
			mu += v
		mu /= vals.size()
		var var_ := 0.0
		for v: float in vals:
			var_ += (v - mu) * (v - mu)
		sd += sqrt(var_ / vals.size())
		spread += vals.max() - vals.min()
	for f: Fighter in top:
		for k: String in K:
			if f.a(k) >= 90:
				top90 += 1
				break
		for k: String in K:
			if f.a(k) < 45:
				low30 += 1
				break
	print("desvio médio entre atributos do mesmo lutador %.1f, amplitude média %.1f" % [sd / act.size(), spread / act.size()])
	print("nível 75+: %d; com algum atributo 90+ %d; com algum abaixo de 45 %d" % [top.size(), top90, low30])
	# Casos estranhos
	var odd := 0
	for f: Fighter in act:
		if f.base == "boxe" and f.a("chutes") > f.a("maos"):
			odd += 1
	print("boxeadores que chutam melhor do que socam: %d" % odd)
	var hw_fast := act.filter(func(f: Fighter) -> bool: return f.division == "M120" and f.a("velocidade") > 80).size()
	var fly_power := act.filter(func(f: Fighter) -> bool: return f.division == "M57" and f.a("potencia") > 80).size()
	print("pesados com velocidade 80+: %d; moscas com potência 80+: %d" % [hw_fast, fly_power])


func _body(act: Array) -> void:
	print("\n== CORPO x ATRIBUTO (correlação) ==")
	for pair: Array in [["reach", "chutes"], ["reach", "maos"], ["reach", "defesa"], ["height", "forca"], ["kg", "forca"], ["kg", "potencia"]]:
		var xs: Array = []
		var ys: Array = []
		for f: Fighter in act:
			if not f.is_pro():
				continue
			var hm := float(FighterGenerator.HEIGHT.get(f.division, 176))
			var x := 0.0
			match String(pair[0]):
				"reach": x = f.reach_cm - f.height_cm
				"height": x = f.height_cm - hm
				"kg": x = f.natural_kg / float(DataDB.division(f.division).get("limit_kg", 70.0))
			xs.append(x)
			ys.append(f.a(String(pair[1])))
		print("%s x %s: %.2f" % [pair[0], pair[1], _corr(xs, ys)])


func _corr(xs: Array, ys: Array) -> float:
	var n := xs.size()
	var mx := 0.0
	var my := 0.0
	for i in n:
		mx += xs[i]
		my += ys[i]
	mx /= n
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	var syy := 0.0
	for i in n:
		sxy += (xs[i] - mx) * (ys[i] - my)
		sxx += (xs[i] - mx) * (xs[i] - mx)
		syy += (ys[i] - my) * (ys[i] - my)
	return sxy / sqrt(maxf(0.0001, sxx * syy))


func _growth(w: GameWorld, snap0: Dictionary, weeks: int) -> void:
	print("\n== EVOLUÇÃO EM %d SEMANAS (quem existia no começo) ==" % weeks)
	var yrs := weeks / 52.0
	for b: Array in [[18, 21], [22, 24], [25, 27], [28, 30], [31, 33], [34, 36], [37, 45]]:
		var n := 0
		var dl := 0.0
		var dk := {}
		for id in snap0:
			var f: Fighter = w.fighter(int(id))
			if f == null or f.retired:
				continue
			var a0 := int(snap0[id][2])
			if a0 < int(b[0]) or a0 > int(b[1]):
				continue
			n += 1
			dl += f.level() - int(snap0[id][0])
			for k: String in ["maos", "queda", "finalizacao", "forca", "velocidade", "cardio", "queixo", "qi"]:
				dk[k] = float(dk.get(k, 0.0)) + f.a(k) - float((snap0[id][1] as Dictionary).get(k, 40.0))
		if n == 0:
			continue
		var t := "idade %d-%d n=%4d nível/ano %+.2f |" % [b[0], b[1], n, dl / n / yrs]
		for k: String in dk:
			t += " %s %+.1f" % [k.substr(0, 5), float(dk[k]) / n / yrs]
		print(t)
