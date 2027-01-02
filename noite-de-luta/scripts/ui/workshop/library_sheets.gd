extends RefCounted
## As folhas da Oficina: dar nome, trazer uma criação de fora e o que mais dá para fazer com uma que já existe.

const FILTER := ["*.json,*.cagemod,*.zip;CagePulse"]


static func _sheet(title: String) -> VBoxContainer:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(title, "Screen"))
	return v


## Uma linha de texto com o botão que confirma. Enter também vale.
static func name_it(start: String, yes: String, cb: Callable, title := "Nome da criação", limit := 40, empty_ok := false) -> void:
	var v := _sheet(I18n.t(title))
	var line := LineEdit.new()
	line.name = "Texto"
	line.text = start
	line.max_length = limit
	line.select_all_on_focus = true
	line.custom_minimum_size.y = 64
	line.accessibility_name = I18n.t(title)
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(line)
	var done := func(_words := ""):
		var words := line.text.strip_edges()
		if words == "" and not empty_ok or not DesignSpec.Names._text_ok(words):
			UIManager.toast(I18n.t("Escreva de outro jeito: sem sinais especiais."), UIColors.RED)
			return
		UIManager.close_modal()
		cb.call(words)
	line.text_submitted.connect(done)
	var go := UIKit.button(yes, "PrimaryButton", done)
	go.name = "Confirmar"
	v.add_child(go)
	UIManager.show_modal(v, true)
	line.grab_focus.call_deferred()


static func write(f: Dictionary, start: String, cb: Callable) -> void:
	name_it(start, I18n.t("Pronto"), cb, String(f.nome), int(f.max), true)


# --- Trazer de fora ----------------------------------------------------------------------------

## `landed` recebe o tipo e o id da criação que entrou. O código copiado de uma mensagem já aparece pronto.
static func bring(host: BaseScreen, _kind: String, landed: Callable) -> void:
	var v := _sheet(I18n.t("Abrir criação"))
	var ready := Workshop.read_code(DisplayServer.clipboard_get()) if DisplayServer.clipboard_has() else {}
	if not ready.is_empty():
		v.add_child(_offer(ready, landed))
	var line := LineEdit.new()
	line.name = "Codigo"
	line.placeholder_text = I18n.t("Cole o código aqui")
	line.accessibility_name = line.placeholder_text
	line.max_length = Workshop.MAX_CODE
	line.custom_minimum_size.y = 64
	line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(line)
	line.text_changed.connect(func(words: String):
		var got := Workshop.read_code(words)
		if not got.is_empty():
			UIManager.close_modal()
			take(got, landed))
	var file := UIKit.button(I18n.t("Escolher arquivo"), "GhostButton", func():
		FilePick.open(host, "Abrir criação", FILTER, func(paths: PackedStringArray):
			UIManager.close_modal()
			open_files(paths, landed), true), "archive")
	v.add_child(file)
	UIManager.show_modal(v, true)


static func _offer(got: Dictionary, landed: Callable) -> Button:
	var b := UIKit.button(I18n.t("Colar: %s") % got.nome, "PrimaryButton", func():
		UIManager.close_modal()
		take(got, landed))
	b.name = "Colar"
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return b


static func take(got: Dictionary, landed: Callable) -> void:
	var id := Workshop.put(got.tipo, Workshop.free_name(got.tipo, got.nome), got.dados, "", got.autor)
	if id == "":
		UIManager.toast(I18n.t("Não foi possível guardar a criação."), UIColors.RED)
		return
	UIManager.toast("%s: %s" % [Workshop.one(got.tipo), got.nome], UIColors.GREEN)
	landed.call(got.tipo, id)


## Aceita vários arquivos de uma vez. Pacote inteiro vai para a aba de mods.
static func open_files(paths: PackedStringArray, landed: Callable) -> void:
	var last := []
	var bad := 0
	for path in paths:
		if ModPacks.is_pack(path):
			UIManager.push("mods", {"file": path})
			return
		var got := Workshop.read_file(path)
		if got.is_empty():
			bad += 1
			continue
		var id := Workshop.put(got.tipo, Workshop.free_name(got.tipo, got.nome), got.dados, "", got.autor)
		if id != "":
			last.append([got.tipo, id])
	if last.is_empty():
		UIManager.toast(I18n.t("Este arquivo não é uma criação do Cage Pulse."), UIColors.RED)
		return
	UIManager.toast((I18n.t("%d criações guardadas.") % last.size() if last.size() > 1 else I18n.t("Criação guardada.")) + ("" if bad == 0 else " " + I18n.t("%d arquivos não serviram.") % bad), UIColors.GREEN)
	landed.call(last[0][0], last[0][1])


