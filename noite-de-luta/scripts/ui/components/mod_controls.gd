extends VBoxContainer
const Mod := preload("res://scripts/core/world_mod.gd")
var _status: Label
var _actions: VBoxContainer
static var _done := 0
static var _total := 0
static var _last := OK


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_status = UIKit.label("", "Body", true)
	add_child(_status)
	_actions = UIKit.vbox(8)
	add_child(_actions)
	_sync()


func _sync() -> void:
	UIKit.clear(_actions)
	set_process(Mod.busy)
	if Mod.busy:
		_progress_label()
		return
	var ready := Mod.ready()
	var selected := Mod.selected()
	if selected and not ready:
		_status.text = I18n.t("Pacote incompleto. Baixe de novo para recuperar os arquivos.")
	elif selected != Mod._active:
		_status.text = I18n.t("Reabra o jogo para concluir a mudança.")
	elif selected:
		_status.text = I18n.t("Mundo real · Pacote instalado")
	else:
		_status.text = I18n.t("Mundo real · Incluído nesta edição")
	if ready:
		var action := I18n.t("Desativar pacote") if selected else I18n.t("Ativar pacote")
		_actions.add_child(UIKit.button(action, "GhostButton", func(): _finish(Mod.select(not selected))))
	else:
		_actions.add_child(UIKit.button(I18n.t("Baixar Mundo Real"), "InkButton", _fetch, "down"))
	_actions.add_child(UIKit.button(I18n.t("Instalar pacote .cpmod"), "GhostButton", _open, "archive"))


func _progress_label() -> void:
	_status.text = I18n.t("Baixando Mundo Real · %d de %d") % [_done, _total]


## O pedido continua na árvore se o jogador sair de Opções. Quem voltar ao
## painel vê o andamento. Instalar preserva a escolha de mundo e a carreira.
static func _track(done: int, total: int) -> void:
	_done = done
	_total = total


static func _transfer(tree: SceneTree) -> void:
	_last = await Mod.download(tree, _track)


func _fetch() -> void:
	if not Mod.busy:
		_transfer(get_tree())
		_sync()


func _process(_delta: float) -> void:
	if Mod.busy:
		_progress_label()
	else:
		_finish(_last)


func _finish(result: Error) -> void:
	_sync()
	if result != OK:
		_status.text = I18n.t("Falha na conexão. Tente novamente para continuar.") if result == ERR_CANT_CONNECT else I18n.t("Não foi possível instalar. Confira o pacote e o espaço livre.")


func _picked(path: String) -> void:
	if is_inside_tree():
		_finish(Mod.install(path))


func _open() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var rc := DisplayServer.file_dialog_show(I18n.t("Instalar pacote"), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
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
