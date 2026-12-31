extends BaseScreen
## Mods: um botão baixa tudo do pacote oficial, um campo aceita o link de outros pacotes e a lista
## liga, desliga ou remove o que já está no aparelho. O download segue se o jogador sair da tela.

var _bar: ProgressBar
var _count: Label
var _link: LineEdit
var _was_busy := false
static var _notice := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mods"
	show_nav = false
	max_content_width = 820.0


func refresh() -> void:
	var c := reset()
	_bar = null
	_link = null
	_was_busy = ModPacks.busy
	set_process(ModPacks.busy)
	c.add_child(UIKit.gap(UITokens.S1))
	c.add_child(_official())
	if ModPacks.busy:
		return
	c.add_child(UIKit.section_header("Pacote por link"))
	c.add_child(_by_link())
	var packs := ModPacks.library()
	if not packs.is_empty():
		c.add_child(UIKit.section_header("Instalados"))
		var rows := []
		for p: Dictionary in packs:
			var on := I18n.t("Ligado") if p.ativo else I18n.t("Desligado")
			rows.append(UIKit.menu_row("check" if p.ativo else "close", p.nome, "%s  ·  %s" % [on, p.autor], _details.bind(p)))
		c.add_child(UIKit.menu_group(rows))
	var more := preload("res://scripts/ui/components/mod_controls.gd").new()
	c.add_child(UIKit.section_header("Coleções de atletas" if Edition.store else "Mundo real e coleções"))
	c.add_child(more)


func _official() -> Control:
	var v := UIKit.card()
	if ModPacks.busy:
		v.add_child(UIKit.label("Baixando", "H2"))
		_count = UIKit.label("", "Body", true)
		v.add_child(_count)
		_bar = UIKit.bar(0, 1, UIColors.D_ACCENT, 14)
		v.add_child(_bar)
		v.add_child(UIKit.label("Pode sair desta tela. O download continua com o jogo aberto.", "Small", true))
		v.add_child(UIKit.button("Parar", "GhostButton", ModPacks.cancel))
		_paint()
		return UIKit.card_panel(v)
	v.add_child(UIKit.label("Pacote oficial", "H2"))
	v.add_child(UIKit.label("Escudos das ligas e apelidos para o elenco. Baixa e instala tudo de uma vez, e vale também para a carreira aberta.", "Body", true))
	if _notice != "":
		v.add_child(UIKit.colored(I18n.t(_notice), UIColors.RED if ModPacks.error != "" else UIColors.GREEN, "Small", true))
	var have := ModPacks.library().any(func(p: Dictionary) -> bool: return p.id == "oficial")
	v.add_child(UIKit.button("Procurar atualização" if have else "Baixar tudo", "GhostButton" if have else "PrimaryButton", _start.bind(ModPacks.OFFICIAL), "down"))
	return UIKit.card_panel(v)


