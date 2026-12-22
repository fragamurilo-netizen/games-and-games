class_name FaceMould
extends RefCounted
## Molde do rosto (3.82): o quanto cada ponto do rosto desenhado anda para ficar onde a foto do
## atleta mostra. Os números saem de tools/modelagem/molde.py, com os 478 pontos do MediaPipe na
## foto e no retrato do próprio jogo. Nenhuma foto entra no jogo, só os deslocamentos.
## O PortraitView soma o molde à projeção da cabeça, então pele, olhos, barba e cabelo andam juntos.
## No visual, a chave é `molde` com o nome do atleta no jeito do site ("alex-pereira").

const DATA := "res://data/world/moldes_rosto.bin"
const STEP := 0.005
## Nós da grade no espaço do rosto. Iguais aos de molde.py.
const KU := [-1.7, -1.3, -1.05, -0.9, -0.75, -0.6, -0.45, -0.3, -0.15, 0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.3, 1.7]
const KV := [-1.8, -1.45, -1.15, -0.95, -0.75, -0.55, -0.4, -0.28, -0.18, -0.08, 0.02, 0.12, 0.24, 0.36, 0.46, 0.56, 0.66, 0.78,
	0.9, 1.02, 1.2, 1.7]

static var _at: Dictionary = {}
static var _bytes := PackedByteArray()
static var _loaded := false
static var _lock := Mutex.new()


static func _load() -> void:
	_lock.lock()
	if not _loaded:
		var b := FileAccess.get_file_as_bytes(DATA)
		if b.size() > 8 and b.slice(0, 4).get_string_from_ascii() == "CPM1":
			var size := b.decode_u32(4)
			var names: Variant = JSON.parse_string(b.slice(8, 8 + size).get_string_from_utf8())
			var cells := KU.size() * KV.size() * 2
			if names is Array and b.size() == 8 + size + (names as Array).size() * cells:
				for i in (names as Array).size():
					_at[String(names[i])] = 8 + size + i * cells
				_bytes = b
		_loaded = true
	_lock.unlock()


static func has(key: String) -> bool:
	if not _loaded:
		_load()
	return _at.has(key)


static func count() -> int:
	if not _loaded:
		_load()
	return _at.size()


## Deslocamento do ponto (u, v), nas mesmas unidades.
static func shift(key: String, u: float, v: float) -> Vector2:
	if not has(key):
		return Vector2.ZERO
	var i := _cell(KU, u)
	var j := _cell(KV, v)
	var x := clampf((u - float(KU[i])) / (float(KU[i + 1]) - float(KU[i])), 0.0, 1.0)
	var y := clampf((v - float(KV[j])) / (float(KV[j + 1]) - float(KV[j])), 0.0, 1.0)
	var at := int(_at[key])
	return _node(at, i, j).lerp(_node(at, i + 1, j), x).lerp(_node(at, i, j + 1).lerp(_node(at, i + 1, j + 1), x), y)


static func _cell(knots: Array, value: float) -> int:
	for i in range(1, knots.size() - 1):
		if value < float(knots[i]):
			return i - 1
	return knots.size() - 2


static func _node(at: int, i: int, j: int) -> Vector2:
	var p := at + (j * KU.size() + i) * 2
	return Vector2(_bytes.decode_s8(p), _bytes.decode_s8(p + 1)) * STEP
