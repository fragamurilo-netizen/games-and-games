extends BaseScreen
## Uma ficha de cada vez. As abas compartilham o mesmo rascunho local, inclusive
## na prévia do escudo. Só o botão de confirmação escreve na carreira.

const Catalog := preload("res://scripts/generation/scout_catalog.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Studio := preload("res://scripts/ui/components/logo_studio.gd")
const PAGE := 16
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Preset := preload("res://scripts/systems/athlete_preset.gd")
const PresetSheet := preload("res://scripts/ui/components/athlete_preset_sheet.gd")
const Preview := preload("res://scripts/ui/components/editor_preview.gd")
const Look := preload("res://scripts/ui/screens/look_screen.gd")
const WorldIndex := preload("res://scripts/systems/world_editor_index.gd")
## "hub" é o menu (3.26): o lutador grande e a lista de seções, como a tela de criar lutador dos
## jogos de luta. As outras abas são as seções; o menu volta pela primeira aba.
const TABS := [["hub", "Menu"], ["ficha", "Perfil"], ["estilo", "Estilo"], ["atributos", "Atributos"], ["valor", "Valores"]]
const METRICS := ["age", "height_cm", "reach_cm", "natural_kg"]
const FORM := ["morale", "condition", "popularity", "potential"]

var _columns: BoxContainer
var _preview: Preview
var _tabs: VBoxContainer
var _visual := {}
var _initial := {}
var _metric := "height_cm"
var _stat_key := "maos"
var _form_key := "morale"
var _style_area := "base"
var _focus_after := ""
var _edit := {}
var _tab := "ficha"
var _group := "0"
var _scope := "fighter"
var _query := ""
var _limit := PAGE
var _index: Array = []
var _list: VBoxContainer
var _search: LineEdit
var _division := ""
var _first_result := -1
var _team_preview: Team
var _preview_badge: TeamBadge
var _preview_title: Label
var _preview_location: Label
var _preview_funds: Label
var _visual_previous := {}
var _draft_previous := {}
var _review_button: Button
var _undo_button: Button
## Criador de elenco da lista de atletas (3.48): destaque, vista e estado da tabela.
var _csel := -1
var _cview := "simples"
var _cstate := {}


func _desk() -> GameWorld:
	if params.has("exhibition"):
		return params.exhibition
	if params.has("base"):
		return params.base
	return params.get("studio", world())


## 3.48: editando o atleta do Mundo Real (mundo do editor), não a carreira.
func _base_mode() -> bool:
	return params.has("base")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Editor")
	show_nav = false
	max_content_width = 1480.0 if Desk.wide() else 920.0
	intro_enabled = false
	_tab = String(p.get("tab", "hub" if p.has("fighter") else "ficha"))
	if p.has("fighter"):
		screen_title = I18n.t("Criar atleta" if p.has("studio") else "Editar atleta")
		fit_content = false
		intro_enabled = false
		_columns = BoxContainer.new()
		_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_columns.add_theme_constant_override(&"separation", 0)
		var body := get_node("Body") as VBoxContainer
		body.add_child(_columns)
		body.move_child(_columns, 0)
		_preview = Preview.new()
		_columns.add_child(_preview)
		var panel := UIKit.vbox(0)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_columns.add_child(panel)
		_tabs = UIKit.vbox(0)
		panel.add_child(_tabs)
		scroll().reparent(panel, false)
		scroll().follow_focus = true
		content().add_theme_constant_override(&"separation", 14)
		resized.connect(_arrange)
		# No menu a tela toda fica escura, como o estúdio de criar lutador.
		_columns.draw.connect(func():
			if _tab == "hub":
				_columns.draw_rect(Rect2(Vector2.ZERO, _columns.size), UIColors.INK))
		_arrange()


func _arrange() -> void:
	var wide := size.x >= 1040 and size.x > size.y
	_columns.vertical = not wide
	var tall := clampf(size.y * (0.46 if _tab == "hub" else 0.33), 230, 460 if _tab == "hub" else 420)
	_preview.custom_minimum_size = Vector2(floorf(size.x * 0.47), 0) if wide else Vector2(0, tall)


func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if Desk.focus_search(_search, event):
		get_viewport().set_input_as_handled()
		return
	if _edit.is_empty():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if event.ctrl_pressed and event.keycode == KEY_S:
		_review()
	elif focus is LineEdit or focus is TextEdit or event.alt_pressed or event.meta_pressed:
		return
	elif event.ctrl_pressed and event.keycode == KEY_Z:
		_undo()
	elif not event.ctrl_pressed and _preview != null and event.keycode in [KEY_Q, KEY_E]:
		_move_tab(1 if event.keycode == KEY_E else -1)
	elif not event.ctrl_pressed and _preview != null and event.keycode == KEY_V:
		_preview.advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _move_tab(step: int) -> void:
	var choices := TABS.filter(func(pair: Array): return pair[0] != "valor" or _has_values())
	var i := choices.find_custom(func(pair: Array): return pair[0] == _tab)
	_tab = choices[posmod(i + step, choices.size())][0]
	_focus_after = "tab"
	_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _preview == null or UIManager.current() != self or UIManager.has_modal():
		return
	if not event is InputEventJoypadButton or not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var step := 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
			_move_tab(step)
		JOY_BUTTON_Y:
			_preview.advance()
		_:
			return
	get_viewport().set_input_as_handled()


func refresh() -> void:
	var c := reset()
	var w := _desk()
	if w == null:
		return
	if not params.has("fighter") and not params.has("team"):
		_home(w, c)
		return
	var kind := "fighter" if params.has("fighter") else "team"
	var id := int(params[kind])
	if _edit.is_empty():
		_edit = Edit.begin(w, kind, id)
		if not _edit.is_empty() and params.has("proposta"):
			_edit.draft.merge(params.proposta, true)
	if _edit.is_empty():
		c.add_child(UIKit.label(I18n.t("Ficha indisponível."), "Muted"))
		return
	if kind == "fighter":
		var f := w.fighter(id)
		if f == null:
			return
		if _visual.is_empty():
			_initial = {"look": f.look.duplicate(true), "look0": f.look0.duplicate(true), "oficina": Workshop.card_of(f)}
			_visual = _initial.duplicate(true)
		var sample := _sample(w, f)
		_preview.band = I18n.t("Criar lutador" if params.has("studio") else "Editar atleta")
		_preview.show_athlete(w, sample, _tab, int(_group), _stat_key, _edit.original)
		_arrange()
		_columns.queue_redraw()
		UIKit.clear(_tabs)
		if _tab == "hub":
			_hub(w, sample, c)
			_hub_footer()
			_update()
			return
		var nav := UIKit.tabs(TABS.filter(func(it: Array): return it[0] != "valor" or _has_values()), _tab, func(k: String):
			_tab = k
			_focus_after = "tab"
			_redraw())
		_tabs.add_child(nav)
		if _focus_after == "tab":
			for btn: Button in nav.get_children():
				if btn.button_pressed:
					btn.grab_focus.call_deferred()
		_fighter_fields(w, f, c)
		_focus_after = ""
	else:
		var t := w.team(id)
		if t == null:
			return
		var tabs: Array = [["ficha", "Ficha"]]
		if _edit.draft.has("name"):
			tabs.append(["marca", "Escudo"])
		var layout := Desk.split(c, 0.73) if _tab != "marca" else [c, c]
		if _tab != "marca":
			_team_preview = Team.from_dict(t.to_dict().duplicate(true))
			_team_info(layout[0], t)
		tabs.append(["valor", "Valores"])
		var form: VBoxContainer = layout[1]
		form.add_child(UIKit.segment(tabs, _tab, func(k: String):
			_tab = k
			_redraw()))
		_team_fields(t, form)
	_review_button = UIKit.button(I18n.t("Revisar alterações"), "PrimaryButton", _review)
	var actions := UIKit.hbox(12)
	_undo_button = UIKit.button(I18n.t("Desfazer"), "GhostButton", _undo)
	actions.add_child(_undo_button)
	_review_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_review_button)
	footer().add_child(actions)
	_update()


