extends SceneTree
## Abertura sem arquivos de carreira ou rede. Exercita a fila de lances
## e o canal real do locutor, também com --headless --audio-driver Dummy.
const Live := preload("res://scripts/ui/fight2d/round_broadcast.gd")
const Match := preload("res://scripts/systems/distance_duel.gd")
const Voice := preload("res://scripts/ui/fight2d/ring_voice.gd")
var checked := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		errors += 1
		push_error(what)


func _run() -> void:
	AppSettings.music = false
	AppSettings.real_music = false
	AppSettings.sound = true
	AppSettings.reduce_motion = false
	var w := Match.create()
	var bout: Bout = w.bouts.values()[0]
	var engine := Match.Night.engine(w,bout)
	Match.prepare(engine)
	engine.run_all()
	var host := Control.new()
	root.add_child(host)
	var stage := Live.new()
	stage.setup(w,w.fighter(bout.a),w.fighter(bout.b))
	stage.production = 2
	stage.walkout = false
	stage.time_scale = 1.0
	host.add_child(stage)
	await process_frame
	stage.set_process(false)
	var v := stage.ring_voice
	for key: String in Voice.LEVEL:
		v.speak(stage,key)
		_check(v._voice != null and v._voice.stream is AudioStreamMP3 and v._voice.stream.get_length() > 1, key)
		_check(v.jaw(stage._rt) < 0.1 and v.jaw(stage._rt + 0.25) > 0.0 and v.jaw(stage._rt + 4.0) == 0.0, "Envelope " + key)
		v.stop()
	_bank(stage)
	_check(Voice.unanimous([["A",29,28],["B",30,27],["C",30,27]],0),"Vitória unânime")
	_check(not Voice.unanimous([["A",28,29],["B",29,28],["C",28,29]],1),"Dividida")
	_check(not Voice.unanimous([["A",28,29],["B",28,28],["C",28,29]],1),"Majoritária")
	_check(not Voice.unanimous([],0),"Sem cartões")
	stage.bout_info = {"rounds":5,"title":true}
	stage.add_beat(engine.beats[0].duplicate(true))
	stage.add_beat(engine.beats[1].duplicate(true))
	for tick in 295:
		stage._process(1.0/60)
		if tick == 30:
			_check(v._curve == Voice.LEVEL.titulo, "Cinturão")
			v.pause(true)
			_check(v._voice.stream_paused,"Pausa")
			v.pause(false)
			_check(not v._voice.stream_paused,"Retomada")
		if tick == 135:
			_check(v._curve == Voice.LEVEL[Voice.CALLS[stage.program.mood]],"Chamada")
	_check(stage.holding() and v._curve == Voice.LEVEL.azul,"Azul primeiro")
	stage.skip_intro()
	_check(not stage.holding() and stage._queue.size()==1 and not v._voice.playing,"Pulo preserva o primeiro lance")
	stage.archive_clip = true
	v.speak(stage,"defesa")
	_check(not v._voice.playing, "Reprise sem segunda chamada")
	stage.archive_clip = false
	AppSettings.sound = false
	v.speak(stage,"vermelho")
	_check(v._curve == Voice.LEVEL.vermelho and not v._voice.playing,"Animação no mudo")
	_story(w, w.fighter(bout.a), w.fighter(bout.b))
	host.queue_free()
	await process_frame
	print("CERIMÔNIA ",checked," verificações, ",errors," falhas")
	quit(1 if errors else 0)


