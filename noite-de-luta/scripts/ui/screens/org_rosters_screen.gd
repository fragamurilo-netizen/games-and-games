extends BaseScreen
## Elencos das outras organizações: o elenco inteiro, os principais nomes, as promessas e quem já
## pode assinar com o jogador. Parâmetros: {org, tab, div}.

const RosterPage := preload("res://scripts/ui/components/progressive_roster.gd")
const TABS := [["nomes", "Principais"], ["promessas", "Promessas"], ["livres", "Livres"], ["elenco", "Elenco"]]

var _org := ""
var _tab := "nomes"
var _div := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Elencos")
	_org = String(p.get("org", ""))
	_tab = String(p.get("tab", "nomes"))
	_div = String(p.get("div", ""))


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var c := reset()
	var all := OrgWatch.rosters(w)
	var codes := OrgWatch.codes(all)
	if _org != "" and not all.has(_org):
		_org = ""
	screen_subtitle = OrgWatch.name_of(w, _org) if _org != "" else I18n.t("Outras organizações")
	UIManager.refresh_chrome()
	if codes.is_empty():
		c.add_child(UIKit.state_block("empty", I18n.t("Nenhuma outra organização com elenco nesta carreira")))
		return
	var filters := UIKit.hbox(UITokens.S1)
	var items: Array = [["", I18n.t("Todas")]]
	for code: String in codes:
		items.append([code, "%s · %d" % [OrgWatch.name_of(w, code), (all[code] as Array).size()]])
	filters.add_child(PickSheet.button(OrgWatch.name_of(w, _org) if _org != "" else I18n.t("Todas as organizações"), func():
		PickSheet.open(I18n.t("Organização"), items, _org, func(k: String):
			_org = k
			_top()), _org != "", I18n.t("Organização")))
	filters.add_child(PickSheet.button(Matchmaker.division_short(_div) if _div != "" else I18n.t("Categorias"), func():
		PickSheet.divisions(I18n.t("Todas"), _div, func(k: String):
			_div = k
			_top()), _div != "", I18n.t("Categoria")))
	c.add_child(filters)
	sections(TABS.map(func(t: Array) -> Array: return [t[0], I18n.t(t[1])]), _tab, func(k: String):
		_tab = k
		_top())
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
			_alert_switch(w, c)
		_:
			list = OrgWatch.leaders(w, list)
	if _tab == "nomes" and _org == "":
		_by_org(w, c, codes, all)
		return
	if list.is_empty():
		c.add_child(UIKit.state_block("empty", I18n.t({"promessas": "Nenhuma promessa neste filtro", "livres": "Ninguém livre para assinar neste filtro"}.get(_tab, "Ninguém neste filtro"))))
		return
	var shown := list.size() if _tab in ["elenco", "livres"] else mini(list.size(), 15 if _tab == "nomes" else 40)
	c.add_child(UIKit.section_header("%s · %d" % [I18n.t({"nomes": "Principais nomes", "promessas": "Promessas até 25 anos", "livres": "Já dá para fazer proposta"}.get(_tab, "Elenco completo")), shown]))
	var page := RosterPage.new()
	c.add_child(page)
	page.start(scroll(), UIKit.list_box(content_width(), UITokens.S1), shown, func(box: Container, i: int): box.add_child(_row(w, list[i])))


## Sem organização escolhida, os três maiores nomes de cada uma.
func _by_org(w: GameWorld, c: VBoxContainer, codes: Array, all: Dictionary) -> void:
	var page := RosterPage.new()
	c.add_child(page)
	var ready: Array = []
	for code: String in codes:
		var list: Array = all[code]
		if _div != "":
			list = list.filter(func(f: Fighter) -> bool: return f.division == _div)
		if not list.is_empty():
			ready.append([code, list])
	page.start(scroll(), UIKit.list_box(content_width(), UITokens.S2), ready.size(), func(box: Container, i: int):
		var code := String(ready[i][0])
		var card := UIKit.card("Card", UITokens.S1)
		card.add_child(UIKit.section_header(OrgWatch.name_of(w, code), I18n.t("Elenco · %d") % (all[code] as Array).size(), func():
			_org = code
			_tab = "elenco"
			_top()))
		for f: Fighter in OrgWatch.leaders(w, ready[i][1]).slice(0, 3):
			card.add_child(_row(w, f))
		box.add_child(UIKit.card_panel(card)))


func _row(w: GameWorld, f: Fighter) -> Control:
	var code := OrgWatch.code_of(w, f)
	var line := "%s · %s · %s" % [Matchmaker.division_short(f.division), f.record_text(), I18n.t("%d anos") % w.age_of(f)]
	if _org == "" and _tab != "nomes":
		line = OrgWatch.name_of(w, code) + " · " + line
	var tag := ""
	var tint := UIColors.GOLD
	if OrgWatch.champion(w, f, code):
		tag = I18n.t("Campeã" if f.is_female() else "Campeão")
	elif _tab != "livres" and OrgWatch.block(w, f) == "":
		tag = I18n.t("Dá para assinar")
		tint = UIColors.GREEN
	return FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), line, Color(0, 0, 0, 0), "", null, tag, tint)


func _alert_switch(w: GameWorld, c: VBoxContainer) -> void:
	if not OrgWatch.has_helper(w):
		if w.role != "atleta":
			c.add_child(UIKit.label(I18n.t("Contrate um assistente para receber o aviso quando alguém ficar livre."), "Small", true))
		return
	var sw := CheckButton.new()
	sw.name = "OrgAlerts"
	sw.text = I18n.t("Assistente avisa quando alguém ficar livre")
	sw.button_pressed = OrgWatch.alerts_on(w)
	sw.custom_minimum_size.y = UITokens.H_ROW
	sw.toggled.connect(func(on: bool):
		OrgWatch.set_alerts(w, on)
		GameManager.save_now())
	c.add_child(sw)


func _top() -> void:
	scroll_to_top()
	refresh()
