extends SceneTree
## godot --headless --path . --script res://tools/som_luta_probe.gd
## godot --path . --fixed-fps 60 --write-movie /tmp/som.png --script res://tools/som_luta_probe.gd -- --filme
## A faixa /tmp/som.wav grava os efeitos isolados, passando pelo limitador do jogo.

# Quadro, técnica, alvo, dano, defesa, distância e efeitos esperados no canal de luta.
const LANCES := [
	[24, "jab", "head", 0.0, "cover", 0, ["defesa_luva"]],
	[52, "jab", "head", 0.27, "", 0, ["golpe_jab"]],
	[76, "direto", "head", 0.78, "", 1, ["golpe_forte", "peso"]],
	[107, "jab", "head", 0.0, "parry", 1, ["resvala"]],
	[145, "chute_baixo", "leg", 0.92, "", 0, ["chute_perna", "peso"]],
	[184, "chute_baixo", "leg", 0.0, "check", 1, ["defesa_canela"]],
	[219, "gancho_figado", "body", 0.67, "", 2, ["golpe_corpo", "peso"]],
	[264, "chute_corpo", "body", 0.94, "", 1, ["chute_corpo", "peso"]],
	[304, "gancho", "head", 0.0, "slip", 1, ["vento"]],
	[347, "joelhada", "body", 0.91, "", 2, ["joelhada", "peso", "grade"], "clinch"],
	[390, "queda", "body", 0.9, "", 2, ["queda_lona"], "chao"],
	[433, "martelo", "head", 0.51, "", 2, ["gnp", "peso"], "chao"],
	[460, "cotovelada", "head", 0.78, "", 2, ["cotovelada", "peso"], "chao"],
]

var failures := 0


func _initialize() -> void:
	call_deferred("_go")


func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("Falhou ", what)
		failures += 1


func _event(s: FightStage2D, e: Array, quality: float = 0.95) -> void:
	if e[1] == "queda":
		s._sound("queda_lona", -7.0, "lona", 0.2, 0.04)
		return
	var pos := String(e[7]) if e.size() == 8 else "solto"
	var type := "gnp" if pos == "chao" else "golpe"
	var b := {"type": type, "k": e[1], "z": e[2], "dmg": e[3], "def": e[4], "dist": e[5], "pos": pos,
		"side": 0, "hit": e[3] > 0.0, "r": 1, "t": float(e[0]) / 60.0, "gk": e[1], "quality": quality}
	s.st.merge({"pos": pos, "dist": e[5], "cage": pos == "clinch"}, true)
	s._act = {"hit": false, "p": 0.89, "b": b, "type": type, "side": 0, "gk": e[1]}
	s._impact()


func _go() -> void:
	var movie := "--filme" in OS.get_cmdline_user_args()
	var am := root.get_node("AudioManager")
	am._rng.seed = 302
	AppSettings.sound = true
	AppSettings.sfx_volume = 90
	am.apply_volumes()
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Torcida"), true)
	var w := GameWorld.new()
	w.rng.seed = 10
	var s := FightStage2D.new()
	s.setup(w, FighterGenerator.make(w, "M77", 72, 28), FighterGenerator.make(w, "M77", 73, 28))
	s._snd_rng.seed = 8382
	s.intro = false
	var c := Control.new()
	root.add_child(c)
	c.add_child(s)
	s.set_process(false)
	s.hide()
	var rng_state := w.rng.state
	for frame in 504:
		s._tick_sound(1.0 / 60.0)
		for e: Array in LANCES:
			if e[0] != frame:
				continue
			var old: Dictionary = am._last.duplicate()
			_event(s, e)
			for sample: String in e[6]:
				_check(am._last.get(sample) != old.get(sample), "%s em %s" % [sample, e[1]])
		if movie:
			await process_frame
	_check(w.rng.state == rng_state, "sorteio do mundo")
	# Casos adicionais sem gravar na série.
	if not movie:
		_event(s, [0, "chute_corpo", "body", 0.0, "block", 2])
		_check(am._last.has("defesa_braco"), "defesa de antebraço")
		s._tick_sound(0.1)
		var graze: int = am._last.get("resvala", -1)
		var load_idx: int = am._last.get("peso", -1)
		_event(s, LANCES[2], 0.15)
		_check(am._last.get("resvala") != graze and am._last.get("peso") == load_idx, "raspão")
		# Golpe contra as cordas ou de costas para a grade não sacode a malha.
		var fence: int = am._last.get("grade", -1)
		for use_ring in [false, true]:
			s._tick_sound(0.7)
			s.ring = use_ring
			s._cage_side = 1.0 if use_ring else -1.0
			_event(s, LANCES[9])
			_check(am._last.get("grade") == fence, "grade sem contato")
		var last: Dictionary = am._last.duplicate()
		c.hide()
		s._tick_sound(0.1)
		_event(s, LANCES[2])
		_check(am._last == last, "canal mudo com palco oculto")
		am.screen_changed("replay")
		_check(am._want == "", "replay sem trilha dos menus")
	c.queue_free()
	await process_frame
	print("Som da luta, %d lances, falhas %d" % [LANCES.size(), failures])
	quit(1 if failures > 0 else 0)
