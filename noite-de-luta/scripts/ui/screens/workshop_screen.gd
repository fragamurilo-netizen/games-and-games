extends BaseScreen
## A Oficina: tudo o que dá para criar no jogo, num lugar só. Cada tipo tem a lista das criações (as do jogador,
## as dos pacotes e as prontas) e o editor. O palco ao lado mostra a criação da vez valendo de verdade: escolher
## na lista já experimenta. Editar uma que não é do jogador abre uma cópia.
##
## Deitado e no computador: os tipos (ou os grupos do editor) em letra de cartaz, a lista no meio e o palco à
## direita. Em pé: o palco no alto, a lista embaixo e os botões no pé.
##
## Parâmetros: `kind` abre direto num tipo; `create` entra no editor de uma criação nova; `fighter`, `world` e
## `accept` editam um atleta: o editor já abre com o que ele faz hoje e Aplicar entrega o resultado a `accept`.
## Com `accept` e `data`, edita uma ficha solta (a de um pacote) do mesmo jeito.

const KINDS := ["calcao", "rosto", "golpes", "movimento", "noite", "logo", "competicao", "transmissao", "filtro", "camera"]
const ART := {"": "luta", "calcao": "boxe", "rosto": "campanha", "corpo": "boxe", "tinta": "boxe", "golpes": "luta", "movimento": "arcade", "noite": "noite", "logo": "torneio",
	"competicao": "torneio", "transmissao": "noite", "filtro": "luta", "camera": "campanha"}
const Sheets := preload("res://scripts/ui/workshop/library_sheets.gd")
const WhoSheet := preload("res://scripts/ui/workshop/who_sheet.gd")

var _kind := ""
var _editing := false
var _pick := ""
var _frame: Control
var _photo: InkPhoto
var _holder: Control
var _stage: StudioStage
var _stage_kind := ""
var _rail: Array[PosterButton] = []
var _rail_keys: Array[String] = []
var _strip_box: VBoxContainer
var _scene_box: Container
var _hint: Label
var _bar: HBoxContainer
var _list: OptionList
var _shape := ""
var _column := 400.0
var _wait := 0.0
## Editor: a ficha inteira da vez, a de quando abriu, as voltas do Desfazer e o campo aberto numa página.
var _draft := {}
var _start := {}
var _past: Array[Dictionary] = []
var _last_key := ""
var _last_ms := 0
var _from := ""
var _title := ""
var _group := ""
var _open_field := {}
## Peça aberta de um campo de itens (a camada do calção): [campo, lugar na lista].
var _item: Array = []
var _comparing := false
## Escolhendo na lista uma criação para trazer ao editor aberto, inteira ou só uma parte.
var _borrowing := false
var _own_pick := ""
## O que um atleta da carreira usa hoje, aberto na lista como se fosse uma criação.
var _guest := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	_begin(p)


func _begin(p: Dictionary) -> void:
	screen_title = I18n.t("Oficina")
	_kind = String(p.get("kind", ""))
	LogoDesign.house = p.get("casa", LogoDesign.SAMPLE)
	if _kind != "" and not Workshop.KINDS.has(_kind):
		_kind = ""
	if _kind != "":
		_pick = Workshop.first(_kind)
	if _lent():
		var data: Dictionary = p.get("data", {})
		var f: Fighter = p.get("fighter")
		if f != null and not p.has("data"):
			data = Workshop.taken_from(_kind, f, p.get("world"))
		_open_editor({"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": data})
		_title = String(p.get("title", "")) if p.has("title") or f == null else (f.last if f.last != "" else f.first)
	elif bool(p.get("create", false)):
		_open_editor({"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": {}})


## Editando alguém de fora da Oficina: o resultado volta para quem abriu.
func _lent() -> bool:
	return params.has("accept")


func on_show() -> void:
	super.on_show()
	if _stage == null:
		# Quem volta de outro editor encontra o palco desmontado.
		_wait = 0.0
		set_process(true)
	_try(_shown_data())
	_first_focus.call_deferred()


func on_hide() -> void:
	_drop_stage()
	for kind: String in KINDS:
		Workshop.stop_trial(kind)


func _exit_tree() -> void:
	for kind: String in KINDS:
		Workshop.stop_trial(kind)


func _stamp() -> String:
	return super._stamp() + "|%d" % Workshop.rev if not _editing else super._stamp()


func _wide() -> bool:
	return UILayout.viewport.x >= 1000 and UILayout.viewport.x > UILayout.viewport.y * 1.2


func _home() -> bool:
	return _kind == ""


## A página da coluna que está aberta.
func _here() -> String:
	return _group if _editing else _kind


func refresh() -> void:
	if _home() and _wide():
		# Deitado não existe a folha de entrada: a coluna dos tipos já é ela.
		_kind = KINDS[0]
		_pick = Workshop.first(_kind)
	var shape := _shape_now()
	if _shape != shape or not is_instance_valid(_frame):
		_shape = shape
		_build_frame()
	var c := reset()
	c.add_theme_constant_override(&"separation", 0)
	_list = null
	if _home():
		_cover(c)
	elif not _open_field.is_empty():
		_field_page(c)
	elif not _item.is_empty():
		_item_page(c)
	elif _editing:
		_list = _fields_page()
		c.add_child(_list)
	else:
		_list = _library()
		c.add_child(_list)
	if _list != null:
		_list.hinted.connect(func(words: String): _hint.text = words)
	_hint.text = ""
	_hold_layer()
	_sync_rail()
	_sync_bar()
	_sync_scenes()
	_wait = 0.0
	set_process(not _home())


# --- Quadro ------------------------------------------------------------------------------------

## O que obriga a montar o quadro de novo: o tamanho da tela, a página e os grupos que a ficha tem agora.
func _shape_now() -> String:
	if _editing:
		var groups := DesignSpec.groups(Workshop.fields(_kind), _draft)
		if _group not in groups:
			_group = groups[0] if not groups.is_empty() else ""
		return "%s|%s" % [UILayout.viewport, ",".join(groups)]
	return "%s|%s|%s" % [UILayout.viewport, _home(), _borrowing]


