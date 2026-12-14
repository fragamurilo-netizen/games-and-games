extends BaseScreen
## Uma ficha de cada vez. As abas compartilham o mesmo rascunho local, inclusive
## na prévia do escudo. Só o botão de confirmação escreve na carreira.

const Edit := preload("res://scripts/systems/career_edit.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Studio := preload("res://scripts/ui/components/logo_studio.gd")
const PAGE := 12

var _edit := {}
var _tab := "ficha"
var _group := "0"
var _scope := "fighter"
var _query := ""
var _limit := PAGE
var _index: Array = []
var _list: VBoxContainer
var _review_button: Button
var _look_button: Button
var _undo_button: Button


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Editor de carreira")
	show_nav = false
	max_content_width = 820.0
	_tab = String(p.get("tab", "ficha"))


func refresh() -> void:
	var c := reset()
	var w := world()
	if w == null:
		return
	if not params.has("fighter") and not params.has("team"):
		_home(w, c)
		return
	var kind := "fighter" if params.has("fighter") else "team"
	var id := int(params[kind])
	if _edit.is_empty():
		_edit = Edit.begin(w, kind, id)
	if _edit.is_empty():
		c.add_child(UIKit.label(I18n.t("Ficha indisponível."), "Muted"))
		return
	var tabs: Array = [["ficha", "Ficha"]]
	_look_button = null
	if kind == "fighter":
		var f := w.fighter(id)
		if f == null:
			return
		var t := w.team(f.team_id)
		c.add_child(UIKit.ink_card(func(v: VBoxContainer):
			var h := UIKit.hbox(16)
			h.add_child(FightKit.portrait(w, f, 122))
			h.add_child(_title(f.display_name(), Matchmaker.division_short(f.division) + "   ·   " + f.record_text(),
				t.name if t != null else I18n.t("Sem academia")))
			v.add_child(h)))
		tabs.append_array([["estilo", "Estilo"], ["atributos", "Atributos"]])
	else:
		var t := w.team(id)
		if t == null:
			return
		if _edit.draft.has("name"):
			tabs.append(["marca", "Escudo"])
		if _tab != "marca":
			c.add_child(_banner(t, false))
	tabs.append(["valor", "Valores"])
	c.add_child(UIKit.segment(tabs, _tab, func(k: String):
		_tab = k
		_redraw()))
	if kind == "fighter":
		_fighter_fields(w, w.fighter(id), c)
	else:
		_team_fields(w.team(id), c)
	_review_button = UIKit.button(I18n.t("Revisar alterações"), "PrimaryButton", _review)
	var actions := UIKit.hbox(12)
	_undo_button = UIKit.button(I18n.t("Desfazer"), "GhostButton", func():
		_edit.draft = _edit.original.duplicate()
		_redraw())
	actions.add_child(_undo_button)
	_review_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_review_button)
	footer().add_child(actions)
	_update()


func _redraw() -> void:
	scroll().scroll_vertical = 0
	refresh.call_deferred()


func _title(title: String, sub: String, detail: String = "") -> VBoxContainer:
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(UIKit.fit_font(UIKit.label(title, "Section"), 18))
	col.add_child(UIKit.fit_font(UIKit.label(sub, "Muted"), 18))
	if detail != "":
		col.add_child(UIKit.fit_font(UIKit.label(detail, "Muted"), 18))
	return col


func _badge(t: Team, size_px: int) -> TeamBadge:
	var badge := TeamBadge.new()
	badge.team = t
	badge.custom_minimum_size = Vector2(size_px, size_px)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return badge


func _banner(t: Team, link: bool) -> PanelContainer:
	return UIKit.ink_card(func(v: VBoxContainer):
		var h := UIKit.hbox(16)
		h.add_child(_badge(t, 116))
		h.add_child(_title(t.name, t.city + "   ·   " + t.nation, Fmt.money(t.balance)))
		if link:
			var action := UIKit.button(I18n.t("Editar"), "InkButton", func(): _open("team", t.id))
			action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(action)
		v.add_child(h))


