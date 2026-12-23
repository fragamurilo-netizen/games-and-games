extends BaseScreen
## Rankings por categoria: o campeão em destaque e a fila do primeiro ao último. Os lutadores da
## academia aparecem marcados. Aberta com `challenger`, vira a escolha de quem desafiar.

var _div := "M70"
var _sex := "m"
var _shown := 50
var _block := -1
var _wide := false
var _full_table := false
var _broadcast := true
var _radar := false
var _worldwide := false
const Watch := preload("res://scripts/systems/form_watch.gd")
var _scope := "league"
var _mode := "form"
var _ready_only := false
const Radar := preload("res://scripts/ui/components/division_radar.gd")
const Board := preload("res://scripts/ui/components/ufc_rank_board.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const OpeningRanks := preload("res://scripts/systems/opening_ranks.gd")
const RankMovement := preload("res://scripts/ui/components/ranking_movement_badge.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Rankings"
	_worldwide = bool(p.get("worldwide",false))
	_radar = bool(p.get("radar", false))
	if p.has("div"):
		_div = String(p["div"])
	elif GameManager.world != null:
		var mine := GameManager.world.user_fighters()
		if not mine.is_empty():
			_div = (mine[0] as Fighter).division
	_sex = String(DataDB.division(_div).get("sex", "m"))


func _switch_view() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _stamp() -> String:
	return super._stamp() + "|" + AppSettings.roster_view


func _set_division(code: String) -> void:
	_div = code
	_shown = 50
	_switch_view()


func _set_sex(code: String) -> void:
	if _sex == code:
		return
	_sex = code
	if _div in ["p4p", "bmf"]:
		_set_division("p4p")
		return
	for d: Dictionary in DataDB.divisions():
		if d.sex == code:
			_set_division(d.id)
			return


## A ordem de folhear: peso por peso, as categorias do sexo escolhido e, entre os homens, o BMF.
func _order() -> Array:
	var out: Array = ["p4p"]
	for d: Dictionary in DataDB.divisions():
		if d.sex == _sex:
			out.append(String(d.id))
	if _sex == "m" and not _worldwide:
		out.append("bmf")
	return out


func _name_of(id: String) -> String:
	match id:
		"p4p":
			return "Peso por peso" if _sex == "m" else "Peso por peso feminino"
		"bmf":
			return "Cinturão BMF"
	return Matchmaker.division_title(id)


## No celular, uma linha só para a categoria: setas para a vizinha e o nome, que abre todas as
## opções. Antes eram três fileiras de filtro em cima do ranking.
var _stepper: Control


func _step_bar() -> Control:
	var strip := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = UIColors.SURFACE
	plate.border_color = UIColors.L_RED
	plate.border_width_bottom = 4
	strip.add_theme_stylebox_override(&"panel", plate)
	var row := UIKit.hbox(0)
	row.add_child(_step_button("back", "Categoria anterior", -1))
	var pick := Index.action(_name_of(_div), _pick_division, false, 31)
	pick.text += "  ▾"
	pick.add_theme_font_override(&"font", Index.Art.headline())
	pick.add_theme_color_override(&"font_color", UIColors.TEXT)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		pick.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pick.name = "DivisionPicker"
	pick.accessibility_name = I18n.t("Escolher categoria")
	pick.clip_text = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.shrink_button(pick)
	row.add_child(pick)
	row.add_child(_step_button("forward", "Próxima categoria", 1))
	strip.add_child(row)
	_stepper = strip
	return strip


func _step_button(icon_name: String, title: String, dir: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.icon = UIKit.icon(icon_name)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override(&"icon_max_width", 26)
	b.custom_minimum_size = Vector2(66, 66)
	b.accessibility_name = I18n.t(title)
	b.focus_mode = Control.FOCUS_ALL
	b.disabled = not can_swipe(dir)
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		swipe(dir))
	return b


func has_swipe() -> bool:
	return is_instance_valid(_stepper)


func can_swipe(dir: int) -> bool:
	var at := _order().find(_div) + dir
	return at >= 0 and at < _order().size()


func swipe(dir: int) -> bool:
	if not can_swipe(dir):
		return false
	_set_division(String(_order()[_order().find(_div) + dir]))
	enter_from(_stepper, dir)
	return true


## Folha com tudo o que muda a lista: a liga, o sexo e a categoria. Liga e sexo já valem na
## hora, com a folha aberta; escolher a categoria fecha.
func _pick_division() -> void:
	var sheet := UIKit.vbox(UITokens.S2)
	_fill_picker(sheet)
	UIManager.show_modal(sheet, true)


func _fill_picker(sheet: VBoxContainer) -> void:
	var w := world()
	UIKit.clear(sheet)
	sheet.add_child(UIKit.section_header("Categoria"))
	sheet.add_child(UIKit.segment([["league", w.league_short()], ["world", "Mundial"]], "world" if _worldwide else "league", func(key: String):
		_switch_ranking(key)
		_fill_picker(sheet)))
	sheet.add_child(UIKit.segment([["m", "Masculino"], ["f", "Feminino"]], _sex, func(key: String):
		_set_sex(key)
		_fill_picker(sheet)))
	var items: Array = []
	for id: String in _order():
		var kg := "" if id in ["p4p", "bmf"] else Fmt.kg(float(DataDB.division(id).limit_kg))
		items.append([id, "BMF" if id == "bmf" else ("Peso por peso" if id == "p4p" else Matchmaker.division_short(id)), kg])
	sheet.add_child(PickSheet.grid(items, _div, func(id: String):
		UIManager.close_modal()
		_set_division(id), 3 if UILayout.is_landscape() else 2))
	if w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w)):
		sheet.add_child(UIKit.menu_row("users", "Elenco UFC", "Fichas de todos os lutadores", func():
			UIManager.close_modal()
			UIManager.push("ufc_roster", {"career": true, "div": "" if _div in ["bmf", "p4p"] else _div})))


