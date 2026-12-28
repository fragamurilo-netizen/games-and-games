extends Node
## Recordes e regras por edição: coerência das tabelas, quem leva cada recorde, vento, e o que muda de uma edição para outra.
var n := 0
var bad := 0


func check(ok: bool, t: String) -> void:
	n += 1
	if not ok:
		bad += 1
		print("FALHOU ", t)


func _ready() -> void:
	Save.dry = true
	var sim := func(_p: Dictionary) -> bool: return true
	for e: Dictionary in DB.sports:
		if not e.has("rm"):
			continue
		var rm := float(Recordes.mundial(e)["v"])
		var rj := Recordes.dos_jogos(e)
		if not rj.is_empty():
			check(not Recordes.melhor(e, float(rj["v"]), rm), e["id"] + ": dos Jogos melhor que o mundial")
		for c in ["BRA", "USA", "JAM", "NRU", "KEN"]:
			var rn := float(Recordes.nacional(e, c)["v"])
			check(not Recordes.melhor(e, rn, rm), "%s %s nacional" % [e["id"], c])
			check(rn > 0.0 and rn == float(Recordes.nacional(e, c)["v"]), "nacional estável")
	var e := Roster.event("100m")
	var ps := Roster.make(e, "BRA", 3).slice(0, 3)
	var rows := [{"p": ps[0], "valor": 9.55, "txt": "9,55"}, {"p": ps[1], "valor": 9.60, "txt": "9,60"}, {"p": ps[2], "valor": 0.0, "txt": "DQ"}]
	var q := Recordes.confere(e, rows, true, func(_p: Dictionary) -> bool: return false, 2028)
	check(q.is_empty(), "vento a favor não dá recorde")
	q = Recordes.confere(e, rows, true, sim, 2028)
	check(q.size() == 3 and Recordes.selo(q, ps[0]) == "RM" and Recordes.selo(q, ps[1]) == "", "o vencedor leva os três")
	check(Recordes.vigentes(e)["rm"] == 9.55 and Recordes.vigentes(e)["rj"] == 9.55 and e["rm"] == 9.58, "marca nova vale, catálogo intacto")
	q = Recordes.confere(e, rows, true, sim, 2028)
	check(q.is_empty(), "igualar não derruba")
	Save.d["marcas"] = {}
	# edições
	var tam := func(id: String) -> int: return int(Tournament.configure(Roster.event(id))["n"])
	check(tam.call("fut_f") == 16 and tam.call("fut_m") == 12 and tam.call("polo_f") == 12 and tam.call("b3_m") == 12 and tam.call("squash") == 16, "tamanhos de 2028")
	check(int(Regulamento.r("badminton", "pontos")) == 15 and Regulamento.r("judo", "yuko") == true, "2028: badminton a 15, yuko")
	Regulamento.escolhe("2024")
	check(tam.call("fut_f") == 12 and tam.call("fut_m") == 16 and tam.call("polo_f") == 10 and tam.call("b3_m") == 8 and Regulamento.r("judo", "yuko") == false and int(Regulamento.r("badminton", "pontos")) == 21, "2024")
	check(Percurso.de(Roster.event("110mb"))[1][0] == "Repescagem", "repescagem nas barreiras em 2024")
	Regulamento.escolhe("2012")
	check(Percurso.de(Roster.event("110mb")).size() == 2 and int(Regulamento.torneio(Roster.event("volei_f"))["grupos"]) == 2 and Regulamento.r("tenis", "final5") == true, "2012")
	for a: String in Regulamento.anos():
		Regulamento.escolhe(a)
		for ev: Dictionary in DB.sports:
			check(Regulamento.resumo(ev).length() > 10, "%s resumo %s" % [a, ev["id"]])
	Regulamento.escolhe("2028")
	if OS.has_environment("DBG"):
		for ev: Dictionary in DB.sports:
			print(ev["id"], ": ", Regulamento.resumo(ev))
	print("Recordes e edições: %d verificações, %d falhas" % [n, bad])
	get_tree().quit(int(bad > 0))
