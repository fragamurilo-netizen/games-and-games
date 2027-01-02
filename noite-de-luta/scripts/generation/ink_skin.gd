class_name InkSkin
extends RefCounted
## Encaixe da tatuagem na curva da cabeça, do pescoço, da mão e do pé do boneco 3D. Cada desenho é assentado a partir de um
## ponto da pele e anda sobre ela em centímetros, sem esticar na têmpora, no crânio nem nos dedos.
## Tronco, braço e perna são faixas abertas em volta do osso e continuam em `Body3D.paint_ink`.
##
## A folha de quem só tem tinta no tronco, no braço e na perna não muda. Com peça na cabeça, na nuca, na mão ou no pé ela
## ganha metade da altura embaixo (`BODY`). As contas daqui são as de `ink_uv`, em human_skin.gdshader: mude as duas juntas.
## Molde em decímetros: +X à frente, +Y para cima, +Z o lado direito do atleta.

const BODY := 2.0 / 3.0
## Lugares assentados por aqui.
const ZONES := ["neck", "rosto", "cabeca", "nuca", "mao", "pe"]
## Os que precisam da parte nova da folha.
const EXTRA := ["rosto", "cabeca", "nuca", "mao", "pe"]

enum {TRUNK, HEAD, CROWN, HAND, FOOT, FRONT}

const AXIS_X := 0.57
const SKULL := Vector3(0.57, 7.40, 0.0)
const WRIST := Vector3(1.756, 2.451, 4.311)
const HAND_A := Vector3(0.7499, -0.5860, 0.3070)
const HAND_C := Vector3(0.6531, 0.5820, -0.4845)
const HAND_N := Vector3(0.1052, 0.5638, 0.8192)
const INSTEP := Vector3(0.42, -7.30, 2.21)
const FOOT_A := Vector3(0.871, -0.491, 0.0)
const FOOT_N := Vector3(0.491, 0.871, 0.0)
const TRUNK_X := 0.15
## Raio médio, em decímetros, do crânio e do pescoço: quanto um centímetro de lado vira de ângulo.
const SKULL_R := 0.93
const NECK_R := 0.60

static var _lock := Mutex.new()
static var _pos := {}
static var _tri := {}


## Ponto da pele, direção para fora e direção de "cima" do desenho. `x` e `y` em centímetros a partir do centro do lugar, vistos
## por quem olha a pele de frente: x para a direita, y para baixo. `s` é o lado: 1 o esquerdo do atleta, -1 o direito.
static func anchor(zone: String, s: float, x: float, y: float) -> Array:
	# O lado esquerdo do atleta fica em -Z.
	var z := -signf(s) if s != 0.0 else 1.0
	match zone:
		"mao":
			# Cima do desenho é o punho; quem olha o dorso da mão esquerda de frente tem o polegar à direita.
			var thumb := x * 0.1 * (1.0 if z < 0.0 else -1.0)
			var at := HAND_A * (0.52 + y * 0.1) + HAND_C * thumb
			return _hit("mao", _side(WRIST + at, z), _side(-HAND_N, z), _side(-HAND_A, z))
		"pe":
			var wide := x * 0.1 * (-1.0 if z < 0.0 else 1.0)
			var at := INSTEP + FOOT_A * (0.62 + y * 0.1) + Vector3(0, 0, wide * z)
			return _hit("pe", _side(at, z), _side(-FOOT_N, z), _side(-FOOT_A, z))
		"cabeca":
			# Ângulo que desce da coroa: o centro fica acima da orelha, e subir leva ao alto da cabeça e ao outro lado.
			var down := deg_to_rad(58.0) + y * 0.1 / SKULL_R
			var around := deg_to_rad(104.0)
			var dir := Vector3(sin(down) * cos(around), cos(down), sin(down) * sin(around) * z)
			var up := Vector3(-cos(down) * cos(around), sin(down), -cos(down) * sin(around) * z)
			# Visto de fora, x anda em volta do alto da cabeça.
			var right := up.cross(dir).normalized()
			var turn := x * 0.1 / SKULL_R
			dir = (dir * cos(turn) + right * sin(turn)).normalized()
			return _hit("cabeca", SKULL + dir * 3.0, -dir, up)
	var spec: Vector3 = {"rosto": Vector3(0.0, 7.05, SKULL_R), "nuca": Vector3(PI, 6.34, NECK_R), "neck": Vector3(deg_to_rad(78.0), 5.98, NECK_R)}[zone]
	var mid := AXIS_X if zone == "rosto" else 0.24
	# No rosto o centro é o meio da bochecha; a nuca é uma só.
	var base := deg_to_rad(46.0) if zone == "rosto" else spec.x
	# Quem olha de frente vê o lado direito do atleta (+Z) à esquerda.
	var angle := base * (z if zone != "nuca" else 1.0) - x * 0.1 / spec.z
	var out := Vector3(cos(angle), 0.0, sin(angle))
	return _hit("cabeca", Vector3(mid, spec.y - y * 0.1, 0.0) + out * 3.0, -out, Vector3.UP)


