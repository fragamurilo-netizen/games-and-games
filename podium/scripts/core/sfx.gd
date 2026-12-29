class_name Sfx
extends Node
## O som do jogo: efeitos soltos com variações e lugar na cena, sons contínuos, torcida, música e locutor.
## Os canais e a sala ficam em Mesa; a torcida em Plateia; os passos em Passos; o som de cada lugar em Cenario.
##
## play(nome) toca no ponto que a câmera olha; em(nome, lugar) toca num ponto da cena. Nomes em assets/sons/sons.json,
## com quantas variações cada um tem ("passo" = passo.ogg, passo_2.ogg ...).

static var I: Sfx
static var vol_fx := 0.9
static var vol_music := 0.6
static var vol_crowd := 0.8
static var captions := false       # legendas para quem não ouve
static var foco := Vector3.ZERO    # ponto da ação, dado pela prova
static var ficha := {}             # nome -> número de variações
const CAP := {"apito": "Apito", "trave": "Bola na trave", "tiro": "Tiro de largada", "sino": "Sino", "bipe": "Bipe", "bipe_fino": "Bipe agudo", "buzina": "Buzina", "vibra": "Torcida vibra", "gol": "Torcida explode", "lamento": "Torcida lamenta",
	"uuh": "Torcida: uuh", "coro": "Torcida canta", "palmas_ritmo": "Palmas no compasso", "queda": "Queda", "rede": "Bola na rede", "erro": "Erro", "recorde": "Recorde", "raquete": "Batida na bola", "galope": "Galope", "mergulho": "Mergulho", "soco": "Golpe"}
## Sons da tela: não têm lugar nem sala.
const TELA := ["ui_move", "ui_ok", "ui_volta", "ok", "perfeito", "erro", "recorde", "bipe", "bipe_fino"]
const FUNDO := ["mar", "vento", "corredeira", "campo", "chuva_campo", "brisa", "ventania", "mata", "onda_quebra", "piscina_borda", "submerso", "chuva_teto", "casco_agua"]
## Reações da torcida e vinhetas não passam pela identidade do esporte.
const DA_CASA := ["gol", "vibra", "vibra_curta", "palmas", "lamento", "uuh", "coro", "palmas_ritmo", "coracao"]
const VOZES := 36

var plateia: Plateia
var passos: Passos
var locutor: Locutor
var _pool: Array[AudioStreamPlayer3D] = []
var _tela: Array[AudioStreamPlayer] = []
var _next := 0
var _duck := 1.0
var _next_t := 0
var _loops := {}
var _mus: Array[AudioStreamPlayer] = []
var _mus_i := 0
var _mus_k := [0.0, 0.0]           # quanto de cada tocador de música se ouve (troca cruzada)
var _music_name := ""
const SOUNDTRACK := ["Rodízio", "Costa do Pacífico", "Reta final", "Tema original"]
const TRACKS := ["pacifico", "retas", "tema"]
var _track := 0
var _music_vol := 1.0
var _espera := 0.0                 # o tema só entra depois da assinatura da marca
static var _assinou := false
var _sting: AudioStreamPlayer
var _cache := {}
var _last := {}
var _turn := {}
var _sport: Sport
var _cen := {}
static var diario: Variant = null  # testes: nome do som -> vezes que tocou
var relogio := 0.0                 # segundos somados pelos testes, que correm mais depressa que o relógio
var _fila: Array = []              # camadas que entram um pouco depois: [falta, som, volume, tom, lugar]
var continuo := Continuo.new()


func _init() -> void:
	I = self
	name = "Sfx"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	Mesa.monta()
	if ficha.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sons/sons.json"))
		ficha = v if v is Dictionary else {}
	for i in VOZES:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.attenuation_filter_cutoff_hz = 20500.0
		p.panning_strength = 0.8
		p.bus = Mesa.bus("Lances")
		add_child(p)
		_pool.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = Mesa.bus("Tela")
		add_child(p)
		_tela.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = Mesa.bus("Musica")
		add_child(p)
		p.finished.connect(_track_ended.bind(i))
		_mus.append(p)
	_sting = AudioStreamPlayer.new()
	_sting.bus = Mesa.bus("Musica")
	add_child(_sting)
	plateia = Plateia.new()
	add_child(plateia)
	plateia.monta()
	passos = Passos.new()
	add_child(passos)
	locutor = Locutor.new()
	add_child(locutor)


static func stream(n: String, loop := false) -> AudioStream:
	return I._get_stream(n, loop) if I != null else null


