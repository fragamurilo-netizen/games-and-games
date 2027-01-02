extends SceneTree
## Estilo próprio de cada atleta (`OwnStyle`, 4.33): confere a ficha escrita à mão, monta o cartão de todo o
## elenco do Mundo real e do mundo fictício e diz quantos lutam de um jeito que é só deles.
## godot --headless --path . --script res://tools/estilo_proprio_probe.gd [-- --ver=alex-pereira,ilia-topuria] [--lista]

var fails := 0


func check(ok: bool, what: String) -> void:
	fails += int(not ok)
	if not ok:
		print("FALHA ", what)


func _sign(c: Dictionary, with_guard: bool) -> String:
	var combos: Array = (c.combos as Array).map(func(x: Dictionary) -> String: return "+".join(PackedStringArray(x.s)))
	var s := "%s|%s|%s|%s|%s" % [c.pe, c.entrada, c.chao, ",".join(PackedStringArray(c.armas)), ";".join(PackedStringArray(combos))]
	if with_guard:
		s += "|%.1f|%.1f|%.2f" % [float(c.guarda.lean), float(c.guarda.blade), float((c.guarda.lead as Vector3).y)]
	return s


## Correlação dos pares: 1 quando quem está mais de lado numa conta também está na outra.
func _together(pairs: Array[Vector2]) -> float:
	var mid := Vector2.ZERO
	for p in pairs:
		mid += p / pairs.size()
	var sum := Vector3.ZERO
	for p in pairs:
		var d := p - mid
		sum += Vector3(d.x * d.y, d.x * d.x, d.y * d.y)
	return sum.x / maxf(0.0001, sqrt(sum.y * sum.z))


func _show(f: Fighter) -> void:
	var c := OwnStyle.card(f)
	print("%s (%s%s) [%s] %s" % [f.display_name(), f.base, "/" + f.base2 if f.base2 != "" else "", Archetype.of(f), "à mão" if c.mao else ""])
	print("   em pé: %s | chão: %s" % [OwnStyle.stand_name(f), OwnStyle.mat_name(f)])
	print("   armas: %s" % ", ".join(PackedStringArray(OwnStyle.weapon_names(f))))
	for combo: Dictionary in c.combos:
		print("   série: %s (%s%s)" % [combo.name, str(combo.d), " " + String(combo.get("after", ""))])
	print("   quedas %s finalizações %s marcas %s" % [str(c.td), str(c.subs), str(c.t)])
	print("   %s" % OwnStyle.stand_line(f))


func _census(label: String, list: Array) -> void:
	var stands := {}
	var plain := {}
	var whole := {}
	for f: Fighter in list:
		var c := OwnStyle.card(f)
		stands[c.pe] = int(stands.get(c.pe, 0)) + 1
		plain[_sign(c, false)] = true
		whole[_sign(c, true)] = true
		check((c.armas as Array).size() >= 3, f.display_name() + " com menos de três armas")
		check((c.combos as Array).size() >= 2, f.display_name() + " com menos de duas combinações")
		for k: String in c.armas:
			check(FightEngine.STRIKES.has(k), f.display_name() + " arma " + k)
		for k: String in c.k:
			check(FightEngine.STRIKES.has(k) and float(c.k[k]) > 0.3 and float(c.k[k]) <= OwnStyle.K_MAX, f.display_name() + " peso " + k)
		for t: String in c.td:
			check(not Styles.takedown(t).is_empty(), f.display_name() + " queda " + t)
		for t: String in c.subs:
			check((Styles.doc().subs as Dictionary).has(t), f.display_name() + " finalização " + t)
	var keys := stands.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(stands[a]) > int(stands[b]))
	var parts: Array = keys.map(func(k: String) -> String: return "%s %d" % [k, stands[k]])
	print("%s: %d atletas, %d cartões diferentes sem a guarda (%.1f%%), %d com a guarda (%.1f%%)" % [label, list.size(), plain.size(),
		100.0 * plain.size() / maxf(1.0, list.size()), whole.size(), 100.0 * whole.size() / maxf(1.0, list.size())])
	print("   " + ", ".join(PackedStringArray(parts)))
	check(whole.size() >= int(0.98 * list.size()), label + ": estilos repetidos demais")
	check(stands.size() >= 9, label + ": poucos jeitos em pé")


