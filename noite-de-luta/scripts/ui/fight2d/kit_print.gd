extends RefCounted
## Mesmo molde e sublimação da pesagem e da vista de lado. A máscara é
## independente de cor, atleta e resolução. No máximo 20 estampas x 3 traços.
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
	for strip: Array in Wardrobe.INLAYS.get(pattern,[]):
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
