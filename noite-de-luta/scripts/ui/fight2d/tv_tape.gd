extends RefCounted
## As cenas da transmissão gravadas com gente de verdade (4.63, `tools/captura/cenas_tv.py`): comemoração, entrevista,
## córner no banco, árbitro, passarela. Mesmo formato da captura da luta, num arquivo à parte, lido só quando a
## primeira cena precisa dele.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const PATH := "res://data/corpo3d/cenas_tv.bin"
## Os 20 vetores da captura da luta e mais quatro: onde está cada mão e para onde ela aponta.
enum { R_HAND = 20, R_POINT, L_HAND, L_POINT, COUNT }
const AT := [0, 3, 6, 9, 12, 15, 18, 21, 27, 30, 39, 42, 48, 51, 54, 57, 60, 63, 66, 69, 24, 33, 36, 45]

static var _raw := PackedByteArray()
static var _from := 0
static var _wide := 73
static var _scale := 1.0
static var _clips := {}


static func ready() -> bool:
	if not _clips.is_empty():
		return true
	if not FileAccess.file_exists(PATH):
		return false
	var data := FileAccess.get_file_as_bytes(PATH).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NLM1":
		return false
	var size := data.decode_u32(4)
	var info: Dictionary = JSON.parse_string(data.slice(8, 8 + size).get_string_from_utf8())
	_from = 8 + size
	_from += (4 - _from % 4) % 4
	_wide = int(info.campos)
	_scale = 1.0 / float(info.escala)
	_raw = data
	_clips = info.clipes
	return true


static func has(name: String) -> bool:
	return ready() and _clips.has(name)


## Aquecimento, boxe de sombra e espera moram no banco da luta (`cenas.py`): mesmas direções, sem o lugar das mãos.
static func _older(name: String) -> Dictionary:
	return {} if has(name) else Capture.clip(name)


static func length(name: String) -> float:
	var old := _older(name)
	if not old.is_empty():
		return float(int(old.n) - 1) / float(old.get("fps", 60))
	if not has(name):
		return 0.0
	var c: Dictionary = _clips[name][0]
	return float(int(c.n) - 1) / float(c.get("fps", 60))


static func loops(name: String) -> bool:
	return not _older(name).is_empty() or has(name) and (int(_clips[name][0].get("volta", 0)) > 0 or _clips[name][0].has("stride"))


## Os vetores da pose aos `t` segundos. O que não fecha em ciclo para no último quadro.
static func read(name: String, t: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var old := _older(name)
	if not old.is_empty():
		out = Capture.read(old, t * float(old.get("fps", 60)), true, 20)
		out.resize(COUNT)
		return out
	if not has(name):
		return out
	var c: Dictionary = _clips[name][0]
	var n := int(c.n)
	t *= float(c.get("fps", 60))
	var a := 0
	var b := 0
	if loops(name):
		t = fposmod(t, float(n))
		a = mini(int(t), n - 1)
		b = (a + 1) % n
	else:
		t = clampf(t, 0.0, float(n - 1))
		a = int(t)
		b = mini(a + 1, n - 1)
	var k := t - a
	var pa := _from + (int(c.at) + a) * _wide * 2
	var pb := _from + (int(c.at) + b) * _wide * 2
	out.resize(COUNT)
	for i in COUNT:
		var o: int = AT[i] * 2
		var va := Vector3(_raw.decode_s16(pa + o), _raw.decode_s16(pa + o + 2), _raw.decode_s16(pa + o + 4))
		var vb := Vector3(_raw.decode_s16(pb + o), _raw.decode_s16(pb + o + 2), _raw.decode_s16(pb + o + 4))
		out[i] = va.lerp(vb, k) * _scale
	return out


## Passada: segundos do ciclo em que o corpo já andou `way` pernas.
static func stride(name: String) -> float:
	return float(_clips[name][0].get("stride", 0.0)) if has(name) else 0.0


## O outro lado do corpo: quem é canhoto comemora com a outra mão, e a corrida vira para o outro lado.
static func mirror(f: PackedVector3Array) -> PackedVector3Array:
	if f.size() != COUNT:
		return f
	var out := f.duplicate()
	for pair: Array in [[Capture.R_UP, Capture.L_UP, 2], [Capture.R_THIGH, Capture.L_THIGH, 4], [R_HAND, L_HAND, 2]]:
		for i in int(pair[2]):
			out[int(pair[0]) + i] = f[int(pair[1]) + i]
			out[int(pair[1]) + i] = f[int(pair[0]) + i]
	for i in COUNT:
		out[i].z = -out[i].z
	return out


## De uma pose para outra: as direções giram, os lugares andam.
static func mix(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.0 or b.size() != COUNT:
		return a
	if w >= 1.0 or a.size() != COUNT:
		return b
	var out := a.duplicate()
	for i in COUNT:
		if i in [Capture.HIP, Capture.R_ANKLE, Capture.L_ANKLE, R_HAND, L_HAND]:
			out[i] = a[i].lerp(b[i], w)
		else:
			var v := a[i].lerp(b[i], w)
			out[i] = v.normalized() if v.length() > 0.05 else b[i]
	return out
