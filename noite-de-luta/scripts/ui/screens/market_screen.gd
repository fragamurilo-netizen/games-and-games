extends BaseScreen
const AthleteRoutes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
## Mercado: quem está sem equipe (amadores, profissionais e veteranos) e a comissão técnica, uma linha por função. Os
## filtros moram numa folha só. Com a tela deitada e no computador, o cartaz da esquerda é de quem está em foco, com o
## que o olheiro enxerga e a proposta a um toque.

const LOOK := 0.62
const PAGE := 80
const STAGES := [["amador", "Amadores"], ["profissional", "Profissionais"], ["veterano", "Veteranos"]]
const SORTS := [["", "Indicados"], ["nivel", "Maior nível"], ["idade", "Mais novos"], ["vitorias", "Mais vitórias"]]

var _tab := "lutadores"
var _stage := "amador"
var _div := ""
## "" todos os países; "terra" só os do país da academia.
var _from := ""
## Ordem da lista: "" as indicações (quem tende a aceitar e o que o olheiro vê), "nivel", "idade"
## ou "vitorias".
var _sort := ""
## Quantas linhas a mais o jogador pediu além das primeiras 80.
var _more := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Mercado"
	_tab = p.get("tab", "lutadores")
	max_content_width = 1500.0


func refresh() -> void:
	var w := world()
	reset().add_theme_constant_override(&"separation", UITokens.S2)
	var list := _free(w) if _tab != "staff" else []
	screen_subtitle = Fmt.plural(list.size(), "livre", "livres") if _tab != "staff" else ""
	UIManager.refresh_chrome()
	var wide := UILayout.side_by_side() and not list.is_empty()
	var page := beside(_spotlight(w, list[0]) if wide else null, LOOK) if _tab != "staff" else content()
	sections([["lutadores", "Lutadores"], ["staff", "Comissão"]], _tab, func(k: String):
		_tab = k
		refresh(), page)
	if _tab == "staff":
		_staff(w, page)
		return
	var lines: Array = [ProgrammeLine.make(I18n.t("Buscar talentos"), I18n.t("Circuitos e viagens"), UIManager.push.bind("talentos"))]
	# Sem olheiro o potencial fica oculto: a linha leva aos candidatos.
	if Scouting.quality(w) <= 0.0:
		lines.append(ProgrammeLine.make(I18n.t("Olheiro"), I18n.t("Contratar"), _role_sheet.bind(w, "olheiro"), UIColors.ink(UIColors.ORANGE)))
	else:
		lines.append_array(_scout_lines(w))
	for l: Control in lines:
		page.add_child(l)
	page.add_child(UIKit.segment(STAGES, _stage, func(k: String):
		_stage = k
		_more = 0
		refresh()))
	page.add_child(ProgrammeLine.make(I18n.t("Filtro"), _filter_words(w), _filter.bind(w)))
	if list.is_empty():
		page.add_child(UIKit.label("Ninguém livre aqui agora", "Title"))
		return
	_rows(w, page, list)
	TutorialKit.tip(self, "market")


func _free(w: GameWorld) -> Array:
	var home := w.user_team().nation
	var y := w.year()
	var m := w.month()
	var lst: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return not f.retired and f.team_id < 0 and f.stage(y, m) == _stage and (_div == "" or f.division == _div) and (_from == "" or f.nation == home))
	Scouting.sort_market(w, lst)
	match _sort:
		"nivel":
			lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.rating > b.rating or (a.rating == b.rating and a.id < b.id))
		"idade":
			lst.sort_custom(func(a: Fighter, b: Fighter) -> bool:
				var aa := w.age_of(a)
				var ab := w.age_of(b)
				return aa < ab or (aa == ab and a.rating > b.rating))
		"vitorias":
			lst.sort_custom(func(a: Fighter, b: Fighter) -> bool:
				var wa := int(a.record.get("w", 0))
				var wb := int(b.record.get("w", 0))
				return wa > wb or (wa == wb and a.rating > b.rating))
	return lst


# --- Filtros ---------------------------------------------------------------------------------