## O modo de ver a lista e, no canto, como ela é feita.
func _view_bar(w: GameWorld, tv: bool, radar: bool, ids: Array) -> Control:
	var points := _div == "p4p"
	var views := []
	if tv:
		views.append(["tv", "TV"])
	views.append(["lista", "Lista"])
	if not points:
		views.append_array([["cards", "Cards"], ["radar", "Radar"]])
	var view := "radar" if radar else ("tv" if tv and _broadcast else ("lista" if points else AppSettings.roster_view))
	var bar := UIKit.hbox(UITokens.S1)
	var modes := UIKit.segment(views, view, _change_view)
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(modes)
	if not points or not ids.is_empty():
		var why := Button.new()
		why.theme_type_variation = "IconButton"
		why.text = "?"
		why.focus_mode = Control.FOCUS_ALL
		why.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		why.add_theme_font_size_override(&"font_size", 26)
		why.custom_minimum_size = Vector2(58, UIKit.segment_height())
		why.accessibility_name = I18n.t("Ver pontos" if points else "Critérios")
		why.tooltip_text = why.accessibility_name
		why.pressed.connect(func():
			Sfx.click()
			if points:
				_p4p_guide(w, ids)
			else:
				_rank_guide())
		bar.add_child(why)
	return bar


## Tela larga: tudo à vista, em duas linhas.
func _filters(c: VBoxContainer, w: GameWorld) -> void:
	var upper := UIKit.hbox(12)
	var by_sex := Index.choices([["m","Masculino"], ["f","Feminino"]], _sex, _set_sex, 24)
	upper.add_child(by_sex)
	upper.add_child(UIKit.spacer())
	if w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w)):
		var div := "" if _div in ["bmf", "p4p"] else _div
		var roster := Index.action("Elenco UFC", UIManager.push.bind("ufc_roster", {"career":true, "div":div}))
		roster.tooltip_text = I18n.t("Fichas de todos os lutadores")
		upper.add_child(roster)
	c.add_child(upper)
	var items := []
	for d: Dictionary in DataDB.divisions():
		if d.sex == _sex:
			items.append([String(d.id), String(d.name)])
	var options := [["p4p", "Peso por peso"]]
	if _sex == "m" and not _worldwide:
		options.append(["bmf", "BMF"])
	options.append_array(items)
	c.add_child(Index.choices(options, _div, _set_division, 23))


## Na tela larga a foto e a disputa ocupam a coluna da esquerda. O topo
## da classificação fica visível junto do campeão sem rolar a página.
func _columns(c: VBoxContainer) -> Array:
	if not _wide:
		return [c, c]
	var body := UIKit.hbox(36)
	var story := UIKit.vbox(10)
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.size_flags_stretch_ratio = 0.52
	var table := UIKit.vbox(0)
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(story)
	body.add_child(table)
	c.add_child(body)
	return [story, table]


func _switch_ranking(key: String) -> void:
	_worldwide = key == "world"
	_set_division("p4p" if _div == "bmf" else _div)


