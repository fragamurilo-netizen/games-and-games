extends BaseScreen
## Editar um atleta em poucos toques: a foto no cartaz, o nome embaixo dele e o resto em três abas. Cada mudança já
## vale e Desfazer volta uma por uma (`AthleteEdit`). As setas passam para o próximo da mesma lista sem sair daqui.
##
## Parâmetros: `fighter` (número do atleta), `list` (os números por onde as setas andam), `base` (o mundo do Editor do
## menu) e `tab`.

const Edit := preload("res://scripts/systems/career_edit.gd")
const Index := preload("res://scripts/systems/world_editor_index.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const TABS := [["ficha", "Ficha"], ["atributos", "Atributos"], ["visual", "Visual e luta"]]
const PHOTOS := ["*.png, *.jpg, *.jpeg, *.webp ; Imagens"]
const REFUSED := "Escolha uma imagem JPG, PNG ou WebP."
## O que a Oficina edita nele: [tipo, nome, o que tem dentro].
const PARTS := [["golpes", "Golpes"], ["movimento", "Guarda e passada"], ["noite", "Entrada e comemoração"], ["calcao", "Calção"]]

var _f: Fighter
var _edit: AthleteEdit
var _trail: Array = []
var _list: Array = []
var _tab := "ficha"
var _name: LineEdit
var _nick: LineEdit
var _head: VBoxContainer
var _poster: AthletePoster
var _rows: OptionList
var _undo: Button
## Como ele estava quando a ficha da carreira foi aberta daqui.
var _was := {}
## A última imagem escolhida, para recortar de novo a foto inteira e não o recorte.
var _image: Image
var _image_of := -1


func world() -> GameWorld:
	return params.get("base", GameManager.world)


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Editar atleta"
	show_nav = false
	show_money = false
	intro_enabled = false
	max_content_width = 1240.0
	_tab = String(p.get("tab", "ficha"))
	_list = p.get("list", [])
	_take(int(p.get("fighter", -1)))
	if _f != null and _list.is_empty():
		_list = AthleteEdit.peers(world(), _f)
	scroll().follow_focus = true


func _take(id: int) -> void:
	_f = world().fighter(id) if world() != null else null
	if _f == null:
		_edit = null
		return
	params["fighter"] = id
	_edit = AthleteEdit.of(world(), _f, _row_of(_f), _trail)
	var at := _list.find(id)
	screen_subtitle = I18n.t("%d de %d") % [at + 1, _list.size()] if at >= 0 and _list.size() > 1 else ""


## A linha dele no Editor do menu.
func _row_of(f: Fighter) -> String:
	return Index.row_for(world(), f) if params.has("base") else ""


func _enter_tree() -> void:
	if not get_window().files_dropped.is_connected(_dropped):
		get_window().files_dropped.connect(_dropped)


func _exit_tree() -> void:
	get_window().files_dropped.disconnect(_dropped)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _edit != null:
		_commit()
		_edit.flush()


func on_show() -> void:
	if _edit != null and not _was.is_empty():
		var why := _edit.carry(_was)
		_was = {}
		_built_stamp = ""
		if why != "":
			UIManager.toast(why, UIColors.RED)
	super.on_show()


func on_hide() -> void:
	super.on_hide()
	if _edit == null:
		return
	_commit()
	_edit.flush()
	var one := _edit
	var me := get_instance_id()
	(func():
		if not UIManager.stack.any(func(s: BaseScreen) -> bool: return s.get_instance_id() == me):
			one.close()).call_deferred()


# --- Tela ----------------------------------------------------------------------------------------

func refresh() -> void:
	var c := reset()
	if _f == null:
		c.add_child(UIKit.state_block("empty", "Ficha indisponível.", ""))
		return
	c.add_theme_constant_override(&"separation", UITokens.S3)
	_head = UIKit.vbox(UITokens.S2)
	_draw_head()
	var page := beside(_head, 0.7)
	_name = _field("Nome", _edit.shown(), AthleteEdit.NAME_MAX)
	_name.name = "AthleteName"
	_nick = _field("Apelido", _f.nickname, AthleteEdit.NICK_MAX)
	_nick.name = "AthleteNick"
	_name.text_submitted.connect(func(_t: String):
		if _commit():
			_nick.grab_focus())
	_nick.text_submitted.connect(func(_t: String):
		if _commit() and _list.size() > 1:
			_step(1, true))
	var names: BoxContainer = UIKit.hbox(UITokens.S3) if content_width() >= 560.0 else UIKit.vbox(UITokens.S2)
	for it: Array in [["Nome", _name], ["Apelido", _nick]]:
		var v := UIKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label(it[0], "Muted"))
		v.add_child(it[1])
		names.add_child(v)
	page.add_child(names)
	sections(TABS, _tab, func(k: String):
		_commit()
		_tab = k
		refresh(), page)
	_rows = OptionList.new()
	page.add_child(_rows)
	_fill()
	_feet()
	_mark()