func _filter_words(w: GameWorld) -> String:
	var bits: PackedStringArray = []
	if _div != "":
		bits.append(Matchmaker.division_short(_div))
	if _from != "":
		bits.append(DataDB.nation_name(w.user_team().nation))
	if _sort != "" or bits.is_empty():
		for it: Array in SORTS:
			if String(it[0]) == _sort:
				bits.append(I18n.t(String(it[1])))
	return " · ".join(bits)


func _filter(w: GameWorld) -> void:
	PickSheet.filters(I18n.t("Filtro"), [
		["Categoria", PickSheet.division_items("Todas"), func() -> String: return _div, _pick.bind("_div")],
		["País", [["", "Todos"], ["terra", DataDB.nation_name(w.user_team().nation)]], func() -> String: return _from, _pick.bind("_from")],
		["Ordem", SORTS, func() -> String: return _sort, _pick.bind("_sort")]],
		func() -> String: return I18n.t("Ver %s") % Fmt.plural(_free(w).size(), "atleta", "atletas"))


func _pick(key: String, what: String) -> void:
	set(what, key)
	_more = 0
	refresh()


# --- A lista ---------------------------------------------------------------------------------

## A lista é comprida: as primeiras linhas saem na hora e o resto chega nos quadros seguintes (inteira de uma vez só
## quando a tela volta já rolada lá para baixo).
func _rows(w: GameWorld, page: VBoxContainer, lst: Array) -> void:
	var rows := UIKit.vbox(0)
	page.add_child(rows)
	var deep := int(get_meta(&"scroll_y", 0)) > 400
	var shown := mini(lst.size(), PAGE + _more)
	UIKit.fill_rows(rows, shown, func(i: int) -> Control: return _row(w, lst[i]), shown if deep or _more > 0 else 14)
	# Diz quantos faltam e deixa trazer o resto.
	if lst.size() <= shown:
		return
	var rest := lst.size() - shown
	page.add_child(UIKit.label(I18n.t("Mostrando %d de %d.") % [shown, lst.size()], "Meta"))
	page.add_child(UIKit.button(I18n.t("Mostrar mais %d") % mini(rest, PAGE), "GhostButton", func():
		var sc := scroll()
		var keep := sc.scroll_vertical if sc != null else 0
		_more += PAGE
		set_meta(&"scroll_y", keep)
		refresh()
		if sc != null:
			sc.set_deferred(&"scroll_vertical", keep)))


func _row(w: GameWorld, f: Fighter) -> Control:
	# A aba já diz se é amador: aqui fica só o cartel. A chance exata de assinar mora na proposta.
	var line := "%s · %s · %s" % [Matchmaker.division_short(f.division), Fmt.plural(w.age_of(f), "ano", "anos"), FightKit.record_detail(f).get_slice(" · ", 0).trim_prefix(I18n.t("Amador") + " ")]
	if Signing.chance(w, f, 0.2, 5, 0.0, 0.5 if not f.is_pro() else 0.0) >= 0.5:
		line += " · " + I18n.t("aceita")
	var row := FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), line, Color(0, 0, 0, 0), "", FightKit.potential_stars(w, f))
	if look != null:
		look.follow(row.find_child("Tap", true, false), str(f.id), _spotlight.bind(w, f))
	return row


## O cartaz de quem está em foco, o que o olheiro enxerga e a proposta.
func _spotlight(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	var each := 40 if AppSettings.only_3d() else 46
	var p := AthletePoster.of_athlete(w, f)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y - 270.0 - 4.0 * each, 240.0, 640.0)
	v.add_child(p.open(UIManager.push.bind("fighter", {"id": f.id}), I18n.t("Ficha")))
	var est := Scouting.estimate(w, f)
	v.add_child(DuelSheet.facts([
		[I18n.t("Nível"), str(f.level())],
		[I18n.t("Pode chegar a"), I18n.t("Só com olheiro") if bool(est.get("none", false)) else I18n.t(Scouting.ceiling_text(float(est["mid"])))],
		[I18n.t("Estilo"), f.style_label()],
		[I18n.t("Aceita a proposta"), I18n.t(Signing.chance_label(Signing.chance(w, f, 0.2, 5, 0.0, 0.5 if not f.is_pro() else 0.0)))]]))
	var tapes := UIKit.hbox(UITokens.S2)
	for b: Button in [UIKit.button("Ficha", "GhostButton", UIManager.push.bind("fighter", {"id": f.id})), AthleteRoutes.contract_button(w, f, refresh, "InkButton")]:
		if b != null:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			tapes.add_child(b)
	v.add_child(tapes)
	return v


