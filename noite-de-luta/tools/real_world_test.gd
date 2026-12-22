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


func _check_measures(reals: Array, back: GameWorld) -> void:
	var heights := 0
	var reaches := 0
	var weights := 0
	var bad := []
	for fighter: Fighter in reals:
		var row := RealWorld.entry_of(fighter).duplicate()
		# 3.67: a altura que faltava no elenco vem da ficha de refino.
		var fine := RealRefino.row(row)
		if not row.has("altura") and fine.has("alt"):
			row["altura"] = int(fine["alt"])
		var saved := back.fighter(fighter.id)
		var flags := int(saved.vida.get("medidas", 0))
		var kg := RealWorld.profile_kg(saved)
		if (flags & 1) != 0:
			heights += 1
		if (flags & 2) != 0:
			reaches += 1
		if kg > 0.0:
			weights += 1
		var valid := ((flags & 1) != 0) == row.has("altura") and ((flags & 2) != 0) == row.has("envergadura")
		valid = valid and saved.height_cm == int(row.get("altura", fighter.height_cm))
		valid = valid and saved.reach_cm == int(row.get("envergadura", fighter.reach_cm))
		valid = valid and is_equal_approx(kg, float(row.get("peso_ficha", 0.0)))
		valid = valid and ((flags & 4) != 0) == row.has("peso_habitual")
		if not valid:
			bad.append(fighter.display_name())
	_ok(heights >= 750 and reaches >= 739 and weights >= 740 and bad.is_empty(),
		"%d alturas, %d envergaduras, %d pesos publicados após carregar a carreira, falhas %s" % [heights, reaches, weights, str(bad)])
	var invalid := [{"altura": "179"}, {"altura": 72}, {"altura": 175.9}, {"envergadura": -1}, {"envergadura": 71},
		{"altura": 180, "envergadura": 206}, {"altura": 180, "envergadura": 164}, {"peso_habitual": 155},
		{"peso_habitual": false}, {"peso_habitual": -5}, {"peso_ficha": INF}, {"peso_ficha": "70 kg"}]
	var rejected := invalid.all(func(row: Dictionary) -> bool: return RealWorld._measure_error(row, "M70") != "")
	_ok(rejected, "rejeita polegadas, libras, texto, frações de cm e proporções inválidas")
	_ok(RealWorld._measure_error({"altura": 163, "envergadura": 150}, "F52") == "", "aceita as medidas publicadas de Puja Tomar")
	_ok(RealWorld._measure_error({"peso_habitual": 96.0}, "M120") == "" and RealWorld._measure_error({"peso_habitual": 90.0}, "M120") != "", "peso-pesado pode andar abaixo de 104 kg")
	_ok(RealWorld._measure_error({"altura": 183}, "M77") == "" and RealWorld._measure_error({"envergadura": 188}, "M77") == "", "aceita medidas parciais")
	# A mesma validação precisa barrar arquivos de elenco, antes de aplicar os dados.
	var fixture := "user://teste-medidas-elenco.json"
	var file := FileAccess.open(fixture, FileAccess.WRITE)
	file.store_string(JSON.stringify({"categorias": {"M70": [{"sobrenome": "Amostra", "altura": 70}]}}))
	file.close()
	_ok(RealWorld.check_file(fixture).contains("altura"), "arquivo de elenco recusa altura em polegadas")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	var legacy := Fighter.new()
	legacy.vida["real"] = 1
	legacy.natural_kg = 80.0
	_ok(RealWorld.profile_kg(legacy) == 0.0, "peso habitual em save antigo não se torna peso publicado")


