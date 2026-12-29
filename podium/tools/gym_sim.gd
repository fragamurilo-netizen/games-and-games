extends Node
## Joga centenas de séries de ginástica sem cena, por habilidade, para calibrar notas e descontos.
## bash tools/run.sh gym_sim [--k=solo] [--n=200]
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var n := int(a.get("n", 150))
	# --pl=1: compara a série segura, a normal e a ousada em cada habilidade
	if a.has("pl"):
		GymPerf.masc = a.has("masc")
		var mesa: Sport = load("res://scripts/sports/air.gd").new()
		mesa.ev = Roster.event("salto_m")
		mesa.ev["p"] = (mesa.ev["p"] as Dictionary).duplicate()
		mesa.ev["p"]["rodadas"] = 1
		mesa.call("prepara_seco")
		mesa.me = -1
		for k: String in str(a.get("k", "solo")).split(","):
			var l := "%-11s" % k
			for sk: float in [0.55, 0.65, 0.75, 0.85, 0.95]:
				l += "| %.2f: " % sk
				for pl in 3:
					var m := 0.0
					var q := 0
					for j in n:
						if k == "mesa":
							mesa.people = [{"forca": (sk - 0.42) / 0.5, "semente": j}]
							var r: Dictionary = mesa.call("nota_seca", 0, [0.15, 0.5, 0.85][pl])
							m += float(r["tot"])
							q += int(r["falls"])
							continue
						var p := GymPerf.make(k, [pl, pl, pl, pl, pl, pl], 100 + j, 1.0, sk, a.has("curta"))
						p.run_ai()
						m += p.d_score() + p.e_score() - p.pen + (p.a_score() if GymPerf.RITMICA.has(k) else 0.0)
						q += mini(p.falls, 1)
					l += "%.2f(%d%%) " % [m / n, 100 * q / n]
			print(l)
		mesa.free()
		get_tree().quit()
		return
	GymPerf.masc = a.has("masc")
	for k: String in str(a.get("k", "solo,trave,barra,paralelas,fita,nado,argolas,cavalo,simetricas,mesa,arco,bola,macas")).split(","):
		for sk: float in [0.5, 0.65, 0.8, 0.92]:
			var r := RandomNumberGenerator.new()
			r.seed = 5
			var sD := 0.0
			var sE := 0.0
			var sF := 0.0
			var sT := 0.0
			var tot: Array = []
			var dd := {}
			for j in n:
				var p := GymPerf.make(k, GymPerf.ai_picks(k, sk, r), 100 + j, 1.0, sk, a.has("curta"))
				p.run_ai()
				sD += p.d_score()
				sE += p.e_score()
				sF += p.falls
				sT += p.T
				tot.append(p.d_score() + p.e_score() - p.pen + (p.a_score() if GymPerf.RITMICA.has(k) else 0.0))
				if a.has("pior") and p.e_score() < float(a["pior"]):
					var lst := ""
					for d: Array in p.ded:
						if float(d[1]) >= 0.3 or d[0] != "Forma e amplitude":
							lst += "%s %.1f, " % [d[0], d[1]]
					print("  %d: E %.2f %.0f s: %s" % [100 + j, p.e_score(), p.T, lst])
				for x: Dictionary in p.E:
					if a.has("el") and x.has("f"):
						dd["%d %s" % [x["sl"], x["t"]]] = float(dd.get("%d %s" % [x["sl"], x["t"]], 0.0)) + float(x["f"]) / n
				for d: Array in p.ded:
					dd[d[0]] = float(dd.get(d[0], 0.0)) + float(d[1]) / n
			tot.sort()
			var top := ""
			var ks := dd.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return float(dd[x]) > float(dd[y]))
			for x: String in ks.slice(0, 9 if a.has("el") else 5):
				top += "%s %.2f; " % [x, dd[x]]
			print("%-9s hab %.2f  D %.2f  E %.2f  total %.2f (%.2f a %.2f)  quedas %.2f  %.0f s  | %s" % [k, sk, sD / n, sE / n, (sD + sE) / n, tot[n / 10], tot[n * 9 / 10], sF / n, sT / n, top])
	get_tree().quit()
