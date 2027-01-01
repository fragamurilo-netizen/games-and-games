extends BaseScreen
## A Oficina: tudo o que dá para criar no jogo, num lugar só. Cada tipo tem a lista das criações (as do jogador,
## as dos pacotes e as prontas) e o editor. O palco ao lado mostra a criação da vez valendo de verdade: escolher
## na lista já experimenta. Editar uma que não é do jogador abre uma cópia.
##
## Deitado e no computador: os tipos (ou os grupos do editor) em letra de cartaz, a lista no meio e o palco à
## direita. Em pé: o palco no alto, a lista embaixo e os botões no pé.
##
## Parâmetros: `kind` abre direto num tipo; `fighter` (e `studio`, a função que recebe o resultado) edita a
## criação de um atleta; `create` entra no editor de uma criação nova.

const KINDS := ["calcao", "rosto", "golpes", "movimento", "noite", "competicao", "transmissao", "filtro", "camera"]
const ART := {"": "luta", "calcao": "boxe", "rosto": "campanha", "golpes": "luta", "movimento": "arcade", "noite": "noite",
	"competicao": "torneio", "transmissao": "noite", "filtro": "luta", "camera": "campanha"}
const Sheets := preload("res://scripts/ui/workshop/library_sheets.gd")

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
var _comparing := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	screen_title = I18n.t("Oficina")
	_kind = String(p.get("kind", ""))
	if _kind != "" and not Workshop.KINDS.has(_kind):
		_kind = ""
	if _kind != "":
		_pick = Workshop.current(_kind)
	if bool(p.get("create", false)):
		_open_editor({"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": {}})


func on_show() -> void:
	super.on_show()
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


func refresh() -> void:
	if _home() and _wide():
		# Deitado não existe a folha de entrada: a coluna dos tipos já é ela.
		_kind = KINDS[0]
		_pick = Workshop.current(_kind)
	var shape := "%s|%s|%s" % [UILayout.viewport, _editing, _home()]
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
	elif _editing:
		_list = _fields_page()
		c.add_child(_list)
	else:
		_list = _library()
		c.add_child(_list)
	if _list != null:
		_list.hinted.connect(func(words: String): _hint.text = words)
	_hint.text = ""
	_sync_rail()
	_sync_bar()
	_sync_scenes()
	_wait = 0.0
	set_process(not _home())


# --- Quadro ------------------------------------------------------------------------------------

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
	if _editing:
		_holder.add_child(_hold_button())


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
		return DesignSpec.groups(Workshop.fields(_kind)).map(func(g: String) -> Array: return [g, g])
	if params.has("fighter"):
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
	return row


func _sync_rail() -> void:
	if _strip_box != null:
		UIKit.clear(_strip_box)
		var items := _rail_items()
		if items.size() > 1:
			sections(items, _group, _turn_to, _strip_box)
		return
	var now := _group if _editing else _kind
	var here := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for i in _rail.size():
		_rail[i].chosen = _rail_keys[i] == now
		_rail[i].tape = Color("#2B2B2D") if here is OptionRow and _desk() else UIColors.L_RED
		_rail[i].queue_redraw()


func _sync_scenes() -> void:
	UIKit.clear(_scene_box)
	if not is_instance_valid(_stage) or _stage.scenes().size() < 2:
		return
	var seg := UIKit.segment(_stage.scenes(), _stage.scene, func(key: String): _stage.show_scene(key))
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scene_box.add_child(seg)


# --- Palco -------------------------------------------------------------------------------------

