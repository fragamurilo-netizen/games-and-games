extends Node
## Som do jogo: efeitos (assets/audio/efeitos e assets/audio/luta), a torcida da arena e a música
## (assets/audio/musica), mais a vibração. Golpes e música são gerados no repositório (`tools/audio/`,
## sobre `tools/gera_sons_mma.py`), com instrumentos do banco FluidR3_GM (licença MIT). Desde a 4.63
## a torcida é gravação de torcida de verdade, toda CC0 (`tools/audio/gera_torcida.py`). Origem de cada arquivo: `assets/audio/FONTES.md`. Como funciona: `docs/AUDIO.md`.
##
## - `play(nome)`: toca uma das variações do som (`nome_1`, `nome_2`...), sem repetir a última,
##   com uma variação pequena de altura quando pedida (golpe nunca soa igual duas vezes). O golpe
##   mais forte leva um impacto grave por cima.
## - Torcida: três laços (calma, viva e quente) que se misturam pelo nível pedido (`crowd`), as
##   reações por cima (`react`: "uuuh", "grito", "explode", "aplauso", "vaia") e a vida própria
##   da arquibancada (gente solta, palmas em coro, suspense na sequência, fotógrafos no nocaute).
##   Em cidade brasileira a casa puxa o "Uh, vai morrer!" (`death_chant`), quando o palco pede.
## - Música: uma faixa por vez, com cruzamento (`music`); "" para. Nos menus as faixas se revezam.
## Barramentos: SFX e Torcida seguem o volume de efeitos; Musica segue o volume da música. Um
## limitador no Master segura o pico quando muita coisa toca junta.

## O estalo de pele fica para o golpe que entra cheio. Jab e golpe leve soam abafados, na luva.
const SNAP_AT := 0.58
const DIRS := ["res://assets/audio/luta/", "res://assets/audio/efeitos/"]
const MUSIC_DIR := "res://assets/audio/musica/"
## Nomes antigos que agora tocam o som novo.
const ALIASES := {"applause": "aplauso", "boo": "vaia", "coins": "cash"}
## Onde cada faixa volta ao laço (pula a introdução), em segundos.
const LOOP_AT := {"tema": 6.857143, "noite": 6.4, "entrada": 0.0}
## Faixas que se revezam nas telas de gestão, e quantas voltas cada uma dá antes de passar a vez.
const MENU_TRACKS := ["tema", "gestao", "academia"]
const MENU_LOOPS := 2
## Telas da noite de luta (faixa tensa) e telas em que a luta fala sozinha (sem trilha).
const NIGHT_SCREENS := ["gala", "night", "event", "org_event"]
const ARENA_SCREENS := ["fight", "replay"]
const CROWD_REACT := {"uuuh": "torcida_uuuh", "grito": "torcida_grito", "explode": "torcida_explode", "aplauso": "aplauso", "vaia": "vaia"}

const RINGSIDE := [&"ArenaL2", &"ArenaL1", &"SFX", &"ArenaR1", &"ArenaR2"]

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last: Dictionary = {}
var _unused: Dictionary = {}
var _next := 0
var _rng := RandomNumberGenerator.new()
var _detail_rng := RandomNumberGenerator.new()
var _room_rng := RandomNumberGenerator.new()
var _room: AudioEffectReverb
var _reflections: Array[AudioStreamPlayer] = []
var _reaction_queue: Array[Dictionary] = []
var _reaction_windows := {}
var _surge := 0.0
var _release := 1.2
var _combination := 0.0
var _crowd_envelope := 0.0
## Torcida: laço calmo e laço vivo, nível pedido e nível atual (0 = muda, 1 = arena explodindo).
var _crowd_calm: AudioStreamPlayer
var _crowd_live: AudioStreamPlayer
var _crowd_hot: AudioStreamPlayer
## Vida própria da arquibancada: gente solta dos dois lados, canto, suspense e fotógrafos.
var _stand_players: Array[AudioStreamPlayer] = []
var _stand_rng := RandomNumberGenerator.new()
var _stand_queue: Array[Dictionary] = []
## O coro "Uh, vai morrer!": um por vez, e a casa descansa antes do próximo.
var _chorus: AudioStreamPlayer
var _chorus_db := -80.0
var _chorus_rest := 0.0
const CHORUS_DB := -3.5
var _chatter := 3.0
var _chant := 30.0
var _tension := 0.0
var _hold := 0.0
var _crowd_react: Array[AudioStreamPlayer] = []
var _crowd_on := false
var _crowd_target := 0.0
var _crowd_level := 0.0
var _crowd_size := 1.0
var _duck_db := 0.0
## A cabine falando: a torcida cede espaço devagar e volta devagar, como na mesa da TV.
const VOICE_DUCK := 5.5
var _voice_on := false
var _voice_db := 0.0
## Quanto o atleta da pessoa está tonto agora, e quanto o palco pede.
var _daze := 0.0
var _daze_want := 0.0
var _daze_hold := 0.0
var _muffle: Array[AudioEffectLowPassFilter] = []
var _ear: AudioStreamPlayer
var _heart: AudioStreamPlayer
## Música: dois tocadores para cruzar uma faixa na outra.
var _mus: Array[AudioStreamPlayer] = []
var _mus_cur := 0
var _track := ""
## Faixa que a tela pediu (volta a tocar quando a música é ligada de novo nas Opções).
var _want := ""
var _mus_tween: Tween
var _menu_i := 0
var _menu_clock: Timer


