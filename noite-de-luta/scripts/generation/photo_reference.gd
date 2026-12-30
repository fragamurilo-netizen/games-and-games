extends RefCounted
## Guias de proporção para uma imagem frontal escolhida no aparelho. Cada ponto
## fica em pixels da imagem, independente do zoom e da orientação da tela.
## Não há identificação, nem estimativa de altura, peso ou atributos esportivos.

const Source := preload("res://scripts/generation/photo_source.gd")
const Calibration := preload("res://scripts/generation/photo_calibration.gd")
const Profile := preload("res://scripts/generation/profile_guides.gd")
var profile := false
const HEAD := ["Têmporas", "Mandíbula", "Topo e queixo", "Pupilas", "Nariz", "Boca",
	"Maçãs", "Olho esquerdo", "Olho direito", "Pálpebras", "Lábios", "Cabelo"]
const BODY := ["Ombros", "Cintura", "Quadris", "Topo e sola", "Pescoço",
	"Tórax", "Antebraço", "Coxa", "Panturrilha", "Tornozelo"]
const COLORS := ["Pele", "Cabelo", "Barba"]
const MAX_PHOTOS := 4
const VERTICAL_HEAD := [2, 9, 10, 11]
const VERTICAL_BODY := [3]
const HEAD_BASE := 6
const BODY_BASE := 5
var img: Image
var body: bool
var points: Array[Vector2] = []
var original: Array[Vector2] = []
var sampled := {}
var outline := false
var plain_background := false
var _small: Image
var measured := {}
var confirmed := {}
var excluded := {}
var thumb: ImageTexture
var lens_score := 0.0
var clarity := 0.0
var exposure := 0.0
var fingerprint: int
## 3.16: os 60 pontos que o próprio jogo achou na foto (pixels da foto), quando achou.
var landmarks := PackedVector2Array()
var auto := {}


func _init(source: Image, full: bool, side := false) -> void:
	profile = side and not full
	img = source
	body = full
	_small = img.duplicate()
	var factor := minf(1.0, 512.0 / maxi(img.get_width(), img.get_height()))
	_small.resize(maxi(1, roundi(img.get_width() * factor)), maxi(1, roundi(img.get_height() * factor)), Image.INTERPOLATE_BILINEAR)
	fingerprint = hash([img.get_size(), _small.get_data()])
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
	if profile:
		points = Profile.guides(bounds)
	elif body:
		_body(bounds)
	else:
		_face(bounds)
		_from_landmarks()
	_read_light()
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
	confirmed.clear()
	excluded.clear()


func vertical(i: int) -> bool:
	return i in (VERTICAL_BODY if body else VERTICAL_HEAD)


func tracked(i: int) -> bool:
	return i < (BODY_BASE if body else HEAD_BASE) or confirmed.has(i) or (measured.has(i) and not excluded.has(i))


func _read_light() -> void:
	var count := 0
	var clipped := 0
	var change := 0.0
	var step := maxi(1, maxi(_small.get_width(), _small.get_height()) / 88)
	for y in range(1, _small.get_height() - 1, step):
		for x in range(1, _small.get_width() - 1, step):
			var p := _small.get_pixel(x, y)
			if p.a < 0.78:
				continue
			var lum := p.get_luminance()
			count += 1
			if lum < 0.028 or lum > 0.975:
				clipped += 1
			change += absf(_small.get_pixel(x - 1, y).get_luminance() - lum) + absf(_small.get_pixel(x, y - 1).get_luminance() - lum)
	exposure = 1.0 - float(clipped) / maxi(1, count)
	clarity = smoothstep(0.002, 0.046, change / maxi(1, count))


func _pair(x: float, y: float, width: float) -> void:
	points.append(Vector2(x - width * 0.5, y))
	points.append(Vector2(x + width * 0.5, y))


func _vertical(x: float, top: float, bottom: float) -> void:
	points.append(Vector2(x, top))
	points.append(Vector2(x, bottom))


