extends RefCounted
## Dois fundamentos relacionados formam a assinatura técnica. Os perfis
## vêm da prova e da função, sem depender de nacionalidade ou do nome.
static var _cards := {}


static func cards(mod: String) -> Array:
	if _cards.is_empty():
		_cards = DB.read("especialidades")
	return _cards.get(mod,[])


static func select_pair(p: Dictionary, mod: String, values: Dictionary) -> Array:
	if p.get("funcao","") == "goleiro" and values.has("goleiro"):
		if values.has("passe") and float(values.passe) > float(values.get("fisico",values.get("rapidez",0.0))):
			return ["Reposição rápida","goleiro","passe"]
		var second := "fisico" if values.has("fisico") else ("rapidez" if values.has("rapidez") else "visao")
		return ["Defesa de reação","goleiro",second]
	var best := -INF
	var pair := []
	for choice: Array in cards(mod):
		if not values.has(choice[1]) or not values.has(choice[2]):
			continue
		var rank := 0.57 * float(values[choice[1]]) + 0.43 * float(values[choice[2]])
		if rank > best:
			best = rank
			pair = choice
	return pair


static func train(p: Dictionary, mod: String, offsets: Dictionary, weights: Dictionary) -> void:
	var selected := select_pair(p,mod,offsets)
	if selected.is_empty():
		return
	# O sorteio já levou em conta a idade, o corpo e o posto. Um par
	# treinado reforça a diferença antes de recentrar pela média ponderada.
	var primary: String = selected[1]
	var secondary: String = selected[2]
	var years := clampf((float(p.get("spec",{}).get("idade",24))-18.0)/9.0,0.0,1.0)
	var focus := lerpf(0.040,0.060,years)
	if float(weights.get(primary,0.0)) > 0.0:
		offsets[primary] += focus
	if float(weights.get(secondary,0.0)) > 0.0:
		offsets[secondary] += focus * 0.66


## Releitura na exibição para respeitar edições manuais e a evolução da carreira.
static func describe(p: Dictionary) -> String:
	var pair := select_pair(p,str(p.get("mod","")),p.get("atr",{}))
	return str(pair[0]) if not pair.is_empty() else ""


## O destaque sai dos mesmos resultados anuais usados no quadro de medalhas.
## No empate, prefere os Jogos e depois a campanha mais recente.
static func best_result(f: Dictionary) -> String:
	var best := -1
	var title := ""
	for key: String in ["jogos","mundiais","continentais"]:
		var tournament := "Jogos Mundiais" if key == "jogos" else ("Mundial" if key == "mundiais" else str(f.get("continental","Continental")))
		for row: Dictionary in f.get(key,[]):
			var pos := int(row.get("pos",0))
			if pos < 1 or pos > 8:
				continue
			var year := int(row.ano)
			var rank := (9-pos)*10000 + (2000 if key == "jogos" else (1000 if key == "mundiais" else 0)) + year
			if rank > best:
				var place: String = ["Ouro","Prata","Bronze"][pos-1] if pos <= 3 else "%dº lugar" % pos
				title = "%s   •   %s %d" % [place,tournament,year]
				best = rank
	if title.is_empty() and str(f.get("marca","")) != "":
		title = "Melhor marca   •   %s   •   %s" % [f.marca,f.get("marca_ano","")]
	return title