static func _side(v: Vector3, z: float) -> Vector3:
	return Vector3(v.x, v.y, v.z * z)


## Em que parte da folha cai um ponto da pele. Igual à escolha de `ink_uv`.
static func chart(p: Vector3, group: String) -> int:
	if group == "mao":
		return HAND
	if group == "pe":
		return FOOT
	if p.y > 7.95:
		return CROWN
	if p.y > 6.55 or (p.x > 0.68 and p.y > 5.98) or (p.x < 0.0 and p.y > 5.5):
		return HEAD
	return TRUNK


## Lugar na folha inteira (0 a 1), com a parte nova embaixo.
static func sheet(p: Vector3, where: int, fit: float) -> Vector2:
	var at := Vector2.ZERO
	match where:
		FRONT:
			# A cabeça média do retrato, vista de frente: olho, boca e queixo do molde caem nos dela.
			return Vector2(0.5015 - p.z * 0.325, 0.392 + (7.283 - p.y) * 0.325)
		TRUNK:
			var deep := p.x - TRUNK_X
			return Vector2(atan2(p.z, deep) / TAU, lerpf(0.01, 0.40, ((p.y - 0.486) / 5.4 * 2.56 + 0.47) / 3.47) * fit)
		HEAD:
			at = Vector2(atan2(p.z * 1.13, p.x - AXIS_X) / TAU, 0.01 + (8.05 - p.y) / 2.6 * 0.50)
		CROWN:
			var q := (p - SKULL).normalized()
			at = Vector2(0.235 + q.z / (1.0 + q.y) * 0.3485, 0.76 - q.x / (1.0 + q.y) * 0.3485)
		HAND:
			var h := Vector3(p.x, p.y, absf(p.z)) - WRIST
			at = Vector2((0.495 if p.z > 0.0 else 0.750) + (h.dot(HAND_A) + 0.05) / 1.9 * 0.24, 0.53 + (h.dot(HAND_C) + 0.65) / 1.4 * 0.215)
		FOOT:
			var f := Vector3(p.x, p.y, absf(p.z)) - INSTEP
			at = Vector2((0.495 if p.z > 0.0 else 0.750) + (f.dot(FOOT_A) + 0.05) / 1.9 * 0.24, 0.765 + (f.z + 0.65) / 1.3 * 0.215)
	return Vector2(at.x, BODY + at.y * (1.0 - BODY))