func _ready() -> void:
	AppSettings.load_settings()
	_rng.randomize()
	_detail_rng.randomize()
	_room_rng.randomize()
	_bus(&"SFX", &"Master")
	_bus(&"Torcida", &"Master")
	_bus(&"Locucao", &"Master")
	_bus(&"Musica", &"Master")
	_bus(&"Cabeca", &"Master")
	_ringside_buses()
	_arena_bus()
	_stand_buses()
	_limiter()
	_stand_rng.randomize()
	_menu_clock = Timer.new()
	_menu_clock.one_shot = true
	_menu_clock.timeout.connect(_next_menu_track)
	add_child(_menu_clock)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	_crowd_calm = _loop_player(&"Torcida")
	_crowd_live = _loop_player(&"Torcida")
	_crowd_hot = _loop_player(&"Torcida")
	for bus: StringName in [&"TorcidaE", &"TorcidaD", &"Torcida"]:
		_stand_players.append(_loop_player(bus))
	_chorus = _loop_player(&"Torcida")
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.bus = &"Torcida"
		add_child(p)
		_crowd_react.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Musica"
		m.volume_db = -80.0
		add_child(m)
		_mus.append(m)
	for bus: StringName in [&"SFX", &"Torcida"]:
		var at := AudioServer.get_bus_index(bus)
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = 20000.0
		filter.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(at, filter, 0)
		AudioServer.set_bus_effect_enabled(at, 0, false)
		_muffle.append(filter)
	_ear = _loop_player(&"Cabeca")
	_heart = _loop_player(&"Cabeca")
	apply_volumes()


func _bus(name: StringName, send: StringName) -> void:
	if AudioServer.get_bus_index(name) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, name)
	AudioServer.set_bus_send(idx, send)


func _limiter() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	lim.release = 0.12
	AudioServer.add_bus_effect(master, lim)


func _loop_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	return p


## Volume dos barramentos pelas Opções (efeitos e torcida juntos; música à parte).
func apply_volumes() -> void:
	var sfx := linear_to_db(maxf(0.01, AppSettings.sfx_volume / 100.0)) if AppSettings.sound else -80.0
	var mus := linear_to_db(maxf(0.01, AppSettings.music_volume / 100.0)) if AppSettings.music else -80.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), sfx)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Torcida"), sfx)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Cabeca"), sfx)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Musica"), mus)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Locucao"), linear_to_db(maxf(0.01, AppSettings.booth_volume / 100.0)) if AppSettings.sound else -80.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Musica"), not AppSettings.music)
	if not AppSettings.music and _track != "":
		_stop_music(0.3)
	elif AppSettings.music and _track == "" and _want != "":
		music(_want)


func _load(path_no_ext: String) -> AudioStream:
	for ext in [".wav", ".ogg"]:
		var path: String = path_no_ext + String(ext)
		if ResourceLoader.exists(path):
			return load(path)
	return null


## Todas as variações de um som: `nome` e/ou `nome_1`, `nome_2`... (na pasta da luta ou na de
## efeitos), guardadas depois da primeira vez.
func _variants(sound: String) -> Array:
	if _cache.has(sound):
		return _cache[sound]
	var out: Array = []
	for dir: String in DIRS:
		var one := _load(dir + sound)
		if one != null:
			out.append(one)
		var k := 1
		while k < 20:
			var s := _load(dir + sound + "_" + str(k))
			if s == null:
				break
			out.append(s)
			k += 1
		if not out.is_empty():
			break
	_cache[sound] = out
	return out


func _pick(sound: String) -> AudioStream:
	var v := _variants(sound)
	if v.is_empty():
		return null
	if v.size() == 1:
		return v[0]
	var last := int(_last.get(sound, -1))
	# Percorre todas as tomadas em ordem aleatória. Na virada do ciclo, a
	# última fica fora do primeiro sorteio, mas continua disponível depois.
	var bag: Array = _unused.get(sound, [])
	var refill := bag.is_empty()
	if refill:
		bag = range(v.size())
		_unused[sound] = bag
	var skip := refill and last >= 0
	var chooser := _detail_rng if sound.begins_with("contato_") else _rng
	var i := chooser.randi_range(0, bag.size() - (2 if skip else 1))
	if skip and i >= last:
		i += 1
	var k := int(bag.pop_at(i))
	_last[sound] = k
	return v[k]


