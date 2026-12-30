class_name HumanData
extends RefCounted
## Malha humana da luta 3D: vértices de base, pesos nos ossos e formas de ajuste, assados por
## `tools/corpo3d/assar_corpo.py` em `data/corpo3d/humano.bin`. Carrega uma vez e fica em memória.
## Eixos: +X à frente, +Y para cima, +Z o lado direito do atleta. Unidade do arquivo: decímetro.

const PATH := "res://data/corpo3d/humano.bin"

static var _one: HumanData
static var _lock := Mutex.new()

var info: Dictionary
var pos: PackedVector3Array
var rpos: PackedInt32Array
var uv: PackedVector2Array
var bones: PackedInt32Array
var weights: PackedFloat32Array
var cloth: PackedVector4Array
var tris := {}
var joints: PackedVector3Array
var joint_id := {}
var bone_id := {}
var _blob: PackedByteArray
var _delta := {}


static func get_one() -> HumanData:
	_lock.lock()
	if _one == null:
		var d := HumanData.new()
		if d._load():
			_one = d
	_lock.unlock()
	return _one


func _load() -> bool:
	var packed := FileAccess.get_file_as_bytes(PATH)
	if packed.is_empty():
		push_error("Malha humana ausente: " + PATH)
		return false
	var raw := packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if raw.size() < 8 or raw.slice(0, 4).get_string_from_ascii() != "NLH1":
		push_error("Malha humana ilegível")
		return false
	var n := raw.decode_u32(4)
	info = JSON.parse_string(raw.slice(8, 8 + n).get_string_from_utf8())
	_blob = raw.slice((8 + n + 3) & ~3)
	pos = _v3("pos")
	rpos = _i32("rpos")
	uv = _bytes("uv").to_vector2_array()
	bones = _i32("bones")
	weights = _bytes("weights").to_float32_array()
	cloth = _bytes("cloth").to_vector4_array()
	joints = _v3("joints")
	for k: String in info.parts:
		tris[k] = _i32("tri_" + k)
	for i in (info.joints as Array).size():
		joint_id[info.joints[i]] = i
	for i in (info.bones as Array).size():
		bone_id[info.bones[i]] = i
	return true


func _bytes(key: String) -> PackedByteArray:
	var at: Array = info.toc[key]
	return _blob.slice(int(at[0]), int(at[0]) + int(at[1]))


func _v3(key: String) -> PackedVector3Array:
	return _bytes(key).to_vector3_array()


func _i32(key: String) -> PackedInt32Array:
	return _bytes(key).to_int32_array()


## Alto do top preso à pele: [vértices do pano, triângulos do corpo, ponto dentro do triângulo].
func straps() -> Array:
	_lock.lock()
	if not _delta.has("alca"):
		_delta["alca"] = [_i32("alca.q"), _i32("alca.t"), _v3("alca.b")] if (info.toc as Dictionary).has("alca.q") else []
	var d: Array = _delta["alca"]
	_lock.unlock()
	return d


func has(tag: String) -> bool:
	return (info.toc as Dictionary).has(tag + ".i")


## [índices, deslocamentos, deslocamento das juntas] de uma forma.
func delta(tag: String) -> Array:
	_lock.lock()
	if not _delta.has(tag):
		_delta[tag] = [_i32(tag + ".i"), _v3(tag + ".d"), _v3(tag + ".j")]
	var d: Array = _delta[tag]
	_lock.unlock()
	return d


## Soma a forma `tag` com o peso `k` nos vértices e nas juntas.
func apply(p: PackedVector3Array, j: PackedVector3Array, tag: String, k: float) -> void:
	if absf(k) < 0.004 or not has(tag):
		return
	var d := delta(tag)
	var ids: PackedInt32Array = d[0]
	var off: PackedVector3Array = d[1]
	for i in ids.size():
		p[ids[i]] += off[i] * k
	var jo: PackedVector3Array = d[2]
	for i in jo.size():
		j[i] += jo[i] * k


## Forma com sinal: negativo usa o alvo que diminui, positivo o que aumenta.
func morph(p: PackedVector3Array, j: PackedVector3Array, name: String, w: float) -> void:
	apply(p, j, ("+" if w >= 0.0 else "-") + name, absf(w))