## O trecho contínuo mais largo ignora ruído e, em corpo inteiro, braços afastados.
func _span(rect: Rect2i, y: float, fallback: float) -> Vector2:
	if outline:
		# Cinco cortes vizinhos evitam tomar um fio ou a sombra de uma
		# luva como a extremidade do tronco.
		var rows: Array[Vector2i] = []
		for j in range(-2, 3):
			rows.append(RealPhotos._span(_small, rect, clampi(roundi(y) + j, rect.position.y, rect.end.y - 1)))
		rows.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y)
		var row := rows[2]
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
	var chest := _span(rect, cy + h * 0.306, 0.218 * h)
	if outline and chest.y > 0.157 * h and chest.y < 0.25 * h:
		measured[5] = true
	_pair(chest.x, cy + h * 0.306, clampf(chest.y, 0.157 * h, 0.25 * h))
	# Largura de um membro, sem contar o espaço entre as pernas.
	# Só aceita automaticamente o segmento visível em várias linhas.
	for segment: Vector3 in [Vector3(0.433, 0.131, 0.056), Vector3(0.598, 0.062, 0.088),
			Vector3(0.784, 0.076, 0.069), Vector3(0.916, 0.084, 0.043)]:
		var at := Vector2(center - h * segment.y, cy + h * segment.x)
		var section := _member(rect, at, segment.z * h) if outline else Vector2.ZERO
		if segment.x > 0.55 and section.y > h * segment.z * 1.29:
			section = Vector2.ZERO
		if section.y > 0.0:
			measured[points.size() / 2] = true
			_pair(section.x, at.y, section.y)
		else:
			_pair(at.x, at.y, segment.z * h)


func _member(rect: Rect2i, at: Vector2, width: float) -> Vector2:
	var rows: Array[Vector2] = []
	for offset in range(-2, 3):
		var y := clampi(roundi(at.y + offset * width * 0.126), rect.position.y, rect.end.y - 1)
		var start := -1
		var best := Vector2.ZERO
		for x in range(rect.position.x, rect.end.x + 1):
			if x < rect.end.x and _small.get_pixel(x, y).a > 0.61:
				if start < 0:
					start = x
			elif start >= 0:
				var center := (x + start) * 0.5
				var span := float(x - start)
				if span >= width * 0.54 and span <= width * 1.52 and absf(center - at.x) < width * 0.89:
					if best.y == 0.0 or absf(center - at.x) < absf(best.x - at.x):
						best = Vector2(center, span)
				start = -1
		if best.y > 0:
			rows.append(best)
	if rows.size() < 3:
		return Vector2.ZERO
	rows.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	return rows[rows.size() / 2] if rows[-1].y - rows[0].y < width * 0.32 else Vector2.ZERO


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
	var axis := Vector2.RIGHT
	if width >= 42.0:
		var a := _pupil(points[6], width)
		var b := _pupil(points[7], width)
		if minf(a.z, b.z) > 0.056 and absf(a.y - b.y) < 0.117 * width:
			points[6] = Vector2(a.x, a.y)
			points[7] = Vector2(b.x, b.y)
			lens_score = clampf(minf(a.z, b.z) * 4.8, 0.0, 1.0)
			axis = (points[7] - points[6]).normalized()
	var down := Vector2(-axis.y, axis.x)
	var pupils := _mid(3)
	var nose := pupils + down * (h * 0.175)
	var mouth := pupils + down * (h * 0.272)
	for guide: Vector3 in [Vector3(nose.x, nose.y, 0.245), Vector3(mouth.x, mouth.y, 0.353)]:
		var mid := Vector2(guide.x, guide.y)
		points.append(mid - axis * width * guide.z * 0.5)
		points.append(mid + axis * width * guide.z * 0.5)
	var cheek := _span(rect, pupils.y + h * 0.121, width * 0.984)
	if outline and cheek.y > width * 0.79 and cheek.y < width * 1.18:
		measured[6] = true
	_pair(cheek.x, pupils.y + h * 0.121, clampf(cheek.y, width * 0.79, width * 1.18))
	for i in [6, 7]:
		points.append(points[i] - axis * width * 0.104)
		points.append(points[i] + axis * width * 0.104)
	_vertical(points[6].x, points[6].y - width * 0.033, points[6].y + width * 0.033)
	_vertical(mouth.x, mouth.y - h * 0.026, mouth.y + h * 0.034)
	_vertical(cx, top, top + h * 0.211)
	points.append(pupils - axis * width * 0.244 + down * h * 0.107)
	points.append(Vector2(cx, top + h * 0.089))
	points.append(Vector2(cx + width * 0.175, top + h * 0.896))
	if outline and width > 56:
		_hairline(cx, top, width, h)


