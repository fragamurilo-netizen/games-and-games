class_name FilePick
extends RefCounted
## Escolher ou salvar um arquivo: o seletor do aparelho quando existe, o do jogo quando não.


## `cb` recebe a lista de caminhos escolhidos. Sem filtro no seletor do aparelho: no Android uma
## extensão desconhecida deixa os arquivos apagados.
static func open(host: Node, title: String, filters: PackedStringArray, cb: Callable, many := false) -> void:
	_show(host, title, filters, "", cb, DisplayServer.FILE_DIALOG_MODE_OPEN_FILES if many else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE)


## `cb` recebe o caminho onde gravar.
static func save(host: Node, title: String, file: String, filters: PackedStringArray, cb: Callable) -> void:
	_show(host, title, filters, file, func(paths: PackedStringArray): cb.call(paths[0]), DisplayServer.FILE_DIALOG_MODE_SAVE_FILE)


static func _show(host: Node, title: String, filters: PackedStringArray, file: String, cb: Callable, mode: DisplayServer.FileDialogMode) -> void:
	var host_ref: WeakRef = weakref(host)
	var done := func(paths: PackedStringArray):
		if not paths.is_empty() and host_ref.get_ref() != null:
			cb.call(paths)
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		if DisplayServer.file_dialog_show(I18n.t(title), "", file, false, mode, PackedStringArray(),
				func(ok: bool, paths: PackedStringArray, _index: int):
					if ok:
						done.call_deferred(paths)) == OK:
			return
	var dialog := FileDialog.new()
	dialog.title = I18n.t(title)
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = filters
	match mode:
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILES:
			dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE:
			dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
			dialog.current_file = file
		_:
			dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.file_selected.connect(func(path: String): done.call(PackedStringArray([path])))
	dialog.files_selected.connect(done)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	host.add_child(dialog)
	dialog.popup_centered_ratio(0.9)