func _build_frame() -> void:
	var body := get_node(^"Body") as VBoxContainer
	var sc := scroll()
	if is_instance_valid(_frame):
		if is_instance_valid(_stage):
			_stage.get_parent().remove_child(_stage)
		sc.get_parent().remove_child(sc)
		_frame.queue_free()
	else:
		body.remove_child(sc)
	_rail.clear()
	_rail_keys.clear()
	_strip_box = null
	_hint = UIKit.label("", "Small", true)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override(&"font_color", UIColors.D_MUTED)
	_bar = UIKit.hbox(10)
	_scene_box = UIKit.hbox(0)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.clip_contents = true
	_photo = InkPhoto.new()
	_holder.add_child(_photo)
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame = _landscape(sc) if _wide() else _portrait(sc)
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_frame)
	body.move_child(_frame, 0)
	_photo.paste(MenuShots.photo(ART[_kind]), MenuShots.focus(ART[_kind]))
	if is_instance_valid(_stage):
		_seat()
	_full = false
	_full_b = null
	if not _home():
		# Deitado os dois botões ficam no canto do palco. Em pé, na linha do título: a imagem é pequena demais para eles.
		_full_b = _full_button()
		var home: Node = _holder if _wide() else _head
		home.add_child(_full_b)
		if _editing:
			home.add_child(_hold_button())


func _margins(side: int) -> void:
	# A fita passa 12 px dos lados da linha: a margem fica dentro da rolagem, que não a corta.
	_margin_node.add_theme_constant_override(&"margin_left", side)
	_margin_node.add_theme_constant_override(&"margin_right", side)
	_margin_node.add_theme_constant_override(&"margin_top", 4)
	_margin_node.add_theme_constant_override(&"margin_bottom", 18)


func _portrait(sc: ScrollContainer) -> Control:
	var view := UILayout.viewport
	var gutter := 24 if view.x < 760 else roundi(view.x * 0.06)
	var v := UIKit.vbox(0)
	_photo.torn = Vector4(0, 0, 0, 30)
	_holder.custom_minimum_size.y = roundf(view.y * (0.2 if _home() else 0.34))
	v.add_child(_holder)
	v.add_child(UIKit.margin(_heading(44), gutter - 14, 2, gutter, 0))
	if not _home():
		v.add_child(UIKit.margin(_scene_box, gutter, 2, gutter, 4))
	if _editing:
		_strip_box = UIKit.vbox(0)
		v.add_child(UIKit.margin(_strip_box, gutter, 0, gutter, 4))
	_margins(gutter)
	_column = view.x - gutter * 2.0
	v.add_child(sc)
	if not _home():
		_hint.custom_minimum_size.y = 46
		v.add_child(UIKit.margin(_hint, gutter, 0, gutter, 2))
		v.add_child(UIKit.margin(_bar, gutter, 0, gutter, 14))
	return v


func _landscape(sc: ScrollContainer) -> Control:
	var view := UILayout.viewport
	var short := view.y < 620
	var gutter := roundi(view.x * 0.042)
	var h := UIKit.hbox(0)
	var rail := UIKit.vbox(0)
	rail.custom_minimum_size.x = clampf(view.x * 0.19, 220, 360)
	rail.add_child(_heading(34 if short else 42))
	rail.add_child(UIKit.gap(6 if short else 26))
	var items := _rail_items()
	var px := clampi(floori((view.y - (96 if short else 250)) / (maxi(6, items.size()) * (PosterLabel.CAP + 0.36))), 26, 74)
	for it: Array in items:
		var key := String(it[0])
		var b := PosterButton.make(I18n.t(it[1]), px, _enter.bind(key))
		b.name = "Pagina" + key.capitalize().replace(" ", "")
		b.most = 110.0
		b.focus_entered.connect(_turn_to.bind(key))
		rail.add_child(b)
		_rail.append(b)
		_rail_keys.append(key)
	rail.add_child(UIKit.spacer())
	h.add_child(UIKit.margin(rail, gutter, 12 if short else 40, 0, 12))
	var mid := UIKit.vbox(0)
	mid.custom_minimum_size.x = clampf(view.x * 0.34, 440, 660)
	var inset := 26 if short else 46
	_margins(inset)
	_column = mid.custom_minimum_size.x - inset * 2.0
	mid.add_child(UIKit.gap(12 if short else 44))
	mid.add_child(sc)
	_hint.custom_minimum_size.y = 44 if short else 64
	mid.add_child(UIKit.margin(_hint, inset, 0, 26, 2))
	mid.add_child(UIKit.margin(_bar, inset, 0, inset, 12 if short else 36))
	h.add_child(mid)
	_photo.torn = Vector4(42, 0, 0, 0)
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_holder)
	_holder.add_child(_scene_box)
	_scene_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_scene_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_scene_box.offset_left = 72
	_scene_box.offset_right = -24
	_scene_box.offset_top = -UIKit.segment_height() - (12 if short else 30)
	_scene_box.offset_bottom = -12 if short else -30
	return h


## Na lista, a coluna são os tipos; no editor, os grupos de ajustes.
func _rail_items() -> Array:
	if _editing:
		return DesignSpec.groups(Workshop.fields(_kind), _draft).map(func(g: String) -> Array: return [g, DesignSpec.word(g)])
	if _borrowing:
		return [[_kind, Workshop.KINDS[_kind][1]]]
	return KINDS.map(func(k: String) -> Array: return [k, Workshop.KINDS[k][1]]) + [["mods", "Mods"]]