func _world_list(w: GameWorld, c: VBoxContainer) -> void:
	var rows := Rankings.worldwide(w,_sex,_div)
	c.add_child(UIKit.section_header("Ranking mundial"))
	var table := UIKit.vbox(2)
	c.add_child(table)
	var offset := 0
	for row: Dictionary in rows.slice(0, _shown):
		var f := w.fighter(row.id)
		offset += 1
		var detail := Watch.league(w,f)
		var record := UIKit.colored(f.record_text(),UIColors.MUTED,"Small")
		if _div == "p4p":
			detail = Matchmaker.division_short(f.division) + " · " + detail
		var rank := UIKit.colored(str(offset),UIColors.GOLD if offset == 1 else UIColors.TEXT,"H3")
		rank.custom_minimum_size.x = 46
		table.add_child(FightKit.fighter_row(w,f,UIManager.push.bind("fighter",{"id":f.id}),
			detail,UIColors.MUTED,"",record,"Campeão" if row.belt and f.sex == "m" else ("Campeã" if row.belt else ""),UIColors.GOLD,rank))
	if rows.size() > _shown:
		c.add_child(Index.action("Mostrar mais", func():
			_shown += 50
			refresh()))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if params.get("spotlight",false):
		screen_title = I18n.t("Destaques")
		screen_subtitle = w.league_name()
		UIManager.refresh_chrome()
		preload("res://scripts/ui/components/spotlight.gd").build(w,reset(),self)
		return
	var challenger := w.fighter(int(params.get("challenger", -1)))
	if challenger != null and _div in ["p4p", "bmf"]:
		_div = challenger.division
	screen_subtitle = ("Escolha quem %s vai desafiar" % challenger.short_name()) if challenger != null else ("Mundial" if _worldwide else w.league_name())
	UIManager.refresh_chrome()
	var c := reset()
	_wide = content_width() >= 900
	_full_table = UILayout.viewport.x >= 1340 and content_width() >= 1000
	c.add_theme_constant_override(&"separation", 4)
	var ufc := w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w))
	var tv := challenger == null and ufc and _div != "bmf" and Promotions.has_division(w, _div)
	var regular := challenger == null and _div not in ["bmf", "p4p"]
	var radar := regular and _radar
	var side := tv and not _worldwide and not radar and _broadcast and content_width() >= 1280
	var panels := _columns(c) if side else [c,c]
	var filters: VBoxContainer = panels[0]
	# No celular e na coluna estreita do PC, uma linha para a categoria e uma para o modo de ver.
	# Com o celular deitado as duas dividem a mesma linha: a altura é o que falta.
	var short := UILayout.is_short() and not side
	var slim := challenger == null and (side or short or content_width() < 990)
	_stepper = null
	if slim:
		c.add_theme_constant_override(&"separation", UITokens.S1)
		if short:
			var pair := UIKit.hbox(UITokens.S2)
			pair.add_child(_step_bar())
			_stepper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			filters.add_child(pair)
			filters = VBoxContainer.new()
			filters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			filters.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			filters.visible = not _worldwide and _div != "bmf"
			pair.add_child(filters)
			_stepper = pair
		else:
			filters.add_child(_step_bar())
		if _worldwide:
			_world_list(w, c)
			return
	elif challenger == null:
		filters.add_child(Index.choices([["league",w.league_short()],["world","Mundial"]],
			"world" if _worldwide else "league", _switch_ranking, 23))
		_filters(filters, w)
		if _worldwide:
			_world_list(w,c)
			return
	if not slim:
		filters.add_child(Index.rule())
	var points := _div == "p4p"
	var ids: Array = Rankings.p4p(w, _sex) if points else (OpeningRanks.ids(w, _div) if tv else [])
	if slim and _div != "bmf":
		filters.add_child(_view_bar(w, tv, radar, ids))
	if short:
		filters = c
	if tv:
		if not slim:
			var views := [["tv", "TV"], ["lista", "Lista"]]
			if not points:
				views.append_array([["cards", "Cards"], ["radar", "Radar"]])
			var view := "radar" if radar else ("tv" if _broadcast else ("lista" if points else AppSettings.roster_view))
			var options := Index.choices(views, view, _change_view, 20)
			if not points:
				options.add_child(Index.action("Critérios", _rank_guide, false, 20))
			elif _broadcast and not ids.is_empty():
				options.add_child(Index.action("Ver pontos", _p4p_guide.bind(w, ids), false, 20))
			filters.add_child(options)
		if not radar and _broadcast and (not points or not ids.is_empty()):
			var holder := w.fighter(int(w.champions.get(_div, -1)))
			var board := Board.new()
			panels[1].add_child(board.setup(w, _div, holder, ids, content_width(), _from_board.bind(w)))
			if not points:
				if holder == null:
					filters.add_child(UIKit.label(Org.vacancy_text(w, _div), "Small", true))
				filters.add_child(DivisionDesk.title_race(w, _div))
			elif not w.site.get("p4p0", {}).get(_sex, []).is_empty():
				filters.add_child(UIKit.label(I18n.t("As setas comparam com a edição mensal anterior."), "Small", true))
			TutorialKit.tip(self, "rankings")
			return
	elif regular and not slim:
		filters.add_child(Index.choices([["rank", "Ranking"], ["radar", "Radar"]], "radar" if radar else "rank", _change_view))
	if radar:
		Radar.build(self, c, w, _div, _scope, _set_scope, content_width() >= 1340, _mode, _ready_only)
		return
	var columns := _columns(c)
	var story: VBoxContainer = columns[0]
	var table: VBoxContainer = columns[1]
	if _div == "p4p":
		_p4p(story, table, w)
		return
	if _div == "bmf":
		_bmf(story, table, w)
		return
	var limit := float(DataDB.division(_div).get("limit_kg", 0.0))
	var roster_on := Promotions.ready(w)
	# As posições em outro peso só fazem parte da publicação de abertura.
	var lst: Array = OpeningRanks.ids(w, _div) if challenger == null else w.rankings.get(_div, [])
	var in_league := Promotions.roster(w, _div).size() if roster_on else Rankings.lgc_size(_div)
	var metric := Promotions.top_short()
	var no_belt := roster_on and not Promotions.has_division(w, _div)
	if w.plays_ufc() and not Promotions.expanded(w):
		in_league = Org.roster(w, _div).filter(func(f: Fighter) -> bool: return not Rival.signed(f) and not Leagues.signed(f)).size()
		metric = I18n.t("Elegíveis")
	var champ := w.fighter(int(w.champions.get(_div, -1)))
	if no_belt:
		story.add_child(UIKit.state_block("empty", I18n.t("Sem cinturão no %s") % Promotions.top_short(),
			I18n.t("O %s encerrou esta categoria. Elas lutam em eventos regionais e podem descer de peso para entrar no %s.") % [Promotions.top_short(), Promotions.top_short()]))
	elif champ != null:
		var title := I18n.t("Campeã" if champ.is_female() else "Campeão")
		_leader(story, w, champ, title + "   /   " + Fmt.kg(limit), challenger)
	else:
		story.add_child(UIKit.state_block("empty", "Cinturão vago", Org.vacancy_text(w, _div)))
	var counts := "%d %s" % [lst.size(), I18n.t("no ranking")]
	if not no_belt:
		counts += "   ·   %s  %d" % [metric, in_league]
	if champ == null or no_belt:
		counts = Fmt.kg(limit) + "   ·   " + counts
	story.add_child(Index.line(counts, 20, UIColors.MUTED))
	if challenger == null and not no_belt:
		story.add_child(DivisionDesk.title_race(w, _div))
	if not tv and not slim:
		var controls := UIKit.hbox(12)
		var views := Index.choices([["lista", "Lista"],["cards", "Cards"]], AppSettings.roster_view, _change_view)
		controls.add_child(views)
		controls.add_child(UIKit.spacer())
		if challenger == null and not no_belt:
			controls.add_child(Index.action("Critérios", _rank_guide))
		table.add_child(controls)
	var cards := RosterKit.cards_on()
	if not cards:
		table.add_child(_rank_head())
	_block = -1
	var page := ProgressiveRoster.new()
	table.add_child(page)
	var list: Container = RosterKit.grid([]) if cards else UIKit.vbox(0)
	if cards and _wide:
		(list as GridContainer).columns = 3 if UILayout.viewport.x >= 1450 else 2
	var fill := func(rows: Container, i: int):
		var f := w.fighter(int(lst[i]))
		if f != null:
			_rank_row(rows, w, f, i, challenger, cards, roster_on)
	page.start(scroll(), list, mini(_shown, lst.size()), fill, int(get_meta(&"scroll_y", 0)))
	if _shown < lst.size():
		page.page_button(func():
			_shown += 50
			page.extend(mini(_shown, lst.size()), _shown < lst.size()))
	TutorialKit.tip(self, "rankings")