## 3.23: quem é das outras ligas tem a carreira da ESPN (RealBouts, lutas_ligas.json).
func _check_league_careers(w: GameWorld, people: Array) -> void:
	var lig: Array = people.filter(func(f: Fighter) -> bool: return f.vida.has("ligas"))
	var full := 0
	var bad_len: Array = []
	var bad_keys: Array = []
	var bad_mirror: Array = []
	var links := 0
	var reps := 0
	var temper := 0
	var hinted := 0
	for f: Fighter in lig:
		var it := RealBouts.league_item(String(f.vida["ligas"]))
		var real := RealBouts.before_game(w, f)
		var past := PastFights.of(w, f)
		var n_real := past.filter(func(h: Dictionary) -> bool: return bool(h.get("real", false))).size()
		if past.size() != f.fights() - f.history.size() or n_real != real.size():
			bad_len.append("%s %d/%d/%d" % [f.display_name(), past.size(), n_real, real.size()])
		var cnt := {}
		for b: Array in real:
			var k := RealBouts.count_key(b)
			cnt[k] = int(cnt.get(k, 0)) + 1
		for k: String in cnt:
			if int(f.record.get(k, 0)) < int(cnt[k]):
				bad_keys.append("%s %s" % [f.display_name(), k])
		var r := f.record
		if int(r.ko_w) + int(r.sub_w) + int(r.dec_w) != int(r.w) or int(r.ko_l) + int(r.sub_l) + int(r.dec_l) != int(r.l):
			bad_keys.append("%s soma" % f.display_name())
		if RealBouts.complete(f):
			full += 1
		if f.vida.has("rep"):
			reps += 1
		# 3.67: os traços vêm da ficha de refino (carreira inteira); sem ela, da lista da ESPN.
		var fine: Dictionary = RealRefino._doc().get(RealBouts.key_of(f), {})
		if fine.has("t"):
			hinted += 1
			var own: Variant = RealWorld.entry_of(f).get("tracos")
			if f.traits == Array(own if own is Array and (own as Array).size() >= 2 else fine["t"]):
				temper += 1
		elif it.has("traco"):
			hinted += 1
			if f.traits.has(String(it["traco"])):
				temper += 1
		for h: Dictionary in past:
			var o := w.fighter(int(h.get("opp", -1)))
			if not bool(h.get("real", false)) or o == null:
				continue
			links += 1
			var back := PastFights.of(w, o).filter(func(x: Dictionary) -> bool: return int(x.get("opp", -1)) == f.id and int(x["week"]) == int(h["week"]))
			var want := String({"V": "D", "D": "V"}.get(String(h["res"]), String(h["res"])))
			if back.size() != 1 or String(back[0]["res"]) != want:
				bad_mirror.append("%s x %s" % [f.display_name(), o.display_name()])
	print("     carreiras da ESPN: %d (inteiras %d), adversários ligados %d, repertório %d, traço %d de %d" % [lig.size(), full, links, reps, temper, hinted])
	_ok(lig.size() >= 280, "atletas das outras ligas com a carreira de verdade (%d)" % lig.size())
	_ok(bad_len.is_empty(), "o histórico tem uma luta por luta do cartel e todas as de verdade %s" % str(bad_len.slice(0, 5)))
	_ok(bad_keys.is_empty(), "o cartel cobre as lutas de verdade de cada tipo %s" % str(bad_keys.slice(0, 5)))
	_ok(links >= 100 and bad_mirror.is_empty(), "a luta aparece dos dois lados (%d, erros %s)" % [links, str(bad_mirror.slice(0, 5))])
	_ok(reps >= lig.size() * 0.9 and temper == hinted, "repertório e traço pela carreira (%d, %d de %d)" % [reps, temper, hinted])
	var mck: Array = people.filter(func(f: Fighter) -> bool: return f.first == "AJ" and f.last == "McKee")
	var mpast := PastFights.of(w, mck[0]) if not mck.is_empty() else []
	_ok(not mpast.is_empty() and String((mpast.back() as Dictionary)["event"]).contains("Rizin") and RealBouts.complete(mck[0]) and mpast.all(func(h: Dictionary) -> bool: return bool(h.get("real", false))),
		"AJ McKee com a carreira inteira de verdade, até o Super Rizin (%d lutas)" % mpast.size())
	var abd: Array = people.filter(func(f: Fighter) -> bool: return f.last == "Abdouraguimov")
	# Os golpes escritos no elenco (jab, direto) continuam valendo; a carreira põe o jogo e as finalizações.
	_ok(not abd.is_empty() and RealRep.game_style(abd[0]) == "finalizador" and float((RealRep.of(abd[0]).get("s", {}) as Dictionary).get("mata_leao", 0.0)) >= 6.0
		and (abd[0] as Fighter).sig == "jab", "Abdouraguimov finalizador de mata-leão, com o jab escrito no elenco")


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
	var everyone := w.fighters.values().filter(func(f: Fighter) -> bool: return RealWorld.is_real_fighter(f))
	# O elenco regional e do ONE (3.18) fica à parte: não está no arquivo editável do elenco.
	var regional := everyone.filter(func(f: Fighter) -> bool: return f.vida.has("liga_real"))
	var prospects := everyone.filter(func(f: Fighter) -> bool: return f.vida.has("promessa"))
	var reals := everyone.filter(func(f: Fighter) -> bool: return not f.vida.has("liga_real") and not f.vida.has("promessa"))
	_ok(reals.size() == RealWorld.count(), "todos os %d do arquivo estão no mundo (%d)" % [RealWorld.count(), reals.size()])
	# As promessas do arquivo próprio mais os prospectos marcados nas ligas regionais (3.37).
	var listed := 0
	for div: String in (DataDB._load(RealWorld.PROSPECTS).get("categorias", {}) as Dictionary):
		listed += (DataDB._load(RealWorld.PROSPECTS)["categorias"][div] as Array).size()
	_ok(prospects.size() >= listed, "as promessas do arquivo entraram (%d, arquivo %d)" % [prospects.size(), listed])
	for need: String in ["Bunes", "Barlow", "Frunza", "Romious", "Rongzhu", "Sumudaerji"]:
		_ok(prospects.any(func(f: Fighter) -> bool: return f.last == need), "promessa " + need)
	var reg_rows := 0
	var reg_champs := {}
	for div: String in (DataDB._load(RealWorld.REGIONAL).get("categorias", {}) as Dictionary):
		for e: Dictionary in DataDB._load(RealWorld.REGIONAL)["categorias"][div]:
			reg_rows += 1
			if String(e.get("org", "")) == "one" and bool(e.get("campeao", false)):
				reg_champs[div] = true
	# 3.48: o elenco regional inteiro entra (vagas livres e, depois, vagas novas).
	_ok(regional.size() >= reg_rows - 5 and regional.size() <= reg_rows, "elenco regional e do ONE no mundo (%d de %d)" % [regional.size(), reg_rows])
	var one_roster := regional.filter(func(f: Fighter) -> bool: return Leagues.org_of(f) == "zen" and String(f.vida.get("liga_real", "")) == "one").size()
	print("     elenco regional: %d (ONE na liga: %d)" % [regional.size(), one_roster])
	_check_league_careers(w, everyone)
	var champs_ok := 0
	var pfl := 0
	var contracted := 0
	var written := 0
	var inferred := 0
	var invalid := []
	_ok(Leagues.world_tournament(w) and Leagues.prize(w) == 500000.0, "bônus por título do torneio da PFL")
	var draw := Bout.new()
	draw.a = 10
	draw.b = 20
	draw.result = {"cards": [[30, 27], [28, 29], [28, 28]]}
	var bracket := {"q": [20, 12, 10]}
	_ok(Leagues._advance_on_draw(bracket, draw) == 10, "empate no torneio usa a soma dos pontos")
	draw.result = {"cards": [[29, 28], [28, 29], [28, 28]]}
	_ok(Leagues._advance_on_draw(bracket, draw) == 20, "persistindo o empate, passa o cabeça de chave, mesmo no outro canto")
	_ok(UfcSample.complement("mma", {"s": 920, "n": 2}) == "", "duas lutas não bastam para atribuir uma segunda escola")
	for athlete: Fighter in reals:
		var entry := RealWorld.entry_of(athlete)
		if entry.has("estilo2"):
			written += 1
			if entry.estilo2 != athlete.base2:
				invalid.append(athlete.last)
		elif athlete.base2 != "":
			inferred += 1
		if athlete.base == athlete.base2 or (athlete.base2 != "" and not Styles.bases().has(athlete.base2)):
			invalid.append(athlete.last)
		if detail and athlete.last in ["Makhachev", "Topuria", "Gaethje", "Harrison", "Pereira", "Ditcheva", "Nemkov"]:
			print("     ", athlete.display_name(), " · ", Styles.describe(athlete), " · ", athlete.division)
		if entry.has("pfl"):
			pfl += 1
			if athlete.league.get("o", "") == "vfl":
				contracted += 1
	_ok(invalid.is_empty() and written >= 250 and inferred > 0, "%d duplas definidas, %d por amostra, erros %s" % [written, inferred, str(invalid)])
	_ok(pfl >= 74 and contracted == pfl, "%d atletas da PFL, %d na liga de temporada" % [pfl, contracted])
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
	_ok(not mak.is_empty() and w.team(mak[0].team_id) != null and w.team(mak[0].team_id).name == "American Kickboxing Academy", "Makhachev na American Kickboxing Academy conforme a equipe atual")
	_ok(not mak.is_empty() and mak[0].record_text().begins_with("29-1"), "cartel do arquivo (Makhachev %s)" % (mak[0].record_text() if not mak.is_empty() else "?"))
	_ok(Promotions.circuit_name("UEFA") == "Cage Warriors" and Promotions.circuit_ident("AFC")["logo"] == "BRAVE", "circuitos com nome e sigla reais")
	# Rosto, corpo e jeito de cada um (1.78).
	var bad: Array = []
	for div: String in cats:
		for e: Dictionary in cats[div]:
			var v: Dictionary = e.get("visual", {})
			if v.has("cabelo") and FaceGen.HAIR_STYLES.find(String(v["cabelo"])) < 0:
				bad.append(String(e["sobrenome"]) + " cabelo")
			if v.has("barba") and FaceGen.BEARDS.find(String(v["barba"])) < 0:
				bad.append(String(e["sobrenome"]) + " barba")
			if e.has("etnia") and not DataDB.ethnicities().has(String(e["etnia"])):
				bad.append(String(e["sobrenome"]) + " etnia")
	_ok(bad.is_empty(), "cabelo, barba e etnia do arquivo existem no jogo %s" % str(bad))
	var mk1: Fighter = mak[0] if not mak.is_empty() else null
	_ok(mk1 != null and int(mk1.look.get("hs", -1)) == FaceGen.HAIR_STYLES.find("Máquina 2") and mk1.eth == NameGenerator.ethnicity_index("cau") and int(mk1.look.get("er", 0)) == 6,
		"Makhachev com cabelo na máquina, rosto do Cáucaso e orelha de lutador")
	var per: Array = reals.filter(func(f: Fighter) -> bool: return f.first == "Alex" and f.last == "Pereira")
	_ok(not per.is_empty() and int((per[0] as Fighter).look.get("fs", -1)) == FaceGen.FACE_SHAPES.find("Retangular") and (per[0] as Fighter).look.has("fx"),
		"Pereira com o rosto da ficha (formato e ajuste fino)")
	var usm: Array = reals.filter(func(f: Fighter) -> bool: return f.last == "Usman")
	var uf: Dictionary = FaceGen.features((usm[0] as Fighter).face_seed, (usm[0] as Fighter).eth, 39, (usm[0] as Fighter).look) if not usm.is_empty() else {}
	_ok(not uf.is_empty() and float(uf["gray"]) == 0.0 and (uf["beard_col"] as Color).v < 0.3, "Usman sem barba branca sorteada")
	var ade: Array = reals.filter(func(f: Fighter) -> bool: return f.last == "Adesanya")
	_ok(not ade.is_empty() and (ade[0] as Fighter).traits == ["showman", "falastrao"] and not Bio.lines(w, ade[0]).is_empty() and String(Bio.lines(w, ade[0])[0]).contains("Lagos"),
		"Adesanya showman, com a história de Lagos")
	var off := 0
	var persona := 0
	var summed := 0
	for athlete: Fighter in everyone:
		var fam := Styles.family(athlete.base)
		var hands := athlete.a("maos") + athlete.a("chutes")
		var ground := athlete.a("queda") + athlete.a("finalizacao")
		if fam == "agarrada" and ground + 6.0 < hands:
			off += 1
		elif fam == "trocacao" and hands + 6.0 < ground:
			off += 1
		if athlete.traits.size() == 2 and Persona.TRAITS.has(String(athlete.traits[0])) and Persona.TRAITS.has(String(athlete.traits[1])) and not Persona._clashes(String(athlete.traits[0]), [String(athlete.traits[1])]):
			persona += 1
		var rec: Dictionary = athlete.record
		if int(rec.w) == int(rec.ko_w) + int(rec.sub_w) + int(rec.dec_w) and int(rec.l) == int(rec.ko_l) + int(rec.sub_l) + int(rec.dec_l):
			summed += 1
	_ok(off * 20 <= everyone.size(), "estilo e atributos contam a mesma história (%d fora de %d)" % [off, everyone.size()])
	_ok(persona == everyone.size(), "cada atleta real tem dois traços que combinam (%d de %d)" % [persona, everyone.size()])
	_ok(summed == everyone.size(), "o cartel fecha a conta dos métodos (%d de %d)" % [summed, everyone.size()])
	var mor: Array = reals.filter(func(f: Fighter) -> bool: return f.last == "Morales")
	_ok(not mor.is_empty() and Bio.lines(w, mor[0]).size() >= 3, "sem história no arquivo, a biografia gerada continua")
	# A história de verdade do UFC (1.78).
	_ok(History.legend("royce").get("s", "") == "Gracie" and History.fighter_of(w, "royce") != null, "Royce Gracie está na história")
	var hw: Array = History.reigns(w, "M120")
	_ok(not hw.is_empty() and String(hw[0]["name"]) == "Mark Coleman", "o primeiro campeão dos pesados é Mark Coleman (%s)" % (String(hw[0]["name"]) if not hw.is_empty() else "?"))
	var last_hw: Dictionary = hw[hw.size() - 1] if not hw.is_empty() else {}
	_ok(not last_hw.is_empty() and int(last_hw["id"]) == int(w.champions["M120"]) and int(last_hw["end"]) == History.END_NOW, "o reinado de Gane segue aberto")
	_ok(not last_hw.is_empty() and int(last_hw["def"]) == 1, "Gane com uma defesa (%s)" % (str(last_hw.get("def", "?"))))
	var all_ok := 0
	for div: String in cats:
		var rr: Array = History.reigns(w, div)
		if not rr.is_empty() and int(rr[rr.size() - 1]["id"]) == int(w.champions.get(div, -2)) and bool(rr[0]["hist"]):
			all_ok += 1
	_ok(all_ok == cats.size(), "linhagem real até o campeão de hoje (%d de %d)" % [all_ok, cats.size()])
	var anderson := History.fighter_of(w, "anderson")
	_ok(anderson != null and anderson.retired and anderson.title_defenses == 10, "Anderson Silva aposentado com 10 defesas (%s)" % (str(anderson.title_defenses) if anderson != null else "?"))
	var mk2 := History.fighter_of(w, "makhachev")
	_ok(mk2 != null and not mk2.retired and RealWorld.is_real_fighter(mk2) and mk2.titles_won == 2 and mk2.record_text().begins_with("29-1"), "Makhachev é a lenda e o lutador do elenco (%d cinturões, %s)" % [mk2.titles_won if mk2 != null else -1, mk2.record_text() if mk2 != null else "?"])
	_ok(w.hall.any(func(h: Dictionary) -> bool: return String(h["name"]).contains("Royce")), "Royce no Hall da Fama")
	_ok(Leagues.short_of("vfl") == "PFL" and Leagues.name_of("zen") == "ONE Championship", "ligas rivais com nome real")
	_ok((History.doc().get("outras", []) as Array).size() >= 6, "Pride, WEC, Strikeforce, Bellator, PFL e ONE na história")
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
	_check_measures(reals, back)
	_ok(Leagues.spec(back, "vfl").divs.size() == 8, "o save guarda as oito categorias do torneio da PFL")
	back.event_counters.erase("_pfl8")
	_ok(Leagues.spec(back, "vfl").divs.size() == 6 and Leagues.prize(back) == 1000000.0, "save anterior mantém seis categorias e prêmio")
	var extra := FightEvent.new()
	extra.kind = "vfl"
	extra.week = Leagues.PFL_EXTRA_QF
	_ok(Leagues.stage_divs(extra, w) == ["M61", "M84"] and Leagues.stage_divs(extra, back).is_empty(), "data extra atende só as categorias novas")
	var samples := 0
	var checks := 0
	for f: Fighter in reals:
		var d1 := UfcSample.of(f)
		if d1.is_empty():
			continue
		samples += 1
		var loaded := back.fighter(f.id)
		var info := RealWorld.entry_of(f)
		var valid := loaded != null and UfcSample.of(loaded) == d1 and int(d1.s) > 0
		valid = valid and int(d1.sig) <= int(d1.sig_att) and int(d1.td) <= int(d1.td_att)
		valid = valid and (d1.recent as Array).size() == mini(int(d1.n), 5)
		valid = valid and int(info.get("altura", f.height_cm)) == f.height_cm
		valid = valid and int(info.get("envergadura", f.reach_cm)) == f.reach_cm
		valid = valid and int(f.record.w) == int(f.record.ko_w + f.record.sub_w + f.record.dec_w)
		valid = valid and int(f.record.l) == int(f.record.ko_l + f.record.sub_l + f.record.dec_l)
		if valid:
			checks += 1
		else:
			print("Rever amostra ", f.display_name())
	_ok(samples >= 645 and samples == checks, "vínculos, medidas e cartéis conferidos após o save (%d de %d)" % [checks, samples])
	_ok(UfcSample._rate(1, 1, 0.4, 20) < UfcSample._rate(50, 100, 0.4, 20), "uma tentativa tem pouco peso")
	var totals := CareerStats.blank()
	totals.merge({"n": 10, "t": 6000.0, "sa": 1000, "sl": 500}, true)
	var observed := {"n": 5, "s": 900, "sig": 50, "sig_att": 140, "td": 2, "td_att": 3, "sub": 0,
		"opp_sig": 30, "opp_sig_att": 88, "opp_td": 0, "opp_td_att": 2, "kd": 0, "opp_kd": 1, "ctrl": 10}
	CareerStats._include_sample(totals, observed)
	_ok(totals.n == 10 and totals.t == 3900 and totals.sl == 300 and totals.sa == 640, "amostra substitui só a parte conhecida sem somar lutas")
	_ok(RealWorld.count() >= 742 and gyms.size() >= 36, "elenco ampliado e academias em todas as categorias")
	var edited := Fighter.new()
	RealWorld._record(edited, {"cartel": "14-2-1", "sem_resultado": 2}, {})
	_ok(edited.record.nc == 2 and edited.record.d == 1, "lutas sem resultado ficam separadas dos empates")
	RealWorld._record(edited, {"cartel": "7-1", "nocautes": 1, "finalizacoes": 5}, {"ko_w": 7})
	_ok(edited.record.ko_w == 1 and edited.record.sub_w == 5 and edited.record.dec_w == 1, "elenco editado prevalece sobre a amostra")
	_ok(back.fighters.values().filter(func(f: Fighter) -> bool: return RealWorld.is_real_fighter(f)).size() == everyone.size(), "o save guarda quem é real")
	# Usa uma cópia do save e um arquivo de teste. Não substitui o elenco instalado.
	var source := back.fighter(int(back.champions["M120"]))
	source.look0 = source.look.duplicate(true)
	source.look0["measurements"] = [source.height_cm, source.reach_cm, source.natural_kg]
	source.height_cm += 2
	source.reach_cm += 3
	source.natural_kg = 96.0
	source.look.merge({"ed": 1, "marks": 2, "an_delts": 0.66, "an_orbit": -0.5, "freckle": 1,
		"stubble_tone": 4, "portrait_turn": -0.75, "portrait_pitch": 0.55, "portrait_roll": 0.25, "drawn_portrait": 1, "hs": 17, "er": 6, "cauliflower": 0.62}, true)
	VisualIdentity.sync(source)
	var path := "user://teste-elenco-visual.json"
	var original := JSON.stringify(d)
	_ok(RealWorld.export_file(path, back) and RealWorld.check_file(path) == "", "exportação do visual no elenco")
	_ok(JSON.stringify(d) == original, "a exportação não altera o arquivo de origem")
	var partial := Fighter.from_dict(source.to_dict())
	var sim_seed := partial.face_seed
	RosterLook.apply({"visual": {"semente": 33, "an_delts": 30, "ms": ["x"], "ed": 0, "fem": 9, "dna": 1}}, partial)
	_ok(partial.face_seed == sim_seed and partial.look.an_delts == 1.0 and not partial.look.has("ms") and partial.look.dna is Dictionary, "limites, tipos e semente da simulação protegidos")
	for org: String in ["zen", "vfl"]:
		var mock := FightEvent.new()
		mock.kind = org
		mock.tier = 1
		mock.name = "PFL World Tournament 42" if org == "vfl" else "ONE 21"
		_ok(Promotions.identity(w, mock) == Promotions.ident_of_name(w, mock.name), "marca de %s preservada no histórico" % Leagues.short_of(org))
	# Meio ano.
	for i in weeks:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		Career.advance_week(w, true)
	if weeks >= 47:
		var results := {}
		var errors := []
		var legs: Dictionary = Leagues.season(w).get("b", {})
		for bout: Bout in w.bouts.values():
			if bout.lg not in ["vfl:qf", "vfl:sf", "vfl:f", "zen:t"] or bout.status == "cancelada":
				continue
			results[bout.lg] = int(results.get(bout.lg, 0)) + 1
			if bout.rounds != (5 if bout.lg in ["vfl:f", "zen:t"] else 3):
				errors.append([bout.id, bout.rounds])
		var champs_count := 0
		for flight: Dictionary in legs.values():
			if int(flight.get("ch", -1)) >= 0:
				champs_count += 1
		_ok(errors.is_empty() and results.has_all(["vfl:qf", "vfl:sf", "vfl:f", "zen:t"]), "rounds em todas as etapas e títulos %s, erros %s" % [str(results), str(errors)])
		_ok(legs.size() == 8 and champs_count == 8, "%d títulos em %d categorias" % [champs_count, legs.size()])
	var champs := []
	for div: String in w.champions:
		var c := w.fighter(int(w.champions[div]))
		if c != null:
			champs.append("%s %s" % [div, c.display_name()])
	print("     depois de %d semanas: %s" % [weeks, ", ".join(champs)])
	_ok(true, "%d semanas andaram sem erro" % weeks)
	# O cinturão do ONE nasce na primeira semana (Leagues.ensure) com o campeão de verdade.
	var one_real := 0
	for div: String in reg_champs:
		var ch := Leagues.champion(w, "zen", div)
		if ch != null and String(ch.vida.get("liga_real", "")) == "one":
			one_real += 1
	_ok(one_real == reg_champs.size(), "campeões de verdade do ONE com o cinturão (%d de %d)" % [one_real, reg_champs.size()])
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
		_ok(is_equal_approx(target.natural_kg, source.natural_kg) and (int(target.vida.medidas) & 4) != 0, "peso habitual editado mantido na carreira seguinte")
		_ok(is_equal_approx(RealWorld.profile_kg(target), RealWorld.profile_kg(source)) and not is_equal_approx(RealWorld.profile_kg(target), target.natural_kg), "peso publicado e peso habitual continuam separados")
		var src := FaceGen.features(source.face_seed, source.eth, 27, source.look)
		var dst := FaceGen.features(target.face_seed, target.eth, 27, target.look)
		# O JSON lê a versão inteira do genoma como float. Compara cada eixo numérico.
		_ok(dst.portrait_turn == -0.75 and dst.portrait_roll == 0.25 and is_equal_approx(dst.portrait_pitch, 0.55), "o perfil respeita a pose editada")
		_ok(target.look.get("gr") == source.look.get("gr") and not target.look.has("drawn_portrait"), "mantém o grisalho e separa a preferência local de foto")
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
	_ok(History.legend("royce").is_empty() and Leagues.short_of("vfl") == "VFL", "a história e as ligas voltam às inventadas")
	_ok(w2.fighters.values().all(func(f: Fighter) -> bool: return not RealWorld.is_real_fighter(f)), "sem lutador real no mundo fictício")
	print("real_world_test: %s" % ("tudo certo" if fails == 0 else "%d falha(s)" % fails))
	quit(1 if fails > 0 else 0)
