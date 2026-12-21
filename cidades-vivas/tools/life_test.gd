extends Node
## Confere a vida interior dos moradores (LifeSystem + Mind): quem ouve tiro reage cada um do seu
## jeito (e criança nunca chega perto do perigo), batida junta curiosos, testemunha liga para a
## polícia, vizinhos conversam e a notícia passa de boca em boca, o jogador fica com fama, o dia
## a dia deixa lembranças e a agenda ganha missa, caminhada e saída à noite.
##   godot --headless --path . -- --tool=life_test

var g: Node
var life: LifeSystem
var reg: RegionSim
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().process_frame


func _outside(radius: float) -> Array:
	var out: Array = []
	for p: Person in reg.people:
		if p.alive() and p.state != Person.AWAY and p.state != Person.RIDE and p.pos.distance_to(g.player.global_position) < radius:
			out.append(p)
	return out


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	life = g.life
	reg = g.region
	if life == null or reg == null:
		print("FALHA: sem LifeSystem ou sem RegionSim")
		get_tree().quit(1)
		return
	Clock.advance(maxf(18.2 * 60.0 - Clock.minute_of_day(), 0.0))
	await _secs(8.0)
	print("18h: %d moradores ativos, %d na rua a até 70 m do jogador, %d corpos, simulação %.2f ms por quadro" % [reg.people.size(), _outside(70.0).size(), g.npcs.bodies.size(), reg.cost_ms])

	# 1) jeito, emoção e memória
	var some: Person = _outside(200.0)[0] if not _outside(200.0).is_empty() else reg.people[0]
	var m := life.mind(some)
	print("exemplo: %s, %d anos, traços %s, eixos %s" % [some.full_name(), some.age, some.traits, m.axes])
	var m_again := Mind.axes_for(some, life.cfg)
	if m_again != m.axes:
		_fail("o jeito da pessoa muda de uma conta para outra")
	m.emo.clear()                      # pode já estar com raiva de um encontrão na rua
	m.feel("raiva", 0.8)
	m.decay(25.0, life.cfg)
	if absf(float(m.emo.get("raiva", 0.0)) - 0.4) > 0.02:
		_fail("a raiva não caiu pela metade na meia-vida (ficou %.2f)" % float(m.emo.get("raiva", 0.0)))
	m.emo.erase("raiva")

	# 2) tiros perto do jogador: cada um reage de um jeito; criança nunca se aproxima
	var pp: Vector3 = g.player.global_position
	var near := _outside(70.0)
	var dist0 := {}
	for p: Person in near:
		dist0[p.id] = p.pos.distance_to(pp)
	g.sim.scare(pp, 45.0, "disparo", true)
	await _frames(4)
	var resp: Dictionary = (life.stats["respostas"] as Dictionary).duplicate()
	print("tiros: %d pessoas perceberam; respostas %s" % [int(life.stats["percebeu"]), resp])
	if int(life.stats["percebeu"]) == 0:
		_fail("ninguém percebeu os tiros")
	if resp.size() < 2 and int(life.stats["percebeu"]) >= 8:
		_fail("todo mundo reagiu igual aos tiros")
	var fleeing := 0
	var kids := 0
	for p: Person in near:
		if p.state == Person.FLEE:
			fleeing += 1
		if p.age < 13 and p.mind != null:
			kids += 1
			var r := String((p.mind as Mind).react)
			if r != "" and not r in LifeSystem.CHILD_OK:
				_fail("criança de %d anos escolheu a resposta '%s'" % [p.age, r])
	await _secs(4.0)
	for p: Person in near:
		if p.age < 13 and p.alive() and p.state != Person.AWAY and p.mind != null and String((p.mind as Mind).react) != "procurar_responsavel":
			if p.pos.distance_to(pp) < float(dist0[p.id]) - 2.0:
				_fail("criança de %d anos andou na direção dos tiros" % p.age)
	print("        %d fugindo, %d crianças por perto; opinião média sobre o jogador entre quem viu: %.2f" % [fleeing, kids, _avg_opinion(near)])
	if _avg_opinion(near) >= 0.0 and int(life.stats["percebeu"]) > 3:
		_fail("ninguém ficou com má impressão de quem atirou")

	# 3) ligação para a polícia: quem liga termina a ligação e o jogador fica procurado
	var caller: Person = null
	for p: Person in reg.people:
		if p.is_adult() and p.alive() and p.state != Person.AWAY and p.state != Person.FLEE and p.pos.distance_to(pp) > 20.0 and p.pos.distance_to(pp) < 400.0:
			caller = p
			break
	if caller:
		g.crime.clear()
		var cm := life.mind(caller)
		cm.clear_reaction()
		var calls0 := life.calls.size()
		life._do(reg, caller, cm, "ligar_policia", life.cfg["respostas"]["ligar_policia"], pp, {"by_player": true}, {})
		print("ligação: %s (%s) está '%s'" % [caller.display_name(), caller.pose, caller.label])
		await _secs(14.0)
		print("        chamados registrados: %d, estrelas do jogador: %d" % [life.calls.size() - calls0, g.crime.wanted])
		if life.calls.size() == calls0:
			_fail("a ligação para a polícia não foi registrada")
		if g.crime.wanted < 1:
			_fail("a polícia não foi atrás do jogador depois da ligação")
		g.crime.clear()

	# 4) batida de carro: junta curiosos
	await _secs(6.0)
	Clock.advance(30.0)
	await _secs(3.0)
	var r0: Dictionary = (life.stats["respostas"] as Dictionary).duplicate()
	var crash := pp + Vector3(6, 0, 4)
	Bus.noise.emit(crash, 45.0, "batida", null)
	await _frames(4)
	var r1: Dictionary = life.stats["respostas"]
	var curious := int(r1.get("aproximar", 0)) - int(r0.get("aproximar", 0))
	var looks := int(r1.get("olhar", 0)) - int(r0.get("olhar", 0))
	print("batida: %d foram ver de perto, %d ficaram olhando, %d filmando, %d socorrendo, %d ligando" % [curious, looks, int(r1.get("filmar", 0)) - int(r0.get("filmar", 0)), int(r1.get("socorrer", 0)) - int(r0.get("socorrer", 0)), int(r1.get("ligar_socorro", 0)) - int(r0.get("ligar_socorro", 0))])

	# 5) conversa de vizinhos e notícia de boca em boca
	var a: Person = null
	var b: Person = null
	var adults: Array = []
	for p: Person in reg.people:
		if p.is_adult() and p.alive() and p.state != Person.AWAY and p.state != Person.FLEE:
			adults.append(p)
	for i in adults.size():
		for j in range(i + 1, adults.size()):
			var x: Person = adults[i]
			var y: Person = adults[j]
			if not (x.get_meta("familia", []) as Array).has(y.id) and life._know(x, y, life.mind(x)):
				a = x
				b = y
				break
		if a:
			break
	if a == null:
		_fail("não achei dois vizinhos adultos na rua para conversar")
	else:
		var am := life.mind(a)
		var bm := life.mind(b)
		am.clear_reaction()
		bm.clear_reaction()
		am.mem.clear()
		bm.opinion.erase(Mind.PLAYER)
		am.remember(Clock.minutes, "teste@fofoca", "Viu um assalto na praça", 0.9, -0.8, Mind.PLAYER, a.pos, true)
		(am.mem[-1] as Dictionary)["conta"] = "assaltaram uma pessoa na praça"
		life._chat(a, b, am, bm, life.cfg["conversa"], Clock.minutes)
		print("conversa: %s e %s: '%s' / '%s'; fala: \"%s\"" % [a.display_name(), b.display_name(), a.label, b.label, a.line])
		if a.pose != "conversar" or b.state != Person.ACT:
			_fail("os dois não pararam para conversar")
		if not bm.knows("teste@fofoca"):
			_fail("a notícia não passou adiante na conversa")
		if bm.opinion_of(Mind.PLAYER) >= 0.0:
			_fail("quem ouviu a notícia não mudou de opinião sobre o jogador")
		print("        %s agora sabe (\"%s\") e a opinião sobre o jogador foi para %.2f" % [b.display_name(), String(bm.mem[-1]["texto"]), bm.opinion_of(Mind.PLAYER)])
		print("        ficha: ", life.dossier(b))
	await _secs(12.0)
	print("rua em 12 s: %d conversas, %d cumprimentos, %d notícias passadas" % [int(life.stats["conversas"]), int(life.stats["cumprimentos"]), int(life.stats["fofocas"])])

	# 6) dia a dia: lembranças do que aconteceu ontem e hoje
	var with_event := 0
	var sample := 0
	var texts := {}
	for p: Person in reg.people:
		if sample >= 600:
			break
		sample += 1
		var pm := life.mind(p)
		for e: Dictionary in pm.mem:
			if String(e["chave"]).begins_with("dia@"):
				with_event += 1
				texts[String(e["texto"])] = int(texts.get(String(e["texto"]), 0)) + 1
				break
	print("dia a dia: %d de %d pessoas têm algo marcante de ontem ou hoje; %s" % [with_event, sample, texts])
	if with_event == 0:
		_fail("ninguém teve acontecimento do dia")

	# 7) agenda: domingo tem missa, e o jeito de cada um aparece
	var extra := {}
	var bad := 0
	for day in [5, 6]:                  # dia 5 = sábado, dia 6 = domingo (o dia 0 é segunda)
		for p: Person in reg.people:
			var plan: Array = reg._plan(p, day)
			var last := -1.0
			for e: Array in plan:
				if float(e[0]) < last:
					bad += 1
				last = float(e[0])
				var lb := String((e[1] as Dictionary).get("rotulo", (e[1] as Dictionary).get("nome", "")))
				if lb in ["Na igreja", "Caminhando na praça", "Num bar da vizinhança"]:
					extra[lb] = int(extra.get(lb, 0)) + 1
	print("agenda de sábado e domingo: ", extra)
	if bad > 0:
		_fail("%d agendas fora de ordem" % bad)
	if extra.is_empty():
		_fail("nenhuma agenda ganhou missa, caminhada ou saída à noite")

	# 8) chuva: quem está parado na rua vai embora
	if Weather.current:
		var out0 := 0
		for p: Person in life._on_screen():
			if p.bid < 0 and p.state == Person.ACT:
				out0 += 1
		for p: Person in life._on_screen():
			if p.mind != null:
				(p.mind as Mind).clear_reaction()
				(p.mind as Mind).react_until = 0.0
		var rr0 := int((life.stats["respostas"] as Dictionary).get("abrigar", 0))
		Weather.current.force("temporal")
		Weather.current.rain = 1.0
		await _secs(2.0)
		print("chuva: %d estavam parados ao ar livre na tela; %d saíram para se abrigar" % [out0, int((life.stats["respostas"] as Dictionary).get("abrigar", 0)) - rr0])
	print("contadores: ", life.stats)
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)


func _avg_opinion(list: Array) -> float:
	var s := 0.0
	var n := 0
	for p: Person in list:
		if p.mind != null and (p.mind as Mind).opinion.has(Mind.PLAYER):
			s += (p.mind as Mind).opinion_of(Mind.PLAYER)
			n += 1
	return s / maxf(n, 1)