func _draw_head() -> void:
	UIKit.clear(_head)
	_poster = AthletePoster.of_athlete(world(), _f)
	_poster.name = "AthleteHero"
	var tall := UILayout.viewport.y
	_poster.custom_minimum_size.y = clampf(tall - 300.0, 230.0, 760.0) if UILayout.side_by_side() else clampf(tall * 0.3, 300.0, 520.0)
	_poster.open(_pick_photo, I18n.t("Trocar foto"))
	_head.add_child(_poster)
	if _list.size() > 1:
		for side: int in [-1, 1]:
			var b := UIKit.icon_button("back" if side < 0 else "forward", _step.bind(side), I18n.t("Anterior") if side < 0 else I18n.t("Próximo"))
			b.name = "Previous" if side < 0 else "Next"
			b.custom_minimum_size = Vector2(56, 72)
			b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if side < 0 else Control.PRESET_CENTER_RIGHT)
			_poster.add_child(b)
	var tapes := HubKit.tapes([["Trocar foto", "InkButton", _pick_photo], ["Recortar", "GhostButton", _crop], ["Mais", "GhostButton", _more]])
	(tapes.get_child(0) as Button).name = "SwapPhoto"
	(tapes.get_child(0) as Button).size_flags_stretch_ratio = 1.5
	(tapes.get_child(1) as Button).disabled = not _edit.has_photo()
	_head.add_child(tapes)


