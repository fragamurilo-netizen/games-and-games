extends RefCounted
## O locutor ficcional da arena, em inglês em todos os idiomas, como nos eventos de verdade. Um por palco.
## As falas vêm em trechos (`assets/audio/voz/arena`) que se emendam: a chamada, o cartel, o nome, as notas dos juízes.
## No computador entram também o cartel e os nomes (`pc/audio/locutor`, `pc/audio/reais_locutor`); sem eles a frase fica
## completa do mesmo jeito. Só o relógio da apresentação decide a boca, inclusive no mudo.
## Como a voz é feita: tools/audio/locucao/LEIAME.md.
const Names := preload("res://scripts/ui/fight2d/booth_voices.gd")
const BANK := "res://assets/audio/voz/arena/arena"
const EXTRA := ["audio/locutor", "audio/reais_locutor"]
## As chamadas curtas de sempre e a energia de cada uma, em janelas de 40 ms medidas no sinal seco.
const SHORT := ["tres", "cinco", "titulo", "noite", "ouvir", "barulho", "azul", "vermelho", "unanime", "defesa"]
const CALLS := ["noite", "ouvir", "barulho"]
## O respiro entre dois trechos.
const GAP := 0.16
## chave -> [arquivo, começo, tamanho, segundos de fala, desenho da boca]. Vem antes de LEVEL, que já lê o banco.
static var _lines := {}
static var _more := false
static var LEVEL := _short()

var _voice: AudioStreamPlayer
var _players: Array[AudioStreamPlayer] = []
var _turn := 0
var _curve := ""
var _start := 0.0
## O que ainda vai sair: [instante, chave].
var _next: Array = []
var _until := 0.0
## A cabine da transmissão, quando a tela tem uma. O locutor da arena tem a preferência.
var booth: Node


static func _short() -> Dictionary:
	_open(BANK)
	var out := {}
	for key: String in SHORT:
		if _lines.has(key):
			out[key] = String(_lines[key][4])
	return out


static func _open(path: String) -> void:
	if not FileAccess.file_exists(path + ".json") or not FileAccess.file_exists(path + ".bin"):
		return
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	if doc is Dictionary:
		for key: String in doc:
			if not _lines.has(key):
				var e: Array = doc[key]
				_lines[key] = [path + ".bin", int(e[0]), int(e[1]), float(e[2]), String(e[3])]


static func has(key: String) -> bool:
	if not _more:
		_more = true
		for path: String in EXTRA:
			if PcAssets.has(path + ".bin"):
				_open(PcAssets.ROOT + path)
	return _lines.has(key)


## Segundos de fala do trecho, sem a cauda da arena. 0 quando ele não está gravado.
static func seconds(key: String) -> float:
	return float(_lines[key][3]) if has(key) else 0.0


## Segundos de uma frase inteira, com os respiros.
static func length(keys: Array, gap := GAP) -> float:
	var sum := 0.0
	for key: String in keys:
		sum += seconds(key) + gap
	return maxf(0.0, sum - gap)


## Os trechos do nome que existem na gravação. Sem o sobrenome o nome não é chamado.
static func name_of(first: String, last: String) -> Array:
	var family := "s" + Names.key_of(last)
	if last == "" or not has(family):
		# Sobrenome duplo: o público conhece o atleta pelo último.
		family = "s" + Names.key_of(last.get_slice(" ", last.get_slice_count(" ") - 1))
		if last == "" or not has(family):
			return []
	var own := "p" + Names.key_of(first)
	if first != "" and not has(own):
		own = "p" + Names.key_of(first.get_slice(" ", 0))
	return [own, family] if first != "" and has(own) else [family]


static func unanimous(cards: Array, winner: int) -> bool:
	if winner not in [0, 1] or cards.size() != 3:
		return false
	for vote: Array in cards:
		if vote.size() != 3 or int(vote[1 + winner]) <= int(vote[2 - winner]):
			return false
	return true


func speak(stage: FightStage2D, key: String) -> void:
	recite(stage, [key])


## Diz os trechos em sequência. O que não está gravado é pulado. Devolve os segundos da frase (0: não vai falar).
func recite(stage: FightStage2D, keys: Array, gap := GAP) -> float:
	stop()
	var at := stage._rt
	if stage.time_scale > 1.41 or stage.in_replay() or stage.archive_clip:
		return 0.0
	for key: String in keys:
		if has(key):
			_next.append([at, key])
			at += seconds(key) + gap
	if _next.is_empty():
		return 0.0
	_until = at - gap
	if is_instance_valid(booth):
		booth.hush()
	run(stage)
	return _until - stage._rt


## Solta o próximo trecho na hora dele. O palco chama a cada quadro.
func run(stage: FightStage2D) -> void:
	while not _next.is_empty() and stage._rt >= float(_next[0][0]) - 0.001:
		var item: Array = _next.pop_front()
		_play(stage, String(item[1]))


func _play(stage: FightStage2D, key: String) -> void:
	var line: Array = _lines[key]
	_curve = line[4]
	_start = stage._rt
	if not stage._audible() or not AppSettings.sound:
		return
	if _players.is_empty():
		# A cauda de um trecho continua por baixo do seguinte, como o som de um ginásio.
		for i in 3:
			var one := AudioStreamPlayer.new()
			one.bus = &"SFX"
			one.volume_db = -3.0
			stage.add_child(one)
			_players.append(one)
	_turn = (_turn + 1) % _players.size()
	_voice = _players[_turn]
	var file := FileAccess.open(line[0], FileAccess.READ)
	if file == null:
		return
	file.seek(line[1])
	var clip := AudioStreamMP3.new()
	clip.data = file.get_buffer(line[2])
	_voice.stream = clip
	_voice.play()


## Ainda tem frase no ar ou para sair.
func talking(at: float) -> bool:
	return _curve != "" and at < _until


func jaw(at: float) -> float:
	var frame := maxf(0.0, at - _start) * 25.0
	var i := floori(frame)
	if i + 1 >= _curve.length():
		return 0.0
	return lerpf(_curve[i].hex_to_int(), _curve[i+1].hex_to_int(), frame - i) / 15.0


func pause(on: bool) -> void:
	for one in _players:
		if is_instance_valid(one):
			one.stream_paused = on


func stop() -> void:
	_curve = ""
	_next.clear()
	for one in _players:
		if is_instance_valid(one):
			one.stop()
