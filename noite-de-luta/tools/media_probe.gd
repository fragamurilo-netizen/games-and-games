extends SceneTree
## Sonda do noticiário, entrevistas, decisões de campanha e persistência.

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


## Também usado nas capturas de tela. A súmula é sintética e os atletas são fictícios.
static func scene_world() -> GameWorld:
	var w := GameWorld.new()
	w.seed = 2718
	w.rng.seed = w.seed
	w.week = 21
	var team := Team.new()
	team.id = w.new_id()
	w.user_team_id = team.id
	team.name = "Equipe Horizonte"
	team.short = "EHO"
	w.teams[team.id] = team
	var people: Array = []
	var names := [["Lucas", "Barreto"], ["Adilson", "Vidal"], ["João", "Furtado"], ["Caio", "Pires"], ["Felipe", "Luz"], ["Davi", "Russo"]]
	for i in names.size():
		var f := FighterGenerator.make(w, "M70", 81.0, 29, false, "BRA")
		f.first = names[i][0]
		f.last = names[i][1]
		f.nickname = ""
		f.city = "Recife"
		f.popularity = 70.0 - i
		f.record.w = 15 - i
		f.team_id = team.id if i == 0 else -1
		w.fighters[f.id] = f
		people.append(f)
	var a: Fighter = people[0]
	var o: Fighter = people[1]
	var champ: Fighter = people[2]
	a.traits = ["estrategista", "frio"]
	o.traits = ["showman", "falastrao"]
	champ.traits = ["guerreiro", "falastrao"]
	w.champions.M70 = champ.id
	w.rankings.M70 = [a.id, o.id, people[3].id, people[4].id, people[5].id]
	w.site.rk5 = {"M70": [o.id, a.id, people[3].id, people[4].id]}
	var ev := FightEvent.new()
	ev.id = w.new_id()
	ev.name = "Arena do Norte 82"
	ev.week = w.week
	ev.nation = "BRA"
	ev.city = "Recife"
	ev.tier = 2
	w.events[ev.id] = ev
	var b := Bout.new()
	b.id = w.new_id()
	b.week = w.week
	b.event_id = ev.id
	b.a = a.id
	b.b = o.id
	b.main_event = true
	a.bout_id = b.id
	o.bout_id = b.id
	ev.bouts.append(b.id)
	w.bouts[b.id] = b
	return w


static func settle(w: GameWorld, b: Bout) -> void:
	b.status = "feita"
	w.event(b.event_id).done = true
	w.fighter(b.a).bout_id = -1
	w.fighter(b.b).bout_id = -1
	b.result = {"method": "DEC", "winner": 0, "winner_id": b.a, "round": 3,
		"stats": [{"sig_land": 58, "sig_att": 124, "counters": 11}, {"sig_land": 61, "sig_att": 140}],
		"cards": [[29, 28], [28, 29], [29, 28]],
		"rcards": [[[10, 9], [9, 10], [10, 9]], [[10, 9], [9, 10], [9, 10]], [[10, 9], [9, 10], [10, 9]]]}
	Press.after_fight(w, b, b.a, "DEC")


func _roles_and_choices() -> void:
	var voices := {}
	var w := scene_world()
	var b: Bout = w.bouts.values()[0]
	var me := w.fighter(b.a)
	var rival := w.fighter(b.b)
	var initial := w.rng.state
	for key: String in Persona.TRAITS:
		me.traits = [key]
		voices[Persona.voice(me)] = true
		check(not Persona.mic_advice(me).is_empty(), "orientação de " + key)
	check(voices.size() >= 6, "variação da personalidade")
	me.traits = ["humilde", "disciplinado"]
	check(Persona.mic_fit(me, "provocar") < 0, "provocação desconfortável")
	var before := me.morale
	Press.presser_pick(w, b, "provocar")
	check(me.morale < before and Rivalry.heat(w, me, rival) > 0, "custo da provocação")
	Social.callout(w, rival, me, "Outra vez?")
	var pending := Decisions.find(w, "crise", me.id)
	check(not pending.is_empty() and Social.pitches(w, me).is_empty(), "crise impede campanha")
	if not pending.is_empty():
		check(not Decisions.resolve(w, int(pending.id), 1).is_empty(), "resposta à crise")
		check(Decisions.resolve(w, int(pending.id), 1).is_empty(), "resposta única")
	settle(w, b)
	b.result.winner_id = b.b
	var options := Press.talk_options(w, b)
	check(options.any(func(o): return o.key == "juizes"), "cartões após derrota")
	var media := Noticiario.insights(w, b)
	check(not media.is_empty(), "matéria independente da entrevista")
	b.result.method = "EMP"
	b.result.winner_id = -1
	check(Social.result_voice(w, b, me).contains("Empate"), "empate")
	b.result.method = "SR"
	check(Social.result_voice(w, b, me).is_empty(), "sem resultado")
	check(w.rng.state == initial, "decisões não gastam sorteios do mundo")
	var alt := scene_world()
	var bout: Bout = alt.bouts.values()[0]
	Press.presser_pick(alt, bout, "prometer")
	var star := alt.fighter(bout.a)
	var previous := float(star.social.get("m", 1.0))
	Press.after_fight(alt, bout, star.id, "KO" if bout.press.kind == "ko" else "FIN")
	check(float(star.social.get("m", 1.0)) > previous, "promessa cumprida")
	bout.status = "feita"
	bout.result = {"method": "DEC", "winner_id": bout.b, "ballots": [1, 0, 1]}
	check(Noticiario.detail(alt, bout).contains("Dois votaram"), "voto pela luta inteira")
	alt.week += 1
	Combate.week(alt)
	var told := (Combate.editions(alt).back().a as Array).filter(func(a: Dictionary) -> bool: return int(a.get("bout", -1)) == bout.id and a.k == "resultado")
	check(told.size() == 1 and String(told[0].by) != "", "a luta da casa sai uma vez, assinada")
	check(Social.publish(alt, star, "desafio", -41).is_empty(), "alvo desatualizado")
	var upcoming := scene_world()
	var signed: Bout = upcoming.bouts.values()[0]
	signed.week += 4
	upcoming.event(signed.event_id).week = signed.week
	upcoming.fighter(signed.a).team_id = -1
	Noticiario._announce(upcoming)
	Noticiario._announce(upcoming)
	check(Social.feed(upcoming).size() == 1 and Social.feed(upcoming)[0].has("reply"), "anúncio e resposta sem duplicar")
	var analyst := scene_world()
	var completed: Bout = analyst.bouts.values()[0]
	settle(analyst, completed)
	var speaker := analyst.fighter(completed.a)
	speaker.history = [{"bout": completed.id}]
	check(int(Social.publish(analyst, speaker, "analise").get("b", -1)) == completed.id, "campanha de análise com vínculo à luta")
	print("Vozes identificadas nos perfis de teste — ", voices.keys())


