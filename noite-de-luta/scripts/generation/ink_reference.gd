extends RefCounted
## A foto e a máscara vivem apenas na tela. O editor recebe opções de InkStudio.
const MAX_FILE := 24 * 1024 * 1024
const MAX_PIXELS := 25000000
const GRID := 7
const AXES := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(1, -1)]
var _catalog := {}


# Recusar imagens gigantes antes de alocar a superfície descomprimida.
static func _dimensions(b: PackedByteArray) -> Vector2i:
	if b.size() < 30:
		return Vector2i.ZERO
	if b[0] == 137 and b[1] == 80 and b.decode_u32(12) == 0x52444849: # IHDR
		return Vector2i(_big16(b, 16) * 65536 + _big16(b, 18), _big16(b, 20) * 65536 + _big16(b, 22))
	if b.decode_u32(0) == 0x46464952 and b.decode_u32(8) == 0x50424557: # RIFF WEBP
		match b.slice(12,16).get_string_from_ascii():
			"VP8X":
				return Vector2i(1 + b.decode_u16(24) + b[26] * 65536, 1 + b.decode_u16(27) + b[29] * 65536)
			"VP8 ":
				return Vector2i(b.decode_u16(26) & 16383, b.decode_u16(28) & 16383)
			"VP8L":
				var info := b.decode_u32(21)
				return Vector2i(1 + (info & 16383), 1 + ((info >> 14) & 16383))
	if b[0] == 255 and b[1] == 216: # JPEG, pular tabelas e metadados
		var pos := 2
		while pos + 9 <= b.size() and b[pos] == 255 and pos < 2097152:
			var tag := b[pos + 1]
			if tag == 255:
				pos += 1
				continue
			if tag in [192,193,194,195,197,198,199,201,202,203,205,206,207]:
				return Vector2i(_big16(b, pos + 7), _big16(b, pos + 5))
			var length := _big16(b, pos + 2)
			if length < 2 or tag in [217,218]:
				break
			pos += length + 2
	return Vector2i.ZERO


static func _big16(b: PackedByteArray, i: int) -> int:
	return b[i] * 256 + b[i + 1]


static func decode(buf: PackedByteArray) -> Image:
	if buf.size() > MAX_FILE:
		return null
	var wh := _dimensions(buf)
	if mini(wh.x,wh.y) < 64 or maxi(wh.x,wh.y) > 10000 or wh.x * wh.y > MAX_PIXELS:
		return null
	var img := RealPhotos.image_from_buffer(buf)
	if img == null or img.get_size() != wh or not img.get_used_rect().has_area():
		return null
	var scale_k := minf(1.0, 1600.0 / maxi(wh.x,wh.y))
	if scale_k < 1.0:
		img.resize(roundi(wh.x * scale_k), roundi(wh.y * scale_k), Image.INTERPOLATE_BILINEAR)
	return img


static func read_photo(path: String) -> Image:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE:
		return null
	return decode(file.get_buffer(file.get_length()))


# O contraste é relativo à pele nas DUAS margens do traço. Um gradiente
# de iluminação ou a borda de uma peça de roupa têm contraste de um só lado.
static func _margin(light: PackedFloat32Array, w: int, h: int, x: int, y: int) -> int:
	var ref := -1
	var best := 0.0
	for r: int in [4, 13, 26]:
		for axis: Vector2i in AXES:
			var step := axis * r
			if abs(step.x) > mini(x, w - 1 - x) or abs(step.y) > mini(y, h - 1 - y):
				continue
			var a := y * w + x - step.x - step.y * w
			var b := y * w + x + step.x + step.y * w
			var v := minf(light[a], light[b])
			if v > best:
				best = v
				ref = a if light[a] < light[b] else b
	return ref


