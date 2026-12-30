class_name Trilha
extends Node
## A música do jogo. No menu toca o tema com a orquestra; na partida, o mesmo tema na mão da banda de cada época.
## Cada faixa dá duas voltas, descansa e recomeça. Trailers, noites de gala e aberturas com som próprio pedem silêncio.
## As faixas nascem em tools/sons/musica.py.

const PASTA := "res://assets/sons/musica/"
## arquivo: [desde, até, nome da banda, o que se ouve]
const FAIXAS := {
	"mudo": [0, 1929, "Pianista da sala", "Piano de armário e a cópia riscando no projetor."],
	"swing": [1930, 1945, "Orquestra de baile", "Clarinete, trompete com surdina e baixo que anda."],
	"ouro": [1946, 1959, "Cordas da era de ouro", "Cordas largas, vibrafone e vassourinha."],
	"bossa": [1960, 1969, "Bossa do cineclube", "Violão, flauta e aro."],
	"funk": [1970, 1979, "Banda da cidade", "Piano elétrico, guitarra abafada e baixo na frente."],
	"neon": [1980, 1989, "Neon e fita cassete", "Sintetizadores, arpejos e caixa com eco cortado."],
	"balada": [1990, 2004, "Créditos finais", "Piano, cordas e violão de aço."],
	"vinil": [2005, 2019, "Batida de quarto", "Piano elétrico, batida lenta e agulha no disco."],
	"agora": [2020, 9999, "Feltro e pulsos", "Piano de feltro, pulsos e coro distante."],
	"tema": [0, 0, "Tema do Filmdom", "A orquestra inteira do estúdio."]}
const VOLTAS := 2
const DESCANSO := [22.0, 48.0]     ## segundos de silêncio entre uma tocada e outra

static var eu: Trilha
static var _ano := 0
static var _prova := ""        ## banda em audição na mesa de som
static var fixa := ""          ## banda escolhida nas opções; vazio acompanha a época

var faixa := ""                ## o que está tocando ou para tocar depois do descanso
var _quer := ""
var _toca: AudioStreamPlayer
var _sai: AudioStreamPlayer
var _calam: Array[Node] = []
var _volta := 0
var _pos := 0.0
var _espera := 0.0
var _nivel := 0.0              ## 0 a 1, o que o ouvido recebe agora
var _filtro: AudioEffectLowPassFilter
var _corte := 20000.0


static func da_epoca(ano: int) -> String:
	for k in FAIXAS: if ano >= FAIXAS[k][0] and ano <= FAIXAS[k][1]: return k
	return "agora"


## Chamada de qualquer tela: "" no menu, ou o ano da partida.
static func pede(ano := 0) -> void:
	_ano = ano
	if DisplayServer.get_name() == "headless": return
	if not is_instance_valid(eu):
		eu = Trilha.new()
		eu.name = "Trilha"
		eu.process_mode = PROCESS_MODE_ALWAYS
		Fabrica.add_child(eu)
	eu._pede(vez(ano))


## O que toca neste ano, contando a audição e a banda fixa das opções.
static func vez(ano: int) -> String:
	if _prova: return _prova
	return "tema" if ano <= 0 else (fixa if fixa in FAIXAS else da_epoca(ano))


## Ouvir uma banda na mesa de som, sem esperar o descanso. Vazio volta ao que o jogo pede.
static func prova(k: String) -> void:
	if k == _prova: return
	_prova = k
	if not is_instance_valid(eu): return
	eu._pede(vez(_ano))
	if k and not eu._toca.playing: eu._espera = 0.0


## Silêncio enquanto este nó estiver na tela.
static func cala(no: Node) -> void:
	if not is_instance_valid(eu) or no in eu._calam: return
	eu._calam.append(no)


## Volta antes da hora: a tela continua aberta, mas o som dela acabou.
static func deixa(no: Node) -> void:
	if is_instance_valid(eu): eu._calam.erase(no)


## No intervalo a música vem de dentro da sala, com a porta fechada.
static func porta(fechada: bool) -> void:
	if is_instance_valid(eu): eu._corte = 620.0 if fechada else 20000.0


## Nome do que toca agora, para a pausa e as opções.
static func agora() -> Array:
	return FAIXAS.get(eu.faixa, []) if is_instance_valid(eu) and eu.faixa != "" and eu._toca.playing else []



func _ready() -> void:
	Sons.canal("Musica")
	_filtro = AudioEffectLowPassFilter.new()
	_filtro.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Musica"), _filtro)
	for i in 2:
		var v := AudioStreamPlayer.new()
		v.bus = "Musica"
		add_child(v)
		if i == 0: _toca = v
		else: _sai = v


func _pede(k: String) -> void:
	if k == _quer: return
	_quer = k
	if faixa == "" or not _toca.playing: _comeca(k, 0.0 if faixa == "" else 1.2)
	else: # a banda nova entra enquanto a antiga se despede
		var velho := _toca
		_toca = _sai
		_sai = velho
		_sai.create_tween().tween_property(_sai, "volume_db", -50.0, 2.6).set_ease(Tween.EASE_IN).finished.connect(_sai.stop)
		_comeca(k, 0.7)


func _comeca(k: String, espera: float) -> void:
	faixa = k
	_volta = 0
	_pos = 0.0
	_nivel = 0.0
	_espera = espera
	_toca.stop()


func _process(dt: float) -> void:
	if absf(_filtro.cutoff_hz - _corte) > 5.0: _filtro.cutoff_hz = exp(lerpf(log(_filtro.cutoff_hz), log(_corte), 1.0 - exp(-dt * 5.0)))
	for i in range(_calam.size() - 1, -1, -1): if not is_instance_valid(_calam[i]) or not _calam[i].is_inside_tree(): _calam.remove_at(i)
	var quieto := not _calam.is_empty()
	if not _toca.playing:
		if quieto or faixa == "" or AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")): return
		_espera -= dt
		if _espera > 0.0 or not ResourceLoader.exists(PASTA + faixa + ".ogg"): return
		var s: AudioStreamOggVorbis = load(PASTA + faixa + ".ogg")
		s.loop = true
		_toca.stream = s
		_toca.volume_db = -50.0
		_volta = 0
		_pos = 0.0
		_toca.play()
	var p := _toca.get_playback_position()
	if p < _pos - 1.0: _volta += 1
	_pos = p
	var falta: float = _toca.stream.get_length() * VOLTAS - (_volta * _toca.stream.get_length() + p)
	var alvo := 0.0 if quieto else clampf(falta / 5.0, 0.0, 1.0)
	_nivel = move_toward(_nivel, alvo, dt * (1.6 if alvo < _nivel else 0.55))
	_toca.volume_db = linear_to_db(maxf(0.003, _nivel * _nivel))
	if _nivel <= 0.0 and (quieto or falta < 0.4):
		_toca.stop()
		_espera = 1.5 if quieto else randf_range(DESCANSO[0], DESCANSO[1])


func _exit_tree() -> void:
	if eu == self: eu = null
