extends SceneTree
## O "Uh, vai morrer!": só em noite no Brasil, só com alguém em apuros (ou na abertura de brasileiro contra estrangeiro), nunca
## dois coros colados, nunca por um estrangeiro batendo num brasileiro, e calado no nocaute. Confere também que toda tomada da
## torcida abre.
##   godot --headless --path . --script res://tools/coro_torcida_probe.gd

var _bad := 0
var _seen := 0
var _world := GameWorld.new()


func _ok(good: bool, what: String) -> void:
	_seen += 1
	if not good:
		_bad += 1
		printerr("FALHA: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var am := root.get_node("AudioManager")
	AppSettings.sound = true
	am.set_process(false)
	for kind: Array in [["torcida_uuuh", 7], ["torcida_grito", 7], ["torcida_explode", 5], ["torcida_suspense", 3], ["torcida_voz", 14], ["torcida_canto", 2], ["aplauso", 4], ["vaia", 4], ["torcida_morrer", 3]]:
		_ok(am._variants(kind[0]).size() == kind[1], "%s tem %d tomadas (achei %d)" % [kind[0], kind[1], am._variants(kind[0]).size()])
	for loop: String in ["torcida_calma", "torcida_viva", "torcida_quente"]:
		var s: AudioStream = am._load("res://assets/audio/luta/" + loop)
		_ok(s != null and absf(s.get_length() - 48.0) < 0.1, loop + " abre e tem 48 s")
	_manager(am)
	# Brasileiro em cima do estrangeiro, no Brasil: a casa canta. As outras combinações têm a sua vez, menos a do estrangeiro
	# em cima do brasileiro.
	var home := _night(am, "BRA", ["BRA", "USA"], 0)
	_ok(home >= 1, "brasileiro em cima do estrangeiro no Brasil: a casa canta (%d)" % home)
	_ok(home <= 4, "em cinco minutos no máximo quatro coros (%d)" % home)
	_ok(_night(am, "USA", ["BRA", "USA"], 0) == 0, "fora do Brasil ninguém canta")
	_ok(_night(am, "BRA", ["BRA", "USA"], 1, false) == 0, "a casa não canta contra o brasileiro")
	am.crowd_stop(0.0)
	await process_frame
	print("Coro da torcida — %d verificações, %d falhas." % [_seen, _bad])
	quit(int(_bad > 0))


func _manager(am: Node) -> void:
	am.crowd_start(1.0)
	_ok(am.death_chant(), "o coro começa")
	_ok(am.chanting(), "o coro está no ar")
	_ok(not am.death_chant(), "não começa outro por cima")
	am.react("explode")
	for i in 90:
		am._process(1.0 / 60.0)
	_ok(not am.chanting(), "o nocaute cala o coro")
	_ok(not am.death_chant(), "a casa descansa entre um coro e outro")
	am.crowd_stop(0.0)
	_ok(not am.death_chant(), "sem torcida ligada não há coro")


## Cinco minutos de um round inteiro com o lado `over` em cima e o outro cambaleando de tempos em tempos.
func _night(am: Node, where: String, from: Array, over: int, opening := true) -> int:
	am.crowd_stop(0.0)
	am.crowd_start(1.0)
	am._chorus_rest = 0.0
	var w := _world
	var fa := FighterGenerator.make(w, "M77", 74.0, 0, false, from[0])
	var fb := FighterGenerator.make(w, "M77", 72.0, 0, false, from[1])
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.bout_info = {"event": "CagePulse 1", "nation": where}
	st.intro = false
	st._ended = false
	st._between = false
	st._snd_rng.seed = 4
	st._chant_open = not opening
	st.set_scorebug({"a": "A", "b": "B", "ta": "", "tb": "", "title": "", "rounds": 3})
	var count := 0
	var on := false
	var dt := 1.0 / 8.0
	for i in 2400:
		var t := i * dt
		st.bug["clock"] = Fmt.clock(300.0 - t)
		st.rock[1 - over] = 0.7 if fmod(t, 40.0) > 30.0 and fmod(t, 40.0) < 33.0 else 0.0
		st._home_chant(dt)
		am._process(dt)
		# O tocador não anda junto com este relógio acelerado: o coro acaba pela conta do descanso.
		if am.chanting() and not on:
			count += 1
			on = true
		if on and am._chorus_rest < 40.0:
			am._chorus.stop()
			on = false
	st.free()
	return count