## 3.16: com o rosto achado pelo próprio jogo (FaceFinder + FacePoints), cada guia vai para
## o ponto anatômico que a ajuda da tela descreve. O jogador ainda pode ajustar qualquer uma.
## O alto da cabeça não tem ponto: sai da testa e do queixo pela proporção média da cabeça.
const LANDMARK_GUIDES := 11


func _from_landmarks() -> void:
	var m := PhotoModel.measure(img)
	if m.is_empty() or float(m.quality) < 0.2:
		return
	auto = m
	landmarks = m.points
	var k := Vector2(_small.get_size()) / Vector2(img.get_size())
	var p := func(i: int) -> Vector2: return landmarks[FacePoints.I[i]] * k
	var lr := func(a: Vector2, b: Vector2) -> Array: return [a, b] if a.x <= b.x else [b, a]
	var chin: Vector2 = p.call(152)
	var brow_top: Vector2 = p.call(10)
	var vertex := chin + (brow_top - chin) * 1.24
	# O olho à esquerda da foto é o direito do atleta (33 e 133) quando ele olha para a câmera.
	var straight: bool = (p.call(33) as Vector2).x < (p.call(263) as Vector2).x
	var left_eye := [33, 133, 160, 158, 144, 153] if straight else [263, 362, 385, 387, 380, 373]
	var right_eye := [362, 263] if straight else [133, 33]
	var pairs := [lr.call(p.call(234), p.call(454)), lr.call(p.call(172), p.call(397)), [vertex, chin],
		lr.call(p.call(468), p.call(473)), lr.call(p.call(64), p.call(294)), lr.call(p.call(61), p.call(291)),
		lr.call((p.call(234) as Vector2).lerp(p.call(132), 0.3), (p.call(454) as Vector2).lerp(p.call(361), 0.3)),
		[p.call(left_eye[0]), p.call(left_eye[1])], [p.call(right_eye[0]), p.call(right_eye[1])],
		[((p.call(left_eye[2]) as Vector2) + p.call(left_eye[3])) * 0.5, ((p.call(left_eye[4]) as Vector2) + p.call(left_eye[5])) * 0.5],
		[p.call(0), p.call(17)]]
	for i in LANDMARK_GUIDES:
		points[i * 2] = pairs[i][0]
		points[i * 2 + 1] = pairs[i][1]
		measured[i] = true
	# A raiz do cabelo continua pela cor (guia 11); o topo acompanha o alto da cabeça.
	points[22] = Vector2(points[22].x, minf(points[22].y, vertex.y))
	points[24] = (p.call(left_eye[0]) as Vector2).lerp(p.call(61 if straight else 291), 0.5)
	points[25] = vertex.lerp(chin, 0.05)
	points[26] = (p.call(17) as Vector2).lerp(chin, 0.55)
	lens_score = clampf(0.55 + 0.45 * float(m.quality), 0.0, 1.0)


