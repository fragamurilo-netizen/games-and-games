extends RefCounted
## As estampas da camiseta de pano: frente (metade esquerda) e costas (metade direita) numa prancha só, com duas tintas. R é a
## tinta principal e G a segunda cor. Os desenhos são do jogo e as marcas pequenas são as inventadas de `KitBrands`. A prancha
## sai numa tarefa fora do quadro, porque letra e gravura custam mais que um quadro; o gasto da tinta fica com o material.
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const MOTIFS := ["lion", "wolf", "eagle", "tiger", "skull", "snake", "raven", "crown", "anchor", "dragon"]
const FRONTS := 5
const BACKS := 3

static var _made := {}
static var _jobs := {}
static var _lock := Mutex.new()

var side := 512
var ink := PackedByteArray()
var tone := PackedByteArray()
## Canto de cima, à esquerda, do painel que está sendo desenhado.
var _left := 0
var _dice := RandomNumberGenerator.new()


## {"first", "last", "call" (apelido ou ""), "land", "seed"}
static func _key(spec: Dictionary) -> String:
	return "%s|%s|%s|%s|%d|%d" % [spec.get("first", ""), spec.get("last", ""), spec.get("call", ""), spec.get("land", ""), int(spec.get("seed", 0)), int(spec.get("front", -1))]


## Deixa a prancha em produção. Chamar de novo não refaz nada.
static func order(spec: Dictionary) -> void:
	var key := _key(spec)
	_lock.lock()
	if not _made.has(key) and not _jobs.has(key):
		var tall := 512 if Quality.of("corpo") >= Quality.HIGH else 320
		_jobs[key] = WorkerThreadPool.add_task(_work.bind(key, spec.duplicate(), tall))
	_lock.unlock()


static func sheet(spec: Dictionary) -> Texture2D:
	order(spec)
	var key := _key(spec)
	if _jobs.has(key):
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
	var kept: Variant = _made.get(key)
	if kept is Image:
		kept = ImageTexture.create_from_image(kept)
		if _made.size() > 16:
			_made.clear()
		_made[key] = kept
	return kept


static func _work(key: String, spec: Dictionary, tall: int) -> void:
	var img := draw(spec, tall)
	_lock.lock()
	_made[key] = img
	_lock.unlock()


static func draw(spec: Dictionary, tall := 512) -> Image:
	var a := new()
	a.side = tall
	a.ink.resize(tall * tall * 2)
	a.tone.resize(tall * tall * 2)
	a._dice.seed = int(spec.get("seed", 0))
	var style := int(spec.get("front", -1))
	a._front(spec, style if style >= 0 else posmod(int(spec.get("seed", 0)) / 3, FRONTS))
	a._left = tall
	a._back(spec, posmod(int(spec.get("seed", 0)) / 11, BACKS))
	var both := PackedByteArray()
	both.resize(tall * tall * 4)
	for i in tall * tall * 2:
		both[i * 2] = a.ink[i]
		both[i * 2 + 1] = a.tone[i]
	var img := Image.create_from_data(tall * 2, tall, false, Image.FORMAT_RG8, both)
	img.generate_mipmaps()
	return img


# --- Desenhos ------------------------------------------------------------------------------------