func _initialize() -> void:
	_roles_and_choices()
	var w := scene_world()
	var b: Bout = w.bouts.values()[0]
	var me := w.fighter(b.a)
	var opp := w.fighter(b.b)
	var seed_state := w.rng.state
	check(Press.presser_pick(w, b, "inexistente").text == "" and not Press.done(b), "opção inválida")
	var res := Press.presser_pick(w, b, "prometer")
	check(res.post.t == b.press.q and res.post.has("reply"), "coletiva")
	check(Press.presser_pick(w, b, "respeito").text == "" and Social.feed(w).size() == 1, "coletiva única")
	Social.reaction(w, opp, me, "Amanhã é o dia.", "pesagem", b.id)
	settle(w, b)
	check(b.press.has("followup") and b.press.followup.contains("Ganhei"), "promessa descumprida")
	var count := Social.feed(w).size()
	Press.after_fight(w, b, b.a, "DEC")
	check(Social.feed(w).size() == count, "cobrança única")
	var opts := Press.talk_options(w, b)
	check(opts.any(func(o): return o.key == "analise" and o.quote.contains("11")), "a análise usa os contragolpes")
	check(Press.talk_pick(w, b, {"key": "chamar", "target": -44}).text == "", "alvo inválido")
	var belt := opts.filter(func(o): return o.key == "cinturao")
	check(not belt.is_empty(), "disputa de cinturão")
	if not belt.is_empty():
		var quote := Press.talk_pick(w, b, belt[0])
		check(quote.post.has("reply") and quote.post.t == belt[0].quote, "resposta ao desafio")
		check(Press.talk_pick(w, b, belt[0]).text == "", "entrevista única")
		print("Entrevista em ", w.event(b.event_id).name, " — ", quote.post)
	w.week += 1
	var analysis := Noticiario.detail(w, b)
	check(analysis.contains("3º") and analysis.contains(me.short_name()), "round divergente")
	print(analysis)
	Noticiario._ranking(w)
	check(w.news[-1].kind == "ranking" and w.news[-1].text.contains(me.display_name()), "o ranking conta quem subiu mais")
	Combate.week(w)
	var arts := (Combate.editions(w).back().a as Array).filter(func(a: Dictionary) -> bool: return int(a.get("bout", -1)) == b.id and a.k == "resultado")
	check(arts.size() == 1 and str(arts[0].p).contains(b.press.tq) and str(arts[0].p).contains(b.press.followup), "matéria liga as decisões")
	Social.week(w)
	check(Social.timeline(w, "todas", b.id).filter(func(p): return int(p.f) == me.id and p.k == "vitoria").is_empty(), "sem vitória genérica sobre a entrevista")
	check(w.rng.state == seed_state, "sorteio do mundo")
	check(Social.publish(w, opp, "torcida").is_empty(), "não publica pelo adversário")
	Repute.ensure(me)
	var old := me.image
	check(not Social.publish(w, me, "equipe").is_empty() and me.image > old, "publicação muda imagem")
	check(Social.publish(w, me, "equipe").is_empty(), "toque duplo")
	var copy := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	var loaded := copy.fighter(me.id)
	check(Social.timeline(copy, "seguindo", b.id).size() >= 3 and copy.bout(b.id).press.reply == b.press.reply, "save e feed")
	copy.week += 1
	check(not Social.can_publish(copy, loaded), "intervalo individual")
	copy.week += 3
	check(Social.can_publish(copy, loaded), "fim do intervalo")
	var c := copy.fighter(copy.champions.M70)
	check(not Social.publish(copy, loaded, "desafio", c.id).is_empty(), "desafio ao campeão")
	check(Rivalry.heat(copy, loaded, c) > 0.0, "rivalidade")
	copy.week += 4
	copy.role = "presidente"
	check(not Social.can_publish(copy, loaded), "presidente não controla conta de atleta")
	copy.site.feed = [{"f": loaded.id, "t": "Teste antigo", "k": "treino", "wk": copy.week}]
	check(Social.timeline(copy, "alta").size() == 1, "post legado")
	for i in 180:
		Social.post(copy, loaded, "treino", str(i))
	check(Social.feed(copy).size() == Social.FEED_MAX, "limite do arquivo")
	print("Imprensa e redes — ", failures, " falhas")
	quit(1 if failures else 0)