func _by_link() -> Control:
	var v := UIKit.card()
	v.add_child(UIKit.label("Cole o link de um pacote .cagemod feito por outra pessoa. Um toque baixa e instala.", "Body", true))
	_link = LineEdit.new()
	_link.placeholder_text = "https://"
	_link.max_length = 600
	_link.custom_minimum_size.y = UITokens.H_BUTTON
	_link.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_link.accessibility_name = I18n.t("Link do pacote")
	_link.text_submitted.connect(func(_t: String): _from_link())
	v.add_child(_link)
	var row := UIKit.hbox(10)
	for item: Array in [["Colar", "GhostButton", _paste], ["Baixar", "InkButton", _from_link]]:
		var b := UIKit.button(item[0], item[1], item[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(row)
	v.add_child(UIKit.button("Abrir arquivo do aparelho", "GhostButton", _open, "archive"))
	v.add_child(UIKit.label("Pacotes de outras pessoas não passam pela nossa conferência. Baixe só de quem você confia.", "Small", true))
	return UIKit.card_panel(v)


func _paste() -> void:
	_link.text = DisplayServer.clipboard_get().strip_edges().left(600)


func _from_link() -> void:
	if _link.text.strip_edges() == "":
		_link.grab_focus()
		return
	_start(_link.text)


func _start(link: String) -> void:
	if ModPacks.busy:
		return
	_notice = ""
	_transfer(get_tree(), link)
	refresh()


## Não depende da tela: quem sai e volta encontra o andamento ou o resultado.
static func _transfer(tree: SceneTree, link: String) -> void:
	var before := ModPacks.signature()
	var fail := await ModPacks.download(tree, link)
	_notice = fail if fail != "" else ("Tudo instalado." if ModPacks.signature() != before else "Você já tem a versão mais nova.")
	if ModPacks.signature() != before:
		reopen()
	if fail != "":
		UIManager.toast(I18n.t(fail), UIColors.RED)
	else:
		UIManager.toast(I18n.t(_notice), UIColors.GREEN)


## Os nomes novos entram na carreira aberta: ela é salva e lida de novo.
static func reopen() -> void:
	if GameManager.world == null:
		GameManager.rev += 1
		return
	if not MirrorWorld.is_mirror(GameManager.world):
		return
	# A carreira só é relida com o mundo parado: no meio da virada da semana ou de uma luta, a
	# troca perdia a semana ou o resultado.
	var tree := Engine.get_main_loop() as SceneTree
	while GameManager.turning or _in_fight():
		await tree.process_frame
	if GameManager.world == null:
		return
	var top := UIManager.current()
	var here := top != null and top.screen_name == "mods"
	GameManager.save_now()
	GameManager.flush()
	if GameManager.load_save():
		# As telas guardadas ainda apontam para o mundo de antes. Quem estava em Mods continua em Mods.
		await UIManager.screens_ready()
		UIManager.restart_career()
		if here:
			UIManager.push("mods")


static func _in_fight() -> bool:
	var cur := UIManager.current()
	return cur != null and cur.screen_name in ["fight", "boxing_fight"]


func _process(_dt: float) -> void:
	if ModPacks.busy:
		_paint()
	elif _was_busy:
		refresh()


func _paint() -> void:
	if not is_instance_valid(_bar):
		return
	_bar.max_value = maxi(1, ModPacks.size)
	_bar.value = ModPacks.got
	var mb := "%.1f MB" % (ModPacks.got / 1048576.0)
	if ModPacks.size > 0:
		mb = I18n.t("%s de %s") % [mb, "%.1f MB" % (ModPacks.size / 1048576.0)]
	_count.text = mb if ModPacks.label == "" else ModPacks.label + "  ·  " + mb


func _details(p: Dictionary) -> void:
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label(p.nome, "H2", true))
	v.add_child(UIKit.label(I18n.t("Por %s  ·  Revisão %d") % [p.autor, int(p.revisao)], "Meta", true))
	if p.resumo != "":
		v.add_child(UIKit.label(p.resumo, "Body", true))
	if p.licenca != "":
		v.add_child(UIKit.label(p.licenca, "Small", true))
	v.add_child(UIKit.label(I18n.t("%d atletas  ·  %d academias  ·  %d ligas") % [p.atletas.size(), p.academias.size(), p.ligas.size()], "Small", true))
	v.add_child(UIKit.button("Desligar" if p.ativo else "Ligar", "InkButton", func():
		UIManager.close_modal()
		ModPacks.enable(p.id, not p.ativo)
		reopen()
		refresh()))
	v.add_child(UIKit.button("Remover do aparelho", "GhostButton", func():
		UIManager.close_modal()
		ModPacks.remove(p.id)
		reopen()
		refresh()))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _picked(path: String) -> void:
	var fail := ModPacks.install(path)
	ModPacks.error = fail
	_notice = fail if fail != "" else "Tudo instalado."
	if fail == "":
		reopen()
	if is_inside_tree():
		refresh()


func _open() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		if DisplayServer.file_dialog_show(I18n.t("Abrir pacote"), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(),
				func(ok: bool, paths: PackedStringArray, _index: int):
					if ok and not paths.is_empty():
						_picked.call_deferred(paths[0])) == OK:
			return
	var dialog := FileDialog.new()
	dialog.title = I18n.t("Abrir pacote")
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.cagemod ; CagePulse"])
	dialog.file_selected.connect(_picked)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)