func _front(spec: Dictionary, style: int) -> void:
	var last := String(spec.get("last", "")).to_upper()
	var call := String(spec.get("call", "")).to_upper()
	var first := String(spec.get("first", "")).to_upper()
	var land := String(spec.get("land", "")).to_upper()
	var big := call if call != "" and call.length() <= 10 else last
	var other := last if big == call else first
	match style:
		0: # nome em arco, gravura e disco de retícula
			_dots(Vector2(0.5, 0.50), 0.31, 0.030)
			_word(big, 0, Rect2(0.04, 0.02, 0.92, 0.25), 1, ink)
			_plate(Rect2(0.19, 0.25, 0.62, 0.54))
			_line(land, Rect2(0.28, 0.855, 0.44, 0.072))
		1: # palavra enorme, cortada por lascas da segunda cor
			_word(other, 1, Rect2(0.06, 0.14, 0.88, 0.085), 0, ink, 0.34)
			_word(big, 0, Rect2(0.0, 0.25, 1.0, 0.40), 3, ink)
			_slices(Rect2(0.0, 0.25, 1.0, 0.40), 0.030)
			_rule(0.715, 0.006, 0.02, 0.98, ink)
			_word(land, 1, Rect2(0.06, 0.745, 0.88, 0.075), 0, tone, 0.52)
			_rule(0.845, 0.006, 0.02, 0.98, ink)
		2: # pinceladas por trás do nome
			for i in 4:
				_brush(Vector2(0.02 + 0.05 * i, 0.24 + 0.145 * i), Vector2(0.99 - 0.06 * i, 0.17 + 0.150 * i), 0.066 + 0.02 * _dice.randf())
			_word(big, 0, Rect2(0.02, 0.28, 0.96, 0.33), 2, ink, 0.0, 0.016)
			_word(other, 1, Rect2(0.30, 0.66, 0.66, 0.095), 2, ink, 0.10)
		3: # emblema redondo
			_ring(Vector2(0.5, 0.47), 0.445, 0.425, ink)
			_ring(Vector2(0.5, 0.47), 0.300, 0.288, ink)
			_ring(Vector2(0.5, 0.47), 0.414, 0.310, tone)
			_around(big, Vector2(0.5, 0.47), 0.362, 0.080, false)
			_around(land if land != "" else other, Vector2(0.5, 0.47), 0.362, 0.066, true)
			_plate(Rect2(0.27, 0.24, 0.46, 0.46))
		_: # o nome repetido: um cheio, os outros só no contorno
			for i in 4:
				var box := Rect2(0.03, 0.05 + 0.225 * i, 0.94, 0.205)
				if i == 1:
					_word(big, 0, box, 0, ink, 0.05)
				else:
					_word(big, 0, box, 0, tone if i % 2 == 0 else ink, 0.05, -0.0075)


func _back(spec: Dictionary, style: int) -> void:
	var last := String(spec.get("last", "")).to_upper()
	var call := String(spec.get("call", "")).to_upper()
	var land := String(spec.get("land", "")).to_upper()
	match style:
		0:
			_word(last, 1, Rect2(0.03, 0.03, 0.94, 0.17), 0, ink, 0.12)
			_rule(0.235, 0.007, 0.10, 0.90, tone)
			_word(land, 1, Rect2(0.10, 0.27, 0.80, 0.066), 0, ink, 0.60)
		1:
			_word(last, 0, Rect2(0.03, 0.0, 0.94, 0.30), 1, ink)
			if call != "" and call != last:
				_word("“%s”" % call, 1, Rect2(0.16, 0.325, 0.68, 0.085), 0, tone, 0.14)
			else:
				_word(land, 1, Rect2(0.16, 0.325, 0.68, 0.075), 0, tone, 0.40)
		_:
			_bar(Rect2(0.0, 0.055, 1.0, 0.205))
			_word(last, 1, Rect2(0.05, 0.080, 0.90, 0.155), 2, ink, 0.06, 0.010)
			_word(land, 1, Rect2(0.10, 0.295, 0.80, 0.060), 0, ink, 0.70)


# --- Peças ---------------------------------------------------------------------------------------

