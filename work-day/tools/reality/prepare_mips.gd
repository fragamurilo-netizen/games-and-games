extends Node

func _ready() -> void:
	if not OS.has_feature("editor") or not OS.has_environment("VIGIADOS_ESTUDIO"):
		get_tree().quit(1)
		return
	var base := OS.get_environment("VIGIADOS_ESTUDIO").path_join("Casa")
	var small := base.path_join("512")
	DirAccess.make_dir_recursive_absolute(small)
	var count := 0
	for file: String in DirAccess.get_files_at(base):
		if not file.ends_with(".jpg"): continue
		var img := Image.load_from_file(base.path_join(file))
		if img == null:
			get_tree().quit(2)
			return
		img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		if img.save_jpg(small.path_join(file), 0.94) != OK:
			get_tree().quit(3)
			return
		count += 1
	print("Prévias geradas ", count)
	get_tree().quit()