## Vértices e triângulos da pele de cada grupo, guardados na primeira vez.
static func _mesh(group: String) -> Array:
	_lock.lock()
	if not _pos.has(group):
		var d := HumanData.get_one()
		var at := PackedVector3Array()
		var tri := PackedInt32Array()
		var index := {}
		for key: String in ["head", "body"]:
			if key == "head" and group != "cabeca":
				continue
			var t: PackedInt32Array = d.tris[key]
			for i in range(0, t.size(), 3):
				var a := d.pos[d.rpos[t[i]]]
				if group == "cabeca" and (a.y < 5.2 or absf(a.z) > 1.0 or a.y < 5.6 and absf(a.z) > 0.9) or group == "pe" and a.y > -6.9:
					continue
				if group == "mao" and (absf(a.z) < 4.0 or (Vector3(a.x, a.y, absf(a.z)) - WRIST).dot(HAND_A) < -0.3):
					continue
				for k in 3:
					var id := d.rpos[t[i + k]]
					if not index.has(id):
						index[id] = at.size()
						at.append(d.pos[id])
					tri.append(int(index[id]))
		_pos[group] = at
		_tri[group] = tri
	var out := [_pos[group], _tri[group]]
	_lock.unlock()
	return out


## O primeiro encontro de um raio com a pele: [ponto, normal, cima sobre a pele, grupo].
static func _hit(group: String, from: Vector3, dir: Vector3, up: Vector3) -> Array:
	var mesh := _mesh(group)
	var at: PackedVector3Array = mesh[0]
	var tri: PackedInt32Array = mesh[1]
	var best := INF
	var spot := from
	var normal := -dir
	from -= dir * 2.0
	for i in range(0, tri.size(), 3):
		var a := at[tri[i]]
		# Longe do raio nem testa.
		var rel := a - from
		if (rel - dir * rel.dot(dir)).length_squared() > 0.09:
			continue
		var b := at[tri[i + 1]]
		var c := at[tri[i + 2]]
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
		if hit == null:
			continue
		var far := (hit as Vector3 - from).dot(dir)
		if far < best:
			best = far
			spot = hit
			normal = (c - a).cross(b - a).normalized()
	if best == INF:
		return []
	# A direção para fora vem da média da vizinhança, não de um triângulo só.
	var mean := normal
	for i in range(0, tri.size(), 3):
		var a := at[tri[i]]
		if a.distance_squared_to(spot) < 0.05:
			var n := (at[tri[i + 2]] - a).cross(at[tri[i + 1]] - a)
			if n.dot(normal) > 0.0:
				mean += n * 30.0
	normal = mean.normalized()
	up = (up - normal * up.dot(normal)).normalized()
	return [spot, normal, up, group]


## O desenho pronto para gravar: três vezes os pixels do destino, sem nada mais fino que um pixel dele.
static func _ready(art: Image, px: Vector2, flip: bool) -> Image:
	var size := Vector2i(maxi(2, roundi(px.x)), maxi(2, roundi(px.y)))
	var stamp := art.duplicate() as Image
	if size.x < stamp.get_width():
		stamp.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	stamp.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_CUBIC)
	if flip:
		stamp.flip_x()
	return stamp