func _heading(px: int) -> Control:
	var row := UIKit.hbox(10)
	var back := UIKit.icon_button("back", UIManager.handle_back, I18n.t("Voltar"))
	back.name = "Voltar"
	row.add_child(back)
	var words := I18n.t("Oficina")
	if _editing:
		words = _title
	elif not _home() and not _wide():
		words = Workshop.many(_kind)
	var t := PosterLabel.make(words, px, UIColors.D_TEXT, 92.0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	_head = row
	return row


func _sync_rail() -> void:
	if _strip_box != null:
		UIKit.clear(_strip_box)
		var items := _rail_items()
		if items.size() > 1:
			sections(items, _group, _turn_to, _strip_box)
		return
	var now := _here()
	var here := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for i in _rail.size():
		_rail[i].chosen = _rail_keys[i] == now
		_rail[i].tape = Color("#2B2B2D") if here is OptionRow and _desk() else UIColors.L_RED
		_rail[i].queue_redraw()


func _sync_scenes() -> void:
	UIKit.clear(_scene_box)
	if is_instance_valid(_full_b):
		_full_b.visible = Workshop.whole_game(_kind)
	if not is_instance_valid(_stage) or _stage.scenes().size() < 2:
		return
	var seg := UIKit.segment(_stage.scenes().map(func(it: Array) -> Array: return [it[0], DesignSpec.word(it[1])]), _stage.scene, func(key: String): _stage.show_scene(key))
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.fit_row(seg.get_child(0) as BoxContainer, 15)
	_scene_box.add_child(seg)


# --- Palco -------------------------------------------------------------------------------------

## O palco entra dois quadros depois da tela, para ela aparecer na hora, e espera a mão parar na coluna dos
## tipos: passar por cinco deles não monta cinco cenas.
func _process(delta: float) -> void:
	_wait += delta
	if _wait < (0.05 if _stage_kind == "" else 0.3) or UIManager.current() != self:
		return
	if not _home() and (_stage_kind != _kind or not is_instance_valid(_stage)):
		_set_stage()
	elif not _minis.is_empty() and not _editing:
		_fill_minis()
	else:
		set_process(false)


func _set_stage() -> void:
	var next := StudioStage.make(_kind)
	if is_instance_valid(_stage) and _stage.get_script() == next.get_script():
		next.free()
	else:
		_drop_stage()
		_stage = next
		if params.get("fighter") is Fighter:
			_stage.cast(params.get("world"), params.fighter)
		if _stage is StudioLeague and params.has("house"):
			_stage.house = params.house
			_stage.fict = params.fict
		if _stage is StudioBody:
			(_stage as StudioBody).moved.connect(_drag_layer)
		_seat()
	_stage_kind = _kind
	_try(_shown_data())
	_stage.turn_to(_group)
	_sync_scenes()
	_hold_layer()


func _seat() -> void:
	_stage.torn = _photo.torn
	_holder.add_child(_stage)
	_holder.move_child(_stage, 1)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _drop_stage() -> void:
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	_stage_kind = ""


func _try(data: Dictionary) -> void:
	if _kind == "logo":
		LogoDesign.now = data
	if is_instance_valid(_stage) and _stage_kind == _kind:
		_stage.wear(_kind, data)


func _shown_data() -> Dictionary:
	if _editing:
		return _start if _comparing else _draft
	return _picked().get("dados", {})


## A linha escolhida na lista; {} quando não há nenhuma.
func _picked() -> Dictionary:
	return _guest if not _guest.is_empty() and _pick == _guest.id else Workshop.find(_kind, _pick)


# --- Entrada, no celular em pé -----------------------------------------------------------------

func _cover(c: VBoxContainer) -> void:
	var items := KINDS.map(func(k: String) -> Array: return [k, Workshop.KINDS[k][1]]) + [["mods", "Mods"]]
	var room := UILayout.viewport.y * 0.8 - 130.0
	var px := clampi(floori(room / (items.size() * (PosterLabel.CAP + 0.36))), 40, 78)
	for it: Array in items:
		var b := PosterButton.make(I18n.t(it[1]), px, _enter.bind(String(it[0])))
		b.name = "Tipo" + String(it[0]).capitalize()
		c.add_child(b)


# --- Lista -------------------------------------------------------------------------------------

func _library() -> OptionList:
	var list := OptionList.new()
	_minis = []
	if not _borrowing:
		list.add(OptionRow.go(I18n.t("Criar do zero"), func(): _open_editor({"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": {}}))).name = "Criar"
	list.add(OptionRow.go(I18n.t("Abrir código ou arquivo"), func(): Sheets.bring(self, _kind, _landed))).name = "Abrir"
	if Workshop.WORN.has(_kind) and GameManager.world != null:
		list.add(OptionRow.go(I18n.t("Copiar de um atleta"), func():
			var own: Fighter = params.get("fighter")
			WhoSheet.choose(_kind, _only_sex(), _copy_from, own.id if own != null else -1))).name = "Copiar"
	if _kind == "competicao":
		list.add(OptionRow.go(I18n.t("Copiar de uma liga"), WhoSheet.choose_league.bind(_copy_league))).name = "Copiar"
	var used := Workshop.current(_kind)
	var ready := Workshop.presets(_kind)
	if Workshop.whole_game(_kind):
		ready.push_front({"id": "", "nome": I18n.t("Padrão do jogo"), "autor": "", "origem": "jogo", "pacote": ""})
	for part: Array in [["De uma liga" if _kind == "competicao" else "De um atleta", [_guest] if not _guest.is_empty() else []], ["Minhas", Workshop.mine(_kind)], ["De pacotes", Workshop.packed(_kind)], ["Prontas", ready]]:
		var rows: Array = (part[1] as Array).filter(_fits)
		if rows.is_empty():
			continue
		list.head(I18n.t(part[0]))
		for row: Dictionary in rows:
			_row(list, row, used)
	return list


## Rosto de mulher não entra em homem: trazendo para um editor aberto, a lista só tem os que servem.
func _only_sex() -> String:
	return String(_draft.sexo) if _borrowing and _kind in ["rosto", "corpo"] else ""


func _fits(row: Dictionary) -> bool:
	return _only_sex() == "" or String(DesignSpec.full(Workshop.fields(_kind), row.dados).sexo) == _only_sex()


## O que é da pessoa e não vem com a criação trazida.
func _his() -> Dictionary:
	if _kind != "competicao":
		return {}
	# Um estilo pronto não traz nome nem cidades: o que ele não define fica como estava.
	var theirs: Dictionary = _picked().get("dados", {})
	var out := {}
	for k: String in _draft:
		if not theirs.has(k):
			out[k] = _draft[k]
	return out


func _copy_from(f: Fighter, w: GameWorld) -> void:
	_show_guest("atleta:%d" % f.id, f.display_name(), Workshop.taken_from(_kind, f, w))


func _copy_league(title: String, data: Dictionary) -> void:
	_show_guest("liga:" + title, title, data)


func _show_guest(id: String, title: String, data: Dictionary) -> void:
	_guest = {"id": id, "nome": title, "autor": "", "origem": "atleta", "pacote": "", "dados": data}
	_pick = _guest.id
	scroll().scroll_vertical = 0
	refresh()
	_try(_shown_data())


## As miniaturas entram depois da tela, algumas por quadro.
var _minis: Array = []


func _fill_minis() -> void:
	var start := Time.get_ticks_usec()
	while not _minis.is_empty() and Time.get_ticks_usec() - start < 7000:
		var it: Array = _minis.pop_front()
		if not is_instance_valid(it[0]):
			continue
		if _kind == "rosto":
			(it[0] as LibraryRow).face(Portraits.spec_of(GameWorld.new(), FaceDesign.model(it[1].dados)))
		else:
			(it[0] as LibraryRow).thumb = Workshop.thumb(_kind, it[1].get("dados", {}))


func _row(list: OptionList, row: Dictionary, used: String) -> void:
	var id := String(row.id)
	var r := LibraryRow.make(row, I18n.t("Em uso") if Workshop.whole_game(_kind) and id == used else "", _tap.bind(id))
	r.name = "Criacao" + id.replace(":", "_").replace("/", "_")
	if Workshop.has_thumb(_kind) or _kind == "rosto":
		_minis.append([r, row])
	r.selected.connect(func(_r: OptionRow): _choose(id))
	list.add(r)
	if id == _pick:
		r.chosen = true
		list.current = r


## Escolher experimenta na hora.
func _choose(id: String) -> void:
	if id == _pick:
		return
	_pick = id
	_try(_shown_data())
	_sync_bar()


var _tapped := ""


## Tocar de novo na escolhida faz o que o botão principal faz.
func _tap(id: String) -> void:
	if _tapped == id:
		_main_action()
	_tapped = id


func _main_action() -> void:
	if Workshop.whole_game(_kind):
		if Workshop.current(_kind) != _pick:
			Workshop.use(_kind, _pick)
			Sfx.play("select", -6.0)
			refresh()
	elif _borrowing:
		_bring_in("")
	else:
		WhoSheet.open(_kind, _picked())


## A criação escolhida entra no editor: toda ela, ou só os campos de um grupo.
func _bring_in(group: String) -> void:
	_remember("")
	var whole := DesignSpec.full(Workshop.fields(_kind), _picked().get("dados", {}))
	whole.merge(_his(), true)
	if group == "":
		_draft = whole
	else:
		for f: Dictionary in Workshop.fields(_kind):
			if f.grupo == group:
				_draft[f.k] = whole[f.k]
		Workshop.settle(_kind, _draft)
		_group = group
	_resume()


func _bring_part() -> void:
	var theirs := DesignSpec.groups(Workshop.fields(_kind), DesignSpec.full(Workshop.fields(_kind), _picked().get("dados", {})))
	PickSheet.open("Trazer só", DesignSpec.groups(Workshop.fields(_kind), _draft).filter(func(g: String) -> bool: return g in theirs).map(func(g: String) -> Array: return [g, DesignSpec.word(g)]), "", _bring_in)


## De volta ao editor depois de olhar a lista da Oficina.
func _resume() -> void:
	_borrowing = false
	_guest = {}
	_pick = _own_pick
	_editing = true
	_open_field = {}
	_item = []
	scroll().scroll_vertical = 0
	refresh()
	_try(_draft)
	if is_instance_valid(_stage):
		_stage.turn_to(_group)
		_sync_scenes()
	_first_focus.call_deferred()


func _borrow() -> void:
	_borrowing = true
	_editing = false
	_tapped = ""
	_own_pick = _pick
	_pick = ""
	for row: Dictionary in Workshop.all(_kind):
		if _pick == "" and _fits(row) and row.id != _from:
			_pick = row.id
	_open_field = {}
	_item = []
	scroll().scroll_vertical = 0
	refresh()
	_try(_shown_data())
	_first_focus.call_deferred()


func _lent_more() -> void:
	var f: Fighter = params.get("fighter")
	Sheets.lent(_kind, _title, DesignSpec.trim(Workshop.fields(_kind), _draft), f != null or params.has("plain"), _borrow, func():
		_remember("")
		_draft = DesignSpec.full(Workshop.fields(_kind), _plain())
		_show_draft())


## O que o jogo daria ao atleta sem nada do jogador por cima.
func _plain() -> Dictionary:
	var f: Fighter = params.get("fighter")
	if f == null:
		return params.get("plain", {})
	var bare := Workshop.double_of(f)
	Workshop.put_on(_kind, bare, {})
	return DesignSpec.trim(Workshop.fields(_kind), Workshop.taken_from(_kind, bare, params.get("world")))


## Uma criação veio de fora (código ou arquivo): entra na lista, já escolhida.
func _landed(kind: String, id: String) -> void:
	# Corpo e tatuagens se escolhem no criador, em cima do atleta.
	if kind != _kind and (_borrowing or kind not in KINDS):
		UIManager.toast(I18n.t("Guardada em %s.") % Workshop.many(kind))
		return
	_kind = kind
	_pick = id
	refresh()
	_try(_shown_data())


func _sync_bar() -> void:
	UIKit.clear(_bar)
	if _home():
		return
	if _editing:
		_editor_bar()
		return
	var row := _picked()
	if _borrowing:
		if not row.is_empty():
			_button("Trazer", "PrimaryButton", _bring_in.bind(""))
			if DesignSpec.groups(Workshop.fields(_kind), _draft).size() > 1:
				_button("Só uma parte", "GhostButton", _bring_part)
		_button("Voltar", "GhostButton", _resume).name = "VoltarAoEditor"
		return
	var whole := Workshop.whole_game(_kind)
	if whole:
		var on := Workshop.current(_kind) == _pick
		var b := _button("Em uso" if on else "Usar", "PrimaryButton", _main_action)
		b.disabled = on
	elif not row.is_empty():
		_button("Usar em…", "PrimaryButton", _main_action)
	if whole or not row.is_empty():
		_button("Editar", "GhostButton", func(): _open_editor(row if not row.is_empty() else {"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": {}}))
	if not row.is_empty():
		_button("Mais", "GhostButton", func(): Sheets.more(self, _kind, row, _after_sheet))


func _button(words: String, look: String, go: Callable) -> Button:
	var b := UIKit.button(I18n.t(words), look, go)
	b.name = words.validate_node_name().replace(" ", "")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 52 if AppSettings.only_3d() else 62
	b.clip_text = true
	UIKit.fit_row(_bar, 15)
	_bar.add_child(b)
	return b


## Renomear, duplicar e apagar mudam a lista; `id` é a criação que fica escolhida.
func _after_sheet(id: String) -> void:
	_pick = id
	refresh()
	_try(_shown_data())


# --- Editor ------------------------------------------------------------------------------------

func _open_editor(row: Dictionary) -> void:
	_editing = true
	_draft = DesignSpec.full(Workshop.fields(_kind), row.dados)
	_start = _draft.duplicate(true)
	_past = []
	_open_field = {}
	_item = []
	_from = String(row.id) if row.origem == "meu" else ""
	_title = String(row.nome) if _from != "" else Workshop.free_name(_kind, String(row.nome))
	_guest = {}
	_group = ""
	_shape_now()
	if is_inside_tree():
		scroll().scroll_vertical = 0
		refresh()
		_try(_draft)
		if is_instance_valid(_stage):
			_stage.turn_to(_group)
			_sync_scenes()
		_first_focus.call_deferred()


func _close_editor() -> void:
	_editing = false
	_open_field = {}
	_item = []
	scroll().scroll_vertical = 0
	refresh()
	_try(_shown_data())
	if is_instance_valid(_stage):
		_stage.turn_to("")
		_sync_scenes()
	_first_focus.call_deferred()


func _fields_page() -> OptionList:
	# Num atleta, o que é dele (homem ou mulher) não está em jogo.
	var held: bool = params.get("fighter") != null or params.has("sexo")
	return _wire(SpecList.make(Workshop.fields(_kind).filter(func(f: Dictionary) -> bool: return not held or not f.has("solto")), _group, _draft))


func _wire(list: SpecList) -> SpecList:
	list.changed.connect(_change)
	list.opened.connect(_open_page)
	list.entered.connect(func(f: Dictionary, i: int): _enter_item(f, i))
	list.adding.connect(func(f: Dictionary):
		if (_draft[f.k] as Array).size() >= int(f.max):
			UIManager.toast(I18n.t("Cabem até %d. Apague uma para criar outra.") % int(f.max))
			return
		if (f.novos as Array).size() == 1:
			_add_item(f, f.novos[0][0])
		else:
			_go_to(f))
	return list


## O que as linhas mudam agora: a ficha ou a peça aberta.
func _target() -> Dictionary:
	return _draft if _item.is_empty() else (_draft[_item[0].k] as Array)[_item[1]]


func _target_fields() -> Array:
	return Workshop.fields(_kind) if _item.is_empty() else (_item[0].ficha as Callable).call(_target())


func _remember(key: String) -> void:
	var now := Time.get_ticks_msec()
	# A mesma régua arrastada conta como uma mudança só.
	if key == "" or key != _last_key or now - _last_ms > 700 or _past.is_empty():
		_past.append(_draft.duplicate(true))
		if _past.size() > 60:
			_past.pop_front()
	_last_key = key
	_last_ms = now


func _change(k: String, v: Variant) -> void:
	_remember("%s/%s" % [_item[1] if not _item.is_empty() else "", k])
	var t := _target()
	t[k] = v
	if _item.is_empty():
		Workshop.settle(_kind, _draft, k)
	_try(_draft)
	if _item.is_empty() and _open_field.is_empty() and _regrouped():
		# Trocou o jeito da criação: entram ou saem grupos inteiros.
		refresh()
		if _desk() and _list is SpecList and (_list as SpecList).row_of(k) != null:
			(_list as SpecList).row_of(k).grab_focus()
	elif _list is SpecList:
		(_list as SpecList).show_data(t)
	if is_instance_valid(_stage) and not _item.is_empty() and k in ["x", "perna"] and _stage is StudioBody:
		(_stage as StudioBody).face_layer(t)
	_show_field(k)
	_sync_undo()


## Os grupos da ficha já não são os que estão na tela.
func _regrouped() -> bool:
	return _shape_now() != _shape


## O palco repete o que está sendo mexido: o golpe, a combinação, o gesto.
func _show_field(k: String) -> void:
	if is_instance_valid(_stage) and _stage_kind == _kind:
		var was := _stage.scene
		_stage.point(k, _item[1] if not _item.is_empty() else -1)
		if _stage.scene != was:
			_sync_scenes()


func _undo() -> void:
	if _past.is_empty():
		return
	_draft = _past.pop_back()
	_last_key = ""
	_show_draft()


func _shuffle() -> void:
	_remember("")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if _item.is_empty():
		_draft = Workshop.shuffle(_kind, _group, rng, _draft)
	else:
		var i: int = _item[1]
		(_draft[_item[0].k] as Array)[i] = DesignSpec.random(_target_fields(), rng, _target(), ["x", "y", "perna", "txt", "img", "alfa", "giro", "larg", "oculta", "arco", "inclina", "espaco"])
	_show_draft()


func _show_draft() -> void:
	_try(_draft)
	# A volta pode ter levado embora a peça que estava aberta, ou trazido outra para o lugar dela.
	if not _item.is_empty() and (_item[1] >= (_draft[_item[0].k] as Array).size() or _target().get("tipo") != _item[2]):
		_item = []
		_open_field = {}
	if _list is SpecList and not (_list as SpecList).holds_items() and not _regrouped():
		(_list as SpecList).show_data(_target())
	else:
		refresh()
	_sync_undo()


func _sync_undo() -> void:
	var b := _bar.get_node_or_null(^"Desfazer") as Button
	if b != null:
		b.disabled = _past.is_empty()


func _editor_bar() -> void:
	_button("Aplicar" if _lent() else "Salvar", "PrimaryButton", _save)
	_button("Desfazer", "GhostButton", _undo).disabled = _past.is_empty()
	# No celular deitado a coluna é estreita: o sorteio vira só o ícone, para as palavras ficarem legíveis.
	if UILayout.is_short():
		var mix := UIKit.icon_button("swap", _shuffle, I18n.t("Sortear"))
		mix.name = "Sortear"
		_bar.add_child(mix)
	else:
		_button("Sortear", "GhostButton", _shuffle)
	var more := UIKit.icon_button("archive", _lent_more if _lent() else _borrow, I18n.t("Oficina") if _lent() else I18n.t("Trazer de outra criação"))
	more.name = "MaisDaOficina"
	_bar.add_child(more)


## No canto do palco: enquanto apertado, mostra como a criação estava ao abrir.
func _hold_button() -> Button:
	var b := Button.new()
	b.name = "Comparar"
	b.theme_type_variation = "ChipButton"
	b.text = I18n.t("Antes").to_upper()
	b.tooltip_text = I18n.t("Segure para ver como estava")
	b.accessibility_name = b.tooltip_text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, UIKit.segment_height())
	b.button_down.connect(_compare.bind(true))
	b.button_up.connect(_compare.bind(false))
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -16
	b.offset_top = 16
	return b


