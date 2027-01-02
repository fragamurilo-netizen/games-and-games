extends BaseScreen
## Mods em três abas. Comunidade lista o que há no mod.io e baixa com um toque (ou de um link e de um
## arquivo); Instalados liga, ordena, mostra o que cada pacote muda e procura atualização; Criar monta
## um pacote dentro do jogo. O download segue se o jogador sair da tela.

const FILES := ["*.cagemod, *.zip, *.json, *.png, *.jpg, *.jpeg, *.webp, *.csv ; CagePulse"]
var _bar: ProgressBar
var _count: Label
var _link: LineEdit
var _was_busy := false
var _waiting := false
var _tab := "explorar"
static var _notice := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mods"
	show_nav = false
	_tab = String(p.get("tab", _tab))


## A lista e o editor mudam fora daqui: voltar a esta tela sempre remonta.
func _stamp() -> String:
	return super._stamp() + "|" + ModPacks.signature()


func on_show() -> void:
	super.on_show()
	if not get_tree().root.files_dropped.is_connected(_dropped):
		get_tree().root.files_dropped.connect(_dropped)
	if ModBuilder.apply():
		reopen()
		refresh()
	if params.has("file"):
		var file := String(params.file)
		params.erase("file")
		_arrive.call_deferred(PackedStringArray([file]))


func on_hide() -> void:
	super.on_hide()
	if not ModPacks.busy:
		_notice = ""
	if get_tree() != null and get_tree().root.files_dropped.is_connected(_dropped):
		get_tree().root.files_dropped.disconnect(_dropped)


## No PC, soltar arquivos ou uma pasta em cima da janela mostra o que há neles.
func _dropped(files: PackedStringArray) -> void:
	if UIManager.current() == self and UIManager._modals.is_empty():
		_arrive(files)


func refresh() -> void:
	# As capas pedem a janela larga; as listas, uma coluna de leitura.
	max_content_width = 1320.0 if _tab == "explorar" else 820.0
	var c := reset()
	_bar = null
	_link = null
	_was_busy = ModPacks.busy
	set_process(ModPacks.busy)
	c.add_child(UIKit.gap(UITokens.S1))
	sections([["explorar", "Comunidade"], ["instalados", "Instalados"], ["criar", "Criar"]], _tab, func(key: String):
		_tab = key
		_notice = ""
		refresh())
	if ModPacks.busy:
		c.add_child(_progress())
	if _notice != "":
		c.add_child(UIKit.colored(I18n.t(_notice), UIColors.RED if ModPacks.error != "" else UIColors.GREEN, "Small", true))
	if not Edition.store and (AppSettings.world_real if world() == null else not MirrorWorld.is_mirror(world())):
		c.add_child(UIKit.label("Os pacotes valem no mundo fictício. A carreira ou o mundo escolhido agora é o real.", "Small", true))
	match _tab:
		"instalados":
			_installed(c)
		"criar":
			_create(c)
		_:
			_explore(c)


# --- Explorar -----------------------------------------------------------------------------------

func _explore(c: VBoxContainer) -> void:
	var shelf := ModioShelf.new()
	shelf.width = content_width()
	shelf.chosen.connect(_mod)
	shelf.landed.connect(func(path: String): _arrive(PackedStringArray([path])))
	c.add_child(shelf)
	if ModioHub.on() and ModioHub.problem == "":
		c.add_child(UIKit.section_header("Link ou arquivo"))
		c.add_child(_by_link())
		return
	c.add_child(UIKit.section_header("Sem o mod.io"))
	c.add_child(_official())
	var rows: Array = ModPacks.catalogs.get(ModPacks.OFFICIAL, [])
	if rows.is_empty():
		c.add_child(UIKit.button("Escolher um por um", "GhostButton", _browse, "list"))
	else:
		c.add_child(UIKit.section_header("Escolher um por um"))
		var list := []
		for row: Dictionary in rows:
			var have := ModPacks.installed(row.id)
			var state := I18n.t("Baixar") if have.is_empty() else (I18n.t("Atualizar") if int(have.revisao) < int(row.revisao) else I18n.t("Instalado"))
			var info := "%.1f MB" % (int(row.tamanho) / 1048576.0)
			if row.autor != "":
				info = row.autor + "  ·  " + info
			list.append(UIKit.menu_row("check" if state == I18n.t("Instalado") else "down", row.nome, state + "  ·  " + info, _offer.bind(row)))
		c.add_child(UIKit.menu_group(list))
	c.add_child(UIKit.section_header("Pacote de outra pessoa"))
	c.add_child(_by_link())


