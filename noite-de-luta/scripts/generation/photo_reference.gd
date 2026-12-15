extends RefCounted
## Guias de proporção para uma imagem frontal escolhida no aparelho. Cada ponto
## fica em pixels da imagem, independente do zoom e da orientação da tela.
## Não há identificação, nem estimativa de altura, peso ou atributos esportivos.

const HEAD := ["Têmporas", "Mandíbula", "Topo e queixo", "Pupilas", "Nariz", "Boca"]
const BODY := ["Ombros", "Cintura", "Quadris", "Topo e sola", "Pescoço"]
const COLORS := ["Pele", "Cabelo", "Barba"]
var img: Image
var body: bool
var points: Array[Vector2] = []
var original: Array[Vector2] = []
var sampled := {}
var outline := false
var plain_background := false
var _small: Image


func _init(source: Image, full: bool) -> void:
	img = source
	body = full
	_small = img.duplicate()
	var factor := minf(1.0, 512.0 / maxi(img.get_width(), img.get_height()))
	_small.resize(maxi(1, roundi(img.get_width() * factor)), maxi(1, roundi(img.get_height() * factor)), Image.INTERPOLATE_BILINEAR)
	var bounds := _small.get_used_rect()
	outline = _small.detect_alpha() != Image.ALPHA_NONE and bounds.size.x >= 24 and bounds.size.y >= 44
	if not outline and mini(_small.get_width(), _small.get_height()) >= 60:
		var silhouette := _studio_silhouette(_small)
		if silhouette != null:
			_small = silhouette
			bounds = _small.get_used_rect()
			plain_background = true
			outline = true
	if not outline:
		bounds = Rect2i(Vector2i.ZERO, _small.get_size())
	if body:
		_body(bounds)
	else:
		_face(bounds)
	var scale := Vector2(img.get_size()) / Vector2(_small.get_size())
	for i in points.size():
		points[i] = (points[i] * scale).clamp(Vector2.ZERO, Vector2(img.get_size() - Vector2i.ONE))
	original = points.duplicate()


