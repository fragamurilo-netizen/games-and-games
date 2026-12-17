class_name UfcArt
extends RefCounted
## Artes enviadas pelo dono: octógono dourado, octógono vermelho, grade da noite
## e os dois cinturões do UFC. Ficam em assets/brand/ufc.


const DIR := "res://assets/brand/ufc/"
static var _tex: Dictionary = {}


## Decodifica as artes uma vez, depois do primeiro quadro, para o confronto
## e o perfil não fazerem isso no toque.
static func warm() -> void:
	for name: String in ["ouro.png", "vermelho.png", "noite.png", "cinturao.png", "cinturao_ombro.png", "versus.png"]:
		_load(name)


static func _load(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var path := DIR + name
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex[name] = tex
	return tex


static func gold() -> Texture2D:
	return _load("ouro.png")


static func red() -> Texture2D:
	return _load("vermelho.png")


static func night() -> Texture2D:
	return _load("noite.png")


static func belt() -> Texture2D:
	return _load("cinturao.png")


static func shoulder() -> Texture2D:
	return _load("cinturao_ombro.png")


static func versus() -> Texture2D:
	return _load("versus.png")
