extends RefCounted
## Um arquivo de golpes gravados de corpo inteiro ("NLM1"): cabeçalho em JSON com os trechos de cada família e, por quadro, 73
## inteiros de 16 bits. Quem escreve são as ferramentas de tools/captura/ (carate.py e boxe.py); quem lê são as camadas de
## golpe da luta 3D (`strike_flow_3d.gd` e `punch_flow_3d.gd`).

const FIELDS := 73
## Uma pose inteira: 24 vetores. Cada braço e cada perna ocupa quatro lugares seguidos (raiz, osso de cima, osso de baixo e
## ponta). Direções de osso num eixo parado, com x para o alvo, y para cima e z para a direita.
enum {BASE, PEL_F, PEL_U, CHE_F, CHE_U, SKU_F, SKU_U, LINE, ARM_R, ARM_L = 12, LEG_R = 16, LEG_L = 20, SIZE = 24}
## Destes, os que são lugar e não direção.
const PLACES: Array[int] = [BASE, ARM_R, ARM_L, LEG_R + 3, LEG_L + 3]

var _path := ""
var _raw := PackedByteArray()
var _from := 0
var _scale := 1.0 / 8192.0
var _clips := {}
var _lock := Mutex.new()


func _init(path: String) -> void:
	_path = path


## Abre o arquivo uma vez. Pode ser chamado de uma thread enquanto a luta carrega.
func ready() -> bool:
	if not _clips.is_empty():
		return true
	_lock.lock()
	if _clips.is_empty() and FileAccess.file_exists(_path):
		var all := FileAccess.get_file_as_bytes(_path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if all.size() > 8 and all.slice(0, 4).get_string_from_ascii() == "NLM1":
			var size := all.decode_u32(4)
			var info: Variant = JSON.parse_string(all.slice(8, 8 + size).get_string_from_utf8())
			if info is Dictionary:
				_from = 8 + size + posmod(-(8 + size), 4)
				_scale = 1.0 / float(info.escala)
				_raw = all
				_clips = info.clipes
	_lock.unlock()
	return not _clips.is_empty()


func takes(name: String) -> Array:
	return _clips[name] if ready() and _clips.has(name) else []


func at(c: Dictionary, frame: int, field: int) -> Vector3:
	var o := _from + ((int(c.at) + clampi(frame, 0, int(c.n) - 1)) * FIELDS + field) * 2
	return Vector3(_raw.decode_s16(o), _raw.decode_s16(o + 2), _raw.decode_s16(o + 4)) * _scale


## O trecho inteiro já em vetores. O primeiro uso paga a conta; os outros quadros do golpe só misturam dois vizinhos.
func _poses(c: Dictionary) -> PackedVector3Array:
	if not c.has("poses"):
		var out := PackedVector3Array()
		var n := int(c.n)
		out.resize(n * SIZE)
		var o := _from + int(c.at) * FIELDS * 2
		for f in n:
			for v in SIZE:
				var b := o + (f * FIELDS + v * 3) * 2
				out[f * SIZE + v] = Vector3(_raw.decode_s16(b), _raw.decode_s16(b + 2), _raw.decode_s16(b + 4)) * _scale
		c["poses"] = out
	return c.poses


## A pose no quadro `t`, com fração. `flip` troca direita e esquerda.
func sample(c: Dictionary, t: float, flip: bool) -> PackedVector3Array:
	var all := _poses(c)
	var last := int(c.n) - 1
	var f := floori(t)
	var a := clampi(f, 0, last) * SIZE
	var b := clampi(f + 1, 0, last) * SIZE
	var k := t - f
	var out := PackedVector3Array()
	out.resize(SIZE)
	for n in SIZE:
		out[n] = all[a + n].lerp(all[b + n], k)
	return mirrored(out) if flip else out


static func mirrored(p: PackedVector3Array) -> PackedVector3Array:
	var out := p.duplicate()
	for n in 4:
		out[ARM_R + n] = p[ARM_L + n]
		out[ARM_L + n] = p[ARM_R + n]
		out[LEG_R + n] = p[LEG_L + n]
		out[LEG_L + n] = p[LEG_R + n]
	for n in SIZE:
		out[n].z = -out[n].z
	return out


static func mixed(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.001:
		return a
	if w >= 0.999:
		return b
	var out := PackedVector3Array()
	out.resize(SIZE)
	for n in SIZE:
		out[n] = a[n].lerp(b[n], w)
		if n not in PLACES:
			out[n] = out[n].normalized()
	return out
