extends SceneTree
## godot --headless --path . --script res://tools/som_luta_probe.gd
## godot --path . --fixed-fps 60 --write-movie /tmp/som.png --script res://tools/som_luta_probe.gd -- --filme
## A faixa /tmp/som.wav grava os efeitos isolados, passando pelo limitador do jogo.
## Use --filme --arena para incluir a torcida. --fonte carrega os mesmos
## WAVs sem compressão antes de uma reimportação local.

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


func _event(s: FightStage2D, e: Array, quality: float = 0.95, side: int = 0) -> void:
	if e[1] == "queda":
		s._sound("queda_lona", -7.0, "lona", 0.2, 0.04)
		return
	var pos := String(e[7]) if e.size() == 8 else "solto"
	var type := "gnp" if pos == "chao" else "golpe"
	var b := {"type": type, "k": e[1], "z": e[2], "dmg": e[3], "def": e[4], "dist": e[5], "pos": pos,
		"side": side, "hit": e[3] > 0.0, "r": 1, "t": float(e[0]) / 60.0, "gk": e[1], "quality": quality}
	s.st.merge({"pos": pos, "dist": e[5], "cage": pos == "clinch"}, true)
	s._act = {"hit": false, "p": 0.89, "b": b, "type": type, "side": side, "gk": e[1]}
	s._impact()


func _contact_checks(am: Node) -> void:
	# Mantém o volume nominal e a técnica. Só a física do lance muda.
	var beat := {"side": 0, "dist": 1, "pos": "solto", "impulse": 0.18, "quality": 0.38, "impact_kind": "damped"}
	var weak: AudioStreamPlayer = am._players[am._next]
	Sfx.fight("golpe_forte", -6.0, 0.0, beat)
	_check(am._last.has("contato_couro") and weak.bus == &"ArenaR1", "luva e posição à direita")
	var previous: int = am._last.get("contato_pele", -1)
	var strong: AudioStreamPlayer = am._players[am._next]
	beat.merge({"side": 1, "impulse": 0.92, "quality": 0.96, "impact_kind": "clean"}, true)
	Sfx.fight("golpe_forte", -6.0, 0.0, beat)
	_check(am._last.get("contato_pele", -1) != previous and strong.bus == &"ArenaL1", "contato limpo à esquerda")
	_check(strong.pitch_scale < weak.pitch_scale and strong.volume_db > weak.volume_db, "peso e intensidade")
	for bus: StringName in [strong.bus, weak.bus]:
		_check(AudioServer.get_bus_send(AudioServer.get_bus_index(bus)) == &"SFX", "efeito segue controle de volume")
	var breath: AudioStreamPlayer = am._players[am._next]
	Sfx.fight("sopro_f", -12.0, 0.0, beat)
	_check(breath.bus == &"ArenaR1", "expiração de quem bate")
	var floor_hit: AudioStreamPlayer = am._players[am._next]
	beat["pos"] = "chao"
	Sfx.fight("gnp", -6.0, 0.0, beat)
	_check(floor_hit.bus == &"SFX" and am._last.has("contato_apoio"), "lona no golpe de chão")
	# A amostra secundária nunca rouba um canal ocupado por um golpe.
	for i in am._players.size():
		am.play("vento", -22.0)
	var full: Dictionary = am._last.duplicate()
	am._detail("contato_pele", -12.0, 1.0, &"SFX")
	_check(am._last == full, "pancadas preservadas no limite de canais")
	for player: AudioStreamPlayer in am._players:
		player.stop()


func _mix_checks(am: Node) -> void:
	# Famílias com números distintos de variações, inclusive a virada de ciclo.
	for family: String in ["golpe_jab", "chute_corpo", "grade", "sopro_f", "passo", "queda_ko",
			"contato_pele", "contato_couro", "contato_apoio"]:
		var count: int = am._variants(family).size()
		_check(count >= 2, "variações de " + family)
		am._unused.erase(family)
		for cycle in 4:
			var seen := {}
			for i in count:
				var previous: int = am._last.get(family, -1)
				var sound: AudioStream = am._pick(family)
				var index: int = am._last[family]
				_check(sound != null and sound.get_length() > 0.0, "amostra de " + family)
				_check(index != previous and not seen.has(index), "ciclo de " + family)
				seen[index] = true
	AppSettings.sound = false
	var muted: Dictionary = am._last.duplicate()
	am.play("golpe_jab", -6.0)
	_check(am._last == muted, "som desligado preserva as tomadas")
	AppSettings.sound = true
	am.crowd_start()
	am._process(0.25)
	var before: float = am._crowd_calm.volume_db
	var react: float = am._crowd_react[0].volume_db
	am.play("resvala", -9.0)
	_check(am._duck_db == 0.0, "raspão sem afetar torcida")
	am.play("chute_perna", -3.0)
	am.play("golpe_jab", -11.0)
	_check(is_equal_approx(before - am._crowd_calm.volume_db, 1.9), "combinação sem acumular atenuação")
	_check(react == am._crowd_react[0].volume_db, "volume da reação preservado")
	am._process(0.2)
	_check(absf(am._crowd_calm.volume_db - before) < 0.1, "retorno da torcida")
	am.play("queda_lona", -6.0)
	am.crowd_stop(0.0)
	_check(am._duck_db == 0.0, "fim da arena")


