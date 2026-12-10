extends SceneTree
## Impressão digital do mundo: cria a carreira de teste (semente 2027), avança N semanas aceitando as
## ofertas e resume campeões, resultados e sorteio num código. Se o código mudar, a mudança mexeu no
## resultado da simulação (de propósito ou não). Compara com tests/mundo_26sem.txt.
## godot --headless --path . --script res://tools/world_fingerprint.gd -- [--weeks=26] [--write] [--sequencial|--paralelo]
## --sequencial desliga as lutas em paralelo e --paralelo liga mesmo com poucos núcleos: o código
## tem de sair igual nos dois (ver Career.parallel_fights).

const REF := "res://tests/mundo_26sem.txt"


func _initialize() -> void:
	var weeks := 26
	var write := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a == "--write":
			write = true
		elif a == "--sequencial":
			Career.parallel_fights = false
		elif a == "--paralelo":
			Career.parallel_fights = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, 2027)
	var y := w.year()
	var m := w.month()
	var pros: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
	pros.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level() or (a.level() == b.level() and a.id < b.id))
	for f: Fighter in [pros[2], pros[5], pros[9]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 8}
	StaffMarket.hire(w, w.staff_market[0])
	for i in weeks:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	var parts: PackedStringArray = []
	var divs: Array = w.champions.keys()
	divs.sort()
	for div: String in divs:
		parts.append("%s=%s" % [div, str(w.champions[div])])
	var ids: Array = w.bouts.keys()
	ids.sort()
	var done := 0
	for id in ids:
		var b: Bout = w.bouts[id]
		if b.status == "feita":
			done += 1
			parts.append("%d:%d-%d:%s:%s" % [int(id), b.a, b.b, str(b.result.get("winner", "")), str(b.result.get("method", ""))])
	parts.append("rng=%s" % str(w.rng.state))
	var t := w.user_team()
	parts.append("caixa=%d" % int(t.balance))
	var code := "\n".join(parts).sha256_text().substr(0, 16)
	var line := "%s semanas=%d lutas=%d" % [code, weeks, done]
	print("IMPRESSAO: ", line)
	if write:
		var f := FileAccess.open(REF, FileAccess.WRITE)
		f.store_line(line)
		f.close()
		print("referência gravada em ", REF)
	elif weeks == 26 and FileAccess.file_exists(REF):
		var ref := FileAccess.get_file_as_string(REF).strip_edges()
		if ref == line:
			print("IMPRESSAO IGUAL à referência")
		else:
			print("IMPRESSAO DIFERENTE da referência (%s). Se a mudança no resultado foi de propósito, rode com --write." % ref)
	quit()
