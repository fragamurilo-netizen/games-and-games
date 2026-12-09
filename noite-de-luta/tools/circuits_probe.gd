extends SceneTree
## Sonda dos circuitos (1.25): quem luta em cada camada. Mede quantas lutas do regional têm os
## dois lutadores do país do evento (ou da região), quantas do continental são da confederação,
## os países que recebem o continental e o preenchimento dos cards.
## godot --headless --path . --script res://tools/circuits_probe.gd -- [--weeks=30] [--nation=BRA]


func _initialize() -> void:
	var weeks := 30
	var nation := "BRA"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--nation="):
			nation = a.substr(9)
	var cities: Array = DataDB.cities(nation)
	var w := Career.new_career("Equipe Sonda", "SND", nation, String((cities[0] as Array)[0]), Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	var w0 := w.week
	for _i in weeks:
		Career.advance_week(w, true)
	var st := {}
	var hosts := {}
	var home_reg := 0
	var reg := 0
	for ev: FightEvent in w.events.values():
		if ev.week < w0 + 3 or ev.week >= w.week or ev.kind != "":
			continue
		var t := ev.tier
		st["ev%d" % t] = int(st.get("ev%d" % t, 0)) + 1
		st["slots%d" % t] = int(st.get("slots%d" % t, 0)) + ev.slots
		if t == 1:
			var k := Promotions.org_key(w, ev)
			hosts["%s:%s" % [k, ev.nation]] = int(hosts.get("%s:%s" % [k, ev.nation], 0)) + 1
		if t == 0:
			reg += 1
			home_reg += 1 if ev.nation == nation else 0
		for b: Bout in Card.bouts(w, ev):
			st["b%d" % t] = int(st.get("b%d" % t, 0)) + 1
			var fa := w.fighter(b.a)
			var fb := w.fighter(b.b)
			for f: Fighter in [fa, fb]:
				if f == null:
					continue
				var same := f.nation == ev.nation
				var conf := Promotions.circuit_of(f) == Promotions.circuit_of_nation(ev.nation)
				st["f%d" % t] = int(st.get("f%d" % t, 0)) + 1
				if same:
					st["nat%d" % t] = int(st.get("nat%d" % t, 0)) + 1
				if conf:
					st["conf%d" % t] = int(st.get("conf%d" % t, 0)) + 1
	for t in [0, 1, 2]:
		var f := float(maxi(1, int(st.get("f%d" % t, 0))))
		print("camada %d: %d noites, %d/%d lutas (%.0f%% cheio), do país %.0f%%, da região %.0f%%" % [t, int(st.get("ev%d" % t, 0)), int(st.get("b%d" % t, 0)), int(st.get("slots%d" % t, 0)), 100.0 * float(st.get("b%d" % t, 0)) / maxf(1.0, float(st.get("slots%d" % t, 0))), 100.0 * float(st.get("nat%d" % t, 0)) / f, 100.0 * float(st.get("conf%d" % t, 0)) / f])
	print("regionais no país da academia: %d de %d" % [home_reg, reg])
	var hk: Array = hosts.keys()
	hk.sort()
	print("sedes do continental: ", ", ".join(hk.map(func(k: String) -> String: return "%s=%d" % [k, hosts[k]])))
	quit()