func _home(w: GameWorld, c: VBoxContainer) -> void:
	if w.user_team() != null:
		c.add_child(_banner(w.user_team(), true))
	c.add_child(UIKit.segment([["fighter", "Atletas"], ["own", "Elenco" if w.is_president() else "Minha equipe"], ["team", "Academias"]], _scope, func(k: String):
		_scope = k
		_limit = PAGE
		_query = ""
		_redraw()))
	var query := LineEdit.new()
	query.custom_minimum_size.y = 76
	query.placeholder_text = I18n.t("Academia, sigla ou cidade" if _scope == "team" else "Nome, apelido ou academia")
	query.text = _query
	query.clear_button_enabled = true
	c.add_child(query)
	_list = UIKit.vbox(12)
	c.add_child(_list)
	var delay := Timer.new()
	delay.one_shot = true
	delay.wait_time = 0.15
	delay.timeout.connect(_results)
	query.add_child(delay)
	query.text_changed.connect(func(s: String):
		_limit = PAGE
		_query = s
		delay.start())
	_index.clear()
	if _scope == "team":
		for t: Team in w.teams.values():
			if t.kind != "organizacao":
				_index.append([t.id, Sections.search_key(" ".join([t.name, t.city, t.short, t.nation])), t.reputation + (200 if t.is_user else 0)])
	else:
		for f: Fighter in w.fighters.values():
			if _scope == "own" and (f.retired or not (Org.eligible(w, f) if w.is_president() else w.is_user_fighter(f))):
				continue
			var team := w.team(f.team_id)
			var club := team.name + " " + team.short if team != null else ""
			var key := Sections.search_key(" ".join([f.display_name(), f.nickname, club, f.nation, f.city]))
			_index.append([f.id, key, f.popularity + (200 if w.is_user_fighter(f) else 0) - (400 if f.retired else 0)])
	_index.sort_custom(func(a: Array, b: Array): return a[2] > b[2] if a[2] != b[2] else a[0] < b[0])
	_results()


func _results() -> void:
	if not is_instance_valid(_list):
		return
	var w := world()
	var key := Sections.search_key(_query.strip_edges())
	var rows := []
	var count := 0
	UIKit.clear(_list)
	for item: Array in _index:
		if key != "" and not String(item[1]).contains(key):
			continue
		count += 1
		if count > _limit:
			continue
		var id := int(item[0])
		if _scope == "team":
			var t := w.team(id)
			var h := UIKit.hbox(14)
			h.add_child(_badge(t, 80))
			h.add_child(_title(t.name, t.city + "   ·   " + t.nation))
			rows.append(UIKit.tap_row(h, _open.bind("team", id)))
		else:
			var f := w.fighter(id)
			var team := w.team(f.team_id)
			var status := I18n.t("Inativo") if f.retired else (team.short if team != null else I18n.t("Livre"))
			var sub := "   ·   ".join([Matchmaker.division_short(f.division), f.record_text(), status])
			rows.append(FightKit.fighter_row(w, f, _open.bind("fighter", id), sub))
	if rows.is_empty():
		_list.add_child(UIKit.label(I18n.t("Nenhum resultado."), "Muted"))
		return
	_list.add_child(UIKit.menu_group(rows))
	if count > _limit:
		_list.add_child(UIKit.button(I18n.t("Ver mais") + "  ·  %d / %d" % [_limit, count], "GhostButton", func():
			_limit += PAGE
			_results()))


func _open(kind: String, id: int) -> void:
	UIManager.push("career_editor", {kind: id})


func _card(c: VBoxContainer) -> VBoxContainer:
	var v := UIKit.card("Card", 14)
	c.add_child(UIKit.card_panel(v))
	return v


func _field(key: String) -> VBoxContainer:
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var text := Edit.label(key) + (" (US$)" if key in Edit.AMOUNTS else "")
	v.add_child(UIKit.fit_font(UIKit.label(text, "Muted"), 18))
	var line := LineEdit.new()
	line.name = key
	line.custom_minimum_size.y = 64
	line.select_all_on_focus = true
	line.max_length = int(Edit.TEXT.get(key, 16))
	var raw: Variant = _edit.draft[key]
	var initial: Variant = _edit.original[key]
	var source := Edit.number(initial) if initial is float else str(initial)
	line.text = Edit.number(raw) if raw is float else str(raw)
	if not Edit.TEXT.has(key):
		line.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	line.text_changed.connect(func(s: String):
		_edit.draft[key] = initial if s == source else s
		_update())
	v.add_child(line)
	return v


