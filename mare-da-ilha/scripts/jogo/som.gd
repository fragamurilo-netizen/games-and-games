class_name Som
extends Node
## Todo o som do jogo: o mar que quebra no lugar certo, a prancha, o tubo, a torcida, a interface e
## a trilha. Os arquivos saem de tools/som/ e são lidos direto do pacote.

const PASTA := "res://assets/som/%s.ogg"
const TRILHA := "res://assets/musica/%s.ogg"
const LACOS := ["mar", "espumeiro", "tubo", "prancha", "vento", "sub", "chuva", "praia", "barco", "motor"]
const FAIXAS := ["reverb_na_serie", "manha_de_gloria", "tubo_verde", "asfalto_quente", "lua_cheia", "caldo"]
static var _cache := {}

var se: Sessao = null
var _laco := {}                    # nome -> AudioStreamPlayer
var _curl: Array[AudioStreamPlayer3D] = []
var _pool3: Array[AudioStreamPlayer3D] = []
var _pool2: Array[AudioStreamPlayer] = []
var _ia := 0
var _ib := 0
var _bus := {}
var _filtro := {}
var _rev := {}
var _ouviu := {}                   # id da onda -> instante do próximo estouro
var _musica: AudioStreamPlayer
var _musica_b: AudioStreamPlayer
var _modo := ""
var _fila: Array = []
var _silencio := 0.0
var _parado := false
var _agua := 0.0
var _passo_t := 0.0
var _brac := 0.0
var _cor_t := 0.0
var _gaiv := 4.0
var _borda_t := 0.0
var _duck := 0.0
var faixa := ""


static func arquivo(c: String, laco := false) -> AudioStream:
	if _cache.has(c):
		return _cache[c]
	var s: AudioStreamOggVorbis = null
	if FileAccess.file_exists(c):
		s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(c))
		if s != null:
			s.loop = laco
	else:
		push_warning("sem som: " + c)
	_cache[c] = s
	return s


static func de(n: String) -> AudioStream:
	return arquivo(PASTA % n, n in LACOS)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b: String in ["Mar", "Fx", "Musica", "Tela"]:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
			if b != "Tela":
				var lp := AudioEffectLowPassFilter.new()
				lp.cutoff_hz = 20000.0
				lp.db = AudioEffectFilter.FILTER_12DB
				AudioServer.add_bus_effect(i, lp)
			if b in ["Mar", "Fx"]:
				var rv := AudioEffectReverb.new()
				rv.room_size = 0.42
				rv.damping = 0.35
				rv.hipass = 0.12
				rv.predelay_msec = 12.0
				rv.dry = 1.0
				rv.wet = 0.0
				AudioServer.add_bus_effect(i, rv)
		_bus[b] = i
		if b != "Tela":
			_filtro[b] = AudioServer.get_bus_effect(i, 0)
		if b in ["Mar", "Fx"]:
			_rev[b] = AudioServer.get_bus_effect(i, 1)
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()      # quebra perto da câmera não estoura o alto-falante
		lim.ceiling_db = -0.6
		AudioServer.add_bus_effect(0, lim)
	for n: String in LACOS:
		if n in ["espumeiro", "barco", "motor"]:
			continue
		var p := AudioStreamPlayer.new()
		p.stream = de(n)
		p.bus = "Mar"
		p.volume_db = -80.0
		add_child(p)
		_laco[n] = p
	for i in 3:
		var p := _novo3("Mar")
		p.stream = de("espumeiro")
		p.unit_size = 16.0
		p.volume_db = -80.0
		_curl.append(p)
	for i in 14:
		_pool3.append(_novo3("Fx"))
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool2.append(p)
	_musica = AudioStreamPlayer.new()
	_musica.bus = "Musica"
	add_child(_musica)
	_musica_b = AudioStreamPlayer.new()
	_musica_b.bus = "Musica"
	add_child(_musica_b)
	volumes()


func _novo3(b: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = b
	p.unit_size = 8.0
	p.max_distance = 1200.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 4200.0
	p.attenuation_filter_db = -20.0
	p.max_db = 3.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p)
	return p


func volumes() -> void:
	var v := func(b: String, x: float) -> void:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(x * x, 0.0001)))
	v.call("Master", float(Perfil.d["vol_geral"]))
	v.call("Mar", float(Perfil.d["vol_mar"]))
	v.call("Fx", float(Perfil.d["vol_mar"]))
	v.call("Musica", float(Perfil.d["vol_musica"]))


# ------------------------------------------------------------------ disparos

