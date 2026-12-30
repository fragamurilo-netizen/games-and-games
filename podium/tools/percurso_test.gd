extends Node
## O caminho completo de cada prova: inscritos sem repetir, vagas de cada fase preenchidas, o jogador sempre em alguma
## série ou descansando, quem perde fora da final e a classificação geral com todo mundo uma vez só.
var bad := 0
var total := 0


func check(ok: bool, label: String) -> void:
	total += 1
	if not ok:
		if bad < 15:
			print("FALHOU ", label)
		bad += 1


func _ready() -> void:
	var provas := 0
	var passou := 0
	for e: Dictionary in DB.sports:
		var id := str(e["id"])
		if Tournament.configure(e).has("pools") or Tournament.configure(e).has("chave") or Percurso.de(e).is_empty():
			continue
		provas += 1
		for sd in 8:
			var r := Percurso.new()
			check(r.comeca(e, "BRA", sd), id + " começa")
			var inscritos := []
			for s: Array in r.series:
				inscritos.append_array(s)
			var nomes := {}
			for p: Dictionary in inscritos:
				nomes["%s|%s" % [p["pais"], Person.full(p)]] = true
			check(nomes.size() == inscritos.size(), "%s: inscrito repetido (%d de %d)" % [id, nomes.size(), inscritos.size()])
			var f0: Array = r.fases[0]
			var por: int = int(f0[5]) if f0.size() > 5 else int(e.get("n", 8))
			check(inscritos.size() == por * int(f0[1]), "%s: %d inscritos para %d vagas" % [id, inscritos.size(), por * int(f0[1])])
			var fases := 0
			while not r.acabou and fases < 8:
				fases += 1
				var na_final := r.final()
				if na_final:
					check(r.elenco().size() == (4 if e["script"] == "slalom" and f0.size() > 5 else (8 if e["script"] == "shooting" else int(e.get("n", 8)))), "%s: final com %d" % [id, r.elenco().size()])
					check(r.eliminado == (r.minha < 0 or not r.elenco()[0].get("eu", false)), id + ": eliminado na final")
				else:
					var pr := r.prova()
					check(str(pr["fase"]["nome"]) != "" and r.regra() != "", id + ": nome e regra")
					check(not e.has("fase"), id + ": catálogo preservado")
					var tam := r.series.map(func(s: Array) -> int: return s.size())
					check(int(tam.max()) - int(tam.min()) <= 1, "%s: séries desiguais %s" % [id, tam])
				r.registra([])
				if sd == 0 and not na_final and r.tabela.size() > 0:
					for l: Dictionary in r.tabela:
						check(str(l["txt"]) != "", id + ": marca escrita")
			check(r.acabou, id + ": chega ao fim")
			var c := r.classificacao()
			check(c.size() == inscritos.size(), "%s: classificação com %d de %d" % [id, c.size(), inscritos.size()])
			var eu := c.filter(func(l: Dictionary) -> bool: return l["p"].get("eu", false))
			check(eu.size() == 1, id + ": o jogador aparece uma vez")
			if not r.eliminado:
				passou += 1
			if sd == 0:
				print("%-16s %-3d %s | %s" % [id, inscritos.size(), " > ".join(r.historia.map(func(h: Dictionary) -> String: return "%s S%d %dº %s %s" % [h["fase"], h["serie"], h["pos"], h["txt"], h["vaga"]])), r.regra()])
	check(provas >= 40, "%d provas com caminho" % provas)
	_fluxo()
	print("Percurso: %d provas, %d finais em %d tentativas, %d verificações, %d falhas" % [provas, passou, provas * 8, total, bad])
	get_tree().quit(int(bad > 0))


## A ordem das telas: caminho, série, quadro da fase, próxima fase e a classificação geral no fim.
func _fluxo() -> void:
	var antes: Dictionary = Save.d.duplicate(true)
	Save.d["opcoes"]["percurso"] = 0
	var g := (load("res://scripts/core/game.gd") as Script).new() as Node
	g.hud = Hud.new()
	add_child(g.hud)
	g._country = "BRA"
	var e := Roster.event("100m")
	for modo in 2:
		g.base_ev = e
		g.ev = e
		g.mode = "livre"
		g.route = Percurso.new()
		check(g.route.comeca(e, "BRA", 3 + modo), "fluxo começa")
		g._open_route()
		check(g.state == "caminho", "abre na tela do caminho")
		for k in 6:
			if g.state != "caminho":
				break
			if g.route.minha < 0:
				g._route_result([])
				continue
			var linhas := []
			for p: Dictionary in g.route.elenco():
				linhas.append({"p": p, "valor": 9.7 if p.get("eu", false) and modo == 0 else 10.0 + linhas.size() * 0.05, "txt": "%s" % Sport.fmt_time(9.7 if p.get("eu", false) and modo == 0 else 10.0 + linhas.size() * 0.05)})
			linhas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["valor"] < b["valor"])
			if modo == 1:
				linhas.reverse()
				for j in linhas.size():
					linhas[j]["valor"] = 10.0 + j * 0.05
			g._on_finished(linhas)
			if g.state == "fase":
				if g.route.eliminado:
					g._finish_route()
				else:
					g._open_route()
		check(g.state == "resultado", "termina no resultado, ficou em " + str(g.state))
		check(g.results.size() == 48, "classificação geral com %d" % g.results.size())
		check(not g.ev.has("fase"), "a prova volta ao programa sem a fase")
		var lugar := 0
		for j in g.results.size():
			if g.results[j]["p"].get("eu", false):
				lugar = j + 1
		check(lugar == 1 if modo == 0 else lugar > 40, "lugar %d no modo %d" % [lugar, modo])
	g.hud.queue_free()
	g.free()
	Save.d = antes