func _venue_checks(am: Node) -> void:
	var shot := {"audio_x0":0.81, "audio_x1":-0.7, "side":0, "audio_depth":0.0, "quality":0.99}
	_check(am._ring_bus("golpe_jab", shot) == &"ArenaL2", "alvo no contracampo")
	_check(am._ring_bus("sopro_m", shot) == &"ArenaR2", "origem do fôlego")
	_check(am._ring_bus("peso", shot) == &"ArenaL2", "carga acompanha contato")
	am.crowd_start(0.55)
	var gym_room: float = am._room.room_size
	var gym_pre: float = am._room.predelay_msec
	am.crowd_start(1.12)
	_check(am._room.room_size > gym_room and am._room.predelay_msec > gym_pre, "porte do local")
	_check(am._room.dry == 0.0 and AudioServer.get_bus_send(AudioServer.get_bus_index(&"Arquibancada")) == &"SFX", "som direto duplicado")
	am.play("golpe_forte", -5.0, 0.0, shot)
	var near_db: float = am._reflections[0].volume_db
	shot.audio_depth = 1.0
	am.play("golpe_forte", -5.0, 0.0, shot)
	_check(am._reflections[1].volume_db > near_db, "distância de escuta")
	_check(am._surge > 0.0, "combinação sem reação coletiva")
	am.react("uuuh", -7.0)
	am.react("uuuh", -7.0)
	_check(am._reaction_queue.size() == 1, "reação duplicada")
	am._process(0.06)
	_check(am._reaction_queue.size() == 1, "som do público à frente do golpe")
	am.react("explode", -3.0)
	_check(am._reaction_queue.size() == 2 and am._reaction_queue[0].kind == "explode", "prioridade do desfecho")
	am._process(0.29)
	_check(am._reaction_queue.size() == 1 and am._surge > 0.9, "primeira onda")
	am.crowd_stop(0.3)
	am._process(0.35)
	_check(am._reaction_queue.is_empty() and not am._crowd_live.playing and not am._crowd_react[0].playing, "público vazou para o menu")
	am.crowd_start(0.55)
	am.react("explode")
	_check(am._reaction_queue.size() == 1, "segunda arquibancada no ginásio")
	am.crowd_stop(0.0)


## Atleta da pessoa sacudido: a arena abafa, o coração toca e tudo volta. A mesma pancada não repete em seguida.
func _daze_checks(am: Node) -> void:
	for pair: Array in [["golpe_jab", 12], ["golpe_forte", 12], ["golpe_corpo", 10], ["gnp", 10], ["chute_perna", 10], ["defesa_luva", 10]]:
		_check(am._variants(pair[0]).size() >= pair[1], "tomadas de " + String(pair[0]))
	var effects := AudioServer.get_bus_index(&"SFX")
	var people := AudioServer.get_bus_index(&"Torcida")
	am.daze(1.0)
	am._process(0.1)
	_check(not AudioServer.is_bus_effect_enabled(effects, 0), "fora da luta nada abafa")
	am.crowd_start(1.0)
	am._process(0.3)
	var open_db: float = am._crowd_calm.volume_db
	for i in 20:
		am.daze(1.0)
		am._process(0.02)
	_check(AudioServer.is_bus_effect_enabled(effects, 0) and AudioServer.is_bus_effect_enabled(people, 0) and am._muffle[0].cutoff_hz < 700.0, "arena abafada")
	_check(am._heart.playing and am._ear.playing and am._ear.bus == &"Cabeca", "coração e zunido")
	_check(am._crowd_calm.volume_db < open_db - 2.0, "torcida mais longe")
	_check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Locucao")) == &"Master", "narração fica limpa")
	for i in 20:
		am._process(0.05)
	_check(am._daze > 0.3 and am._daze < 0.9, "volta aos poucos")
	for i in 40:
		am._process(0.05)
	_check(not AudioServer.is_bus_effect_enabled(effects, 0) and not AudioServer.is_bus_effect_enabled(people, 0) and am._daze == 0.0, "som inteiro de novo")
	am.daze(1.0)
	am._process(0.2)
	am.crowd_stop(0.0)
	_check(not AudioServer.is_bus_effect_enabled(effects, 0) and not am._heart.playing, "abafado vazou para o menu")


