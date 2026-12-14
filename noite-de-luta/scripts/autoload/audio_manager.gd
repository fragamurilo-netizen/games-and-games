extends Node
## Som do jogo: efeitos (assets/audio/efeitos e assets/audio/luta), a torcida da arena e a música
## (assets/audio/musica), mais a vibração. Desde a 1.56.0 tudo é feito por conta
## (`tools/gera_sons_mma.py` e `tools/gera_musica.py`), sem amostra de terceiros.
##
## - `play(nome)`: toca uma das variações do som (`nome_1`, `nome_2`...), sem repetir a última,
##   com uma variação pequena de altura quando pedida (golpe nunca soa igual duas vezes).
## - Torcida: dois laços (calma e viva) que se misturam pelo nível pedido (`crowd`), mais as
##   reações por cima (`react`: "uuuh", "grito", "explode", "aplauso", "vaia").
## - Música: uma faixa por vez, com cruzamento (`music`); "" para.
## Barramentos: SFX e Torcida seguem o volume de efeitos; Musica segue o volume da música. Um
## limitador no Master segura o pico quando muita coisa toca junta.

const DIRS := ["res://assets/audio/luta/", "res://assets/audio/efeitos/"]
const MUSIC_DIR := "res://assets/audio/musica/"
## Nomes antigos que agora tocam o som novo.
const ALIASES := {"applause": "aplauso", "boo": "vaia", "coins": "cash"}
## Onde cada faixa volta ao laço (pula a introdução), em segundos.
const LOOP_AT := {"tema": 6.857143, "noite": 6.4, "entrada": 0.0}
const CROWD_REACT := {"uuuh": "torcida_uuuh", "grito": "torcida_grito", "explode": "torcida_explode", "aplauso": "aplauso", "vaia": "vaia"}

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last: Dictionary = {}
var _unused: Dictionary = {}
var _next := 0
var _rng := RandomNumberGenerator.new()
## Torcida: laço calmo e laço vivo, nível pedido e nível atual (0 = muda, 1 = arena explodindo).
var _crowd_calm: AudioStreamPlayer
var _crowd_live: AudioStreamPlayer
var _crowd_react: Array[AudioStreamPlayer] = []
var _crowd_on := false
var _crowd_target := 0.0
var _crowd_level := 0.0
var _crowd_size := 1.0
var _duck_db := 0.0
## Música: dois tocadores para cruzar uma faixa na outra.
var _mus: Array[AudioStreamPlayer] = []
var _mus_cur := 0
var _track := ""
## Faixa que a tela pediu (volta a tocar quando a música é ligada de novo nas Opções).
var _want := ""
var _mus_tween: Tween


func _ready() -> void:
	AppSettings.load_settings()
	_rng.randomize()
	_bus(&"SFX", &"Master")
	_bus(&"Torcida", &"Master")
	_bus(&"Musica", &"Master")
	_limiter()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	_crowd_calm = _loop_player(&"Torcida")
	_crowd_live = _loop_player(&"Torcida")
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
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Musica"), mus)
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
	var i := _rng.randi_range(0, bag.size() - (2 if skip else 1))
	if skip and i >= last:
		i += 1
	var k := int(bag.pop_at(i))
	_last[sound] = k
	return v[k]


func play(sound: String, volume_db: float = 0.0, pitch_var: float = 0.0) -> void:
	if not AppSettings.sound:
		return
	var s := _pick(String(ALIASES.get(sound, sound)))
	if s == null:
		return
	var p := _free_player()
	p.stream = s
	p.volume_db = volume_db
	var pitch := 1.0 + (_rng.randf_range(-pitch_var, pitch_var) if pitch_var > 0.0 else 0.0)
	# O palco já codifica força e distância no nível de cada camada. Aqui a
	# compressão dura mais nos golpes carregados e o ar escapa por mais tempo
	# nos sopros de esforço. Nunca se altera a velocidade da simulação.
	match sound:
		"golpe_jab", "golpe_forte", "golpe_corpo", "chute_perna", "chute_corpo", "chute_cabeca", "joelhada", "cotovelada", "gnp":
			var load_ratio := clampf(inverse_lerp(-12.5, -3.0, volume_db), 0.0, 1.0)
			pitch *= lerpf(1.037, 0.963, load_ratio)
			_focus_contact(1.9 * load_ratio)
		"peso":
			pitch *= lerpf(1.0, 0.939, clampf(inverse_lerp(-18.5, -8.0, volume_db), 0.0, 1.0))
		"queda_arremesso", "queda_lona", "queda_ko":
			_focus_contact(2.2)
		"sopro_f", "sopro_m":
			pitch *= lerpf(1.045, 0.912, clampf(inverse_lerp(-13.0, -9.0, volume_db), 0.0, 1.0))
	p.pitch_scale = pitch
	p.play()