static func measure(photo: Image, region: Rect2, sensitivity := 1) -> Dictionary:
	if photo == null or photo.is_empty():
		return {}
	var dims := Vector2(photo.get_size())
	var rect := Rect2i(Rect2(region.position * dims, region.size * dims)).intersection(Rect2i(Vector2i.ZERO, photo.get_size()))
	if mini(rect.size.x, rect.size.y) < 8:
		return {}
	var img := photo.get_region(rect)
	var scale_k := minf(1.0, 112.0 / maxi(img.get_width(), img.get_height()))
	var w := maxi(1, roundi(img.get_width() * scale_k))
	var h := maxi(1, roundi(img.get_height() * scale_k))
	img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var light := PackedFloat32Array()
	light.resize(w * h)
	for y in h:
		for x in w:
			var px := img.get_pixel(x,y)
			if px.a >= 0.8:
				light[y*w+x] = maxf(0.001, px.get_luminance())
	var mask := Image.create(w,h,false,Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	var samples := PackedVector2Array()
	var pigment := Vector3.ZERO
	var contrast := 0.0
	var threshold := [0.41,0.27,0.16][clampi(sensitivity,0,2)] as float
	var bounds := Rect2()
	for y in h:
		for x in w:
			var lum := light[y*w+x]
			if lum == 0.0:
				continue
			var idx := _margin(light,w,h,x,y)
			if idx < 0 or light[idx]-lum < maxf(0.043, light[idx]*threshold):
				continue
			var bg := img.get_pixel(idx % w, idx / w)
			var fg := img.get_pixel(x,y)
			pigment += Vector3(fg.r/maxf(0.05,bg.r),fg.g/maxf(0.05,bg.g),fg.b/maxf(0.05,bg.b)).min(Vector3.ONE)
			contrast += 1.0 - lum / light[idx]
			mask.set_pixel(x,y,Color(0.19,1.0,0.84,0.69))
			var point := Vector2(x,y)
			bounds = Rect2(point,Vector2.ZERO) if samples.is_empty() else bounds.expand(point)
			samples.append(point)
	var n := samples.size()
	if n < maxi(16,roundi(w*h*0.004)) or n > w*h*0.73 or minf(bounds.size.x,bounds.size.y) < 3.0:
		return {}
	var perimeter := 0
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	var center := Vector2.ZERO
	for pt: Vector2 in samples:
		center += pt / n
	for pt: Vector2 in samples:
		var delta := pt - center
		xx += delta.x * delta.x
		yy += delta.y * delta.y
		xy += delta.x * delta.y
		for v: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
			var p := Vector2i(pt + v)
			if p.x < 0 or p.x >= w or p.y < 0 or p.y >= h or mask.get_pixelv(p).a == 0:
				perimeter += 1
	var angle := wrapf(rad_to_deg(0.5 * atan2(2 * xy, xx-yy)), -45.0,45.0)
	var strong_axis := Vector2(xx-yy,2*xy).length() > (xx + yy)*0.30
	var turn := 1 if absf(angle) < 8.0 or not strong_axis else (2 if angle > 0 else 0)
	var coverage := float(n) / ((bounds.size.x+1)*(bounds.size.y+1))
	var span := maxf(bounds.size.x/w,bounds.size.y/h)
	var finish := 2 if perimeter > n*1.65 else (3 if coverage > 0.48 else 1)
	var spec := {"tone":_tone(pigment / n),"size":2 if span > 0.70 else (1 if span > 0.45 else 0),
		"turn":turn,"finish":finish,"wear":2 if contrast/n < 0.37 else (1 if contrast/n > 0.68 else 0)}
	return {"mask":mask, "signature":_signature(samples,bounds), "spec":spec, "coverage":coverage}


static func _tone(ratio: Vector3) -> int:
	# A tinta escura neutra pode ficar levemente azulada sobre a pele.
	if ratio[ratio.max_axis_index()] - ratio[ratio.min_axis_index()] < 0.18:
		return 1 if ratio.y < 0.43 else 7
	var best := INF
	var chosen := 1
	for i in InkArt.INK_MULT.size():
		var color: Color = InkArt.INK_MULT[i]
		var dye := Vector3(color.r,color.g,color.b)
		var dist := ratio.normalized().distance_squared_to(dye.normalized()) + 0.35 * ratio.distance_squared_to(dye)
		if dist < best:
			best = dist
			chosen = i + 1
	return chosen


# Silhueta em quadrículas normalizadas. Comparar a distribuição dos traços
# reais do catálogo, inclusive espelhados, sem tentar reconhecer o tema da foto.
static func _signature(samples: PackedVector2Array, bounds: Rect2) -> PackedFloat32Array:
	var bins := PackedFloat32Array()
	bins.resize(GRID*GRID + 1)
	var wh := bounds.size.max(Vector2(0.001,0.001))
	for pt: Vector2 in samples:
		var p := ((pt - bounds.position) / wh) * (GRID - 0.001)
		bins[int(p.y)*GRID + int(p.x)] += 1
	for i in GRID*GRID:
		bins[i] = sqrt(bins[i] / maxf(1,samples.size()))
	bins[GRID*GRID] = log(wh.x / wh.y)
	return bins


func ranked(study: Dictionary, zone: String, side: float, seed_value: int, age: int) -> Array:
	if study.is_empty() or zone not in InkStudio.ZONES:
		return []
	var ranked_list := []
	var target: PackedFloat32Array = study.signature
	for id: String in InkStudio.available(zone):
		var key := [id,zone,side,seed_value]
		if not _catalog.has(key):
			var piece := InkStudio.piece(zone,side,{"m":id},seed_value,age)
			var samples := PackedVector2Array()
			var bounds := Rect2()
			for line: PackedVector2Array in InkArt.outlines(InkArt.motif(piece)):
				for pt: Vector2 in line:
					bounds = Rect2(pt,Vector2.ZERO) if samples.is_empty() else bounds.expand(pt)
					samples.append(pt)
			if samples.is_empty():
				continue
			_catalog[key] = _signature(samples,bounds)
		var ref: PackedFloat32Array = _catalog[key]
		var same := 0.0
		var mirror := 0.0
		for i in GRID * GRID:
			same += target[i]*ref[i]
			mirror += target[i]*ref[i - 2 * (i % GRID) + GRID - 1]
		var score := maxf(same,mirror) - 0.22 * absf(target[GRID*GRID] - ref[GRID*GRID])
		ranked_list.append({"m":id,"flip":mirror > same+0.015,"score":score})
	ranked_list.sort_custom(func(a: Dictionary,b: Dictionary): return a.score > b.score)
	return ranked_list


static func propose(previous: Dictionary, zone: String, side: float, spec: Dictionary, female: bool) -> Dictionary:
	var result := InkStudio.clean(previous)
	if zone not in InkStudio.ZONES or (female and zone in InkStudio.COVERED) or spec.get("m","") not in InkStudio.available(zone):
		return result
	for conflict: String in (["pec_l","pec_r","sternum"] if zone == "chest" else (["chest"] if zone in ["pec","sternum"] else [])):
		if result.get(conflict,{}).get("m","none") != "none":
			result.erase(conflict)
	result[InkStudio.slot(zone,side)] = spec
	return InkStudio.clean(result)