## Panorama discreto para luva, corpo e fôlego. O envio continua pelo SFX
## para respeitar o volume dos efeitos. As amostras diretas são mono.
func _ringside_buses() -> void:
	for i in RINGSIDE.size():
		var bus: StringName = RINGSIDE[i]
		if bus == &"SFX" or AudioServer.get_bus_index(bus) >= 0:
			continue
		_bus(bus, &"SFX")
		var pan := AudioEffectPanner.new()
		pan.pan = 0.192 * (i - 2)
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), pan)


## A gente solta da arquibancada vem de um lado ou do outro. Os dois barramentos seguem a Torcida.
func _stand_buses() -> void:
	for pair: Array in [[&"TorcidaE", -0.62], [&"TorcidaD", 0.62]]:
		if AudioServer.get_bus_index(pair[0]) >= 0:
			continue
		_bus(pair[0], &"Torcida")
		var pan := AudioEffectPanner.new()
		pan.pan = pair[1]
		AudioServer.add_bus_effect(AudioServer.get_bus_index(pair[0]), pan)


## Apenas o retorno difuso dos impactos usa este barramento. Três envios
## curtos compartilham o mesmo efeito estéreo. A frente mono continua seca.
func _arena_bus() -> void:
	_bus(&"Arquibancada", &"SFX")
	var idx := AudioServer.get_bus_index(&"Arquibancada")
	for i in AudioServer.get_bus_effect_count(idx):
		var effect := AudioServer.get_bus_effect(idx, i)
		if effect is AudioEffectReverb:
			_room = effect
			break
	if _room == null:
		_room = AudioEffectReverb.new()
		_room.dry = 0.0
		_room.wet = 1.0
		_room.predelay_feedback = 0.0
		_room.hipass = 0.24
		AudioServer.add_bus_effect(idx, _room)
	for i in 3:
		_reflections.append(_loop_player(&"Arquibancada"))


func _room_send(direct: AudioStreamPlayer, depth: float, floor_hit: bool) -> void:
	if not _crowd_on:
		return
	for reflection in _reflections:
		if not reflection.playing:
			reflection.stream = direct.stream
			reflection.pitch_scale = direct.pitch_scale
			reflection.volume_db = direct.volume_db - 12.8 + 5.2 * depth - (3.0 if floor_hit else 0.0)
			reflection.play()
			break


## O impacto acompanha o alvo e a expiração vem de quem golpeia. No clinch
## e no chão a separação é curta. O som do menu sempre volta ao centro.
func _ring_bus(sound: String, beat: Dictionary) -> StringName:
	if beat.is_empty() or sound in ["sino_round", "sino_fim", "batida_10s", "applause"]:
		return &"SFX"
	var side := int(beat.get("side", -1))
	if sound in ["passo", "arrasto"]:
		side = int(beat.get("mover", side))
	if side in [0, 1] and beat.has("audio_x0") and beat.has("audio_x1"):
		# No contracampo muda o lado visível. O ar parte da boca de
		# quem golpeia e o som do contato sai da posição do adversário.
		var source := side if sound in ["sopro_f", "sopro_m", "passo", "arrasto", "vento"] or sound.begins_with("ar_") else 1 - side
		var x := float(beat.audio_x0 if source == 0 else beat.audio_x1)
		return RINGSIDE[clampi(2 + roundi(x * 2.76), 0, 4)]
	var offset := clampf(float(beat.get("space", 0.0)), -1.0, 1.0) * 1.62
	if side in [0, 1]:
		var wide := String(beat.get("pos", "solto")) == "solto"
		var distance := clampi(int(beat.get("dist", 1)), 0, 2)
		var spread := 1.02 - 0.24 * distance if wide else 0.20
		var direction := 1.0 if side == 0 else -1.0
		if sound in ["sopro_f", "sopro_m", "passo", "arrasto"] or sound.begins_with("ar_"):
			direction *= -1.0
		offset += spread * direction
	return RINGSIDE[clampi(2 + roundi(offset), 0, 4)]


## O detalhe acompanha o impacto no mesmo quadro. Nunca expulsa o som
## principal de uma pancada quando todos os tocadores estão ocupados.
func _detail(sound: String, db: float, pitch: float, bus: StringName) -> void:
	var p := _free_player(true)
	if p == null:
		return
	var take := _pick(sound)
	if take == null:
		return
	p.stream = take
	p.bus = bus
	p.volume_db = db
	p.pitch_scale = pitch * _detail_rng.randf_range(0.967, 1.039)
	p.play()