## O palco na tela toda, sem nada por cima: é assim que a imagem, a câmera e a transmissão vão aparecer na luta. Um
## toque em qualquer lugar volta.
var _full := false
var _full_from: Control
var _full_b: Button
var _head: BoxContainer


func _full_button() -> Button:
	var b := UIKit.icon_button("tela_cheia", func(): _spread(not _full), I18n.t("Ver na tela toda"))
	b.name = "TelaToda"
	b.visible = Workshop.whole_game(_kind)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.offset_right = -16 - (104 if _editing else 0)
	b.offset_top = 16
	return b


## O quadro do palco solta do lugar dele e cobre a tela, sem montar a luta de novo.
func _spread(on: bool) -> void:
	if on == _full or not is_instance_valid(_holder):
		return
	_full = on
	if on:
		_full_from = get_viewport().gui_get_focus_owner()
	for part in _frame.get_children():
		if part != _holder:
			(part as Control).visible = not on
	for part: Node in _holder.get_children():
		if part is Button or part == _scene_box:
			(part as Control).visible = not on
	_holder.top_level = on
	_photo.torn = Vector4.ZERO if on else (Vector4(42, 0, 0, 0) if _wide() else Vector4(0, 0, 0, 30))
	if is_instance_valid(_stage):
		_stage.torn = _photo.torn
	if on:
		_holder.position = Vector2.ZERO
		_holder.size = get_viewport_rect().size
		var leave := Button.new()
		leave.name = "SairDaTelaToda"
		leave.flat = true
		leave.tooltip_text = I18n.t("Voltar")
		for look: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			leave.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		leave.pressed.connect(_spread.bind(false))
		_holder.add_child(leave)
		leave.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		leave.grab_focus()
		UIManager.toast(I18n.t("Toque na tela para voltar") if not _desk() else I18n.t("Clique ou aperte Voltar para sair"))
	else:
		var leave := _holder.get_node_or_null(^"SairDaTelaToda")
		if leave != null:
			_holder.remove_child(leave)
			leave.queue_free()
		(_holder.get_parent() as Container).queue_sort()
		_sync_scenes()
		if is_instance_valid(_full_from) and _full_from.is_visible_in_tree():
			_full_from.grab_focus()