## Tocador livre; se todos estiverem ocupados, o que começou há mais tempo.
func _free_player() -> AudioStreamPlayer:
	for i in _players.size():
		var p := _players[(_next + i) % _players.size()]
		if not p.playing:
			_next = (_next + i + 1) % _players.size()
			return p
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
	_crowd_size = size
	if _crowd_on:
		return
	_crowd_on = true
	_crowd_level = 0.0
	_crowd_target = 0.25
	for pair: Array in [[_crowd_calm, "torcida_calma"], [_crowd_live, "torcida_viva"]]:
		var p: AudioStreamPlayer = pair[0]
		var s := _load(DIRS[0] + String(pair[1]))
		if s == null:
			continue
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		p.stream = s
		p.volume_db = -80.0
		# Cada laço começa num ponto diferente: a mesma noite não repete o mesmo trecho.
		p.play(_rng.randf_range(0.0, 28.0))
	set_process(true)


func crowd_stop(fade_s: float = 1.2) -> void:
	_crowd_on = false
	_duck_db = 0.0
	_crowd_target = 0.0
	if fade_s <= 0.0:
		_crowd_level = 0.0
		_crowd_calm.stop()
		_crowd_live.stop()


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
	p.pitch_scale = _rng.randf_range(0.97, 1.03)
	p.play()


func _process(delta: float) -> void:
	var up := _crowd_target > _crowd_level
	_crowd_level = move_toward(_crowd_level, _crowd_target, delta * (1.8 if up else 0.35))
	if not _crowd_on and _crowd_level <= 0.001:
		if _crowd_calm.playing or _crowd_live.playing:
			_crowd_calm.stop()
			_crowd_live.stop()
		set_process(false)
		return
	_duck_db *= exp(-delta / 0.056)
	_mix_crowd()


## Abre espaço para o ataque no ruído de fundo da arena, sem baixar o grito de reação.
## Um novo toque reforça a atenuação sem empilhar ganhos durante uma combinação.
func _focus_contact(db: float) -> void:
	if _crowd_on and db > _duck_db:
		_duck_db = db
		_mix_crowd()


func _mix_crowd() -> void:
	# Calma sempre por baixo. A viva entra com a empolgação.
	var size_db := linear_to_db(maxf(0.2, _crowd_size)) - _duck_db
	var on := 1.0 if _crowd_on else _crowd_level / 0.25
	var calm := clampf(on, 0.0, 1.0) * (1.0 - 0.45 * _crowd_level)
	var live := clampf((_crowd_level - 0.15) / 0.75, 0.0, 1.0)
	_crowd_calm.volume_db = linear_to_db(maxf(0.0005, calm)) + size_db - 4.0
	_crowd_live.volume_db = linear_to_db(maxf(0.0005, live)) + size_db - 3.0


# --- Música ----------------------------------------------------------------------------------

## Troca a música (cruza em `fade_s` segundos). "" para a música.
func music(track: String, fade_s: float = 1.4, restart: bool = false) -> void:
	_want = track
	if track == _track and not restart:
		return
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
## faixa pesada; o resto, o tema do jogo.
func screen_changed(screen_name: String) -> void:
	if screen_name not in ["fight", "replay"] and _crowd_on:
		crowd_stop()
	match screen_name:
		"fight", "replay":
			music("", 1.6)
		"gala", "night", "event", "org_event":
			music("noite")
		_:
			music("tema")
