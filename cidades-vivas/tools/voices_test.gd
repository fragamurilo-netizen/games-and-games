extends Node
## Confere a voz dos moradores: as falas dos JSON têm gravação nas vozes de adulto, cada pessoa
## fica sempre com a mesma voz e gente diferente tem voz diferente, a fala vira som no lugar de quem
## fala, não é cortada no meio, a boca acompanha, fala sem gravação sai em simlish, quem conversa
## não fica mudo e nada é escrito sobre a cabeça.
##   godot --headless --path . -- --tool=voices_test [--gravar=arquivo.wav]

var g: Node
var v: Voices
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", msg)


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _person(id: int, sex: String, age: int) -> Person:
	var p := Person.new()
	p.id = id
	p.sex = sex
	p.age = age
	return p


func _casting() -> void:
	var used: Dictionary = {}
	var tones: Dictionary = {}
	for id in 2000:
		var p := _person(id, "f" if id % 2 else "m", 5 + id * 7 % 83)
		var a := Voices.voice_of(p)
		_check(not a.is_empty() and a == Voices.voice_of(p), "pessoa %d sem voz fixa" % id)
		if a.is_empty():
			continue
		used[a.banco] = true
		tones["%s %.2f" % [a.banco, a.tom]] = true
		var kind := String(a.banco).left(1)
		_check(kind == ("c" if p.age < 13 else p.sex), "voz %s em quem é %s, %d anos" % [a.banco, p.sex, p.age])
	for b: Dictionary in Voices.cfg.bancos:
		_check(used.has(b.id), "voz %s gravada e ninguém usa" % b.id)
	print("vozes: %d bancos, %d combinações de voz e tom em 2000 pessoas" % [used.size(), tones.size()])


func _coverage() -> void:
	var lines: Array = []
	for key: String in DB.lines:
		if DB.lines[key] is Array and not key.begins_with("lembranca"):
			lines.append_array(DB.lines[key])
	for key: String in g.life.cfg.falas:
		if not key.begins_with("crianca"):
			lines.append_array(g.life.cfg.falas[key])
	for key: String in g.life.cfg.rodas.assuntos:
		if key != "brincar":
			for item: Dictionary in g.life.cfg.rodas.assuntos[key]:
				lines.append_array(item.falas)
	var missing: Dictionary = {}
	for sex: String in ["f", "m"]:
		for id in 40:
			for text: String in lines:
				if not text.contains("{") and not Voices.has_recording(_person(id, sex, 20 + id), text):
					missing[text] = true
	# Fala nova sem gravação não é erro: sai em simlish até alguém gravar.
	if not missing.is_empty():
		print("AVISO: %d falas sem gravação (rode tools/content/vozes.py): %s" % [missing.size(), missing.keys().slice(0, 5)])
	_check(missing.size() < lines.size() / 2, "a maior parte das falas está sem gravação")
	print("falas conferidas: %d" % lines.size())


