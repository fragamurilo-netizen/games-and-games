extends SceneTree
## Teste rápido do Mundo real (RealWorld): a carreira nova sai com o elenco de verdade no topo de
## cada categoria (campeão do arquivo com o cinturão), as academias e as organizações reais, sem
## irmãos inventados, volta igual pelo save, anda meio ano e a carreira fictícia seguinte volta aos
## nomes inventados.
## godot --headless --path . --script res://tools/real_world_test.gd [-- --semanas=26 --detalhe]

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var weeks := 26
	var detail := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semanas="):
			weeks = int(a.substr(10))
		elif a == "--detalhe":
			detail = true
	var d := RealWorld.doc()
	_ok(RealWorld.check_file(RealWorld.BUNDLED) == "", "o elenco do jogo passa na checagem")
	var cats: Dictionary = d.get("categorias", {})
	RealWorld.pending = true
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	_ok(not RealWorld.pending, "o pedido é usado uma vez só")
	_ok(RealWorld.is_real(w), "o mundo fica marcado como real")
	var reals := w.fighters.values().filter(func(f: Fighter) -> bool: return RealWorld.is_real_fighter(f))
	_ok(reals.size() == RealWorld.count(), "todos os %d do arquivo estão no mundo (%d)" % [RealWorld.count(), reals.size()])
	var champs_ok := 0
	var top5_real := 0
	var top5_all := 0
	for div: String in cats:
		var first: Dictionary = (cats[div] as Array)[0]
		var c := w.fighter(int(w.champions.get(div, -1)))
		if c != null and c.last == String(first["sobrenome"]) and c.first == String(first["nome"]):
			champs_ok += 1
		elif c != null:
			print("     %s: campeão %s, esperado %s %s" % [div, c.display_name(), first["nome"], first["sobrenome"]])
		var lst: Array = w.rankings.get(div, [])
		for i in mini(6, lst.size()):
			top5_all += 1
			if RealWorld.is_real_fighter(w.fighter(int(lst[i]))):
				top5_real += 1
		if detail:
			var line := ""
			for i in mini(6, lst.size()):
				var f := w.fighter(int(lst[i]))
				line += "%s (%s, %s) · " % [f.display_name(), f.record_text(), w.team(f.team_id).name if w.team(f.team_id) != null else "sem equipe"]
			print("     %s: %s" % [div, line])
	_ok(champs_ok == cats.size(), "o campeão de cada categoria é o primeiro do arquivo (%d de %d)" % [champs_ok, cats.size()])
	_ok(top5_real == top5_all, "o topo dos rankings é todo real (%d de %d)" % [top5_real, top5_all])
	var gyms: Dictionary = d.get("academias", {})
	var have := 0
	for t: Team in w.teams.values():
		if gyms.has(t.name):
			have += 1
	_ok(have == gyms.size(), "as %d academias reais existem (%d)" % [gyms.size(), have])
	var mak: Array = reals.filter(func(f: Fighter) -> bool: return f.last == "Makhachev")
	_ok(not mak.is_empty() and w.team(mak[0].team_id) != null and w.team(mak[0].team_id).name == "Eagles MMA", "Makhachev treina na Eagles MMA")
	_ok(not mak.is_empty() and mak[0].record_text().begins_with("28-1"), "cartel do arquivo (Makhachev %s)" % (mak[0].record_text() if not mak.is_empty() else "?"))
	_ok(Promotions.circuit_name("UEFA") == "Cage Warriors" and Promotions.circuit_ident("AFC")["logo"] == "ONE", "circuitos com nome e sigla reais")
	var sib := reals.filter(func(f: Fighter) -> bool: return not (f.vida.get("sib", []) as Array).is_empty())
	_ok(sib.is_empty(), "nenhum lutador real ganhou irmão inventado")
	var reg := 0
	var reg_real := 0
	var real_promos := {}
	for arr: Array in (d["organizacoes"]["nacionais"] as Dictionary).values():
		for n: String in arr:
			real_promos[n] = true
	for ev: FightEvent in w.events.values():
		if ev.tier == 0:
			reg += 1
			if real_promos.has(ev.name.rstrip("0123456789 ").strip_edges()):
				reg_real += 1
	print("     eventos regionais: %d, de promoção real: %d" % [reg, reg_real])
	# Save e volta.
	var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok(RealWorld.is_real(back), "o save guarda o mundo real")
	_ok(back.fighters.values().filter(func(f: Fighter) -> bool: return RealWorld.is_real_fighter(f)).size() == reals.size(), "o save guarda quem é real")
	# Usa uma cópia do save e um arquivo de teste. Não substitui o elenco instalado.
	var source := back.fighter((reals[0] as Fighter).id)
	source.look0 = source.look.duplicate(true)
	source.look0["measurements"] = [source.height_cm, source.reach_cm, source.natural_kg]
	source.height_cm += 2
	source.reach_cm += 3
	source.look.merge({"ed": 1, "marks": 2, "an_delts": 0.66, "an_orbit": -0.5, "freckle": 1,
		"stubble_tone": 4, "hs": 17, "er": 6, "cauliflower": 0.62}, true)
	VisualIdentity.sync(source)
	var path := "user://teste-elenco-visual.json"
	var original := JSON.stringify(d)
	_ok(RealWorld.export_file(path, back) and RealWorld.check_file(path) == "", "exportação do visual no elenco")
	_ok(JSON.stringify(d) == original, "a exportação não altera o arquivo de origem")
	var partial := Fighter.from_dict(source.to_dict())
	var sim_seed := partial.face_seed
	RosterLook.apply({"visual": {"semente": 33, "an_delts": 30, "ms": ["x"], "ed": 0, "fem": 9, "dna": 1}}, partial)
	_ok(partial.face_seed == sim_seed and partial.look.an_delts == 1.0 and not partial.look.has("ms") and partial.look.dna is Dictionary, "limites, tipos e semente da simulação protegidos")
	# Meio ano.
	for i in weeks:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	var champs := []
	for div: String in w.champions:
		var c := w.fighter(int(w.champions[div]))
		if c != null:
			champs.append("%s %s" % [div, c.display_name()])
	print("     depois de %d semanas: %s" % [weeks, ", ".join(champs)])
	_ok(true, "%d semanas andaram sem erro" % weeks)
	# Presidente do UFC no mundo real.
	RealWorld.pending = true
	RealWorld._doc = RealWorld._read(path)
	var wp := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#0B0B0D"), 50000000.0, 2028, "Las Vegas", "UFC APEX", true)
	RealWorld._doc = d
	var target: Fighter
	for athlete: Fighter in wp.fighters.values():
		if athlete.first == source.first and athlete.last == source.last and RealWorld.is_real_fighter(athlete):
			target = athlete
			break
	_ok(target != null and target.look.get("marks") == 2 and target.look.get("an_delts") == 0.66 and target.height_cm == source.height_cm and target.reach_cm == source.reach_cm, "outra carreira mantém marcas, corpo, altura e alcance")
	if target != null:
		var src := FaceGen.features(source.face_seed, source.eth, 27, source.look)
		var dst := FaceGen.features(target.face_seed, target.eth, 27, target.look)
		# O JSON lê a versão inteira do genoma como float. Compara cada eixo numérico.
		var same_dna: bool = src.dna.size() == dst.dna.size()
		for axis: String in src.dna:
			if not dst.dna.has(axis) or not is_equal_approx(float(src.dna[axis]), float(dst.dna[axis])):
				same_dna = false
		_ok(src.ink_seed == dst.ink_seed and same_dna and src.style == dst.style and src.skin == dst.skin and src.beard_col == dst.beard_col, "outra semente de carreira mantém o desenho escolhido")
	var cp := wp.fighter(int(wp.champions.get("M77", -1)))
	_ok(RealWorld.is_real(wp) and cp != null and cp.last == "Makhachev", "presidente do UFC: o mundo real vem junto (campeão %s)" % (cp.display_name() if cp != null else "?"))
	for i in 4:
		Career.advance_week(wp, true)
	_ok(true, "presidente: 4 semanas andaram sem erro")
	# A carreira fictícia seguinte volta aos nomes inventados.
	var w2 := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	_ok(not RealWorld.is_real(w2), "a carreira seguinte sem o pedido é fictícia")
	_ok(Promotions.circuit_name("UEFA") != "Cage Warriors", "e os circuitos voltam aos nomes inventados")
	_ok(w2.fighters.values().all(func(f: Fighter) -> bool: return not RealWorld.is_real_fighter(f)), "sem lutador real no mundo fictício")
	print("real_world_test: %s" % ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails > 0 else 0)