## Letras na caixa `box` (frações do painel). `bend`: 0 reta, 1 arco, 2 em itálico subindo, 3 cheia no meio. `air`: espaço
## entre letras, em fração da altura. `rim` > 0 abre um vão em volta da palavra na outra tinta; < 0 deixa só o contorno.
func _word(text: String, face: int, box: Rect2, bend: int, to: PackedByteArray, air := 0.0, rim := 0.0) -> void:
	if text.strip_edges() == "":
		return
	var tall := clampi(int(box.size.y * side * 1.2), 24, 200)
	var src := _spaced(text, KitBrands.FACES[face], tall, air)
	if src == null:
		return
	var raw := src.get_data()
	var sw := src.get_width()
	var sh := src.get_height()
	# A palavra enche a caixa na largura ou na altura, sem esticar mais de 18%.
	var bw := box.size.x * side
	var bh := box.size.y * side
	var wide := minf(bw, bh * sw / sh * 1.18)
	var high := minf(bh, wide * sh / sw * 1.35)
	var x0 := (box.position.x + box.size.x * 0.5) * side - wide * 0.5
	var y0 := box.position.y * side + (bh - high) * 0.5
	var sag := 0.0
	match bend:
		1:
			sag = high * 0.34
		2:
			sag = high * 0.30
		3:
			sag = high * 0.17
	var pad := int(absf(rim) * side) + 1
	var body := high - (sag if bend != 3 else 0.0)
	var mask := PackedByteArray()
	var mw := int(wide) + pad * 2 + 2
	var mh := int(high) + pad * 2 + 2
	mask.resize(mw * mh)
	for px in int(wide):
		var u := (px + 0.5) / wide
		var q := u * 2.0 - 1.0
		var top := 0.0
		var span := body
		match bend:
			1:
				top = sag * q * q
			2:
				top = sag * (1.0 - u)
			3:
				span = high - sag * q * q * 2.0
				top = (high - span) * 0.5
		for py in range(int(top), mini(int(top + span) + 1, int(high))):
			var v := (py + 0.5 - top) / span
			if v < 0.0 or v >= 1.0:
				continue
			var lean := (0.5 - v) * body * 0.20 / wide if bend == 2 else 0.0
			var sx := (u - lean) * sw - 0.5
			if sx < 0.0 or sx >= sw - 1.0:
				continue
			var sy := v * sh - 0.5
			var ix := int(sx)
			var iy := clampi(int(sy), 0, sh - 2)
			var fx := sx - ix
			var fy := clampf(sy - iy, 0.0, 1.0)
			var at := iy * sw + ix
			var k := (raw[at] * (1.0 - fx) + raw[at + 1] * fx) * (1.0 - fy) + (raw[at + sw] * (1.0 - fx) + raw[at + sw + 1] * fx) * fy
			mask[(py + pad) * mw + px + pad] = int(k)
	var ox := int(x0) - pad
	var oy := int(y0) - pad
	if rim != 0.0:
		var fat := _grow(mask, mw, mh, pad - 1)
		if rim > 0.0:
			# Vão limpo em volta das letras na tinta de trás.
			var other := tone if to == ink else ink
			for y in mh:
				for x in mw:
					var f: int = fat[y * mw + x]
					var at := _at(ox + x, oy + y)
					if f > 0 and at >= 0:
						other[at] = int(other[at] * (255 - f) / 255.0)
		else:
			for i in mask.size():
				mask[i] = maxi(0, fat[i] - mask[i])
	for y in mh:
		for x in mw:
			var k: int = mask[y * mw + x]
			if k > 0:
				var at := _at(ox + x, oy + y)
				if at >= 0 and to[at] < k:
					to[at] = k


func _at(x: int, y: int) -> int:
	if x < 0 or x >= side or y < 0 or y >= side:
		return -1
	return y * side * 2 + _left + x


static func _spaced(text: String, face: String, tall: int, air: float) -> Image:
	if air <= 0.0:
		return KitBrands.letters(text, face, tall)
	var parts: Array[Image] = []
	var wide := 0
	var high := 1
	var gap := int(air * tall)
	# Letra por letra, todas recortadas na mesma altura: a linha inteira dá o topo e a base.
	var line := KitBrands._letters(text, load(face), tall)
	var used := line.get_used_rect()
	for c in text:
		if c == " ":
			parts.append(null)
			wide += int(tall * 0.34)
			continue
		var one := KitBrands._letters(c, load(face), tall)
		var box := one.get_used_rect()
		one = one.get_region(Rect2i(box.position.x, used.position.y, maxi(1, box.size.x), used.size.y))
		parts.append(one)
		wide += one.get_width() + gap
		high = maxi(high, one.get_height())
	var out := Image.create(maxi(2, wide - gap), high, false, Image.FORMAT_L8)
	var x := 0
	for p in parts:
		if p == null:
			x += int(tall * 0.34)
		else:
			out.blit_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(x, 0))
			x += p.get_width() + gap
	return out