func _get_stream(n: String, loop := false) -> AudioStream:
	var k := n + ("*" if loop else "")
	if not _cache.has(k):
		var path := "res://assets/sons/%s.ogg" % n
		var s: AudioStreamOggVorbis = load(path) if ResourceLoader.exists(path) else null
		if s == null:
			push_warning("som que não existe: " + n)
		elif s.loop != loop:
			s = s.duplicate()
			s.loop = loop
		_cache[k] = s
	return _cache[k]


## Escolhe a próxima variação, sem repetir a última.
func _vary(n: String) -> String:
	var k := int(ficha.get(n, 1))
	if k <= 1:
		return n
	var i := (int(_turn.get(n, randi() % k)) + 1 + randi() % (k - 1)) % k
	_turn[n] = i
	return n if i == 0 else "%s_%d" % [n, i + 1]


static func _live() -> bool:
	return I != null and I.is_inside_tree()


static func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if not _live() or vol <= 0.01:
		return
	var now := Time.get_ticks_msec() + int(I.relogio * 1000.0)
	if now - int(I._last.get(n, -999)) < 25:
		return
	I._last[n] = now
	if captions and CAP.has(n):
		I.get_tree().call_group("legendas", "caption", CAP[n])
	if n in TELA:
		var q := I._tela[I._next_t]
		I._next_t = (I._next_t + 1) % I._tela.size()
		q.stream = I._get_stream(n)
		q.volume_db = linear_to_db(clampf(vol * vol_fx, 0.001, 1.5)) - 6.0
		q.pitch_scale = pitch
		q.play()
		return
	if n == "passo":
		# o som do passo é o do piso; com os passos automáticos ligados este é só o reforço da tecla
		var c := str(I._cen.get("piso", ""))
		n = c if c != "" else n
	if I._sport == null or not is_instance_valid(I._sport) or n in DA_CASA:
		I._toca(n, vol, pitch, foco)
		return
	# cada esporte dá ao pedido o seu material, a sua força e o seu lugar
	var onde: Variant = Identidade.ponto(I._sport, n)
	for c: Array in Identidade.de(I._sport, n, vol, pitch):
		var nome := str(c[0]) if I.ficha.has(c[0]) or I._cache.has(c[0]) or ResourceLoader.exists("res://assets/sons/%s.ogg" % c[0]) else n
		var pos: Vector3 = c[4] if c[4] is Vector3 else (onde if onde is Vector3 else foco)
		if float(c[3]) > 0.012:
			I._fila.append([float(c[3]), nome, float(c[1]), float(c[2]), pos])
		else:
			I._toca(nome, float(c[1]), float(c[2]), pos)


func _toca(n: String, vol: float, pitch: float, pos: Vector3) -> void:
	if vol <= 0.01:
		return
	if diario != null:
		diario[n] = int(diario.get(n, 0)) + 1
	Replay.som(n, vol, pitch, pos)
	_voz(n, vol, pitch, pos)


## Som num ponto da cena, mais fraco com a distância até a câmera.
static func em(n: String, pos: Vector3, vol := 1.0, pitch := 1.0) -> void:
	if not _live() or vol <= 0.01:
		return
	Replay.som(n, vol, pitch, pos)
	I._voz(n, vol, pitch, pos)


## O mesmo som de novo, no replay.
static func replay(n: String, vol: float, pitch: float, pos: Vector3) -> void:
	if _live():
		I._voz(n, vol * 0.8, pitch, pos)


## A captação acompanha o enquadramento. A teleobjetiva usa o microfone
## da lateral, a câmera subjetiva ouve o som na cabeça do atleta.
static func mic_distance(point: Vector3, lens: Vector3, action: Vector3, first: bool) -> float:
	if first:
		return point.distance_to(lens)
	var field := point.distance_to(action)
	var camera := point.distance_to(lens)
	return minf(camera, field + minf(4.0, camera * 0.14))


