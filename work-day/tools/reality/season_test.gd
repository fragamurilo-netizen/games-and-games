extends Node
## Temporadas sem tela: --n=, --seed=, --part=, --dias=, --debug. Imprime um resumo por edição e uma linha JSON.
const Season = preload("res://scripts/reality/sim/season.gd")


func arg(k: String, d: Variant) -> Variant:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func _ready() -> void:
	var n := int(arg("n", 1))
	var sd := int(arg("seed", 1))
	for i in n:
		var t0 := Time.get_ticks_msec()
		var s := Season.new()
		s.debug = arg("debug", "") != ""
		s.create({"participantes": int(arg("part", 20)), "dias": int(arg("dias", 90))}, sd + i)
		if n == 1 and arg("json", "") == "":
			for p: RefCounted in s.cast:
				print("%d %s, %d, %s, %s | %s | %s" % [p.id, p.nome, p.idade, p.profissao, p.bio["origem"], p.strat, p.bio["motivo"]])
			print("ciclo %d plano %s" % [s.cycle_len, s.plan])
		var lim := float(arg("seg", 45)) * 1000.0
		while not s.finished and Time.get_ticks_msec() - t0 < lim:
			s.run_until(s.now + 1440.0, 60000)
			if n == 1 and arg("prog", "") != "":
				print("dia %d min %.0f dentro %d dec %d conv %d ms %d" % [s.day(), s.minute(), s.inside.size(), s.stats["dec"], s.stats["conv"], Time.get_ticks_msec() - t0])
		if s.debug and arg("ate", "") != "": scores(s)
		if not s.finished:
			print("NAO TERMINOU dia ", s.day())
			continue
		var ms := Time.get_ticks_msec() - t0
		if s.debug: scores(s)
		report(s, ms, n == 1 and arg("json", "") == "")
	get_tree().quit(0)


func report(s: RefCounted, ms: int, full: bool) -> void:
	var c := {}
	var ic := {}
	for e: Dictionary in s.events:
		c[e["tipo"]] = int(c.get(e["tipo"], 0)) + 1
		if e["d"].has("inter"):
			ic[e["d"]["inter"]] = int(ic.get(e["d"]["inter"], 0)) + 1
	if full:
		print("eventos: ", c)
		print("interações: ", s.freq)
		for r: Dictionary in s.results:
			if r["tipo"] == "publico":
				var o := []
				for k: int in r["pct"]:
					o.append("%s %.1f%%" % [s.cast[k].apelido, r["pct"][k]])
				print("dia %d: %s -> sai %s%s" % [r["dia"], o, r["sai"].map(func(x: int) -> String: return s.cast[x].apelido), " (falso)" if r["falso"] else ""])
		for p: RefCounted in s.cast:
			print("%s %s pop %.2f pol %.2f votos %d conv %d confl %d alianças %d mem %d estr %s" % [p.apelido, p.status, s.audience.popularity(p.id), s.audience.polarization(p.id), p.st["votos_recebidos"], p.st["conversas"], p.st["conflitos"], p.st["aliancas"], p.mem.size(), p.st["estrategias"]])
		for a: Dictionary in s.story.arcs:
			print("[%s] %s (dia %d a %d, %d capítulos)" % [a["tipo"], a["titulo"], a["ini"], a["ult"], a["caps"].size()])
		print("campeão: ", s.cast[s.champion].apelido, " ", s.results[-1]["pct"])
	var ch: RefCounted = s.cast[s.champion]
	var media := {}
	for k: String in ch.traits:
		var x := 0.0
		for p: RefCounted in s.cast:
			x += p.traits[k]
		media[k] = x / s.cast.size()
	var soma := func(k: String) -> int: return s.cast.map(func(p: RefCounted) -> int: return p.st[k]).reduce(func(a: int, b: int) -> int: return a + b)
	var una := 0.0
	var nv := 0
	for r: Dictionary in s.results:
		if r["tipo"] == "casa" and r["votos"].size() > 3:
			una += float(r["tally"].values().max()) / r["votos"].size()
			nv += 1
	print("JSON ", JSON.stringify({"seed": s.seed_v, "ms": ms, "dias": s.day(), "dec": s.stats["dec"], "conv": s.stats["conv"], "saidas": s.out_order.size(), "camp": ch.apelido, "sexo": ch.sexo, "idade": ch.idade, "estr": ch.strat,
		"traits": ch.traits, "media": media, "ev": c, "freq": s.freq, "conf": soma.call("confess"), "grupos": s.strat.groups.size(), "casais": s.story.arcs.filter(func(a: Dictionary) -> bool: return a["tipo"] == "romance").size(), "arcos": s.story.arcs.size(),
		"aud": s.audience.ratings[-1], "lideres": s.trials.filter(func(t: Dictionary) -> bool: return t["uso"] == "lider").map(func(t: Dictionary) -> int: return t["vence"]).reduce(func(a: Dictionary, b: int) -> Dictionary: a[b] = 1; return a, {}).size(),
		"desist": s.out_order.filter(func(o: Dictionary) -> bool: return o["tipo"] == "desistiu").size(), "unan": una / maxf(1, nv), "pop_camp": s.audience.popularity(s.champion), "mentiras": soma.call("mentiras"), "quebras": soma.call("promessas_quebradas"), "paredoes_camp": ch.st["paredoes"]}))


func scores(s: RefCounted) -> void:
	var c := {}
	for p: RefCounted in s.cast:
		for l: Dictionary in p.log:
			c[l["fez"]] = int(c.get(l["fez"], 0)) + 1
	var p: RefCounted = s.cast[3]
	for l: Dictionary in p.log.slice(-14):
		print(l)
	print(c)
