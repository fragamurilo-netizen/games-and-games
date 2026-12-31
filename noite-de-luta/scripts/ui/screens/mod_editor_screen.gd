extends BaseScreen
## Editor de um pacote do jogador: a lista de atletas, academias e ligas com o que muda em cada um.
## Tocar numa linha abre a ficha dela. Tudo é gravado na hora; os nomes entram no jogo quando a
## tela fecha, porque trocá-los relê a carreira aberta.

const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const PhotoFiles := ["*.png, *.jpg, *.jpeg, *.webp ; Imagens"]
const SheetFiles := ["*.csv, *.txt ; Planilha"]
var _id := ""
var _part := "atletas"
var _query := ""
var _div := ""
var _only := false
var _list: VBoxContainer
var _rosters := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Criar pacote"
	show_nav = false
	max_content_width = 820.0
	_id = String(p.get("id", ""))
	_part = String(p.get("part", "atletas"))


func on_show() -> void:
	super.on_show()
	if params.has("name"):
		var name := String(params.name)
		params.erase("name")
		_card.call_deferred(name, int(params.get("fighter", -1)))


func on_hide() -> void:
	super.on_hide()
	# A tela de Mods cuida disso quando é para lá que se volta.
	(func():
		var top := UIManager.current()
		if top != null and top.screen_name != "mods" and top != self and ModBuilder.apply():
			preload("res://scripts/ui/screens/mods_screen.gd").reopen()).call_deferred()


## Só atletas do mundo fictício servem de lista: na carreira do mundo real vale o elenco de fábrica.
func _world() -> GameWorld:
	return world() if MirrorWorld.is_mirror(world()) else null


func _roster() -> Array:
	if not _rosters.has(_part):
		_rosters[_part] = ModTable.roster(_part, _world())
	return _rosters[_part]