func _voz(n: String, vol: float, pitch: float, pos: Vector3) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _get_stream(_vary(n))
	if p.stream == null:
		return
	# quem não tem variação varia um pouco no tom, para não soar igual duas vezes
	p.pitch_scale = clampf(pitch * randf_range(0.97, 1.03), 0.1, 4.0)
	p.volume_db = linear_to_db(clampf(vol * vol_fx, 0.001, 1.5)) - 4.0 + randf_range(-0.8, 0.6)
	p.global_position = pos
	var listener := get_viewport().get_camera_3d()
	# Não mude chamadas do estádio nem a cama de torcida.
	var far := 0.0
	if listener != null and not n in ["gol","vibra","vibra_curta","palmas","lamento","uuh","coro"]:
		var first := listener is TvCam and (listener as TvCam).subjective
		var at := foco
		if Mesa.cena == "replay" and listener is TvCam:
			var lens := listener as TvCam
			at = lens.global_position - lens.global_basis.z * maxf(0.0, lens.foco)
		var dist := mic_distance(pos, listener.global_position, at, first)
		far = smoothstep(1.5, 28.0, dist)
		p.volume_db -= 10.5 * far
	# Cada voz vem do conjunto reaproveitado. Redefina também os parâmetros
	# de uma fonte próxima que ocupa o lugar de uma distante.
	p.attenuation_filter_cutoff_hz = lerpf(20500.0, 5500.0, far)
	p.attenuation_filter_db = -9.0 * far
	p.panning_strength = lerpf(0.89, 0.58, far)
	p.play()


## Som contínuo (vento, água, rodas). Volume 0 desliga.
static func loop(n: String, vol: float, pitch := 1.0) -> void:
	if not _live():
		return
	if I._sport != null and is_instance_valid(I._sport):
		for c: Array in Identidade.laco(I._sport, n):
			_loop(str(c[0]), vol * float(c[1]), pitch * float(c[2]))
		return
	_loop(n, vol, pitch)


static func _loop(n: String, vol: float, pitch := 1.0) -> void:
	if not I._loops.has(n):
		if vol <= 0.0:
			return
		if diario != null:
			diario[n] = int(diario.get(n, 0)) + 1
		var p := AudioStreamPlayer.new()
		p.stream = I._get_stream(n, true)
		p.bus = Mesa.bus("Ambiente" if n in FUNDO else "Lances")
		I.add_child(p)
		p.volume_db = -60
		p.play(randf() * p.stream.get_length() if p.stream != null else 0.0)
		I._loops[n] = p
	var q: AudioStreamPlayer = I._loops[n]
	q.volume_db = linear_to_db(clampf(vol * vol_fx, 0.0005, 1.2)) - 6.0
	q.pitch_scale = clampf(pitch, 0.3, 3.0)


static func stop_loops() -> void:
	if I == null:
		return
	for k: String in I._loops:
		var q: AudioStreamPlayer = I._loops[k]
		if I.is_inside_tree():
			var tw := I.create_tween()
			tw.tween_property(q, "volume_db", -60.0, 0.35)
			tw.tween_callback(q.queue_free)
		else:
			q.queue_free()
	I._loops.clear()


## Silêncio imediato, para fechar o jogo: som ainda tocando segura o arquivo dele na memória do servidor de áudio.
static func cala() -> void:
	if I == null:
		return
	for q: Node in I.find_children("*", "", true, false):
		if q is AudioStreamPlayer:
			(q as AudioStreamPlayer).stop()
		elif q is AudioStreamPlayer3D:
			(q as AudioStreamPlayer3D).stop()


## Troca de música com passagem cruzada. "" cala.
static func music(n: String, vol := 1.0) -> void:
	if not _live():
		return
	I._music_vol = vol
	if I._music_name == n:
		return
	I._music_name = n
	if n == "":
		return
	I._mus_i = 1 - I._mus_i
	var p := I._mus[I._mus_i]
	if n == "tema":
		var choice := clampi(int(Save.opt("trilha")), 0, TRACKS.size())
		if choice > 0:
			I._track = choice - 1
		p.stream = I._get_stream(TRACKS[I._track], false)
	else:
		p.stream = I._get_stream(n, true)
	I._mus_k[I._mus_i] = 0.0
	if n == "tema" and not _assinou:
		_assinou = true
		vinheta("logo")
		I._espera = 3.6
	else:
		p.play()


func _track_ended(i: int) -> void:
	if i != _mus_i or _music_name != "tema":
		return
	var choice := clampi(int(Save.opt("trilha")), 0, TRACKS.size())
	_track = posmod(_track + 1, TRACKS.size()) if choice == 0 else choice - 1
	_mus[i].stream = _get_stream(TRACKS[_track])
	_mus_k[i] = 0.0
	_mus[i].play()


static func refresh_menu() -> void:
	if _live() and I._music_name == "tema":
		I._music_name = ""
		I._espera = 0.0
		music("tema", I._music_vol)


static func crowd(level: float) -> void:
	if I != null and I.plateia != null:
		I.plateia.nivel = level


## Reação da torcida por cima da massa.
static func reage(n: String, v := 1.0) -> void:
	play(n, v * vol_crowd)


