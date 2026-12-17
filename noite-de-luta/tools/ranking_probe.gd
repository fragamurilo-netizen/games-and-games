extends SceneTree
## Como o top 15 se mexe no Mundo real em N semanas (3.31, ranking do painel).
##
##   godot --headless --path . --script res://tools/ranking_probe.gd -- [--semanas=52] [--exemplos=20]
##
## Mede, nas lutas do UFC entre gente do top 15 (ou contra ele): quanto sobe quem vence quem está
## acima, quem vence quem está abaixo, quanto cai quem perde, e quanto o top 15 muda sem luta
## (vaga aberta, parado). Referência do painel do UFC (2024-2026): vencer alguém acima leva ao lugar
## dele ou perto; vencer alguém bem abaixo anda 0 a 2; perder para quem está acima custa 0 a 2;
## perder para quem está abaixo derruba para baixo do vencedor; sem lutar, quase ninguém se mexe.


func _initialize() -> void:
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
		"perdeu para quem estava abaixo": [], "ex-campeão depois de perder o cinturão": []}
	var still: Array = []
	var examples: Array = []
	for i in weeks:
		var before := {}
		for div: String in w.rankings:
			var lst: Array = w.rankings[div]
			for j in mini(15, lst.size()):
				before[int(lst[j])] = j + 1
		var champs := w.champions.duplicate()
		var done := {}
		for b: Bout in w.bouts.values():
			if b.status == "marcada":
				done[b.id] = true
		Career.advance_week(w, true)
		var fought := {}
		for id: int in done:
			var b := w.bout(id)
			if b == null or b.status != "feita":
				continue
			fought[b.a] = true
			fought[b.b] = true
			var win := int(b.result.get("winner_id", -1))
			if win < 0:
				continue
			var ev := w.event(b.event_id)
			if ev == null or ev.tier != 2:
				continue
			var lose := b.other(win)
			var rw0 := 0 if int(champs.get(b.division, -1)) == win else int(before.get(win, 99))
			var rl0 := 0 if int(champs.get(b.division, -1)) == lose else int(before.get(lose, 99))
			if rw0 > 15 and rl0 > 15:
				continue
			var fw := w.fighter(win)
			var fl := w.fighter(lose)
			var rw1 := w.rank_of(fw)
			var rl1 := w.rank_of(fl)
			rw1 = 99 if rw1 < 0 or rw1 > 15 else rw1
			rl1 = 99 if rl1 < 0 or rl1 > 15 else rl1
			if rl0 == 0 and b.title:
				groups["ex-campeão depois de perder o cinturão"].append(rl1)
			elif rw0 > rl0:
				groups["venceu quem estava acima"].append(rw0 - rw1)
				groups["perdeu para quem estava abaixo"].append(rl0 - rl1)
			else:
				groups["venceu quem estava abaixo"].append(rw0 - rw1)
				groups["perdeu para quem estava acima"].append(rl0 - rl1)
			if examples.size() < show:
				examples.append("%s: %s (%s -> %s) venceu %s (%s -> %s) por %s" % [Matchmaker.division_short(b.division), fw.short_name(), _r(rw0), _r(rw1),
					fl.short_name(), _r(rl0), _r(rl1), String(b.result.get("method", ""))])
		for fid: int in before:
			if fought.has(fid):
				continue
			var f := w.fighter(fid)
			var now := w.rank_of(f)
			if now == 0:
				continue
			still.append(absi(int(before[fid]) - (now if now > 0 and now <= 15 else 16)))
	print("semanas: %d" % weeks)
	for k: String in groups:
		var arr: Array = groups[k]
		if arr.is_empty():
			print("  %-40s sem casos" % k)
			continue
		var tot := 0.0
		for x: int in arr:
			tot += x
		arr.sort()
		print("  %-40s %3d casos · média %+.1f · mediana %+d · de %+d a %+d" % [k, arr.size(), tot / arr.size(), int(arr[arr.size() / 2]), int(arr[0]), int(arr[-1])])
	var moved := still.filter(func(x: int) -> bool: return x != 0).size()
	var sum := 0
	for x: int in still:
		sum += x
	print("  sem lutar: %d semanas-atleta, %.1f%% mudaram de posição, %.2f posições em média" % [still.size(), 100.0 * moved / maxi(1, still.size()), float(sum) / maxi(1, still.size())])
	for e: String in examples:
		print("    " + e)
	quit()


func _r(x: int) -> String:
	return "C" if x == 0 else ("fora" if x > 15 else "#%d" % x)
