extends Node
## Carreiras inteiras sem abrir a prova: calendário, vagas, rivais que envelhecem, ranking, treino, lesão, gravação e despedida.
## bash tools/run.sh vida_test [--ver]
var bad := 0
var n := 0


func check(ok: bool, txt: String) -> void:
	n += 1
	if not ok:
		bad += 1
		if bad < 25:
			print("FALHOU ", txt)


func _ready() -> void:
	Save.dry = true
	seed(77)
	var ver := "--ver" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	for c: Array in [["100m", "JAM", 18, 0.9], ["maratona_f", "KEN", 20, 0.6], ["fut_f", "BRA", 19, 0.7], ["tenis_m", "TUV", 16, 0.3], ["ski_f", "SUI", 17, 0.8], ["esc_boul_m", "JPN", 16, 0.95], ["judo_f", "FRA", 22, 0.5], ["fita", "BUL", 16, 0.8]]:
		_vida(c[0], c[1], c[2], c[3], ver)
	VidaAtleta.sai()
	check(Historico.ANO == 2028, "o ano não voltou a 2028")
	print("Vida: %d verificações, %d ms, %d falhas" % [n, Time.get_ticks_msec() - t0, bad])
	get_tree().quit(int(bad > 0))


## sorte: 0 a 1, quanto o jogador rende nas provas.
func _vida(id: String, cod: String, idade: int, sorte: float, ver: bool) -> void:
	var ev := Roster.event(id)
	check(not ev.is_empty(), id + " não existe")
	var v := VidaAtleta.nova(ev, cod, idade)
	var base := float(v.d["base"])
	var fim := 0
	var jogos := 0
	var mundiais := 0
	while not v.d["fim"] and fim < 120:
		fim += 1
		var ano := int(v.d["ano"])
		var a := v.agora()
		if fim == 20:
			# grava, fecha e abre o jogo
			var txt := JSON.stringify(v.d)
			Save.d["vida"] = JSON.parse_string(txt)
			v = VidaAtleta.carrega()
		if not v.evento().is_empty():
			var r := v.responde(randi() % (v.evento()[2] as Array).size())
			check(r.length() > 4, id + " evento sem resposta")
		for k in VidaAtleta.BLOCOS:
			check(v.treina(4 if float(v.d["energia"]) < 0.5 else randi() % 4).length() > 5, id + " treino mudo")
		check(v.treina(0) == "", id + " treinou sem bloco")
		var q := v.vaga()
		check(q[0] or str(q[1]).length() > 10, id + " sem vaga e sem motivo")
		if not q[0]:
			v.pula()
			continue
		var tipo := str(a["tipo"])
		jogos += int(tipo == "J")
		mundiais += int(tipo == "M")
		VidaAtleta.jogando = true
		var gente := v.elenco(ev, int(ev.get("n", 8)))
		VidaAtleta.jogando = false
		check(gente.size() == int(ev.get("n", 8)), "%s %s com %d inscritos" % [id, a["nome"], gente.size()])
		check(gente[0].get("eu", false) and gente.filter(func(p: Dictionary) -> bool: return p.get("eu", false)).size() == 1, id + " jogador na frente")
		var nomes := {}
		for p: Dictionary in gente:
			nomes[p["time"] if p.has("time") else Person.full(p)] = true
			var i := int(p["spec"]["idade"])
			check(i >= 14 and i <= 46, "%s %d: %s com %d anos" % [id, ano, Person.full(p), i])
			check(float(p["forca"]) >= 0.25 and float(p["forca"]) <= 1.06, id + " força fora da escala")
			if tipo == "C":
				check(Historico.continente(p["pais"]) == Historico.continente(cod), "%s no continental: %s" % [id, p["pais"]])
		check(nomes.size() == gente.size(), "%s %s repete nome" % [id, a["nome"]])
		var rows: Array = []
		for p: Dictionary in gente:
			rows.append({"p": p, "valor": float(p["forca"]) + randfn(0.0, 0.05) + (sorte * 0.4 - 0.12 if p.get("eu", false) else 0.0), "txt": ""})
		rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["valor"] > y["valor"])
		var s := v.registra(rows)
		check(int(s["ranking"]) >= 1 and int(s["ranking"]) < 400, id + " ranking %d" % s["ranking"])
	check(v.d["fim"] and fim < 80, id + " carreira não termina")
	check(float(v.d["base"]) > base, id + " não evoluiu")
	var f := Historico.de(v.pessoa(), ev)
	check((f["linha"] as Array).size() > 10 and str(f["texto"]).length() > 30, id + " ficha da carreira")
	for e: Dictionary in Historico.podios(ev, int(v.d["mundo"]), "J"):
		var chave := "J%d" % e["ano"]
		if v.d["anais"].has(chave):
			check(e["podio"][0]["nome"] == v.d["anais"][chave][0]["nome"], id + " pódio diferente do que aconteceu")
	if ver:
		print("%s %s: %d etapas, %d Jogos, %d Mundiais, %dº do mundo, força %.2f → %.2f · %s" % [id, cod, fim, jogos, mundiais, v.ranking(), base, v.d["base"], f["texto"]])
		for l: Array in v.d["diario"].slice(-6):
			print("   ", l)
