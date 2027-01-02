extends VBoxContainer
## Biblioteca do aparelho, independente dos espaços de carreira.
const Preset := preload("res://scripts/systems/athlete_preset.gd")
const Collections := preload("res://scripts/systems/athlete_collections.gd")
const GROUP_LABELS := {
	"visual": "Aparência e roupa",
	"medidas": "Altura, alcance e peso",
	"estilo": "Estilo, guarda e personalidade",
	"atributos": "Atributos",
	"perfil": "Nome, origem e idade",
	"oficina": "Golpes, guarda e entrada",
}
const PAGE := 8
var current: Dictionary
var on_apply: Callable
var _page := 0


func open(w: GameWorld, actor: Fighter, apply: Callable) -> void:
	current = Preset.capture(w, actor)
	on_apply = apply
	add_theme_constant_override(&"separation", 12)
	_library()
	UIManager.show_modal(self, true)


func _title(title: String, back: Callable) -> void:
	UIKit.clear(self)
	add_child(UIKit.section_header(title, I18n.t("Voltar"), back))
	if get_parent() is ScrollContainer:
		get_parent().set_deferred("scroll_vertical", 0)


func _library() -> void:
	_title(I18n.t("Meus modelos"), UIManager.close_modal)
	var input := LineEdit.new()
	input.accessibility_name = I18n.t("Nome do modelo")
	input.placeholder_text = input.accessibility_name
	input.text = current.nome
	input.max_length = 84
	input.select_all_on_focus = true
	input.custom_minimum_size.y = 64
	add_child(input)
	add_child(UIKit.button(I18n.t("Salvar modelo atual"), "PrimaryButton", func():
		var copy := current.duplicate(true)
		copy.nome = input.text.strip_edges()
		_save(copy)))
	var actions := UIKit.hbox(10)
	var read := UIKit.button(I18n.t("Importar"), "GhostButton", _pick.bind({}))
	read.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(read)
	var write := UIKit.button(I18n.t("Exportar atual"), "GhostButton", func():
		var copy := current.duplicate(true)
		copy.nome = input.text.strip_edges()
		if copy.nome.is_empty():
			UIManager.toast(I18n.t("Dê um nome ao modelo."))
		else:
			_pick(copy))
	write.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(write)
	add_child(actions)
	add_collections(self, _select)
	var files := Preset.files()
	if files.is_empty():
		return
	_page = mini(_page, (files.size() - 1) / PAGE)
	var page := I18n.t("Salvos no aparelho") + "   ·   " + str(files.size())
	add_child(UIKit.section_header(page))
	for name: String in files.slice(_page * PAGE, (_page + 1) * PAGE):
		var path := Preset.DIRECTORY.path_join(name)
		var p := Preset.load_file(path)
		if p.is_empty():
			add_child(UIKit.button(I18n.t("Excluir arquivo inválido"), "GhostButton", _confirm_remove.bind(path, name)))
			continue
		var item := UIKit.vbox(4)
		item.add_child(UIKit.fit_font(UIKit.label(p.nome, "H3"), 17))
		var info := Styles.name(p.ficha.base) + "   ·   " + ("F" if p.sexo == "f" else "M")
		if p.ficha.has("height_cm") and p.ficha.has("natural_kg"):
			info += "   ·   %d cm   ·   %s" % [p.ficha.height_cm, Fmt.kg(p.ficha.natural_kg)]
		item.add_child(UIKit.fit_font(UIKit.label(info, "Muted"), 16))
		add_child(UIKit.tap_row(item, _select.bind(p, path)))
	if files.size() > PAGE:
		var buttons := UIKit.hbox(10)
		for dir: int in [-1, 1]:
			var b := UIKit.button(I18n.t("Anterior" if dir == -1 else "Próxima"), "GhostButton", _turn.bind(dir))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = (_page + dir) * PAGE >= files.size() or _page + dir < 0
			buttons.add_child(b)
		add_child(buttons)


## A coleção só oferece cópias. Alterar ou excluir o modelo pessoal não
## muda a coleção e desativar a coleção não altera o que já foi aplicado.
static func add_collections(parent: VBoxContainer, cb: Callable, sex := "") -> void:
	for pack: Dictionary in Collections.available():
		var matches: Array = pack.modelos.filter(func(p: Dictionary): return sex == "" or p.sexo == sex)
		if matches.is_empty():
			continue
		var hint := I18n.t("Coleção  ·  1 modelo") if matches.size() == 1 else I18n.t("Coleção  ·  %d modelos") % matches.size()
		parent.add_child(UIKit.menu_row("users", pack.nome, hint, _open_collection.bind(pack.nome, matches, cb)))