func toca(n: String, vol := 0.0, tom := 1.0, b := "Fx") -> void:
	var p := _pool2[_ia]
	_ia = (_ia + 1) % _pool2.size()
	p.stream = de(n)
	p.bus = b
	p.volume_db = vol
	p.pitch_scale = tom
	p.play()


## Som num ponto do mundo; longe, chega atrasado como na vida real.
func em(n: String, pos: Vector3, vol := 0.0, tom := 1.0, tam := 8.0, b := "Fx") -> void:
	if se == null or se.cam == null:
		return
	var dist := se.cam.global_position.distance_to(pos)
	var f := func() -> void:
		var p := _pool3[_ib]
		_ib = (_ib + 1) % _pool3.size()
		p.stream = de(n)
		p.bus = b
		p.unit_size = tam
		p.global_position = pos
		p.volume_db = vol
		p.pitch_scale = tom
		p.play()
	if dist > 60.0:
		get_tree().create_timer(dist / 343.0).timeout.connect(f)
	else:
		f.call()


func _um(n: String, k: int) -> String:
	return n + str(1 + randi() % k)


func interface(q: String) -> void:
	match q:
		"conquista":
			toca("conquista", -4.0, 1.0, "Tela")
		"caixa":
			toca("caixa", -6.0, 1.0, "Tela")
		_:
			toca("ui_" + q, -7.0, randf_range(0.98, 1.02), "Tela")


func ligar(s: Sessao) -> void:
	se = s
	_ouviu.clear()
	for p: AudioStreamPlayer in _laco.values():
		p.volume_db = -80.0
		p.play(randf() * 4.0)
	for p in _curl:
		p.volume_db = -80.0
		p.play(randf() * 5.0)
	if not s.mundo.tempo.trovao.is_connected(_trovao):
		s.mundo.tempo.trovao.connect(_trovao)


func _trovao(dist: float) -> void:
	get_tree().create_timer(dist / 343.0).timeout.connect(func() -> void:
		toca("trovao1" if dist < 900.0 else "trovao2", -2.0 - dist * 0.006, randf_range(0.85, 1.1)))


func _vol(n: String, alvo: float, d: float, tom := 1.0) -> void:
	var p: AudioStreamPlayer = _laco[n]
	var v := db_to_linear(p.volume_db)
	v = lerpf(v, alvo, 1.0 - exp(-d * 7.0))
	p.volume_db = linear_to_db(maxf(v, 0.00005))
	p.pitch_scale = maxf(tom, 0.05)


# ------------------------------------------------------------------ quadro

func passo(d: float) -> void:
	if se == null or se.mar == null or se.cam == null:
		return
	var m := se.mar
	var c := se.cam.global_position
	var s: Surfista = se.cam.alvo.s if se.cam.alvo != null else null
	var sub := se.cam.submersa > 0.5
	_agua = move_toward(_agua, 1.0 if sub else 0.0, d * 9.0)
	for b: String in ["Mar", "Fx"]:
		(_filtro[b] as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, 520.0, sqrt(_agua))
	(_filtro["Musica"] as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000.0, 480.0, sqrt(maxf(_agua, 0.75 if _parado else 0.0)))
	var tubo := s.no_tubo if s != null and not se.cam_externa.is_valid() and se.cam.modo != Cinegrafista.DRONE else 0.0
	for b: String in ["Mar", "Fx"]:
		(_rev[b] as AudioEffectReverb).wet = 0.26 * tubo + 0.10 * _agua
	var lento := clampf(Engine.time_scale, 0.35, 1.0) if Engine.time_scale < 1.0 else 1.0
	# fundo do mar: maior quanto maior o swell e mais perto da arrebentação
	var perto := exp(-absf(c.z - m.z_pico) / 220.0)
	_vol("mar", (0.30 + 0.10 * minf(m.altura, 6.0) * perto) * (1.0 - 0.75 * _agua), d, lento)
	_vol("sub", _agua * 0.9, d)
	_vol("chuva", se.mundo.tempo.chuva * 0.75 * (1.0 - 0.4 * _agua), d)
	var praia := clampf(1.0 - absf(c.z - m.praia_z(c.x) - 12.0) / 60.0, 0.0, 1.0) if not m.aberto else 0.0
	_vol("praia", praia * (0.55 if se.mundo.festa else 0.22) * (1.0 - se.mundo.tempo.chuva), d)
	var vel := 0.0
	var toca_agua := false
	if s != null and not se.cam_externa.is_valid():
		vel = s.vel.length()
		toca_agua = s.estado in [Surfista.SURFANDO, Surfista.SUBINDO]
	var pt := clampf(1.0 - c.distance_to(s.pos) / 34.0, 0.0, 1.0) if s != null else 0.0
	_vol("prancha", (clampf(vel / 11.0, 0.0, 1.0) * 0.50 + minf(s.leque(), 8.0) * 0.05) * pt * pt if toca_agua else 0.0, d, lento * lerpf(0.78, 1.25, clampf(vel / 13.0, 0.0, 1.0)))
	_vol("tubo", tubo * 0.95, d, lento * 0.96)
	_vol("vento", clampf(absf(m.vento) * 0.035 + vel * 0.022 * pt + maxf(c.y - 12.0, 0.0) * 0.004, 0.0, 0.7) * (1.0 - _agua) * (1.0 - tubo * 0.7), d, lento * (0.85 + vel * 0.02))
	_ondas(m, c, lento)
	if s != null and not se.cam_externa.is_valid():
		_corpo(s, d, pt)
	_gaiv -= d
	if _gaiv < 0.0:
		_gaiv = randf_range(7.0, 24.0)
		if se.mundo.tempo.chuva < 0.2 and se.mundo.dia > 0.25 and not sub:
			em("gaivota", c + Vector3(randf_range(-60, 60), randf_range(14, 30), randf_range(-20, 60)), -10.0, randf_range(0.85, 1.15), 14.0)


