extends Node
## Som do programa. Tudo é sintetizado por código em threads e guardado em user://som_reality (a primeira abertura
## gera, as outras só leem). Nada trava o jogo: som que ainda não ficou pronto é ignorado; música espera e entra.
##   play(id, pos, vol_db, tom)        efeito; sem pos toca igual nos dois ouvidos
##   music(id, fade)                   "" para; ids em music.gd (festas e trilhas); bpm_of(id)
##   ambience(sala, hora)              ambiente, reverberação e abafamento da festa conforme a sala da câmera
##   say(texto, voz, emocao, pos, quem) -> int    voz por formantes; mouth_level(quem) dá a abertura da boca 0..1
##   react(tipo, voz, pos, quem) -> int           riso, choro, suspiro, grito, susto, bocejo, tosse, gemido_esforco
##   tts = true                        usa a voz pt-BR do Windows, uma pessoa por vez
##   set_volume(bus, 0..1)             geral, musica, ambiente, efeitos, vozes, interface
## Fica no grupo "reality_audio": get_tree().call_group("reality_audio", "play", id).

signal ready_all

const Synth := preload("res://scripts/reality/audio/synth.gd")
const Sfx := preload("res://scripts/reality/audio/sfx.gd")
const Music := preload("res://scripts/reality/audio/music.gd")
const Voice := preload("res://scripts/reality/audio/voice.gd")
const DIR := "user://som_reality"
const VER := "1"
const BUS := {"geral": "Master", "musica": "RMusica", "ambiente": "RAmbiente", "efeitos": "REfeitos", "vozes": "RVozes", "interface": "RInterface"}
# sala: [ambientes [[id, ganho]], tamanho do cômodo, abafo do reverb, quanto de reverb, parede entre a câmera e a festa 0..1]
const ROOMS := {
	"S": [[["amb_casa", 1.0]], 0.45, 0.6, 0.12, 0.75], "K": [[["amb_cozinha", 1.0]], 0.35, 0.35, 0.16, 0.8], "J": [[["amb_casa", 0.8], ["amb_cozinha", 0.4]], 0.4, 0.5, 0.13, 0.78],
	"A": [[["amb_casa", 0.6]], 0.3, 0.8, 0.07, 0.88], "B": [[["amb_casa", 0.6]], 0.3, 0.8, 0.07, 0.88], "L": [[["amb_casa", 0.5]], 0.32, 0.8, 0.07, 0.85],
	"W": [[["amb_casa", 0.6]], 0.55, 0.12, 0.34, 0.9], "C": [[["amb_confessionario", 1.0]], 0.12, 0.95, 0.02, 1.0], "D": [[["amb_casa", 0.8]], 0.25, 0.4, 0.14, 0.92],
	"V": [[["amb_casa", 0.9]], 0.35, 0.3, 0.18, 0.85], "G": [[["jardim", 1.0]], 0.75, 0.9, 0.04, 0.32], "P": [[["amb_piscina", 1.0], ["jardim", 0.6]], 0.7, 0.8, 0.06, 0.4],
	"M": [[["amb_academia", 1.0]], 0.45, 0.35, 0.17, 0.85], "F": [[["jardim", 0.4]], 0.7, 0.6, 0.12, 0.0], "R": [[["jardim", 0.5], ["amb_prova", 0.8]], 0.85, 0.6, 0.12, 0.6],
	"X": [[["amb_confessionario", 0.8]], 0.3, 0.8, 0.06, 1.0], "H": [[["amb_casa", 0.8]], 0.5, 0.35, 0.2, 0.85], "E": [[["jardim", 0.8]], 0.55, 0.7, 0.08, 0.35],
}
const VARIANTS := {"passo": ["passo", "passo_1", "passo_2", "passo_3"], "louca": ["louca", "louca_1"]}
const STINGS := ["vinheta", "eliminacao", "suspense", "tensao_curta", "sino"]