static func cheer(v := 1.0) -> void:
	if I == null:
		return
	if str(I._cen.get("gente", "arena")) != "arena":
		reage("palmas", v * 0.8)
	elif v >= 0.98:
		if not I.plateia.surge():
			reage("gol", 1.0)
	elif v >= 0.5:
		reage("vibra", v)
		reage("palmas", v * 0.5)
	else:
		reage("vibra_curta", 0.35 + v)
	if v > 0.5 and _live():
		I.plateia.agora = maxf(I.plateia.agora, v * 0.85)


static func aww(v := 0.7) -> void:
	reage("lamento", v)


## Vinhetas da transmissão: "abertura", "replay", "vencedor", "logo", "medalhas".
static func vinheta(n: String) -> void:
	if not _live():
		return
	if n == "replay":
		var q := I._tela[I._next_t]
		I._next_t = (I._next_t + 1) % I._tela.size()
		q.stream = I._get_stream("vinheta_replay")
		q.volume_db = linear_to_db(maxf(vol_fx, 0.001)) - 5.0
		q.pitch_scale = 1.0
		q.play()
		return
	I._sting.stream = I._get_stream("vinheta_" + n)
	I._sting.volume_db = linear_to_db(clampf(vol_music * 1.25, 0.0005, 1.2)) - 3.0
	I._sting.play()
	if n == "vencedor" and I._sport != null and is_instance_valid(I._sport):
		I.locutor.vencedor(I._sport)


## Cena de mixagem ("replay" abafa o mundo, "" devolve).
static func cena(n: String) -> void:
	Mesa.cena = n


## A prova diz a cada passo quem é e onde está a ação.
static func prova(s: Sport, dt: float) -> void:
	if not _live():
		return
	if I._sport != s:
		I._sport = s
		I._cen = Cenario.de(s.ev)
		Mesa.lugar(I._cen["sala"])
		I.plateia.troca(I._cen["gente"], str(I._cen["sala"]), str(s.ev["script"]))
		I.passos.piso = I._cen["piso"]
		I.passos.limpa()
		I._fila.clear()
		I.continuo.limpa()
		if Sport.draw_anim:
			I.locutor.nova_prova(s.ev)
	foco = s.cam.global_position if s.cam.subjective else s.cam.at
	if not Sport.draw_anim:
		return
	for k: String in I._cen["fundo"]:
		if not I._loops.has(k):
			_loop(k, float(I._cen["fundo"][k]))
	I.continuo.passo(s, dt)
	I.passos.passo(s, dt)
	I.locutor.ouve(s)


func _process(dt: float) -> void:
	if _sport != null and (not is_instance_valid(_sport) or not _sport.is_inside_tree()):
		_sport = null
		_cen = {}
		Mesa.lugar("estadio")
		plateia.troca("arena")
		locutor.cala()
	var fila := _fila
	_fila = []
	for c: Array in fila:
		c[0] = float(c[0]) - dt
		if float(c[0]) <= 0.0:
			_toca(c[1], c[2], c[3], c[4])
		else:
			_fila.append(c)
	var parado: bool = get_parent() != null and get_parent().get("paused") == true
	if parado and Mesa.cena == "":
		Mesa.cena = "pausa"
	elif not parado and Mesa.cena == "pausa":
		Mesa.cena = ""
	if _espera > 0.0:
		_espera -= dt
		if _espera <= 0.0 and _music_name != "":
			_mus[_mus_i].play()
	# Entrada rápida da vinheta, recuperação gradual do nível da música.
	var talking := locutor != null and locutor._p != null and locutor._p.playing and Locutor.volume > 0.01
	var level := 0.30 if _sting.playing else (0.55 if talking else 1.0)
	_duck = lerpf(_duck, level, 1.0 - exp(-dt * (25.0 if level < _duck else 3.0)))
	Mesa.passo(dt)
	plateia.passo(dt)
	if not parado:
		locutor.passo(dt)
	for i in 2:
		var on := i == _mus_i and _music_name != ""
		_mus_k[i] = move_toward(_mus_k[i], 1.0 if on else 0.0, dt / (0.9 if on else 1.3))
		if _mus_k[i] <= 0.0 and not on:
			if _mus[i].playing:
				_mus[i].stop()
		else:
			# a vinheta por cima pede espaço
			var baixa := _duck
			_mus[i].volume_db = linear_to_db(clampf(_music_vol * vol_music * sqrt(float(_mus_k[i])) * baixa, 0.0005, 1.0)) - 5.0
