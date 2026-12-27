class_name EventReport
extends RefCounted
## Um boletim por confronto, capturado antes que a fase seguinte troque os
## adversários ou zere os placares. Somente leitura da simulação.
var games: Array = []
var peak := 0.0
var max_rally := 0
var game_start := 0.0
var wins := 0
var flight := 0.0
var draft_seconds := 0.0
var last_sample := 0.0
var best_line := 0
var crashes := 0
var landings := 0
var clean_landings := 0
var best_trick := ""
var best_value := 0.0
var in_fall := false
var in_air := false


func begin(s: Node) -> void:
	game_start = s.t
	max_rally = 0


func sample(s: Node) -> void:
	var dt := clampf(float(s.t) - last_sample,0.0,0.10)
	last_sample = float(s.t)
	match s.ev["script"]:
		"skate":
			peak = maxf(peak,s.v.length())
			best_line = maxi(best_line,s.line_size)
			if s.mode == "ar":
				flight = maxf(flight,s.mt)
			if in_air and s.mode == "chao":
				landings += 1
				if s.clean_catch:
					clean_landings += 1
			in_air = s.mode == "ar"
			if s.mode == "caiu" and not in_fall:
				crashes += 1
			in_fall = s.mode == "caiu"
			if not s.moves.is_empty() and float(s.moves[-1]["nota"]) > best_value:
				best_value = float(s.moves[-1]["nota"])
				best_trick = str(s.moves[-1]["nome"])
		"dirt":
			if s.run.is_empty():
				return
			var bike: Dictionary = s.run[s.me]
			if float(bike["done"]) <= 0:
				peak = maxf(peak,bike["v"])
				if bike["ar"]:
					flight = maxf(flight,bike["at"])
				if bike["draft"] > 0.25:
					draft_seconds += dt
				if bike["down"] > 0.0 and not in_fall:
					crashes += 1
				in_fall = bike["down"] > 0.0
		"race_track", "swim":
			if not s.run.is_empty():
				var r: Dictionary = s.run[s.me]
				if float(r.get("done", -1)) <= 0:
					peak = maxf(peak, float(r.get("v", 0)))
		"racket", "volley":
			max_rally = maxi(max_rally, s.rally)


func close(s: Node, win: bool, score: String) -> void:
	wins += int(win)
	var rows := []
	var label := str(s.ev["script"])
	if label in ["team","basket","rugby","flag"]:
		var d: Dictionary = s.stats
		var pos: Array = d.get("posse", [])
		if pos.size() == 2 and pos[0] + pos[1] > 0.03:
			var portion := roundi(pos[0] * 100.0 / (pos[0] + pos[1]))
			rows.append(["Posse de bola", "%d%%" % portion, "%d%%" % (100-portion)])
		var metrics := {"chutes":"Finalizações", "defesas":"Defesas", "passes":"Passes tentados", "completos":"Passes completos", "dribles":"Dribles tentados", "profundidade":"Em profundidade","cruzamentos":"Cruzamentos", "colocados":"Chutes colocados", "elastico":"Elásticos", "puxada_v":"Puxadas em V","croquetas":"Croquetas", "cabecadas":"Cabeçadas", "desvios":"Desvios", "carrinhos":"Carrinhos", "atritos":"Discussões", "empurroes":"Empurrões", "rasteiros":"Chutes rasteiros", "coberturas":"Por cobertura", "primeira":"De primeira", "roubos":"Roubadas",
			"adiantadas":"Toques longos", "roladas_gk":"Reposições rasteiras", "lancamentos_gk":"Lançamentos do goleiro", "interceptacoes_gk":"Saídas do goleiro", "espalmadas":"Espalmadas", "encaixes":"Encaixes", "rebotes":"Rebotes"}
		if label == "basket":
			metrics = {"chutes":"Arremessos", "cestas":"Cestas de quadra", "tri_ok":"De fora do arco", "ll":"Lances livres", "ll_ok":"Lances livres convertidos", "rebotes":"Rebotes", "ofensivos":"Rebotes ofensivos", "tocos":"Tocos",
				"passes":"Passes tentados", "completos":"Passes completos", "dribles":"Dribles tentados", "costas":"Giros", "hesitacao":"Hesitações", "atritos":"Discussões", "empurroes":"Empurrões", "picados":"Passes picados", "arco_alto":"Arco alto", "primeira":"Passes rápidos", "roubos":"Roubadas", "faltas":"Faltas"}
		for k: String in metrics:
			if d.get(k) is Array:
				rows.append([metrics[k],str(d[k][0]),str(d[k][1])])
	elif label == "racket":
		var d: Dictionary = s.stat
		var metrics := {"ace":"Aces","win":"Bolas vencedoras","erro":"Erros","falta":"Faltas"}
		for k: String in metrics:
			if d.get(k) is Array:
				rows.append([metrics[k],str(d[k][0]),str(d[k][1])])
		if d.get("let",0) > 0:
			rows.append(["Pedidos de let" if s.kind == "squash" else "Saques repetidos",str(d["let"])])
		if d.get("pts",0) > 0:
			rows.append(["Trocas por ponto",Sport.num(float(d["ral"]) / d["pts"],1)])
	if max_rally > 0:
		rows.append(["Maior sequência",str(max_rally) + " toques"])
	rows.append(["Tempo de jogo",duration(s.t - game_start, 1)])
	if label == "volley" and s.set_target > 1:
		for i in s.set_scores.size():
			rows.append(["%dº set" % (i+1),s.set_scores[i]])
	games.append({"round":s.NAMES[s.stage], "foe":s.foe_p()["pais"],"score":score,"won":win,"rows":rows})


