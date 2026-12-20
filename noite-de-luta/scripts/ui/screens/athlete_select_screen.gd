extends BaseScreen
## Seleção sobre o mundo já sorteado. O espaço de carreira só é gravado ao
## confirmar um nome. Voltar descarta este rascunho por inteiro.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Profile := preload("res://scripts/ui/components/athlete_panel.gd")
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const LIMIT := 10
var _draft: GameWorld
var _rows := []
var _hits := []
var _query := ""
var _filter := "all"
var _page := 0
var _preview: VBoxContainer
var _list: VBoxContainer
var _search: LineEdit
var _locked := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	_draft = params.draft
	_filter = String(params.get("filter","all"))
	show_nav = false
	screen_title = "Escolha seu atleta"
	max_content_width = 1520
	for f: Fighter in _draft.fighters.values():
		if not Mode.eligible(f) or Matchmaker.free_from(_draft, f) >= 1 << 29:
			continue
		var org := Profile.organization(_draft, f)
		var text := "%s %s %s %s %s %s" % [f.display_name(), f.nickname, f.nation, DataDB.nation_name(f.nation), Matchmaker.division_name(f.division), org]
		var order := f.level() * 2 + f.popularity + (15 if _draft.rank_of(f) == 0 else 0)
		_rows.append({"f":f, "key":Sections.search_key(text), "score":order, "org":org})
	_rows.sort_custom(func(a: Dictionary,b: Dictionary): return a.score > b.score)


func on_hide() -> void:
	if GameManager.world != _draft:
		RealWorld.sync(GameManager.world)


func _unhandled_key_input(event: InputEvent) -> void:
	if UIManager.current() == self and not UIManager.has_modal() and Desk.focus_search(_search, event):
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var c := reset()
	var columns := Desk.split(c,1.08)
	var left: VBoxContainer = columns[0]
	_preview = UIKit.vbox(12) if Desk.wide() else null
	if _preview != null:
		columns[1].add_child(_preview)
	_search = Desk.search("Nome, categoria, país ou organização", _query, _update, func():
		if not _hits.is_empty():
			_pick(_hits[_page * LIMIT].f))
	left.add_child(_search)
	left.add_child(UIKit.segment([["all","Todos"],["young","Até 23 anos"],["champ","Campeões"],["free","Sem luta"]], _filter, func(k: String):
		_filter = k
		_update(_query)))
	_list = UIKit.vbox(6)
	left.add_child(_list)
	_update(_query)


func _update(q: String) -> void:
	_query = q
	_page = 0
	var words := Sections.search_key(q).split(" ",false)
	_hits.clear()
	for row: Dictionary in _rows:
		var f: Fighter = row.f
		if not Desk.matches(row.key, words):
			continue
		if _filter == "young" and _draft.age_of(f) > 23:
			continue
		if _filter == "champ" and _draft.rank_of(f) != 0:
			continue
		if _filter == "free" and (not Matchmaker.bookable(_draft,f) or Leagues.signed(f)):
			continue
		_hits.append(row)
	_render()


func _render() -> void:
	UIKit.clear(_list)
	if _preview != null:
		UIKit.clear(_preview)
	if _hits.is_empty():
		_list.add_child(UIKit.state_block("empty", "Nenhum atleta encontrado", "Tente outro nome ou filtro."))
		return
	var start := _page * LIMIT
	var nav := UIKit.hbox(10)
	nav.add_child(Desk.line("%d–%d  /  %d" % [start+1, mini(start+LIMIT,_hits.size()), _hits.size()],22,UIColors.MUTED))
	for direction: int in [-1,1]:
		var b := UIKit.button("Anterior" if direction < 0 else "Próxima","GhostButton",func():
			_page += direction
			_render()
			scroll_to_top())
		b.disabled = (_page + direction) * LIMIT < 0 or (_page + direction) * LIMIT >= _hits.size()
		nav.add_child(b)
	_list.add_child(nav)
	for row: Dictionary in _hits.slice(start,start + LIMIT):
		var f: Fighter = row.f
		var sub := "%s   ·   %s   ·   %s" % [Matchmaker.division_short(f.division),f.record_text(),row.org]
		_list.add_child(FightKit.fighter_row(_draft,f,_pick.bind(f),sub))
	if _preview != null:
		_pick(_hits[start].f)


func _pick(f: Fighter) -> void:
	var info := _preview
	if info == null:
		info = UIKit.vbox(15)
	else:
		UIKit.clear(info)
	info.add_child(Profile.identity(_draft,f))
	var form := Profile.card(info, "Ponto de partida")
	form.add_theme_constant_override(&"separation", 7)
	form.add_child(UIKit.label("%d cm  ·  %d cm de alcance  ·  %s" % [f.height_cm,f.reach_cm,DataDB.nation_name(f.nation)],"Body",true))
	Profile.skills(form,f)
	form.add_child(UIKit.label(FightKit.status_text(_draft,f)[0],"Small",true))
	info.add_child(UIKit.button("Assumir " + f.display_name(), "PrimaryButton", _begin.bind(f), "glove"))
	if _preview == null:
		info.add_child(UIKit.button("Voltar à lista", "GhostButton", UIManager.close_modal))
		UIManager.show_modal(info)
	else:
		scroll_to_top()


func _begin(f: Fighter) -> void:
	if _locked:
		return
	_locked = true
	UIManager.close_all_modals()
	await UIManager.busy("Preparando sua estreia…")
	if not Mode.begin(_draft,f):
		_locked = false
		UIManager.busy_done()
		UIManager.toast("O atleta está indisponível.",UIColors.RED)
		return
	GameManager.use_slot(int(params.slot))
	GameManager.start_career(_draft)
	if params.get("photos",false) and not RealPhotoFetcher.running():
		RealPhotoFetcher.start(get_tree())
	UIManager.busy_done()
	UIManager.restart_career()
