extends Node

const Season = preload("res://scripts/reality/sim/season.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
const D = preload("res://scripts/reality/sim/defs.gd")
const Studio = preload("res://scripts/reality/sim/production.gd")
var checks := 0
var errors := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHA ", label)
		errors += 1


func sample() -> RefCounted:
	var s := Season.new()
	s.talk = Talk.new()
	s.text_on = true
	s.rich = true
	s.create({"modo": "participante", "participantes": 12, "dias": 40, "adulto": true}, 75213, [], 0)
	s.talk.set_cast(s.cast)
	for i in 2:
		var p: RefCounted = s.cast[i]
		p.orientacao = "b"
		p.idade = 35
		p.drunk = 0.0
		p.taken = false
		p.emo.fill(0.0)
		p.loc = s.cast[0].loc + i * Vector3.RIGHT
		p.needs.fill(0.94)
		for k: int in [D.ATRA, D.CONF, D.INTI, D.RECI, D.ADMI, D.AFIN, D.LEAL]: p.rel[1 - i][k] = 0.78
	return s


func _ready() -> void:
	_limits()
	_consequences()
	_respond()
	_evidence()
	_time()
	_renew()
	_persist()
	_ai()
	print("%d verificações, %d erros" % [checks, errors])
	get_tree().quit(1 if errors > 0 else 0)


func _ask(s: RefCounted, topic: String, answer: int) -> Dictionary:
	var p: RefCounted = s.cast[0]
	var a: RefCounted = s.cast[1]
	s.social.hearts.start(a, p, topic)
	check(s.prompt.get("tipo") == "afetos", "pergunta de " + topic)
	if s.prompt.is_empty(): return {}
	check(s.prompt.opcoes.size() == 3 and not s.prompt.texto.contains("{"), "três opções")
	var line: String = s.prompt.frase
	s.answer(answer)
	var c: Dictionary = s.convs.get(p.conv, {})
	check(c.has("afetos") and c.priv, "em particular")
	if c.is_empty(): return {}
	check(c.lines.size() == 3 and c.lines[0].txt == line and c.lines[1].id == 0, "continuidade entre escolha e cena")
	check(c.afetos.resposta == answer and c.ok == (answer == 0), "decisão da pessoa")
	check(c.who.size() == 2 and not s.can_hear(s.cast[2], c), "sem testemunhas")
	return c


func _done(s: RefCounted, c: Dictionary) -> void:
	if c.is_empty(): return
	s.now = c.t1
	s.social.finish(c)


func _limits() -> void:
	var s := sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	var h: RefCounted = s.social.hearts
	check(h.options(a, b) == ["interesse"], "primeiro passo")
	check(s.social.start(a, b, D.db().inter_by.nos_dois).is_empty(), "sem convite genérico")
	s.cruise = true
	check(h.options(a, b).is_empty() and h.options(b, a).is_empty(), "avançar o relógio não autoriza a iniciativa")
	s.cruise = false
	s.cfg.adulto = false
	check(h.options(a, b).is_empty(), "controle de conteúdo")
	s.cfg.adulto = true
	a.idade = 21
	check(h.options(a, b).is_empty(), "idade")
	a.idade = 35
	a.drunk = 0.13
	check(h.options(a, b).is_empty() and h.options(b, a).is_empty(), "sobriedade dos dois")
	a.drunk = 0.0
	b.orientacao = "h" if b.sexo == a.sexo else "g"
	check(h.options(a, b).is_empty(), "compatibilidade mútua")
	b.orientacao = "b"
	b.limits[1] = s.now + 3
	check(h.options(a, b).is_empty(), "respeita uma recusa anterior")
	s.now += 4
	var c := _ask(s, "interesse", 0)
	if c.is_empty(): return
	var count: int = s.events.size()
	check(s.social.withdraw(b) and s.events.size() == count and a.affairs.is_empty(), "retirada cancela a declaração")
	check(h.options(a, b).is_empty(), "pausa depois de interromper")


func _consequences() -> void:
	var s := sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	var h: RefCounted = s.social.hearts
	_done(s, _ask(s, "interesse", 0))
	check(h.phase(a, 0) == "sintonia" and h.phase(b, 1) == "sintonia", "interesse mútuo")
	check(a.partner < 0 and b.partner < 0 and a.kissed.is_empty(), "conversa não autoriza beijo nem compromisso")
	var ev: Dictionary = s.events[-1]
	check(ev.d.reservado and not ev.d.has("trecho") and not ev.d.has("afetos"), "registro sem conteúdo íntimo")
	check(not Studio.pin(s, ev.id) and s.audience.episode([ev]).is_empty(), "não entra no episódio")
	check(h.options(b, a).is_empty(), "sem insistir")
	s.now += 1000.0
	var bias: float = h.vote_bias(a, 0)
	_done(s, _ask(s, "jogo", 0))
	check(a.affairs[0].livre and b.affairs[1].livre, "independência combinada")
	check(h.vote_bias(a, 0) > bias and h.vote_bias(a, 0) < 0.0, "ainda se importa mas não vota em bloco")
	s.now += 1000.0
	check("jogo" not in h.options(a, b), "não reabre assunto resolvido")
	s.strat.after_vote({0: 3, 1: 2}, false)
	check(not a.affairs[0].has("votacao"), "voto secreto não altera a confiança")
	var trust: float = a.rel[0][D.CONF]
	s.strat.after_vote({0: 3, 1: 2}, true)
	check(a.affairs[0].has("votacao") and b.affairs[1].has("votacao") and a.rel[0][D.CONF] > trust, "divergir em público fortalece quem fez o acordo")
	_done(s, _ask(s, "encontro", 2))
	s.now += 1441
	check("encontro" not in h.options(a, b), "quem convidou não insiste")
	check("encontro" in h.options(b, a), "quem recusou decide se volta a convidar")


func _respond() -> void:
	var s := sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	var h: RefCounted = s.social.hearts
	_done(s, _ask(s, "interesse", 1))
	check(h.phase(a, 0) == "pausa" and h.phase(b, 1) == "pausa", "pedido de tempo")
	check(s.social.restricted(a, b, D.db().inter_by.beijar), "sem contato após pedir tempo")
	s.now += 1441.0
	_done(s, _ask(s, "interesse", 2))
	s.now += 1441.0
	check(h.options(a, b).is_empty(), "quem recebeu um não não pode insistir")
	check(h.options(b, a) == ["recomeco"], "quem disse não pode abrir a conversa")
	check(s.social.restricted(b, a, D.db().inter_by.flertar), "amizade não implica flerte")
	var c: Dictionary = h.start(b, a, "recomeco", 2)
	check(not c.is_empty() and c.ok, "a resposta do NPC não pode ser forçada")
	_done(s, c)
	check(h.phase(a, 0) == "novo" and a.partner < 0, "sem restaurar namoro automaticamente")
	s = sample()
	s.cast[1].rel[0][D.ATRA] = 0.0
	c = s.social.hearts.start(s.cast[0], s.cast[1], "interesse", 0)
	check(not c.is_empty() and not c.ok, "interesse não correspondido")


func _evidence() -> void:
	var s := sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	var h: RefCounted = s.social.hearts
	a.partner = 0
	b.partner = 1
	s.strat.after_vote({1: 0}, false)
	check("voto" not in h.options(b, a), "urna secreta não revela o voto")
	s.strat.after_vote({1: 0}, true)
	check("voto" in h.options(b, a) and "voto" not in h.options(a, b), "só a pessoa atingida sabe como se sentiu")
	var c: Dictionary = h.start(b, a, "voto")
	check(c.lines[0].txt.contains("votação"), "lembrança da votação aberta")
	_done(s, c)
	check(not b.affairs[1].has("incomodo"), "conversa encerra a dúvida")
	s.now += 1441.0
	s.social.jealous(b, 1, 2, 0.4, true)
	check("ciume" in h.options(b, a), "fofoca chega por fonte conhecida")
	c = h.start(b, a, "ciume")
	check(c.lines[0].txt.contains("Me falaram") and c.lines[0].txt.contains(s.cast[2].apelido), "rumor não vira certeza")
	_done(s, c)
	s.now += 1441.0
	s.social.jealous(b, 1, 3, 0.32)
	c = h.start(b, a, "ciume")
	check(c.lines[0].txt.contains("Eu vi") and c.lines[0].txt.contains(s.cast[3].apelido), "vi a cena")
	_done(s, c)


func _time() -> void:
	for elapsed in [1.0, 10.0]:
		var s := sample()
		var a: RefCounted = s.cast[1]
		var b: RefCounted = s.cast[0]
		a.partner = 0
		b.partner = 1
		_done(s, _ask(s, "encontro", 0))
		check(a.act.has("encontro_romantico") and a.slot != b.slot, "encontro em locais distintos")
		if not a.act.has("juntos"): continue
		s.now = minf(a.act.ate, a.act.juntos + elapsed)
		s._end_act(a)
		s._end_act(b)
		check(s.freq.get("afetos_encontro_real", 0) == int(elapsed > 4), "só depois de conviver")
		check(a.affairs[0].get("minutos", 0) == b.affairs[1].get("minutos", 0), "mesmo tempo vivido")


func _renew() -> void:
	var s := sample()
	var a: RefCounted = s.cast[1]
	var b: RefCounted = s.cast[0]
	a.kissed[0] = 1
	b.kissed[1] = 1
	_done(s, _ask(s, "leve", 0))
	check(s.social.hearts.phase(a, 0) == "leve", "ficada sem compromisso")
	a.partner = 0
	b.partner = 1
	check(s.social.restricted(a, s.cast[2], D.db().inter_by.assumir_casal), "sem sobrescrever namoro ativo")
	var c: Dictionary = s.social.start(b, a, D.db().inter_by.terminar, {}, {"ok": false})
	_done(s, c)
	check(a.partner < 0 and b.partner < 0, "término independe de aceite")
	check(s.social.hearts.options(a, b).is_empty(), "intervalo após término")
	s.now += 2881
	check(s.social.hearts.options(a, b) == ["recomeco"], "o contato não volta sozinho")
	_done(s, _ask(s, "recomeco", 0))
	check(s.social.restricted(a, b, D.db().inter_by.assumir_casal), "um recomeço não se apoia em beijos antigos")
	a.kissed[0] += 1
	b.kissed[1] += 1
	s.social.hearts.public_step({"inter": "beijar", "ok": true}, a, b)
	check(s.social.hearts.phase(a, 0) == "ficando", "novo gesto muda o vínculo")


func _persist() -> void:
	var s := sample()
	var path := "user://teste-afetos-%s.save" % OS.get_process_id()
	var c := _ask(s, "interesse", 0)
	check(s.save_file(path), "gravar em conversa")
	s = sample()
	check(s.load_file(path), "retomar conversa")
	_done(s, s.convs[c.id])
	check(s.save_file(path), "gravar histórico")
	s = sample()
	check(s.load_file(path), "retomar histórico")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(s.social.hearts.phase(s.cast[1], 0) == "sintonia" and s.cast[0].affairs[1].passos.size() == 1, "persistência das duas perspectivas")
	var legacy: Dictionary = s.to_dict()
	for p: Dictionary in legacy.cast: p.erase("affairs")
	s.from_dict(legacy)
	check(s.cast[0].affairs.is_empty(), "partidas anteriores não inventam histórias")


func _ai() -> void:
	var s := sample()
	var p: RefCounted = s.cast[1]
	p.talked[0] = 100
	check(s.social.hearts.consider(p) and s.prompt.get("tipo") == "afetos", "iniciativa de NPC próximo")
	check(s.prompt.get("tema") == "interesse", "convite específico")