func _field(hint: String, now: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = now
	e.placeholder_text = I18n.t(hint)
	e.accessibility_name = I18n.t(hint)
	e.max_length = most
	e.select_all_on_focus = true
	e.custom_minimum_size.y = 48 if AppSettings.only_3d() else 64
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.focus_exited.connect(_commit)
	return e


func _feet() -> void:
	_undo = UIKit.button("Desfazer", "GhostButton", _step_back)
	_undo.name = "Undo"
	var list: Array[Button] = [_undo, UIKit.button("Pronto", "PrimaryButton", UIManager.handle_back)]
	if _list.size() > 1:
		list.push_front(UIKit.button("Lista", "GhostButton", _open_list))
	var row := UIKit.hbox(UITokens.S2)
	for b in list:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	footer().add_child(row)


func _mark() -> void:
	_undo.disabled = _trail.is_empty()


# --- As linhas -----------------------------------------------------------------------------------

func _fill() -> void:
	for n in _rows.get_children():
		_rows.remove_child(n)
		n.queue_free()
	var now := Edit.athlete_values(world(), _f)
	match _tab:
		"atributos":
			_ruler("level", "Nível", "", Edit.draft_level(now), 1, 100, _level)
			_number("potential", now)
			for g: Array in Fighter.GROUPS:
				_rows.head(I18n.t(g[0]))
				for k: String in g[1]:
					_number(k, now)
		"visual":
			_rows.add(OptionRow.go(I18n.t("Aparência"), _looks, "", I18n.t("Rosto, cabelo, corpo e tatuagens")))
			for part: Array in PARTS:
				_rows.add(OptionRow.go(I18n.t(part[1]), _workshop.bind(part[0]), "", I18n.t("Editado") if Workshop.has_own(part[0], _f) else ""))
			if not params.has("base"):
				_rows.add(OptionRow.go(I18n.t("Carreira e contrato"), _career))
				if _edit.travels() and world() == GameManager.world:
					_rows.add(OptionRow.go(I18n.t("Levar ao meu pacote"), _to_pack))
		_:
			if _edit.travels() and _edit.row == "":
				_rows.add(OptionRow.toggle(I18n.t("Em todas as carreiras"), AppSettings.edit_everywhere, _everywhere))
			_choice("nation", now)
			_number("age", now)
			_number("height_cm", now)
			_reach(now)
			var limit := float(DataDB.division(_f.division).get("limit_kg", 0.0))
			_number("natural_kg", now, [ceilf(limit * (0.78 if _f.division == "M120" else 0.87)), floorf(limit * 1.2)])
			_choice("stance", now)
			_choice("base", now)
			_choice("base2", now)
			_number("popularity", now)
			_rows.add(OptionRow.go(I18n.t("Voltar ao original"), _ask_reset)).disabled = not _edit.touched()


const UNITS := {"age": "", "height_cm": " cm", "reach_cm": " cm", "natural_kg": " kg"}


## A envergadura anda com a altura: o jogo só aceita até 15 cm a menos e 25 a mais.
func _reach(now: Dictionary) -> void:
	_number("reach_cm", now, [int(now.height_cm) - 15, int(now.height_cm) + 25])


func _tall(v: int) -> void:
	var arms := clampi(_f.reach_cm, v - 15, v + 25)
	if _change({"height_cm": v} if arms == _f.reach_cm else {"height_cm": v, "reach_cm": arms}):
		var r := _rows.get_node("Row_reach_cm") as SlideRow
		r.field.min = v - 15
		r.field.max = v + 25
		r.set_value(arms)


func _number(k: String, now: Dictionary, band: Array = []) -> void:
	if not now.has(k):
		return
	if band.is_empty():
		band = Edit.NUMBERS.get(k, [1, 100])
	_ruler(k, String(Fighter.ATTR_NAMES.get(k, {"height_cm": "Altura", "reach_cm": "Envergadura", "natural_kg": "Peso habitual"}.get(k, Edit.LABELS.get(k, k)))),
		UNITS.get(k, ""), roundf(float(now[k])), band[0], band[1], _tall if k == "height_cm" else func(v: float): _change({k: int(v) if k != "natural_kg" else v}))


func _ruler(k: String, title: String, unit: String, v: float, low: float, high: float, act: Callable) -> void:
	var f := DesignSpec.measured(DesignSpec.num(k, title, low, high, v, "", "", 1.0), unit)
	f["toque"] = 1.0
	var r := SlideRow.make(f, v, act)
	r.name = "Row_" + k
	_rows.add(r)


func _choice(k: String, now: Dictionary) -> void:
	var r: OptionRow
	if k == "stance":
		var all := []
		for s: String in Edit.STANCES:
			all.append([s, I18n.t(Edit.STANCES[s])])
		r = OptionRow.pick(Edit.label(k), all, now[k], func(v: String): _change({k: v}))
	else:
		r = OptionRow.go(Edit.label(k), _choose.bind(k), "", Edit.display(k, now[k]))
	r.name = "Row_" + k
	_rows.add(r)


func _change(changes: Dictionary) -> bool:
	var why := _edit.set_values(changes)
	if why != "":
		UIManager.toast(why, UIColors.RED)
		_fill.call_deferred()
		return false
	_mark()
	return true


func _level(v: float) -> void:
	var now := Edit.athlete_values(world(), _f)
	var by := int(v) - Edit.draft_level(now)
	if by == 0:
		return
	Edit.shift_rating(now, "overall", by)
	var changes := {}
	for k: String in Fighter.ATTRS:
		changes[k] = now[k]
	if _change(changes):
		for k: String in Fighter.ATTRS:
			var r := _rows.get_node_or_null("Row_" + k) as SlideRow
			if r != null:
				r.set_value(roundf(float(now[k])))


## País e estilo: a lista inteira, com busca quando é comprida.
func _choose(k: String) -> void:
	var now := String(Edit.athlete_values(world(), _f)[k])
	var keys: Array = DataDB.nations_doc().nations.keys() if k == "nation" else Styles.bases().keys()
	var items: Array = []
	for it: String in keys:
		items.append([it, Edit.display(k, it)])
	items.sort_custom(func(a: Array, b: Array) -> bool: return Sections.search_key(a[1]) < Sections.search_key(b[1]))
	if k in ["base", "base2"]:
		var other := _f.base2 if k == "base" else _f.base
		items = items.filter(func(it: Array) -> bool: return it[0] != other)
	if k == "base2":
		items.push_front(["", I18n.t("Nenhuma")])
	_sheet(Edit.label(k), items, now, func(v: String):
		if _change({k: v}):
			_fill())


func _sheet(title: String, items: Array, now: String, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(title, "Title"))
	var box := UIKit.vbox(0)
	if items.size() > 12:
		var find := LineEdit.new()
		find.placeholder_text = I18n.t("Buscar")
		find.accessibility_name = I18n.t("Buscar")
		find.clear_button_enabled = true
		find.custom_minimum_size.y = 52 if AppSettings.only_3d() else 64
		find.text_changed.connect(func(t: String):
			var q := Sections.search_key(t)
			for r: Control in box.get_children():
				r.visible = q == "" or q in String(r.get_meta(&"busca")))
		# Enter fica com o primeiro que sobrou na lista.
		find.text_submitted.connect(func(_t: String):
			for r: Control in box.get_children():
				if r.visible:
					(r as Button).pressed.emit()
					return)
		v.add_child(find)
		if AppSettings.only_3d():
			find.grab_focus.call_deferred()
	v.add_child(box)
	for it: Array in items:
		var b := UIKit.button("", "InkButton" if it[0] == now else "TextButton", func():
			UIManager.close_modal()
			done.call(it[0]))
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.text = it[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 44 if AppSettings.only_3d() else 58
		b.set_meta(&"busca", Sections.search_key(it[1]))
		box.add_child(b)
	UIManager.show_modal(v, true)


# --- Nome ----------------------------------------------------------------------------------------

## O que está escrito nos dois campos passa a valer. Devolve se valeu.
func _commit() -> bool:
	if _edit == null or not is_instance_valid(_name) or _name.is_queued_for_deletion():
		return true
	if _name.text.strip_edges() == _edit.shown() and _nick.text.strip_edges() == _f.nickname:
		return true
	var why := _edit.rename(_name.text, _nick.text)
	_name.add_theme_color_override(&"font_color", UIColors.RED) if why != "" else _name.remove_theme_color_override(&"font_color")
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return false
	_name.text = _edit.shown()
	_nick.text = _f.nickname
	_poster.name_it(_f)
	_mark()
	return true


func _everywhere(on: bool) -> void:
	AppSettings.edit_everywhere = on
	AppSettings.save_settings()
	var why := _edit.share()
	if why != "":
		UIManager.toast(why, UIColors.RED)


# --- Foto ----------------------------------------------------------------------------------------

func _pick_photo() -> void:
	FilePick.open(self, "Escolher foto", PackedStringArray(PHOTOS), func(paths: PackedStringArray): _use_photo(RealPhotos.gallery_image(paths[0])))


func _use_photo(img: Image, frame := Rect2i()) -> bool:
	if img == null:
		UIManager.toast(REFUSED, UIColors.RED)
		return false
	var why := _edit.photo(img, frame)
	if why != "":
		UIManager.toast(why, UIColors.RED)
		return false
	_image = img
	_image_of = _f.id
	_seen()
	return true


func _seen() -> void:
	_draw_head()
	_mark()
	GameManager.rev += 1
	_built_stamp = _stamp()


func _crop() -> void:
	var img := _image if _image_of == _f.id else RealPhotos.gallery_image(RealPhotos.path_of(_f))
	if img == null:
		UIManager.toast("Não há foto salva para recortar.", UIColors.RED)
		return
	PhotoCrop.present(img, I18n.t("Foto de %s") % _f.short_name(), func(frame: Rect2i):
		UIManager.close_modal()
		_use_photo(img, frame), func():
		UIManager.close_modal()
		_use_photo(img))


func _more() -> void:
	var w := world()
	var opts: Array = [{"text": "Várias fotos de uma vez", "style": "GhostButton", "cb": func():
		FilePick.open(self, "Escolher fotos", PackedStringArray(PHOTOS), _many, true)}]
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) and AppSettings.only_3d():
		opts.append({"text": "Colar imagem", "style": "GhostButton", "cb": _paste})
	if RealPhotos.eligible(_f, w):
		opts.append({"text": "Baixar foto", "style": "GhostButton", "cb": func(): Portrait.request_photos(get_tree(), _f)})
		if not params.has("base"):
			opts.append({"text": "Buscar fotos online", "style": "GhostButton", "cb": func(): UIManager.push("photo_gallery", {"id": _f.id})})
	if not params.has("base"):
		if not Edition.store:
			opts.append({"text": "Retrato com Gemini", "style": "GhostButton", "cb": preload("res://scripts/ui/components/portrait_export.gd").menu.bind(w, _f)})
	if _edit.has_photo():
		opts.append({"text": "Tirar a foto", "style": "GhostButton", "cb": func():
			_edit.drop_photo()
			_image = null
			_seen()})
	opts.append({"text": "Cancelar", "style": "TextButton"})
	UIManager.dialog(I18n.t("Foto de %s") % _f.short_name(), "", opts)


func _paste() -> void:
	_use_photo(DisplayServer.clipboard_get_image() if DisplayServer.clipboard_has_image() else null)


## Arquivos soltos na janela: um vai para este atleta; vários, para quem tem o nome do arquivo.
func _dropped(files: PackedStringArray) -> void:
	if UIManager.current() != self or _f == null or UIManager.has_modal():
		return
	if files.size() == 1:
		_use_photo(RealPhotos.gallery_image(files[0]))
	else:
		_many(files)


func _many(files: PackedStringArray) -> void:
	var hits := AthleteEdit.by_file(world(), files)
	var done := 0
	for file: String in hits:
		var f: Fighter = hits[file]
		var one := _edit if f == _f else AthleteEdit.of(world(), f, _row_of(f), _trail)
		if params.has("base") and one.row == "":
			continue
		if one.photo(RealPhotos.gallery_image(file)) == "":
			done += 1
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_seen()
	if done == 0:
		UIManager.toast("Nenhum arquivo tem o nome de um atleta.", UIColors.RED)
	else:
		UIManager.toast(I18n.t("%d de %d fotos usadas.") % [done, files.size()], UIColors.GREEN)


# --- Outros editores ------------------------------------------------------------------------------

func _looks() -> void:
	var was := _edit.snap()
	var f := _f
	var one := _edit
	UIManager.push("look", {"id": f.id, "sample": Workshop.double_of(f), "desk": world(), "accept": func(made: Fighter):
		f.look = made.look.duplicate(true)
		f.look0 = made.look0.duplicate(true)
		Workshop.set_card(f, Workshop.card_of(made))
		for k: String in ["height_cm", "reach_cm", "natural_kg"]:
			f.set(k, made.get(k))
		_carry(one, was)})


func _workshop(kind: String) -> void:
	var was := _edit.snap()
	var f := _f
	var one := _edit
	UIManager.push("workshop", {"kind": kind, "fighter": f, "world": world(), "accept": func(data: Dictionary):
		Workshop.put_on(kind, f, data)
		_carry(one, was)})


func _carry(one: AthleteEdit, was: Dictionary) -> void:
	FaceDesign.reserve(world(), one.fighter)
	VisualIdentity.sync(one.fighter)
	one.carry(was)
	GameManager.rev += 1
	_built_stamp = ""


func _career() -> void:
	_was = _edit.snap()
	UIManager.push("career_editor", {"fighter": _f.id, "tab": "ficha"})


## Abre a linha dele no pacote aberto, onde "Usar o visual desta carreira" leva o rosto, o corpo e as tatuagens.
func _to_pack() -> void:
	_commit()
	var id := ModBuilder.current()
	if id == "":
		UIManager.toast("Remova um pacote antes de criar outro.", UIColors.RED)
		return
	UIManager.push("mod_editor", {"id": id, "part": "atletas", "name": _edit.key(), "fighter": _f.id})


# --- Andar e desfazer ----------------------------------------------------------------------------

func _step(by: int, typing := false) -> void:
	var at := _list.find(_f.id)
	_go(int(_list[posmod(at + by, _list.size())]), typing)


func _go(id: int, typing := false) -> void:
	if not _commit():
		return
	_edit.flush()
	var y := scroll().scroll_vertical
	_take(id)
	refresh()
	UIManager.refresh_chrome()
	if typing:
		_name.grab_focus()
	await get_tree().process_frame
	if is_inside_tree():
		scroll().scroll_vertical = y


func _open_list() -> void:
	if not _commit():
		return
	var items: Array = []
	for id: int in _list:
		var f := world().fighter(id)
		if f != null:
			items.append([str(id), f.display_name()])
	_sheet(I18n.t("Lista"), items, str(_f.id), func(id: String): _go(int(id)))


func _step_back() -> void:
	# Nome escrito e ainda não valendo: Desfazer só limpa o campo.
	if _name.text.strip_edges() != _edit.shown() or _nick.text.strip_edges() != _f.nickname:
		_name.text = _edit.shown()
		_nick.text = _f.nickname
		_name.remove_theme_color_override(&"font_color")
		return
	var who := AthleteEdit.undo(_trail)
	if who == null:
		return
	GameManager.rev += 1
	_image = null
	_take(who.fighter.id)
	refresh()
	UIManager.refresh_chrome()
	_built_stamp = _stamp()


func _ask_reset() -> void:
	UIManager.confirm(I18n.t("Voltar %s ao original?") % _f.short_name(), "Nome, foto, números e visual voltam ao que eram no jogo.", "Voltar", func():
		_edit.reset()
		_image = null
		GameManager.rev += 1
		refresh()
		_built_stamp = _stamp(), true)


func editor_back() -> bool:
	# O que ainda está sendo escrito entra antes de sair; nome recusado fica na tela para consertar.
	return not _commit()


func _unhandled_input(event: InputEvent) -> void:
	if UIManager.current() != self or _f == null or UIManager.has_modal() or not event is InputEventKey or not event.pressed:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_PAGEDOWN and _list.size() > 1:
		_step(1)
	elif key.keycode == KEY_PAGEUP and _list.size() > 1:
		_step(-1)
	elif key.is_command_or_control_pressed() and key.keycode == KEY_Z:
		_step_back()
	elif key.is_command_or_control_pressed() and key.keycode == KEY_V and DisplayServer.clipboard_has_image():
		_paste()
	else:
		return
	get_viewport().set_input_as_handled()