var tts := false
var tts_voice := ""
var tts_ok := false

var _lib := {}                 # id -> AudioStreamWAV
var _queue: Array[String] = []
var _busy := {}                # id da tarefa -> id do som
var _done: Array = []          # [id, stream] vindo das threads
var _vdone: Array = []
var _mx := Mutex.new()
var _stop := {"v": false}
var _max_jobs := 3
var _sig := ""
var _ui: Array[AudioStreamPlayer] = []
var _fx: Array[AudioStreamPlayer] = []
var _fx3: Array[AudioStreamPlayer3D] = []
var _mus: Array[AudioStreamPlayer] = []
var _mus_on := 0
var _mus_id := ""
var _mus_fade := 1.5
var _amb := {}                 # id -> {p: player, to: ganho}
var _voices := {}              # chave -> {p, env, t0}
var _vtasks := {}
var _vpend := {}
var _vseq := 1000
var _tts_key := -1
var _tts_end := 0.0
var _wall := 0.0
var _wall_to := 0.0
var _duck := 0.0
var _party := false
var _all := false
var _vols := {}
var field := preload("res://scripts/reality/audio/field.gd").new()
const THEME := {
	"entrada": preload("res://assets/audio/reality/entrada.ogg"),
	"final": preload("res://assets/audio/reality/abertura.ogg"),
	"lider": preload("res://assets/audio/reality/lider.ogg"),
	"saida": preload("res://assets/audio/reality/saida.ogg")}
var _intro: AudioStreamPlayer
var _cut: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _profile := "tv"
var _cinema := false
var _rv_to := Vector3(0.45, 0.6, 0.12)
var _fade := [0.0, 0.0]
var _bed := 0.0
var _hush := 0.0
var _last_variant := {}


func _ready() -> void:
	add_to_group("reality_audio")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_max_jobs = clampi(OS.get_processor_count() / 3, 1, 5)
	_buses()
	_intro = _mk("RMusica")
	_cut = _mk("REfeitos")
	_cut.stream = preload("res://assets/audio/reality/corte.ogg")
	_crowd = _mk("RAmbiente")
	_crowd.stream = preload("res://assets/audio/reality/publico.ogg")
	set_profile("tv")
	for i in 8: _ui.append(_mk("RInterface"))
	for i in 10: _fx.append(_mk("REfeitos"))
	for i in 2: _mus.append(_mk("RMusica"))
	for i in 20:
		var p := AudioStreamPlayer3D.new()
		p.bus = "REfeitos"
		p.unit_size = 3.5
		p.max_distance = 45.0
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		_fx3.append(p)
	DirAccess.make_dir_recursive_absolute(DIR)
	_sig = VER
	for f in ["synth", "sfx", "music"]:
		var path := "res://scripts/reality/audio/%s.gd" % f
		if FileAccess.file_exists(path):
			_sig += FileAccess.get_md5(path).left(8)
	_queue.assign(Sfx.UI + ["vinheta"] + Sfx.FX.filter(func(x: String) -> bool: return x != "vinheta") + Sfx.AMB + Music.SCORE + Music.PARTY)