## Folha do rosto para o retrato: a cabeça média de frente, com as peças do rosto e da cabeça. Vazia quando não há nenhuma.
static func face_sheet(pieces: Array, dark: float) -> Image:
	var image: Image
	for pc: Dictionary in pieces:
		if not pc.has("cm") or String(pc.z) not in ["rosto", "cabeca"]:
			continue
		var plate := InkPlate.image(InkPlate.plate_of(pc), 1)
		if plate == null:
			continue
		if image == null:
			image = Image.create(512, 512, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
		press(image, plate, InkPlate.ink_of(pc, dark, true), anchor(String(pc.z), float(pc.sx), float(pc.x), float(pc.y)), InkPlate.size_cm(pc, plate),
			float(pc.angle), bool(pc.flip), 1.0, true)
	if image != null:
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
	return image


## Grava a chapa `art` com `size` centímetros, girada `turn` radianos, no ponto `place` de `anchor`. `ink` é a cor e a força da
## tinta (`InkPlate.ink_of`). `front`: em vez da folha do boneco, a da cabeça vista de frente.
static func press(image: Image, art: Image, ink: Vector4i, place: Array, size: Vector2, turn: float, flip: bool, fit: float, front := false) -> void:
	if place.is_empty() or size.x < 0.1 or size.y < 0.1:
		return
	var spot: Vector3 = place[0]
	var normal: Vector3 = place[1]
	var up: Vector3 = (place[2] as Vector3).rotated(normal, -turn)
	var right := up.cross(normal)
	var mesh := _mesh(String(place[3]))
	var at: PackedVector3Array = mesh[0]
	var tri: PackedInt32Array = mesh[1]
	var w := image.get_width()
	var h := image.get_height()
	var dense := (1.0 - BODY) * h * 0.50 / 26.0 if place[3] == "cabeca" else w * 0.24 / 19.0
	if front:
		dense = w * 0.0325
	var stamp := _ready(art, size * dense, flip)
	var aw := stamp.get_width()
	var ah := stamp.get_height()
	var src := stamp.get_data()
	var out := image.get_data()
	# Centímetros andados sobre a pele a partir do ponto, na esfera que encosta nele.
	var reach := size.length() * 0.05 + 0.25
	var flat := PackedVector2Array()
	flat.resize(at.size())
	var near := PackedByteArray()
	near.resize(at.size())
	for i in at.size():
		var d := at[i] - spot
		var far := d.length()
		if far > reach:
			continue
		var deep := d.dot(normal)
		var side := Vector2(d.dot(right), -d.dot(up))
		var along := side.length()
		if along > 0.0001:
			var bend := clampf(absf(deep) / far, 0.0, 0.95)
			side *= far * (asin(bend) / bend if bend > 0.01 else 1.0) / along
		flat[i] = Vector2((side.x * 10.0 / size.x + 0.5) * aw, (side.y * 10.0 / size.y + 0.5) * ah)
		near[i] = 1
	var group := String(place[3])
	for i in range(0, tri.size(), 3):
		var ia := tri[i]
		var ib := tri[i + 1]
		var ic := tri[i + 2]
		if near[ia] + near[ib] + near[ic] < 3:
			continue
		var fa := flat[ia]
		var fb := flat[ib]
		var fc := flat[ic]
		var lo := fa.min(fb).min(fc)
		var hi := fa.max(fb).max(fc)
		if hi.x < 0.0 or hi.y < 0.0 or lo.x > aw or lo.y > ah:
			continue
		var pa := at[ia]
		var pb := at[ib]
		var pc := at[ic]
		var facing := (pc - pa).cross(pb - pa)
		if facing.dot(normal) <= 0.0:
			continue
		if front:
			if facing.x > 0.0:
				_fill(out, w, h, sheet(pa, FRONT, 1.0) * w, sheet(pb, FRONT, 1.0) * w, sheet(pc, FRONT, 1.0) * w, fa, fb, fc, src, aw, ah, ink)
			continue
		# Na divisa o triângulo entra nas duas partes, e o shader lê a que for dele.
		var seen := 0
		for p: Vector3 in [pa, pb, pc]:
			var where := chart(p, group)
			if seen & (1 << where):
				continue
			seen |= 1 << where
			var qa := sheet(pa, where, fit)
			var qb := sheet(pb, where, fit)
			var qc := sheet(pc, where, fit)
			if where == HEAD or where == TRUNK:
				# A volta da folha fecha na frente: o triângulo inteiro fica do mesmo lado.
				qb.x += roundf(qa.x - qb.x)
				qc.x += roundf(qa.x - qc.x)
			_fill(out, w, h, Vector2(qa.x * w, qa.y * h), Vector2(qb.x * w, qb.y * h), Vector2(qc.x * w, qc.y * h), fa, fb, fc, src, aw, ah, ink)
	image.set_data(w, h, false, Image.FORMAT_RGBA8, out)


## Um triângulo da folha com o desenho por cima. Cada pixel é de um triângulo só.
static func _fill(out: PackedByteArray, w: int, h: int, a: Vector2, b: Vector2, c: Vector2, fa: Vector2, fb: Vector2, fc: Vector2, src: PackedByteArray, aw: int, ah: int, ink: Vector4i) -> void:
	var ab := b - a
	var ac := c - a
	var area := ab.cross(ac)
	if absf(area) < 0.0001:
		return
	# Quanto o desenho anda por pixel da folha para o lado e para baixo.
	var gx := ((fb - fa) * ac.y - (fc - fa) * ab.y) / area
	var gy := ((fc - fa) * ab.x - (fb - fa) * ac.x) / area
	var p0 := a
	var p1 := b
	var p2 := c
	var t: Vector2
	if p1.y < p0.y:
		t = p0; p0 = p1; p1 = t
	if p2.y < p0.y:
		t = p0; p0 = p2; p2 = t
	if p2.y < p1.y:
		t = p1; p1 = p2; p2 = t
	for y in range(maxi(0, ceili(p0.y - 0.5)), mini(h, ceili(p2.y - 0.5))):
		var line := y + 0.5
		var x0 := p0.x + (p2.x - p0.x) * (line - p0.y) / (p2.y - p0.y)
		var x1 := p0.x + (p1.x - p0.x) * (line - p0.y) / (p1.y - p0.y) if line < p1.y else p1.x + (p2.x - p1.x) * (line - p1.y) / (p2.y - p1.y)
		if x1 < x0:
			var swap := x0
			x0 = x1
			x1 = swap
		var from := ceili(x0 - 0.5)
		var to := ceili(x1 - 0.5)
		if to <= from:
			continue
		var s := fa + gx * (from + 0.5 - a.x) + gy * (line - a.y)
		var sx := s.x
		var sy := s.y
		var dx := gx.x
		var dy := gx.y
		for x in range(from, to):
			if sx >= 0.0 and sy >= 0.0 and sx < aw and sy < ah:
				var k := src[(int(sy) * aw + int(sx)) * 4 + 3]
				if k > 2:
					k = k * ink.w / 255
					var at := (y * w + (x if x >= 0 and x < w else posmod(x, w))) * 4
					var keep := 255 - k
					out[at] = (out[at] * keep + ink.x * k) / 255
					out[at + 1] = (out[at + 1] * keep + ink.y * k) / 255
					out[at + 2] = (out[at + 2] * keep + ink.z * k) / 255
			sx += dx
			sy += dy


## Grava um desenho numa imagem por uma grade: `map` recebe o ponto do desenho, de -0,5 a 0,5 nos dois eixos, e devolve o
## pixel da imagem e, em z, quanto daquele ponto da pele está à vista: some em 0 e fica inteiro de 1 para cima.
static func drape(image: Image, art: Image, ink: Vector4i, px: Vector2, flip: bool, map: Callable) -> void:
	var stamp := _ready(art, px, flip)
	var aw := stamp.get_width()
	var ah := stamp.get_height()
	var src := stamp.get_data()
	var out := image.get_data()
	var w := image.get_width()
	var h := image.get_height()
	const N := 14
	var at := PackedVector3Array()
	for j in N + 1:
		for i in N + 1:
			at.append(map.call(Vector2(float(i) / N - 0.5, float(j) / N - 0.5)))
	for j in N:
		for i in N:
			var k := j * (N + 1) + i
			var a := at[k]
			var b := at[k + 1]
			var c := at[k + N + 1]
			var d := at[k + N + 2]
			var seen := clampf((a.z + b.z + c.z + d.z) * 0.25, 0.0, 1.0)
			if minf(minf(a.z, b.z), minf(c.z, d.z)) <= 0.0 or seen < 0.02:
				continue
			var tone := Vector4i(ink.x, ink.y, ink.z, roundi(ink.w * seen))
			var fa := Vector2(float(i) / N * aw, float(j) / N * ah)
			var fd := Vector2(float(i + 1) / N * aw, float(j + 1) / N * ah)
			var fb := Vector2(fd.x, fa.y)
			var fc := Vector2(fa.x, fd.y)
			_fill(out, w, h, Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y), fa, fb, fc, src, aw, ah, tone)
			_fill(out, w, h, Vector2(b.x, b.y), Vector2(d.x, d.y), Vector2(c.x, c.y), fb, fd, fc, src, aw, ah, tone)
	image.set_data(w, h, false, Image.FORMAT_RGBA8, out)