func _redraw() -> void:
	scroll().scroll_vertical = 0
	refresh.call_deferred()


## A ficha tem valores de contrato ou de bolsa para mexer (o atleta criado no estúdio não tem).
func _has_values() -> bool:
	if _base_mode() or params.has("exhibition"):
		return false
	for k: String in ["cash", "cut", "fights", "fee", "pay", "rate", "show"]:
		if (_edit.draft as Dictionary).has(k):
			return true
	return false


## O menu do lutador (3.26), no jeito da tela de criar lutador dos jogos de luta: cada seção numa
## faixa inclinada com o valor de agora ao lado; a primeira e a do visual abrem direto.
func _hub(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var d: Dictionary = _edit.draft
	var go := func(tab: String) -> Callable:
		return func():
			_tab = tab
			_focus_after = "tab"
			_redraw()
	var hair := I18n.t("Careca") if int(f.look.get("hs", 0)) == 0 and f.look.has("hs") else I18n.t("Corte e barba")
	var inks := InkStudio.clean(f.look.get("ink")).values().filter(func(pc: Dictionary): return pc.m != "none").size()
	var rows: Array = [
		["Informações básicas", "%s · %d cm" % [Matchmaker.division_short(f.division), int(d.get("height_cm", f.height_cm))], go.call("ficha")],
		["Meus modelos", I18n.t("Salvar e importar"), _presets],
		["Aparência física", "%.1f kg" % float(d.get("natural_kg", f.natural_kg)), _open_visual.bind("corpo")],
		["Rosto", I18n.t("Traços"), _open_visual.bind("rosto")],
		["Cabelo e barba", hair, _open_visual.bind("cabelo")],
		["Tatuagens e cicatrizes", (I18n.t("%d tatuagens") % inks) if inks > 0 else I18n.t("Pele limpa"), _open_visual_area.bind("corpo", "tinta")],
		["Calção e roupa", I18n.t("Da Oficina") if not ShortsDesign.of(f.look).is_empty() else I18n.t("Cores da equipe"), _open_visual.bind("calcao")],
		["Estilo de luta", Styles.describe(f), go.call("estilo")],
		["Golpes e combinações", _from_workshop("golpes"), _open_workshop.bind("golpes")],
		["Guarda e passada", _from_workshop("movimento"), _open_workshop.bind("movimento")],
		["Entrada e comemoração", _from_workshop("noite"), _open_workshop.bind("noite")],
		["Atributos", I18n.t("Nível %d") % f.level(), go.call("atributos")],
	]
	if not RealPhotos.needs_silhouette(f, w):
		const Photo := preload("res://scripts/ui/components/photo_studio_3d.gd")
		rows.insert(2, ["Estúdio 3D", I18n.t("Retrato em PNG"), Photo.open.bind(w, f)])
	if _has_values():
		rows.append(["Contrato e valores", "", go.call("valor")])
	var list := UIKit.vbox(6)
	for r: Array in rows:
		list.add_child(SlantButton.new(String(r[0]), String(r[1]), r[2]))
	if Desk.wide():
		list.add_child(Desk.line(I18n.t("Q / E   Seções      V   Vista      Ctrl + S   Revisar      Ctrl + Z   Desfazer"), 20, Desk.MUTED, false))
	var band := UIKit.ink_card(func(v: VBoxContainer): v.add_child(list), 0)
	c.add_child(band)
	if _focus_after == "tab":
		(list.get_child(0) as Control).grab_focus.call_deferred()


## "Da Oficina" quando o jogador já escreveu este pedaço do atleta; nada quando ele é o do jogo.
func _from_workshop(kind: String) -> String:
	return I18n.t("Da Oficina") if (_visual.oficina as Dictionary).has(kind) else ""


## A Oficina aberta neste atleta: o que ele já faz entra no editor e Aplicar devolve para o rascunho.
func _open_workshop(kind: String) -> void:
	var w := _desk()
	var sample := _sample(w, w.fighter(int(_edit.id)))
	_built_stamp = ""
	UIManager.push("workshop", {"kind": kind, "fighter": sample, "world": w, "accept": func(data: Dictionary):
		Workshop.put_on(kind, sample, data)
		_accept_visual(sample)})


func _presets() -> void:
	var w := _desk()
	var checked := Edit.preview(w, _edit)
	if checked.error != "":
		UIManager.toast(checked.error, UIColors.RED)
		return
	PresetSheet.new().open(w, _sample(w, w.fighter(int(_edit.id))), _use_preset)


func _use_preset(p: Dictionary, groups: Array) -> bool:
	if GameManager.turning or _visual_stale():
		return false
	var w := _desk()
	var f := w.fighter(int(_edit.id))
	if f == null:
		return false
	var next := Preset.prepare(w, _edit, _sample(w, f), p, groups)
	if next.error != "":
		UIManager.toast(next.error, UIColors.RED)
		return false
	_edit.draft = next.draft
	if next.has("visual"):
		_visual.merge(next.visual, true)
	if next.has("oficina"):
		_visual.oficina = next.oficina
	_redraw()
	return true


## Rodapé do menu: a faixa vermelha com Aceitar, Aleatório e Sair, como na tela de criar
## lutador dos jogos de luta.
func _hub_footer() -> void:
	var foot := footer()
	UIKit.clear(foot)
	var bar := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = OrgMarks.UFC_RED
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	bar.add_theme_stylebox_override(&"panel", sb)
	var h := UIKit.hbox(6)
	bar.add_child(h)
	_review_button = _bar_button("Aceitar", "check", _review)
	_undo_button = _bar_button("Desfazer", "back", _undo)
	h.add_child(_review_button)
	h.add_child(_bar_button("Aleatório", "swap", _shuffle))
	h.add_child(_undo_button)
	h.add_child(_bar_button("Sair", "close", UIManager.handle_back))
	foot.add_child(bar)


func _bar_button(label: String, icon: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = I18n.t(label).to_upper()
	b.icon = UIKit.icon(icon)
	b.add_theme_constant_override(&"icon_max_width", 20)
	b.add_theme_font_override(&"font", BrandLogo.font(860, 72))
	b.add_theme_font_size_override(&"font_size", 21)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 52
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0.0 if s == "normal" else (0.22 if s != "disabled" else 0.0))
		if s == "focus":
			st.border_color = Color.WHITE
			st.set_border_width_all(2)
		b.add_theme_stylebox_override(s, st)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override(&"font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_color_override(&"icon_disabled_color", Color(1, 1, 1, 0.45))
	b.pressed.connect(cb)
	return b


## Aleatório: sorteia um visual novo para o lutador pelo mesmo estúdio do Visual (rosto,
## cabelo, barba e corpo, na intensidade forte), sem mexer em nome, medidas nem atributos.
## Desfazer volta ao de antes; nada vai para a carreira antes de Aceitar.
var _shuffles := 0


func _shuffle() -> void:
	var w := _desk()
	var f := w.fighter(int(_edit.id))
	if f == null:
		return
	var sample := _sample(w, f)
	_shuffles += 1
	var feat := FaceGen.features(sample.face_seed, sample.eth, w.age_of(sample), RealPhotos.portrait_look(sample, w))
	var studio := preload("res://scripts/generation/look_studio.gd")
	var rows: Array = studio.proposals(sample, feat, Look.FRAMES, studio.areas(sample.is_female()), 100, 7000 + _shuffles + randi() % 997)
	var row: Dictionary = rows[randi() % rows.size()]
	var look0 := sample.look0.duplicate(true)
	if look0.is_empty():
		look0 = sample.look.duplicate(true)
		look0.o = 1
	var look := sample.look.duplicate(true)
	var delta: Dictionary = studio.values(row)
	if RealPhotos.eligible(sample, w):
		var keys: Array = look0.get("portrait_keys", [])
		keys.append_array(delta.keys())
		look0.portrait_keys = keys
	look.merge(delta, true)
	_visual.look = look
	_visual.look0 = look0
	Sfx.play("tab", -6.0)
	_redraw()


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
	scroll().follow_focus = true
	c.add_theme_constant_override(&"separation", 12)
	var cols := Desk.split(c, 1.0)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	if w.user_team() != null:
		left.add_child(_banner(w.user_team(), true))
	var quick := UIKit.hbox(8)
	var create := UIKit.button("Criar atleta", "PrimaryButton", func(): UIManager.push("scout", {"create":true}), "user")
	var lookup := UIKit.button("Pesquisar MMA", "GhostButton", func(): UIManager.push("scout"), "globe")
	for item: Button in [create, lookup]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick.add_child(item)
	right.add_child(quick)
	right.add_child(UIKit.segment([["fighter", "Atletas"], ["own", "Elenco" if w.is_president() else "Minha equipe"], ["team", "Academias"]], _scope, func(k: String):
		_scope = k
		_limit = PAGE
		_query = ""
		_division = ""
		_cstate.clear()
		_redraw()))
	var filters := UIKit.hbox(10)
	var placeholder := I18n.t("Academia, sigla ou cidade" if _scope == "team" else "Nome, apelido, academia ou país")
	_search = Desk.search(placeholder, _query, func(q: String):
		_limit = PAGE
		_query = q
		_cstate.editor_scroll = 0
		_results(), func():
		if _first_result >= 0:
			_open("team" if _scope == "team" else "fighter", _first_result))
	filters.add_child(_search)
	if _scope != "team":
		var category := OptionButton.new()
		category.add_item(I18n.t("Todas"))
		var ids := [""]
		for d: Dictionary in DataDB.divisions():
			ids.append(d.id)
			category.add_item(Matchmaker.division_short(d.id))
		category.select(maxi(ids.find(_division), 0))
		category.item_selected.connect(func(i: int):
			_division = ids[i]
			_cstate.editor_scroll = 0
			_results())
		filters.add_child(category)
	c.add_child(filters)
	_list = UIKit.vbox(10)
	c.add_child(_list)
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
			var key := Sections.search_key(" ".join([f.display_name(), f.nickname, club, f.nation, DataDB.nation_name(f.nation), f.city, f.division]))
			_index.append([f.id, key, f.popularity + (200 if w.is_user_fighter(f) else 0) - (400 if f.retired else 0)])
	_index.sort_custom(func(a: Array, b: Array): return a[2] > b[2] if a[2] != b[2] else a[0] < b[0])
	_results()


func _results() -> void:
	if not is_instance_valid(_list):
		return
	var w := _desk()
	var key := Sections.search_key(_query.strip_edges())
	_first_result = -1
	UIKit.clear(_list)
	if _scope != "team":
		_roster_table(w, key)
		return
	var words := key.split(" ", false)
	var grid := GridContainer.new()
	grid.columns = 2 if Desk.wide() else 1
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 8)
	var count := 0
	for item: Array in _index:
		if not Desk.matches(item[1], words):
			continue
		count += 1
		if count > _limit:
			continue
		var t := w.team(int(item[0]))
		if _first_result < 0:
			_first_result = t.id
		var h := UIKit.hbox(14)
		h.add_child(_badge(t, 74))
		h.add_child(_title(t.name, t.city + "   ·   " + t.nation, Fmt.money(t.balance)))
		var cell := UIKit.tap_row(h, _open.bind("team", t.id))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
	_list.add_child(UIKit.label(Fmt.plural(count, "academia", "academias"), "Small"))
	_list.add_child(grid)
	if count > _limit:
		_list.add_child(UIKit.button(I18n.t("Ver mais") + "  ·  %d / %d" % [_limit, count], "GhostButton", func():
			_limit += PAGE
			_results()))


## 3.48: os atletas no criador de elenco (destaque no alto e tabela que ordena), como no Editor
## do Mundo Real. Toque escolhe o destaque; o segundo toque abre a edição.
func _roster_table(w: GameWorld, key: String) -> void:
	var fighters: Array = []
	var words := key.split(" ", false)
	for item: Array in _index:
		if not Desk.matches(item[1], words):
			continue
		var f := w.fighter(int(item[0]))
		if f != null and (_division == "" or f.division == _division):
			fighters.append(f)
	if fighters.is_empty():
		_list.add_child(UIKit.label(I18n.t("Nenhum resultado."), "Muted"))
		return
	var pick: Fighter = null
	for f: Fighter in fighters:
		if f.id == _csel:
			pick = f
	if pick == null:
		pick = fighters[0]
		_csel = pick.id
	_first_result = pick.id
	var team := w.team(pick.team_id)
	var cap := "%s · %s · %s" % [Matchmaker.division_short(pick.division), pick.record_text(), team.short if team != null else I18n.t("Livre")]
	var pid := pick.id
	var summary := RosterCreator.hero(w, pick, cap, UIManager.push.bind("fighter", {"id": pid}), _open.bind("fighter", pid), "Editar")
	var table := RosterCreator.table(w, fighters, _cview, _cstate, _csel)
	table.row_pressed.connect(func(item: Variant):
		var f := item as Fighter
		if f.id == _csel:
			_open("fighter", f.id)
			return
		_csel = f.id
		_results())
	Desk.roster(_list, summary, table, _cview, func(k: String):
		_cview = k
		_results(), "Selecione novamente para editar. Enter abre o destaque." if Desk.wide() else "Toque novamente para editar.")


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


## Só aplica à cópia campos que pertencem ao atleta. Os valores de bolsa
## pertencem à luta e nunca podem passar por esta prévia.
func _sample(w: GameWorld, f: Fighter) -> Fighter:
	var sample := Fighter.from_dict(f.to_dict().duplicate(true))
	sample.look = _visual.look.duplicate(true)
	sample.look0 = _visual.look0.duplicate(true)
	Workshop.set_card(sample, _visual.oficina)
	var values := {}
	for k: String in Edit.SPORT + Fighter.ATTRS + ["first", "last", "nickname", "city"]:
		if _edit.draft.has(k):
			values[k] = _edit.draft[k]
	Edit._apply_athlete(w, sample, values)
	if _measures_changed():
		VisualIdentity.sync(sample)
	return sample


func _measures_changed() -> bool:
	for k: String in ["height_cm", "reach_cm", "natural_kg"]:
		if _edit.draft[k] != _edit.original[k]:
			return true
	return false


func _open_visual(tab: String) -> void:
	var f := _desk().fighter(int(_edit.id))
	var sample := _sample(_desk(), f)
	_built_stamp = ""
	UIManager.push("look", {"id": f.id, "tab": tab, "sample": sample, "accept": _accept_visual, "desk": _desk()})


func _open_visual_area(tab: String, area: String) -> void:
	var f := _desk().fighter(int(_edit.id))
	var sample := _sample(_desk(), f)
	_built_stamp = ""
	UIManager.push("look", {"id": f.id, "tab": tab, "area": area, "sample": sample, "accept": _accept_visual, "desk": _desk()})


func _accept_visual(sample: Fighter) -> void:
	_visual = {"look": sample.look.duplicate(true), "look0": sample.look0.duplicate(true), "oficina": Workshop.card_of(sample)}
	for k: String in ["height_cm", "reach_cm", "natural_kg"]:
		_edit.draft[k] = sample.get(k)


func _visual_changed() -> bool:
	if _visual.is_empty():
		return false
	return _visual != _initial


func _look_changed() -> bool:
	return not _visual.is_empty() and (_visual.look != _initial.look or _visual.look0 != _initial.look0)


func _visual_stale() -> bool:
	if not _visual_changed():
		return false
	var f := _desk().fighter(int(_edit.id))
	if f == null or _initial.look != f.look or _initial.look0 != f.look0 or _initial.oficina != Workshop.card_of(f):
		UIManager.toast(I18n.t("A carreira mudou. Abra a ficha novamente."))
		return true
	return false


func _study() -> void:
	var w := _desk()
	var f := _sample(w, w.fighter(int(_edit.id)))
	UIManager.push("scout", {"actor":f, "accept":_read_style, "studio":params.has("studio"), "desk": _desk()})


func _read_style(values: Dictionary) -> void:
	for k: String in values:
		if _edit.draft.has(k) and (k in ["stance","base","base2"] or k in Fighter.ATTRS):
			_edit.draft[k] = values[k]
	_tab = "estilo"
	_style_area = "base"
	_redraw()


func _fighter_fields(w: GameWorld, f: Fighter, c: VBoxContainer) -> void:
	var d: Dictionary = _edit.draft
	match _tab:
		"estilo":
			c.add_child(UIKit.segment([["base", "Artes"], ["personalidade", "Personalidade"], ["forma", "Momento"]], _style_area, func(k: String):
				_style_area = k
				_redraw()))
			if _style_area == "forma":
				_tuning(c, FORM, _form_key)
				if _form_key == "potential":
					_steps(c, "potential")
			elif _style_area == "personalidade":
				if d.has("trait_a"):
					_cycle(c, "trait_a", Persona.TRAITS.keys())
					_cycle(c, "trait_b", Persona.TRAITS.keys())
				else:
					c.add_child(UIKit.label(I18n.t("Atleta sem traços definidos."), "Muted"))
			else:
				c.add_child(UIKit.button("Estudar um atleta", "GhostButton", _study, "tactics"))
				_cycle(c, "base", Styles.bases().keys())
				_cycle(c, "base2", [""] + Styles.bases().keys())
				c.add_child(UIKit.segment([["orthodox", "Ortodoxa"], ["southpaw", "Canhota"], ["switch", "Alternada"]], d.stance, func(k: String):
					d.stance = k
					refresh.call_deferred()))
		"atributos":
			c.add_child(UIKit.segment([["0", "Em pé"], ["1", "Agarrada"], ["2", "Físico e mental"]], _group, func(k: String):
				_group = k
				_stat_key = Fighter.GROUPS[int(k)][1][0]
				_focus_after = _stat_key
				_redraw()))
			_steps(c, "overall")
			_steps(c, "potential")
			_tuning(c, Fighter.GROUPS[int(_group)][1], _stat_key)
			_steps(c, _stat_key)
		"valor":
			var rows := []
			for k: String in ["cash", "cut", "fights", "fee", "pay", "rate"]:
				if d.has(k):
					rows.append(UIKit.menu_row("money", Edit.label(k), Edit.display(k, d[k]), _enter.bind(k)))
			c.add_child(UIKit.menu_group(rows))
			if d.has("show"):
				var b := Edit.scheduled(w, f)
				if b != null:
					c.add_child(UIKit.section_header(w.event(b.event_id).name))
					c.add_child(UIKit.menu_group([UIKit.menu_row("card", Edit.label("show"), Edit.display("show", d.show), _enter.bind("show")),
						UIKit.menu_row("trophy", Edit.label("win"), Edit.display("win", d.win), _enter.bind("win"))]))
		_:
			var links := UIKit.hbox(8)
			for item: Array in [["rosto", "Rosto", "user"], ["corpo", "Corpo", "glove"], ["calcao", "Roupa", "shirt"]]:
				var b := UIKit.button(I18n.t(item[1]), "GhostButton", _open_visual.bind(item[0]), item[2])
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				links.add_child(b)
			c.add_child(links)
			c.add_child(UIKit.menu_group([UIKit.menu_row("card", I18n.t("Identidade"), _preview._fighter.ring_name(), _enter.bind("first")),
				UIKit.menu_row("globe", d.city, DataDB.nation_name(d.nation), _enter.bind("city"), UIKit.flag(d.nation, 45))]))
			_tuning(c, METRICS, _metric)


## Edição de um dado específico. Fechar sem confirmar mantém o rascunho anterior.
func _enter(key: String) -> void:
	var v := UIKit.vbox(12)
	var fields := [key]
	if key == "first":
		fields = ["first", "last", "nickname"]
	var boxes := {}
	for k: String in fields:
		v.add_child(UIKit.label(Edit.label(k) + (" (US$)" if k in Edit.AMOUNTS else ""), "Section"))
		var line := LineEdit.new()
		line.name = k
		line.custom_minimum_size.y = 72
		line.max_length = int(Edit.TEXT.get(k, 16))
		line.select_all_on_focus = true
		var raw: Variant = _edit.draft[k]
		line.text = Edit.number(raw) if raw is float else str(raw)
		if not Edit.TEXT.has(k):
			line.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		v.add_child(line)
		boxes[k] = line
	var submit := func(change_country: bool = false):
		var changes := {}
		for k: String in boxes:
			var text := String(boxes[k].text)
			var before: Variant = _edit.draft[k]
			if text == (Edit.number(before) if before is float else str(before)):
				continue
			var parsed: Variant = Edit._parse(k, text, null)
			if parsed == null:
				UIManager.toast(I18n.t("Confira o campo %s.") % Edit.label(k))
				return
			changes[k] = parsed
		_edit.draft.merge(changes, true)
		UIManager.close_modal()
		refresh.call_deferred()
		if change_country:
			_choose("nation")
	v.add_child(UIKit.button(I18n.t("Aplicar"), "PrimaryButton", submit))
	if key == "city":
		v.add_child(UIKit.button(I18n.t("Alterar país"), "GhostButton", submit.bind(true)))
	v.add_child(UIKit.button(I18n.t("Cancelar"), "TextButton", UIManager.close_modal))
	UIManager.show_modal(v, true)
	boxes[key].grab_focus.call_deferred()


func _cycle(c: VBoxContainer, key: String, options: Array) -> void:
	var v := _card(c)
	var at := options.find(_edit.draft[key])
	var head := UIKit.label(Edit.label(key), "Caps")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var h := UIKit.hbox(8)
	for step in [-1, 0, 1]:
		var b: Button
		if step == 0:
			b = UIKit.button(Edit.display(key, _edit.draft[key]), "InkButton", _choose.bind(key))
			b.clip_text = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override(&"font_size", 26)
		else:
			b = UIKit.icon_button("back" if step < 0 else "forward", func():
				_edit.draft[key] = options[posmod(at + step, options.size())]
				_focus_after = key + str(step)
				refresh.call_deferred())
			if _focus_after == key + str(step):
				b.grab_focus.call_deferred()
		h.add_child(b)
	v.add_child(h)


func _metric_name(key: String) -> String:
	return I18n.t({"height_cm": "Altura", "reach_cm": "Envergadura", "natural_kg": "Peso"}.get(key, Edit.label(key)))


func _value_text(key: String, val: float) -> String:
	if key in ["height_cm", "reach_cm"]:
		return "%d cm" % roundi(val)
	if key == "natural_kg":
		return Edit.number(snappedf(val, 0.01)) + " kg"
	return str(roundi(val))


func _steps(c: VBoxContainer, key: String) -> void:
	var label := I18n.t("Geral") if key == "overall" else Edit.label(key)
	var caption := UIKit.label(label, "Caps")
	if key == "overall":
		caption.name = "DraftOverall"
		caption.text = "%s · %d" % [label, Edit.draft_level(_edit.draft)]
	elif key == "potential":
		caption.text = "%s · %d" % [label, roundi(_edit.draft.potential)]
	c.add_child(caption)
	c.add_child(Desk.rating_steps(label, func(amount: int):
		Edit.shift_rating(_edit.draft, key, amount)
		refresh.call_deferred()))


func _tuning(c: VBoxContainer, keys: Array, selected: String) -> void:
	var grid := GridContainer.new()
	grid.columns = 3 if keys.size() == 6 else 4
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	c.add_child(grid)
	var labels := {}
	for key: String in keys:
		var on := key == selected
		var button := UIKit.button("", "InkButton" if on else "GhostButton", func():
			if key in METRICS:
				_metric = key
				_preview.focus_measure(key)
			elif key in FORM:
				_form_key = key
			else:
				_stat_key = key
			_focus_after = key
			refresh.call_deferred())
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 96
		button.tooltip_text = Edit.label(key)
		var col := UIKit.vbox(0)
		button.add_child(col)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 5
		col.offset_left = 7
		col.offset_right = -7
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# A chapa escolhida é preta no papel claro e branca no escuro: a letra segue o contrário dela.
		var value := UIKit.colored(_value_text(key, _edit.draft[key]), (UIColors.ON_INK if UIColors.light else UIColors.INK) if on else UIColors.TEXT, "Section")
		value.uppercase = false
		value.add_theme_font_size_override(&"font_size", 35)
		var name_label := UIKit.colored(_metric_name(key), (UIColors.ON_INK_MUTED if UIColors.light else UIColors.L_MUTED) if on else UIColors.MUTED, "Caps")
		for l: Label in [value, name_label]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(UIKit.fit_font(l, 16))
		if key not in METRICS:
			var bar := UIKit.bar(float(_edit.draft[key]), 100, (UIColors.INK_ACCENT if UIColors.light else UIColors.L_RED) if on else UIColors.DIM, 5)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(bar)
		labels[key] = value
		grid.add_child(button)
		if _focus_after == key:
			button.grab_focus.call_deferred()
	var row := UIKit.hbox(10)
	var slider := HSlider.new()
	var band: Array = Edit.NUMBERS.get(selected, [1, 100])
	slider.max_value = float(band[1])
	slider.min_value = float(band[0])
	if selected == "reach_cm":
		slider.min_value = float(_edit.draft.height_cm) - 15
		slider.max_value = float(_edit.draft.height_cm) + 25
	elif selected == "natural_kg":
		var div := _preview._fighter.division
		var limit := float(DataDB.division(div).get("limit_kg", 77.0))
		slider.min_value = ceilf(limit * (0.78 if div == "M120" else 0.87) * 100.0) / 100.0
		slider.max_value = floorf(limit * 120.0) / 100.0
	slider.step = 0.01 if selected == "natural_kg" else 1.0
	slider.value = float(_edit.draft[selected])
	slider.custom_minimum_size.y = 66
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for icon: String in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(icon, Look._grab())
	var old := float(_edit.original[selected])
	var desc := UIKit.label("", "Muted")
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var update_text := func(val: float):
		var now := _value_text(selected, val)
		var before := _value_text(selected, old)
		desc.text = _metric_name(selected) + "   " + (before + "   →   " if now != before else "") + now
	update_text.call(float(_edit.draft[selected]))
	slider.value_changed.connect(func(val: float):
		_edit.draft[selected] = int(val) if selected in ["age", "height_cm", "reach_cm"] else snappedf(val, 0.01)
		labels[selected].text = _value_text(selected, val)
		if selected == "height_cm":
			var reach := clampi(int(_edit.draft.reach_cm), int(val) - 15, int(val) + 25)
			_edit.draft.reach_cm = reach
			labels.reach_cm.text = _value_text("reach_cm", reach)
			_preview.adjust("reach_cm", reach)
		elif selected not in METRICS:
			labels[selected].get_parent().get_child(2).value = val
		_preview.adjust(selected, val)
		if selected in Fighter.ATTRS:
			var caption := c.get_node_or_null("DraftOverall") as Label
			if caption != null:
				caption.text = "%s · %d" % [I18n.t("Geral"), Edit.draft_level(_edit.draft)]
		update_text.call(val)
		_update())
	row.add_child(UIKit.icon_button("minus", func(): slider.value -= slider.step, I18n.t("Diminuir")))
	row.add_child(slider)
	row.add_child(UIKit.icon_button("plus", func(): slider.value += slider.step, I18n.t("Aumentar")))
	c.add_child(row)
	c.add_child(UIKit.fit_font(desc, 17))
	if _focus_after == selected:
		scroll().ensure_control_visible.call_deferred(row)


func _team_info(c: VBoxContainer, t: Team) -> void:
	var row := UIKit.hbox(18)
	_preview_badge = _badge(_team_preview, 124)
	row.add_child(_preview_badge)
	var text := UIKit.vbox(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_title = Desk.line(t.name, 36)
	_preview_location = Desk.line("", 22, Desk.MUTED, false)
	_preview_funds = Desk.line("", 25)
	text.add_child(_preview_title)
	text.add_child(_preview_location)
	text.add_child(_preview_funds)
	row.add_child(text)
	c.add_child(UIKit.ink_card(func(v: VBoxContainer): v.add_child(row), 16))
	if Desk.wide():
		var title := I18n.t("Organização") if t.kind == "organizacao" else I18n.t("Academia")
		c.add_child(UIKit.section_header(title))
		var info := _card(c)
		info.add_child(UIKit.kv(I18n.t("Prestígio atual"), str(roundi(t.reputation))))
		if t.kind == "organizacao":
			info.add_child(UIKit.kv(I18n.t("Arena"), t.arena))
		else:
			info.add_child(UIKit.kv(I18n.t("Atletas"), str(_desk().team_fighters(t.id).size())))
		info.add_child(UIKit.label(I18n.t("O painel acima mostra o rascunho. Ctrl + S abre a revisão antes de salvar."), "Small", true))


func _sync_team() -> void:
	if not is_instance_valid(_preview_badge) or _tab == "marca":
		return
	var d: Dictionary = _edit.draft
	for k: String in ["name", "short", "city", "nation", "logo_style", "logo_icon", "logo_art"]:
		if d.has(k):
			_team_preview.set(k, d[k])
	if d.has("color1"):
		_team_preview.color1 = Color("#" + String(d.color1))
		_team_preview.color2 = Color("#" + String(d.color2))
	_preview_badge.queue_redraw()
	_preview_title.text = _team_preview.name.to_upper()
	_preview_location.text = _team_preview.city + "   /   " + DataDB.nation_name(_team_preview.nation)
	var n: Variant = Edit._parse("balance", d.balance, _team_preview)
	_preview_funds.text = Fmt.money(n) if n != null else I18n.t("Confira o valor do caixa")


func _team_fields(t: Team, c: VBoxContainer) -> void:
	var d: Dictionary = _edit.draft
	match _tab:
		"marca":
			if not d.has("name"):
				return
			var sample := Team.from_dict(t.to_dict().duplicate(true))
			for k: String in ["name", "short", "city", "nation", "logo_icon", "logo_style", "logo_art"]:
				sample.set(k, d[k])
			sample.color1 = Color("#" + String(d.color1))
			sample.color2 = Color("#" + String(d.color2))
			var studio := Studio.new()
			studio.configure(sample, func(team: Team):
				d.logo_style = team.logo_style
				d.logo_icon = team.logo_icon
				d.logo_art = team.logo_art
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


func _count_changes() -> int:
	if _edit.is_empty():
		return 0
	var count := int(_look_changed())
	for kind: String in Workshop.CARD:
		if not _visual.is_empty() and _visual.oficina.get(kind) != _initial.oficina.get(kind):
			count += 1
	for k: String in _edit.draft:
		if typeof(_edit.original[k]) != typeof(_edit.draft[k]) or _edit.original[k] != _edit.draft[k]:
			count += 1
	return count


func _undo() -> void:
	if _edit.is_empty():
		return
	if _count_changes() > 0:
		_draft_previous = _edit.draft.duplicate()
		_visual_previous = _visual.duplicate(true)
		_edit.draft = _edit.original.duplicate()
		_visual = _initial.duplicate(true)
	elif not _draft_previous.is_empty():
		_edit.draft = _draft_previous.duplicate()
		_visual = _visual_previous.duplicate(true)
		_draft_previous.clear()
		_visual_previous.clear()
	else:
		return
	_redraw()


func editor_back() -> bool:
	if _count_changes() == 0:
		return false
	UIManager.dialog(I18n.t("Alterações pendentes"), I18n.t("Revise o rascunho antes de sair ou descarte as mudanças desta ficha."), [
		{"text": I18n.t("Revisar alterações"), "style": "PrimaryButton", "cb": _review},
		{"text": I18n.t("Continuar editando"), "style": "GhostButton"},
		{"text": I18n.t("Descartar e sair"), "style": "DangerButton", "cb": UIManager.back}])
	return true


func _update() -> void:
	if not is_instance_valid(_review_button):
		return
	_sync_team()
	var changes := _count_changes()
	var clean := changes == 0
	var redo := clean and not _draft_previous.is_empty()
	_undo_button.visible = not clean or redo
	_undo_button.text = I18n.t("Refazer" if redo else "Desfazer").to_upper()
	_review_button.text = (I18n.t("Criar atleta") if params.has("studio") else I18n.t("Revisar")).to_upper()
	if changes > 0:
		_review_button.text += "  (%d)" % changes
	_review_button.tooltip_text = I18n.t("Revisar alterações") + "  [Ctrl + S]"
	if params.has("studio"):
		clean = false
	_review_button.disabled = clean
	if _preview != null:
		if clean and not redo and _tab != "hub":
			hide_footer()
		else:
			footer()


func _review() -> void:
	if GameManager.turning or _visual_stale():
		return
	var result := Edit.preview(_desk(), _edit)
	if not String(result.error).is_empty():
		UIManager.toast(result.error)
		return
	if result.changes.is_empty() and not _visual_changed() and not params.has("studio"):
		UIManager.toast(I18n.t("Nenhuma alteração."))
		return
	var team := _desk().team(int(_edit.id)) if _edit.kind == "team" else null
	var v := UIKit.vbox(14)
	v.add_child(UIKit.label(I18n.t("Revisar alterações"), "Section"))
	if params.has("studio"):
		var draft := _sample(_desk(), _desk().fighter(int(_edit.id)))
		v.add_child(UIKit.label("%s   ·   %s   ·   %s" % [draft.display_name(), draft.division, draft.record_text()], "Body", true))
		v.add_child(UIKit.label("Entra no mercado sem contrato. Nenhum atleta será substituído.", "Muted", true))
	if _look_changed():
		var row := UIKit.hbox(10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var f := _desk().fighter(int(_edit.id))
		var after := _sample(_desk(), f)
		row.add_child(FightKit.portrait(_desk(), f, 130))
		var ref := maxi(f.height_cm, after.height_cm) + 4
		var before_body := FightKit.body(_desk(), f, 178, ref)
		var after_body := FightKit.body(_desk(), after, 178, ref)
		before_body.live = false
		after_body.live = false
		row.add_child(before_body)
		row.add_child(UIKit.label("→", "Section"))
		row.add_child(after_body)
		row.add_child(FightKit.portrait(_desk(), after, 130))
		v.add_child(UIKit.label(I18n.t("Aparência"), "Muted"))
		v.add_child(row)
	for kind: String in Workshop.CARD:
		if not _visual.is_empty() and _visual.oficina.get(kind) != _initial.oficina.get(kind):
			var line := UIKit.vbox(2)
			line.add_child(UIKit.label(Workshop.many(kind), "Muted"))
			line.add_child(UIKit.label(I18n.t("Da Oficina") if _visual.oficina.has(kind) else I18n.t("Como era no jogo"), "", true))
			v.add_child(line)
	for key: String in result.changes:
		var old := Edit.display(key, _edit.original[key], team)
		var val := Edit.display(key, result.changes[key], team)
		var row := UIKit.vbox(2)
		row.add_child(UIKit.label(Edit.label(key), "Muted"))
		row.add_child(UIKit.label(old + "   →   " + val, "", true))
		v.add_child(row)
	if params.has("exhibition"):
		v.add_child(UIKit.label(I18n.t("Vale para este cartaz. Para usar o atleta em outras lutas, salve uma cópia em Meus modelos."), "Muted", true))
		v.add_child(UIKit.button(I18n.t("Aplicar ao cartaz"), "PrimaryButton", _save))
	elif _base_mode():
		v.add_child(UIKit.label(I18n.t("Vale nas próximas carreiras deste mundo. As partidas em andamento não mudam."), "Muted", true))
		v.add_child(UIKit.button(I18n.t("Salvar alterações"), "PrimaryButton", _save))
	else:
		v.add_child(UIKit.label(I18n.t("Vale somente nesta carreira."), "Muted", true))
		v.add_child(UIKit.button(I18n.t("Salvar na carreira"), "PrimaryButton", _save))
	v.add_child(UIKit.button(I18n.t("Continuar editando"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


func _save() -> void:
	UIManager.close_modal()
	if GameManager.turning:
		UIManager.toast(I18n.t("Aguarde o fim da semana."))
		return
	if _visual_stale():
		return
	var result := Edit.preview(_desk(), _edit)
	if not String(result.error).is_empty():
		UIManager.toast(result.error)
		return
	if _base_mode():
		var row_id := String(params.get("row", ""))
		if row_id.is_empty() or row_id.begins_with(WorldIndex.MIRROR_ID) != MirrorWorld.is_mirror(_desk()) or WorldIndex.career_fighter(_desk(), {"id":row_id}) != _desk().fighter(int(_edit.id)):
			UIManager.toast(I18n.t("Abra a ficha novamente antes de salvar."), UIColors.RED)
			return
		var look := {}
		if _look_changed():
			look = {"look": _visual.look.duplicate(true), "look0": _visual.look0.duplicate(true)}
		if _visual.oficina != _initial.oficina:
			look["oficina"] = (_visual.oficina as Dictionary).duplicate(true)
		var err := WorldIndex.write_edits(row_id, result.changes, look)
		if err != OK:
			UIManager.toast(I18n.t("Não foi possível salvar as alterações."), UIColors.RED)
			return
	# Só aplicar a cópia em memória depois da gravação opcional da base.
	if not params.has("studio"):
		result = Edit.apply(_desk(), _edit)
		if not String(result.error).is_empty():
			UIManager.toast(result.error, UIColors.RED)
			return
	if _base_mode():
		var bf := _desk().fighter(int(_edit.id))
		if _visual_changed():
			bf.look = _visual.look.duplicate(true)
			bf.look0 = _visual.look0.duplicate(true)
			Workshop.set_card(bf, _visual.oficina)
		if _measures_changed() or _visual_changed():
			VisualIdentity.sync(bf)
		if _desk().has_meta(&"visual_index"):
			_desk().remove_meta(&"visual_index")
		if not UIManager.back():
			UIManager.goto("world_editor")
		UIManager.toast(I18n.t("Alterações salvas para as próximas carreiras."), UIColors.GREEN)
		return
	if params.has("studio"):
		var box := _desk()
		var original := box.fighter(int(_edit.id))
		var rookie := _sample(box, original)
		Edit._apply_athlete(box, rookie, result.changes)
		box.fighters[rookie.id] = rookie
		var error := Catalog.insert(world(), box, rookie.id)
		if not error.is_empty():
			box.fighters[original.id] = original
			UIManager.toast(error)
			return
		GameManager.save_now()
		UIManager.refresh_chrome()
		UIManager.replace("fighter", {"id":rookie.id})
		UIManager.toast("Atleta disponível no mercado.")
		return
	if not _visual.is_empty():
		var f := _desk().fighter(int(_edit.id))
		if _visual_changed():
			f.look = _visual.look.duplicate(true)
			f.look0 = _visual.look0.duplicate(true)
			Workshop.set_card(f, _visual.oficina)
		if _measures_changed():
			VisualIdentity.sync(f)
		if _desk().has_meta(&"visual_index"):
			_desk().remove_meta(&"visual_index")
	if params.has("exhibition"):
		UIManager.back()
		return
	GameManager.save_now()
	UIManager.refresh_chrome()
	if not UIManager.back():
		UIManager.goto("career_editor")
	UIManager.toast(I18n.t("Alterações salvas na carreira."))