func refresh() -> void:
	var c := reset()
	var p := ModBuilder.get_pack(_id)
	if p.is_empty():
		c.add_child(UIKit.empty_state("archive", "O pacote não existe mais.", ""))
		return
	screen_title = p.nome
	UIManager.refresh_chrome()
	c.add_child(UIKit.gap(UITokens.S1))
	var top := UIKit.hbox(10)
	for item: Array in [["Dados", _about, "gear"], ["Em lote", _bulk, "table"]]:
		var b := UIKit.button(item[0], "GhostButton", item[1], item[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(b)
	c.add_child(top)
	if ModRow.counts(p) == I18n.t("Vazio"):
		c.add_child(UIKit.button("Como criar um mod", "GhostButton", UIManager.push.bind("mod_guide", {}), "book"))
	sections([["atletas", _count(p, "atletas", "Atletas")], ["academias", _count(p, "academias", "Academias")], ["ligas", _count(p, "ligas", "Ligas")]], _part, func(key: String):
		_part = key
		_query = ""
		_only = false
		refresh())
	var search := LineEdit.new()
	search.placeholder_text = I18n.t("Buscar por nome")
	search.accessibility_name = search.placeholder_text
	search.clear_button_enabled = true
	search.text = _query
	search.custom_minimum_size.y = 64
	search.text_changed.connect(func(q: String):
		_query = q
		_fill())
	c.add_child(search)
	var filters := UIKit.hbox(10)
	filters.add_child(UIKit.segment([["todos", "Todos"], ["meus", "Alterados"]], "meus" if _only else "todos", func(key: String):
		_only = key == "meus"
		refresh()))
	(filters.get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _part == "atletas":
		filters.add_child(PickSheet.button("Categoria" if _div == "" else Matchmaker.division_short(_div), func():
			PickSheet.divisions("Todas", _div, func(key: String):
				_div = key
				refresh()), _div != ""))
	c.add_child(filters)
	_list = UIKit.vbox(0)
	c.add_child(_list)
	_fill()
	var f := footer()
	f.add_child(UIKit.button("Exportar para compartilhar", "PrimaryButton", _export, "archive"))


func _count(p: Dictionary, part: String, title: String) -> String:
	var n: int = p[part].size()
	return I18n.t(title) if n == 0 else "%s %d" % [I18n.t(title), n]


func _hits(p: Dictionary) -> Array:
	var rows: Dictionary = p[_part]
	var out := []
	var seen := {}
	var key := ModTable.key_of(_query)
	for r: Dictionary in _roster():
		seen[r.nome] = true
		if _match(r.nome, r.info, rows, key) and (_div == "" or _part != "atletas" or r.get("div", "") == _div):
			out.append(r)
	# O que o pacote muda e não está nesta carreira (aposentado, outra época) também aparece.
	for name: String in rows:
		if not seen.has(name) and _div == "" and _match(name, "", rows, key):
			out.append({"nome": name, "info": "", "id": -1})
	return out


func _match(name: String, info: String, rows: Dictionary, key: String) -> bool:
	if _only and not rows.has(name):
		return false
	return key == "" or ModTable.key_of(name + " " + info + " " + String((rows.get(name, {}) as Dictionary).get("nome", ""))).contains(key)


func _fill() -> void:
	var p := ModBuilder.get_pack(_id)
	UIKit.clear(_list)
	var hits := _hits(p)
	if hits.is_empty():
		_list.add_child(UIKit.empty_state("search", "Nada por aqui", "Toque em Todos para escolher quem mudar." if _only and _query == "" else "Nenhum nome com essa busca."))
		return
	var box := UIKit.vbox(6)
	var rows := Progressive.new()
	_list.add_child(rows)
	rows.start(scroll(), box, hits.size(), func(list: Container, i: int):
		var r: Dictionary = hits[i]
		list.add_child(ModRow.make(p, _part, r.nome, _card.bind(r.nome, int(r.id)), r.info, int(r.id))))


# --- Ficha de uma linha -------------------------------------------------------------------------

func _card(name: String, id := -1) -> void:
	var p := ModBuilder.get_pack(_id)
	if p.is_empty():
		return
	var part := _part
	var row: Dictionary = p[part].get(name, {})
	var values := {}
	for key: String in ModPacks.TEXTS[part].keys() + ModPacks.COLORS[part]:
		values[key] = row.get(key, "")
	var v := UIKit.vbox(10)
	var head := UIKit.hbox(14)
	head.add_child(ModRow.picture(p, part, name, 104, id))
	var titles := UIKit.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titles.add_child(UIKit.label("No jogo", "Meta"))
	titles.add_child(ModRow._plain(name, "H2"))
	head.add_child(titles)
	v.add_child(head)
	var store := func() -> bool:
		var fail := ModBuilder.edit(_id, part, name, values)
		if fail != "":
			UIManager.toast(fail, UIColors.RED)
		return fail == ""
	const LABELS := {"nome": "Nome novo", "apelido": "Apelido", "sigla": "Sigla", "lema": "Lema", "canal": "Canal de TV"}
	for key: String in ModPacks.TEXTS[part]:
		var line := ModRow.field(v, LABELS[key], values[key], int(ModPacks.TEXTS[part][key]), name if key == "nome" and part != "ligas" else "")
		line.name = key
		line.text_changed.connect(func(s: String): values[key] = s)
	const TINTS := {"cor1": "Cor principal", "cor2": "Segunda cor", "cor": "Cor de destaque", "painel": "Cor do fundo"}
	for key: String in ModPacks.COLORS[part]:
		ModRow.colors(v, TINTS[key], values[key], func(hex: String): values[key] = hex)
	var image: String = ModPacks.IMAGES[part]
	var pictures := UIKit.hbox(10)
	var pick := UIKit.button("Escolher foto" if part == "atletas" else "Escolher escudo", "GhostButton", func():
		if store.call():
			_pick_image(part, name, id), "camera")
	pictures.add_child(pick)
	if row.has(image):
		pictures.add_child(UIKit.button("Tirar imagem", "GhostButton", func():
			if store.call():
				ModBuilder.set_image(_id, part, name, null)
				_again(name, id)))
	for b: Button in pictures.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(pictures)
	if part == "atletas":
		_look_buttons(v, row, name, id, store)
	v.add_child(UIKit.button("Salvar", "PrimaryButton", func():
		if store.call():
			UIManager.close_modal()
			refresh()))
	if not row.is_empty():
		v.add_child(UIKit.button("Voltar ao original", "GhostButton", func():
			ModBuilder.clear(_id, part, name)
			UIManager.close_modal()
			refresh()))
	v.add_child(UIKit.button("Cancelar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _look_buttons(v: VBoxContainer, row: Dictionary, name: String, id: int, store: Callable) -> void:
	if row.has("modelo"):
		v.add_child(UIKit.button("Tirar o visual do pacote", "GhostButton", func():
			if store.call():
				ModBuilder.drop_model(_id, name)
				_again(name, id)))
	elif _world() != null and _world().fighters.has(id):
		v.add_child(UIKit.button("Usar o visual desta carreira", "GhostButton", func():
			if not store.call():
				return
			if ModBuilder.take_model(_id, name, _world(), _world().fighter(id)):
				UIManager.toast("Rosto, corpo e roupa foram para o pacote.", UIColors.GREEN)
			else:
				UIManager.toast("Não foi possível copiar o visual.", UIColors.RED)
			_again(name, id), "shirt"))


func _again(name: String, id: int) -> void:
	UIManager.close_modal()
	refresh()
	_card(name, id)


func _pick_image(part: String, name: String, id: int) -> void:
	FilePick.open(self, "Escolher imagem", PackedStringArray(PhotoFiles), func(paths: PackedStringArray):
		_use_image(part, name, id, RealPhotos.gallery_image(paths[0])))


func _use_image(part: String, name: String, id: int, img: Image) -> void:
	if img == null:
		UIManager.toast(I18n.t("Escolha uma imagem JPG, PNG ou WebP."), UIColors.RED)
		return
	UIManager.close_all_modals()
	if part != "atletas":
		ModBuilder.set_image(_id, part, name, img)
		refresh()
		_card(name, id)
		return
	PhotoCrop.present(img, I18n.t("Foto de %s") % name, func(frame: Rect2i):
		var fail := ModBuilder.set_image(_id, part, name, img.get_region(frame))
		if fail != "":
			UIManager.toast(fail, UIColors.RED)
			return
		_again(name, id))


# --- Pacote inteiro -----------------------------------------------------------------------------

func _about() -> void:
	var p := ModBuilder.get_pack(_id)
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label("Dados do pacote", "H2"))
	var lines := {}
	for item: Array in [["nome", "Nome do pacote", 84], ["autor", "Seu nome", 84], ["resumo", "O que ele muda", 200], ["licenca", "Licença", 84]]:
		lines[item[0]] = ModRow.field(v, item[1], p[item[0]], item[2])
	v.add_child(UIKit.button("Salvar", "PrimaryButton", func():
		var values := {}
		for key: String in lines:
			values[key] = lines[key].text
		if not ModBuilder.describe(_id, values):
			UIManager.toast("O pacote precisa de nome e autor.", UIColors.RED)
			return
		UIManager.close_modal()
		refresh()))
	v.add_child(UIKit.button("Cancelar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _bulk() -> void:
	var go := func(then: Callable):
		UIManager.close_modal()
		then.call()
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header("Em lote"))
	v.add_child(UIKit.menu_group([
		UIKit.menu_row("list", "Colar uma lista", "Um por linha: nome do jogo = nome novo", go.bind(_paste)),
		UIKit.menu_row("camera", "Várias imagens de uma vez", "Cada arquivo com o nome de quem aparece", go.bind(func():
			FilePick.open(self, "Escolher imagens", PackedStringArray(PhotoFiles), func(paths: PackedStringArray):
				_result(ModBuilder.paste_images(_id, _part, paths)), true))),
		UIKit.menu_row("table", "Abrir planilha", "Arquivo .csv do Excel ou do Google", go.bind(func():
			FilePick.open(self, "Abrir planilha", PackedStringArray(SheetFiles), func(paths: PackedStringArray):
				_result(ModBuilder.paste(_id, _part, ModTable.text_of(FileAccess.get_file_as_bytes(paths[0]))))))),
		UIKit.menu_row("save", "Salvar planilha", "Todos os nomes desta aba, para preencher", go.bind(_sheet))]))
	UIManager.show_modal(v, true)


func _paste() -> void:
	var v := UIKit.vbox(10)
	v.add_child(UIKit.label("Colar uma lista", "H2"))
	var text := TextEdit.new()
	text.custom_minimum_size.y = 300
	text.placeholder_text = {"atletas": "Alan Peres = Tadeu Montanha (Bigorna)", "academias": "Albion Elite Team = Casa do Vento", "ligas": "VANTA = Liga Farol (LF)"}[_part]
	text.accessibility_name = I18n.t("Lista de nomes")
	v.add_child(text)
	v.add_child(UIKit.button("Colar", "GhostButton", func(): text.text = DisplayServer.clipboard_get()))
	v.add_child(UIKit.button("Aplicar", "PrimaryButton", func():
		var got := ModBuilder.paste(_id, _part, text.text)
		UIManager.close_modal()
		_result(got)))
	v.add_child(UIKit.button("Cancelar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _result(got: Dictionary) -> void:
	if int(got.feitos) > 0:
		_only = true
	refresh()
	UIManager.toast(Fmt.plural(int(got.feitos), "alterado", "alterados"), UIColors.GREEN if int(got.feitos) > 0 else UIColors.RED)
	if not (got.sobras as Array).is_empty():
		ModRow.report(got.sobras)


func _sheet() -> void:
	var p := ModBuilder.get_pack(_id)
	var part := _part
	FilePick.save(self, "Salvar planilha", part + ".csv", PackedStringArray(["*.csv ; CSV"]), func(path: String):
		var list := []
		for r: Dictionary in _roster():
			list.append(r.nome)
		var f := FileAccess.open(path, FileAccess.WRITE)
		var ok := f != null and f.store_string(ModTable.sheet(part, list, p[part]))
		UIManager.toast("Planilha salva." if ok else "Não foi possível gravar. Confira o espaço livre.", UIColors.GREEN if ok else UIColors.RED))


func _export() -> void:
	var p := ModBuilder.get_pack(_id)
	if p.atletas.is_empty() and p.academias.is_empty() and p.ligas.is_empty():
		UIManager.toast("O pacote ainda está vazio.", UIColors.RED)
		return
	var file := RealPhotos.slug(p.nome, "")
	FilePick.save(self, "Exportar pacote", (file if file != "" else "pacote") + ".cagemod", PackedStringArray(["*.cagemod ; CagePulse"]), func(path: String):
		var fail := ModBuilder.export(_id, path)
		UIManager.toast("Pacote salvo. Mande o arquivo para quem quiser." if fail == "" else fail, UIColors.GREEN if fail == "" else UIColors.RED))