func _run() -> void:
	seed(5)
	g = preload("res://scripts/game_root.gd").new()
	add_child(g)
	await _secs(4.0)
	v = g.voices
	_casting()
	_coverage()
	var near: Array[NpcBody] = []
	for i in 100:
		near.clear()
		for nb: NpcBody in g.npcs.bodies.values():
			if nb.visible and nb.person.is_adult() and nb.person.alive() and nb.person.ride.is_empty():
				near.append(nb)
		if near.size() >= 2:
			break
		await _secs(0.2)
	_check(near.size() >= 2, "ninguém por perto para falar")
	if near.size() < 2:
		get_tree().quit(1)
		return
	# As falas do teste são só as que ele manda: a vida em volta espera.
	g.life.process_mode = Node.PROCESS_MODE_DISABLED
	g.sim.process_mode = Node.PROCESS_MODE_DISABLED
	g.region.process_mode = Node.PROCESS_MODE_DISABLED
	for nb in near:
		nb.person.line = ""
		nb.person.line_t = 0.0
	for id: int in v.active.keys():
		v._stop(id)
	var at: Vector3 = g.player.global_position
	var a := near[0]
	var b := near[1]
	for e: Array in [[a, Vector3(-1.5, 0, 0)], [b, Vector3(1.0, 0, 0)]]:
		var p: Person = e[0].person
		p.pos = at + e[1]
		p.bid = -1
		p.goal = {"act": "reacao"}
		p.state = Person.ACT
		p.pose = "em_pe"
		p.path = PackedVector3Array()
		p.act_until = INF
		e[0].global_position = p.pos
	var rec: AudioEffectRecord
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gravar="):
			rec = AudioEffectRecord.new()
			AudioServer.add_bus_effect(Voices.ensure_bus(), rec)
			rec.set_recording_active(true)
	await get_tree().process_frame

	a.person.say("Nem te conto o que eu vi ontem.", 0.5)
	await _secs(0.4)
	var s: Voices.Speech = v.active.get(a.person.id)
	_check(s != null and s.node.playing, "a fala não virou som")
	if s:
		_check(a.person.line_t + 0.4 >= s.secs, "a fala some antes de terminar (%.1f s de %.1f)" % [a.person.line_t, s.secs])
		_check(s.node.global_position.distance_to(a.global_position + Vector3.UP * a.head_h) < 0.3, "o som não sai de quem fala")
		var open := 0.0
		var closed := 1.0
		while v.active.has(a.person.id):
			open = maxf(open, v.mouth(a.person))
			closed = minf(closed, v.mouth(a.person))
			await get_tree().process_frame
		_check(open > 0.6 and closed < 0.3, "a boca não acompanha a voz (%.2f a %.2f)" % [closed, open])
	_check(v.mouth(b.person) == 0.0, "a boca de quem está calado mexe")

	# A mesma fala duas vezes soa duas vezes; calar corta o som.
	var spoken := int(v.stats.falas)
	b.person.say("Bom dia.", 1.0)
	await _secs(1.5)
	b.person.say("Bom dia.", 1.0)
	await _secs(0.2)
	_check(int(v.stats.falas) == spoken + 2, "fala repetida não soou")
	b.person.say("")
	await _secs(0.1)
	_check(not v.active.has(b.person.id), "calou e o som continuou")

	# Lugar no meio da frase: sem gravação, sai em simlish na voz da pessoa.
	var odd := int(v.stats.simlish)
	b.person.say("Você soube? Teve tiro na Rua das Palmeiras.", 1.0)
	await _secs(0.2)
	_check(v.active.has(b.person.id) and int(v.stats.simlish) == odd + 1, "fala sem gravação ficou muda")
	await _secs(3.0)
	b.person.line = ""

	# Dois conversando sem fala marcada puxam assunto, um de cada vez.
	a.person.line = ""
	for nb: NpcBody in [a, b]:
		nb.person.goal = {"act": "conversar"}
		nb.person.pose = "conversar"
	var who: Dictionary = {}
	var both := false
	for i in 90:
		await _secs(0.1)
		for nb: NpcBody in [a, b]:
			if v.active.has(nb.person.id):
				who[nb] = true
		both = both or v.active.has(a.person.id) and v.active.has(b.person.id)
	_check(who.size() == 2 and not both, "conversa muda ou os dois ao mesmo tempo")

	# Nada sobre a cabeça; a legenda só com a opção ligada.
	a.person.say("Opa, tudo bem?", 2.0)
	g.hud.captions_on = false
	await _secs(0.2)
	_check(g.hud.captions.text == "", "legenda apareceu desligada")
	g.hud.captions_on = true
	await _secs(0.1)
	_check(g.hud.captions.text.contains("Opa, tudo bem?"), "legenda ligada não mostrou a fala")
	if rec:
		await _secs(1.5)
		rec.set_recording_active(false)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--gravar="):
				rec.get_recording().save_to_wav(arg.trim_prefix("--gravar="))
	print("vozes: %s, falhas %d" % [v.stats, _fails])
	get_tree().quit(1 if _fails else 0)
