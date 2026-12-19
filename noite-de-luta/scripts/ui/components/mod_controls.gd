extends VBoxContainer
const Mod := preload("res://scripts/core/world_mod.gd")
var _status: Label
var _actions: VBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_status = UIKit.label("", "Body", true)
	add_child(_status)
	_actions = UIKit.vbox(8)
	add_child(_actions)
	_sync()


func _sync() -> void:
	UIKit.clear(_actions)
	if Mod.busy:
		_status.text = "Baixando Mundo Real…"
		return
	var selected := Mod.selected()
	if selected != Mod._active:
		_status.text = "Reabra o jogo para concluir a mudança."
	elif selected:
		_status.text = "Mundo Real · Pacote instalado"
	else:
		_status.text = "Mundo Real · Incluído nesta edição"
	if Mod.ready():
		var action := "Desativar pacote" if selected else "Ativar pacote"
		_actions.add_child(UIKit.button(action, "GhostButton", func(): _finish(Mod.select(not selected), not selected)))
	else:
		_actions.add_child(UIKit.button("Baixar Mundo Real", "InkButton", _fetch, "down"))
	_actions.add_child(UIKit.button("Instalar pacote .cpmod", "GhostButton", _open, "archive"))


func _progress(done: int, total: int) -> void:
	if is_instance_valid(_status):
		_status.text = "Baixando Mundo Real · %d de %d" % [done, total]


func _fetch() -> void:
	if Mod.busy:
		return
	UIKit.clear(_actions)
	var result := await Mod.download(get_tree(), _progress)
	if is_inside_tree():
		_finish(result)


func _finish(result: Error, enable := true) -> void:
	if result == OK and enable:
		AppSettings.world_real = true
		AppSettings.save_settings()
		WorldEditorBase.invalidate()
		GameManager.rev += 1
		UIManager.current().refresh.call_deferred()
	_sync()
	if result != OK:
		_status.text = "Falha na conexão. Tente novamente para continuar." if result == ERR_CANT_CONNECT else "Não foi possível instalar. Confira o pacote e o espaço livre."


func _picked(path: String) -> void:
	if is_inside_tree():
		_finish(Mod.install(path))


func _open() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var rc := DisplayServer.file_dialog_show("Instalar pacote", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _index: int):
				if ok and not paths.is_empty():
					_picked.call_deferred(paths[0]))
		if rc == OK:
			return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.cpmod ; CagePulse"])
	dialog.file_selected.connect(_picked)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)