# --- Mais --------------------------------------------------------------------------------------

static func more(host: BaseScreen, kind: String, row: Dictionary, done: Callable) -> void:
	var v := _sheet(row.nome)
	(v.get_child(0) as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var list := OptionList.new()
	var mine: bool = row.origem == "meu"
	if mine:
		list.add(OptionRow.go(I18n.t("Renomear"), func():
			UIManager.close_modal()
			name_it(row.nome, I18n.t("Salvar"), func(words: String): done.call(Workshop.put(kind, words, row.dados, row.id, row.autor)))))
	list.add(OptionRow.go(I18n.t("Duplicar"), func():
		UIManager.close_modal()
		done.call(Workshop.put(kind, Workshop.free_name(kind, row.nome), row.dados, "", row.autor))))
	list.add(OptionRow.go(I18n.t("Copiar código"), func():
		UIManager.close_modal()
		var words := Workshop.code(kind, row)
		if words == "":
			UIManager.toast(I18n.t("Esta tem imagem dentro: mande o arquivo."))
			save_file(host, kind, row)
			return
		DisplayServer.clipboard_set(words)
		UIManager.toast(I18n.t("Código copiado. Cole numa mensagem."), UIColors.GREEN)))
	list.add(OptionRow.go(I18n.t("Salvar arquivo"), func():
		UIManager.close_modal()
		save_file(host, kind, row)))
	if mine:
		list.add(OptionRow.go(I18n.t("Apagar"), func():
			UIManager.close_modal()
			UIManager.confirm(I18n.t("Apagar %s?") % row.nome, I18n.t("Não dá para desfazer."), I18n.t("Apagar"), func():
				Workshop.erase(kind, row.id)
				done.call(Workshop.current(kind)), true)))
	for r in list.rows():
		r.name = r.title.validate_node_name().replace(" ", "")
	v.add_child(list)
	UIManager.show_modal(v, true)


static func save_file(host: BaseScreen, kind: String, row: Dictionary) -> void:
	var file := "%s-%s.json" % [kind, String(row.nome).to_lower().validate_filename().replace(" ", "-")]
	FilePick.save(host, "Salvar criação", file, PackedStringArray(["*.json;CagePulse"]), func(path: String):
		if Workshop._write(path, Workshop.parcel(kind, row)):
			UIManager.toast(I18n.t("Arquivo salvo."), UIColors.GREEN)
		else:
			UIManager.toast(I18n.t("Não foi possível salvar o arquivo."), UIColors.RED))


# --- Editando um atleta ------------------------------------------------------------------------

## O que dá para fazer com a Oficina enquanto se edita um atleta. `borrow` abre a lista, `data` é o que está na
## tela e `plain` volta ao que o jogo dá a ele.
static func lent(kind: String, title: String, data: Dictionary, own: bool, borrow: Callable, plain: Callable, extra: Array = []) -> void:
	var v := _sheet(Workshop.many(kind))
	var list := OptionList.new()
	list.add(OptionRow.go(I18n.t("Trazer uma pronta"), func():
		UIManager.close_modal()
		borrow.call()))
	list.add(OptionRow.go(I18n.t("Guardar esta na Oficina"), func():
		UIManager.close_modal()
		name_it(Workshop.free_name(kind, title), I18n.t("Salvar"), func(words: String):
			var ok := Workshop.put(kind, words, data) != ""
			UIManager.toast(I18n.t("%s salva.") % words if ok else I18n.t("Não foi possível guardar a criação."), UIColors.GREEN if ok else UIColors.RED))))
	for it: Array in extra:
		list.add(OptionRow.go(I18n.t(it[0]), func():
			UIManager.close_modal()
			it[1].call()))
	if own:
		list.add(OptionRow.go(I18n.t("Voltar ao do jogo"), func():
			UIManager.close_modal()
			plain.call()))
	for r in list.rows():
		r.name = r.title.validate_node_name().replace(" ", "")
	v.add_child(list)
	UIManager.show_modal(v, true)