static func _open_collection(title: String, models: Array, cb: Callable) -> void:
	var sheet := UIKit.vbox(8)
	sheet.add_child(UIKit.section_header(title, I18n.t("Voltar"), UIManager.close_modal))
	for p: Dictionary in models:
		var detail := Styles.name(p.ficha.base) + "   ·   " + ("F" if p.sexo == "f" else "M")
		sheet.add_child(UIKit.menu_row("", p.nome, detail, func():
			UIManager.close_modal()
			cb.call(p)))
	UIManager.show_modal(sheet, true)


func _turn(dir: int) -> void:
	_page += dir
	_library()


func _confirm_remove(path: String, label: String) -> void:
	UIManager.confirm(I18n.t("Excluir modelo?"), label, I18n.t("Excluir"), func():
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
			_library()
		else:
			UIManager.toast(I18n.t("Falha ao excluir o modelo."), UIColors.RED))


func _save(p: Dictionary) -> void:
	if p.nome.is_empty():
		UIManager.toast(I18n.t("Dê um nome ao modelo."))
		return
	if not Preset.save_local(p):
		UIManager.toast(I18n.t("Não foi possível salvar o modelo."), UIColors.RED)
		return
	_page = 0
	_library()
	UIManager.toast(I18n.t("Modelo salvo no aparelho."), UIColors.GREEN)


func _select(p: Dictionary, path: String = "") -> void:
	_title(I18n.t("Usar modelo"), _library)
	add_child(UIKit.label(p.nome, "H2", true))
	var picks := {}
	for key: String in GROUP_LABELS:
		if key == "oficina" and not p.has("oficina"):
			continue
		var b := CheckButton.new()
		b.custom_minimum_size.y = 58
		b.text = I18n.t(GROUP_LABELS[key])
		b.add_theme_font_size_override(&"font_size", 22)
		b.disabled = key == "visual" and p.sexo != current.sexo
		b.button_pressed = key == "visual" and not b.disabled
		add_child(b)
		picks[key] = b
	if p.sexo != current.sexo:
		add_child(UIKit.label(I18n.t("A aparência usa outro tipo de corpo."), "Muted", true))
	add_child(UIKit.button(I18n.t("Levar ao rascunho"), "PrimaryButton", func():
		var groups := picks.keys().filter(func(key: String): return picks[key].button_pressed)
		if groups.is_empty():
			UIManager.toast(I18n.t("Escolha os ajustes que quer usar."))
		elif on_apply.is_valid() and on_apply.call(p, groups):
			UIManager.close_modal()))
	if path == "":
		add_child(UIKit.button(I18n.t("Salvar no aparelho"), "GhostButton", _save.bind(p)))
	else:
		add_child(UIKit.button(I18n.t("Exportar modelo"), "GhostButton", _pick.bind(p)))
		add_child(UIKit.button(I18n.t("Excluir modelo"), "GhostButton", _confirm_remove.bind(path, p.nome)))


func _pick(p: Dictionary) -> void:
	var reading := p.is_empty()
	var picker := FileDialog.new()
	picker.title = I18n.t("Importar modelo" if reading else "Exportar modelo")
	picker.use_native_dialog = DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE if reading else FileDialog.FILE_MODE_SAVE_FILE
	picker.filters = PackedStringArray(["*.json ; CagePulse"])
	if not reading:
		picker.current_file = "CagePulse-%s.json" % String(p.nome).validate_filename().left(44)
	picker.file_selected.connect(_picked.bind(p))
	picker.file_selected.connect(func(_path: String): picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _picked(path: String, p: Dictionary) -> void:
	if p.is_empty():
		var data := Preset.load_file(path)
		if data.is_empty():
			UIManager.toast(I18n.t("Arquivo inválido. Escolha um modelo de atleta do CagePulse."), UIColors.RED)
		else:
			_select(data)
	elif Preset.write(path, p):
		UIManager.toast(I18n.t("Modelo exportado."), UIColors.GREEN)
	else:
		UIManager.toast(I18n.t("Não foi possível exportar o modelo."), UIColors.RED)