func _compare(on: bool) -> void:
	_comparing = on
	_try(_shown_data())


func _dirty() -> bool:
	return DesignSpec.trim(Workshop.fields(_kind), _draft) != DesignSpec.trim(Workshop.fields(_kind), _start)


func _save() -> void:
	if _lent():
		var data := DesignSpec.trim(Workshop.fields(_kind), _draft)
		params.accept.call({} if (params.has("fighter") or params.has("plain")) and data == _plain() else data)
		Sfx.play("select", -6.0)
		_leave()
		return
	if _from != "":
		_store(_title)
	else:
		Sheets.name_it(_title, I18n.t("Salvar"), _store)


func _store(words: String) -> void:
	var id := Workshop.put(_kind, words, _draft, _from)
	if id == "":
		UIManager.toast(I18n.t("Não foi possível salvar. Confira o nome e o espaço do aparelho."), UIColors.RED)
		return
	_pick = id
	if Workshop.whole_game(_kind):
		Workshop.use(_kind, id)
	Sfx.play("select", -6.0)
	UIManager.toast(I18n.t("%s salva e em uso." if Workshop.whole_game(_kind) else "%s salva.") % words, UIColors.GREEN)
	_close_editor()


# --- Campo aberto numa página ------------------------------------------------------------------

func _open_page(f: Dictionary) -> void:
	match String(f.tipo):
		"texto":
			Sheets.write(f, String(_target()[f.k]), func(words: String):
				_change(f.k, words)
				_show_draft())
			return
		"imagem":
			_bring_image(f.k)
			return
		"pronto":
			_make_inside(f)
			return
		"musica":
			SongPicker.ask(_target()[f.k], func(song: Array):
				_change(f.k, song)
				_show_draft())
			return
	_go_to(f)
	_show_field(f.k)