## A folha de um mod: capa, quem fez, o que traz, e o botão que baixa, atualiza ou abre o que já está aqui.
func _mod(row: Dictionary) -> void:
	var state := ModioHub.state_of(row)
	var v := UIKit.vbox(10)
	v.add_child(ModioShelf.cover(row, minf(content_width(), 760.0)))
	v.add_child(ModRow._plain(row.nome, "H2"))
	var bits := PackedStringArray([row.autor])
	for text: String in [ModArrival.mb(row.arquivo.tamanho), Fmt.plural(row.baixados, "download", "downloads") if row.baixados > 0 else "",
		I18n.t("%d%% gostaram") % row.gostaram if row.votos >= 5 else ""]:
		if text != "":
			bits.append(text)
	v.add_child(ModRow._plain("  ·  ".join(bits), "Meta"))
	if not row.etiquetas.is_empty():
		v.add_child(ModRow._plain("  ·  ".join(PackedStringArray(row.etiquetas)), "Meta"))
	for text: String in [row.resumo, row.texto if row.texto != row.resumo else "", row.arquivo.novidades if state == "novo" else ""]:
		if text != "":
			var l := ModRow._plain(text, "Body")
			l.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
	if state == "instalado":
		v.add_child(UIKit.button("Abrir em Instalados", "PrimaryButton", func():
			UIManager.close_modal()
			_details(ModioHub.pack_of(row))))
	else:
		var go := UIKit.button("Baixar e instalar" if state == "" else "Atualizar", "PrimaryButton", func():
			UIManager.close_modal()
			_fetch_mod(row), "down")
		go.disabled = ModPacks.busy
		v.add_child(go)
	var foot := UIKit.hbox(10)
	for item: Array in [["Ver no mod.io", ModioHub.open_page.bind(row.pagina)], ["Denunciar", ModioHub.report.bind(row)]]:
		var b := UIKit.button(item[0], "GhostButton", item[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(b)
	v.add_child(foot)
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _fetch_mod(row: Dictionary) -> void:
	if ModPacks.busy:
		return
	_notice = ""
	_settle(ModioHub.install.bind(get_tree(), row))
	refresh()


func _official() -> Control:
	var v := UIKit.card()
	v.add_child(UIKit.label("Pacote oficial", "H2"))
	v.add_child(UIKit.label("Escudos das ligas e apelidos para o elenco. Baixa e instala tudo de uma vez, e vale também para a carreira aberta.", "Body", true))
	var have := not ModPacks.installed("oficial").is_empty()
	v.add_child(UIKit.button("Procurar atualização" if have else "Baixar tudo", "GhostButton" if have else "PrimaryButton", _start.bind(ModPacks.OFFICIAL), "down"))
	return UIKit.card_panel(v)


func _browse() -> void:
	_notice = ""
	_list_official(get_tree())
	refresh()


static func _list_official(tree: SceneTree) -> void:
	_notice = await ModPacks.browse(tree)


func _offer(row: Dictionary) -> void:
	var have := ModPacks.installed(row.id)
	if not have.is_empty() and int(have.revisao) >= int(row.revisao):
		_details(have)
		return
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label(row.nome, "H2", true))
	if row.autor != "":
		v.add_child(UIKit.label(I18n.t("Por %s  ·  Revisão %d") % [row.autor, int(row.revisao)], "Meta", true))
	if row.resumo != "":
		v.add_child(UIKit.label(row.resumo, "Body", true))
	v.add_child(UIKit.button("Baixar" if have.is_empty() else "Atualizar", "PrimaryButton", func():
		UIManager.close_modal()
		_start(ModPacks.OFFICIAL, [row.id]), "down"))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _progress() -> Control:
	var v := UIKit.card()
	_count = UIKit.label("", "Body", true)
	v.add_child(_count)
	_bar = UIKit.bar(0, 1, UIColors.D_ACCENT, 14)
	v.add_child(_bar)
	v.add_child(UIKit.button("Parar", "GhostButton", ModPacks.cancel))
	_paint()
	return UIKit.card_panel(v)


func _by_link() -> Control:
	var v := UIKit.card()
	v.add_child(UIKit.label("Cole o link ou abra o arquivo: pacote, .zip, fotos com o nome do atleta, planilha ou criação da Oficina.", "Body", true))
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
	v.add_child(UIKit.button("Abrir arquivos do aparelho", "GhostButton", _open, "archive"))
	v.add_child(UIKit.label("Pacotes de outras pessoas não passam pela nossa conferência. Baixe só de quem você confia.", "Small", true))
	return UIKit.card_panel(v)


func _paste() -> void:
	_link.text = DisplayServer.clipboard_get().strip_edges().left(600)


func _from_link() -> void:
	if _link.text.strip_edges() == "":
		_link.grab_focus()
		return
	_start(_link.text)


func _start(link: String, only: Array = []) -> void:
	if ModPacks.busy:
		return
	_notice = ""
	_transfer(get_tree(), link, only)
	refresh()


## Não depende da tela: quem sai e volta encontra o andamento ou o resultado.
## Sem link, procura versão nova de tudo o que está instalado.
static func _transfer(tree: SceneTree, link: String, only: Array = []) -> void:
	_settle(_update_all.bind(tree) if link == "" else ModPacks.download.bind(tree, link, only))


static func _update_all(tree: SceneTree) -> String:
	var fail := await ModPacks.update_all(tree)
	return fail if fail != "" else await ModioHub.update_all(tree)


## Espera o trabalho acabar e conta como foi, onde o jogador estiver.
static func _settle(work: Callable) -> void:
	var before := ModPacks.signature()
	var fail: String = await work.call()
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
	var here := top.screen_name if top != null else ""
	var back := top.params if top != null else {}
	var tab := String(top.get("_tab")) if here == "mods" else ""
	GameManager.save_now()
	GameManager.flush()
	if GameManager.load_save():
		# As telas guardadas ainda apontam para o mundo de antes. Quem estava em Mods continua em Mods.
		await UIManager.screens_ready()
		UIManager.restart_career()
		if here == "mods":
			UIManager.push("mods", {"tab": tab})
		elif here == "mod_guide":
			UIManager.push("mods", {"tab": "criar"})
			UIManager.push(here, back)
		elif here in ["fighter", "competicao"]:
			UIManager.push(here, back)


static func _in_fight() -> bool:
	var cur := UIManager.current()
	return cur != null and cur.screen_name in ["fight", "sparring", "boxing_fight"]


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


# --- Instalados ---------------------------------------------------------------------------------

func _installed(c: VBoxContainer) -> void:
	var packs := ModPacks.library()
	if packs.is_empty():
		c.add_child(UIKit.empty_state("archive", "Nenhum pacote instalado", "Baixe um em Explorar ou monte o seu em Criar."))
	else:
		var rows := []
		# O de cima vence: a lista mostra a ordem ao contrário de como ela é lida.
		for i in range(packs.size() - 1, -1, -1):
			var p: Dictionary = packs[i]
			var on := I18n.t("Ligado") if p.ativo else I18n.t("Desligado")
			var row := UIKit.menu_row("check" if p.ativo else "close", p.nome, "%s  ·  %s" % [on, p.autor], _details.bind(p))
			row.modulate.a = 1.0 if p.ativo else 0.6
			rows.append(row)
		c.add_child(UIKit.menu_group(rows))
		if packs.size() > 1:
			c.add_child(UIKit.label("Quando dois pacotes mexem no mesmo nome, vale o que está mais acima.", "Small", true))
		if packs.any(func(p: Dictionary) -> bool: return p.origem != "" or ModioHub.mod_of(p) > 0):
			c.add_child(UIKit.button("Procurar atualizações", "GhostButton", _start.bind(""), "down"))
		if packs.size() > 1:
			var any := ModPacks.active()
			c.add_child(UIKit.button("Desligar todos" if any else "Ligar todos", "GhostButton", func():
				for p: Dictionary in packs:
					ModPacks.enable(p.id, not any)
				_changed()))
	c.add_child(UIKit.section_header("Coleções de atletas" if Edition.store else "Mundo real e coleções"))
	c.add_child(preload("res://scripts/ui/components/mod_controls.gd").new())


## Alguma coisa mudou na lista: os nomes entram na carreira aberta e a tela é refeita.
func _changed() -> void:
	reopen()
	if is_inside_tree():
		refresh()


func _details(p: Dictionary) -> void:
	var v := UIKit.vbox(10)
	if p.has("capa"):
		var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(ModBuilder.cover_path(p)))
		if img != null:
			v.add_child(ModArrival.front(img))
	v.add_child(UIKit.label(p.nome, "H2", true))
	v.add_child(UIKit.label(I18n.t("Por %s  ·  Revisão %d") % [p.autor, int(p.revisao)], "Meta", true))
	if p.resumo != "":
		v.add_child(UIKit.label(p.resumo, "Body", true))
	if p.licenca != "":
		v.add_child(UIKit.label(p.licenca, "Small", true))
	v.add_child(UIKit.label(ModRow.counts(p), "Small", true))
	var parts := ModPacks.parts_of(p)
	if p.ativo and parts.size() > 1:
		var list := OptionList.new()
		for it: Array in parts:
			var part: String = it[0]
			list.add(OptionRow.toggle("%s (%d)" % [I18n.t(ModPacks.PARTS[part]), it[1]], ModPacks.takes(p, part), func(on: bool):
				ModPacks.set_part(p.id, part, on)
				_later())).name = "Parte_" + part
		v.add_child(list)
	var clash := ModPacks.clashes(p.id)
	for id: String in clash:
		v.add_child(UIKit.label(I18n.t("%d em comum com %s") % [clash[id], ModPacks.installed(id).nome], "Small", true))
	v.add_child(UIKit.button("Desligar" if p.ativo else "Ligar", "InkButton", func():
		UIManager.close_modal()
		ModPacks.enable(p.id, not p.ativo)
		_changed()))
	v.add_child(UIKit.button("Ver o que muda", "GhostButton", func():
		UIManager.close_modal()
		_changes(p)))
	if p.meu:
		v.add_child(UIKit.button("Editar", "GhostButton", func():
			UIManager.close_modal()
			UIManager.push("mod_editor", {"id": p.id})))
	else:
		v.add_child(UIKit.button("Editar uma cópia", "GhostButton", func():
			UIManager.close_modal()
			var copy := ModBuilder.copy_of(p.id)
			if copy == "":
				UIManager.toast("Não foi possível criar. Remova um pacote ou confira o nome.", UIColors.RED)
				return
			UIManager.push("mod_editor", {"id": copy})))
	var packs := ModPacks.library()
	if packs.size() > 1:
		var at := packs.find_custom(func(o: Dictionary) -> bool: return o.id == p.id)
		var row := UIKit.hbox(10)
		for item: Array in [["Subir", 1, at < packs.size() - 1, "up"], ["Descer", -1, at > 0, "down"]]:
			var b := UIKit.button(item[0], "GhostButton", func():
				UIManager.close_modal()
				ModPacks.move(p.id, item[1])
				_changed(), item[3])
			b.disabled = not item[2]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		v.add_child(row)
	v.add_child(UIKit.button("Remover do aparelho", "GhostButton", func():
		UIManager.close_modal()
		if p.meu:
			UIManager.confirm("Remover o seu pacote?", "O que você montou será apagado deste aparelho. Exporte antes se quiser guardar.", "Remover", _drop.bind(p.id))
		else:
			_drop(p.id)))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


