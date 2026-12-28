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
		_check(v._voice != null and v._voice.stream is AudioStreamOggVorbis and v._voice.stream.get_length() > 1, key)
		_check(v.jaw(stage._rt) < 0.1 and v.jaw(stage._rt + 0.25) > 0.0 and v.jaw(stage._rt + 4.0) == 0.0, "Envelope " + key)
		v.stop()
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
	host.queue_free()
	await process_frame
	print("CERIMÔNIA ",checked," verificações, ",errors," falhas")
	quit(1 if errors else 0)