func _mk(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _buses() -> void:
	for q: Array in [["RMusica", "Master"], ["RFesta", "RMusica"], ["RAmbiente", "Master"], ["RSala", "Master"], ["REfeitos", "RSala"], ["RVozes", "RSala"], ["RInterface", "Master"], ["RFora", "REfeitos"], ["RVozFora", "RVozes"]]:
		if AudioServer.get_bus_index(q[0]) >= 0:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, q[0])
		AudioServer.set_bus_send(i, q[1])
		if q[0] in ["RFesta", "RFora", "RVozFora"]:
			var lp := AudioEffectLowPassFilter.new()
			lp.cutoff_hz = {"RFesta": 20000.0, "RFora": 1400.0, "RVozFora": 1850.0}[q[0]]
			lp.db = AudioEffectFilter.FILTER_12DB
			AudioServer.add_bus_effect(i, lp)
		elif q[0] == "RSala":
			var rv := AudioEffectReverb.new()
			rv.wet = 0.1
			rv.dry = 1.0
			rv.hipass = 0.15
			AudioServer.add_bus_effect(i, rv)
	if AudioServer.get_bus_effect_count(0) == 0:
		var comp := AudioEffectCompressor.new()
		comp.resource_name = "Vigiados"
		comp.attack_us = 800.0
		comp.release_ms = 170.0
		AudioServer.add_bus_effect(0, comp)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.2
		AudioServer.add_bus_effect(0, lim)
	for k: String in {"musica": 0.65, "ambiente": 0.7, "efeitos": 0.85, "vozes": 0.9, "interface": 0.7}:
		if not _vols.has(k):
			set_volume(k, {"musica": 0.65, "ambiente": 0.7, "efeitos": 0.85, "vozes": 0.9, "interface": 0.7}[k])


func set_profile(id: String) -> void:
	_profile = id if id in ["cinema", "noite"] else "tv"
	if AudioServer.get_bus_effect_count(0) < 1: return
	var c := AudioServer.get_bus_effect(0, 0) as AudioEffectCompressor
	if not c or c.resource_name != "Vigiados": return
	var night := _profile == "noite"
	c.threshold = -25.0 if night else -14.0
	c.ratio = 5.0 if night else 2.0
	c.gain = 4.0 if night else 1.5
	AudioServer.set_bus_effect_enabled(0, 0, _profile != "cinema")


func broadcast(kind: String) -> void:
	stop_voices()
	_cinema = true
	music("", 0.26)
	_intro.stream = THEME[kind]
	_intro.volume_db = {"final": 1.0, "saida": 1.0, "lider": 3.0}.get(kind, 2.0)
	_intro.play()
	_cut.volume_db = -5.0 if kind == "saida" else -1.5
	_cut.play()
	_crowd.volume_db = {"final": 1.0, "saida": -8.0, "lider": -2.0}.get(kind, -4.0)
	_crowd.play()


func end_broadcast(track: String) -> void:
	_cinema = false
	_intro.stop()
	_cut.stop()
	_crowd.stop()
	music(track, 0.7)


func set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(BUS.get(bus.to_lower(), bus))
	if i < 0:
		push_warning("bus desconhecido: " + bus)
		return
	v = clampf(v, 0.0, 1.0)
	_vols[bus.to_lower()] = v
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, pow(v, 1.7))))


func get_volume(bus: String) -> float:
	return _vols.get(bus.to_lower(), 1.0)


# --- geração em segundo plano -------------------------------------------------

func has_sound(id: String) -> bool:
	return _lib.has(id)


func progress() -> float:
	return float(_lib.size()) / (Sfx.ids().size() + Music.ids().size())


## Passa estes sons para a frente da fila (por exemplo, a música da festa de hoje).
func prepare(ids: Array) -> void:
	for k in range(ids.size() - 1, -1, -1):
		var id := str(ids[k])
		if not _lib.has(id) and not id in _busy.values() and (Music.BPM.has(id) or id in Sfx.ids()):
			_queue.erase(id)
			_queue.push_front(id)


func _job(id: String) -> void:
	var w: AudioStreamWAV = _load(id)
	if w == null:
		w = Music.make(id, _stop) if Music.BPM.has(id) else Sfx.make(id, _stop)
		if w != null and not _stop.v and w.data.size() > 0:
			_save(id, w)
	if _stop.v:
		return
	_mx.lock()
	_done.append([id, w])
	_mx.unlock()


func _load(id: String) -> AudioStreamWAV:
	var f := FileAccess.open("%s/%s.som" % [DIR, id], FileAccess.READ)
	if f == null or f.get_length() < 16 or f.get_pascal_string() != _sig:
		return null
	var rate := f.get_32()
	var fl := f.get_8()
	var n := f.get_32()
	var data := f.get_buffer(n)
	return Synth.to_wav(data, rate, fl & 1 == 1, fl & 2 == 2) if data.size() == n and n > 0 else null