## A arquibancada da 4.25: terceiro laço, impacto grave, gente solta, suspense, fotógrafos e a
## fila de faixas dos menus.
func _stand_checks(am: Node) -> void:
	_check(am._variants("torcida_explode").size() >= 3 and am._variants("aplauso").size() >= 3 and am._variants("vaia").size() >= 2,
		"tomadas das reações")
	for family: String in ["impacto_grave", "torcida_voz", "torcida_canto", "torcida_suspense", "flash"]:
		_check(am._variants(family).size() >= 2, "família " + family)
	am.crowd_start(1.12)
	_check(am._crowd_hot.playing and am._crowd_live.playing and am._crowd_calm.playing, "três laços da torcida")
	am.crowd(0.2)
	for i in 12:
		am._process(0.25)
	var cool: float = am._crowd_hot.volume_db
	_check(cool < am._crowd_live.volume_db - 20.0, "arena fria sem o laço quente")
	am.crowd(1.0)
	for i in 12:
		am._process(0.25)
	_check(am._crowd_hot.volume_db > cool + 30.0 and am._crowd_hot.volume_db > am._crowd_live.volume_db, "arena de pé")
	am.crowd(0.4)
	# Golpe cheio leva o impacto grave. Jab e golpe fraco não.
	am._last.erase("impacto_grave")
	am.play("golpe_jab", -3.0)
	am.play("golpe_forte", -11.0)
	_check(not am._last.has("impacto_grave"), "impacto grave em golpe leve")
	for player: AudioStreamPlayer in am._players:
		player.stop()
	am.play("chute_cabeca", -3.5)
	_check(am._last.has("impacto_grave"), "impacto grave no golpe cheio")
	# Gente solta: aparece sozinha, de um lado ou do outro, e respeita o desfecho.
	for player: AudioStreamPlayer in am._stand_players:
		player.stop()
	am._last.erase("torcida_voz")
	am._chatter = 0.01
	am._process(0.05)
	_check(am._last.has("torcida_voz") and (am._stand_players[0].playing or am._stand_players[1].playing), "gente solta na arquibancada")
	_check(am._stand_players[0].bus == &"TorcidaE" and AudioServer.get_bus_send(AudioServer.get_bus_index(&"TorcidaE")) == &"Torcida",
		"arquibancada segue o volume da torcida")
	# Sequência: o suspense vem uma vez só.
	am._stand_queue.clear()
	am._tension = 0.0
	am._combination = 0.9
	am._sense_finish()
	am._sense_finish()
	_check(am._stand_queue.size() == 1 and am._stand_queue[0].sound == "torcida_suspense", "suspense da sequência")
	am._stand_queue.clear()
	# Nocaute: a casa segura o grito e os fotógrafos disparam.
	am.react("explode", -2.0)
	am._process(0.3)
	_check(am._hold > 2.0 and am._stand_queue.size() == 2 and am._stand_queue[0].sound == "flash", "fotógrafos no nocaute")
	var held: float = am._surge
	am._process(1.0)
	_check(is_equal_approx(am._surge, held), "casa de pé depois do nocaute")
	am._last.erase("torcida_voz")
	am._chatter = 0.01
	am._process(0.05)
	_check(not am._last.has("torcida_voz"), "gente solta por cima do nocaute")
	am.crowd_stop(0.0)
	_check(not am._crowd_hot.playing and not am._stand_players[2].playing and am._stand_queue.is_empty(), "arquibancada vazou para o menu")
	# Menus: as faixas se revezam e a troca de tela não recomeça a que toca.
	var had_music: bool = AppSettings.music
	AppSettings.music = true
	am.screen_changed("menu")
	_check(am._want == "tema", "tema na abertura")
	am.screen_changed("hub")
	_check(am._want == "tema" and not am._menu_clock.is_stopped(), "faixa continua na gestão")
	am._next_menu_track()
	_check(am._want == "gestao" and am._track == "gestao", "revezamento das faixas")
	am.screen_changed("gym")
	_check(am._want == "gestao", "troca de tela sem recomeçar a faixa")
	am.screen_changed("event")
	_check(am._want == "noite" and am._menu_clock.is_stopped(), "noite de luta")
	am.screen_changed("market")
	_check(am._want == "gestao", "volta para a faixa da vez")
	am.screen_changed("fight")
	_check(am._want == "" and am._menu_clock.is_stopped(), "luta sem trilha")
	AppSettings.music = had_music
	for player: AudioStreamPlayer in am._players:
		player.stop()