## As chaves das partes valem na hora, mas a carreira só é relida quando a folha fecha.
func _later() -> void:
	if _waiting:
		return
	_waiting = true
	var before := ModPacks.signature()
	while is_inside_tree() and not UIManager._modals.is_empty():
		await get_tree().process_frame
	_waiting = false
	if before != "":
		_changed()


func _drop(id: String) -> void:
	ModPacks.remove(id)
	_changed()


## Antes e depois de cada nome, com a imagem quando há.
func _changes(p: Dictionary) -> void:
	const LIMIT := 60
	var v := UIKit.vbox(8)
	v.add_child(UIKit.label(p.nome, "H2", true))
	for part: Array in [["ligas", "Ligas"], ["academias", "Academias"], ["atletas", "Atletas"]]:
		var rows: Dictionary = p[part[0]]
		if rows.is_empty():
			continue
		v.add_child(UIKit.section_header(part[1]))
		var ids := {}
		if MirrorWorld.is_mirror(world()):
			for r: Dictionary in ModTable.roster(part[0], world()):
				ids[r.nome] = int(r.id)
		var names := rows.keys().slice(0, LIMIT)
		for name: String in names:
			v.add_child(ModRow.make(p, part[0], name, Callable(), "", ids.get(name, -1)))
		if rows.size() > LIMIT:
			v.add_child(UIKit.label(I18n.t("e mais %d") % (rows.size() - LIMIT), "Small"))
	if not p.criacoes.is_empty():
		v.add_child(UIKit.section_header("Criações da Oficina"))
		for kind: String in p.criacoes:
			for key: String in p.criacoes[kind]:
				v.add_child(ModRow.creation(kind, p.criacoes[kind][key], Callable()))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