## Indicações do olheiro: os nomes que ele trouxe nos últimos meses e quem ele está observando.
func _scout_lines(w: GameWorld) -> Array:
	var out: Array = []
	var finds := Scouting.finds(w)
	if not finds.is_empty():
		finds.reverse()
		out.append(ProgrammeLine.make(I18n.t("Indicações do olheiro"), Fmt.plural(finds.size(), "nome", "nomes"), func():
			UIManager.open_sheet(func() -> Control:
				var v := UIKit.vbox(0)
				v.add_child(UIKit.label("Indicações do olheiro", "Section"))
				v.add_child(UIKit.gap(8))
				for it: Array in finds.slice(0, 12):
					v.add_child(_row(w, it[0]))
				return v)))
	for j: Dictionary in Scouting.jobs(w):
		var f := w.fighter(int(j["id"]))
		if f != null:
			out.append(ProgrammeLine.make(f.short_name(), I18n.t("Relatório em %d sem.") % int(j["left"]), UIManager.push.bind("fighter", {"id": f.id})))
	return out


# --- Comissão técnica ------------------------------------------------------------------------

## Uma linha por função: quem está nela, ou a vaga.
func _staff(w: GameWorld, c: VBoxContainer) -> void:
	StaffMarket.ensure_assistants(w)
	StaffMarket.ensure_late(w)
	var t := w.user_team()
	# Deitada e no computador, as funções dividem-se em duas colunas.
	var half := ceili(StaffMarket.ORDER.size() / (2.0 if UILayout.side_by_side() else 1.0))
	var cols := UIKit.hbox(BaseScreen.SPLIT)
	c.add_child(cols)
	var box: VBoxContainer
	for role: String in StaffMarket.ORDER:
		if box == null or box.get_child_count() >= half:
			box = UIKit.vbox(0)
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cols.add_child(box)
		var title := StaffMarket.role_name(role)
		if role == "assistente":
			# O assistente tem tela própria: os cinco atributos de cada candidato e o que delegar.
			var a := Assistant.who(w)
			box.add_child(ProgrammeLine.make(title, String(a["name"]) if not a.is_empty() else I18n.t("Contratar"), UIManager.push.bind("assistant")))
			continue
		var cur := t.staff_of(role)
		box.add_child(ProgrammeLine.make(title, "%s · %d" % [String(cur["name"]), int(cur["quality"])] if not cur.is_empty() else I18n.t("Contratar"), _role_sheet.bind(w, role), UIColors.TEXT if not cur.is_empty() else Color(0, 0, 0, 0)))


## Quem está na função, o que ela faz e os candidatos do mês.
func _role_sheet(w: GameWorld, role: String) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(StaffMarket.role_name(role), "Title"))
	v.add_child(UIKit.label(String(StaffMarket.ROLES[role]["help"]), "", true))
	var cur := w.user_team().staff_of(role)
	if not cur.is_empty():
		v.add_child(UIKit.section_header("Na academia"))
		v.add_child(StaffRow.make(w, cur, Callable()))
	v.add_child(UIKit.section_header("Candidatos do mês"))
	var box := UIKit.vbox(0)
	v.add_child(box)
	for cand: Dictionary in w.staff_market:
		if String(cand["role"]) == role:
			box.add_child(StaffRow.make(w, cand, _hire.bind(w, cand)))
	if box.get_child_count() == 0:
		v.add_child(UIKit.label("Ninguém disponível neste mês.", "Small", true))
	UIManager.show_modal(v, true)


func _hire(w: GameWorld, cand: Dictionary) -> void:
	UIManager.close_modal()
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
