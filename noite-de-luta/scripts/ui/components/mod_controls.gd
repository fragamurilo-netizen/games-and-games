extends VBoxContainer
const Mod := preload("res://scripts/core/world_mod.gd")
const EXAMPLE := "res://data/mods/dupla-litoral.json"
const Collections := preload("res://scripts/systems/athlete_collections.gd")
var _status: Label
var _actions: VBoxContainer
static var _done := 0
static var _total := 0
static var _last := OK


func _init() -> void:
	add_theme_constant_override("separation", 10)
	_status = UIKit.label("", "Body", true)
	add_child(_status)
	_status.visible = not Edition.store
	_actions = UIKit.vbox(8)
	add_child(_actions)
	_sync()


func _sync() -> void:
	UIKit.clear(_actions)
	set_process(Mod.busy)
	if Mod.busy:
		_progress_label()
		return
	if not Edition.store:
		_real()
	_collections()


func _real() -> void:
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
	_actions.add_child(UIKit.button(I18n.t("Instalar Mundo Real do arquivo"), "GhostButton", _open, "archive"))
	_actions.add_child(UIKit.section_header(I18n.t("Coleções de atletas")))


func _collections() -> void:
	var data := Collections.library()
	if not data.error.is_empty():
		_actions.add_child(UIKit.colored(data.error, UIColors.RED, "Small", true))
		return
	var errors := Collections.issues(data.items)
	for id: String in data.items:
		var row: Dictionary = data.items[id]
		var count: int = row.pack.modelos.size()
		var text := I18n.t("Revisão %d") % row.pack.revisao
		text += "  ·  " + (I18n.t("1 modelo") if count == 1 else I18n.t("%d modelos") % count)
		text += "  ·  " + I18n.t("Ativa" if not errors.has(id) else ("Indisponível" if row.active else "Desativada"))
		_actions.add_child(UIKit.menu_row("users", row.pack.nome, text, _details.bind(row.pack, false)))
	_actions.add_child(UIKit.button(I18n.t("Importar coleção JSON"), "InkButton", _open.bind(true), "archive"))
	if not data.items.has("dupla-litoral"):
		_actions.add_child(UIKit.button(I18n.t("Ver coleção de exemplo"), "GhostButton", _picked.bind(EXAMPLE, true)))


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


func _details(pack: Dictionary, installing: bool) -> void:
	var data := Collections.library()
	var row: Dictionary = data.items.get(pack.id, {})
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label(pack.nome, "H2", true))
	v.add_child(UIKit.label(I18n.t("%s  ·  Revisão %d") % [pack.id, pack.revisao], "Meta", true))
	v.add_child(UIKit.label("%s  ·  %s" % [pack.autor, pack.licenca], "Small", true))
	v.add_child(UIKit.label("CagePulse %s – %s" % [pack.jogo_min, pack.jogo_max], "Meta", true))
	for dep: String in pack.requer:
		v.add_child(UIKit.label(I18n.t("Requer %s  ·  Revisão %d ou superior") % [dep, pack.requer[dep]], "Small", true))
	if installing:
		var error := Collections.install(pack, true)
		if not error.is_empty():
			v.add_child(UIKit.colored(error, UIColors.RED, "Small", true))
		else:
			if not row.is_empty():
				v.add_child(UIKit.label(I18n.t("Substitui %s, revisão %d.") % [row.pack.nome, row.pack.revisao], "Small", true))
			v.add_child(UIKit.button(I18n.t("Instalar coleção" if row.is_empty() else "Atualizar e ativar"), "PrimaryButton", func():
				_done_change(Collections.install(pack))))
	elif not row.is_empty():
		var errors := Collections.issues(data.items)
		if row.active and errors.has(pack.id):
			v.add_child(UIKit.colored(errors[pack.id], UIColors.RED, "Small", true))
		v.add_child(UIKit.button(I18n.t("Desativar coleção" if row.active else "Ativar coleção"), "InkButton", func():
			_done_change(Collections.change(pack.id, not row.active))))
		v.add_child(UIKit.button(I18n.t("Remover coleção"), "GhostButton", func():
			UIManager.confirm(I18n.t("Remover coleção?"), pack.nome, I18n.t("Remover"), func():
				_done_change(Collections.change(pack.id, false, true)))))
	v.add_child(UIKit.section_header(I18n.t("Modelos")))
	for model: Dictionary in pack.modelos:
		v.add_child(UIKit.label("%s  ·  %s" % [model.nome, Styles.name(model.ficha.base)], "Small", true))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _done_change(error: String) -> void:
	if not error.is_empty():
		UIManager.toast(error, UIColors.RED)
		return
	UIManager.close_modal()
	_sync()


func _picked(path: String, collection: bool) -> void:
	if not is_inside_tree():
		return
	if not collection:
		_finish(Mod.install(path))
		return
	var pack := Collections.read_pack(path)
	if pack.is_empty():
		UIManager.toast(I18n.t("Coleção inválida. Confira o formato e os modelos."), UIColors.RED)
		return
	_details(pack, true)


func _open(collection := false) -> void:
	var title := I18n.t("Importar coleção JSON" if collection else "Instalar pacote")
	var filters := PackedStringArray(["*.json ; CagePulse" if collection else "*.cagemod, *.cpmod ; CagePulse"])
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var rc := DisplayServer.file_dialog_show(title, "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(), func(ok: bool, paths: PackedStringArray, _index: int):
				if ok and not paths.is_empty():
					_picked.call_deferred(paths[0], collection))
		if rc == OK:
			return
	var dialog := FileDialog.new()
	dialog.title = title
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = filters
	dialog.file_selected.connect(_picked.bind(collection))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)