# --- Criar --------------------------------------------------------------------------------------

func _create(c: VBoxContainer) -> void:
	var own := ModBuilder.mine()
	var v := UIKit.card()
	v.add_child(UIKit.label("Monte o seu pacote", "H2"))
	v.add_child(UIKit.label("Troque nomes, apelidos, fotos, escudos e cores aqui mesmo, sem computador. Depois é só mandar o arquivo para quem quiser.", "Body", true))
	v.add_child(UIKit.button("Criar pacote", "PrimaryButton" if own.is_empty() else "GhostButton", new_pack, "plus"))
	v.add_child(UIKit.button("Como criar um mod", "GhostButton", UIManager.push.bind("mod_guide", {}), "book"))
	c.add_child(UIKit.card_panel(v))
	if not own.is_empty():
		c.add_child(UIKit.section_header("Seus pacotes"))
		var rows := []
		for p: Dictionary in own:
			rows.append(UIKit.menu_row("palette", p.nome, ModRow.counts(p),
				UIManager.push.bind("mod_editor", {"id": p.id})))
		c.add_child(UIKit.menu_group(rows))
	c.add_child(UIKit.section_header("No computador"))
	c.add_child(UIKit.label("Junte num .zip as fotos com o nome do atleta (Alan Peres.jpg) e, se quiser, uma planilha. O jogo reconhece quem é quem.", "Body", true))
	c.add_child(UIKit.button("Salvar planilhas em branco", "GhostButton", blank.bind(self), "table"))