func _from_board(f: Fighter, w: GameWorld) -> void:
	_open(w, f, null)


func _set_mode(key: String) -> void:
	_mode = key
	_switch_view()


func _set_ready(key: String) -> void:
	_ready_only = key == "free"
	_switch_view()


func _set_scope(key: String) -> void:
	_scope = key
	_switch_view()


func _change_view(key: String) -> void:
	var was_radar := _radar
	_radar = key == "radar"
	if key in ["radar", "rank"]:
		_switch_view()
		return
	if key == "tv":
		_broadcast = true
		_switch_view()
		return
	var changed := was_radar or _broadcast or key != AppSettings.roster_view
	_broadcast = false
	if _div != "p4p" and key != AppSettings.roster_view:
		AppSettings.roster_view = key
		AppSettings.save_settings()
	if changed:
		_switch_view()


func _leader(c: VBoxContainer, w: GameWorld, f: Fighter, status: String, challenger: Fighter = null) -> void:
	var content := UIKit.vbox(6)
	var face := Index.face(w, f, 236 if _wide else 180, 222 if _wide else 184)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var info := UIKit.vbox(-3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var heading := UIKit.hbox(8)
	heading.add_child(Index.line(status.to_upper(), 21, UIColors.MUTED, "headline"))
	if _div == "p4p":
		heading.add_child(_p4p_delta(w, f, 0))
	heading.add_child(UIKit.colored(I18n.t("Nível"), UIColors.MUTED, "Caps"))
	heading.add_child(FightKit.level_label(f.level()))
	info.add_child(heading)
	var first := f.last if f.family_first else f.first
	var last := f.first if f.family_first else f.last
	if last.strip_edges().is_empty():
		last = first
		first = ""
	if not first.is_empty():
		info.add_child(Index.line(first.to_upper(), 33, UIColors.TEXT, "headline", 21))
	info.add_child(Index.line(last.to_upper(), 60, UIColors.TEXT, "poster", 24))
	var facts := UIKit.hbox(10)
	var flag := UIKit.flag(f.nation, 32)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	facts.add_child(flag)
	var record := f.record_text()
	if _div in ["p4p", "bmf"]:
		record += "  ·  " + Matchmaker.division_short(f.division)
	else:
		record += "  ·  " + Fmt.plural(f.title_defenses, "defesa", "defesas")
	facts.add_child(Index.line(record, 23, UIColors.TEXT, "number", 17))
	info.add_child(UIKit.margin(facts, 0, 7, 0, 0))
	if _wide:
		content.add_child(face)
		content.add_child(info)
	else:
		var lead := UIKit.hbox(12)
		lead.add_child(info)
		lead.add_child(face)
		content.add_child(lead)
	var club := w.team(f.team_id)
	var team_name := club.name if club != null else I18n.t("Sem equipe")
	var profile := UIKit.hbox(12)
	profile.add_child(_form(w, f))
	profile.add_child(Index.line("%s  ·  %s" % [team_name, Styles.describe(f)], 20, UIColors.MUTED))
	content.add_child(profile)
	var row := Index.link(UIKit.margin(content, 0, 8, 0, 6), _open.bind(w, f, challenger), f.display_name())
	row.name = "ChampionBand"
	row.set_meta(&"champion_id", f.id)
	c.add_child(row)


func _rank_row(rows: Container, w: GameWorld, f: Fighter, i: int, challenger: Fighter, cards: bool, roster_on: bool) -> void:
	var mine := w.is_user_fighter(f)
	var other := I18n.t("Também no %s") % Matchmaker.division_short(f.division) if _div != f.division else ""
	if cards:
		var stack := UIKit.vbox(4)
		stack.add_child(RosterKit.fighter_card(w, f, _open.bind(w, f, challenger), "#%d" % (i + 1),
			I18n.t("Sua equipe") if mine else other, UIColors.ACCENT))
		stack.add_child(_move_label(w, f))
		rows.add_child(stack)
		return
	if roster_on:
		var inside := 1 if Promotions.on_roster(w, f) else 0
		if inside != _block:
			if _block >= 0 or inside == 0:
				var heading := ("Elenco do %s" if inside == 1 else "Fora do %s") % Promotions.top_short()
				rows.add_child(UIKit.margin(Index.line(heading.to_upper(), 24, UIColors.MUTED, "headline"), 0, 16, 0, 10))
			_block = inside
	var team := w.team(f.team_id)
	var club := (team.name if _full_table else team.short) if team != null else I18n.t("sem equipe")
	if i < Rankings.RANKED and f.bout_id < 0 and not w.is_interim(f):
		var idle := Rankings._idle(w, f)
		if idle > Rankings.IDLE_SLIDE:
			club = I18n.t("%d sem. sem lutar") % idle
	var detail := other if not other.is_empty() else club
	var ink := UIColors.MUTED
	if mine:
		detail = I18n.t("Sua equipe") + " · " + detail
		ink = UIColors.ACCENT
	elif challenger != null and Matchmaker.challenge_block_reason(w, challenger, f) == "":
		detail = I18n.t("Pode desafiar") + " · " + detail
		ink = UIColors.GREEN
	elif w.is_interim(f):
		detail = I18n.t("Interina" if f.is_female() else "Interino") + " · " + detail
	_standing(rows, w, f, i, detail, ink, _move_label(w, f), challenger)


func _form(w: GameWorld, f: Fighter) -> HBoxContainer:
	var form := UIKit.hbox(5)
	form.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	form.alignment = BoxContainer.ALIGNMENT_CENTER
	for mark in AthleteKit.recent_results(w, f):
		var letter := UIKit.colored(mark, UIColors.result_color(mark), "Caps")
		letter.add_theme_font_size_override(&"font_size", 20 if _full_table else 18)
		form.add_child(letter)
	return form


func _standing(rows: Container, w: GameWorld, f: Fighter, index: int, detail: String, ink: Color,
		delta: Control, challenger: Fighter = null) -> void:
	var h := UIKit.hbox(10)
	var n := _rank_number(index + 1, w.is_user_fighter(f))
	h.add_child(n)
	h.add_child(Index.face(w, f, 82, 88, false, false))
	var info := UIKit.vbox(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_row := UIKit.hbox(8)
	var flag := UIKit.flag(f.nation, 26)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(flag)
	name_row.add_child(Index.line(f.display_name().strip_edges().to_upper(), 27, UIColors.TEXT, "headline", 18))
	info.add_child(name_row)
	info.add_child(Index.line(detail if _full_table else f.record_text() + "  ·  " + detail, 21, ink))
	var form := _form(w, f)
	var detail_line := UIKit.hbox(8)
	if not _full_table:
		detail_line.add_child(form)
	detail_line.add_child(Index.line(Styles.describe(f), 18, UIColors.MUTED))
	info.add_child(detail_line)
	h.add_child(info)
	if _full_table:
		var record := Index.line(f.record_text(), 23, UIColors.TEXT, "number", 17)
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		record.custom_minimum_size.x = 112
		record.size_flags_horizontal = Control.SIZE_FILL
		h.add_child(record)
		form.custom_minimum_size.x = 108
		h.add_child(form)
	var movement := CenterContainer.new()
	movement.custom_minimum_size.x = 62
	movement.add_child(delta)
	h.add_child(movement)
	var level := FightKit.level_label(f.level())
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level.custom_minimum_size.x = 56
	h.add_child(level)
	rows.add_child(Index.link(UIKit.margin(h, 0, 8, 0, 8), _open.bind(w, f, challenger), "%d · %s" % [index + 1, f.display_name()]))


func _p4p_delta(w: GameWorld, f: Fighter, index: int) -> Label:
	var move := Combate.p4p_move(w, _sex == "f", f, index)
	var text := I18n.t("Novo") if move == 99 else ("▲%d" % move if move > 0 else ("▼%d" % -move if move < 0 else "–"))
	var color := UIColors.ACCENT if move == 99 else (UIColors.GREEN if move > 0 else (UIColors.RED if move < 0 else UIColors.MUTED))
	return UIKit.colored(text, color, "Caps")


func _p4p(story: VBoxContainer, table: VBoxContainer, w: GameWorld) -> void:
	var lst := Rankings.p4p(w, _sex)
	if lst.is_empty():
		table.add_child(UIKit.state_block("empty", "Lista vazia", "Ninguém com cartel para entrar no peso por peso ainda."))
		return
	var first := w.fighter(int(lst[0]))
	if first != null:
		_leader(story, w, first, "#1   /   " + I18n.t("Peso por peso"))
	var summary := UIKit.hbox(12)
	summary.add_child(Index.line(I18n.t("Top %d do %s") % [lst.size(), Promotions.top_short()], 28, UIColors.TEXT, "headline"))
	summary.add_child(Index.action("Ver pontos", _p4p_guide.bind(w, lst)))
	table.add_child(summary)
	var has_history: bool = not w.site.get("p4p0", {}).get(_sex, []).is_empty()
	if has_history:
		story.add_child(UIKit.label(I18n.t("As setas comparam com a edição mensal anterior."), "Small", true))
	table.add_child(_rank_head())
	var rows := UIKit.vbox(0)
	table.add_child(rows)
	for i in range(1, lst.size()):
		var f := w.fighter(int(lst[i]))
		if f == null:
			continue
		var div := String(Rankings.p4p_details(w, f).get("div", f.division))
		var title := Matchmaker.division_short(div)
		var belts := w.champions.values().count(f.id)
		if belts > 1:
			title = I18n.t("Dois cinturões")
		elif belts > 0:
			title = "%s · %s" % [I18n.t("Campeã" if f.is_female() else "Campeão"), title]
		elif w.rank_of(f) > 0:
			title = "#%d %s" % [w.rank_of(f), title]
		_standing(rows, w, f, i, title, UIColors.MUTED, _p4p_delta(w, f, i))


func _rank_guide() -> void:
	var sheet := UIKit.vbox(10)
	sheet.add_child(UIKit.section_header(I18n.t("Ranking da categoria")))
	for row: Array in [
		[I18n.t("Top 15"), I18n.t("Ao vencer alguém acima, você passa à frente dele. Se bater um dos 15, entra na lista. Uma vitória apertada sobre alguém abaixo mantém sua posição.")],
		[I18n.t("Cinturão"), I18n.t("Quem perde o título volta ao topo da fila. O interino tem prioridade para unificar os cinturões.")],
		[I18n.t("Inatividade"), I18n.t("Após 52 semanas sem lutar, quem está sem luta marcada pode cair a cada oito semanas. Após 78 semanas, a vaga fica em disputa.")],
		[I18n.t("Vagas abertas"), I18n.t("Contam os resultados, a força dos adversários na data da luta, a sequência e o tempo parado.")],
	]:
		sheet.add_child(UIKit.kicker(row[0]))
		sheet.add_child(UIKit.label(row[1], "Small", true))
	sheet.add_child(UIKit.button(I18n.t("Fechar"), "InkButton", UIManager.close_modal))
	UIManager.show_modal(sheet, true)


## O detalhe usa os mesmos valores da ordem publicada. O toque na linha
## principal continua abrindo a ficha do atleta.
func _p4p_guide(w: GameWorld, ids: Array) -> void:
	var sheet := UIKit.vbox(8)
	sheet.add_child(UIKit.section_header(I18n.t("Peso por peso")))
	var choices := []
	for i in ids.size():
		choices.append([str(i), "#%d %s" % [i + 1, w.fighter(ids[i]).short_name()]])
	var body := UIKit.vbox(2)
	var show_score := func(index: String):
		UIKit.clear(body)
		var f := w.fighter(int(ids[int(index)]))
		var parts := Rankings.p4p_details(w, f)
		if parts.is_empty():
			return
		var name_label := UIKit.label(f.display_name(), "Section")
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		body.add_child(UIKit.fit_font(name_label, 18))
		var headline := Matchmaker.division_short(parts.div) + " · " + f.record_text()
		if f.title_defenses > 0 and w.champions.values().has(f.id):
			headline += " · " + Fmt.plural(f.title_defenses, "defesa", "defesas")
		body.add_child(UIKit.label(headline, "Small", true))
		if parts.weight > 0.0:
			body.add_child(UIKit.kv(I18n.t("Painel inicial · %d%%") % roundi(parts.weight * 100.0),
				("%+.1f" % parts.opening).replace(".", ","), UIColors.GREEN))
		for row: Array in [
			["titles", I18n.t("Títulos e defesas")],
			["standing", I18n.t("Força na categoria")],
			["results", I18n.t("Resultados recentes")],
			["streak", I18n.t("Sequência")],
			["idle", I18n.t("Inatividade")],
		]:
			if parts.weight == 1.0:
				continue
			var score := float(parts[row[0]])
			var tone := UIColors.GREEN if score > 0.0 else (UIColors.RED if score < 0.0 else UIColors.MUTED)
			var amount := ("%+.1f" % score).replace(".", ",") if absf(score) >= 0.05 else "0"
			body.add_child(UIKit.kv(row[1], amount, tone))
		body.add_child(UIKit.kv(I18n.t("Total"), ("%.1f" % parts.score).replace(".", ",")))
	sheet.add_child(UIKit.scroll_tabs(choices, "0", show_score))
	sheet.add_child(body)
	show_score.call("0")
	if w.site.has("p4p_seed"):
		sheet.add_child(UIKit.label(I18n.t("Na largada, o jogo dá 75 pontos ao primeiro e 5 ao décimo quinto. Esse peso inicial cai a cada semana e zera após três lutas na liga ou um ano."), "Small", true))
	sheet.add_child(UIKit.label(I18n.t("A força combina a posição com o desempenho do atleta em relação à elite do peso."), "Small", true))
	sheet.add_child(UIKit.label(I18n.t("Contam até seis lutas da liga em dois anos. Repetir uma vitória rende menos. A inatividade desconta pontos após 32 semanas."), "Small", true))
	sheet.add_child(UIKit.button(I18n.t("Fechar"), "InkButton", UIManager.close_modal))
	UIManager.show_modal(sheet, true)


## 3.31: o cinturão BMF, fora das categorias: o dono, a próxima luta que vale o título e a linhagem.
func _bmf(story: VBoxContainer, c: VBoxContainer, w: GameWorld) -> void:
	story.add_child(UIKit.label("Título simbólico do lutador mais casca-grossa. Não é de categoria e não mexe no ranking: vale em lutas de cinco rounds escolhidas pelo espetáculo.", "Small", true))
	var h := Bmf.holder(w)
	if h != null:
		var status := I18n.t("Cinturão BMF")
		var since := int(w.bmf.get("since", 0))
		if since != 0:
			status += " · desde %d" % int(GameWorld.date_of(since)["year"])
		_leader(story, w, h, status)
	else:
		story.add_child(UIKit.state_block("empty", "Cinturão vago", "A liga junta dois nomes populares dos leves ou dos meio-médios para a disputa."))
	var nb := Bmf.booked(w)
	if nb != null:
		var ev := w.event(nb.event_id)
		var fa := w.fighter(nb.a)
		var fb := w.fighter(nb.b)
		c.add_child(UIKit.section_header("Próxima luta pelo título"))
		c.add_child(UIKit.label("%s vs %s · %s" % [fa.display_name(), fb.display_name(), ev.name if ev != null else GameWorld.week_short(nb.week)], "H3", true))
	var line_items := Bmf.lineage(w)
	if not line_items.is_empty():
		c.add_child(UIKit.section_header("Linhagem"))
		for x: Array in line_items:
			var f := w.fighter(int(x[1]))
			var yr := int(GameWorld.date_of(int(x[0]))["year"])
			var txt := "%d · %s %s" % [yr, String(x[2]), String(x[3])]
			if String(x[4]) != "":
				txt += " (%s)" % String(x[4])
			var lb := UIKit.label(txt, "", true)
			if f != null:
				c.add_child(UIKit.tap_row(lb, func(): _open(w, f, null)))
			else:
				c.add_child(lb)


func _rank_head() -> HBoxContainer:
	var row := UIKit.hbox(10)
	var cols := [["Pos", 44], ["Atleta", 0]]
	if _full_table:
		cols.append_array([["Cartel", 112], ["Últimas 5", 108]])
	cols.append_array([["Mov.", 62], ["Nível", 56]])
	for item: Array in cols:
		var title := Index.line(I18n.t(item[0]).to_upper(), 18, UIColors.MUTED, "label", 14)
		title.custom_minimum_size = Vector2(item[1], 38)
		if item[1] != 0:
			title.size_flags_horizontal = Control.SIZE_FILL
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(title)
	return row


## A posição em número grande, na coluna da esquerda, como nas tabelas de ranking dos sites.
func _rank_number(pos: int, mine: bool) -> Label:
	var l := UIKit.label(str(pos), "Section")
	l.custom_minimum_size.x = 44
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", 34 if pos < 100 else 26)
	if mine:
		l.add_theme_color_override(&"font_color", UIColors.ACCENT)
	return l


## A setinha de quanto andou desde a semana anterior (3.35: triângulo e número no lugar de
## "Subiu 2"); vazio se ficou parado.
func _move_label(w: GameWorld, f: Fighter) -> Control:
	if f.division != _div:
		return UIKit.colored("–", UIColors.DIM, "Caps")
	var movement := RankMovement.make(w, f, 20)
	if movement.get_child_count() == 0:
		movement.add_child(UIKit.colored("–", UIColors.DIM, "Caps"))
	return movement


func _open(w: GameWorld, f: Fighter, challenger: Fighter) -> void:
	if challenger != null and not w.is_user_fighter(f):
		UIManager.push("challenge", {"mine": challenger.id, "target": f.id})
	else:
		UIManager.push("fighter", {"id": f.id})
