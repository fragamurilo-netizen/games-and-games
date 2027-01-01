class_name UfcArt
extends RefCounted
## Artes enviadas pelo dono: octógono dourado, octógono vermelho, grade da noite
## e os dois cinturões do UFC. Ficam em assets/brand/ufc.


const DIR := "res://assets/brand/ufc/"
static var _tex: Dictionary = {}


## Decodifica as artes uma vez, depois do primeiro quadro, para o confronto
## e o perfil não fazerem isso no toque. As fotos dos cinturões ficam de fora: quem desenha agora é o BeltStudio.
static func warm() -> void:
	for name: String in ["ouro.png", "vermelho.png", "noite.png", "versus.png"]:
		_load(name)


static func _load(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var path := DIR + name
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex[name] = tex
	return tex


static func gold() -> Texture2D:
	return null if MirrorWorld.active() else _load("ouro.png")


static func red() -> Texture2D:
	return null if MirrorWorld.active() else _load("vermelho.png")


static func night() -> Texture2D:
	return _load("noite.png")


static func belt() -> Texture2D:
	return null if MirrorWorld.active() else _load("cinturao.png")


## 3.36: só a placa do meio do cinturão (as tiras da foto são claras e somem no fundo escuro).
static func plate() -> Texture2D:
	var b := belt()
	if b == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = b
	var k := float(b.get_width()) / 720.0
	at.region = Rect2(Vector2(252, 104) * k, Vector2(220, 200) * k)
	return at


static func shoulder() -> Texture2D:
	return null if MirrorWorld.active() else _load("cinturao_ombro.png")


static func versus() -> Texture2D:
	return _load("versus.png")


static var _fades := {}


static func _fade(vertical: bool, stops: PackedFloat32Array, alphas: PackedFloat32Array) -> GradientTexture2D:
	var key := "%s%s%s" % [vertical, stops, alphas]
	if _fades.has(key):
		return _fades[key]
	var g := Gradient.new()
	var colors := PackedColorArray()
	for a in alphas:
		colors.append(Color(0, 0, 0, a))
	g.offsets = stops
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 1 if vertical else 256
	t.height = 256 if vertical else 1
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	_fades[key] = t
	return t


static func stage_plate(art: Control, plate: Texture2D) -> void:
	var w := art.size.x
	var h := art.size.y
	var x0 := w * 0.34
	var dst := Rect2(x0, 0, w - x0, h)
	var tex := plate.get_size()
	var scale := maxf(dst.size.x / tex.x, dst.size.y / tex.y)
	var src_size := dst.size / scale
	var src := Rect2((tex - src_size) * Vector2(0.5, 0.42), src_size)
	art.draw_texture_rect_region(plate, dst, src, Color(0.86, 0.84, 0.8))
	# Luz quente atrás da cabeça, sem bordas.
	var glow := Vector2(w - h * 0.42, h * 0.38)
	for i in 6:
		var t := float(i) / 5.0
		art.draw_circle(glow, h * (0.18 + t * 0.42), Color(1.0, 0.86, 0.55, 0.05 * (1.0 - t)))
	var steps := PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	art.draw_texture_rect(_fade(false, steps, PackedFloat32Array([1.0, 0.82, 0.32, 0.0])), Rect2(x0, 0, dst.size.x * 0.62, h), false)
	art.draw_texture_rect(_fade(false, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.0, 0.7])), Rect2(w - 26, 0, 26, h), false)
	art.draw_texture_rect(_fade(true, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.75, 0.0])), Rect2(x0, 0, dst.size.x, h * 0.24), false)
	art.draw_texture_rect(_fade(true, PackedFloat32Array([0.0, 1.0]), PackedFloat32Array([0.0, 0.85])), Rect2(x0, h * 0.7, dst.size.x, h * 0.3 + 1), false)