## O palco entra dois quadros depois da tela, para ela aparecer na hora, e espera a mão parar na coluna dos
## tipos: passar por cinco deles não monta cinco cenas.
func _process(delta: float) -> void:
	_wait += delta
	if _wait < (0.05 if _stage_kind == "" else 0.3) or UIManager.current() != self:
		return
	set_process(false)
	if _home() or _stage_kind == _kind and is_instance_valid(_stage):
		return
	var next := StudioStage.make(_kind)
	if is_instance_valid(_stage) and _stage.get_script() == next.get_script():
		next.free()
	else:
		_drop_stage()
		_stage = next
		_seat()
	_stage_kind = _kind
	_try(_shown_data())
	_stage.turn_to(_group)
	_sync_scenes()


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
	if is_instance_valid(_stage) and _stage_kind == _kind:
		_stage.wear(_kind, data)


func _shown_data() -> Dictionary:
	if _editing:
		return _start if _comparing else _draft
	return Workshop.find(_kind, _pick).get("dados", {})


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
	list.add(OptionRow.go(I18n.t("Criar do zero"), func(): _open_editor({"id": "", "nome": Workshop.one(_kind), "origem": "", "dados": {}}))).name = "Criar"
	list.add(OptionRow.go(I18n.t("Abrir código ou arquivo"), func(): Sheets.bring(self, _kind, _landed))).name = "Abrir"
	var used := Workshop.current(_kind)
	var ready := Workshop.presets(_kind)
	if Workshop.whole_game(_kind):
		ready.push_front({"id": "", "nome": I18n.t("Padrão do jogo"), "autor": "", "origem": "jogo", "pacote": ""})
	for part: Array in [["Minhas", Workshop.mine(_kind)], ["De pacotes", Workshop.packed(_kind)], ["Prontas", ready]]:
		if (part[1] as Array).is_empty():
			continue
		list.head(I18n.t(part[0]))
		for row: Dictionary in part[1]:
			_row(list, row, used)
	return list


func _row(list: OptionList, row: Dictionary, used: String) -> void:
	var id := String(row.id)
	var r := LibraryRow.make(row, I18n.t("Em uso") if Workshop.whole_game(_kind) and id == used else "", _tap.bind(id))
	r.name = "Criacao" + id.replace(":", "_").replace("/", "_")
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
	else:
		Sheets.give(self, _kind, Workshop.find(_kind, _pick), params)


## Uma criação veio de fora (código ou arquivo): entra na lista, já escolhida.
func _landed(kind: String, id: String) -> void:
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
	var row := Workshop.find(_kind, _pick)
	var whole := Workshop.whole_game(_kind)
	if whole:
		var on := Workshop.current(_kind) == _pick
		var b := _button("Em uso" if on else "Usar", "PrimaryButton", _main_action)
		b.disabled = on
	elif not row.is_empty():
		_button("Aplicar" if params.has("fighter") else "Usar em…", "PrimaryButton", _main_action)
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
	_from = String(row.id) if row.origem == "meu" else ""
	_title = String(row.nome) if _from != "" else Workshop.free_name(_kind, String(row.nome))
	var groups := DesignSpec.groups(Workshop.fields(_kind))
	_group = groups[0] if not groups.is_empty() else ""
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
	scroll().scroll_vertical = 0
	refresh()
	_try(_shown_data())
	if is_instance_valid(_stage):
		_stage.turn_to("")
		_sync_scenes()
	_first_focus.call_deferred()


func _fields_page() -> OptionList:
	var list := SpecList.make(Workshop.fields(_kind), _group, _draft)
	list.changed.connect(_change)
	list.opened.connect(_open_page)
	return list


func _change(k: String, v: Variant) -> void:
	var now := Time.get_ticks_msec()
	# A mesma régua arrastada conta como uma mudança só.
	if k != _last_key or now - _last_ms > 700 or _past.is_empty():
		_past.append(_draft.duplicate(true))
		if _past.size() > 60:
			_past.pop_front()
	_last_key = k
	_last_ms = now
	_draft[k] = v
	_try(_draft)
	_sync_undo()


func _undo() -> void:
	if _past.is_empty():
		return
	_draft = _past.pop_back()
	_last_key = ""
	_show_draft()


