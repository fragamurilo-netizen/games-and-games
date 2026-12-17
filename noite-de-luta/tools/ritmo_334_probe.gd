extends SceneTree
## 3.34: a lista de noites monta a linha de data sem os dois bustos; o fôlego curto
## solta menos golpes no terceiro round; o grappler cansado tenta mais quedas.
## godot --headless --path . --script res://tools/ritmo_334_probe.gd


func _initialize() -> void:
	var fails := 0
	fails += _rank()
	fails += _styles()
	fails += _lista()
	fails += _pace()
	if fails == 0:
		print("ritmo 3.34: ok")
	else:
		print("ritmo 3.34: %d falhas" % fails)
	quit(1 if fails > 0 else 0)


func _rank() -> int:
	var w := GameWorld.new()
	var ids := {}
	for d in 12:
		var div := "D%d" % d
		var lst: Array = []
		for i in 80:
			var id := d * 100 + i + 1
			lst.append(id)
			var f := Fighter.new()
			f.id = id
			f.division = div
			w.fighters[id] = f
			ids[id] = f
		w.rankings[div] = lst
	w.champions["D0"] = 1
	var sample: Fighter = ids[5]
	if w.rank_of(sample) != 5:
		print("ranking: posição %d, esperado 5" % w.rank_of(sample))
		return 1
	if w.rank_of(ids[1]) != 0:
		print("ranking: campeão não ficou em 0")
		return 1
	w.rankings["D0"] = [9, 5, 3]
	if w.rank_of(sample) != 2:
		print("ranking: depois da troca, posição %d" % w.rank_of(sample))
		return 1
	var champ: Fighter = ids[1]
	w.champions["D0"] = champ.id
	if w.rank_of(champ) != 0:
		print("ranking: campeão novo não leu o dicionário ao vivo")
		return 1
	print("ranking: posições ok")
	return 0


func _styles() -> int:
	var a := Fighter.new()
	a.base = "boxe"
	var b := Fighter.new()
	b.base = "wrestling"
	var c := Fighter.new()
	c.base = "muay_thai"
	var m := Fighter.new()
	m.base = "mma"
	if Matchmaker.style_pull(a, b) <= 0.0:
		print("estilo: trocação × agarrada não aproximou")
		return 1
	if Matchmaker.style_pull(a, c) >= 0.0:
		print("estilo: dois de trocação não afastaram")
		return 1
	if not is_zero_approx(Matchmaker.style_pull(a, m)):
		print("estilo: MMA completo puxou o card")
		return 1
	print("estilo: contraste %.2f · mesma família %.2f" % [Matchmaker.style_pull(a, b), Matchmaker.style_pull(a, c)])
	return 0


## O cartão antigo da noite montava dois bustos. A linha de data não pede retrato.
func _lista() -> int:
	var w := GameWorld.new()
	w.rng.seed = 3
	var fa := FighterGenerator.make(w, "M77", 70.0)
	var fb := FighterGenerator.make(w, "M77", 70.0)
	var host := Node.new()
	root.add_child(host)
	var kit: Script = load("res://scripts/ui/fight_kit.gd")
	var n := 24
	var t0 := Time.get_ticks_usec()
	for i in n:
		host.add_child(kit.call("faceoff", w, fa, fb, 96))
	var heavy := Time.get_ticks_usec() - t0
	for c in host.get_children():
		host.remove_child(c)
		c.free()
	t0 = Time.get_ticks_usec()
	for i in n:
		var box := UIKit.vbox(2)
		box.add_child(UIKit.date_block(i))
		var line := UIKit.label("NOME vs NOME", "H3")
		line.uppercase = true
		box.add_child(line)
		box.add_child(UIKit.label("12-1-0   ·   10-2-0", "Small"))
		host.add_child(box)
	var light := Time.get_ticks_usec() - t0
	host.free()
	print("lista: 24 confrontos com busto %.1f ms · 24 linhas de data %.1f ms · %.1f×" % [
		heavy / 1000.0, light / 1000.0, heavy / maxf(1.0, light)])
	if light * 2.0 > heavy:
		print("lista: a linha de data não ficou mais leve que o confronto com busto")
		return 1
	return 0


func _pace() -> int:
	var w := GameWorld.new()
	w.rng.seed = 334
	var low := _ratio(w, 18.0)
	var high := _ratio(w, 96.0)
	print("ritmo: golpes no 3º round, cardio 18 = %.1f · cardio 96 = %.1f (%d e %d lutas)" % [low[0], high[0], low[1], high[1]])
	if low[1] < 8 or high[1] < 8:
		print("ritmo: amostra curta demais")
		return 1
	if low[0] >= high[0] * 0.92:
		print("ritmo: o cardio baixo não soltou menos no terceiro round")
		return 1
	var grap := _shots(w, 88.0, 28.0)
	var striker := _shots(w, 22.0, 88.0)
	print("ritmo: quedas tentadas, grappler %.2f · strikador %.2f" % [grap, striker])
	if grap < striker * 1.12:
		print("ritmo: o grappler cansado não procurou mais a queda")
		return 1
	return 0


func _ratio(w: GameWorld, cardio: float) -> Array:
	var r3 := 0.0
	var r1 := 0.0
	var n := 0
	var guard := 0
	while n < 12 and guard < 40:
		guard += 1
		var fa := FighterGenerator.make(w, "M77", 70.0)
		var fb := FighterGenerator.make(w, "M77", 70.0)
		fa.attrs["cardio"] = cardio
		fb.attrs["cardio"] = cardio
		fa.attrs["queixo"] = 94.0
		fb.attrs["queixo"] = 94.0
		fa.attrs["potencia"] = 32.0
		fb.attrs["potencia"] = 32.0
		var e := FightEngine.new()
		e.setup(fa, fb, 3, false, w.rng, {"narrate": false, "ko": 1.0})
		e.run_all()
		if e.round_stats.size() < 3:
			continue
		var a1 := int(e.round_stats[0][0]["sig_att"]) + int(e.round_stats[0][1]["sig_att"])
		var a3 := int(e.round_stats[2][0]["sig_att"]) + int(e.round_stats[2][1]["sig_att"])
		if a1 < 4:
			continue
		r1 += a1
		r3 += a3
		n += 1
	return [r3 / maxf(1.0, n), n]


func _shots(w: GameWorld, queda: float, maos: float) -> float:
	var sum := 0.0
	var n := 10
	for i in n:
		var fa := FighterGenerator.make(w, "M77", 68.0)
		var fb := FighterGenerator.make(w, "M77", 68.0)
		fa.attrs["queda"] = queda
		fa.attrs["maos"] = maos
		fa.attrs["cardio"] = 22.0
		fb.attrs["queda"] = 40.0
		fb.attrs["maos"] = 55.0
		fb.attrs["cardio"] = 55.0
		fa.base = "wrestling" if queda > maos else "boxe"
		var e := FightEngine.new()
		e.setup(fa, fb, 3, false, w.rng, {"narrate": false, "ko": 1.0})
		e.run_all()
		sum += float((e.result["stats"][0] as Dictionary)["td_att"])
	return sum / float(n)