## Engorda a máscara em `r` pontos (duas passadas, uma em cada eixo, e o canto cortado).
static func _grow(m: PackedByteArray, w: int, h: int, r: int) -> PackedByteArray:
	var a := m.duplicate()
	for step in r:
		var b := a.duplicate()
		for y in range(1, h - 1):
			var row := y * w
			for x in range(1, w - 1):
				var i := row + x
				var k: int = maxi(maxi(a[i - 1], a[i + 1]), maxi(a[i - w], a[i + w]))
				if step % 2 == 1:
					k = maxi(k, maxi(maxi(a[i - w - 1], a[i - w + 1]), maxi(a[i + w - 1], a[i + w + 1])))
				if k > b[i]:
					b[i] = k
		a = b
	return a


## Gravura do banco de tatuagens do jogo, na tinta principal. Onde ela cobre, a tinta de trás sai.
func _plate(box: Rect2) -> void:
	var seed_v := int(_dice.seed)
	var pick := posmod(seed_v / 7, MOTIFS.size())
	for i in MOTIFS.size():
		var motif: String = MOTIFS[(pick + i) % MOTIFS.size()]
		if InkPlate.plate_of({"m": motif, "z": "pec"}) == "":
			continue
		var plate := InkPlate.image(motif, seed_v)
		if plate == null:
			continue
		plate = plate.duplicate()
		var fit := minf(box.size.x * side / plate.get_width(), box.size.y * side / plate.get_height())
		plate.resize(maxi(8, int(plate.get_width() * fit)), maxi(8, int(plate.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		var ox := int((box.position.x + box.size.x * 0.5) * side - plate.get_width() * 0.5)
		var oy := int((box.position.y + box.size.y * 0.5) * side - plate.get_height() * 0.5)
		for y in plate.get_height():
			for x in plate.get_width():
				var k := int(clampf(plate.get_pixel(x, y).a * 1.3, 0.0, 1.0) * 255.0)
				var at := _at(ox + x, oy + y)
				if k > 0 and at >= 0:
					ink[at] = maxi(ink[at], k)
					tone[at] = int(tone[at] * (255 - k) / 255.0)
		return


func _line(text: String, box: Rect2) -> void:
	_word(text, 2, box, 0, ink, 0.10)
	_rule(box.position.y - 0.022, 0.005, box.position.x, box.end.x, ink)
	_rule(box.end.y + 0.018, 0.005, box.position.x, box.end.x, ink)


func _rule(y: float, thick: float, from: float, to: float, on: PackedByteArray) -> void:
	for py in range(int(y * side), int(y * side) + maxi(2, int(thick * side))):
		for px in range(int(from * side), int(to * side)):
			var at := _at(px, py)
			if at >= 0:
				on[at] = 255


## Disco de retícula: pontos que diminuem do meio para a borda.
func _dots(c: Vector2, radius: float, cell: float) -> void:
	var n := int(radius / cell) + 1
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var p := Vector2(i + 0.5 * (j & 1), j * 0.866) * cell
			var far := p.length() / radius
			if far > 1.0:
				continue
			_blob(c + p, cell * 0.58 * sqrt(1.0 - far * far * 0.92), tone)


func _blob(c: Vector2, r: float, on: PackedByteArray) -> void:
	var at := c * side
	var far := r * side
	for y in range(int(at.y - far - 1), int(at.y + far + 2)):
		for x in range(int(at.x - far - 1), int(at.x + far + 2)):
			var k := clampf(far - Vector2(x + 0.5, y + 0.5).distance_to(at) + 0.5, 0.0, 1.0)
			var i := _at(x, y)
			if k > 0.0 and i >= 0:
				on[i] = maxi(on[i], int(k * 255.0))


func _ring(c: Vector2, outer: float, inner: float, on: PackedByteArray) -> void:
	var at := c * side
	for y in range(int(at.y - outer * side - 1), int(at.y + outer * side + 2)):
		for x in range(int(at.x - outer * side - 1), int(at.x + outer * side + 2)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(at)
			var k := clampf(outer * side - d + 0.5, 0.0, 1.0) * clampf(d - inner * side + 0.5, 0.0, 1.0)
			var i := _at(x, y)
			if k > 0.0 and i >= 0:
				on[i] = maxi(on[i], int(k * 255.0))


## Letras em volta de um círculo, lidas por cima ou por baixo, com a tinta de trás vazada embaixo delas.
func _around(text: String, c: Vector2, radius: float, tall: float, below: bool) -> void:
	if text.strip_edges() == "":
		return
	var src := _spaced(text, KitBrands.FACES[1], 64, 0.16)
	var raw := src.get_data()
	var sw := src.get_width()
	var sh := src.get_height()
	var high := tall * side
	var r := radius * side
	var wide := minf(high * sw / sh, r * 2.55)
	var at := c * side
	for y in range(int(at.y - r - high), int(at.y + r + high)):
		if (y > at.y) != below:
			continue
		for x in range(int(at.x - r - high), int(at.x + r + high)):
			var d := Vector2(x + 0.5, y + 0.5) - at
			var v := (r + high * 0.5 - d.length()) / high
			if below:
				v = 1.0 - v
			if v < 0.0 or v >= 1.0:
				continue
			var ang := atan2(d.x, -d.y) if not below else atan2(d.x, d.y)
			var u := ang * r / wide + 0.5
			if u < 0.0 or u >= 1.0:
				continue
			var k: int = raw[int(v * sh) * sw + int(u * sw)]
			var i := _at(x, y)
			if k > 0 and i >= 0:
				ink[i] = maxi(ink[i], k)
				tone[i] = int(tone[i] * (255 - k) / 255.0)


## Lascas em diagonal: cortam a palavra e deixam a segunda cor no corte.
func _slices(box: Rect2, step: float) -> void:
	for y in range(int(box.position.y * side), int(box.end.y * side)):
		var v := (float(y) / side - box.position.y) / box.size.y
		if v < 0.46:
			continue
		for x in range(0, side):
			var q := fposmod((float(x) / side * 0.10 + float(y) / side) / step, 1.0)
			if q < 0.10 + 0.34 * (v - 0.46) / 0.54:
				var i := _at(x, y)
				if i >= 0 and ink[i] > 0:
					tone[i] = ink[i]
					ink[i] = 0


## Pincelada de `a` a `b`, com falhas de cerda nas pontas.
func _brush(a: Vector2, b: Vector2, half: float) -> void:
	var lanes := 26
	var start := PackedFloat32Array()
	var stop := PackedFloat32Array()
	var thin := PackedFloat32Array()
	for i in lanes + 1:
		start.append(_dice.randf_range(0.0, 0.10) + 0.05 * sin(i * 1.7))
		stop.append(1.0 - _dice.randf_range(0.0, 0.26) * (0.5 + 0.5 * sin(i * 0.9 + 1.0)))
		thin.append(_dice.randf())
	var dir := (b - a) * side
	var long := dir.length()
	dir /= long
	var over := Vector2(-dir.y, dir.x)
	var w := half * side
	for y in range(int(minf(a.y, b.y) * side - w), int(maxf(a.y, b.y) * side + w) + 1):
		for x in range(int(a.x * side - w * 0.2), int(b.x * side + w * 0.2)):
			var d := Vector2(x, y) - a * side
			var u := d.dot(dir) / long
			var v := d.dot(over) / w * 0.5 + 0.5
			if v <= 0.0 or v >= 1.0 or u < -0.02 or u > 1.02:
				continue
			var lane := int(v * lanes)
			if u < start[lane] or u > stop[lane]:
				continue
			# As cerdas secam para o fim.
			if thin[lane] < smoothstep(0.35, 1.05, u) * 0.62 and fposmod(v * lanes, 1.0) > 0.35:
				continue
			var i := _at(x, y)
			if i >= 0:
				tone[i] = maxi(tone[i], int(255.0 * smoothstep(0.0, 0.05, v) * smoothstep(1.0, 0.95, v)))


func _bar(box: Rect2) -> void:
	for y in range(int(box.position.y * side), int(box.end.y * side)):
		var lean := (0.5 - (float(y) / side - box.position.y) / box.size.y) * 0.05 * side
		for x in range(int(box.position.x * side + absf(lean)), int(box.end.x * side - absf(lean))):
			var i := _at(x + int(lean), y)
			if i >= 0:
				tone[i] = 255
