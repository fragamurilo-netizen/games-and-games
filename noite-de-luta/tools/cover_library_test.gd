extends SceneTree
## Execute com XDG_DATA_HOME vazio. Usa uma imagem local, sem conexão.
const Photo := preload("res://scripts/ui/components/cover_photo.gd")


func _initialize() -> void:
	test.call_deferred()


func test() -> void:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(Photo.PATH)):
		print("Use um diretório de dados de teste sem capas.")
		quit(1)
		return
	var shelf: VBoxContainer = load("res://scripts/ui/components/cover_library.gd").new()
	root.add_child(shelf)
	shelf.size = Vector2(580, 810)
	var key: String = Photo.MENU
	var location := "res://assets/ui/menu/alex-pereira.jpg"
	var data := FileAccess.get_file_as_bytes(location)
	assert(Photo.install(key, location) == OK)
	assert(Photo.custom(key))
	assert(Photo.install(key, "user://foto-ausente.jpg") != OK and Photo.custom(key))
	shelf._sync()
	var sliders := shelf.find_children("*", "HSlider", true, false)
	assert(sliders.size() == 3)
	sliders[1].value = 0.82
	sliders[2].value = 1.77
	Photo._framing.clear()
	assert(Photo.framing(key).is_equal_approx(Vector3(.5, .82, 1.77)))
	var old := AppSettings.cover_filter
	for i in 3:
		AppSettings.cover_filter = i
		Photo.apply_filter(shelf.preview)
		await process_frame
	AppSettings.cover_filter = old
	Photo.restore(key)
	assert(not Photo.custom(key))
	assert(FileAccess.get_file_as_bytes(location) == data)
	shelf.queue_free()
	print("CAPAS OK • importar, preservar, reenquadrar, reabrir e restaurar")
	quit()
