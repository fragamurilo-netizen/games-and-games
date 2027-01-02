class_name PortraitTraits
extends RefCounted
## Sombra e marcas do rosto do atleta real no retrato 2D (4.63): a sobrancelha, o sulco, a maçã do rosto e a cor que a pele
## dos doadores não tem. `feicoes2d.bin` guarda só números, os pesos de cada atleta numa soma de desenhos médios, medidos
## contra as fotos oficiais com tools/modelagem/semelhanca/retrato2d. Nenhuma foto entra no jogo. Some na edição da loja.

const FILE := "res://data/world/feicoes2d.bin"
const W := 80
const H := 96
const CW := 20
const CH := 24
## O desenho cobre este pedaço do molde do rosto (x, y, largura, altura).
const AREA := Vector4(0.25, 0.20, 0.50, 0.60)
## Alcance do logaritmo guardado na textura: 0,5 não muda nada.
const REACH := 1.0

static var _lock := Mutex.new()
static var _ids := {}
static var _all := PackedByteArray()
static var _kl := 0
static var _kc := 0
static var _loaded := false
## Os desenhos de luz médios, quatro pontos em cada `Vector4`: somar assim leva um décimo do tempo.
static var _lights: Array[PackedVector4Array] = []


static func _open() -> void:
	_lock.lock()
	if not _loaded:
		var b := FileAccess.get_file_as_bytes(FILE) if FileAccess.file_exists(FILE) else PackedByteArray()
		if b.size() > 16 and b.slice(0, 4).get_string_from_ascii() == "CPF1":
			var head := b.decode_s32(4)
			var info: Dictionary = JSON.parse_string(b.slice(16, 16 + head).get_string_from_utf8())
			_kl = int(info.kl)
			_kc = int(info.kc)
			_all = b.slice(16 + head).decompress(b.decode_s32(8), FileAccess.COMPRESSION_DEFLATE)
			for name: String in info.nomes:
				_ids[name] = _ids.size()
			var n := W * H
			var base := (n + CW * CH * 2 + _kl + _kc) * 4
			for c in _kl:
				var four := PackedVector4Array()
				four.resize(n / 4)
				for i in n / 4:
					var at := base + c * n + i * 4
					four[i] = Vector4(_all.decode_s8(at), _all.decode_s8(at + 1), _all.decode_s8(at + 2), _all.decode_s8(at + 3))
				_lights.append(four)
		_loaded = true
	_lock.unlock()


static func has(slug: String) -> bool:
	_open()
	return _ids.has(slug)


static func _sum(mean_at: int, n: int, unit_at: int, base_at: int, code_at: int, k: int) -> PackedFloat32Array:
	var out := _all.slice(mean_at, mean_at + n * 4).to_float32_array()
	for c in k:
		var w := _all.decode_s8(code_at + c) * _all.decode_float(unit_at + c * 4)
		if absf(w) < 1e-6:
			continue
		var at := base_at + c * n
		for i in n:
			var v := _all[at + i]
			out[i] += (v if v < 128 else v - 256) * w
	return out


## O desenho do atleta pronto para `rosto.gdshader`, ou null. Roda na thread da fila de retratos.
static func image(slug: String) -> Image:
	if not has(slug):
		return null
	var row: int = _ids[slug]
	var n := W * H
	var m := CW * CH * 2
	var unit := (n + m) * 4
	var base := unit + (_kl + _kc) * 4
	var code := base + _kl * n + _kc * m
	var light := _all.slice(0, n * 4).to_vector4_array()
	for c in _kl:
		var w := _all.decode_s8(code + row * _kl + c) * _all.decode_float(unit + c * 4)
		if absf(w) < 1e-6:
			continue
		var four := _lights[c]
		for i in four.size():
			light[i] += four[i] * w
	var bright := light.to_byte_array().to_float32_array()
	var hue := _sum(n * 4, m, unit + _kl * 4, base + _kl * n, code + _ids.size() * _kl + row * _kc, _kc)
	var tint := Image.create_empty(CW, CH, false, Image.FORMAT_RGBF)
	for i in CW * CH:
		tint.set_pixel(i % CW, i / CW, Color(hue[i * 2], -(hue[i * 2] * 0.30 + hue[i * 2 + 1] * 0.11) / 0.59, hue[i * 2 + 1]))
	tint.resize(W, H, Image.INTERPOLATE_BILINEAR)
	var out := tint.get_data().to_vector3_array()
	# 127,5 + valor × 127,5 em 255 avos. O motor corta a fração ao converter: meio ponto a mais arredonda.
	for i in n:
		out[i] = (out[i] + Vector3.ONE * bright[i]) * (0.5 / REACH) + Vector3.ONE * (128.0 / 255.0)
	var img := Image.create_from_data(W, H, false, Image.FORMAT_RGBF, out.to_byte_array())
	img.convert(Image.FORMAT_RGB8)
	img.resize(W * 3, H * 3, Image.INTERPOLATE_CUBIC)
	return img
