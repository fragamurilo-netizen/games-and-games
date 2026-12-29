class_name Sfx
extends Node
## Sons do jogo: efeitos soltos, torcida que reage e música.

static var I: Sfx
static var vol_fx := 0.9
static var vol_music := 0.6
static var vol_crowd := 0.8
static var captions := false       # legendas para quem não ouve
const CAP := {"apito": "Apito", "trave": "Bola na trave", "tiro": "Tiro de largada", "sino": "Sino", "bipe": "Bipe", "bipe_fino": "Bipe agudo", "buzina": "Buzina", "vibra": "Torcida vibra", "lamento": "Torcida lamenta",
	"queda": "Queda", "rede": "Bola na rede", "erro": "Erro", "recorde": "Recorde", "raquete": "Batida na bola", "galope": "Galope", "mergulho": "Mergulho", "soco": "Golpe"}

## Sons de arbitragem que também se sentem no controle: motor fino, motor forte, duração.
const HAP := {"tiro": [0.6, 0.8, 0.20], "buzina": [0.3, 0.5, 0.30], "sino": [0.4, 0.2, 0.18], "apito": [0.35, 0.0, 0.12], "recorde": [0.6, 0.6, 0.6]}

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _loops := {}
var _music: AudioStreamPlayer
var _music_name := ""
var _crowd: AudioStreamPlayer
var _crowd_goal := 0.0
var _crowd_now := 0.0
var _cache := {}
var _last := {}


func _init() -> void:
	I = self
	name = "Sfx"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_crowd = AudioStreamPlayer.new()
	add_child(_crowd)


func _get_stream(n: String, loop := false) -> AudioStream:
	var k := n + ("*" if loop else "")
	if not _cache.has(k):
		var s: AudioStreamOggVorbis = load("res://assets/sons/%s.ogg" % n)
		if loop and s != null:
			s = s.duplicate()
			s.loop = true
		_cache[k] = s
	return _cache[k]


static func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if I == null or not I.is_inside_tree() or vol <= 0.01:
		return
	var now := Time.get_ticks_msec()
	if now - int(I._last.get(n, -999)) < 25:
		return
	I._last[n] = now
	if captions and CAP.has(n):
		I.get_tree().call_group("legendas", "caption", CAP[n])
	if HAP.has(n) and vol > 0.3:
		Ctl.rumble(HAP[n][0], HAP[n][1], HAP[n][2])
	var p := I._pool[I._next]
	I._next = (I._next + 1) % I._pool.size()
	p.stream = I._get_stream(n)
	p.volume_db = linear_to_db(clampf(vol * vol_fx, 0.001, 1.5)) - 4.0
	p.pitch_scale = pitch
	p.play()


## Som contínuo (vento, água, rodas). Volume 0 desliga.
static func loop(n: String, vol: float, pitch := 1.0) -> void:
	if I == null or not I.is_inside_tree():
		return
	if not I._loops.has(n):
		if vol <= 0.0:
			return
		var p := AudioStreamPlayer.new()
		p.stream = I._get_stream(n, true)
		I.add_child(p)
		p.volume_db = -60
		p.play()
		I._loops[n] = p
	var q: AudioStreamPlayer = I._loops[n]
	q.volume_db = linear_to_db(clampf(vol * vol_fx, 0.0005, 1.2)) - 6.0
	q.pitch_scale = clampf(pitch, 0.3, 3.0)


static func stop_loops() -> void:
	if I == null:
		return
	for k: String in I._loops:
		(I._loops[k] as Node).queue_free()
	I._loops.clear()


static func music(n: String, vol := 1.0) -> void:
	if I == null or not I.is_inside_tree():
		return
	if n == "":
		I._music.stop()
		I._music_name = ""
		return
	if I._music_name != n:
		I._music.stream = I._get_stream(n, n != "fanfarra")
		I._music.play()
		I._music_name = n
	I._music.set_meta("v", vol)
	I._music.volume_db = linear_to_db(clampf(vol * vol_music, 0.0005, 1.0)) - 5.0


static func crowd(level: float) -> void:
	if I != null:
		I._crowd_goal = level


static func cheer(v := 1.0) -> void:
	play("vibra", v * vol_crowd)
	if v > 0.6:
		play("palmas", v * 0.6 * vol_crowd)


static func aww(v := 0.7) -> void:
	play("lamento", v * vol_crowd)


func _process(dt: float) -> void:
	_crowd_now = lerpf(_crowd_now, _crowd_goal, 1.0 - exp(-2.5 * dt))
	if _crowd_goal > 0.0 and not _crowd.playing:
		_crowd.stream = _get_stream("torcida", true)
		_crowd.play()
	elif _crowd_goal <= 0.0 and _crowd_now < 0.01 and _crowd.playing:
		_crowd.stop()
	_crowd.volume_db = linear_to_db(clampf(_crowd_now * vol_crowd, 0.0005, 1.2)) - 6.0
	if _music.playing and _music.has_meta("v"):
		_music.volume_db = linear_to_db(clampf(float(_music.get_meta("v")) * vol_music, 0.0005, 1.0)) - 5.0
