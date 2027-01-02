extends BaseScreen
## Os elencos de todas as ligas numa lista só: os principais, as promessas, quem já dá para contratar e todo mundo.
## Parâmetros: {org, tab, div}.

const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const People := preload("res://scripts/ui/components/league_people.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const SHOW := [["nomes", "Principais"], ["promessas", "Promessas até 25 anos"], ["livres", "Livres para contratar"], ["elenco", "Todos"]]

var _org := ""
var _tab := "nomes"
var _div := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Elencos")
	max_content_width = 1700.0
	_org = String(p.get("org", ""))
	_tab = String(p.get("tab", "nomes"))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	var all := OrgWatch.rosters(w)
	var codes := OrgWatch.codes(all)
	if not all.has(_org):
		_org = ""
	UIManager.refresh_chrome()
	if codes.is_empty():
		c.add_child(HubKit.idle(I18n.t("Nenhuma outra liga com elenco nesta carreira"), "academia"))
		return
	var list: Array = []
	for code: String in codes:
		if _org == "" or code == _org:
			list.append_array(all[code])
	if _div != "":
		list = list.filter(func(f: Fighter) -> bool: return f.division == _div)
	match _tab:
		"promessas":
			list = OrgWatch.prospects(w, list)
		"livres":
			list = OrgWatch.signable(w, list)
		_:
			list = OrgWatch.leaders(w, list)
	if _tab in ["nomes", "promessas"]:
		list = list.slice(0, 50)
	var page := beside(People.look(w, list[0], _champ(w, list[0])) if UILayout.side_by_side() and not list.is_empty() else null, 0.78)
	page.add_child(_filters(w, all, codes))
	if list.is_empty():
		page.add_child(HubKit.idle(I18n.t("Ninguém por aqui"), "academia"))
		return
	var rows := Progressive.new()
	page.add_child(PaperSheet.of(rows))
	rows.start(scroll(), UIKit.vbox(0), list.size(), func(into: Container, i: int): into.add_child(_row(w, list[i])), int(get_meta(&"scroll_y", 0)))


func _filters(w: GameWorld, all: Dictionary, codes: Array) -> Control:
	var v := OptionList.new()
	var houses: Array = [["", I18n.t("Todas")]]
	for code: String in codes:
		houses.append([code, OrgWatch.name_of(w, code)])
	v.add(OptionRow.pick(I18n.t("Liga"), houses, _org, func(k: String):
		_org = k
		_top()))
	v.add(OptionRow.pick(I18n.t("Categoria"), PickSheet.division_items(I18n.t("Todas")), _div, func(k: String):
		_div = k
		_top()))
	v.add(OptionRow.pick(I18n.t("Mostrar"), SHOW.map(func(t: Array) -> Array: return [t[0], I18n.t(t[1])]), _tab, func(k: String):
		_tab = k
		_top()))
	if _tab == "livres" and OrgWatch.has_helper(w):
		var bell := OptionRow.toggle(I18n.t("Avisar quando alguém ficar livre"), OrgWatch.alerts_on(w), func(on: bool):
			OrgWatch.set_alerts(w, on)
			GameManager.save_now())
		bell.name = "OrgAlerts"
		v.add(bell)
	return v


static func _champ(w: GameWorld, f: Fighter) -> Fighter:
	var code := OrgWatch.code_of(w, f)
	if code == "ufc":
		return w.fighter(int(w.champions.get(f.division, -1)))
	if code in ["one", "pfl"]:
		return Leagues.champion(w, String(Houses.LEAGUE_OF[code]), f.division)
	return Houses.champion(w, code, f.division) if code not in ["", "rival"] else null


func _row(w: GameWorld, f: Fighter) -> Control:
	var code := OrgWatch.code_of(w, f)
	var r := PaperRow.of(w, f, UIManager.push.bind("fighter", {"id": f.id}))
	r.lead = "C" if OrgWatch.champion(w, f, code) else ""
	r.side = f.record_text()
	r.low = Fmt.plural(w.age_of(f), "ano", "anos")
	r.under = " · ".join([OrgWatch.name_of(w, code) if _org == "" else "", Matchmaker.division_short(f.division) if _div == "" else ""].filter(func(x: String) -> bool: return x != ""))
	if r.under == "":
		r.under = DataDB.nation_name(f.nation)
	r.mine = w.is_user_fighter(f)
	r.star(Watch.marked(w, f), func() -> bool:
		var on := Watch.follow(w, f)
		GameManager.save_now()
		return on)
	if look != null:
		look.follow(r, str(f.id), People.look.bind(w, f, _champ(w, f)))
	return r


func _top() -> void:
	set_meta(&"scroll_y", 0)
	refresh()
