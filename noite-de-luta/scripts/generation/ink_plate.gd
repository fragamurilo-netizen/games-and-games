class_name InkPlate
extends RefCounted
## Chapas de tatuagem: gravuras antigas em domínio público (Openclipart, CC0, e a onda do Hokusai) e letras
## de fontes livres, já convertidas em densidade de tinta por `tools/tinta/prepara.py`. Cada nome do `InkArt`
## que tem chapa usa a gravura no lugar do traço calculado, que na pele lia como rabisco de caneta.
## As tatuagens de cada atleta continuam as mesmas da ficha: muda o desenho, não a peça nem o lugar.

const PATH := "res://data/tinta/chapas.bin"
## Peças que dão a volta no braço ou na perna: a chapa cobre os 360 graus.
const WRAP := {"mural": "manga", "muralc": "manga", "polinesio": "polinesio", "waves": "manga_onda", "tide": "manga_onda",
	"tribal": "manga_tribal", "geo": "manga_geo", "mandala": "manga_geo"}
const LETTERS := ["script", "blackletter", "roman"]
## Maior largura e altura de cada lugar, em centímetros de pele.
const BOX := {"delt": Vector2(13.5, 15.0), "sleeve": Vector2(15.0, 21.0), "forearm": Vector2(12.0, 18.0), "thigh": Vector2(17.0, 22.0),
	"calf": Vector2(13.0, 20.0), "clav": Vector2(15.0, 4.6), "chest": Vector2(33.0, 9.0), "pec": Vector2(15.5, 14.5), "sternum": Vector2(12.0, 17.0),
	"belly": Vector2(24.0, 13.0), "flank": Vector2(15.0, 23.0), "back": Vector2(31.0, 34.0), "neck": Vector2(7.5, 6.5)}
## Peito inteiro: asas, águia e painéis fechados vão de ombro a ombro.
const PANEL := Vector2(41.0, 21.0)

static var _lock := Mutex.new()
static var _toc := {}
static var _blob := PackedByteArray()
static var _read := {}


static func _open() -> void:
	if not _toc.is_empty():
		return
	var raw := FileAccess.get_file_as_bytes(PATH)
	if raw.size() < 8 or raw.slice(0, 4).get_string_from_ascii() != "NLT1":
		_toc = {"": []}
		return
	var n := raw.decode_u32(4)
	var toc: Variant = JSON.parse_string(raw.slice(8, 8 + n).get_string_from_utf8())
	_blob = raw.slice(8 + n)
	_toc = toc if toc is Dictionary else {"": []}


## Nome da chapa que serve a esta peça neste lugar; vazio quando só existe o traço calculado.
static func plate_of(piece: Dictionary) -> String:
	_lock.lock()
	_open()
	_lock.unlock()
	var m := String(piece.get("m", ""))
	var zone := String(piece.get("z", ""))
	if m in ["mural", "muralc"] and zone in ["chest", "belly", "back"]:
		m = "pano"
	elif WRAP.has(m) and wraps(piece):
		m = String(WRAP[m])
	elif m in ["mural", "muralc"]:
		m = "lion"
	return m if _toc.has(m) else ""


static func wraps(piece: Dictionary) -> bool:
	return String(piece.get("z", "")) in ["sleeve", "forearm", "thigh", "calf"] and WRAP.has(String(piece.get("m", "")))


## A chapa como imagem RGBA: a transparência é a densidade da tinta.
static func image(name: String, seed_value: int) -> Image:
	var list: Array = _toc.get(name, [])
	if list.is_empty():
		return null
	var row: Array = list[posmod(hash([seed_value, name, "chapa"]), list.size())]
	var key := int(row[0])
	_lock.lock()
	var out: Image = _read.get(key)
	if out == null:
		out = Image.new()
		if out.load_webp_from_buffer(_blob.slice(key, key + int(row[1]))) != OK:
			out = null
		else:
			if out.get_format() != Image.FORMAT_RGBA8:
				out.convert(Image.FORMAT_RGBA8)
			if _read.size() > 14:
				_read.clear()
			_read[key] = out
	_lock.unlock()
	return out


