extends SceneTree
## Realismo da simulação contra os números do UFC (UFCStats), por categoria.
## godot --headless --path . --script res://tools/sim_realism_probe.gd -- --n=300 --seed=11
## Alvos (lutas de três rounds e de cinco, 2016–2025, combatpress.com sobre UFCStats; quedas e
## finalizações tentadas por luta, thefightalgorithm.com sobre UFCStats 1993–2025; decisões e
## empates, histórico do próprio jogo em data/world/lutas_ufc.json):
## - KO/TKO ~32%, finalização ~18%, decisão ~50% nos homens; ~17/18/65 nas mulheres;
##   pesado e meio-pesado passam de 45% de nocaute, mosca e galo ficam perto de 25%.
## - Fim por round em três rounds: R1 ~51%, R2 ~33%, R3 ~16%; em cinco: 35/30/18/10/7.
## - Decisões: unânime ~80%, dividida ~17%, majoritária ~2%; empate perto de 1% das lutas.
## - Quedas tentadas por luta: 7,5 no mosca até 3,7 no pesado, com ~37% de acerto;
##   finalizações tentadas por luta: ~1 no mosca até ~0,5 no pesado.
## - Round 10-10 quase não existe.

const TARGET := {
	"M57": [24.2, 23.5, 52.2, 7.49, 2.80, 0.97], "M61": [27.6, 17.4, 55.0, 6.60, 2.33, 0.85],
	"M66": [29.4, 15.9, 54.7, 6.31, 2.35, 0.80], "M70": [34.5, 17.8, 47.7, 6.14, 2.29, 0.78],
	"M77": [33.8, 17.3, 48.9, 5.77, 2.20, 0.72], "M84": [39.5, 18.0, 42.4, 5.34, 1.99, 0.65],
	"M93": [45.1, 17.4, 37.5, 4.76, 1.78, 0.58], "M120": [47.1, 14.3, 38.6, 3.69, 1.46, 0.49],
	"F52": [16.2, 20.0, 63.8, 6.0, 2.1, 0.8], "F57": [14.3, 18.2, 67.5, 6.0, 2.1, 0.8],
	"F61": [19.4, 16.7, 63.9, 5.5, 2.0, 0.75], "F66": [19.4, 16.7, 63.9, 5.0, 1.9, 0.7],
}