func _pair(c: VBoxContainer, a: String, b: String) -> void:
	var h := UIKit.hbox(14)
	h.add_child(_field(a))
	h.add_child(_field(b))
	c.add_child(h)


func _choice(key: String) -> PanelContainer:
	var h := UIKit.hbox(8)
	var l := UIKit.label(Edit.label(key), "Muted")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var v := UIKit.fit_font(UIKit.label(Edit.display(key, _edit.draft[key])), 18)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.5
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	h.add_child(UIKit.label("›", "Section"))
	return UIKit.tap_row(h, _choose.bind(key))


func _choose(key: String) -> void:
	var keys: Array = []
	match key:
		"nation": keys = DataDB.nations_doc().nations.keys()
		"base", "base2": keys = Styles.bases().keys()
		"trait_a", "trait_b": keys = Persona.TRAITS.keys()
		"stance": keys = Edit.STANCES.keys()
		"spec": keys = Facilities.SPECS.keys()
	var list := []
	for k: String in keys:
		list.append([k, Edit.display(key, k)])
	list.sort_custom(func(a: Array, b: Array): return a[1] < b[1])
	if key == "base2":
		list.push_front(["", I18n.t("Nenhuma")])
	var v := UIKit.vbox(12)
	v.add_child(UIKit.label(Edit.label(key), "Section"))
	var controls := []
	if list.size() > 10:
		var search := LineEdit.new()
		search.placeholder_text = I18n.t("Buscar")
		search.custom_minimum_size.y = 68
		search.clear_button_enabled = true
		search.text_changed.connect(func(s: String):
			var q := Sections.search_key(s)
			for pair: Array in controls:
				pair[0].visible = String(pair[1]).contains(q))
		v.add_child(search)
	for pair: Array in list:
		var k := String(pair[0])
		var b := UIKit.button(String(pair[1]), "InkButton" if k == _edit.draft[key] else "GhostButton", _select.bind(key, k))
		v.add_child(b)
		controls.append([b, Sections.search_key(String(pair[1]) + " " + k)])
	v.add_child(UIKit.button(I18n.t("Cancelar"), "TextButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _select(key: String, k: String) -> void:
	_edit.draft[key] = k
	UIManager.close_modal()
	refresh.call_deferred()


func _stat(v: VBoxContainer, key: String) -> void:
	var h := UIKit.hbox(10)
	var l := UIKit.fit_font(UIKit.label(Edit.label(key)), 17)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var slider := HSlider.new()
	slider.min_value = int(Edit.NUMBERS.get(key, [1])[0])
	slider.max_value = 100
	slider.step = 1
	slider.value = float(_edit.draft[key])
	slider.custom_minimum_size.y = 62
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_stretch_ratio = 1.15
	h.add_child(slider)
	var n := UIKit.label(str(roundi(slider.value)), "Section")
	n.custom_minimum_size.x = 58
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	slider.value_changed.connect(func(value: float):
		n.text = str(int(value))
		_edit.draft[key] = value
		_update())
	v.add_child(h)


func _fighter_fields(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var d: Dictionary = _edit.draft
	match _tab:
		"estilo":
			var rows := [_choice("base"), _choice("base2"), _choice("stance")]
			if d.has("trait_a"):
				rows.append_array([_choice("trait_a"), _choice("trait_b")])
			c.add_child(UIKit.menu_group(rows))
			var stats := _card(c)
			for key: String in ["morale", "condition", "popularity", "potential"]:
				_stat(stats, key)
		"atributos":
			c.add_child(UIKit.segment([["0", "Em pé"], ["1", "Agarrada"], ["2", "Físico e mental"]], _group, func(k: String):
				_group = k
				_redraw()))
			var stats := _card(c)
			for key: String in Fighter.GROUPS[int(_group)][1]:
				_stat(stats, key)
		"valor":
			var v := _card(c)
			v.add_child(_field("cash"))
			if d.has("cut") and d.has("fights"):
				_pair(v, "cut", "fights")
			elif d.has("cut"):
				v.add_child(_field("cut"))
			elif d.has("fights"):
				v.add_child(_field("fights"))
			for key: String in ["fee", "pay", "rate"]:
				if d.has(key):
					v.add_child(_field(key))
			if d.has("show"):
				var b := Edit.scheduled(w, f)
				if b != null:
					c.add_child(UIKit.section_header(w.event(b.event_id).name))
					_pair(_card(c), "show", "win")
		_:
			var v := _card(c)
			_pair(v, "first", "last")
			_pair(v, "nickname", "age")
			v.add_child(_field("city"))
			c.add_child(UIKit.menu_group([_choice("nation")]))
			var body := _card(c)
			_pair(body, "height_cm", "reach_cm")
			body.add_child(_field("natural_kg"))
			_look_button = UIKit.button(I18n.t("Editar aparência"), "GhostButton", func():
				_edit = {}
				UIManager.push("look", {"id": f.id}))
			c.add_child(_look_button)


func _team_fields(t: Team, c: VBoxContainer) -> void:
	var d: Dictionary = _edit.draft
	match _tab:
		"marca":
			if not d.has("name"):
				return
			var sample := Team.from_dict(t.to_dict().duplicate(true))
			for k: String in ["name", "short", "city", "nation", "logo_icon", "logo_style"]:
				sample.set(k, d[k])
			sample.color1 = Color("#" + String(d.color1))
			sample.color2 = Color("#" + String(d.color2))
			var studio := Studio.new()
			studio.configure(sample, func(team: Team):
				d.logo_style = team.logo_style
				d.logo_icon = team.logo_icon
				d.color1 = team.color1.to_html(false)
				d.color2 = team.color2.to_html(false)
				_update())
			c.add_child(studio)
		"valor":
			var v := _card(c)
			v.add_child(_field("balance"))
			if d.has("tv"):
				v.add_child(_field("tv"))
				v.add_child(_field("tv_ppv"))
		_:
			var v := _card(c)
			if d.has("name"):
				v.add_child(_field("name"))
				_pair(v, "short", "city")
			else:
				v.add_child(_field("city"))
			if d.has("arena"):
				v.add_child(_field("arena"))
			var rows := [_choice("nation")]
			if d.has("spec"):
				rows.append(_choice("spec"))
			c.add_child(UIKit.menu_group(rows))
			var stats := _card(c)
			_stat(stats, "reputation")
			if d.has("climate"):
				_stat(stats, "climate")


func _update() -> void:
	if not is_instance_valid(_review_button):
		return
	var clean: bool = _edit.draft == _edit.original
	_review_button.disabled = clean
	_undo_button.visible = not clean
	if is_instance_valid(_look_button):
		_look_button.disabled = not clean


func _review() -> void:
	if GameManager.turning:
		return
	var result := Edit.preview(world(), _edit)
	if not String(result.error).is_empty():
		UIManager.toast(result.error)
		return
	if result.changes.is_empty():
		UIManager.toast(I18n.t("Nenhuma alteração."))
		return
	var team := world().team(int(_edit.id)) if _edit.kind == "team" else null
	var v := UIKit.vbox(14)
	v.add_child(UIKit.label(I18n.t("Revisar alterações"), "Section"))
	for key: String in result.changes:
		var old := Edit.display(key, _edit.original[key], team)
		var val := Edit.display(key, result.changes[key], team)
		var row := UIKit.vbox(2)
		row.add_child(UIKit.label(Edit.label(key), "Muted"))
		row.add_child(UIKit.label(old + "   →   " + val, "", true))
		v.add_child(row)
	v.add_child(UIKit.button(I18n.t("Salvar na carreira"), "PrimaryButton", _save))
	v.add_child(UIKit.button(I18n.t("Continuar editando"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _save() -> void:
	UIManager.close_modal()
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	var result := Edit.apply(world(), _edit)
	if not String(result.error).is_empty():
		UIManager.toast(result.error)
		return
	GameManager.save_now()
	UIManager.refresh_chrome()
	if not UIManager.back():
		UIManager.goto("career_editor")
	UIManager.toast(I18n.t("Alterações salvas na carreira."))
