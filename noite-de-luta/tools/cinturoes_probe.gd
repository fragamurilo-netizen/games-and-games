extends SceneTree
## Cinturões, BMF, troca de categoria e radar de prospectos no Mundo real (3.31).
##
##   godot --headless --path . --script res://tools/cinturoes_probe.gd -- [--semanas=104]
##
## Mostra, no começo: a ficha de cinturões de Volkanovski (campeão dos penas que disputou o dos
## leves), Holloway, Oliveira (dono do BMF) e a linhagem do BMF. Depois de N semanas: superlutas,
## campeões duplos, trocas de categoria por motivo, lutas do BMF e o radar de prospectos.


func _initialize() -> void:
	var weeks := 104
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	for name: String in ["Alexander Volkanovski", "Max Holloway", "Charles Oliveira", "Alex Pereira", "Islam Makhachev"]:
		var f := _find(w, name)
		if f == null:
			print("sem ", name)
			continue
		print("== %s (%s, %s)" % [name, Matchmaker.division_short(f.division), w.rank_text(f)])
		for it: Dictionary in BeltBook.summary(w, f):
			print("   %s — %s" % [it.text, it.detail])
		for m: String in WeightPlan.moves_lines(w, f):
			print("   categoria: " + m)
		var tags: Array = []
		for h: Dictionary in PastFights.of(w, f):
			var t := BeltBook.tag(w, h)
			if t != "":
				tags.append("%s %s %s" % [String(h.get("res", "")), t, String(h.get("opp_name", ""))])
		print("   histórico: " + "; ".join(tags.slice(maxi(0, tags.size() - 6))))
	print("BMF: ", Bmf.holder(w).display_name() if Bmf.holder(w) != null else "vago")
	for x: Array in Bmf.lineage(w):
		print("   %s %s %s" % [GameWorld.date_of(int(x[0]))["year"], x[2], x[3]])
	var kinds := {"superluta": 0, "duplo": 0, "bmf": 0, "categoria": 0}
	for i in weeks:
		# A virada publica notícias antes e depois do avanço da data. A última
		# notícia já lida delimita a rodada, mesmo com o limite de 300 no mural.
		var last: Dictionary = w.news.back() if not w.news.is_empty() else {}
		Career.advance_week(w, true)
		var start := w.news.size()
		while start > 0 and not is_same(w.news[start - 1], last):
			start -= 1
		for n: Dictionary in w.news.slice(start):
			var t := String(n.get("text", ""))
			if t.begins_with("Superluta"):
				kinds["superluta"] += 1
				print("  ", t)
			elif t.contains("duplo") or t.contains("deixa vago o cinturão dos"):
				kinds["duplo"] += 1
				print("  ", t)
			elif t.contains("BMF"):
				kinds["bmf"] += 1
				print("  ", t)
			elif String(n.get("kind", "")) == "categoria":
				kinds["categoria"] += 1
	print("notícias em %d semanas: %s" % [weeks, kinds])
	var why := {}
	for f: Fighter in w.fighters.values():
		for c: Array in f.vida.get("cats", []):
			var k := String(c[3]).get_slice(" ", 0) + " " + String(c[3]).get_slice(" ", 1) + " " + String(c[3]).get_slice(" ", 2)
			why[k] = int(why.get(k, 0)) + 1
	print("trocas de categoria por motivo: ", why)
	var stages := {}
	var errors := 0
	for row: Dictionary in UfcPath.board(w):
		stages[row.stage] = int(stages.get(row.stage, 0)) + 1
		if row.stage == "pronto" and w.fighter(int(row.id)).streak < 1:
			errors += 1
			push_error("Radar indica contrato sem vitória recente para %d" % row.id)
	print("radar (todas as categorias, %d nomes): %s" % [UfcPath.board(w).size(), stages])
	for row: Dictionary in UfcPath.board(w, "M70").slice(0, 6):
		var f2 := w.fighter(int(row.id))
		print("   %s (%s) %s · falta: %s · %s" % [f2.display_name(), f2.record_text(), row.label, ", ".join(row.missing), ", ".join(row.route)])
	quit(int(errors > 0))


func _find(w: GameWorld, name: String) -> Fighter:
	for f: Fighter in w.fighters.values():
		if f.display_name() == name or (f.first + " " + f.last) == name:
			return f
	return null
