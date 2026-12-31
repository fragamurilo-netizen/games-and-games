extends RefCounted
## Chamadas de arena em inglês para o locutor ficcional. Um canal por palco.
## Só o relógio da apresentação decide a abertura da boca, inclusive no mudo.
## Pico fonético medido no sinal seco em janelas de 40 ms, antes da reverberação.
const LEVEL := {
	"tres": "0000359a976becdefffeeeda7332100",
	"cinco": "007dfeeffb34adeeddeeeecb9853221101",
	"titulo": "006acdffffeea7a82025bbbb711588877532110",
	"noite": "01578931230005dfeeee940027cefffedddcba999aabb93000",
	"ouvir": "0167deef6000248accb9addedddddcddeeededffffedeb8764100",
	"barulho": "0138efca6013448aa5447befffedeeedcdecbbb853101110",
	"azul": "004578766769f91026799aaa7225bbdeebaeffffeddccabb9510",
	"vermelho": "0025688886346bcc99bbfffff81101488bde94acdcaaa877641000",
	"unanime": "00abddcda9989bba787efefe8eb6ff93129c7445acc957dfca2210",
	"defesa": "003679aaa34323331005bddfffaaaa864216d8102456fff9116778ba9987651100",
}
const CALLS := ["noite", "ouvir", "barulho"]

var _voice: AudioStreamPlayer
var _curve := ""
var _start := 0.0
## A cabine da transmissão, quando a tela tem uma. O locutor da arena tem a preferência.
var booth: Node


static func unanimous(cards: Array, winner: int) -> bool:
	if winner not in [0, 1] or cards.size() != 3:
		return false
	for vote: Array in cards:
		if vote.size() != 3 or int(vote[1 + winner]) <= int(vote[2 - winner]):
			return false
	return true


func speak(stage: FightStage2D, key: String) -> void:
	stop()
	if not LEVEL.has(key) or stage.time_scale > 1.41 or stage.in_replay() or stage.archive_clip:
		return
	if is_instance_valid(booth):
		booth.hush()
	_curve = LEVEL[key]
	_start = stage._rt
	if not stage._audible() or not AppSettings.sound:
		return
	if not is_instance_valid(_voice):
		_voice = AudioStreamPlayer.new()
		_voice.bus = &"SFX"
		_voice.volume_db = -3.8
		stage.add_child(_voice)
	_voice.stream = load("res://assets/audio/voz/%s.ogg" % key)
	_voice.play()


func jaw(at: float) -> float:
	var frame := maxf(0.0, at - _start) * 25.0
	var i := floori(frame)
	if i + 1 >= _curve.length():
		return 0.0
	return lerpf(_curve[i].hex_to_int(), _curve[i+1].hex_to_int(), frame - i) / 15.0


func pause(on: bool) -> void:
	if is_instance_valid(_voice):
		_voice.stream_paused = on


func stop() -> void:
	_curve = ""
	if is_instance_valid(_voice):
		_voice.stop()
