extends BaseScreen
const MenuKit := preload("res://scripts/ui/career_menu.gd")
## Mercado: lutadores sem equipe (amadores, profissionais e veteranos, como no LEATHER) e
## candidatos a staff.

var _tab := "lutadores"
var _stage := "amador"
var _div := ""
## "" todos os países; "terra" só os do país da academia.
var _from := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mercado"
	_tab = p.get("tab", "lutadores")


func refresh() -> void:
	var w := world()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	sections([["lutadores", "Lutadores"], ["staff", "Staff"]], _tab, func(k: String):
		_tab = k
		refresh())
	if _tab == "staff":
		_staff(w, c)
		return
	var blind := Scouting.quality(w) <= 0.0
	var desks: Array = [["search", I18n.t("Buscar talentos"), UIManager.push.bind("talentos"), I18n.t("Circuitos, viagens e relatórios")]]
	if blind:
		# Sem olheiro o potencial fica oculto: o atalho leva aos candidatos.
		desks.append(["user", I18n.t("Contratar olheiro"), pick_section.bind("staff"), I18n.t("Sem olheiro, o potencial fica oculto")])
	c.add_child(MenuKit.grid(desks, content_width()))
	if not blind:
		_scout_finds(w, c)
	c.add_child(UIKit.segment([["amador", "Amadores"], ["profissional", "Profissionais"], ["veterano", "Veteranos"]], _stage, func(k: String):
		_stage = k
		refresh()))
	var home := w.user_team().nation
	var filters := UIKit.hbox(UITokens.S1)
	filters.add_child(PickSheet.button(Matchmaker.division_title(_div) if _div != "" else "Todas as categorias", func():
		PickSheet.divisions("Todas", _div, func(k: String):
			_div = k
			refresh()), _div != "", "Categoria"))
	filters.add_child(PickSheet.button(DataDB.nation_name(home) if _from != "" else "Todos os países", func():
		PickSheet.open("País", [["", "Todos os países"], ["terra", DataDB.nation_name(home)]], _from, func(k: String):
			_from = k
			refresh()), _from != "", "País"))
	c.add_child(filters)
	var y := w.year()
	var m := w.month()
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return not f.retired and f.team_id < 0 and f.stage(y, m) == _stage and (_div == "" or f.division == _div) and (_from == "" or f.nation == home))
	Scouting.sort_market(w, lst)
	screen_subtitle = Fmt.plural(lst.size(), "livre", "livres")
	UIManager.refresh_chrome()
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Ninguém livre aqui agora", "Contratos acabam e novos amadores aparecem todo mês."))
		return
	# A lista é comprida: as primeiras linhas saem na hora e o resto chega nos quadros seguintes
	# (inteira de uma vez só quando a tela volta já rolada lá para baixo).
	var rows := UIKit.vbox(c.get_theme_constant(&"separation"))
	c.add_child(rows)
	var deep := int(get_meta(&"scroll_y", 0)) > 400
	UIKit.fill_rows(rows, mini(lst.size(), 80), func(i: int) -> Control:
		var f: Fighter = lst[i]
		var p := Signing.chance(w, f, 0.2, 5, 0.0, 0.5 if not f.is_pro() else 0.0)
		# Quem tende a aceitar aparece em verde; a chance exata fica na proposta.
		var line := "%s · %d anos · %s" % [Matchmaker.division_short(f.division), w.age_of(f), FightKit.record_detail(f).split(" · ")[0]]
		return FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": f.id}), line, UIColors.GREEN if p >= 0.5 else Color(0, 0, 0, 0), "", FightKit.potential_stars(w, f)), 80 if deep else 12)
	TutorialKit.tip(self, "market")


## Indicações do olheiro: os nomes que ele trouxe do mercado nos últimos meses, com a faixa do
## teto que ele enxerga em cada um.
func _scout_finds(w: GameWorld, c: VBoxContainer) -> void:
	var finds := Scouting.finds(w)
	var jobs := Scouting.jobs(w)
	if finds.is_empty() and jobs.is_empty():
		return
	if not finds.is_empty():
		c.add_child(UIKit.section_header("Indicações do olheiro"))
		finds.reverse()
		for it: Array in finds.slice(0, 5):
			var f: Fighter = it[0]
			var line := "%s · %d anos · %s" % [Matchmaker.division_short(f.division), w.age_of(f), FightKit.record_detail(f).split(" · ")[0]]
			c.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": f.id}), line, UIColors.GOLD, "", FightKit.potential_stars(w, f)))
	for j: Dictionary in jobs:
		var jf := w.fighter(int(j["id"]))
		if jf != null:
			c.add_child(UIKit.colored("Olheiro observando %s: relatório em %s." % [jf.display_name(), Fmt.plural(int(j["left"]), "semana", "semanas")], UIColors.ACCENT, "Small", true))


func _staff(w: GameWorld, c: VBoxContainer) -> void:
	screen_subtitle = "Candidatos deste mês"
	UIManager.refresh_chrome()
	var t := w.user_team()
	StaffMarket.ensure_assistants(w)
	StaffMarket.ensure_late(w)
	for role: String in StaffMarket.ORDER:
		c.add_child(UIKit.section_header(StaffMarket.role_name(role)))
		if role == "assistente":
			# O assistente tem tela própria: os cinco atributos de cada candidato e o que delegar.
			var a := Assistant.who(w)
			c.add_child(UIKit.menu_group([UIKit.menu_row("user", String(a["name"]) if not a.is_empty() else "Ver candidatos", "Delegar" if not a.is_empty() else "", func(): UIManager.push("assistant"))]))
			continue
		var cur := t.staff_of(role)
		var help := UIKit.label(String(StaffMarket.ROLES[role]["help"]), "Muted", true)
		c.add_child(help)
		if not cur.is_empty():
			c.add_child(UIKit.colored("Na academia: %s (%d)" % [String(cur["name"]), int(cur["quality"])], UIColors.ACCENT, "Small"))
		for cand: Dictionary in w.staff_market:
			if String(cand["role"]) == role:
				c.add_child(StaffRow.make(w, cand, func(): _hire(w, cand)))


func _hire(w: GameWorld, cand: Dictionary) -> void:
	UIManager.confirm("Contratar %s?" % String(cand["name"]), "%s, %d anos. Salário de %s por semana." % [StaffMarket.role_name(String(cand["role"])), int(cand["age"]), Fmt.money(float(cand["wage"]))] + " " + Crew.pers_desc(cand), "Contratar", func():
		var err := StaffMarket.hire(w, cand)
		if err != "":
			UIManager.toast(err, UIColors.RED)
		else:
			Sfx.play("sign", -4.0)
			UIManager.toast("%s contratado." % String(cand["name"]), UIColors.GREEN)
			GameManager.save_now()
		UIManager.refresh_chrome()
		refresh())