func play(sound: String, volume_db: float = 0.0, pitch_var: float = 0.0, beat: Dictionary = {}) -> void:
	if not AppSettings.sound:
		return
	var s := _pick(String(ALIASES.get(sound, sound)))
	if s == null:
		return
	var p := _free_player()
	p.stream = s
	var bus := _ring_bus(sound, beat)
	p.bus = bus
	var pitch := 1.0 + (_rng.randf_range(-pitch_var, pitch_var) if pitch_var > 0.0 else 0.0)
	# Na câmera lenta da reprise o mesmo som desce de tom.
	pitch *= lerpf(1.0, 0.66, clampf(float(beat.get("slow", 0.0)), 0.0, 1.0))
	# Lances antigos só trazem o volume calculado pelo palco. Nos novos,
	# o impulso separa a carga da precisão e o recuo mede o que voltou à luva.
	var load_ratio := clampf(inverse_lerp(-12.5, -3.0, volume_db), 0.0, 1.0)
	var force := clampf(float(beat.get("impulse", load_ratio)), 0.0, 1.0)
	var q := clampf(float(beat.get("quality", 0.74)), 0.0, 1.0)
	var speed := clampf(1.0 - float(beat.get("cadence", 100)) * 0.01, -0.37, 0.12)
	var recoil := clampf(float(beat.get("recoil", 0.3)), 0.0, 1.0)
	var detail := ""
	var detail_db := volume_db
	var mat := false
	var reflect := false
	var heavy := -1.0
	var depth := clampf(float(beat.get("audio_depth", 0.45)), 0.0, 1.0)
	var close := 0.45 - depth
	match sound:
		"golpe_jab", "golpe_forte", "golpe_corpo", "chute_perna", "chute_corpo", "chute_cabeca", "joelhada", "cotovelada", "gnp":
			var strike := 0.56 * force + 0.44 * load_ratio
			reflect = true
			var kind := String(beat.get("gk", beat.get("k", "")))
			var arc := kind.begins_with("gancho") or kind.begins_with("upper") or kind == "overhand"
			pitch *= lerpf(1.075, 0.946, strike) + speed * 0.087 - (0.036 if arc else 0.0)
			# A luva de boxe é maior e mais macia: bate mais grave e não estala na pele.
			var big := bool(beat.get("big_glove", false))
			if big:
				pitch *= 0.925
			volume_db += 3.4 * (q - 0.87) + 1.8 * (strike - 0.72)
			volume_db += close * 1.52
			_focus_contact(1.9 * strike)
			# O golpe que entra cheio leva o impacto grave por cima. O jab nunca.
			if strike > 0.72 and q > 0.6 and sound != "golpe_jab":
				heavy = inverse_lerp(0.72, 1.0, strike)
			if _crowd_on:
				_combination = minf(1.0, _combination + 0.42 * strike * q)
				_surge = maxf(_surge, smoothstep(0.35, 0.97, _combination) * 0.43)
				_sense_finish()
			mat = sound == "gnp" or beat.get("pos", "") == "chao"
			if beat.get("impact_kind", "clean" if q > 0.74 else "damped") == "clean" and sound != "golpe_jab" and strike > SNAP_AT and not big:
				# Uma batida limpa tem uma frente curta de pele. A área
				# maior de contato de canela e pé amplia o estalo.
				detail = "contato_pele"
				detail_db += -14.0 + 3.3 * q + 7.4 * smoothstep(SNAP_AT, 0.95, strike) + (1.9 if sound.begins_with("chute") else 0.0)
				if sound in ["golpe_corpo", "joelhada"]:
					detail_db -= 3.7
			elif sound in ["golpe_jab", "golpe_forte", "golpe_corpo", "gnp"]:
				detail = "contato_couro"
				detail_db += -9.6 + 2.8 * recoil + 1.5 * strike
			else:
				detail = "resvala"
				detail_db += -3.6 - 4.4 * q
		"defesa_luva", "defesa_braco", "defesa_canela":
			var resistance := 0.61 * force + 0.39 * recoil
			reflect = resistance > 0.45
			volume_db += 1.7 * resistance
			pitch *= 1.01 - 0.068 * resistance
			var leg := String(beat.get("k", "")).begins_with("chute")
			detail = "contato_pele" if sound == "defesa_canela" or (sound == "defesa_braco" and leg) else "contato_couro"
			detail_db += -6.4 + 3.7 * resistance
		"peso":
			var compression := clampf(inverse_lerp(-18.5, -8.0, volume_db), 0.0, 1.0)
			pitch *= lerpf(1.013, 0.941, compression)
			volume_db += lerpf(-2.5, 1.6, force) + 2.4 * (q - 0.7)
			volume_db -= 1.5 if beat.get("pos", "") == "chao" else 0.0
		"resvala":
			pitch *= 1.02 + 0.19 * speed
			volume_db -= 1.7 * (1.0 - q)
		"queda_arremesso", "queda_lona", "queda_ko":
			reflect = true
			_focus_contact(2.2)
			pitch *= lerpf(1.04, 0.945, load_ratio)
		"sopro_f", "sopro_m":
			volume_db += 1.4 + 3.4 * close
			pitch *= lerpf(1.045, 0.912, clampf(inverse_lerp(-13.0, -9.0, volume_db), 0.0, 1.0))
		"ar_dentro_m", "ar_dentro_f", "ar_fora_m", "ar_fora_f":
			# De perto a boca aberta se ouve; no plano aberto a arena cobre.
			volume_db += 5.0 * close
		"passo", "arrasto":
			if beat.get("move", "") == "cortar":
				volume_db += 1.7
				pitch *= 0.95
			elif beat.get("move", "") == "recuar":
				pitch *= 1.065
		"vento":
			var sweep := String(beat.get("k", "")).begins_with("chute")
			pitch *= (0.89 if sweep else 1.04) + speed * 0.18
			volume_db += 1.2 if sweep else -0.8
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()
	if reflect:
		_room_send(p, depth, mat)
	if not detail.is_empty():
		_detail(detail, detail_db + 4.0 * close, pitch, bus)
	if mat:
		_detail("contato_apoio", volume_db - 7.5 + 3.7 * force, pitch, bus)
	if heavy >= 0.0:
		_detail("impacto_grave", volume_db - 6.5 + 4.5 * heavy, 1.0, bus)


