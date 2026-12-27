extends RefCounted
## Medição direta na miniatura com transparência ou fundo de estúdio.
## Usa apenas seções ligadas à pessoa, sem preencher uma oclusão com a largura média.
const Scan := preload("res://scripts/generation/body_capture.gd")


static func _runs(image: Image, rect: Rect2i, y: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var start := -1
	for x in range(rect.position.x, rect.end.x + 1):
		if x < rect.end.x and image.get_pixel(x, y).a > 0.55:
			if start < 0:
				start = x
		elif start >= 0:
			if x - start >= 0.010 * rect.size.y:
				out.append(Vector2((x + start) * 0.5, x - start))
			start = -1
	return out


static func _paired(a: Vector2, b: Vector2, height: float) -> float:
	# Não trocar a coxa por uma luva ou a canela por uma sombra.
	if absf(a.y-b.y) > maxf(a.y,b.y)*0.25:
		return 0.0
	return 0.5 * (a.y+b.y) / height


static func _median(samples: Array[float], q := 0.5) -> float:
	samples.sort()
	return samples[roundi(float(samples.size() - 1) * q)]


static func _measure(rows: Array, key: String, first: int, last: int, mid: float, h: float, part: String, q: float) -> float:
	var values: Array[float] = []
	var bounds: Array = Scan.LIMITS[key]
	for y in range(first,last+1):
		var spans: Array[Vector2] = rows[y]
		var n := 0.0
		if part == "legs":
			if spans.size() == 2 and spans[0].x < mid and spans[1].x > mid and absf(0.5*(spans[0].x+spans[1].x)-mid) < h*0.055:
				n = _paired(spans[0],spans[1],h)
		elif part == "arms":
			if spans.size() == 3 and absf(spans[1].x-mid) < h*0.052 and spans[1].y > h*0.11:
				n = _paired(spans[0],spans[2],h)
		else:
			for span in spans:
				if absf(span.x-mid) < h*0.045 and span.x-span.y*0.5 < mid and span.x+span.y*0.5 > mid:
					n = span.y/h
					break
		if n >= bounds[0] and n <= bounds[1]:
			values.append(n)
	if values.size() < maxi(4,ceili((last-first)*0.25)):
		return 0.0
	var result := _median(values,q)
	var neighbors := 0
	for value: float in values:
		if absf(value-result) < 0.10*result:
			neighbors += 1
	return result if neighbors >= maxi(4,ceili(values.size()*0.33)) else 0.0


static func capture(image: Image, opaque_studio := false) -> Dictionary:
	if image == null:
		return {}
	var rect := image.get_used_rect()
	var h := float(rect.size.y)
	var mid := float(rect.get_center().x)
	if h < 160 or rect.size.x < h*0.19 or rect.size.x > h*0.72:
		return {}
	# O vão entre ombro e quadril pode ficar cercado por uma luva.
	# Só recortar bolsões internos com a cor confirmada nas duas bordas.
	if opaque_studio:
		image = image.duplicate()
		for y in range(rect.position.y + int(0.24*h),rect.position.y + int(0.54*h)):
			var left := image.get_pixel(1,y)
			var right := image.get_pixel(image.get_width()-2,y)
			var bg := Vector3(left.r,left.g,left.b)
			if left.a > 0.0 or right.a > 0.0 or bg.distance_squared_to(Vector3(right.r,right.g,right.b)) > 0.002:
				continue
			for x in range(rect.position.x,rect.end.x):
				if absf(x-mid) < h*0.062:
					continue
				var c := image.get_pixel(x,y)
				if c.a > 0.0 and bg.distance_squared_to(Vector3(c.r,c.g,c.b)) < 0.0025:
					image.set_pixel(x,y,Color.TRANSPARENT)
	var rows := []
	for i in 201:
		rows.append(_runs(image,rect,rect.position.y + roundi((h-1)*i*0.005)))
	var m := {}
	for spec: Array in [
			["neck",12,16,"body",0.20], ["shoulder",17,25,"body",0.73],
			["chest",26,34,"body",0.58], ["waist",34,43,"body",0.25], ["hips",46,52,"body",0.48],
			["arm",26,34,"arms",0.58], ["forearm",36,45,"arms",0.67], ["wrist",44,49,"arms",0.21],
			["thigh",57,69,"legs",0.54], ["calf",76,88,"legs",0.74], ["ankle",89,95,"legs",0.21]]:
		var value := _measure(rows,spec[0],spec[1]*2,spec[2]*2,mid,h,spec[3],spec[4])
		if value > 0.0:
			m[spec[0]] = snappedf(value,0.00001)
	# Pés e tronco precisam existir em faixas distintas. Não usar uma foto
	# cortada na cintura como se fosse o corpo inteiro.
	if not m.has_all(["waist","shoulder","calf","ankle"]) or m.waist >= m.shoulder or m.ankle >= m.calf:
		return {}
	var data := {"format":"CPS1","photos":1,"measures":m}
	return data if Scan.valid(data) else {}
