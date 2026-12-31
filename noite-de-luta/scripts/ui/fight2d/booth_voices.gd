extends RefCounted
## Banco das falas gravadas da cabine (assets/audio/voz/cabine). Um arquivo por idioma com os trechos em MP3
## emendados e uma ficha com o começo e o tamanho de cada um. Só o trecho pedido sai do disco.
## Como as vozes são feitas: tools/audio/locucao/LEIAME.md.
const DIR := "res://assets/audio/voz/cabine/"
const SPOKEN := ["pt", "en", "es"]

var lines := {}
var _names := {}
var _file: FileAccess
var _real: FileAccess
var _real_names := {}
var _cache := {}


## O idioma da cabine: o do jogo quando há voz gravada, senão inglês.
static func language() -> String:
	var code := I18n.lang.left(2).to_lower()
	return code if code in SPOKEN else "en"


func open(code: String) -> bool:
	var doc := _doc(DIR + code + ".json")
	_file = FileAccess.open(DIR + code + ".bin", FileAccess.READ)
	if doc.is_empty() or _file == null:
		return false
	lines = doc.falas
	_names = doc.nomes
	# Sobrenomes do Mundo real: ficam num arquivo à parte, que a edição da loja não leva.
	var real := _doc(DIR + "reais_" + code + ".json")
	if not real.is_empty():
		_real = FileAccess.open(DIR + "reais_" + code + ".bin", FileAccess.READ)
		_real_names = real.nomes if _real != null else {}
	return true


static func _doc(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return got if got is Dictionary else {}


## O sobrenome como a gravação o guarda: sem acento, espaço nem apóstrofo.
static func key_of(name: String) -> String:
	var out := ""
	const FROM := "áàâãäåāăąćčçďđèéêëēėęěğģìíîïīıķłľļñńňņòóôõöøōőřŕśšşșťţțùúûüūůűųýÿžźżß"
	const TO := "aaaaaaaaacccddeeeeeeeeggiiiiiiklllnnnnooooooooorrsssstttuuuuuuuuyyzzzs"
	for letter in name.to_lower():
		var at := FROM.find(letter)
		var plain := TO[at] if at >= 0 else letter
		if (plain >= "a" and plain <= "z") or (plain >= "0" and plain <= "9"):
			out += plain
		if letter == "ß":
			out += "s"
	return out


func has_name(name: String) -> bool:
	var key := key_of(name)
	return _names.has(key) or _real_names.has(key)


func name_clip(name: String) -> AudioStreamMP3:
	var key := key_of(name)
	if _names.has(key):
		return _read(_file, _names[key], "n" + key)
	return _read(_real, _real_names[key], "r" + key) if _real_names.has(key) else null


func clip(at: Array) -> AudioStreamMP3:
	return _read(_file, at, str(int(at[0])))


func _read(from: FileAccess, at: Array, key: String) -> AudioStreamMP3:
	if _cache.has(key):
		return _cache[key]
	if from == null:
		return null
	from.seek(int(at[0]))
	var out := AudioStreamMP3.new()
	out.data = from.get_buffer(int(at[1]))
	if _cache.size() > 48:
		_cache.clear()
	_cache[key] = out
	return out