## Tocador livre; se todos estiverem ocupados, o que começou há mais tempo.
func _free_player(optional: bool = false) -> AudioStreamPlayer:
	for i in _players.size():
		var p := _players[(_next + i) % _players.size()]
		if not p.playing:
			_next = (_next + i + 1) % _players.size()
			return p
	if optional:
		return null
	var q := _players[_next]
	_next = (_next + 1) % _players.size()
	return q


func click() -> void:
	play("click", -8.0)


func vibrate(ms: int) -> void:
	if AppSettings.vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


# --- Torcida ---------------------------------------------------------------------------------

## Liga a torcida da arena. `size`: 0,6 num ginásio pequeno, 1 numa arena, 1,15 num evento grande.
func crowd_start(size: float = 1.0) -> void:
	_crowd_size = clampf(size, 0.2, 1.35)
	var scale := smoothstep(0.5, 1.18, _crowd_size)
	_room.predelay_msec = lerpf(12.0, 47.0, scale)
	_room.room_size = lerpf(0.18, 0.61, scale)
	_room.damping = lerpf(0.59, 0.79, scale)
	_room.spread = lerpf(0.37, 0.96, scale)
	if _crowd_on:
		return
	_crowd_on = true
	_crowd_envelope = 0.0
	_crowd_level = 0.0
	_crowd_target = 0.25
	_chatter = _stand_rng.randf_range(2.0, 5.0)
	_chant = _stand_rng.randf_range(22.0, 40.0)
	_tension = 0.0
	_hold = 0.0
	_chorus_rest = 0.0
	for pair: Array in [[_crowd_calm, "torcida_calma"], [_crowd_live, "torcida_viva"], [_crowd_hot, "torcida_quente"]]:
		var p: AudioStreamPlayer = pair[0]
		var s := _load(DIRS[0] + String(pair[1]))
		if s == null:
			continue
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		p.stream = s
		p.volume_db = -80.0
		# Cada laço começa num ponto diferente: a mesma noite não repete o mesmo trecho.
		p.pitch_scale = _room_rng.randf_range(0.976, 1.027)
		p.play(_room_rng.randf_range(0.0, s.get_length() * 0.98))
	set_process(true)


func crowd_stop(fade_s: float = 1.2) -> void:
	_crowd_on = false
	_reaction_windows.clear()
	_reaction_queue.clear()
	_stand_queue.clear()
	_hold = 0.0
	_surge = 0.0
	_combination = 0.0
	_release = maxf(0.001, fade_s)
	_duck_db = 0.0
	_crowd_target = 0.0
	_daze_want = 0.0
	if fade_s <= 0.0:
		_daze = 0.0
		for bus: StringName in [&"SFX", &"Torcida"]:
			AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus), 0, false)
		_crowd_envelope = 0.0
		_crowd_level = 0.0
		_quiet_arena()


func _quiet_arena() -> void:
	_crowd_calm.stop()
	_crowd_live.stop()
	_crowd_hot.stop()
	for p in _crowd_react:
		p.stop()
	for p in _stand_players:
		p.stop()
	_chorus.stop()
	for p in _reflections:
		p.stop()
	_ear.stop()
	_heart.stop()


## Quanto a torcida está empolgada agora (0 a 1). Ela sobe depressa e desce devagar.
func crowd(level: float) -> void:
	if _crowd_on:
		_crowd_target = clampf(level, 0.0, 1.0)


func crowd_on() -> bool:
	return _crowd_on


