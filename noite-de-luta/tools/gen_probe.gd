extends SceneTree
## Sonda do gerador de lutadores contra a vida real: idade, altura, envergadura, peso de verdade,
## cartel, métodos de vitória, invictos, canhotos, estreia, países e artes de base, por faixa do
## ranking e por categoria. Os números de referência (UFC 2024-2025) ficam em `GenReal`.
## godot --headless --path . --script res://tools/gen_probe.gd -- [--seed=2027] [--weeks=0]


func _initialize() -> void:
	var sd := 2027
	var weeks := 0
	var list := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			sd = int(a.substr(7))
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--list="):
			list = int(a.substr(7))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, sd)
	for _i in weeks:
		Career.advance_week(w, true)
	var yr := w.year()
	var mo := w.month()
	var act: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired)
	var tiers := {"top15": [], "16-50": [], "resto": [], "amador": []}
	for div: String in w.rankings:
		var lst: Array = w.rankings[div]
		for i in lst.size():
			var f: Fighter = w.fighter(int(lst[i]))
			if f == null or f.retired:
				continue
			tiers["top15" if i < 16 else ("16-50" if i < 50 else "resto")].append(f)
	for f: Fighter in act:
		if not f.is_pro():
			tiers["amador"].append(f)
	print("ativos %d" % act.size())
	for t: String in tiers:
		_tier(t, tiers[t], yr, mo)
	print("\n== POR CATEGORIA (profissionais)")
	print("div   n  idade  alt   env-alt  kg+%  KO%w  SUB%w DEC%w  lutas  canh%")
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var arr: Array = act.filter(func(f: Fighter) -> bool: return f.division == div and f.is_pro())
		_div_line(div, arr, yr, mo, float(d["limit_kg"]))
	_nat(tiers["top15"], "TOP 15")
	_nat(act.filter(func(f: Fighter) -> bool: return f.is_pro()), "PROFISSIONAIS")
	_bases(act.filter(func(f: Fighter) -> bool: return f.is_pro()))
	if list > 0:
		print("\n== AMOSTRA")
		var ids: Array = w.fighters.keys()
		ids.sort()
		for i in range(0, ids.size(), maxi(1, ids.size() / list)):
			var f: Fighter = w.fighters[ids[i]]
			if f.retired:
				continue
			var r := w.rank_of(f)
			print("%-28s %s %-4s %2d anos %3dcm env %3d %5.1fkg  %-9s %-14s %-16s nível %d  rk %d  seq %+d" % [f.display_name(), f.nation, f.division,
				f.age(yr, mo), f.height_cm, f.reach_cm, f.natural_kg, f.record_text(), f.path, f.base, f.level(), r, f.streak])
	quit()


func _mean(arr: Array, fn: Callable) -> float:
	if arr.is_empty():
		return 0.0
	var s := 0.0
	for x in arr:
		s += float(fn.call(x))
	return s / arr.size()


func _sd(arr: Array, fn: Callable) -> float:
	var m := _mean(arr, fn)
	var s := 0.0
	for x in arr:
		s += pow(float(fn.call(x)) - m, 2.0)
	return sqrt(s / maxf(1.0, arr.size()))


func _tier(name: String, arr: Array, yr: int, mo: int) -> void:
	if arr.is_empty():
		return
	var age := func(f: Fighter) -> float: return f.age(yr, mo)
	var n := func(f: Fighter) -> float: return f.fights()
	var wr := func(f: Fighter) -> float: return float(f.record["w"]) / maxf(1.0, f.fights())
	var und := arr.filter(func(f: Fighter) -> bool: return f.is_pro() and int(f.record["l"]) == 0).size()
	var wins := _sum(arr, "w")
	var fin := (_sum(arr, "ko_w") + _sum(arr, "sub_w")) / maxf(1.0, wins)
	var lv := func(f: Fighter) -> float: return f.level()
	var pot := func(f: Fighter) -> float: return f.potential - f.level()
	var deb := func(f: Fighter) -> float: return f.age(yr, mo) - f.fights() / 2.4
	var ages: Array = arr.map(age)
	ages.sort()
	print("\n== %s (%d)  idade %.1f±%.1f [p10 %d p90 %d]  lutas %.1f±%.1f  V%% %.0f  invictos %.1f%%  finaliza %.0f%% das vitórias  nível %.1f  pot+ %.1f  estreia~%.1f  cartel médio %.1f-%.1f" % [
		name, arr.size(), _mean(arr, age), _sd(arr, age), ages[int(ages.size() * 0.1)], ages[int(ages.size() * 0.9)],
		_mean(arr, n), _sd(arr, n), 100.0 * _mean(arr, wr), 100.0 * und / arr.size(), 100.0 * fin, _mean(arr, lv), _mean(arr, pot), _mean(arr, deb),
		_sum(arr, "w") / arr.size(), _sum(arr, "l") / arr.size()])
	var paths := {}
	for f: Fighter in arr:
		paths[f.path] = int(paths.get(f.path, 0)) + 1
	print("   caminhos: ", paths)


func _sum(arr: Array, k: String) -> float:
	var s := 0.0
	for f: Fighter in arr:
		s += float(f.record.get(k, 0))
	return s


func _div_line(div: String, arr: Array, yr: int, mo: int, lim: float) -> void:
	var wins := maxf(1.0, _sum(arr, "w"))
	print("%-5s %3d  %4.1f  %5.1f  %+4.1f  %4.1f  %4.0f  %4.0f  %4.0f   %4.1f  %4.0f" % [div, arr.size(),
		_mean(arr, func(f: Fighter) -> float: return f.age(yr, mo)),
		_mean(arr, func(f: Fighter) -> float: return f.height_cm),
		_mean(arr, func(f: Fighter) -> float: return f.reach_cm - f.height_cm),
		_mean(arr, func(f: Fighter) -> float: return 100.0 * (f.natural_kg / lim - 1.0)),
		100.0 * _sum(arr, "ko_w") / wins, 100.0 * _sum(arr, "sub_w") / wins, 100.0 * _sum(arr, "dec_w") / wins,
		_mean(arr, func(f: Fighter) -> float: return f.fights()),
		100.0 * arr.filter(func(f: Fighter) -> bool: return f.southpaw).size() / maxf(1.0, arr.size())])


func _nat(arr: Array, title: String) -> void:
	var c := {}
	for f: Fighter in arr:
		c[f.nation] = int(c.get(f.nation, 0)) + 1
	var ks: Array = c.keys()
	ks.sort_custom(func(a, b) -> bool: return int(c[a]) > int(c[b]))
	var s := ""
	for k in ks.slice(0, 16):
		s += "%s %.1f%%  " % [k, 100.0 * c[k] / arr.size()]
	print("\n== PAÍSES %s (%d países): %s" % [title, ks.size(), s])


func _bases(arr: Array) -> void:
	var c := {}
	for f: Fighter in arr:
		c[f.base] = int(c.get(f.base, 0)) + 1
	var ks: Array = c.keys()
	ks.sort_custom(func(a, b) -> bool: return int(c[a]) > int(c[b]))
	var s := ""
	for k in ks.slice(0, 20):
		s += "%s %.1f%%  " % [k, 100.0 * c[k] / arr.size()]
	print("\n== BASES: %s" % s)