func _save(id: String, w: AudioStreamWAV) -> void:
	# grava num arquivo à parte e troca no fim: fechar o jogo no meio não deixa cache pela metade
	var tmp := "%s/%s.%d.tmp" % [DIR, id, OS.get_process_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_pascal_string(_sig)
	f.store_32(w.mix_rate)
	f.store_8(int(w.stereo) | (2 if w.loop_mode != AudioStreamWAV.LOOP_DISABLED else 0))
	f.store_32(w.data.size())
	f.store_buffer(w.data)
	f.close()
	DirAccess.rename_absolute(tmp, "%s/%s.som" % [DIR, id])


func _process(dt: float) -> void:
	for tid: int in _busy.keys():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_busy.erase(tid)
	while _busy.size() < _max_jobs and _queue.size():
		var id: String = _queue.pop_front()
		_busy[WorkerThreadPool.add_task(_job.bind(id), false, "som " + id)] = id
	_mx.lock()
	var d := _done
	var vd := _vdone
	_done = []
	_vdone = []
	_mx.unlock()
	for q: Array in d:
		if q[1] != null:
			_lib[q[0]] = q[1]
			if q[0] == _mus_id and _mus[_mus_on].stream != q[1]:
				_start_music()
	for q: Array in vd:
		_voice_ready(q)
	if not _all and _queue.is_empty() and _busy.is_empty():
		_all = true
		ready_all.emit()
	for tid: int in _vtasks.keys():
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
			_vtasks.erase(tid)
	_mix(dt)


func _exit_tree() -> void:
	_stop.v = true
	for tid: int in _busy.keys() + _vtasks.keys():
		WorkerThreadPool.wait_for_task_completion(tid)
	_busy.clear()
	_vtasks.clear()
	if tts_ok and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


# --- efeitos ---------------------------------------------------------------------

func play(id: String, pos := Vector3.INF, vol_db := 0.0, tom := 1.0) -> bool:
	if VARIANTS.has(id):
		var l: Array = VARIANTS[id]
		var pick := randi() % l.size()
		if _last_variant.get(id, -1) == pick: pick = (pick + 1) % l.size()
		_last_variant[id] = pick
		id = l[pick]
		tom *= randf_range(0.94, 1.07)
	var w: AudioStreamWAV = _lib.get(id)
	if w == null:
		return false
	if id in STINGS:
		_duck = maxf(_duck, w.get_length() * 0.8)
	if pos.is_finite():
		var p := _free3()
		p.stream = w
		p.position = pos
		field.route(p, false, vol_db)
		p.pitch_scale = tom
		p.play()
		return true
	var pool: Array[AudioStreamPlayer] = _ui if id in Sfx.UI else _fx
	var best := pool[0]
	for p in pool:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() > best.get_playback_position():
			best = p
	best.stream = w
	best.volume_db = vol_db
	best.pitch_scale = tom
	best.play()
	return true


func _free3() -> AudioStreamPlayer3D:
	var best := _fx3[0]
	for p in _fx3:
		if not p.playing:
			return p
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best


# --- música e ambiente --------------------------------------------------------------

static func bpm_of(id: String) -> float:
	return Music.BPM.get(id, 0.0)


static func music_ids(festa := true) -> Array:
	return Music.PARTY if festa else Music.SCORE


## Segundo atual da música, para dançar no tempo: batida = music_time() * bpm / 60.
func music_time() -> float:
	var p := _mus[_mus_on]
	return p.get_playback_position() + AudioServer.get_time_since_last_mix() if p.playing else 0.0


func music(id: String, fade := 1.5) -> void:
	if id == _mus_id:
		return
	if id != "" and not Music.BPM.has(id):
		push_warning("música desconhecida: " + id)
		return
	_mus_id = id
	_mus_fade = maxf(0.05, fade)
	_party = id in Music.PARTY
	if id == "":
		_mus_on = 1 - _mus_on      # o outro lado, vazio, passa a ser o atual
		_mus[_mus_on].stop()
		_mus[_mus_on].stream = null
	elif _lib.has(id):
		_start_music()
	else:
		prepare([id])


func _start_music() -> void:
	_mus_on = 1 - _mus_on
	var p := _mus[_mus_on]
	p.stream = _lib[_mus_id]
	_fade[_mus_on] = 0.0
	p.bus = "RFesta" if _party else "RMusica"
	p.volume_db = -60.0
	p.play()


var rain := 0.0                  # chuva lá fora (0..1); dentro de casa chega abafada


func ambience(sala: String, hora: float) -> void:
	var r: Array = ROOMS.get(sala, ROOMS["S"])
	var night := hora < 5.6 or hora >= 18.4
	var want := {}
	for q: Array in r[0]:
		var id: String = q[0]
		if id == "jardim":
			id = "amb_jardim_noite" if night else "amb_jardim_dia"
		want[id] = float(q[1])
	if sala in ["A", "B"] and (hora < 7.5 or hora >= 23.5):
		want = {"amb_quarto_noite": 1.0}
	if _party and sala in ["F", "E", "G", "P"]:
		want["amb_festa"] = {"F": 1.0, "E": 0.45}.get(sala, 0.35)
	if rain > 0.03:
		want["amb_chuva"] = clampf(rain * 1.3, 0.2, 1.0) * (1.0 if sala in ["E", "G", "P", "F", "R"] else 0.38)
		for id: String in ["amb_jardim_dia", "amb_jardim_noite", "amb_piscina"]:
			if want.has(id):
				want[id] = float(want[id]) * (1.0 - 0.8 * rain)      # passarinho e grilo se calam
	for id: String in want:
		if not _amb.has(id):
			var p := _mk("RAmbiente")
			p.volume_db = -60.0
			_amb[id] = {"p": p, "to": 0.0, "g": 0.0}
	for id: String in _amb:
		_amb[id].to = want.get(id, 0.0)
	_wall_to = r[4]
	_rv_to = Vector3(r[1], r[2], r[3])


## Liga um ambiente extra por cima da sala, como o chuveiro ("amb_chuveiro", 0..1). ambience() zera de novo.
func layer(id: String, ganho: float) -> void:
	if not _amb.has(id):
		var p := _mk("RAmbiente")
		p.volume_db = -60.0
		_amb[id] = {"p": p, "to": 0.0, "g": 0.0}
	_amb[id].to = clampf(ganho, 0.0, 1.0)


func _mix(dt: float) -> void:
	_duck = maxf(0.0, _duck - dt)
	var talk := _tts_key >= 0 and DisplayServer.tts_is_speaking()
	for v: Dictionary in _voices.values():
		if v.p.playing and (v.p == v.p2 or v.p.volume_db >= -12.0):
			talk = true
	talk = talk and get_volume("vozes") > 0.001
	var attenuation := {"tv": 6.5, "cinema": 4.0, "noite": 10.0}
	var target := -11.0 if _duck > 0.0 else (-float(attenuation[_profile]) if talk else 0.0)
	_bed = lerpf(_bed, target, 1.0 - exp(-dt * (23.0 if target < _bed else 3.4)))
	_hush = lerpf(_hush, -45.0 if _cinema else _bed * 0.45, 1.0 - exp(-dt * 6.0))
	var rv := AudioServer.get_bus_effect(AudioServer.get_bus_index("RSala"), 0) as AudioEffectReverb
	if rv:
		var blend := 1.0 - exp(-dt * 4.0)
		rv.room_size = lerpf(rv.room_size, _rv_to.x, blend)
		rv.damping = lerpf(rv.damping, _rv_to.y, blend)
		rv.wet = lerpf(rv.wet, 0.03 if _cinema else _rv_to.z, blend)
	for i in 2:
		var p := _mus[i]
		if not p.playing:
			continue
		var to := 1.0 if i == _mus_on and _mus_id != "" else 0.0
		var g := move_toward(_fade[i], to, dt / _mus_fade)
		_fade[i] = g
		p.volume_db = linear_to_db(maxf(g, 0.0005)) + _bed
		if to == 0.0 and g <= 0.001:
			p.stop()
	for id: String in _amb:
		var a: Dictionary = _amb[id]
		var p: AudioStreamPlayer = a.p
		if a.to > 0.0 and not p.playing and _lib.has(id):
			p.stream = _lib[id]
			p.play(randf() * p.stream.get_length() * 0.9)
		a.g = move_toward(a.g, a.to, dt / 0.9)
		p.volume_db = linear_to_db(maxf(a.g, 0.0005)) + _hush
		if a.g <= 0.001 and a.to == 0.0 and p.playing:
			p.stop()
	if absf(_wall - _wall_to) > 0.001:
		_wall = move_toward(_wall, _wall_to, dt * 1.6)
		var i := AudioServer.get_bus_index("RFesta")
		var lp := AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
		if lp:
			lp.cutoff_hz = 20000.0 * pow(260.0 / 20000.0, _wall)
		AudioServer.set_bus_volume_db(i, -15.0 * _wall)


# --- vozes ------------------------------------------------------------------------

## Duração prevista da fala em segundos (para balão e fila), sem gerar nada.
static func say_time(texto: String, voz: Dictionary, emocao := "neutro") -> float:
	return Voice.est(texto, voz, emocao)


## Fala. `quem` é o id da pessoa (a chave de mouth_level); sem ele, vale voz.id; sem os dois, use o número devolvido.
func say(texto: String, voz: Dictionary, emocao := "neutro", pos := Vector3.INF, quem := -1) -> int:
	var key := _key(voz, quem)
	if texto.strip_edges() == "":
		return key
	if tts and _tts(texto, voz, emocao, key):
		return key
	_voice_task(key, pos, func() -> Dictionary: return Voice.new().speak(texto, voz, emocao, _stop))
	return key


func react(tipo: String, voz: Dictionary, pos := Vector3.INF, quem := -1) -> int:
	var key := _key(voz, quem)
	_voice_task(key, pos, func() -> Dictionary: return Voice.new().react(tipo, voz, _stop))
	return key


func _key(voz: Dictionary, quem: int) -> int:
	if quem >= 0:
		return quem
	if voz.has("id"):
		return int(voz.id)
	_vseq += 1
	return _vseq


func _voice_task(key: int, pos: Vector3, make: Callable) -> void:
	if _vtasks.size() >= 8:
		return
	_vpend[key] = _vpend.get(key, 0) + 1
	var ticket: int = _vpend[key]
	var run := func() -> void:
		var r: Dictionary = make.call()
		_mx.lock()
		_vdone.append([key, pos, r, ticket])
		_mx.unlock()
	_vtasks[WorkerThreadPool.add_task(run, true, "voz")] = key


func _voice_ready(q: Array) -> void:
	var r: Dictionary = q[2]
	if r.is_empty() or _vpend.get(q[0], 0) != q[3]:     # a pessoa já começou outra fala
		return
	var v: Dictionary = _voices.get(q[0], {})
	if v.is_empty():
		if _voices.size() > 12:      # recicla quem está calado
			for k: int in _voices.keys():
				if not _voices[k].p.playing:
					_voices[k].p3.queue_free()
					_voices[k].p2.queue_free()
					_voices.erase(k)
		var p := AudioStreamPlayer3D.new()
		p.bus = "RVozes"
		p.unit_size = 4.0
		p.max_distance = 38.0
		p.attenuation_filter_cutoff_hz = 7000.0
		p.panning_strength = 0.8
		add_child(p)
		var flat := _mk("RVozes")
		v = {"p3": p, "p2": flat, "p": p, "env": PackedFloat32Array()}
		_voices[q[0]] = v
	v.p.stop()
	v.p = v.p3 if q[1].is_finite() else v.p2
	v.p.stream = Synth.to_wav(r.pcm, r.sr, false, false)
	v.env = r.env
	if q[1].is_finite():
		v.p3.position = q[1]
		field.route(v.p3, true, 0.0)
	v.p.play()


## Leva a voz junto com quem anda falando.
func move_voice(quem: int, pos: Vector3) -> void:
	if _voices.has(quem):
		var p: AudioStreamPlayer3D = _voices[quem].p3
		if p.playing:
			p.position = pos
			field.route(p, true, 0.0)


func is_speaking(quem: int) -> bool:
	var v: Dictionary = _voices.get(quem, {})
	return quem == _tts_key or not v.is_empty() and v.p.playing


## Abertura da boca 0..1 da pessoa agora.
func mouth_level(quem: int) -> float:
	if quem == _tts_key:
		var t := Time.get_ticks_msec() / 1000.0
		if t < _tts_end and DisplayServer.tts_is_speaking():
			return clampf(0.45 + 0.4 * sin(t * 24.0) + 0.25 * sin(t * 41.0 + 1.0), 0.0, 1.0)
		return 0.0
	var v: Dictionary = _voices.get(quem, {})
	if v.is_empty() or not v.p.playing:
		return 0.0
	var x: float = (v.p.get_playback_position() + AudioServer.get_time_since_last_mix()) * Voice.ENV_HZ
	var i := clampi(int(x), 0, v.env.size() - 1)
	var j := mini(i + 1, v.env.size() - 1)
	return lerpf(v.env[i], v.env[j], clampf(x - i, 0.0, 1.0))


func speaking(quem: int) -> bool:
	if quem == _tts_key and DisplayServer.tts_is_speaking():
		return true
	return _voices.has(quem) and _voices[quem].p.playing


func stop_voices() -> void:
	for k: int in _vpend.keys():
		_vpend[k] += 1
	for v: Dictionary in _voices.values():
		v.p.stop()
	if tts_ok and _tts_key >= 0:
		DisplayServer.tts_stop()
	_tts_key = -1


## Procura a voz pt-BR do Windows. false = não há; o jogo segue com a voz sintetizada.
func tts_available() -> bool:
	if tts_ok:
		return true
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	for v: Dictionary in DisplayServer.tts_get_voices():
		var l := str(v.get("language", "")).to_lower().replace("-", "_")
		if l.begins_with("pt") and (tts_voice == "" or l == "pt_br"):
			tts_voice = str(v.id)
	tts_ok = tts_voice != ""
	return tts_ok


func _tts(texto: String, voz: Dictionary, emocao: String, key: int) -> bool:
	# a voz do sistema fala uma pessoa por vez; as outras seguem no murmúrio
	if not tts_available() or DisplayServer.tts_is_speaking():
		return false
	var em: Array = Voice.EMO.get(emocao, Voice.EMO["neutro"])
	var pitch := clampf(Voice.pitch_hz(voz) * pow(2.0, float(em[0]) / 12.0) / 185.0, 0.5, 1.8)
	var rate := clampf(Voice._rate(voz, emocao) * 1.05, 0.6, 1.8)
	var vol := int(100.0 * get_volume("vozes") * get_volume("geral") * clampf(em[3], 0.4, 1.0))
	DisplayServer.tts_speak(texto, tts_voice, vol, pitch, rate)
	_tts_key = key
	_tts_end = Time.get_ticks_msec() / 1000.0 + Voice.est(texto, voz, emocao) * 2.0 + 2.0
	return true
