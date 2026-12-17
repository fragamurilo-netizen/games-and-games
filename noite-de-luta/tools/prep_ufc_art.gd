extends SceneTree
## Recorta os fundos e tira o preto dos cinturões enviados pelo dono.
## godot --headless --path . --script res://tools/prep_ufc_art.gd

const SRC := "/home/ubuntu/.cursor/projects/workspace/uploads/"
const OUT := "res://assets/brand/ufc/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_plate("599e4a853d1b28758900617a2c6ce932f0952fa2a75d53c1683d989e46b5ab53_dbfe.png", "ouro.png", 480)
	_plate("9458d4fa006e518109a6ebc59db990e28643205b6b1bbeb5592950f0ea4cb11b_0f50.png", "vermelho.png", 480)
	_plate("3f97e09966908be799f0f245cf228644fb675ea1422261ac4a33418f468e99b3_b7a2.png", "noite.png", 540)
	_belt("8ef560992843d5a10195af4815014459e4ebf163f26957161fea07c8b5da92ce_0ae7.png", "cinturao.png", 720)
	_belt("3f7d832e2116876647c6d7c802d5e0893a9af81a630bb94f420ef3c78543970a_85fb.png", "cinturao_ombro.png", 640)
	_plate("523b1ce15e70d289d319b9afe61fc353fb09cef0d54ac0e7344560a70bdd2634_5583.png", "versus.png", 960)
	quit(0)


func _plate(src: String, name: String, width: int) -> void:
	var img := Image.load_from_file(SRC + src)
	if img == null:
		push_error("sem " + src)
		return
	var h := int(round(float(img.get_height()) * float(width) / float(img.get_width())))
	img.resize(width, h, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT + name))
	print(name, " ", img.get_width(), "x", img.get_height())


func _belt(src: String, name: String, longest: int) -> void:
	var img := Image.load_from_file(SRC + src)
	if img == null:
		push_error("sem " + src)
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	_knock_black(img)
	var used := img.get_used_rect()
	if used.size.x > 8 and used.size.y > 8:
		img = img.get_region(used)
	var scale := float(longest) / float(maxi(img.get_width(), img.get_height()))
	if scale < 1.0:
		img.resize(maxi(1, int(img.get_width() * scale)), maxi(1, int(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT + name))
	print(name, " ", img.get_width(), "x", img.get_height(), " used")


func _knock_black(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w:
		_seed(img, seen, stack, x, 0)
		_seed(img, seen, stack, x, h - 1)
	for y in h:
		_seed(img, seen, stack, 0, y)
		_seed(img, seen, stack, w - 1, y)
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for n: Vector2i in [Vector2i(p.x + 1, p.y), Vector2i(p.x - 1, p.y), Vector2i(p.x, p.y + 1), Vector2i(p.x, p.y - 1)]:
			_seed(img, seen, stack, n.x, n.y)


func _seed(img: Image, seen: PackedByteArray, stack: Array[Vector2i], x: int, y: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	if seen[i] != 0:
		return
	var c := img.get_pixel(x, y)
	if not _backdrop(c):
		return
	seen[i] = 1
	c.a = 0.0
	img.set_pixel(x, y, c)
	stack.append(Vector2i(x, y))


func _backdrop(c: Color) -> bool:
	var v := maxf(c.r, maxf(c.g, c.b))
	var s := v - minf(c.r, minf(c.g, c.b))
	return v < 0.11 or (v < 0.16 and s < 0.05)
