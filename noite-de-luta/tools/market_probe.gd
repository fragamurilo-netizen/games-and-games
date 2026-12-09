extends SceneTree
## Sonda do mercado (1.25): quantos agentes livres há do país da academia no começo e depois
## de N semanas. godot --headless --path . --script res://tools/market_probe.gd -- [--nation=BRA] [--weeks=26]


func _count(w: GameWorld, home: String) -> String:
	var y := w.year()
	var m := w.month()
	var by := {}
	for f: Fighter in w.fighters.values():
		if f.retired or f.team_id >= 0:
			continue
		var st := String(f.stage(y, m))
		var k := st + ("/terra" if f.nation == home else "/fora")
		by[k] = int(by.get(k, 0)) + 1
	var out := []
	for k in by.keys():
		out.append("%s=%d" % [k, by[k]])
	out.sort()
	return " ".join(out)


func _initialize() -> void:
	var nation := "BRA"
	var weeks := 26
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nation="):
			nation = a.substr(9)
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var cities: Array = DataDB.cities(nation)
	var city := String((cities[0] as Array)[0]) if not cities.is_empty() else ""
	var w := Career.new_career("Equipe Sonda", "SND", nation, city, Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	print("início ", nation, ": ", _count(w, nation))
	for _i in weeks:
		Career.advance_week(w, true)
	print("semana ", weeks, ": ", _count(w, nation))
	quit()