## A criação que mora dentro desta (o logo da liga) abre no editor dela, por cima deste. Já tendo uma, dá para tirar.
func _make_inside(f: Dictionary) -> void:
	var was: Dictionary = _target()[f.k]
	var done := func(data: Dictionary) -> void:
		_change(f.k, data)
		_show_draft()
	var go := func() -> void:
		var casa := LeagueSheet.who(LeagueSheet.rehearse(_draft, String(params.get("house", "")), bool(params.get("fict", true))).sheet)
		var start: Dictionary = was if not was.is_empty() else LogoDesign.suggest(casa, 1, 0)[0]
		UIManager.push("workshop", {"kind": f.criar, "data": start, "casa": casa, "title": casa.nome, "accept": done})
	if was.is_empty():
		go.call()
		return
	PickSheet.open(f.nome, [["editar", I18n.t("Editar")], ["tirar", I18n.t("Tirar")]], "", func(key: String): go.call() if key == "editar" else done.call({}))


func _go_to(f: Dictionary) -> void:
	_open_field = f
	scroll().scroll_vertical = 0
	refresh()
	_first_focus.call_deferred()


func _page_head(words: String, tools: Array = []) -> HBoxContainer:
	var head := UIKit.hbox(4)
	head.add_child(UIKit.icon_button("back", UIManager.handle_back, I18n.t("Voltar")))
	var name_ := UIKit.label(words, "H2")
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.add_child(name_)
	for it: Array in tools:
		var b := UIKit.icon_button(it[0], it[2], I18n.t(it[1]))
		b.name = String(it[1]).validate_node_name().replace(" ", "")
		b.custom_minimum_size = Vector2(42 if AppSettings.only_3d() else 52, 56)
		b.disabled = it.size() > 3 and bool(it[3])
		head.add_child(b)
	return head


