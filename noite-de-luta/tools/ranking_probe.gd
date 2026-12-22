extends SceneTree
## Como o top 15 se mexe no Mundo real em N semanas.
##
##   godot --headless --path . --script res://tools/ranking_probe.gd -- [--semanas=52] [--exemplos=20]
##
## A média mede apenas deslocamentos entre duas posições numeradas na mesma categoria.
## Contamos à parte as entradas, saídas e trocas de campeão, mesmo sem luta na semana.
## A posição do ex-campeão é o destino depois da perda, sem sinal de subida ou queda.

var errors := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _snapshot(w: GameWorld) -> Dictionary:
	var out := {}
	for row: Dictionary in Promotions.divisions(w):
		var div := String(row.id)
		var ranks := {}
		var champion := int(w.champions.get(div, -1))
		if champion >= 0:
			_check(w.fighter(champion) != null, "Campeão ausente em " + div)
			ranks[champion] = 0
		var ranked: Array = w.rankings.get(div, [])
		for j in mini(Rankings.RANKED, ranked.size()):
			var fid := int(ranked[j])
			var f := w.fighter(fid)
			_check(f != null and f.division == div, "Atleta ausente ou em outra divisão %s #%d" % [div, j + 1])
			_check(not ranks.has(fid), "Posição duplicada de %d em %s na semana %d" % [fid, div, w.week])
			ranks[fid] = j + 1
		out[div] = ranks
	return out


func _transition(previous: int, current: int) -> String:
	if previous == 0:
		return "manteve o título" if current == 0 else "deixou o título"
	if current == 0:
		return "novo campeão"
	if previous < 0:
		return "fora" if current < 0 else "entrou"
	return "saiu" if current < 0 else "permaneceu"


func _measure(values: Array, previous: int, current: int) -> void:
	if _transition(previous, current) == "permaneceu":
		values.append(previous - current)


func _fixtures() -> void:
	var values := []
	for pair: Array in [[10, 4], [1, 15], [8, 8], [-1, 7], [2, -1], [-1, -1], [3, 0], [0, 4]]:
		_measure(values, pair[0], pair[1])
	_check(values == [6, -14, 0], "Somente os deslocamentos mensuráveis entram na média")
	_check(_transition(-1, 7) == "entrou" and _transition(2, -1) == "saiu", "Entrada e saída do top 15")
	_check(_transition(0, -1) == "deixou o título" and _transition(-1, 0) == "novo campeão", "Cinturão e atletas sem posição")


func _initialize() -> void:
	_fixtures()
	var weeks := 52
	var show := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a.begins_with("--exemplos="):
			show = int(a.substr(11))
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	var groups := {"venceu quem estava acima": [], "venceu quem estava abaixo": [], "perdeu para quem estava acima": [],
		"perdeu para quem estava abaixo": []}
	var champions := []
	var still := []
	var changes := {}
	var idle_changes := {}
	var examples := []
	var fights := 0
	var after := _snapshot(w)
	for i in weeks:
		var before := after
		var week := w.week
		Career.advance_week(w, true)
		after = _snapshot(w)
		var fought := {}
		for b: Bout in w.bouts.values():
			if b.week != week or b.status != "feita":
				continue
			fought[b.a] = true
			fought[b.b] = true
			var win := int(b.result.get("winner_id", -1))
			var ev := w.event(b.event_id)
			if ev == null or ev.tier != 2 or win < 0:
				continue
			fights += 1
			var lose := b.other(win)
			var prev: Dictionary = before.get(b.division, {})
			var now: Dictionary = after.get(b.division, {})
			var rw0 := int(prev.get(win, -1))
			var rl0 := int(prev.get(lose, -1))
			var rw1 := int(now.get(win, -1))
			var rl1 := int(now.get(lose, -1))
			if rw0 < 0 and rl0 < 0 and rw1 < 0 and rl1 < 0:
				continue
			if rl0 == 0 and b.title and rl1 > 0:
				champions.append(rl1)
			if rw0 < 0 or (rl0 >= 0 and rw0 > rl0):
				_measure(groups["venceu quem estava acima"], rw0, rw1)
				_measure(groups["perdeu para quem estava abaixo"], rl0, rl1)
			else:
				_measure(groups["venceu quem estava abaixo"], rw0, rw1)
				_measure(groups["perdeu para quem estava acima"], rl0, rl1)
			if examples.size() < show:
				examples.append("%s: %s (%s -> %s) venceu %s (%s -> %s) por %s" % [Matchmaker.division_short(b.division),
					w.fighter(win).short_name(), _r(rw0), _r(rw1), w.fighter(lose).short_name(), _r(rl0), _r(rl1), String(b.result.get("method", ""))])
		for div: String in before:
			var ids: Dictionary = before[div].duplicate()
			ids.merge(after[div])
			var balance := int(before[div].size())
			for fid: int in ids:
				var old := int(before[div].get(fid, -1))
				var new_pos := int(after[div].get(fid, -1))
				var kind := _transition(old, new_pos)
				if kind == "entrou" or (kind == "novo campeão" and old < 0):
					balance += 1
				if kind == "saiu" or (kind == "deixou o título" and new_pos < 0):
					balance -= 1
				if kind == "permaneceu":
					if not fought.has(fid):
						still.append(absi(old - new_pos))
				elif kind != "manteve o título":
					changes[kind] = int(changes.get(kind, 0)) + 1
					if not fought.has(fid):
						idle_changes[kind] = int(idle_changes.get(kind, 0)) + 1
			_check(balance == after[div].size(), "Saldo incorreto em %s na semana %d" % [div, week])
	_check(weeks < 26 or fights > 0, "Sem lutas concluídas do UFC em 26 semanas")
	print("semanas: %d · lutas do UFC com vencedor: %d" % [weeks, fights])
	for k: String in groups:
		var arr: Array = groups[k]
		if arr.is_empty():
			print("  %-40s sem casos" % k)
			continue
		var tot := 0.0
		for x: int in arr:
			_check(absi(x) < Rankings.RANKED, "Deslocamento fora da escala do top 15")
			tot += x
		arr.sort()
		var mid := arr.size() >> 1
		var median := (int(arr[mid]) + int(arr[(arr.size() - 1) >> 1])) / 2.0
		print("  %-40s %3d casos · média %+.1f · mediana %+.1f · de %+d a %+d" % [k, arr.size(), tot / arr.size(), median, int(arr[0]), int(arr[-1])])
	print("  posições dos ex-campeões após derrota no título: ", champions)
	print("  transições da semana, acumuladas: ", changes, " · destas, sem lutar: ", idle_changes)
	var moved := still.filter(func(x: int) -> bool: return x != 0).size()
	var sum := 0
	for x: int in still:
		sum += x
	print("  sem lutar: %d semanas-atleta, %.1f%% mudaram de posição, %.2f posições em média" % [still.size(), 100.0 * moved / maxi(1, still.size()), float(sum) / maxi(1, still.size())])
	for e: String in examples:
		print("    " + e)
	print("ranking_probe • %d falhas" % errors)
	quit(int(errors > 0))


func _r(x: int) -> String:
	return "C" if x == 0 else ("fora" if x < 0 else "#%d" % x)
