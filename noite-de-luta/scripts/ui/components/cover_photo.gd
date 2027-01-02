extends RefCounted
## A foto que o jogador escolhe para abrir o menu. Fica só neste aparelho, em user://capas/, com o
## enquadramento dela. Sem foto escolhida, o menu usa as do próprio jogo (`MenuShots`).
const MENU := "menu"
const PATH := "user://capas/"
const CONFIG := PATH + "enquadramento.cfg"
static var _images := {}
static var _framing := {}


static func custom(key: String) -> bool:
	return key == MENU and FileAccess.file_exists(PATH + key + ".png")


static func photo(key: String) -> Texture2D:
	if not _images.has(key) and custom(key):
		var img := Image.load_from_file(PATH + key + ".png")
		if img != null and not img.is_empty():
			_images[key] = ImageTexture.create_from_image(img)
	return _images.get(key)


static func install(key: String, path: String) -> Error:
	if key != MENU:
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 32 * 1024 * 1024:
		return ERR_FILE_CANT_READ
	file.close()
	var img := RealPhotos.gallery_image(path)
	if img == null or mini(img.get_width(), img.get_height()) < 240:
		return ERR_INVALID_DATA
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH))
	if error != OK:
		return error
	var temp := PATH + key + ".tmp.png"
	error = img.save_png(temp)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PATH + key + ".png"))
	if error == OK:
		_images.erase(key)
		set_frame(key, Vector3(.5, .5, 1))
	return error


static func restore(key: String) -> void:
	if custom(key):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + key + ".png"))
		_images.erase(key)
	_framing.erase(key)


static func framing(key: String) -> Vector3:
	if not _framing.has(key):
		var cfg := ConfigFile.new()
		var frame := Vector3(.5, .5, 1)
		if FileAccess.file_exists(CONFIG) and cfg.load(CONFIG) == OK:
			var stored: Variant = cfg.get_value("capas", key, frame)
			if stored is Vector3 and stored.is_finite():
				frame = stored.clamp(Vector3(0, 0, 1), Vector3(1, 1, 3))
		_framing[key] = frame
	return _framing[key]


static func set_frame(key: String, frame: Vector3) -> void:
	_framing[key] = frame
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(CONFIG):
		cfg.load(CONFIG)
	cfg.set_value("capas", key, frame)
	cfg.save(CONFIG)

