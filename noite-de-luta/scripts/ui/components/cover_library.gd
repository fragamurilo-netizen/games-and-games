extends VBoxContainer
## Cada foto ocupa só o seu lugar de capa neste aparelho. A carreira,
## o acervo publicado e a galeria de rostos continuam independentes.
const Photo := preload("res://scripts/ui/components/cover_photo.gd")
var key := "alex-pereira"
var preview: Control
var tools: VBoxContainer


func _init() -> void:
	add_theme_constant_override(&"separation", 10)
	add_child(UIKit.section("Capas do menu"))
	var list := OptionButton.new()
	list.custom_minimum_size.y = 64
	for title: String in ["Alex Pereira", "Kayla Harrison", "Ilia Topuria", "Alex Pereira · Cinturões", "Charles Oliveira", "Islam Makhachev", "Valentina Shevchenko"]:
		list.add_item(title)
	list.item_selected.connect(func(i: int):
		key = Photo.KEYS[i]
		_sync())
	add_child(list)
	preview = Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.custom_minimum_size.y = 290
	preview.clip_contents = true
	preview.draw.connect(func(): Photo.draw(preview, key, not UILayout.is_landscape()))
	add_child(preview)
	add_child(UIKit.segment([["0","Original"], ["1","Arena"], ["2","Preto e branco"]], str(AppSettings.cover_filter), func(value: String):
		AppSettings.cover_filter = int(value)
		AppSettings.save_settings()
		Photo.apply_filter(preview)))
	tools = UIKit.vbox(6)
	add_child(tools)
	add_child(UIKit.button("Escolher foto do aparelho", "GhostButton", _pick, "user"))
	add_child(UIKit.button("Usar foto do elenco", "GhostButton", _roster_photo, "users"))
	add_child(UIKit.label("A capa fica só neste aparelho. Use JPG, PNG ou WebP de até 32 MB.", "Meta", true))
	_sync()


func _sync() -> void:
	Photo.apply_filter(preview)
	preview.queue_redraw()
	UIKit.clear(tools)
	if not Photo.custom(key):
		return
	var labels := ["Horizontal", "Vertical", "Zoom"]
	for axis in 3:
		var row := UIKit.hbox(8)
		row.add_child(UIKit.label(labels[axis], "Small"))
		var slider := HSlider.new()
		slider.accessibility_name = labels[axis]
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
			preview.queue_redraw()
			if not slider.has_meta("sliding"):
				Photo.set_frame(key, frame))
		slider.drag_ended.connect(func(_changed: bool):
			slider.remove_meta("sliding")
			Photo.set_frame(key, Photo.framing(key)))
		row.add_child(slider)
		tools.add_child(row)
	tools.add_child(UIKit.button("Restaurar foto original", "TextButton", func():
		Photo.restore(key)
		_sync()))


func _picked(path: String) -> void:
	if not is_inside_tree():
		return
	if Photo.install(key, path) != OK:
		UIManager.toast("Não foi possível abrir a foto. Use uma imagem com pelo menos 240 pixels de cada lado.", UIColors.RED)
		return
	_sync()


func _pick() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show("Foto de capa", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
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

## O acervo baixado pelo jogador tem prioridade. Buscar uma foto que
## ainda falta é sempre uma escolha explícita e nunca apaga a anterior.
func _roster_photo() -> void:
	var selected := key
	var slug := "alex-pereira" if selected == "alex-cinturoes" else selected
	var path := RealPhotos.path_for(slug, "")
	if FileAccess.file_exists(path):
		_picked(path)
		return
	if RealPhotoFetcher.running():
		PhotoProgress.open(RealPhotoFetcher.current)
		return
	var names := slug.split("-")
	var full := String(names[0]).capitalize() + " " + String(names[1]).capitalize()
	UIManager.confirm("Baixar foto de %s?" % full, "O jogo vai consultar os sites esportivos e salvar o retrato neste aparelho.", "Buscar", func():
		if RealPhotoFetcher.running():
			return
		var task := RealPhotoFetcher.start(get_tree(), false, [[names[0].capitalize(), names[1].capitalize(), slug]])
		UIManager.toast("Buscando foto…")
		task.finished.connect(func(ok: int, _total: int, _missing: Array):
			if not is_inside_tree() or key != selected:
				return
			if ok > 0 and FileAccess.file_exists(path):
				_picked(path)
			else:
				UIManager.toast("Nenhuma foto encontrada. A capa foi mantida.")))