## Uma foto de estúdio pode ter fundo opaco. Amostra as duas bordas,
## exige concordância e só remove o que estiver conectado ao exterior.
## A máscara fica restrita à miniatura de análise. A foto original é
## a referência para a lupa, a cor e a conferência feita pelo jogador.
static func _studio_silhouette(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var samples: Array[Vector3] = []
	var flat := Vector3.ZERO
	for n in 18:
		var row := int(h * (n + 0.5) / 18)
		for x: int in [1, w - 2]:
			var c := src.get_pixel(x, row)
			samples.append(Vector3(c.r, c.g, c.b))
	var best := 0
	for point in samples:
		var count := 0
		var cluster := Vector3.ZERO
		for other in samples:
			if point.distance_squared_to(other) < 0.012:
				cluster += other
				count += 1
		if count > best:
			best = count
			flat = cluster / count
	if best < 24:
		return null
	var mask: Image = src.duplicate()
	mask.convert(Image.FORMAT_RGBA8)
	var data := mask.get_data()
	flat *= 255.0
	var pending := PackedInt32Array()
	pending.resize(w * h)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var tail := 0
	for row in h:
		for x: int in [0, w - 1]:
			pending[tail] = row * w + x
			seen[row * w + x] = 1
			tail += 1
	var read := 0
	var removed := 0
	var steps := [-1, 1, -w, w]
	while read < tail:
		var index := pending[read]
		read += 1
		var offset := index * 4
		var color := Vector3(data[offset], data[offset + 1], data[offset + 2])
		if color.distance_squared_to(flat) > 1296.0:
			continue
		data[offset + 3] = 0
		removed += 1
		for step: int in steps:
			var k := index + step
			if k < 0 or k >= seen.size() or seen[k] != 0:
				continue
			if (step == 1 and k % w == 0) or (step == -1 and index % w == 0):
				continue
			seen[k] = 1
			pending[tail] = k
			tail += 1
	var amount := float(removed) / float(w * h)
	if amount < 0.13 or amount > 0.94:
		return null
	mask.set_data(w, h, false, Image.FORMAT_RGBA8, data)
	var rect := mask.get_used_rect()
	if rect.size.y < h * 0.44 or rect.size.x < 24 or rect.size.y < 44:
		return null
	var mid := RealPhotos._span(mask, rect, rect.position.y + int(rect.size.y * 0.4))
	if mid.y < 12 or mid.y > w * 0.88 or absf(mid.x - w * 0.5) > w * 0.32:
		return null
	return mask


func reset() -> void:
	points = original.duplicate()
	sampled.clear()


func _pair(x: float, y: float, width: float) -> void:
	points.append(Vector2(x - width * 0.5, y))
	points.append(Vector2(x + width * 0.5, y))


func _vertical(x: float, top: float, bottom: float) -> void:
	points.append(Vector2(x, top))
	points.append(Vector2(x, bottom))


## O trecho contínuo mais largo ignora ruído e, em corpo inteiro, braços afastados.
func _span(rect: Rect2i, y: float, fallback: float) -> Vector2:
	if outline:
		var row := RealPhotos._span(_small, rect, clampi(roundi(y), rect.position.y, rect.end.y - 1))
		if row.y >= 6 and absf(row.x - rect.get_center().x) < rect.size.x * 0.38:
			return Vector2(row)
	return Vector2(rect.get_center().x, fallback)


func _body(rect: Rect2i) -> void:
	var h := float(rect.size.y)
	var cy := float(rect.position.y)
	var center := float(rect.get_center().x)
	for row: Vector2 in [Vector2(0.217, 0.266), Vector2(0.398, 0.183), Vector2(0.506, 0.208)]:
		var y := cy + h * row.x
		var span := _span(rect, y, h * row.y)
		# Braços encostados no corpo entram no contorno da cintura.
		_pair(span.x, y, clampf(span.y, h * row.y * 0.76, h * row.y * 1.20))
	_vertical(center, cy, rect.end.y - 1)
	var throat := _span(rect, cy + h * 0.146, h * 0.084)
	_pair(throat.x, cy + h * 0.146, clampf(throat.y, h * 0.066, h * 0.104))


func _face(rect: Rect2i) -> void:
	var framing := RealPhotos.framing(_small)
	var top := float(rect.position.y) if outline else framing.position.y + framing.size.y * 0.065
	var h := framing.size.y * 0.657
	var width := h * 0.698
	var temple := _span(rect, top + h * 0.50, width)
	width = clampf(temple.y, h * 0.54, h * 0.875)
	var cx := temple.x
	if outline:
		# Localiza a transição para o pescoço antes dos ombros.
		for i in range(80, 124):
			var s := _span(rect, top + h * i / 100.0, width)
			if s.y < width * 0.69:
				h *= (i + 4) / 100.0
				break
	var chin := _span(rect, top + h * 0.82, width * 0.79)
	_pair(cx, top + h * 0.54, width)
	_pair(chin.x, top + h * 0.82, clampf(chin.y, width * 0.62, width * 0.97))
	_vertical(cx, top, top + h)
	var eyes := _eye_row(cx, top, width, h)
	_pair(cx, eyes.y, eyes.x)
	_pair(cx, eyes.y + h * 0.175, width * 0.245)
	_pair(cx, eyes.y + h * 0.272, width * 0.353)
	points.append(Vector2(cx - width * 0.27, eyes.y + h * 0.125))
	points.append(Vector2(cx, top + h * 0.089))
	points.append(Vector2(cx + width * 0.19, top + h * 0.879))


## Sugestão inicial por contraste de dois pontos simétricos e dos pixels vizinhos.
## A busca é restrita à região esperada dos olhos na foto frontal.
func _eye_row(cx: float, top: float, width: float, height: float) -> Vector2:
	var result := Vector2(0.437 * width, top + 0.51 * height)
	var best := 0.055
	var offset := maxi(2, int(width * 0.058))
	if width < 40:
		return result
	for yi in range(46, 59):
		var y := roundi(top + yi * height / 100.0)
		if y < offset or y + offset >= _small.get_height():
			continue
		for xi in range(18, 27):
			var dx := width * xi / 100.0
			var score := 1.0
			for x in [roundi(cx - dx), roundi(cx + dx)]:
				if x < offset or x + offset >= _small.get_width():
					score = 0.0
					break
				var point := _small.get_pixel(x, y)
				var light := (_small.get_pixel(x - offset, y).get_luminance() + _small.get_pixel(x + offset, y).get_luminance() + _small.get_pixel(x, y + offset).get_luminance()) / 3.0
				score = minf(score, (light - point.get_luminance()) * point.a)
			score -= absf(yi - 51) * 0.012 + absf(xi - 22) * 0.009
			if score > best:
				best = score
				result = Vector2(dx * 2, y)
	return result


func _length(index: int) -> float:
	return points[2 * index].distance_to(points[2 * index + 1])


func problem() -> String:
	var upright := 6 if body else 4
	var h := _length(upright / 2)
	if h < 24 or points[upright + 1].y - points[upright].y < h * 0.89:
		return "Alinhe o topo e a base na vertical."
	for i in (BODY.size() if body else HEAD.size()):
		if i * 2 == upright:
			continue
		var delta := points[i * 2 + 1] - points[i * 2]
		if delta.x < maxf(3.0, delta.length() * 0.86):
			return "Confira os pontos de " + String((BODY if body else HEAD)[i]).to_lower() + "."
	var scale := _length(0) / h
	if body:
		if scale < 0.16 or scale > 0.385 or _length(1) > _length(0) * 1.12 or _length(2) > _length(0) * 1.24:
			return "Use uma foto de corpo inteiro, da cabeça aos pés."
		if _mid(0).y >= _mid(1).y or _mid(1).y >= _mid(2).y:
			return "Confira a altura dos ombros, cintura e quadris."
	elif scale < 0.48 or scale > 1.03 or _length(3) / _length(0) < 0.26 or _length(3) / _length(0) > 0.66:
		return "Revise largura, altura do rosto e pupilas."
	elif _mid(3).y >= _mid(4).y or _mid(4).y >= _mid(5).y or _mid(5).y >= points[5].y:
		return "Confira a linha dos olhos, do nariz e da boca."
	return ""


func _mid(i: int) -> Vector2:
	return points[2 * i].lerp(points[2 * i + 1], 0.5)


static func _axis(ratio: float, mid: float, span: float) -> float:
	return clampf((ratio - mid) / span, -1.0, 1.0)


## A referência muda somente eixos que o próprio editor oferece.
func targets() -> Dictionary:
	if problem() != "":
		return {}
	var width := _length(0)
	if body:
		var h := _length(3)
		var trunk := (_mid(2).y - _mid(0).y) / h
		return {
			"shoulders": _axis(width / h, 0.266, 0.052),
			"waist": _axis(_length(1) / h, 0.18, 0.044),
			"hips": _axis(_length(2) / h, 0.204, 0.042),
			"neck_width": _axis(_length(4) / h, 0.083, 0.023),
			"torso": _axis(trunk, 0.293, 0.052),
			"waist_height": _axis((_mid(2).y - _mid(1).y) / h, 0.106, 0.039),
			"lats": _axis((width - _length(1)) / h, 0.083, 0.065),
		}
	var h := _length(2)
	var eyes := _mid(3)
	var nose := _mid(4)
	var chin := points[5]
	var length := _axis((chin.y - eyes.y) / width, 0.697, 0.153)
	return {
		"width": _axis(width / h, 0.70, 0.13),
		"length": length,
		"jaw": _axis(_length(1) / width, 0.785, 0.145),
		"chin": _axis((chin.y - _mid(5).y) / h, 0.209, 0.07),
		"spacing": _axis(_length(3) / width, 0.435, 0.087),
		"nose": _axis(_length(4) / width, 0.243, 0.083),
		"bridge": _axis((nose.y - eyes.y) / h, 0.174, 0.05),
		"mouth": _axis(_length(5) / width, 0.355, 0.09),
	}


## A mediana reduz o peso de um reflexo isolado. A cor só muda por opção do usuário.
func sample(i: int) -> Color:
	var p := Vector2i(points[12 + i])
	var radius := maxi(1, roundi(_length(0) * 0.024))
	var pixels: Array[Color] = []
	for y in range(-2, 3):
		for x in range(-2, 3):
			var pt := p + Vector2i(roundi(x * radius * 0.5), roundi(y * radius * 0.5))
			if Rect2i(Vector2i.ZERO, img.get_size()).has_point(pt):
				var pixel := img.get_pixelv(pt)
				if pixel.a >= 0.72:
					pixels.append(pixel)
	if pixels.size() < 8:
		return Color.TRANSPARENT
	pixels.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return pixels[pixels.size() / 2]


static func _nearest(rgb: Color, colors: Array) -> int:
	var best := INF
	var index := 0
	for i in colors.size():
		var c: Color = colors[i]
		var distance := Vector3(rgb.r, rgb.g, rgb.b).distance_squared_to(Vector3(c.r, c.g, c.b))
		if distance < best:
			best = distance
			index = i
	return index


func propose(f: Fighter, power: float, w: GameWorld = null) -> Dictionary:
	var out := {}
	var dna := VisualIdentity.resolve(f.face_seed, f.look if body else RealPhotos.portrait_look(f, w))
	var values := targets()
	if values.is_empty():
		return out
	for axis: String in values:
		out["an_" + axis] = snappedf(lerpf(float(dna[axis]), float(values[axis]), clampf(power, 0.0, 1.0)), 0.01)
	for i: int in sampled:
		if body or not sampled[i] or i < 0 or i > 2 or (i == 2 and f.is_female()):
			continue
		var color := sample(i)
		if color.a < 0.72:
			continue
		if i == 0:
			var skin: Array = [FaceGen.SKIN_PORCELAIN]
			skin.append_array(FaceGen.SKIN_COLORS)
			out.sk = _nearest(color, skin) - 1
		else:
			out["hc" if i == 1 else "stubble_tone"] = _nearest(color, FaceGen.HAIR_COLORS)
	return out