## O palco emite posições de tela a cada lance. O replay preserva
## seus campos originais e pode mudar de câmera durante o mesmo lance.
func _projection_checks(s: FightStage2D, am: Node) -> void:
	var source := {"side":0, "k":"jab", "pos":"solto"}
	s._act = {"b":source}
	s.size = Vector2(360, 640)
	s._U = 24.0
	s._cam = 0.0
	s._vz = 0.86
	for i in 2:
		s.rigs[i].pose = {}
		s.rigs[i].px = -3.0 if i == 0 else 3.0
	var wide := s._audio_beat()
	_check(am._ring_bus("golpe_jab",wide) == &"ArenaR1", "plano aberto")
	s._vz = 1.6
	var close := s._audio_beat()
	_check(close.audio_depth < wide.audio_depth, "aproximação de câmera")
	_check(am._ring_bus("golpe_jab",close) == &"ArenaR2", "panorama em close")
	_check(am._ring_bus("sopro_m",close) == &"ArenaL2", "respiração em close")
	_check(source.size() == 3 and not source.has("audio_depth"), "câmera gravada no replay")


func _source_bank(am: Node) -> void:
	const DIR := "res://assets/audio/luta/"
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".wav"):
			continue
		var key := file.get_basename()
		var suffix := key.get_slice("_", key.get_slice_count("_")-1)
		if suffix.is_valid_int():
			key = key.trim_suffix("_" + suffix)
		if not am._cache.has(key):
			am._cache[key] = []
		var sample := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(DIR + file))
		_check(sample != null and sample.get_length() > 0.0, "WAV inválido " + file)
		am._cache[key].append(sample)


func _go() -> void:
	var movie := "--filme" in OS.get_cmdline_user_args()
	var arena := movie and "--arena" in OS.get_cmdline_user_args()
	var am := root.get_node("AudioManager")
	am._rng.seed = 302
	am._detail_rng.seed = 442
	am._room_rng.seed = 1337
	if "--fonte" in OS.get_cmdline_user_args():
		_source_bank(am)
	AppSettings.sound = true
	AppSettings.sfx_volume = 90
	am.apply_volumes()
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Torcida"), not arena)
	if arena:
		am.crowd_start(1.12)
	if not movie:
		_contact_checks(am)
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
	for frame in (720 if arena else 504):
		s._tick_sound(1.0 / 60.0)
		if arena:
			match frame:
				510:
					s._sound("queda_ko", -4.5, "lona", 0.2, 0.04)
					am.react("explode",-2.0)
				650:
					am.crowd_stop(1.0)
		match frame:
			7, 35, 123, 164, 202, 238, 291, 324:
				s._sound("passo", -14.0, "passo", 0.1, 0.06)
			19, 71, 139, 214, 299, 342, 429:
				s._sound("sopro_m", -11.0, "sopro", 0.1, 0.04)
			47, 101, 178, 258, 455:
				s._sound("sopro_f", -11.0, "sopro", 0.1, 0.04)
		for e: Array in LANCES:
			if e[0] != frame:
				continue
			var old: Dictionary = am._last.duplicate()
			_event(s, e, 0.95, int(arena and e[0] in [52, 76, 145, 264, 304]))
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
		_mix_checks(am)
		_venue_checks(am)
		_stand_checks(am)
		_daze_checks(am)
		_projection_checks(s, am)
		am.screen_changed("replay")
		_check(am._want == "", "replay sem trilha dos menus")
		# No modo sem janela, a série toda cai no mesmo quadro. Deixa o
		# servidor de áudio encerrar os canais antes de destruir as amostras.
		for player: AudioStreamPlayer in am._players + am._crowd_react:
			player.stop()
		await create_timer(0.50).timeout
	c.queue_free()
	if arena:
		am.crowd_stop(0.0)
	await process_frame
	print("Som da luta, %d lances, falhas %d" % [LANCES.size(), failures])
	quit(1 if failures > 0 else 0)
