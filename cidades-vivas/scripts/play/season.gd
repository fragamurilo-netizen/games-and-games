extends RefCounted
## Estadual de ida e volta. Os dois times de cada confronto são definidos pelo
## método do círculo. O relógio decide quais gols já aconteceram e quais jogos
## entram na classificação. Não avança o gerador de sorteios do mundo.

var rules: Dictionary
var fixtures: Array = []
var _year := -1


func _schedule(year: int) -> void:
	if year == _year:
		return
	_year = year
	fixtures.clear()
	var teams: Array = rules.times.duplicate()
	var first := Time.get_unix_time_from_datetime_dict({"year": year, "month": int(rules.inicio_mes), "day": 1})
	first += posmod(7 - int(Time.get_date_dict_from_unix_time(first).weekday), 7) * 86400
	for turn in 2:
		for i in teams.size() - 1:
			var week := i + turn * (teams.size() - 1)
			# Duas rodadas a cada três semanas, com algumas quartas à noite.
			var midweek := week % 4 == 2
			var date := first + (floori(week * 1.5) * 7 + (3 if midweek else 0)) * 86400
			var kickoff := date + int(rules.hora_quarta if midweek else rules.hora_domingo) * 3600
			var matches: Array = []
			for j in (teams.size() >> 1):
				var a: String = teams[j]
				var b: String = teams[teams.size() - 1 - j]
				if (i + j + turn) % 2 == 1:
					var tmp := a
					a = b
					b = tmp
				var rng := RandomNumberGenerator.new()
				rng.seed = hash([year, a, b, int(DB.cfg("semente", 2026))])
				var goals: Array = []
				for m in 90:
					if rng.randf() < 0.030:
						goals.append([m + 1 if m < 45 else m + 16, rng.randf() < 0.55])
				matches.append([a, b, goals])
			fixtures.append({"inicio": kickoff, "partidas": matches})
			teams.insert(1, teams.pop_back())


func standings(now: int) -> Dictionary:
	_schedule(int(Time.get_date_dict_from_unix_time(now).year))
	var table := {}
	for team in rules.times:
		table[team] = {"nome": team, "pontos": 0, "saldo": 0, "gols": 0, "jogos": 0, "vitorias": 0}
	var current := 0
	var scores: Array = []
	for i in fixtures.size():
		var round_data: Dictionary = fixtures[i]
		var minutes := floori((now - int(round_data.inicio)) / 60.0)
		if minutes < 0 and i > 0:
			break
		current = i
		scores = []
		for match_row: Array in round_data.partidas:
			var a: Dictionary = table[match_row[0]]
			var b: Dictionary = table[match_row[1]]
			var home := 0
			var away := 0
			for goal: Array in match_row[2]:
				if int(goal[0]) <= minutes:
					if goal[1]:
						home += 1
					else:
						away += 1
			scores.append("%s   %s   %s" % [a.nome, "%d × %d" % [home, away] if minutes >= 0 else "×", b.nome])
			if minutes < int(rules.duracao_min):
				continue
			a.jogos += 1
			b.jogos += 1
			a.saldo += home - away
			b.saldo += away - home
			a.gols += home
			b.gols += away
			if home == away:
				a.pontos += 1
				b.pontos += 1
			else:
				var winner := a if home > away else b
				winner.pontos += 3
				winner.vitorias += 1
	var sorted := table.values()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for attr in ["pontos", "vitorias", "saldo", "gols"]:
			if a[attr] != b[attr]:
				return a[attr] > b[attr]
		return a.nome < b.nome)
	return {"ordem": sorted, "rodada": current, "resultados": scores}


func _label(start: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(start)
	return "%02d/%02d às %02dh" % [d.day, d.month, d.hour]


func summary(now: int) -> String:
	var data := standings(now)
	var i := int(data.rodada)
	var start := int(fixtures[i].inicio)
	var mins := floori((now - start) / 60.0)
	var label := _label(start)
	if mins >= 0 and mins < int(rules.duracao_min):
		label = "Intervalo" if mins >= 45 and mins < 60 else "Ao vivo · %d min" % (mins if mins < 45 else mins - 15)
	var text := "Estadual  ·  Rodada %d de %d\n%s\n\n" % [i + 1, fixtures.size(), label]
	text += "\n".join(data.resultados)
	if mins >= 0 and i + 1 < fixtures.size():
		text += "\n\nPróxima rodada  ·  " + _label(fixtures[i + 1].inicio)
	text += "\n\nClassificação  ·  Pontos, jogos e saldo\n"
	for rank in data.ordem.size():
		var t: Dictionary = data.ordem[rank]
		text += "\n%02d   %s   ·   %d pts   %d J   %+d" % [rank + 1, t.nome, t.pontos, t.jogos, t.saldo]
	return text