func _ondas(m: Mar, c: Vector3, lento: float) -> void:
	var q := m.quebras()
	var k := 0
	for i in q.size():
		if i >= m.ondas.size() or q[i].x > 9000.0:
			continue
		var o := m.ondas[i]
		var e := m.estado(o, 0.0)
		# estouro: o lábio bate na bancada, e segue estourando ao longo da parede
		for l in 2:
			var x := q[i].y if l == 1 else q[i].x
			var ex := m.estado(o, x)
			if ex.p < 0.7 or ex.p > 1.7 or ex.H < 0.5 or absf(x) > 230.0:
				continue
			var ch := o.id * 2 + l
			if m.t >= float(_ouviu.get(ch, 0.0)):
				var prim := not _ouviu.has(ch)
				_ouviu[ch] = m.t + randf_range(0.9, 1.6) * (0.7 + 0.12 * ex.H)
				var g := clampf(ex.H / 3.0, 0.25, 3.0)
				em(_um("quebra", 3), Vector3(x, 1.0, o.zc + ex.H), linear_to_db(g) - (0.0 if prim else 6.0), lento * clampf(1.25 - ex.H * 0.055, 0.55, 1.2) * randf_range(0.93, 1.07), 11.0 + ex.H * 4.0, "Mar")
		if k < _curl.size() and e.H > 0.4:
			# espumeiro: fica na parte da espuma mais perto de quem ouve
			var p := _curl[k]
			var x2 := clampf(c.x, q[i].x, q[i].y)
			var ee := m.estado(o, x2)
			p.global_position = Vector3(x2, 0.5, o.zc + ee.H * 1.2)
			p.volume_db = linear_to_db(clampf(ee.H * ee.A / 2.6, 0.02, 2.4)) - 2.0
			p.pitch_scale = lento * clampf(1.2 - ee.H * 0.05, 0.6, 1.2)
			k += 1
	for i in range(k, _curl.size()):
		_curl[i].volume_db = lerpf(_curl[i].volume_db, -80.0, 0.1)


func _corpo(s: Surfista, d: float, pt: float) -> void:
	match s.estado:
		Surfista.REMANDO:
			var b := floorf(s.bracada * 2.0)
			if b != _brac and s.remando_forca > 0.15:
				em(_um("remada", 4), s.pos + s.frente * 0.5, -9.0 + 5.0 * s.remando_forca, randf_range(0.9, 1.1), 4.0)
			_brac = b
		Surfista.NADANDO:
			_passo_t += d * (0.6 + s.vel.length() * 0.7)
			if _passo_t > 1.0:
				_passo_t = 0.0
				em(_um("remada", 4), s.pos, -10.0, randf_range(0.8, 1.0), 4.0)
		Surfista.TERRA when se.jipe == null:
			_passo_t += d * s.vel.length() / 0.74
			if _passo_t > 1.0:
				_passo_t = 0.0
				var ag := s.agua_y - se.mar.chao(s.pos.x, s.pos.z)
				em(_um("passo_agua", 2) if ag > 0.04 else _um("passo", 4), s.pos, -8.0, randf_range(0.9, 1.12), 3.5)
		Surfista.SURFANDO:
			_borda_t -= d
			var l := s.leque()
			if l > 3.2 and _borda_t < 0.0:
				_borda_t = 0.62
				em(_um("borda", 4), s.pos, -9.0 + minf(l, 9.0) * 1.1, randf_range(0.88, 1.12), 6.0)
	if s.folego < 0.55 and s.estado in [Surfista.CAINDO, Surfista.MERGULHO] and s == se.eu:
		_cor_t -= d
		if _cor_t < 0.0:
			_cor_t = lerpf(0.55, 1.0, s.folego / 0.55)
			toca("coracao", -2.0 - 10.0 * s.folego, 1.0, "Tela")