## Reação da arquibancada por cima do burburinho.
func react(kind: String, volume_db: float = 0.0) -> void:
	if not AppSettings.sound or not CROWD_REACT.has(kind):
		return
	if not _crowd_on:
		_play_reaction(kind, volume_db)
		return
	# A arquibancada identifica o lance depois do microfone da grade.
	# A fileira da frente reage primeiro. No nocaute a segunda onda
	# vem com o restante da casa e substitui o susto de um golpe comum.
	if float(_reaction_windows.get(kind, 0.0)) > 0.0:
		return
	if kind == "explode":
		_reaction_queue.clear()
	elif float(_reaction_windows.get("explode", 0.0)) > 0.0 and kind in ["uuuh","grito"]:
		return
	var scale := smoothstep(0.5, 1.18, _crowd_size)
	var arrival := _room_rng.randf_range(0.096, 0.164) + 0.078 * scale
	_reaction_windows[kind] = 2.9 if kind == "explode" else 0.84
	_reaction_queue.append({"kind":kind, "db":volume_db, "wait":arrival})
	if kind == "explode" and scale > 0.36:
		_reaction_queue.append({"kind":"grito", "db":volume_db - 10.0, "wait":arrival + 0.36 + 0.33 * scale})


func _play_reaction(kind: String, volume_db: float) -> void:
	if not AppSettings.sound:
		return
	var s := _pick(String(CROWD_REACT[kind]))
	if s == null:
		return
	var p: AudioStreamPlayer = _crowd_react[0]
	for q in _crowd_react:
		if not q.playing:
			p = q
			break
	p.stream = s
	p.volume_db = volume_db + linear_to_db(maxf(0.3, _crowd_size))
	p.pitch_scale = _room_rng.randf_range(0.948, 1.048)
	p.play()
	if _crowd_on:
		_surge = maxf(_surge, float({"explode":1.0, "grito":0.68, "uuuh":0.42, "aplauso":0.24}.get(kind,0.0)))
		if kind == "explode":
			# A casa fica de pé por alguns segundos e os fotógrafos disparam na grade.
			_hold = 3.2
			_chant = maxf(_chant, 20.0)
			_stand_queue.append({"sound": "flash", "db": -7.0, "wait": 0.35, "side": 2})
			_stand_queue.append({"sound": "flash", "db": -9.0, "wait": 1.5, "side": 2})


## Uma sequência que entra faz a arquibancada pressentir o fim, uma vez por sequência.
func _sense_finish() -> void:
	if _combination > 0.86 and _tension <= 0.0 and float(_reaction_windows.get("explode", 0.0)) <= 0.0:
		_tension = 11.0
		_stand_queue.append({"sound": "torcida_suspense", "db": -5.0, "wait": 0.12, "side": 2})


## A casa canta "Uh, vai morrer!". Quem chama é o palco, só em cidade brasileira e com alguém em apuros. Nunca vira laço:
## depois de um coro ela passa pelo menos 45 s sem puxar outro. Devolve se o coro começou.
func death_chant() -> bool:
	if not AppSettings.sound or not _crowd_on or _crowd_size < 0.5 or _chorus_rest > 0.0 or _chorus.playing:
		return false
	if float(_reaction_windows.get("explode", 0.0)) > 0.0 or _hold > 0.0:
		return false
	var s := _pick("torcida_morrer")
	if s == null:
		return false
	_chorus.stream = s
	_chorus.pitch_scale = _stand_rng.randf_range(0.97, 1.03)
	_chorus_db = CHORUS_DB
	_chorus.volume_db = CHORUS_DB + linear_to_db(maxf(0.3, _crowd_size)) - _voice_db
	_chorus.play()
	_chorus_rest = s.get_length() + _stand_rng.randf_range(45.0, 80.0)
	_chant = maxf(_chant, s.get_length() + 20.0)
	_surge = maxf(_surge, 0.5)
	return true


func chanting() -> bool:
	return _chorus != null and _chorus.playing


## O coro cede à voz da cabine como o resto da casa, e morre na hora quando o nocaute ou o fim do round muda o assunto.
func _chorus_mix(delta: float) -> void:
	_chorus_rest = maxf(0.0, _chorus_rest - delta)
	if not _chorus.playing:
		return
	var over := not _crowd_on or float(_reaction_windows.get("explode", 0.0)) > 0.0
	_chorus_db = move_toward(_chorus_db, -60.0 if over else CHORUS_DB, delta * (70.0 if over else 20.0))
	_chorus.volume_db = _chorus_db + linear_to_db(maxf(0.3, _crowd_size)) - _voice_db - 4.0 * _daze
	if _chorus_db <= -59.0:
		_chorus.stop()


## Som solto da arquibancada: um lado, o outro ou o meio (`side` 0, 1 ou 2).
func _stand_play(sound: String, db: float, side: int) -> void:
	if not AppSettings.sound:
		return
	var p: AudioStreamPlayer = _stand_players[clampi(side, 0, 2)]
	if p.playing and sound.begins_with("torcida_voz"):
		return
	var s := _pick(sound)
	if s == null:
		return
	p.stream = s
	p.volume_db = db + linear_to_db(maxf(0.3, _crowd_size))
	p.pitch_scale = _stand_rng.randf_range(0.96, 1.045)
	p.play()


