extends SceneTree
## Trânsito entre competições no Mundo real: quem entra, sai, volta e troca de liga em N semanas.
##
##   godot --headless --path . --script res://tools/transito_probe.gd -- [--semanas=52] [--presidente]
##
## Referência (UFC 2023-2025, UFCStats e anúncios): elenco de ~620 a 650 atletas; por ano, ~120 a
## 150 estreias (das quais ~35 a 45 contratos do Contender Series), ~120 a 150 saídas (cortes, fim
## de contrato, aposentadoria) e ~15 a 30 retornos de quem já tinha passado pelo UFC.


func _where(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return "aposentado"
	if not f.is_pro():
		return "amador"
	if Promotions.on_roster(w, f):
		return "UFC"
	if Leagues.signed(f):
		return Leagues.spec(w, Leagues.org_of(f)).get("short", Leagues.org_of(f))
	if Rival.signed(f):
		return "rival"
	return "fora"


func _initialize() -> void:
	var weeks := 52
	var pres := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a == "--presidente":
			pres = true
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	if pres:
		w.role = "presidente"
	var start := {}
	var real := {}
	for f: Fighter in w.fighters.values():
		start[f.id] = _where(w, f)
		real[f.id] = f.vida.has("real")
	var ufc0 := start.values().filter(func(s: String) -> bool: return s == "UFC").size()
	var t0 := Time.get_ticks_msec()
	for i in weeks:
		Career.advance_week(w, true)
	var moves := {}
	var ages := {}
	var real_moves: Array = []
	for f: Fighter in w.fighters.values():
		var a := String(start.get(f.id, "novo"))
		var b := _where(w, f)
		if a == b:
			continue
		var k := "%s -> %s" % [a, b]
		moves[k] = int(moves.get(k, 0)) + 1
		if a == "UFC" and b == "aposentado":
			var band := "%d-%d" % [w.age_of(f) / 3 * 3, w.age_of(f) / 3 * 3 + 2]
			ages[band] = int(ages.get(band, 0)) + 1
			var idle := f.retired_week - f.last_fight_week
			var ik := "parado>52" if idle > 52 else "ativo"
			ages[ik] = int(ages.get(ik, 0)) + 1
		if bool(real.get(f.id, false)) and real_moves.size() < 60:
			real_moves.append("%s (%s, %d anos): %s" % [f.display_name(), f.division, w.age_of(f), k])
	var ufc1 := 0
	for f: Fighter in w.fighters.values():
		if _where(w, f) == "UFC":
			ufc1 += 1
	print("semanas %d em %d s · elenco do UFC %d -> %d" % [weeks, (Time.get_ticks_msec() - t0) / 1000, ufc0, ufc1])
	var keys := moves.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return int(moves[x]) > int(moves[y]))
	for k: String in keys:
		print("  %-28s %d" % [k, moves[k]])
	var kinds := {}
	for row: Dictionary in Promotions.movements(w):
		var k2 := "%s · %s" % [row.kind, String(row.reason).left(40)]
		kinds[k2] = int(kinds.get(k2, 0)) + 1
	var bands := ages.keys()
	bands.sort()
	print("idade de quem se aposentou saindo do UFC: ", ", ".join(bands.map(func(x: String) -> String: return "%s: %d" % [x, ages[x]])))
	print("registro do mercado (últimos 160):")
	for k3: String in kinds:
		print("  ", k3, ": ", kinds[k3])
	print("atletas reais que mudaram:")
	for line: String in real_moves:
		print("  ", line)
	quit()