func _shuffle() -> void:
	_past.append(_draft.duplicate(true))
	_last_key = ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var mine := Workshop.fields(_kind).filter(func(f: Dictionary) -> bool: return f.grupo == _group)
	_draft = DesignSpec.random(mine, rng, _draft)
	_show_draft()


func _show_draft() -> void:
	_try(_draft)
	if _list is SpecList:
		(_list as SpecList).show_data(_draft)
	else:
		refresh()
	_sync_undo()


func _sync_undo() -> void:
	var b := _bar.get_node_or_null(^"Desfazer") as Button
	if b != null:
		b.disabled = _past.is_empty()


func _editor_bar() -> void:
	_button("Salvar", "PrimaryButton", _save)
	_button("Desfazer", "GhostButton", _undo).disabled = _past.is_empty()
	_button("Sortear", "GhostButton", _shuffle)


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


func _compare(on: bool) -> void:
	_comparing = on
	_try(_shown_data())


func _dirty() -> bool:
	return DesignSpec.trim(Workshop.fields(_kind), _draft) != DesignSpec.trim(Workshop.fields(_kind), _start)


func _save() -> void:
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
	if f.tipo == "texto":
		Sheets.write(f, String(_draft[f.k]), func(words: String):
			_change(f.k, words)
			_show_draft())
		return
	_open_field = f
	scroll().scroll_vertical = 0
	refresh()
	_first_focus.call_deferred()


func _field_page(c: VBoxContainer) -> void:
	var f := _open_field
	var k := String(f.k)
	var head := UIKit.hbox(8)
	head.add_child(UIKit.icon_button("back", UIManager.handle_back, I18n.t("Voltar")))
	var name_ := UIKit.label(I18n.t(f.nome), "H2")
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(name_)
	c.add_child(head)
	c.add_child(UIKit.gap(8))
	if f.tipo == "cor":
		var used := []
		for g: Dictionary in Workshop.fields(_kind):
			if g.tipo == "cor" and not _draft[g.k] in used:
				used.append(_draft[g.k])
		c.add_child(TintPad.make(_draft[k], used, _column, func(hex: String): _change(k, hex)))
		return
	var list := OptionList.new()
	for op: Array in f.ops:
		var on: bool = (_draft[k] as Array).any(func(it: Variant) -> bool: return DesignSpec.same(it, op[0]))
		var row: OptionRow
		row = OptionRow.toggle(I18n.t(String(op[1])), on, func(now: bool):
			var next := []
			for other: Array in f.ops:
				var was: bool = (_draft[k] as Array).any(func(it: Variant) -> bool: return DesignSpec.same(it, other[0]))
				if now if other[0] == op[0] else was:
					next.append(other[0])
			if next.size() < int(f.menos):
				UIManager.toast(I18n.t("Deixe pelo menos %d.") % int(f.menos))
				row.set_value(true)
				return
			_change(k, next))
		list.add(row)
	_list = list
	c.add_child(list)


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
		if key == _group:
			return
		_group = key
		_open_field = {}
		if is_instance_valid(_stage):
			_stage.turn_to(key)
	else:
		if key == _kind:
			return
		if _kind != "":
			Workshop.stop_trial(_kind)
		_kind = key
		_pick = Workshop.current(key)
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
	var i := _rail_keys.find(_kind)
	if i >= 0:
		_rail[i].grab_focus()
	elif _list != null and _list.first() != null:
		_list.first().grab_focus()


func editor_back() -> bool:
	if not _open_field.is_empty():
		_open_field = {}
		refresh()
		_first_focus.call_deferred()
		return true
	if _editing:
		if _dirty():
			UIManager.confirm(I18n.t("Sair sem salvar?"), I18n.t("O que você mudou aqui se perde."), I18n.t("Sair"), _leave, true)
		else:
			_leave()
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
	if bool(params.get("create", false)) or params.has("fighter"):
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
			_turn_to(keys[posmod(keys.find(_group if _editing else _kind) + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), keys.size())])
			_first_focus()
		_:
			return
	get_viewport().set_input_as_handled()