## O limite superior do cabelo e o começo da testa não coincidem.
## Busca uma transição persistente entre a cor da coroa e a da pele
## em várias colunas, ignorando brilhos e o fundo da foto.
func _hairline(cx: float, top: float, width: float, h: float) -> void:
	var roots := []
	for section in range(-3, 4):
		var x := clampi(roundi(cx + width * 0.067 * section), 0, _small.get_width() - 1)
		var crown := _small.get_pixel(x, clampi(roundi(top + h * 0.111), 0, _small.get_height() - 1))
		var skin := _small.get_pixel(x, clampi(roundi(points[6].y - h * 0.109), 0, _small.get_height() - 1))
		if minf(crown.a, skin.a) < 0.72:
			continue
		var hair := Vector3(crown.r, crown.g, crown.b)
		var face := Vector3(skin.r, skin.g, skin.b)
		if hair.distance_squared_to(face) < 0.02:
			continue
		var run := 0
		for y in range(roundi(top + h * 0.126), mini(_small.get_height(), roundi(points[6].y - h * 0.09))):
			var c := _small.get_pixel(x, y)
			var rgb := Vector3(c.r, c.g, c.b)
			run = run + 1 if c.a > 0.72 and rgb.distance_squared_to(face) < 0.72 * rgb.distance_squared_to(hair) else 0
			if run == 4:
				roots.append(y - 3)
				break
	if roots.size() >= 4:
		var row := _median(roots)
		if row - top < 0.45 * h:
			points[23].y = row
			measured[11] = true


## Refina cada pupila de forma independente. Uma vizinhança clara dos
## dois lados da íris vale mais do que o contraste isolado de uma sobrancelha.
func _pupil(guess: Vector2, width: float) -> Vector3:
	var best := Vector3(guess.x, guess.y, 0.0)
	var step := maxi(1, roundi(width * 0.007))
	var gap := maxi(2, roundi(width * 0.056))
	var radius := maxi(2, roundi(width * 0.062))
	for dy in range(-radius, radius + 1, step):
		var y := roundi(guess.y) + dy
		if y < gap or y + gap >= _small.get_height():
			continue
		for dx in range(-radius, radius + 1, step):
			var x := roundi(guess.x) + dx
			if x < gap or x + gap >= _small.get_width():
				continue
			var point := _small.get_pixel(x, y)
			if point.a < 0.72:
				continue
			var sides := minf(_small.get_pixel(x - gap, y).get_luminance(), _small.get_pixel(x + gap, y).get_luminance())
			var lower := _small.get_pixel(x, y + gap).get_luminance()
			var score := 0.78 * sides + 0.22 * lower - point.get_luminance()
			score -= Vector2(dx, dy).length() * 0.104 / radius
			if score > best.z:
				best = Vector3(x, y, score)
	return best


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


## Referencial solidário ao corpo. Uma rotação no plano da câmera
## mantém as medidas. Na face, a linha pupilar define a horizontal.
func axis() -> Vector2:
	if profile:
		return Profile.axes(points)[0]
	var origin := 0 if body else 6
	return (points[origin + 1] - points[origin]).normalized()


func drop(a: Vector2, b: Vector2) -> float:
	var right := axis()
	return (b - a).dot(Vector2(-right.y, right.x))


func size_of(i: int) -> float:
	var a := points[i * 2]
	var b := points[i * 2 + 1]
	return drop(a, b) if vertical(i) else (b - a).dot(axis())


func assess() -> Dictionary:
	if profile:
		var warning := problem()
		var score := 0.34 + confirmed.size() * 0.11
		return {"score":score, "valid":warning.is_empty(), "tip":"%d de 6 guias ajustadas" % confirmed.size()}
	var tilt := absf(rad_to_deg(axis().angle()))
	var w := _length(0)
	var coverage := float(mini(img.get_width(), img.get_height()))
	var center := absf((_mid(1 if body else 4) - _mid(0)).dot(axis())) / maxf(1.0, w)
	var score := 0.23 + 0.21 * clarity + 0.17 * exposure + 0.14 * smoothstep(82, 360, coverage)
	score += 0.11 if outline else 0.0
	score += 0.14 * (float(measured.size()) / 5.0 if body else lens_score)
	score += 0.08 * float(auto.get("quality", 0.0))
	score -= 0.15 * smoothstep(7, 24, tilt) + 0.21 * smoothstep(0.064, 0.183, center)
	var tip := problem()
	if not tip.is_empty():
		return {"score": 0.0, "tip": tip, "valid": false}
	if exposure < 0.59:
		tip = "Luz muito forte ou muito fraca"
	elif coverage < 125 or clarity < 0.125:
		tip = "Pouco detalhe"
	elif not body and not landmarks.is_empty():
		tip = "Pontos achados no rosto"
	elif center > 0.107:
		tip = "Confira o eixo central"
	elif not body and lens_score < 0.25 and not confirmed.has(3):
		tip = "Revise as pupilas"
	elif tilt > 6:
		tip = "Inclinação compensada"
	elif not outline:
		tip = "Contorno manual"
	else:
		tip = "Contorno visível"
	return {"score": clampf(score, 0.14, 1.0), "tip": tip, "valid": true}