func evento(i: int, n: String, e: Dictionary) -> void:
	var a := se.atletas[i]
	var p := a.s.pos
	match n:
		"caiu":
			var f := float(e.get("forca", 0.5))
			em(_um("queda", 3), p, -2.0 + 5.0 * f, randf_range(0.85, 1.05), 9.0)
			var x: Dictionary = e.get("dano", {})
			if str(x.get("prancha", "")) != "":
				em("estala", p, 2.0, 1.0, 9.0)
			if str(x.get("parte", "")) != "" and i == se.meu_i:
				toca("impacto", 0.0, randf_range(0.8, 1.0))
			if se.mundo.festa and se.bateria != null:
				_povo("uuu", -6.0)
		"em_pe":
			em(_um("borda", 4), p, -10.0, 0.8, 5.0)
		"joelhinho", "mergulhou":
			em("mergulho", p, -4.0, randf_range(0.92, 1.08), 6.0)
		"emergiu", "voltou":
			em("emerge", p, -5.0, randf_range(0.92, 1.08), 5.0)
			if i == se.meu_i and a.s.folego < 0.7:
				toca("respiro", -7.0, 1.0 if a.ficha.get("sexo", "m") == "m" else 1.2)
		"decola":
			em(_um("borda", 4), p, -3.0, 1.25, 6.0)
		"aereo":
			em(_um("queda", 3), p, -9.0, 1.35, 7.0)
			if se.mundo.festa:
				_povo("torcida1", -8.0)
		"tubo_sai":
			if float(e.get("tempo", 0.0)) > 1.0 and se.mundo.festa:
				_povo("torcida2", -6.0)
		"na_agua":
			em("mergulho", p, -8.0, 1.2, 5.0)


## A torcida fica na areia; quem surfa ouve de longe, quem assiste ouve de perto.
func _povo(n: String, vol: float) -> void:
	var m := se.mar
	var x := clampf(se.cam.global_position.x, -40.0, 40.0)
	em(n, Vector3(x, 3.0, m.praia_z(x) + 12.0) if not m.aberto else se.cam.global_position + Vector3(0, 2, -30), vol + 6.0, randf_range(0.95, 1.05), 34.0)


func manobra(m: Dictionary) -> void:
	if se.mundo.festa and float(m["valor"]) > 3.2:
		_povo("torcida3", -10.0 + float(m["valor"]))


func nota(i: int, r: Dictionary) -> void:
	var v := float(r["nota"])
	if v >= 8.0:
		_povo("torcida2", 0.0)
		if i == se.meu_i:
			interface("conquista")
	elif v >= 5.5:
		_povo("aplauso", -4.0)


func pausa(sim: bool) -> void:
	_parado = sim
	for p: AudioStreamPlayer in _laco.values():
		p.stream_paused = sim
	for p in _curl:
		p.stream_paused = sim
	for p in _pool3:
		p.stream_paused = sim


# ------------------------------------------------------------------ trilha

func musica(modo: String) -> void:
	if modo == _modo:
		return
	_modo = modo
	_silencio = 0.4 if modo == "menu" else 7.0
	_fila.clear()
	if _musica.playing:
		var p := _musica
		_musica = _musica_b
		_musica_b = p
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -50.0, 1.6)
		tw.tween_callback(p.stop)


func _process(_d: float) -> void:
	var d := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	if _modo == "":
		return
	var alvo := -1.0 if _modo == "menu" else -7.0
	if se != null and _modo == "jogo" and se.eu != null and se.eu.no_tubo > 0.5:
		alvo -= 9.0          # dentro do tubo só se ouve o tubo
	if _musica.playing:
		_musica.volume_db = move_toward(_musica.volume_db, alvo, d * 12.0)
	else:
		_silencio -= d
		if _silencio <= 0.0:
			if _fila.is_empty():
				_fila = FAIXAS.filter(func(f: String) -> bool: return FileAccess.file_exists(TRILHA % f))
				_fila.shuffle()
				if _fila.size() > 1 and _fila[0] == faixa:
					_fila.push_back(_fila.pop_front())
			if _fila.is_empty():
				_silencio = 99.0
				return
			faixa = _fila.pop_front()
			_musica.stream = arquivo(TRILHA % faixa)
			_musica.volume_db = alvo
			_musica.play()
			_silencio = 2.0 if _modo == "menu" else randf_range(18.0, 45.0)