func _initialize() -> void:
	var n := 200
	var seed_v := 11
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--div="):
			only = a.substr(6)
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var t0 := Time.get_ticks_msec()
	var all := {"KO": 0, "FIN": 0, "DEC": 0, "EMP": 0, "n": 0}
	var fin3 := [0, 0, 0]
	var fin5 := [0, 0, 0, 0, 0]
	var dec := {"decisão unânime": 0, "decisão dividida": 0, "decisão majoritária": 0, "empate": 0}
	var rounds_tot := 0
	var even_rounds := 0
	var tens := 0
	print("cat   KO/TKO(alvo)  FIN(alvo)    DEC(alvo)    EMP | queda.tent(alvo) queda(alvo) acerto | fin.tent(alvo) | kd/luta golpes.sig/min")
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		if only != "" and div != only:
			continue
		var cnt := {"KO": 0, "FIN": 0, "DEC": 0, "EMP": 0}
		var td_att := 0.0
		var td := 0.0
		var sub := 0.0
		var kd := 0.0
		var land := 0.0
		var mins := 0.0
		for i in n:
			var lvl := w.rng.randf_range(48.0, 82.0)
			var fa := FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0))
			var fb := FighterGenerator.make(w, div, lvl + w.rng.randf_range(-6.0, 6.0))
			var e := FightEngine.new()
			var rounds := 5 if i % 6 == 0 else 3
			e.setup(fa, fb, rounds, false, w.rng, {"narrate": false, "ko": float(d["ko"])})
			var res := e.run_all()
			var m := String(res["method"])
			if m == "TKO":
				m = "KO"
			if not cnt.has(m):
				# Desclassificação e luta anulada não entram na conta do UFCStats.
				continue
			var r := int(res["round"])
			var minutes := (r - 1) * 5.0 + float(res["time"]) / 60.0
			if rounds == 3:
				cnt[m] += 1
				all[m] += 1
				all["n"] += 1
				mins += minutes
				for st: Dictionary in res["stats"]:
					td_att += float(st["td_att"])
					td += float(st["td"])
					sub += float(st["sub_att"])
					kd += float(st["kd"])
					land += float(st["sig_land"])
			if m in ["KO", "FIN"]:
				if rounds == 3:
					fin3[r - 1] += 1
				else:
					fin5[r - 1] += 1
			else:
				var det := String(res.get("detail", ""))
				dec[det] = int(dec.get(det, 0)) + 1
			for jc: Array in res.get("rcards", []):
				for c: Array in jc:
					rounds_tot += 1
					if int(c[0]) == int(c[1]):
						even_rounds += 1
					if absi(int(c[0]) - int(c[1])) >= 2:
						tens += 1
		var t3 := float(cnt["KO"] + cnt["FIN"] + cnt["DEC"] + cnt["EMP"])
		var tg: Array = TARGET.get(div, [0, 0, 0, 0, 0, 0])
		# Quedas e finalizações por luta (como a fonte conta), somando os dois lados.
		var per := 1.0
		print("%-5s %4.1f (%4.1f)  %4.1f (%4.1f)  %4.1f (%4.1f)  %3.1f | %4.2f (%4.2f)  %4.2f (%4.2f) %3.0f%% | %4.2f (%4.2f) | %4.2f  %4.2f" % [
			div, cnt["KO"] * 100.0 / t3, tg[0], cnt["FIN"] * 100.0 / t3, tg[1], cnt["DEC"] * 100.0 / t3, tg[2], cnt["EMP"] * 100.0 / t3,
			td_att / t3 * per, tg[3], td / t3 * per, tg[4], td * 100.0 / maxf(1.0, td_att), sub / t3 * per, tg[5], kd / t3, land / maxf(1.0, mins) / 2.0])
	var T := float(all["n"])
	print("TOTAL 3R  KO/TKO %4.1f%%  FIN %4.1f%%  DEC %4.1f%%  EMP %3.1f%%" % [all["KO"] * 100.0 / T, all["FIN"] * 100.0 / T, all["DEC"] * 100.0 / T, all["EMP"] * 100.0 / T])
	var f3 := float(fin3[0] + fin3[1] + fin3[2])
	print("fim por round (3R): R1 %4.1f%% R2 %4.1f%% R3 %4.1f%%  (alvo 51/33/16)" % [fin3[0] * 100.0 / f3, fin3[1] * 100.0 / f3, fin3[2] * 100.0 / f3])
	var f5 := 0.0
	for x in fin5:
		f5 += x
	print("fim por round (5R): %s  (alvo 35/30/18/10/7)" % [" ".join(fin5.map(func(x: int) -> String: return "%4.1f%%" % (x * 100.0 / maxf(1.0, f5))))])
	var dt := 0.0
	for k in dec:
		dt += dec[k]
	print("decisões: unânime %4.1f%% dividida %4.1f%% majoritária %4.1f%% empate %4.1f%%  (alvo 80/17/2/1,9)" % [
		dec["decisão unânime"] * 100.0 / dt, dec["decisão dividida"] * 100.0 / dt, dec["decisão majoritária"] * 100.0 / dt, dec["empate"] * 100.0 / dt])
	print("rounds 10-10: %4.2f%%  10-8 ou mais: %4.2f%%  (%d papeletas de round, %d ms)" % [even_rounds * 100.0 / maxf(1.0, rounds_tot), tens * 100.0 / maxf(1.0, rounds_tot), rounds_tot, Time.get_ticks_msec() - t0])
	quit()