## Entre um lance e outro alguém grita, assobia ou puxa palmas. Quanto mais quente a luta, mais
## gente aparece. O canto de palmas só vem em casa grande, com a luta morna, e some no desfecho.
func _stand_life(delta: float) -> void:
	_tension = maxf(0.0, _tension - delta)
	for i in range(_stand_queue.size() - 1, -1, -1):
		var item := _stand_queue[i]
		item.wait = float(item.wait) - delta
		if item.wait <= 0.0:
			_stand_queue.remove_at(i)
			_stand_play(item.sound, item.db, item.side)
	var busy := float(_reaction_windows.get("explode", 0.0)) > 0.0
	_chatter -= delta * (0.55 + 1.5 * _crowd_level)
	if _chatter <= 0.0:
		_chatter = _stand_rng.randf_range(2.4, 6.2)
		if not busy and not _chorus.playing:
			_stand_play("torcida_voz", _stand_rng.randf_range(-9.0, -4.0) + 3.0 * _crowd_level, _stand_rng.randi_range(0, 1))
	_chant -= delta
	if _chant <= 0.0:
		_chant = _stand_rng.randf_range(34.0, 62.0)
		if not busy and _crowd_size > 0.8 and _crowd_level > 0.2 and _crowd_level < 0.72:
			_stand_play("torcida_canto", -8.0, 2)


func _stands(delta: float) -> void:
	_combination = maxf(0.0, _combination - delta * 0.36)
	_hold = maxf(0.0, _hold - delta)
	if _hold <= 0.0:
		_surge = maxf(0.0, _surge - delta * (0.34 - 0.12 * _crowd_size))
	_stand_life(delta)
	for key: String in _reaction_windows:
		_reaction_windows[key] = maxf(0.0, float(_reaction_windows[key]) - delta)
	for i in range(_reaction_queue.size()-1, -1, -1):
		var reply := _reaction_queue[i]
		reply.wait = float(reply.wait) - delta
		if reply.wait <= 0.0:
			_reaction_queue.remove_at(i)
			_play_reaction(reply.kind, reply.db)


func _process(delta: float) -> void:
	if _crowd_on:
		_stands(delta)
		_crowd_envelope = minf(1.0, _crowd_envelope + delta * 5.0)
	else:
		_crowd_envelope = maxf(0.0, _crowd_envelope - delta / _release)
		for p: AudioStreamPlayer in _crowd_react + _stand_players:
			if p.playing:
				p.volume_db -= 48.0 * delta / _release
	var target := maxf(_surge, _crowd_target)
	var up := target > _crowd_level
	_crowd_level = move_toward(_crowd_level, target, delta * (1.8 if up else 0.35))
	if not _crowd_on and _crowd_envelope <= 0.001 and _daze <= 0.0:
		_quiet_arena()
		set_process(false)
		return
	_dizzy(delta)
	_chorus_mix(delta)
	_duck_db *= exp(-delta / 0.056)
	_voice_db = move_toward(_voice_db, VOICE_DUCK if _voice_on else 0.0, delta * (30.0 if _voice_on else 9.0))
	_mix_crowd()


func voice_over(on: bool) -> void:
	_voice_on = on


## O atleta que a pessoa comanda foi sacudido: a arena fica longe e abafada, o ouvido zune e o coração bate alto.
## Quem chama repete a cada quadro; parou de chamar, o som volta aos poucos. A narração continua limpa.
func daze(k: float) -> void:
	if _crowd_on and AppSettings.sound:
		_daze_want = maxf(_daze_want, clampf(k, 0.0, 1.0))
		_daze_hold = 0.12


func _dizzy(delta: float) -> void:
	_daze_hold -= delta
	if _daze_hold <= 0.0:
		_daze_want = 0.0
	var was := _daze
	_daze = move_toward(_daze, _daze_want, delta * (7.0 if _daze_want > _daze else 0.42))
	if _daze <= 0.0 and was <= 0.0:
		return
	if was < 0.45 and _daze >= 0.45:
		_ear.stream = _pick("zunido")
		_ear.volume_db = -17.0
		_ear.play()
	if _daze > 0.2 and not _heart.playing:
		_heart.stream = _pick("coracao")
		_heart.play()
	_heart.volume_db = lerpf(-34.0, -9.0, smoothstep(0.1, 0.8, _daze))
	_heart.pitch_scale = lerpf(0.92, 1.12, _daze)
	# Em escala de oitava: metade do caminho já tira o brilho, o fim deixa só o grave.
	var cut := 20000.0 * pow(620.0 / 20000.0, smoothstep(0.0, 1.0, _daze))
	for i in _muffle.size():
		_muffle[i].cutoff_hz = cut * (1.0 if i == 0 else 0.8)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index([&"SFX", &"Torcida"][i]), 0, _daze > 0.01)