func _field_page(c: VBoxContainer) -> void:
	var f := _open_field
	var k := String(f.k)
	c.add_child(_page_head(I18n.t("Criar") + ": " + DesignSpec.word(f.nome).to_lower() if f.tipo == "itens" else DesignSpec.word(f.nome)))
	c.add_child(UIKit.gap(8))
	match String(f.tipo):
		"cor":
			c.add_child(TintPad.make(_target()[k], _used_colors(), _column, func(hex: String): _change(k, hex)))
		"lista" when f.has("retrato"):
			var w: GameWorld = params.get("world") if params.get("world") is GameWorld else GameWorld.new()
			c.add_child(PortraitPad.on_face(f, _draft[k], _column, Portraits.spec_of(w, StudioFace.faced(params.get("fighter"), _draft)), func(v: Variant): _change(k, v)))
		"lista" when f.has("corte"):
			c.add_child(CutPad.cuts(f, int(_draft[k]), _draft.sexo == "f", _column, func(v: int) -> Dictionary: return _spec_with(k, v), func(v: Variant): _change(k, v)))
		"lista", "itens" when f.has("tinta"):
			c.add_child(_ink_pad(f))
		"lista":
			c.add_child(TilePad.make(f, _target()[k], _column, func(v: Variant): _change(k, v)))
		"gente":
			c.add_child(PersonPad.make(f, _draft[k], _draft.sexo == "f", _column, func(id: int): _change(k, id)))
		"itens":
			_list = OptionList.new()
			for op: Array in f.novos:
				_list.add(OptionRow.go(I18n.t(String(op[1])), _add_item.bind(f, op[0]))).name = "Novo" + String(op[1]).validate_node_name().replace(" ", "")
			c.add_child(_list)
		_:
			_list = _several(f)
			c.add_child(_list)


## O retrato do rosto da ficha com o campo `k` valendo `v`.
func _spec_with(k: String, v: Variant) -> Dictionary:
	var d := _draft.duplicate(true)
	d[k] = v
	Workshop.settle(_kind, d, k)
	return Portraits.spec_of(params.get("world") if params.get("world") is GameWorld else GameWorld.new(), _wearing(d), AppSettings.portrait_style)


func _wearing(d: Dictionary) -> Fighter:
	return StudioFace.faced(params.get("fighter"), d)


func _ink_pad(_f: Dictionary) -> Control:
	return null


## As cores que a criação já usa, para repetir uma delas num toque.
func _used_colors() -> Array:
	var used := []
	for g: Dictionary in Workshop.fields(_kind):
		if g.tipo == "cor" and DesignSpec.visible(g, _draft) and not _draft[g.k] in used:
			used.append(_draft[g.k])
		elif g.tipo == "itens":
			for it: Dictionary in _draft[g.k]:
				for h: Dictionary in (g.ficha as Callable).call(it):
					if h.tipo == "cor" and not it[h.k] in used:
						used.append(it[h.k])
	return used.slice(0, 16)


func _several(f: Dictionary) -> OptionList:
	var k := String(f.k)
	var list := OptionList.new()
	for op: Array in f.ops:
		var on: bool = (_target()[k] as Array).any(func(it: Variant) -> bool: return DesignSpec.same(it, op[0]))
		var row: OptionRow
		row = OptionRow.toggle(I18n.t(String(op[1])), on, func(now: bool):
			var next := []
			for other: Array in f.ops:
				var was: bool = (_target()[k] as Array).any(func(it: Variant) -> bool: return DesignSpec.same(it, other[0]))
				if now if other[0] == op[0] else was:
					next.append(other[0])
			if next.size() < int(f.menos):
				UIManager.toast(I18n.t("Deixe pelo menos %d.") % int(f.menos))
				row.set_value(true)
				return
			_change(k, next))
		list.add(row)
	return list


func _bring_image(k: String) -> void:
	FilePick.open(self, "Escolher imagem", ["*.png,*.jpg,*.jpeg,*.webp;Imagem"], func(paths: PackedStringArray):
		var id := WorkshopImages.bring(paths[0]) if not paths.is_empty() else ""
		if id == "":
			if not paths.is_empty():
				UIManager.toast(I18n.t("Não deu para abrir esta imagem."), UIColors.RED)
			return
		_change(k, id)
		_show_draft())


# --- Peça de uma lista (a camada do calção) ------------------------------------------------------

func _enter_item(f: Dictionary, i: int) -> void:
	_item = [f, i, (_draft[f.k] as Array)[i].get("tipo")]
	scroll().scroll_vertical = 0
	refresh()
	_show_field(f.k)
	if _stage is StudioBody:
		(_stage as StudioBody).face_layer(_target())
	_first_focus.call_deferred()