static func duration(seconds: float, decimals := 2) -> String:
	return Sport.fmt_time(seconds, decimals) + (" s" if seconds < 60.0 else "")


func individual(s: Node, results: Array) -> Array:
	var rows := []
	var pos := -1
	for i in results.size():
		if results[i]["p"].get("eu",false):
			pos = i
	if pos == -1:
		return rows
	var mine: Dictionary = results[pos]
	rows.append(["Colocação", "%dº de %d" % [pos+1, results.size()]])
	rows.append(["Sua marca",str(mine["txt"])])
	var ref := 1 if pos == 0 else 0
	if results.size() > ref and s.ev.has("un") and Save.valid_mark(mine) and Save.valid_mark(results[ref]):
		var gap := absf(float(mine["valor"]) - float(results[ref]["valor"]))
		rows.append(["Vantagem sobre o segundo" if pos == 0 else "Diferença para o ouro",
			Sport.num(gap, 3 if s.ev["un"] == "s" else int(s.ev.get("dec",2))) + " " + str(s.ev["un"])])
	if peak > 0.0:
		rows.append(["Velocidade máxima",Sport.num(peak * 3.6,1) + " km/h"])
	if s.ev["script"] in ["skate","dirt"]:
		rows.append(["Maior tempo no ar",duration(flight)])
		rows.append(["Quedas",str(crashes)])
		if s.ev["script"] == "skate":
			rows.append(["Maior linha",str(best_line)])
			rows.append(["Pousos preparados","%d de %d" % [clean_landings,landings]])
			if best_value > 0.0:
				rows.append(["Melhor manobra ou sequência", "%s  ·  %s" % [best_trick,Sport.num(best_value,1)]])
		else:
			rows.append(["Tempo no vácuo",duration(draft_seconds)])
	if s.ev["script"] == "race_track" and not s.run.is_empty():
		var reaction := float(s.run[s.me].get("react", 0.0))
		if reaction > 0.0:
			rows.append(["Tempo de reação", "%d ms" % roundi(reaction*1000)])
	if s.ev["script"] == "lifting":
		rows.append(["Arranco", "%d kg" % s._best(s.me,0)])
		rows.append(["Arremesso", "%d kg" % s._best(s.me,1)])
	if s.ev["script"] in ["race_track","swim"] and Save.valid_mark(mine):
		var distance := float(s.dist if s.ev["script"] == "race_track" else s.total)
		rows.append(["Velocidade média", Sport.num(3.6*distance/float(mine["valor"]),1) + " km/h"])
	if s.attempt_splits.size() > 0:
		var count: int = s.attempt_splits.size()
		var spacing := 25 if s.relay else 10
		for i in mini(3,count):
			var index := roundi(float(i) * (count - 1) / 2.0) if count > 2 else i
			rows.append(["Parcial aos %d m" % ((index + 1) * spacing), duration(s.attempt_splits[index])])
	if s.ev.get("un","") != "s":
		rows.append(["Duração da prova", duration(s.t,1)])
	return rows