func _initialize() -> void:
	var see: Array = []
	var listing := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ver="):
			see = Array(a.substr(6).split(","))
		elif a == "--lista":
			listing = true
	# A ficha escrita à mão: só chaves que o jogo conhece.
	var rows: Dictionary = OwnStyle._rows()
	for key: String in rows:
		var row: Dictionary = rows[key]
		check(row.is_empty() or OwnStyle.STAND.has(String(row.get("pe", ""))), key + " jeito em pé")
		check(String(row.get("queda", "")) == "" or OwnStyle.ENTRY.has(String(row.queda)), key + " queda")
		check(String(row.get("chao", "")) == "" or OwnStyle.MAT.has(String(row.chao)), key + " chão")
		for k: Variant in row.get("armas", []):
			check(FightEngine.STRIKES.has(String(k)), key + " arma " + String(k))
		for steps: Variant in row.get("combos", []):
			check(not OwnStyle._combo(steps, "", 1.0).is_empty(), key + " combinação " + str(steps))
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var reals: Array = []
	var others: Array = []
	var found := {}
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		if RealWorld.is_real_fighter(f):
			reals.append(f)
			found[OwnStyle.key(f)] = f
		else:
			others.append(f)
	var missing: Array = []
	for key: String in rows:
		if key != "" and not found.has(key):
			missing.append(key)
	print("fichas à mão: %d, fora do elenco de 2027: %d %s" % [rows.size(), missing.size(), str(missing)])
	_census("Mundo real", reals)
	_census("Gerados do Mundo real", others)
	if listing:
		for key: String in rows:
			if found.has(key):
				_show(found[key])
	for key: String in see:
		if found.has(key):
			_show(found[key])
		else:
			print("sem ", key)
	# O perfil que o motor lê leva as combinações e a queda do cartão.
	var sample: Fighter = reals[0]
	var prof := Archetype.profile(sample)
	var card := OwnStyle.card(sample)
	var has_all := true
	for combo: Dictionary in card.combos:
		has_all = has_all and (prof.combos as Array).any(func(x: Dictionary) -> bool: return x.s == combo.s)
	check(has_all, "combinações próprias no perfil do motor")
	check(is_equal_approx(Persona.strike_k(sample, String(card.armas[0]), "head") / maxf(0.01, Persona.strike_k(sample, "palmada", "head")), float(card.k[card.armas[0]])), "peso da primeira arma")
	# Guarda: quem tem guarda própria na luta 3D fica com ela; os outros recebem a da escola ajustada.
	var guards := {}
	for f: Fighter in reals.slice(0, 300):
		var g := OwnStyle.guard(f, Rig2D.guard_of(f).trim_prefix("mma_"))
		check(g.has("idle") and g.has("lean") and g.has("lead") and g.has("rear") and g.has("speed"), f.display_name() + " guarda incompleta")
		guards["%.2f %.2f %s" % [float(g.lean), float(g.blade), str(g.lead)]] = true
	# A guarda de quem está em Capture.OWN foi copiada para a ficha (é ela que chega à loja): as duas têm de bater.
	var own_guards: Dictionary = (load(OwnStyle.CAPTURE) as GDScript).get_script_constant_map()["OWN"]
	var apart := {"n": 0, "lean": 0.0, "hand": 0.0, "seen": 0.0}
	var sides: Array[Vector2] = []
	for key: String in own_guards:
		var hand: Dictionary = (rows.get(key, {}) as Dictionary).get("guarda", {})
		var same := hand.has_all(["idle", "lean", "blade", "lead", "rear", "speed"])
		if same:
			var own: Dictionary = own_guards[key]
			var lead: Array = hand.lead
			var rear: Array = hand.rear
			same = hand.idle == own.idle and is_equal_approx(float(hand.lean), float(own.lean)) and is_equal_approx(float(hand.blade), float(own.blade)) \
				and is_equal_approx(float(hand.speed), float(own.speed)) and Vector3(lead[0], lead[1], lead[2]).is_equal_approx(own.lead) and Vector3(rear[0], rear[1], rear[2]).is_equal_approx(own.rear)
		# Na edição da loja as chaves de Capture.OWN saem trocadas e não batem com nenhuma ficha.
		check(same or Edition.store, key + ": guarda da ficha diferente de Capture.OWN")
		if found.has(key):
			# Desde a 4.63 a guarda de quem está na tabela de movimento sai do perfil dele (`Movimento`), que junta esta guarda
			# com o que as análises publicadas dizem. A gravação escolhida à mão continua sendo a dele.
			var g := OwnStyle.guard(found[key], "mma")
			var m := Movimento.de(found[key])
			check(g.get("idle") == own_guards[key].idle and int(m.fonte) == 2 and is_equal_approx(float(g.lean), Movimento._curve(Movimento.TRONCO, m.tronco)) \
				and absf(float(g.blade) - clampf(Movimento._curve(Movimento.PERFIL, m.perfil) - Movimento.giro(g.idle), -24.0, 30.0)) < 0.01, key + ": guarda própria não aplicada")
			apart.lean += absf(float(g.lean) - float(own_guards[key].lean))
			# O acerto à mão somava o perfil ao giro que cada gravação já traz. O que se compara é o ombro que aparece.
			apart.hand += float(own_guards[key].blade) + Movimento.giro(g.idle)
			apart.seen += float(g.blade) + Movimento.giro(g.idle)
			sides.append(Vector2(float(own_guards[key].blade), m.perfil))
			apart.n += 1
	var n := maxf(1.0, apart.n)
	var order := _together(sides)
	print("guardas conhecidas: %d; inclinação a %.1f grau da acertada à mão; ombro de lado %.1f graus em média (à mão %.1f); mesma ordem %.2f" % [apart.n, apart.lean / n, apart.seen / n, apart.hand / n, order])
	check(apart.n >= 36 and apart.lean <= 1.5 * n and absf(apart.seen - apart.hand) <= 5.0 * n and order >= 0.75, "o perfil de movimento fugiu das guardas acertadas à mão")
	print("guardas diferentes em 300 atletas: %d" % guards.size())
	check(guards.size() >= 280, "guardas repetidas")
	# Mundo fictício do app pessoal: o personagem luta como o atleta de origem.
	OwnStyle.reset()
	MirrorWorld.pending = true
	RealWorld.pending = true
	var mirror := WorldGenerator.generate(2027)
	var same := 0
	var total := 0
	var differ: Array = []
	for f: Fighter in mirror.fighters.values():
		if f.retired or not RealWorld.is_real_fighter(f):
			continue
		var key := OwnStyle.key(f)
		if not found.has(key):
			continue
		total += 1
		var a := _sign(OwnStyle.card(f), true)
		var b := _sign(OwnStyle.card(found[key]), true)
		if a == b:
			same += 1
		elif differ.size() < 6:
			differ.append("%s: %s x %s" % [key, a, b])
	print("mundo fictício: %d de %d personagens com o mesmo estilo do atleta de origem (espelho %s)" % [same, total, str(MirrorWorld.is_mirror(mirror))])
	for line: String in differ:
		print("   " + line)
	check(MirrorWorld.is_mirror(mirror) and total >= 600 and same >= int(0.97 * total), "estilo não chegou ao mundo fictício")
	# Mundo sorteado (sem elenco real).
	OwnStyle.reset()
	var plain := WorldGenerator.generate(2031)
	var drawn: Array = plain.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired)
	_census("Mundo sorteado", drawn)
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)
