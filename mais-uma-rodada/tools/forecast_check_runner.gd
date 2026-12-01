extends Node
## Lógica de tools/forecast_check.gd (carregada depois dos autoloads).


func _ready() -> void:
	var w := WorldGenerator.generate(WorldGenerator.DEFAULT_SEED, "padrao")
	AppSettings.tutorial_done = true
	GameManager.slot = -1
	var clubs := w.clubs_in_league("BRA1")
	GameManager.start_career(w, clubs[3].id, "Teste", GameWorld.DIFF_NORMAL, 9)
	GameManager.slot = -1
	var c := w.user_club()
	var f := FixtureManager.next_fixture_for(w, c.id)
	var t0 := Time.get_ticks_usec()
	var base := TacticsManager.forecast(w, c, f)
	print("prancheta: %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_show("atual", base)
	var sheet := c.sheet
	for m in 5:
		var s2 := sheet.duplicate_sheet()
		s2.mentality = m
		_show("mentalidade %d" % m, TacticsManager.forecast(w, c, f, s2))
	for st in 6:
		var s3 := sheet.duplicate_sheet()
		s3.style = st
		_show("estilo %d" % st, TacticsManager.forecast(w, c, f, s3))
	for fm in ["4-4-2", "4-3-3", "3-5-2", "5-3-2", "4-2-3-1"]:
		var s4 := sheet.duplicate_sheet()
		s4.formation = fm
		s4.starters = ClubAI.best_eleven(w, c, fm)
		_show(fm, TacticsManager.forecast(w, c, f, s4))
	var s5 := sheet.duplicate_sheet()
	s5.pressing = 2
	s5.line = 2
	_show("pressão alta + linha alta", TacticsManager.forecast(w, c, f, s5))
	get_tree().quit()


func _show(label: String, fc: Dictionary) -> void:
	print("%-26s V %4.1f%% E %4.1f%% D %4.1f%% | xG %.2f x %.2f | posse %2.0f%% | setores %s" % [label, fc["win"] * 100, fc["draw"] * 100, fc["loss"] * 100,
		fc["xg"][0], fc["xg"][1], fc["poss"] * 100, str((fc["sectors"] as Array).map(func(v): return [roundi(v["att"]), roundi(v["mid"]), roundi(v["def"])]))])