func problem() -> String:
	if profile:
		return Profile.issue(points)
	var upright := 6 if body else 4
	var h := _length(upright / 2)
	if h < 24 or points[upright + 1].y - points[upright].y < h * 0.89:
		return "Alinhe o topo e a base na vertical."
	for i in (BODY.size() if body else HEAD.size()):
		if i * 2 == upright or not tracked(i):
			continue
		var delta := points[i * 2 + 1] - points[i * 2]
		if size_of(i) < maxf(2.0, delta.length() * 0.81) or (not vertical(i) and delta.x < 0.78 * delta.length()):
			return "Confira os pontos de " + String((BODY if body else HEAD)[i]).to_lower() + "."
	var scale := _length(0) / h
	if body:
		if scale < 0.16 or scale > 0.385 or _length(1) > _length(0) * 1.12 or _length(2) > _length(0) * 1.24:
			return "Use uma foto de corpo inteiro, da cabeça aos pés."
		if drop(_mid(0), _mid(1)) <= 0 or drop(_mid(1), _mid(2)) <= 0:
			return "Confira a altura dos ombros, cintura e quadris."
		if _length(4) / h > 0.18 or _length(4) / h < 0.038:
			return "Confira a largura do pescoço."
	elif scale < 0.48 or scale > 1.03 or _length(3) / _length(0) < 0.26 or _length(3) / _length(0) > 0.66:
		return "Revise largura, altura do rosto e pupilas."
	elif drop(_mid(3), _mid(4)) <= 0 or drop(_mid(4), _mid(5)) <= 0 or drop(_mid(5), points[5]) <= 0:
		return "Confira a linha dos olhos, do nariz e da boca."
	elif _length(4) > 0.49 * _length(0) or _length(5) > 0.66 * _length(0):
		return "Confira os limites do nariz e da boca."
	return ""


func _mid(i: int) -> Vector2:
	return points[2 * i].lerp(points[2 * i + 1], 0.5)


static func _axis(ratio: float, mid: float, span: float) -> float:
	return clampf((ratio - mid) / span, -1.0, 1.0)


## A referência muda somente eixos que o próprio editor oferece.
func targets() -> Dictionary:
	if profile:
		return Profile.measure(points)
	if problem() != "":
		return {}
	var width := size_of(0)
	if body:
		var h := size_of(3)
		var trunk := drop(_mid(0), _mid(2)) / h
		var physique := {
			"shoulders": _axis(width / h, 0.266, 0.052),
			"waist": _axis(size_of(1) / h, 0.18, 0.044),
			"hips": _axis(size_of(2) / h, 0.204, 0.042),
			"neck_width": _axis(size_of(4) / h, 0.083, 0.023),
			"torso": _axis(trunk, 0.293, 0.052),
			"waist_height": _axis(drop(_mid(1), _mid(2)) / h, 0.106, 0.039),
			"lats": _axis((width - size_of(1)) / h, 0.083, 0.065),
		}
		var extra := [["ribs", 0.218, 0.056], ["forearms", 0.056, 0.018], ["quads", 0.088, 0.026],
			["calves", 0.069, 0.021], ["ankles", 0.043, 0.013]]
		for i in extra.size():
			if tracked(i + BODY_BASE):
				physique[extra[i][0]] = _axis(size_of(i + BODY_BASE) / h, extra[i][1], extra[i][2])
		return physique
	var raw := head_ratios()
	# Com os pontos do jogo, a média e o espalhamento vêm de rostos reais medidos
	# do mesmo jeito (calibracao.json › guias). Sem eles, os valores de antes.
	var scale: Dictionary = PhotoModel.guides() if not landmarks.is_empty() else {}
	var traits := {}
	for key: String in raw:
		var ref: Array = scale.get(key, HEAD_SCALE[key])
		traits[key] = _axis(float(raw[key]), float(ref[0]), float(ref[1]))
	return traits