## Tudo o que a apresentação e o resultado podem dizer está gravado, cabe no arquivo e tem boca.
func _bank(stage: FightStage2D) -> void:
	var said := 0
	for line: String in FileAccess.get_file_as_string("res://tools/audio/locucao/falas_arena.txt").split("\n"):
		if line == "" or line.begins_with("#"):
			continue
		said += 1
		var key := line.get_slice(" ", 0)
		_check(Voice.has(key) and Voice.seconds(key) > 0.3 and String(Voice._lines[key][4]).length() >= floori(Voice.seconds(key) * 25.0) - 2, "Fala " + key)
	_check(said > 50 and Voice.LEVEL.size() == Voice.SHORT.size(), "Banco do locutor")
	# As notas possíveis de 3, 4, 5, 6, 8, 10 e 12 rounds, do 10 a 10 ao 10 a 8 em quase todos.
	for rounds: int in [3, 4, 5, 6, 8, 10, 12]:
		for n in range(rounds * 9 - 2, rounds * 10 + 1):
			_check(Voice.has("n%d" % n) and Voice.has("f%d" % n), "Nota %d" % n)
	for key: String in Voice._lines:
		var e: Array = Voice._lines[key]
		var file := FileAccess.open(e[0], FileAccess.READ)
		if file == null or int(e[1]) + int(e[2]) > file.get_length() or int(e[2]) < 200:
			_check(false, "Trecho " + key)
	var v := stage.ring_voice
	var pair := ["n29", "f28"]
	var length := v.recite(stage, pair)
	_check(absf(length - Voice.length(pair)) < 0.001 and length > Voice.seconds("n29") + Voice.seconds("f28"), "Frase emendada")
	_check(v.talking(stage._rt) and v.talking(stage._rt + length - 0.05) and not v.talking(stage._rt + length + 0.05), "Fim da frase")
	stage._rt += Voice.seconds("n29") + Voice.GAP + 0.01
	v.run(stage)
	_check(v._curve == String(Voice._lines["f28"][4]) and v._next.is_empty(), "Segundo trecho")
	_check(v.recite(stage, ["nao_existe"]) == 0.0 and not v.talking(stage._rt), "Trecho que falta")
	_check(Voice.name_of("", "Sobrenome Inexistente Qq").is_empty(), "Nome que falta")
	v.stop()


## O roteiro do anúncio, para cada jeito de uma luta acabar: o nome só sai depois da última nota.
func _story(w: GameWorld, a: Fighter, b: Fighter) -> void:
	var votes := {"divididos": [[29, 28], [28, 29], [29, 28]], "iguais": [[30, 27], [30, 27], [30, 27]], "unanimes": [[30, 27], [29, 28], [30, 26]],
		"maioria": [[29, 28], [28, 28], [29, 28]], "empate": [[29, 28], [28, 29], [28, 28]], "nocaute": []}
	for name: String in votes:
		for full: bool in [true, false]:
			var st := Live.new()
			st.setup(w, a, b)
			st._winner = -1 if name == "empate" else 0
			st._method = "KO" if name == "nocaute" else ("EMP" if name == "empate" else "DEC")
			st.bout_info = {"slot": "Luta principal" if full else "Preliminar", "rounds": 3}
			var cards: Array = votes[name].map(func(x: Array) -> Array: return ["Juiz", x[0], x[1]])
			st.result_info = {"side": st._winner, "cards": cards, "round": 2, "rounds": 3}
			var script := Live.Verdict.write(st)
			var label := name + (" completo" if full else " curto")
			var last := 0.0
			var ordered := true
			for e: Array in script.say:
				ordered = ordered and float(e[0]) >= last - 0.001
				last = float(e[0]) + Voice.length(e[1])
			_check(ordered, "Falas sobrepostas: " + label)
			for at: float in script.cards:
				_check(at < float(script.call), "Nota depois do nome: " + label)
			_check(script.cards.size() == cards.size() and float(script.done) > float(script.call), "Roteiro: " + label)
			# O relógio antigo das cerimônias passa pelos mesmos pontos, na ordem.
			var ann := 0.0
			var t := 0.0
			var drift := 0.0
			while t < float(script.done):
				ann = Live.Verdict.advance(ann, 1.0 / 60.0, script)
				t += 1.0 / 60.0
				drift = maxf(drift, absf(Live.Verdict.where(ann, script) - t))
			_check(drift < 0.05, "Relógio: " + label)
			_check(float(script.call) < (34.0 if full else 20.0), "Anúncio comprido demais: %s %.1f" % [label, script.call])
			st.free()