## Centímetros que a peça ocupa na pele, sem deformar a gravura.
static func size_cm(piece: Dictionary, art: Image) -> Vector2:
	var zone := String(piece.get("z", ""))
	var name := plate_of(piece)
	var box: Vector2 = BOX.get(zone, Vector2(13.0, 13.0))
	if zone == "chest" and String(piece.get("m", "")) not in LETTERS:
		box = PANEL
	var k := minf(box.x / art.get_width(), box.y / art.get_height())
	return Vector2(art.get_width(), art.get_height()) * k * clampf(float(piece.get("scale", 1.0)), 0.55, 1.2) if name != "" else box


## Grava a peça numa faixa de pele aberta. `at` e `size` em pixels da faixa. `mirror`: a faixa está espelhada;
## `vary`: o bicho olha para o outro lado (letra nunca vira).
static func press(strip: Image, piece: Dictionary, at: Vector2, size: Vector2, mirror: bool, vary: bool, dark: float) -> void:
	var name := plate_of(piece)
	var art := image(name, int(piece.get("sd", 1)))
	if art == null or size.x < 2.0 or size.y < 2.0:
		return
	var stamp := art.duplicate() as Image
	if mirror != (vary and name not in LETTERS):
		stamp.flip_x()
	stamp.resize(maxi(2, roundi(size.x)), maxi(2, roundi(size.y)), Image.INTERPOLATE_LANCZOS if size.x < art.get_width() else Image.INTERPOLATE_CUBIC)
	var turn := float(piece.get("angle", 0.0))
	if absf(turn) > 0.01 and not wraps(piece):
		stamp = _turned(stamp, turn)
	# Tinta velha e pele escura mostram menos contraste: a gravura inteira clareia por igual.
	var fade := clampf(float(piece.get("fade", 0.2)), 0.0, 1.0)
	_tint(stamp, 1.0 - (0.97 - 0.36 * fade) * (1.0 - 0.10 * dark), int(piece.get("tone", 0)))
	var from := Vector2i((at - Vector2(stamp.get_size()) * 0.5).round())
	var whole := Rect2i(Vector2i.ZERO, stamp.get_size())
	for shift: int in [-1, 0, 1]:
		strip.blend_rect(stamp, whole, from + Vector2i(shift * strip.get_width(), 0))


## Cor da tinta na chapa branca. Preto e cinza só mudam de força; as cores do editor pintam o traço.
static func _tint(stamp: Image, ghost: float, tone: int) -> void:
	if tone <= 1 or tone > INKS.size() + 1:
		stamp.adjust_bcs(clampf(ghost, 0.004, 1.0), 1.0, 1.0)
		return
	var ink: Color = (INKS[tone - 2] as Color).lerp(Color.WHITE, ghost * 0.6)
	var data := stamp.get_data()
	var c := PackedByteArray([roundi(ink.r * 255.0), roundi(ink.g * 255.0), roundi(ink.b * 255.0)])
	for i in range(0, data.size(), 4):
		data[i] = c[0]
		data[i + 1] = c[1]
		data[i + 2] = c[2]
	stamp.set_data(stamp.get_width(), stamp.get_height(), false, Image.FORMAT_RGBA8, data)


const INKS := [Color(0.62, 0.12, 0.13), Color(0.12, 0.40, 0.30), Color(0.72, 0.46, 0.14), Color(0.14, 0.24, 0.52), Color(0.38, 0.17, 0.48), Color(0.36, 0.42, 0.48)]


static func _turned(src: Image, angle: float) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var back := Transform2D(-angle, Vector2.ZERO)
	var mid := Vector2(w, h) * 0.5
	for y in h:
		for x in w:
			var p := back * (Vector2(x + 0.5, y + 0.5) - mid) + mid
			if p.x >= 0.0 and p.y >= 0.0 and p.x < w and p.y < h:
				out.set_pixel(x, y, src.get_pixel(int(p.x), int(p.y)))
	return out
