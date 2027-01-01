extends VBoxContainer
## A foto que abre o menu, escolhida pelo jogador. Fica só neste aparelho e sai impressa em duas tintas, como as
## capturas do próprio jogo. A carreira, o acervo publicado e a galeria de rostos continuam independentes.
const Photo := preload("res://scripts/ui/components/cover_photo.gd")
var key := Photo.MENU
var preview: InkPhoto
var tools: VBoxContainer


func _init() -> void:
	add_theme_constant_override(&"separation", 14)
	preview = InkPhoto.new()
	preview.custom_minimum_size.y = 340
	preview.torn = Vector4(0, 0, 0, 30)
	add_child(preview)
	tools = UIKit.vbox(6)
	add_child(tools)
	_sync()


func _sync() -> void:
	_print()
	UIKit.clear(tools)
	if Photo.custom(key):
		var labels := ["Lado", "Altura", "Zoom"]
		for axis in 3:
			tools.add_child(_slider(I18n.t(labels[axis]), axis))
		tools.add_child(UIKit.button(I18n.t("Trocar a foto"), "GhostButton", _pick))
		tools.add_child(UIKit.button(I18n.t("Voltar às fotos do jogo"), "GhostButton", func():
			Photo.restore(key)
			_sync()))
	else:
		tools.add_child(UIKit.button(I18n.t("Escolher foto do aparelho"), "PrimaryButton", _pick))
		tools.add_child(UIKit.label(I18n.t("JPG, PNG ou WebP de até 32 MB."), "Small", true))


func _print(animate := true) -> void:
	if Photo.custom(key):
		var frame := Photo.framing(key)
		preview.paste(Photo.photo(key), Vector2(frame.x, frame.y), animate, frame.z)
	else:
		preview.paste(MenuShots.photo("luta"), MenuShots.focus("luta"), animate)


func _slider(title: String, axis: int) -> Control:
	var row := UIKit.hbox(12)
	var name_label := UIKit.label(title, "Small")
	name_label.custom_minimum_size.x = 90
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.accessibility_name = title
	slider.min_value = 1 if axis == 2 else 0
	slider.max_value = 3 if axis == 2 else 1
	slider.step = .01
	slider.value = Photo.framing(key)[axis]
	slider.custom_minimum_size.y = 54
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.drag_started.connect(func(): slider.set_meta("sliding", true))
	slider.value_changed.connect(func(v: float):
		var frame := Photo.framing(key)
		frame[axis] = v
		Photo._framing[key] = frame
		preview.frame(Vector2(frame.x, frame.y), frame.z)
		if not slider.has_meta("sliding"):
			Photo.set_frame(key, frame))
	slider.drag_ended.connect(func(_changed: bool):
		slider.remove_meta("sliding")
		Photo.set_frame(key, Photo.framing(key)))
	row.add_child(slider)
	return row


func _picked(path: String) -> void:
	if not is_inside_tree():
		return
	if Photo.install(key, path) != OK:
		UIManager.toast(I18n.t("Não foi possível abrir a foto. Use uma imagem com pelo menos 240 pixels de cada lado."), UIColors.RED)
		return
	_sync()


func _pick() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(I18n.t("Foto do menu"), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					_picked.call_deferred(paths[0]))
		if err == OK:
			return
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.filters = PackedStringArray(["*.jpg,*.jpeg,*.png,*.webp ; Fotos"])
	dialog.file_selected.connect(_picked)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(.9)