## Abre espaço para o ataque no ruído de fundo da arena, sem baixar o grito de reação.
## Um novo toque reforça a atenuação sem empilhar ganhos durante uma combinação.
func _focus_contact(db: float) -> void:
	if _crowd_on and db > _duck_db:
		_duck_db = db
		_mix_crowd()


func _mix_crowd() -> void:
	# Calma sempre por baixo. A viva entra com a empolgação.
	var size_db := linear_to_db(maxf(0.2, _crowd_size)) - _duck_db - _voice_db - 4.0 * _daze
	var size_k := smoothstep(0.5, 1.18, _crowd_size)
	var energy := smoothstep(0.24 - 0.14 * size_k, 1.0, _crowd_level)
	# A quente só entra no topo e toma o lugar de parte da viva: a arena de pé.
	var heat := smoothstep(0.62, 1.0, _crowd_level)
	var calm := _crowd_envelope * sqrt(1.0 - 0.84 * energy)
	var live := _crowd_envelope * sqrt(energy * (1.0 - 0.5 * heat))
	var hot := _crowd_envelope * sqrt(heat)
	_crowd_calm.volume_db = linear_to_db(maxf(0.0005, calm)) + size_db - 5.2
	_crowd_live.volume_db = linear_to_db(maxf(0.0005, live)) + size_db - 4.2
	_crowd_hot.volume_db = linear_to_db(maxf(0.0005, hot)) + size_db - 3.4


# --- Música ----------------------------------------------------------------------------------

## Troca a música (cruza em `fade_s` segundos). "" para a música.
func music(track: String, fade_s: float = 1.4, restart: bool = false) -> void:
	_want = track
	if track == _track and not restart:
		return
	_menu_clock.stop()
	if track == "" or not AppSettings.music:
		_stop_music(fade_s)
		return
	var s := _load(MUSIC_DIR + track)
	if s == null:
		_stop_music(fade_s)
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
		(s as AudioStreamOggVorbis).loop_offset = float(LOOP_AT.get(track, 0.0))
	_cross(s, track, fade_s)
	if track in MENU_TRACKS:
		_menu_i = MENU_TRACKS.find(track)
		var loop_s := s.get_length() - float(LOOP_AT.get(track, 0.0))
		_menu_clock.start(s.get_length() + loop_s * (MENU_LOOPS - 1) - 3.0)


## A faixa dos menus deu as voltas dela: entra a próxima, devagar. Faixa que falta é pulada.
func _next_menu_track() -> void:
	if _track not in MENU_TRACKS or not AppSettings.music:
		return
	for step in range(1, MENU_TRACKS.size()):
		var next: String = MENU_TRACKS[(_menu_i + step) % MENU_TRACKS.size()]
		if _load(MUSIC_DIR + next) != null:
			music(next, 3.5)
			return
	_menu_clock.start(60.0)


## Toca uma faixa que veio de fora (o trecho da música de entrada). `key` vale como nome dela.
func music_stream(s: AudioStream, key: String, fade_s: float = 0.3) -> void:
	_want = key
	_menu_clock.stop()
	if s != null and AppSettings.music:
		_cross(s, key, fade_s)


func _cross(s: AudioStream, track: String, fade_s: float) -> void:
	var old: AudioStreamPlayer = _mus[_mus_cur]
	_mus_cur = 1 - _mus_cur
	var cur: AudioStreamPlayer = _mus[_mus_cur]
	cur.stream = s
	cur.volume_db = -40.0
	cur.play()
	_track = track
	if _mus_tween != null:
		_mus_tween.kill()
	_mus_tween = create_tween().set_parallel(true)
	_mus_tween.tween_property(cur, "volume_db", 0.0, fade_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		_mus_tween.tween_property(old, "volume_db", -60.0, fade_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_mus_tween.chain().tween_callback(old.stop)


func _stop_music(fade_s: float) -> void:
	_track = ""
	_menu_clock.stop()
	if _mus_tween != null:
		_mus_tween.kill()
	_mus_tween = create_tween().set_parallel(true)
	var any := false
	for m in _mus:
		if m.playing:
			any = true
			_mus_tween.tween_property(m, "volume_db", -60.0, maxf(0.05, fade_s))
	if any:
		_mus_tween.chain().tween_callback(func():
			for m2 in _mus:
				if _track == "":
					m2.stop())
	else:
		_mus_tween.kill()


func track() -> String:
	return _track


## Música de cada tela: a luta não tem música (é a torcida); as telas da noite de luta têm a
## faixa tensa; o menu de abertura, o tema; nas telas de gestão as faixas se revezam e a troca de
## tela não recomeça a que está tocando.
func screen_changed(screen_name: String) -> void:
	if screen_name not in ARENA_SCREENS and _crowd_on:
		crowd_stop()
	if screen_name in ARENA_SCREENS:
		music("", 1.6)
	elif screen_name in NIGHT_SCREENS:
		music("noite")
	elif screen_name == "menu":
		music("tema")
	elif _track not in MENU_TRACKS:
		music(MENU_TRACKS[_menu_i])
