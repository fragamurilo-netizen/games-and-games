extends SceneTree
## Economia do modo Atleta: joga N anos com um atleta de nível próximo do pedido, ativo (aceita luta
## e dá aula quando a condição deixa) ou parado, e mostra o fundo, o bolso e a dívida a cada trimestre.
## godot --headless --path . --script res://tools/athlete_economy_probe.gd -- --years=2 --level=52 --seed=2027 [--lazy]
const Mode := preload("res://scripts/systems/athlete_career.gd")


func _arg(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return fallback


func _initialize() -> void:
	var lazy := "--lazy" in OS.get_cmdline_user_args()
	var level := float(_arg("level", "52"))
	var w := WorldGenerator.generate(int(_arg("seed", "2027")))
	var pool: Array = w.fighters.values().filter(func(x: Fighter) -> bool: return x.is_pro() and Mode.eligible(x) and x.fights() >= 4 and x.injury.is_empty())
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return absf(a.level() - level) < absf(b.level() - level) if a.level() != b.level() else a.id < b.id)
	var f: Fighter = pool[0]
	Mode.begin(w, f)
	var t := w.user_team()
	print("%s, nível %d, %s, bolso %s, dívida %s" % [f.display_name(), int(f.level()), "parado" if lazy else "ativo", Fmt.money(Fortuna.cash(f)), Fmt.money(float(Mode.Money.debt(w).left))])
	var flow := {}
	for i in int(_arg("years", "2")) * 52:
		t.ledger = []
		if not lazy:
			if f.bout_id < 0:
				var best := {}
				for o: Dictionary in Mode.offers(w, f):
					var opp := w.fighter(int(o.opp))
					if opp != null and opp.level() <= f.level() + 4 and (best.is_empty() or float(o.show) > float(best.show)):
						best = o
				if not best.is_empty():
					Mode.book(w, best)
			w.athlete.activity = "aula" if f.condition >= 80.0 and f.bout_id < 0 else "livre"
		Career.advance_week(w, true)
		for row: Dictionary in t.ledger:
			var key := String(row.label).get_slice(":", 0)
			key = "Bolsa" if " vs " in key else key
			flow[key] = float(flow.get(key, 0.0)) + float(row.value)
		if i % 13 == 12:
			print("sem %3d · fundo %s · bolso %s · dívida %s, atraso %d · cartel %s · vezes que perdeu a academia %d" % [i + 1, Fmt.money(t.balance), Fmt.money(Fortuna.cash(f)),
				Fmt.money(float(Mode.Money.debt(w).get("left", 0.0))), int(Mode.Money.debt(w).get("late", 0)), f.record_text(), int(w.life.get("bailout", 0))])
	for key: String in flow:
		print("   %-36s %s" % [key, Fmt.money(float(flow[key]))])
	quit()