## Média e espalhamento de cada proporção (guias marcadas à mão).
const HEAD_SCALE := {"width": [0.70, 0.13], "length": [0.697, 0.153], "jaw": [0.785, 0.145], "chin": [0.209, 0.07],
	"spacing": [0.435, 0.087], "nose": [0.243, 0.083], "bridge": [0.174, 0.05], "mouth": [0.355, 0.09],
	"cheek": [0.984, 0.106], "eyes": [0.208, 0.055], "slant": [0.012, 0.041], "lid": [0.066, 0.032],
	"lips": [0.06, 0.028], "volume": [0.21, 0.156]}


## As proporções das guias do rosto, antes de virar eixo.
func head_ratios() -> Dictionary:
	var width := size_of(0)
	var h := size_of(2)
	var eyes := _mid(3)
	var nose := _mid(4)
	var chin := points[5]
	var out := {
		"width": width / h,
		"length": drop(eyes, chin) / width,
		"jaw": size_of(1) / width,
		"chin": drop(_mid(5), chin) / h,
		"spacing": size_of(3) / width,
		"nose": size_of(4) / width,
		"bridge": drop(eyes, nose) / h,
		"mouth": size_of(5) / width,
	}
	if tracked(6):
		out.cheek = size_of(6) / width
	var count := int(tracked(7)) + int(tracked(8))
	if count > 0:
		out.eyes = (size_of(7) * int(tracked(7)) + size_of(8) * int(tracked(8))) / count / width
		out.slant = (drop(points[14], points[15]) * int(tracked(7)) - drop(points[16], points[17]) * int(tracked(8))) / count / width
	if tracked(9):
		out.lid = size_of(9) / width
	if tracked(10):
		out.lips = size_of(10) / h
	if tracked(11):
		out.volume = size_of(11) / h
	return out


## A mediana reduz o peso de um reflexo isolado. A cor só muda por opção do usuário.
func sample(i: int) -> Color:
	var p := Vector2i(points[HEAD.size() * 2 + i])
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