static func new_pack() -> void:
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label("Criar pacote", "H2"))
	var fields := {}
	for item: Array in [["nome", "Nome do pacote", I18n.t("Meu pacote")], ["autor", "Seu nome", ""]]:
		var line := ModRow.field(v, item[1], item[2], 84)
		fields[item[0]] = line
	v.add_child(UIKit.button("Criar", "PrimaryButton", func():
		var title: String = fields.nome.text.strip_edges()
		var author: String = fields.autor.text.strip_edges()
		var id := ModBuilder.create(title if title != "" else I18n.t("Meu pacote"), author if author != "" else I18n.t("Autor não informado"))
		if id == "":
			UIManager.toast("Não foi possível criar. Remova um pacote ou confira o nome.", UIColors.RED)
			return
		UIManager.close_modal()
		UIManager.push("mod_editor", {"id": id})))
	v.add_child(UIKit.button("Voltar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


## Um zip com as três planilhas e as pastas certas: preencher e abrir de volta no jogo.
static func blank(host: Node) -> void:
	FilePick.save(host, "Salvar planilhas", "cagepulse-pacote.zip", PackedStringArray(["*.zip ; ZIP"]), func(path: String):
		UIManager.toast("Planilhas salvas." if ModBuilder.blank(path) else "Não foi possível gravar. Confira o espaço livre."))


## Mostra o que veio. A carreira aberta recebe os nomes novos depois do sim.
func _arrive(paths: PackedStringArray) -> void:
	ModArrival.open(paths, _landed)


func _landed(got: Dictionary) -> void:
	ModPacks.error = got.erro
	_notice = got.erro if got.erro != "" else "Tudo instalado."
	if got.pacotes + got.colecoes > 0:
		_tab = "instalados"
	if got.erro != "":
		UIManager.toast(I18n.t(got.erro), UIColors.RED)
	else:
		UIManager.toast(I18n.t(_notice), UIColors.GREEN)
	if got.pacotes > 0:
		reopen()
	if is_inside_tree():
		refresh()
	if not got.sobras.is_empty():
		ModRow.report(got.sobras)
	if got.criacoes > 0 and got.pacotes + got.colecoes == 0:
		UIManager.push("workshop", {"kind": got.tipo})


func _open() -> void:
	FilePick.open(self, "Abrir arquivos", PackedStringArray(FILES), _arrive, true)
