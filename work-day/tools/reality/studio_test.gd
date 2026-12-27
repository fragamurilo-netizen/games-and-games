extends Node

const Season = preload("res://scripts/reality/sim/season.gd")
const Studio = preload("res://scripts/reality/sim/production.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
var errors := 0
var checks := 0


func verify(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA ", label)


func season(mode: String, with_text := true) -> RefCounted:
	var s := Season.new()
	if with_text: s.talk = Talk.new()
	s.text_on = with_text
	s.rich = with_text
	s.create({"modo": mode, "participantes": 12, "dias": 40, "festas": 0}, 4132, [], 0 if mode == "participante" else -1)
	if with_text: s.talk.set_cast(s.cast)
	return s


func resume(s: RefCounted) -> RefCounted:
	var path := "user://vigiados_teste/estudio.sav"
	DirAccess.make_dir_recursive_absolute("user://vigiados_teste")
	verify(s.save_file(path), "gravação")
	var loaded := Season.new()
	loaded.talk = Talk.new()
	verify(loaded.load_file(path), "leitura")
	loaded.text_on = true
	loaded.rich = true
	loaded.talk.set_cast(loaded.cast)
	if loaded.rng.state != s.rng.state or loaded.now != s.now:
		print("Divergência: %.16f x %.16f, sorteio " % [loaded.now, s.now], loaded.rng.state, " x ", s.rng.state)
	verify(loaded.rng.state == s.rng.state and loaded.now == s.now, "retoma o relógio e a semente")
	verify(loaded.space.occ == s.space.occ, "ocupação dos lugares")
	return loaded


func privacy() -> bool:
	var s := season("participante")
	verify(s.confined() and not Studio.pin(s, s.events[0]["id"]), "participante sem acesso à edição")
	verify(not s.agenda.any(func(e: Dictionary) -> bool: return e["etapa"] == "festa"), "zero festas")
	var p: RefCounted = s.cast[0]
	var q: RefCounted = s.cast[1]
	var c := {"room": "S", "inter": "combinar_voto", "priv": true, "who": [1, 2], "a": 1}
	p.loc = q.loc + Vector3.RIGHT
	verify(s.can_hear(p, c), "perto de uma conversa")
	p.room = "K"
	verify(not s.can_hear(p, c), "parede bloqueia a fala")
	p.room = "S"
	p.loc = q.loc + 2 * Vector3.RIGHT
	verify(not s.can_hear(p, c), "distância de sussurro")
	s.social.start(q, p, D.db().inter_by["abracar"])
	verify(s.prompt.get("tipo") == "convite" and p.conv < 0, "espera a decisão")
	s = resume(s)
	s.answer(0)
	p = s.cast[0]
	q = s.cast[1]
	verify(p.conv < 0 and q.conv < 0, "recusa respeitada")
	s.social.boundary(q, p, "flertar")
	verify(s.social.restricted(q, p, D.db().inter_by["beijar"]), "limite cruzado entre interações")
	p.limits.clear()
	q.drunk = 0.7
	verify(s.social.restricted(q, p, D.db().inter_by["beijar"]), "álcool e consentimento")
	q.drunk = 0.0
	s.ask("entrevista", "E hoje?", [], {"fatos": [], "respostas": []})
	s.answer("Vou seguir meu instinto.")
	verify(s.events[-1]["d"]["txt"] == ["Vou seguir meu instinto."] and s.events[-1]["privado"], "entrevista")
	q.promises.append({"a": 0, "tipo": "protecao", "abs": s.now})
	s.strat.after_vote({1: 0, 2: 3, 3: 2}, false)
	verify(not p.mem.any(func(m: Dictionary) -> bool: return m["tipo"] == "voto_contra"), "voto secreto não dá certeza")
	verify(q.st["promessas_quebradas"] == 0, "sem descoberta sobrenatural")
	s.strat.after_vote({1: 0, 2: 3, 3: 2}, true)
	verify(q.st["promessas_quebradas"] == 1 and p.memv.has(1), "voto aberto expõe a traição")
	q.promises.append({"a": 0, "tipo": "voto", "alvo": 5, "abs": s.now})
	s.strat.after_vote({1: 4}, false)
	var info: int = q.promises[-1]["urna"]
	s.social.learn(p, info, 0.45, 3)
	verify(q.st["promessas_quebradas"] == 1, "o boato isolado não prova que o acordo foi quebrado")
	s.social.learn(p, info, 0.85, 2)
	s.social.learn(p, info, 1.0, 1)
	verify(q.st["promessas_quebradas"] == 2 and p.mem[-1]["fonte"] == 2, "a descoberta posterior mantém a fonte sem duplicar o efeito")
	var plan: Array = s.strat.planner.solve(p, 3, "alianca", s.now, false)
	verify(plan.size() >= 2 and plan[-1] == "propor_alianca", "plano com pré-condições")
	s.event("agressao", [1, 2], "S", 0.9, {}, false)
	s.event("pazes", [2, 1], "S", 0.4, {}, false)
	verify(not s.story.has("rivalidade", [1, 2]) and s.story.has("reconciliacao", [1, 2]), "ordem das cenas")
	s.remove(p, "secreto")
	verify(s.confined() and p.room == "X" and not s.can_hear(p, c), "isolamento no quarto secreto")
	s.story.clips.append({"id": 45, "quem": [0, 1], "ar": true, "tipo": "consolo", "d": {"palco": [{}], "trecho": [{}]}})
	verify(s.story.highlights(0).is_empty(), "sem acesso a trajetórias no quarto secreto")
	s.cer.come_back({"id": p.id, "inicio": s.now})
	verify(s.story.highlights(0).is_empty(), "sem acesso a trajetórias durante o confinamento")
	verify(s.confined() and p.room == "S" and p.in_house(), "retorno sem sair do modo participante")
	return true


func director() -> bool:
	var s := season("diretor")
	var funds := Studio.cash(s)
	var first: Dictionary = s.agenda[0]
	var before := float(first["abs"])
	verify(Studio.advance_slot(s, first, -60) and first["abs"] == before - 60, "edição do calendário")
	var trial: Dictionary = D.db().provas[0]
	verify(Studio.commission(s, trial, "No limite", 0.8, "memoria", "lider"), "criação de prova")
	verify(not Studio.commission(s, trial, "Outra", 0.6, "memoria", "lider") and Studio.cash(s) == funds - 35, "sem cobrança duplicada")
	verify(Studio.sign_contract(s, 0) and not Studio.sign_contract(s, 2), "exclusividade do patrocínio")
	var selected: Dictionary = s.event("consolo", [1, 2], "S", 0.2, {}, false)
	verify(Studio.pin(s, selected["id"]), "destacar cena")
	s.run_until(1820.0)
	verify(s.story.days[0]["destaques"][0] == selected["id"], "ordem da edição")
	verify(s.flags["balanco"]["valor"] == 45, "receita do patrocinador")
	verify(s.audience.polls.size() == 1 and not s.audience.feed.is_empty(), "enquete e repercussão")
	s.story.days[0]["chamada"] = "Destaque da casa"
	s.cfg["decor"] = "Mata"
	s = resume(s)
	verify(s.story.days[0].get("chamada") == "Destaque da casa" and s.cfg.get("decor") == "Mata", "cenografia e chamada persistentes")
	verify(not s.story.days[0].evs.is_empty() and s.story.days[0].evs.size() <= 8, "montagem disponível")
	verify(not s.story.clips.is_empty(), "reprise persistente")
	var recorded: Dictionary = s.story.clips[0]
	var hero: int = recorded.quem[0]
	var duplicate: Dictionary = recorded.duplicate(true)
	duplicate.id = -99
	duplicate.ar = false
	s.story.clips.push_front(duplicate)
	var scenes: Array = s.story.highlights(hero)
	verify(not scenes.is_empty() and scenes.all(func(ev: Dictionary) -> bool: return ev.ar and hero in ev.quem), "somente cenas exibidas da pessoa após carregar")
	s.story.clips.pop_front()
	var current: Dictionary = s.weather()
	var state: int = s.rng.state
	s.weather_at(s.now + 7900.0)
	verify(current == s.weather() and state == s.rng.state, "tempo da reprise não altera o clima ou o sorteio da casa")
	var start: int = s.day()
	while s.day() < start + 24 and not s.finished and Studio.eligible(s).size() < 2:
		s.run_until(s.now + 180.0)
	verify(s.trials.any(func(d: Dictionary) -> bool: return d["nome"] == "No limite"), "prova aplicada")
	var total: int = s.inside.size()
	var id := Studio.return_vote(s)
	verify(id >= 0 and s.inside.size() == total + 1 and id in s.inside, "repescagem")
	verify(Studio.return_vote(s) < 0, "limite da repescagem")
	s.run_until(41 * 1440.0)
	verify(s.finished and s.champion in s.inside and s.out_order.size() == 11, "resultado final sem duplicidade")
	var reel: Array = s.story.highlights(s.champion)
	verify(reel.size() == 10, "montagem da final")
	var ids := []
	var previous := -1.0
	for ev: Dictionary in reel:
		verify(ev.abs >= previous and not ids.has(ev.id) and s.champion in ev.quem, "capítulo em ordem e sem repetição")
		ids.append(ev.id)
		previous = ev.abs
	var shared: Dictionary = s.story.clips.filter(func(ev: Dictionary) -> bool: return ev.quem.size() > 1)[0]
	var duo: Array = s.story.highlights(shared.quem[0], shared.quem[1])
	verify(not duo.is_empty() and duo.all(func(ev: Dictionary) -> bool: return shared.quem[0] in ev.quem and shared.quem[1] in ev.quem), "filtrar dupla")
	print("Diretor  /  ", s.day(), " dias  /  ", s.audience.feed.size(), " posts  /  ", s.story.clips.size(), " reprises")
	return true


func participant() -> bool:
	var s := season("participante", false)
	var played := 0
	var votes := 0
	for i in 1500:
		if s.finished: break
		s.run_until(42 * 1440.0)
		var pr: Dictionary = s.prompt
		if pr.is_empty(): break
		if pr["tipo"] == "prova":
			played += 1
			s.answer(0.86)
		elif pr.has("n"):
			s.answer(pr["opcoes"].slice(0, pr["n"]).map(func(x: Dictionary) -> int: return x["id"]))
		elif pr["tipo"] == "convite":
			s.answer(0)
		else:
			if pr["tipo"] == "voto": votes += 1
			s.answer(pr["opcoes"][0]["id"])
	verify(s.finished and not s.confined() and played > 0, "participante chega ao fim")
	print("Participante  /  ", played, " provas  /  ", votes, " votos")
	return true


func sandbox() -> bool:
	var s := season("sandbox", false)
	var p: RefCounted = s.cast[0]
	var diff := {"traits": {"empatia": 0.95, "inseguranca": 0.0}, "skills": {"memoria": 0.77}}
	p.needs[1] = 0.03
	p.needs[2] = 0.01
	s._decide(p)
	verify(p.act["id"] == "beber_agua" and p.slot >= 0, "a árvore resolve a sede crítica antes do sono")
	var feeling: float = p.emo[2]
	verify(Studio.edit_cast(s, 0, diff), "edição de ficha")
	verify(is_equal_approx(p.tv[D.db().trait_names.find("empatia")], 0.95) and is_equal_approx(p.skills["memoria"], 0.77), "aptidão e traço atualizados")
	verify(p.emo[2] == feeling and is_equal_approx(p.emo_base[2], 0.05), "emoção não muda instantaneamente")
	s = resume(s)
	verify(is_equal_approx(s.cast[0].t("empatia"), 0.95), "edição persistente")
	s.cfg["modo"] = "diretor"
	verify(not Studio.edit_cast(s, 0, diff), "produção não altera a personalidade")
	return true


func intimacy() -> bool:
	var s := season("diretor")
	var a: RefCounted = s.cast[0]
	var b: RefCounted = s.cast[1]
	for p: RefCounted in [a, b]:
		p.idade = 27
		p.orientacao = "b"
		p.drunk = 0.0
		p.emo[1] = 0.0
		p.emo[3] = 0.0
		var q: RefCounted = b if p == a else a
		p.kissed[q.id] = 1
		for ix: int in [D.ATRA, D.CONF, D.INTI]: p.rel[q.id][ix] = 0.84
	var night: Dictionary = D.db().inter_by.noite_juntos
	s.now = 1320.0
	s.cfg.adulto = false
	verify(s.social.start(a, b, night, {}, {"ok": true}).is_empty(), "controle de conteúdo adulto")
	s.cfg.adulto = true
	b.drunk = 0.18
	verify(s.social.restricted(a, b, night), "sobriedade para a noite")
	b.drunk = 0.0
	var c: Dictionary = s.social.start(a, b, night, {}, {"ok": true})
	verify(not c.is_empty() and c.ok, "convite aceito")
	verify(c.lines.size() == 2 and c.lines[1].t < c.t0 + 6 and c.lines[1].id == b.id, "aceite antes de apagar a luz")
	var before: int = s.events.size()
	verify(s.social.withdraw(b) and s.events.size() == before and a.conv == -1 and b.conv == -1, "retirar consentimento não conclui a noite")
	verify(s.social.restricted(b, a, night) and s.social.restricted(a, b, night), "pausa nas duas direções")
	b.limits.clear()
	c = s.social.start(a, b, D.db().inter_by.combinar_limites, {}, {"ok": true})
	verify(c.lines.size() == 2 and c.lines[1].id == b.id, "diálogo de limites")
	s.now = c.t1
	s.social.finish(c)
	verify(s.social.restricted(a, b, night) and not s.social.restricted(a, b, D.db().inter_by.carinho), "respeitar o ritmo combinado")
	s = resume(s)
	a = s.cast[0]
	b = s.cast[1]
	verify(s.social.restricted(a, b, night), "acordo persistente")
	var older: Dictionary = s.to_dict()
	older.erase("clock64")
	var legacy := Season.new()
	legacy.from_dict(older)
	verify(legacy.now == s.now and legacy.rng.state == s.rng.state, "lê o relógio no formato anterior")
	s.now += 1441.0
	c = s.social.start(a, b, night, {}, {"ok": true})
	s.now = c.t1
	s.social.finish(c)
	var record: Dictionary = s.events[-1]
	verify(record.tipo == "noite_juntos" and record.d.reservado and not record.d.has("trecho"), "sem gravação da noite")
	verify(not Studio.pin(s, record.id) and s.audience.episode([record]).is_empty(), "sem edição ou divulgação do momento íntimo")
	var next: Dictionary = D.db().inter_by.dia_seguinte
	verify(s.social.restricted(b, a, next), "respeita o intervalo")
	s.now += 360
	verify(not s.social.restricted(b, a, next), "janela para conversa no dia seguinte")
	c = s.social.start(b, a, next, {}, {"ok": true})
	s.now = c.t1
	s.social.finish(c)
	verify(s.social.restricted(a, b, next), "conversa sobre uma noite não se repete")
	var promise: Dictionary = D.db().inter_by.exclusividade
	var end: Dictionary = D.db().inter_by.encerrar_acordo
	verify(s.social.restricted(a, b, end), "não encerra acordo inexistente")
	c = s.social.start(a, b, promise, {}, {"ok": true})
	s.now = c.t1
	s.social.finish(c)
	verify(s.social.bond(b.id, a.id).exclusivo and s.social.restricted(b, a, promise), "promessa recíproca")
	verify(not s.social.restricted(b, a, end), "acordo pode ser encerrado")
	a.taken = false
	a.partner = -1
	verify(s.social.context(a, s.cast[2]).comprometido > 0.0 and s.social.context(a, b).comprometido == 0.0, "o acordo muda os incentivos com terceiros")
	var listener: RefCounted = s.cast[2]
	listener.room = c.room
	listener.loc = a.loc
	verify(not s.can_hear(listener, c), "acordo reservado mesmo perto de terceiros")
	c = s.social.start(b, a, end, {}, {"ok": false})
	s.now = c.t1
	s.social.finish(c)
	verify(not s.social.bond(a.id, b.id).exclusivo, "não há veto ao fim do acordo")
	verify(s.social.restricted(a, b, promise) and s.social.context(a, listener).comprometido == 0.0, "fim do acordo e tempo antes de renegociar")
	s.now += 2881.0
	verify(not s.social.restricted(a, b, promise), "é possível renegociar mais tarde")
	b.orientacao = "h" if a.sexo == b.sexo else "g"
	verify(s.social.restricted(a, b, night), "respeita orientação do par")
	return true


func _ready() -> void:
	for test: Callable in [intimacy, privacy, director, participant, sandbox]:
		if test.call() != true: errors += 1
	print(checks, " verificações, ", errors, " erros")
	get_tree().quit(1 if errors else 0)
