extends RefCounted
## Mesmo molde e sublimação da pesagem e da vista de lado. A máscara é
## independente de cor, atleta e resolução. No máximo 20 estampas x 3 traços.
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
const SIZE := 128
static var _textures := {}


static func get_pattern(pattern: int, width: float) -> Texture2D:
	if pattern < 1 or pattern >= Wardrobe.PANELS.size():
		return null
	var weight := 0 if width < 0.8 else (2 if width > 1.25 else 1)
	var key := pattern * 3 + weight
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(mask(pattern,[0.65,1.0,1.82][weight]))
	return _textures[key]


static func mask(pattern: int, width: float) -> Image:
	var img := Image.create(SIZE,SIZE,false,Image.FORMAT_L8)
	for strip: Array in Wardrobe.inlays(pattern, width):
		var pigment := Color.WHITE * float(strip[0])
		for i in range(2,strip.size()):
			var p: Vector4 = strip[i-1] * SIZE
			var q: Vector4 = strip[i] * SIZE
			_triangle(img,Vector2(p.x,p.y),Vector2(p.z,p.w),Vector2(q.x,q.y),pigment)
			_triangle(img,Vector2(q.z,q.w),Vector2(p.z,p.w),Vector2(q.x,q.y),pigment)
	var radius := SIZE * width * (0.031 if pattern == 2 else 0.015)
	for line: Vector4 in Wardrobe.PANELS[pattern]:
		var a := Vector2(line.x,line.y) * SIZE
		var b := Vector2(line.z,line.w) * SIZE
		var d := b-a
		var steps := maxi(1,ceili(d.length()))
		for i in steps+1:
			var p := a.lerp(b,float(i)/steps)
			for y in range(maxi(0,floori(p.y-radius)),mini(SIZE,ceili(p.y+radius+1.0))):
				for x in range(maxi(0,floori(p.x-radius)),mini(SIZE,ceili(p.x+radius+1.0))):
					var k := clampf(radius+0.54-p.distance_to(Vector2(x+0.5,y+0.5)),0.0,1.0)*0.72
					if k > img.get_pixel(x,y).r:
						img.set_pixel(x,y,Color(k,k,k))
	img.generate_mipmaps()
	return img


static func _triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var lo := a.min(b).min(c)
	var hi := a.max(b).max(c)
	for y in range(maxi(0,floori(lo.y)),mini(SIZE,ceili(hi.y))):
		for x in range(maxi(0,floori(lo.x)),mini(SIZE,ceili(hi.x))):
			if Geometry2D.point_is_inside_triangle(Vector2(x+0.5,y+0.5),a,b,c):
				img.set_pixel(x,y,color)


## Uma prancha compartilhada por todos os uniformes de cada categoria.
## Acima, a etiqueta do cós. Abaixo, o escudo já usado na vista lateral.
## Máscara branca para a linha e preta para o fundo bordado.
static func emblem(champion: bool) -> Texture2D:
	var key := -2 if champion else -1
	if _textures.has(key):
		return _textures[key]
	var img := Image.create(320, 256, false, Image.FORMAT_RGBA8)
	var ink := Color("#F4F6FA") if not champion else Color("#F0C46A")
	# Letra de verdade, de bordado: o traço de uma espessura só parecia escrito à mão.
	var word := KitBrands.letters("CAGEPULSE", KitBrands.FACES[1], 96)
	word.resize(276, 66, Image.INTERPOLATE_LANCZOS)
	for y in word.get_height():
		for x in word.get_width():
			var cover := word.get_pixel(x, y).r
			if cover > 0.0:
				img.set_pixel(22 + x + roundi((33 - y) * 0.2), 8 + y, Color(ink, cover))
	var placement := Transform2D(Vector2(78,0), Vector2(0,78), Vector2(160,162))
	var badge := placement * Wardrobe.BADGE
	for y in range(91,243):
		for x in range(84,236):
			if Geometry2D.is_point_in_polygon(Vector2(x,y), badge):
				img.set_pixel(x,y,Color("#0F1420"))
	badge.append(badge[0])
	_stroke(img, badge, ink, 5.0)
	_stroke(img, placement * (Wardrobe.CROWN if champion else Wardrobe.PULSE), ink, 4.8)
	if champion:
		img.fill_rect(Rect2i(128,185,64,7),ink)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_textures[key] = tex
	return tex


static func _stroke(img: Image, path: PackedVector2Array, ink: Color, radius: float) -> void:
	for i in range(1, path.size()):
		var a := path[i-1]
		var b := path[i]
		var area := Rect2(a,Vector2.ZERO).expand(b).grow(radius + 1.0)
		for y in range(floori(area.position.y), ceili(area.end.y)):
			for x in range(floori(area.position.x), ceili(area.end.x)):
				var p := Vector2(x+0.5,y+0.5)
				var coverage := clampf(radius + 0.5 - p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b)), 0.0, 1.0)
				if coverage > 0.0:
					img.set_pixel(x, y, img.get_pixel(x, y).blend(Color(ink,coverage)))
