extends BaseScreen
## Rankings por categoria: o campeão em destaque e a fila do primeiro ao último. Os lutadores da
## academia aparecem marcados. Aberta com `challenger`, vira a escolha de quem desafiar.

var _div := "M70"
var _sex := "m"
var _shown := 50
var _block := -1
const RankMovement := preload("res://scripts/ui/components/ranking_movement_badge.gd")
const ProgressiveRoster := preload("res://scripts/ui/components/progressive_roster.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Rankings"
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


func refresh() -> void:
	var w := world()
	var challenger := w.fighter(int(params.get("challenger", -1)))
	if challenger != null and _div == "p4p":
		_div = challenger.division
	if challenger != null and _div == "bmf":
		_div = challenger.division
	screen_subtitle = ("Escolha quem %s vai desafiar" % challenger.short_name()) if challenger != null else ("Peso por peso" if _div == "p4p" else ("Cinturão BMF" if _div == "bmf" else Matchmaker.division_title(_div)))
	UIManager.refresh_chrome()
	var c := reset()
	if challenger == null:
		if w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w)):
			# 3.42: linha de menu leve no lugar da barra cinza, como o "Disputa pelo cinturão".
			c.add_child(UIKit.menu_row("users", "Elenco UFC", "Fichas de todos os lutadores", UIManager.push.bind("ufc_roster", {"career":true, "div":"" if _div == "bmf" else _div})))
		c.add_child(UIKit.segment([["m", "Masculino"], ["f", "Feminino"]], _sex, func(k: String):
			_sex = k
			_shown = 50
			if _div != "p4p":
				_div = "p4p" if _div == "bmf" else _div
			if _div != "p4p":
				for d: Dictionary in DataDB.divisions():
					if String(d["sex"]) == k:
						_div = String(d["id"])
						break
			_switch_view()))
		# O peso por peso vem antes das categorias, como na página de rankings do UFC.
		var items: Array = [["p4p", "Peso por peso"]]
		if _sex == "m":
			items.append(["bmf", "BMF"])
		for d: Dictionary in DataDB.divisions():
			if String(d["sex"]) == _sex:
				items.append([String(d["id"]), String(d["name"])])
		c.add_child(UIKit.scroll_tabs(items, _div, func(k: String):
			_div = k
			_shown = 50
			_switch_view()))
	if _div == "p4p":
		_p4p(c, w)
		return
	if _div == "bmf":
		_bmf(c, w)
		return
	var limit := float(DataDB.division(_div).get("limit_kg", 0.0))
	var roster_on := Promotions.ready(w)
	var n_rank := (w.rankings.get(_div, []) as Array).size()
	var metrics := UIKit.hbox(10)
	var in_league := Promotions.roster(w, _div).size() if roster_on else Rankings.lgc_size(_div)
	var metric := Promotions.top_short() if Promotions.has_division(w, _div) else I18n.t("Fora do UFC")
	# Categoria que o UFC desta edição não tem (peso-pena feminino): todas estão fora dele.
	var no_belt := roster_on and not Promotions.has_division(w, _div)
	if no_belt:
		in_league = n_rank
	if w.plays_ufc() and not Promotions.expanded(w):
		in_league = Org.roster(w, _div).filter(func(f: Fighter) -> bool: return not Rival.signed(f) and not Leagues.signed(f)).size()
		metric = "Elegíveis"
	for datum: Array in [[Fmt.kg(limit), I18n.t("Pesagem")], [str(n_rank), I18n.t("No ranking")], [str(in_league), metric]]:
		if metrics.get_child_count() > 0:
			var rule := ColorRect.new()
			rule.color = UIColors.LINE
			rule.custom_minimum_size = Vector2(2, 46)
			rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			metrics.add_child(rule)
		var v := UIKit.vbox(-6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stat := UIKit.label(datum[0], "Section")
		stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(stat)
		var key := UIKit.label(datum[1].to_upper(), "Caps")
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(UIKit.fit_font(key, 14))
		metrics.add_child(v)
	c.add_child(metrics)
	var champ := w.fighter(int(w.champions.get(_div, -1)))
	if no_belt:
		c.add_child(UIKit.state_block("empty", I18n.t("Sem cinturão no %s") % Promotions.top_short(),
			I18n.t("O %s encerrou esta categoria. Elas lutam em eventos regionais e podem descer de peso para entrar no %s.") % [Promotions.top_short(), Promotions.top_short()]))
	elif champ != null:
		# O campeão no alto da categoria, numa faixa preta, como na página de rankings dos sites de
		# liga: o rosto com o cinturão, o nome em letra de cartaz, o cartel e as defesas.
		var band := ChampionBand.make(w, champ, "%s · %s" % [w.rank_text(champ), Matchmaker.division_title(champ.division)], func(): _open(w, champ, challenger))
		c.add_child(band)
	else:
		c.add_child(UIKit.state_block("empty", "Cinturão vago", I18n.t("A liga procura dois desafiantes disponíveis para a disputa.")))
	if challenger == null and not no_belt:
		c.add_child(DivisionDesk.title_race(w, _div))
	var lst: Array = w.rankings.get(_div, [])
	c.add_child(RosterKit.view_switch(_switch_view))
	var cards := RosterKit.cards_on()
	if not cards:
		c.add_child(_rank_head())
	_block = -1
	var page := ProgressiveRoster.new()
	c.add_child(page)
	var list: Container = RosterKit.grid([]) if cards else UIKit.vbox(UITokens.S2)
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


func _rank_row(rows: Container, w: GameWorld, f: Fighter, i: int, challenger: Fighter, cards: bool, roster_on: bool) -> void:
	var mine := w.is_user_fighter(f)
	var open := func(): _open(w, f, challenger)
	if cards:
		var stack := UIKit.vbox(4)
		stack.add_child(RosterKit.fighter_card(w, f, open, "#%d" % (i + 1),
			I18n.t("Sua equipe") if mine else "", UIColors.ACCENT))
		stack.add_child(_move_label(w, f))
		rows.add_child(stack)
		return
	if roster_on:
		var inside := 1 if Promotions.on_roster(w, f) else 0
		if inside != _block:
			_block = inside
			rows.add_child(UIKit.section_header(("Elenco do %s" if inside == 1 else "Fora do %s") % Promotions.top_short()))
	var team := w.team(f.team_id)
	var line := "%s · %s" % [f.record_text(), team.short if team != null else "sem equipe"]
	var col := UIColors.ACCENT if mine else Color(0, 0, 0, 0)
	if challenger != null and not mine and Matchmaker.challenge_block_reason(w, challenger, f) == "":
		line = "Pode desafiar · " + line
		col = UIColors.GREEN
	rows.add_child(FightKit.fighter_row(w, f, open, line, col, "", _move_label(w, f), "",
		Color(0, 0, 0, 0), _rank_number(i + 1, mine), AthleteKit.form(w, f)))


## Peso por peso: os 15 melhores de todas as categorias do sexo escolhido (Rankings.p4p).
func _p4p(c: VBoxContainer, w: GameWorld) -> void:
	var lst := Rankings.p4p(w, _sex)
	if lst.is_empty():
		c.add_child(UIKit.state_block("empty", "Lista vazia", "Ninguém com cartel para entrar no peso por peso ainda."))
		return
	c.add_child(UIKit.label("Os %d melhores do %s, de todas as categorias." % [lst.size(), Promotions.top_short()], "Small", true))
	for i in lst.size():
		var f := w.fighter(int(lst[i]))
		if f == null:
			continue
		var mine := w.is_user_fighter(f)
		var champ := w.rank_of(f) == 0
		var line := "%s · %s" % [Matchmaker.division_title(f.division), f.record_text()]
		if not champ:
			line = "#%d %s" % [w.rank_of(f), line]
		var col := UIColors.ACCENT if mine else (UIColors.GOLD if champ else Color(0, 0, 0, 0))
		c.add_child(FightKit.fighter_row(w, f, func(): _open(w, f, null), line, col, "", null, "", Color(0, 0, 0, 0), _rank_number(i + 1, mine)))


## 3.31: o cinturão BMF, fora das categorias: o dono, a próxima luta que vale o título e a linhagem.
func _bmf(c: VBoxContainer, w: GameWorld) -> void:
	c.add_child(UIKit.label("Título simbólico do lutador mais casca-grossa. Não é de categoria e não mexe no ranking: vale em lutas de cinco rounds escolhidas pelo espetáculo.", "Small", true))
	var h := Bmf.holder(w)
	if h != null:
		var line := "%s · %s" % [Matchmaker.division_title(h.division), h.record_text()]
		var since := int(w.bmf.get("since", 0))
		if since != 0:
			line += " · desde %d" % int(GameWorld.date_of(since)["year"])
		c.add_child(FightKit.fighter_row(w, h, func(): _open(w, h, null), line, UIColors.GOLD))
	else:
		c.add_child(UIKit.state_block("empty", "Cinturão vago", "A liga junta dois nomes populares dos leves ou dos meio-médios para a disputa."))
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


## Cabeçalho da tabela, como a página de rankings do site: posição, atleta e movimento.
func _rank_head() -> HBoxContainer:
	var h := UIKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pos := UIKit.label(I18n.t("Pos"), "Caps")
	pos.custom_minimum_size.x = 44
	pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(pos)
	var who := UIKit.label(I18n.t("Atleta"), "Caps")
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(who)
	var mov := UIKit.label(I18n.t("Mov. / nível"), "Caps")
	mov.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(mov)
	return h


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
	return RankMovement.make(w, f, 20)


func _open(w: GameWorld, f: Fighter, challenger: Fighter) -> void:
	if challenger != null and not w.is_user_fighter(f):
		UIManager.push("challenge", {"mine": challenger.id, "target": f.id})
	else:
		UIManager.push("fighter", {"id": f.id})