func _item_page(c: VBoxContainer) -> void:
	var f: Dictionary = _item[0]
	var i: int = _item[1]
	var size_ := (_draft[f.k] as Array).size()
	c.add_child(_page_head((f.rotulo as Callable).call(_target()), [["up", "Trazer para a frente", _shift_item.bind(1), i >= size_ - 1],
		["down", "Levar para trás", _shift_item.bind(-1), i <= 0], ["plus", "Duplicar", _copy_item, size_ >= int(f.max)], ["close", "Apagar", _drop_item]]))
	c.add_child(UIKit.gap(4))
	_list = _wire(SpecList.make(_target_fields(), "", _target()))
	c.add_child(_list)


func _add_item(f: Dictionary, seed_data: Dictionary) -> void:
	_remember("")
	(_draft[f.k] as Array).append(DesignSpec.piece(f, seed_data))
	_open_field = {}
	_try(_draft)
	_enter_item(f, (_draft[f.k] as Array).size() - 1)
	if _target().get("img", "-") == "":
		_bring_image("img")


func _shift_item(by: int) -> void:
	_remember("")
	var list: Array = _draft[_item[0].k]
	var it: Dictionary = list.pop_at(_item[1])
	_item[1] += by
	list.insert(_item[1], it)
	_try(_draft)
	refresh()


func _copy_item() -> void:
	_remember("")
	var list: Array = _draft[_item[0].k]
	var it: Dictionary = list[_item[1]].duplicate(true)
	if Workshop.book(_kind).has_method(&"twin"):
		it = Workshop.book(_kind).call(&"twin", it)
	elif it.has("y"):
		it.y = clampf(float(it.y) + 8.0, 0.0, 100.0)
	list.insert(_item[1] + 1, it)
	_item[1] += 1
	_try(_draft)
	refresh()


func _drop_item() -> void:
	_remember("")
	(_draft[_item[0].k] as Array).remove_at(_item[1])
	_item = []
	_try(_draft)
	refresh()
	_first_focus.call_deferred()


## Com a camada aberta, o dedo no corpo leva o desenho.
func _hold_layer() -> void:
	if is_instance_valid(_stage) and _stage is StudioBody:
		(_stage as StudioBody).hold = not _item.is_empty() and _open_field.is_empty() and _target().has("x")


func _drag_layer(by: Vector2) -> void:
	if _item.is_empty() or not _target().has("x"):
		return
	var t := _target()
	var side := -1.0 if t.perna == "direita" else 1.0
	_remember("%d/arrastar" % _item[1])
	t.x = clampf(float(t.x) + side * by.x / 5.4 * 100.0, 0.0, 100.0)
	t.y = clampf(float(t.y) + by.y / 3.9 * 100.0, 0.0, 100.0)
	_try(_draft)
	if _list is SpecList:
		(_list as SpecList).show_data(t)
	_sync_undo()


# --- Foco, teclas e voltar ---------------------------------------------------------------------

func _desk() -> bool:
	return not DisplayServer.is_touchscreen_available() or UIManager.main.controller.active


func _enter(key: String) -> void:
	if key == "mods":
		UIManager.push("mods")
		return
	_turn_to(key)
	if _desk() and _list != null and _list.first() != null:
		_list.first().grab_focus()
		_sync_rail()


func _turn_to(key: String) -> void:
	if key == "mods":
		return
	if _editing:
		if key == _group and _open_field.is_empty() and _item.is_empty():
			return
		_group = key
		_open_field = {}
		_item = []
		if is_instance_valid(_stage):
			_stage.turn_to(key)
	else:
		if key == _kind:
			return
		if _kind != "":
			Workshop.stop_trial(_kind)
		_kind = key
		_pick = Workshop.first(key)
		_tapped = ""
	scroll().scroll_vertical = 0
	refresh()
	if not _editing:
		_try(_shown_data())


func _first_focus() -> void:
	if not is_visible_in_tree() or UIManager.has_modal() or not _desk():
		return
	if _editing and _list != null and _list.first() != null:
		_list.first().grab_focus()
		_sync_rail()
		return
	if _editing:
		# Página de uma grade: o foco vai para a opção escolhida, e não para a coluna, que a fecharia.
		for it in content().get_children():
			if it is TilePad and (it as TilePad).first() != null:
				(it as TilePad).first().grab_focus()
		return
	var i := _rail_keys.find(_kind)
	if i >= 0:
		_rail[i].grab_focus()
	elif _list != null and _list.first() != null:
		_list.first().grab_focus()


func editor_back() -> bool:
	if _full:
		_spread(false)
		return true
	if not _open_field.is_empty() or not _item.is_empty():
		if not _open_field.is_empty():
			_open_field = {}
		else:
			_item = []
		refresh()
		_first_focus.call_deferred()
		return true
	if _editing:
		if _dirty():
			UIManager.confirm(I18n.t("Sair sem salvar?"), I18n.t("O que você mudou aqui se perde."), I18n.t("Sair"), _leave, true)
		else:
			_leave()
		return true
	if _borrowing:
		_resume()
		return true
	var here := get_viewport().gui_get_focus_owner()
	if here != null and not _rail.is_empty() and _desk() and here not in _rail and _frame.is_ancestor_of(here) and here.name != "Voltar":
		_first_focus()
		_sync_rail.call_deferred()
		return true
	if not _home() and not _wide() and String(params.get("kind", "")) == "":
		Workshop.stop_trial(_kind)
		_drop_stage()
		_kind = ""
		scroll().scroll_vertical = 0
		refresh()
		return true
	return false


func _leave() -> void:
	if bool(params.get("create", false)) or _lent():
		_editing = false
		UIManager.back()
		return
	_close_editor()


func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or not event is InputEventJoypadButton:
		return
	if event.button_index == JOY_BUTTON_Y and _editing:
		_compare(event.pressed)
		get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_X when _editing:
			_undo()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var keys := _rail_items().map(func(it: Array) -> String: return it[0]).filter(func(k: String) -> bool: return k != "mods")
			if keys.size() < 2:
				return
			_turn_to(keys[posmod(keys.find(_here()) + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), keys.size())])
			_first_focus()
		_:
			return
	get_viewport().set_input_as_handled()