## Médias por eixo. Um erro local no queixo não descarta o restante da foto.
## Mediana e desvio absoluto limitam o peso de valores isolados com três ou
## mais imagens. Com duas, a qualidade e a revisão manual dividem o peso.
static func _median(values: Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	var n := sorted.size()
	return 0.5 * (float(sorted[(n - 1) / 2]) + float(sorted[n / 2]))


static func consensus(values: Array, weights: Array) -> float:
	var center := _median(values)
	var deviations := []
	for value: float in values:
		deviations.append(absf(value - center))
	var fence := maxf(0.12, 3.0 * _median(deviations))
	var total := 0.0
	var mass := 0.0
	for i in values.size():
		var wt := float(weights[i])
		if values.size() >= 3:
			wt /= 1.0 + pow(float(deviations[i]) / fence, 3)
		total += wt * float(values[i])
		mass += wt
	return total / mass if mass > 0.0 else center


func _guide_of(key: String) -> int:
	if profile:
		return Profile.SOURCE.get(key, -1)
	var rows := {"shoulders": 0, "waist": 1, "hips": 2, "torso": 3, "neck_width": 4,
		"ribs": 5, "forearms": 6, "quads": 7, "calves": 8, "ankles": 9,
		"width": 0, "jaw": 1, "length": 2, "spacing": 3, "nose": 4, "bridge": 4, "mouth": 5,
		"cheek": 6, "eyes": 7, "slant": 7, "lid": 9, "lips": 10, "volume": 11}
	return rows.get(key, -1)


func _weight(key: String, score: float) -> float:
	var guide := _guide_of(key)
	if confirmed.has(guide) or (guide == 7 and confirmed.has(8)):
		return 0.85 + score * 0.55
	if not body and key == "spacing":
		return score * (0.4 + 0.6 * lens_score)
	return score * (1.0 if measured.has(guide) or outline else 0.66)


## Estimativa visual, sem reconhecimento de identidade. Compara o cabelo
## e a barba com a própria pele da foto para tolerar variações de iluminação.
func _coverage(anchor: Vector2, breadth: float, depth: float, skin: Color, tone: Color) -> float:
	if tone.a < 0.72 or skin.a < 0.72:
		return 0.0
	var texture := Vector3(tone.r, tone.g, tone.b)
	var face := Vector3(skin.r, skin.g, skin.b)
	if texture.distance_squared_to(face) < 0.008:
		return 0.0
	var right := axis()
	var down := Vector2(-right.y, right.x)
	var filled := 0
	var seen := 0
	for x in range(-4, 5):
		for y in range(-2, 3):
			var p := Vector2i(anchor + right * x * breadth / 8.0 + down * y * depth / 4.0)
			if not Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
				continue
			var c := img.get_pixelv(p)
			if c.a < 0.7:
				continue
			seen += 1
			var rgb := Vector3(c.r, c.g, c.b)
			if rgb.distance_squared_to(texture) < rgb.distance_squared_to(face) * 0.81:
				filled += 1
	return float(filled) / maxi(1, seen)


func styling(female: bool) -> Dictionary:
	if profile:
		return {}
	if body or problem() != "":
		return {}
	var w := size_of(0)
	var h := size_of(2)
	var ratio := w / h
	var jaw := size_of(1) / w
	var shape := 0
	if jaw > 0.873:
		shape = 2 if ratio >= 0.69 else 7
	elif jaw < 0.699:
		shape = 3 if ratio > 0.71 else 4
	elif ratio < 0.639:
		shape = 5
	elif ratio > 0.777:
		shape = 1
	var skin := sample(0)
	var hair := sample(1)
	var down := Vector2(-axis().y, axis().x)
	var crown := _coverage(points[22].lerp(points[23], 0.5), w * 0.58, h * 0.108, skin, hair)
	var temples := 0.0
	for side in [-1, 1]:
		temples += _coverage(_mid(3) + axis() * side * w * 0.423 - down * h * 0.222, w * 0.086, h * 0.173, skin, hair) * 0.5
	var volume := size_of(11) / h
	var cut := FaceGen.H_SHORT
	if crown < 0.184 or volume < 0.072:
		cut = FaceGen.H_BUZZ
	elif volume > 0.313:
		cut = FaceGen.H_BUN if female else FaceGen.H_QUIFF
	elif temples < 0.229:
		cut = FaceGen.H_PONYTAIL if female else FaceGen.H_FADE
	elif female or temples > 0.715:
		cut = FaceGen.H_MIDPART if female else FaceGen.H_SLICK
	var out := {"fs": shape, "hs": cut}
	if not female:
		var beard := sample(2)
		var chin := _coverage(points[5] - down * h * 0.055, w * 0.405, h * 0.066, skin, beard)
		var cheek := 0.0
		for side in [-1, 1]:
			cheek += _coverage(_mid(5) + axis() * side * w * 0.297, w * 0.11, h * 0.103, skin, beard) * 0.5
		var kind := FaceGen.B_NONE
		# Com luz lateral a mandíbula do lado escuro pode parecer barba.
		# Compare também à pele do mesmo lado, logo acima do maxilar.
		var anchor := _mid(3) + axis() * w * 0.195 + down * h * 0.123
		var local := img.get_pixelv(Vector2i(anchor)) if Rect2i(Vector2i.ZERO, img.get_size()).has_point(Vector2i(anchor)) else skin
		var light := skin.get_luminance()
		if local.a > 0.72:
			light = lerpf(light, local.get_luminance(), 0.62)
		var contrast := beard.get_luminance() / maxf(0.04, light)
		var chroma_delta := absf(skin.s - beard.s)
		if contrast > 0.55 or chroma_delta < 0.108 and contrast > 0.41:
			kind = FaceGen.B_STUBBLE if contrast < 0.77 and chin > 0.48 and chroma_delta > 0.108 else FaceGen.B_NONE
		elif chin > 0.61 and cheek > 0.54:
			kind = FaceGen.B_FULL if chin > 0.844 else FaceGen.B_SHORT
		elif chin > 0.66 and cheek < 0.283:
			kind = FaceGen.B_GOATEE
		elif chin > 0.221 or cheek > 0.322:
			kind = FaceGen.B_STUBBLE
		out.bd = kind
	return out


## Consolida somente fotos válidas da mesma sessão. As cores só entram
## quando o jogador seleciona uma amostra em uma ou mais referências.
static func combine(models: Array, f: Fighter, power: float, w: GameWorld = null, style_keys: Dictionary = {}, fine := false) -> Dictionary:
	if Source.static_only(w, f):
		return {"changes":{}, "styles":{}, "disagree":[], "count":0, "axes":0, "calibration":{}}
	var accepted := []
	var values := {}
	var weights := {}
	var colors := {}
	var votes := {}
	var seen := {}
	var scores := []
	var conflicts := []
	var full := false
	for model in models:
		var review: Dictionary = model.assess()
		if not review.valid or seen.has(model.fingerprint) or (not seen.is_empty() and full != model.body):
			continue
		full = model.body
		seen[model.fingerprint] = true
		scores.append(review.score)
		accepted.append(model)
		var axes: Dictionary = model.targets()
		if fine and model.profile:
			# O queixo lateral marca projeção, nunca altura.
			axes.erase("chin")
		for key: String in axes:
			if not values.has(key):
				values[key] = []
				weights[key] = []
			values[key].append(axes[key])
			weights[key].append(model._weight(key, review.score))
		if full:
			continue
		var style: Dictionary = model.styling(f.is_female())
		for key: String in style:
			if not votes.has(key):
				votes[key] = {}
			var candidate := int(style[key])
			votes[key][candidate] = float(votes[key].get(candidate, 0.0)) + float(review.score)
		for i: int in model.sampled:
			if not model.sampled[i] or i < 0 or i > 2 or (i == 2 and f.is_female()):
				continue
			var c: Color = model.sample(i)
			if c.a < 0.72:
				continue
			if not colors.has(i):
				colors[i] = [[], [], [], []]
			for channel in 3:
				colors[i][channel].append(c[channel])
			colors[i][3].append(review.score)
	var look := f.look if full else RealPhotos.portrait_look(f, w)
	var dna := VisualIdentity.resolve(int(look.get("semente", f.face_seed)), look)
	var out := {}
	for key: String in values:
		var target := consensus(values[key], weights[key])
		if float(values[key].max()) - float(values[key].min()) > 0.64:
			conflicts.append(key)
		out["an_" + key] = snappedf(lerpf(float(dna[key]), target, clampf(power, 0.0, 1.0)), 0.01)
	for i: int in colors:
		var entry: Array = colors[i]
		var tone := Color(consensus(entry[0], entry[3]), consensus(entry[1], entry[3]), consensus(entry[2], entry[3]))
		if i == 0:
			var skin: Array = [FaceGen.SKIN_PORCELAIN]
			skin.append_array(FaceGen.SKIN_COLORS)
			out.sk = _nearest(tone, skin) - 1
		else:
			out["hc" if i == 1 else "stubble_tone"] = _nearest(tone, FaceGen.HAIR_COLORS)
	var styles := {}
	for key: String in votes:
		var best := -1.0
		for option: int in votes[key]:
			if float(votes[key][option]) > best:
				best = float(votes[key][option])
				styles[key] = option
		if style_keys.get(key, false):
			out[key] = styles[key]
	var report := Calibration.fit(accepted, out, f, w, clampf(power, 0.0, 1.0), consensus) if fine else {}
	return {"changes": out, "styles": styles, "disagree": conflicts, "count": scores.size(), "axes": values.size(), "calibration":report}


func propose(f: Fighter, power: float, w: GameWorld = null) -> Dictionary:
	return combine([self], f, power, w, {}, w != null).changes
