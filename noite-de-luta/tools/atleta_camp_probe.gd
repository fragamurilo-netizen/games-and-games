extends SceneTree
## Confere o camp do modo Atleta: quatro jeitos de treinar em camps de 8, 5 e 2 semanas.
## godot --headless --script res://tools/atleta_camp_probe.gd -- [--semente=3] [--log]
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")


func _init() -> void:
	_run.call_deferred()


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return fallback


func _run() -> void:
	RealWorld.pending = false
	MirrorWorld.pending = false
	var w := WorldGenerator.generate(20270 + int(arg("semente", "3")))
	var f: Fighter = null
	for c: Fighter in w.fighters.values():
		if c.division in ["M70", "M77"] and c.is_pro() and Mode.eligible(c) and w.age_of(c) <= 29 and c.fights() >= 5 and c.team_id >= 0 and c.injury.is_empty() and c.bout_id < 0:
			if f == null or c.level() > f.level():
				f = c
	w.role = "atleta"
	Mode.begin(w, f)
	var opp: Fighter = null
	for o: Fighter in w.in_division(f.division):
		if o.id != f.id and not o.retired and o.bout_id < 0 and (opp == null or absi(o.level() - f.level()) < absi(opp.level() - f.level())):
			opp = o
	print(f.display_name(), " ", f.level(), " ", f.division, " x ", opp.display_name(), " ", opp.level(), "  anda com ", snappedf(WeightPlan.walk_kg(f), 0.1))
	var bad := 0
	for weeks: int in [8, 5, 2]:
		for how: String in ["tecnico", "jogado", "folga", "exagero"]:
			w.athlete.erase("rt")
			f.camp = {}
			f.condition = 88.0
			f.injury = {}
			w.user_team().balance = 90000.0
			var b := Bout.new()
			b.id = w.new_id()
			b.a = f.id
			b.b = opp.id
			b.division = f.division
			b.rounds = 3
			b.week = w.week + weeks
			b.status = "marcada"
			w.bouts[b.id] = b
			f.bout_id = b.id
			Camp.ensure(w, f)
			Rt.reset_plan(w, f)
			if how == "jogado":
				var rows := Rt.partners(w, f)
				rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.fit) > float(y.fit))
				if not rows.is_empty():
					Rt.set_partner(w, f, (rows[0].f as Fighter).id, float(rows[0].cost) > 0.0)
			var was := w.week
			var line := ""
			while w.week < b.week:
				var p := Rt.plan(w, f)
				var s := Rt.state(w, f)
				match how:
					"jogado":
						for k: String in ["saco", "sparring", "video"]:
							Rt.played(w, f, k, 0.9)
					"folga":
						for d in 6:
							for i in 2:
								Rt.set_session(w, f, d, i, "solto" if i == 0 else "off")
					"exagero":
						s["hit"] = 2
						for d in 6:
							Rt.set_session(w, f, d, 0, "spar")
							Rt.set_session(w, f, d, 1, "tiro")
				var row := Rt.close_week(w, f)
				s = Rt.state(w, f)
				line += "%d:%.2f/%.1f " % [b.week - w.week, float(row.form), Rt.strain(s)]
				w.week += 1
				if p.is_empty():
					bad += 1
			var n := Rt.night(w, f)
			var m := Rt.mods(w, f, opp, b)
			var sum := 0.0
			for k: String in m:
				sum += float(m[k])
			print("%d sem %-8s forma %.2f  cansaço %.2f  gás %d força %d tempo %d leitura %d  peso %.1f (falta %.1f%%)  cond %d  soma %.1f  %s" % [weeks, how, float(n.form), Rt.strain(n), n.gas, n.pow, n.sharp, n.read, float(n.kg), Rt.need(w, f) * 100.0, f.condition, sum, m])
			if "--log" in OS.get_cmdline_user_args():
				print("    ", line, "  ", Rt.eye(w, f))
			b.status = "cancelada"
			f.bout_id = -1
			w.week = was
	print("RESULTADO: ", "ok" if bad == 0 else "falhou")
	quit(0 if bad == 0 else 1)
