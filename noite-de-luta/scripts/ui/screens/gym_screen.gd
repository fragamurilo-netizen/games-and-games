extends BaseScreen
const MenuKit := preload("res://scripts/ui/career_menu.gd")
## Academia. Os painéis conservam o contexto ao abrir uma ficha e voltar.
const Hall := preload("res://scripts/ui/components/gym_hall.gd")
const CashBoard := preload("res://scripts/ui/cash_board.gd")
const CoachUI := preload("res://scripts/ui/coaching_ui.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
var _tab := "casa"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Academia")
	_tab = String(p.get("tab", "casa"))


func _select(key: String) -> void:
	_tab = key
	params["tab"] = key
	set_meta(&"scroll_y", 0)
	refresh()
	scroll().scroll_vertical = 0


func refresh() -> void:
	var w := world()
	var t := w.user_team()
	screen_subtitle = t.name
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	sections([["casa", I18n.t("Casa")], ["treino", I18n.t("Treino")],
		["staff", I18n.t("Comissão")], ["sede", I18n.t("Sede")], ["fin", I18n.t("Caixa")]], _tab, func(k: String):
			_tab = k
			params["tab"] = k
			set_meta(&"scroll_y", 0)
			refresh())
	match _tab:
		"treino":
			CoachUI.training(w, c, _select)
		"staff":
			CoachUI.staff(w, c, _select)
		"sede":
			_building(w, t, c)
		"fin":
			_finances(w, t, c)
		_:
			_home(w, t, c)
			TutorialKit.tip(self, "gym")
	columnize(c, 1, 2, 1 if _tab == "casa" else 0)


func _identity(t: Team, id: VBoxContainer) -> void:
	var h := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.team = t
	badge.custom_minimum_size = Vector2(112, 112)
	h.add_child(badge)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.fit_font(UIKit.label(t.name, "Screen"), UITokens.F_BODY))
	v.add_child(UIKit.fit_font(UIKit.label("%s · %s" % [t.city, DataDB.nation_name(t.nation)], "Small"), 18))
	var st := StarsView.new()
	st.star_size = 20
	st.stars = StarsView.from_value(t.reputation)
	v.add_child(st)
	v.add_child(UIKit.label(_rep_text(t.reputation), "Small", true))
	v.add_child(UIKit.colored(Facilities.spec_name(Facilities.spec(t)), UIColors.ACCENT, "Caps"))
	h.add_child(v)
	id.add_child(h)


func _home(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	var hall := Hall.new()
	hall.name = "GymHall"
	hall.setup(w, _select)
	c.add_child(hall)
	for key in ["talk", "spar"]:
		if params.has(key):
			var target := int(params[key])
			params.erase(key)
			hall.visit.call_deferred(key, target)
	c.add_child(UIKit.ink_card(func(id: VBoxContainer):
		ArenaArt.house(id.get_parent(), t, true)
		_identity(t, id)
		id.add_child(UIKit.separator())
		var strip := UIKit.hbox(8)
		var net := Career.weekly_net(w)
		for item: Array in [[str(Career.students(w)), I18n.t("Alunos")],
				["%d/%d" % [Coach.active(t), Facilities.lesson_slots(t)], I18n.t("Individuais")],
				[("+" if net > 0.0 else "") + Fmt.money(net), I18n.t("Por semana")]]:
			var tile := UIKit.vbox(0)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.add_child(UIKit.fit_font(UIKit.label(item[0], "H2"), 20))
			tile.add_child(UIKit.label(item[1], "Caps"))
			strip.add_child(tile)
		id.add_child(strip)))
	var place := I18n.t("Sede e obras")
	if not t.works.is_empty():
		place = I18n.t("Obra · %d sem.") % int(t.works.left)
	var cols := UILayout.columns_for(content_width(), 2)
	c.add_child(MenuKit.grid([
		["home", place, _select.bind("sede"), I18n.t("Estrutura e especialidade")],
		["money", I18n.t("Negócios"), UIManager.push.bind("business")],
		["user", I18n.t("Assistente"), UIManager.push.bind("assistant")],
		["swap", I18n.t("Refazer o logo"), UIManager.push.bind("gym_logo")],
		["gear", I18n.t("Opções"), UIManager.push.bind("settings")],
		["save", I18n.t("Salvar e sair"), _save_exit],
	], content_width() / cols - (20 if cols > 1 else 0)))


func _save_exit() -> void:
	SessionHook.open(world(), func(): UIManager.goto("menu"))


func _building(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	if not t.works.is_empty():
		var key := String(t.works.key)
		var weeks := Facilities.weeks(key, int(t.works.to))
		var work := UIKit.card("Card", 8)
		work.add_child(UIKit.label(I18n.t("Em obra · %s") % Facilities.level_name(key, int(t.works.to)), "H3", true))
		work.add_child(UIKit.bar(weeks - int(t.works.left), weeks, UIColors.ACCENT))
		work.add_child(UIKit.label(I18n.t("Entrega prevista na semana de %s") % GameWorld.week_short(w.week + int(t.works.left)), "Small"))
		c.add_child(UIKit.card_panel(work))
	_structure(w, t, c)
	_spec_card(w, t, c)
	var dp := CareerKit.dope_program_card(w, refresh)
	if dp != null:
		c.add_child(dp)


func _finances(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	var board := CashBoard.new()
	board.setup(w)
	c.add_child(board)
	var fin := UIKit.card("Card", UITokens.S1)
	var net := Career.weekly_net(w)
	var sp := Season.sponsor(w)
	var cls_in := Business.classes_fees(w)
	var cls_out := Business.classes_wages(w)
	var shop := Business.store_income(w)
	var brand := Business.sponsor_weekly(w)
	var income := Career.tuition(w) + Career.athlete_fees(w) + Career.sponsor_commission(w) + Career.publi_commission(w) + sp + cls_in + shop + brand
	var costs := Career.upkeep(w) + t.weekly_wages() + cls_out + Doping.program_cost(w)
	var fh := UIKit.hbox(8)
	var ft := UIKit.label("Finanças", "Section")
	ft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(ft)
	fh.add_child(UIKit.status_pill(("+" if net > 0.0 else "") + Fmt.money(net) + " por semana", net >= 0.0))
	fin.add_child(fh)
	var tiles := UIKit.hbox(0)
	for it: Array in [[Fmt.money(t.balance), "Caixa", UIColors.RED if t.balance < 0.0 else Color(0, 0, 0, 0)],
			["+" + Fmt.money(income), "Entra por semana", UIColors.GREEN], [Fmt.money(-costs), "Sai por semana", UIColors.RED]]:
		var tile := UIKit.stat_tile(String(it[0]), String(it[1]), it[2])
		for l in tile.find_children("*", "Label", true, false):
			if (l as Label).theme_type_variation == &"Stat":
				(l as Label).add_theme_font_size_override(&"font_size", UITokens.F_SECTION)
		tiles.add_child(tile)
	fin.add_child(tiles)
	fin.add_child(UIKit.separator())
	fin.add_child(UIKit.kv("Mensalidades (%s)" % Fmt.plural(Career.students(w), "aluno", "alunos"), "+" + Fmt.money(Career.tuition(w)), UIColors.GREEN))
	var af := Career.athlete_fees(w)
	if af > 0.0:
		fin.add_child(UIKit.kv("Mensalidades dos atletas", "+" + Fmt.money(af), UIColors.GREEN))
	var spc := Career.sponsor_commission(w)
	if spc > 0.0:
		fin.add_child(UIKit.kv("Comissão nos patrocínios dos atletas", "+" + Fmt.money(spc), UIColors.GREEN))
	var pbc := Career.publi_commission(w)
	if pbc > 0.0:
		fin.add_child(UIKit.kv("Comissão nas publis dos atletas", "+" + Fmt.money(pbc), UIColors.GREEN))
	if sp > 0.0:
		fin.add_child(UIKit.kv("Patrocínio do comércio local", "+" + Fmt.money(sp), UIColors.GREEN))
	if brand > 0.0:
		fin.add_child(UIKit.kv("Patrocínio: %s" % String(Business.sponsor(w)["name"]), "+" + Fmt.money(brand), UIColors.GREEN))
	if cls_in > 0.0:
		fin.add_child(UIKit.kv("Mensalidades das turmas (%s)" % Fmt.plural(Business.total_class_students(w), "aluno", "alunos"), "+" + Fmt.money(cls_in), UIColors.GREEN))
	if shop > 0.0:
		fin.add_child(UIKit.kv("Vendas da loja", "+" + Fmt.money(shop), UIColors.GREEN))
	var fu := Facilities.upkeep(t)
	fin.add_child(UIKit.kv("Aluguel e despesas", Fmt.money(-(Career.upkeep(w) - fu))))
	if fu > 0.0:
		fin.add_child(UIKit.kv("Manutenção da estrutura", Fmt.money(-fu)))
	fin.add_child(UIKit.kv("Salários do staff", Fmt.money(-t.weekly_wages())))
	if Doping.program_cost(w) > 0.0:
		fin.add_child(UIKit.kv("Programa antidoping", Fmt.money(-Doping.program_cost(w))))
	if cls_out > 0.0:
		fin.add_child(UIKit.kv("Professores das turmas", Fmt.money(-cls_out)))
	var want := Career.student_demand(w)
	var room := Career.student_capacity(w)
	if want > room:
		fin.add_child(UIKit.colored("%d querem treinar aqui, a casa atende %d. Falta staff." % [want, room], UIColors.ORANGE, "Small", true))
	elif room - want >= 40 and net < 0.0 and not t.staff.is_empty():
		fin.add_child(UIKit.colored("A casa atende %d, só %d querem treinar aqui. Sobra staff." % [room, want], UIColors.ORANGE, "Small", true))
	if t.balance < 0.0:
		var lim := Career.debt_limit(w)
		fin.add_child(UIKit.colored("Caixa negativo paga juros toda semana. Passando de %s de dívida, os salários atrasam e o staff começa a sair." % Fmt.money(lim), UIColors.RED if -t.balance >= lim * 0.6 else UIColors.ORANGE, "Small", true))
	var recent := t.ledger.slice(maxi(0, t.ledger.size() - 5))
	recent.reverse()
	if not recent.is_empty():
		fin.add_child(UIKit.label("Últimos lançamentos", "Caps"))
		for e: Dictionary in recent:
			var val := float(e["value"])
			fin.add_child(UIKit.kv(String(e["label"]), ("+" if val > 0 else "") + Fmt.money(val), UIColors.GREEN if val > 0 else UIColors.MUTED))
	if not recent.is_empty():
		fin.add_child(UIKit.button("Abrir extrato", "GhostButton", func():
			var sheet := UIKit.vbox(10)
			sheet.add_child(UIKit.section_header("Extrato", "Fechar", UIManager.close_modal))
			sheet.add_child(CashBoard.ledger(t))
			UIManager.show_modal(sheet, true)))
	var biz_n := Business.offers(w).size()
	fin.add_child(UIKit.button(("Negócios · %s" % Fmt.plural(biz_n, "proposta", "propostas")) if biz_n > 0 else "Negócios", "InkButton" if biz_n > 0 else "GhostButton", func(): UIManager.push("business")))
	c.add_child(UIKit.card_panel(fin))


## Estrutura: a maquete da academia e as oito partes, cada uma com o nível, o que faz agora e a
## próxima obra (preço e semanas). Uma obra por vez.
func _structure(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	var card := UIKit.card("Card", UITokens.S1)
	var hh := UIKit.hbox(8)
	var ht := UIKit.label("Estrutura", "Section")
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	hh.add_child(UIKit.label("%d / %d" % [Facilities.total(t), Facilities.MAX_TOTAL], "Caps"))
	card.add_child(UIKit.label(Facilities.tier_name(t), "Caps"))
	card.add_child(hh)
	card.add_child(UIKit.bar(Facilities.total(t), Facilities.MAX_TOTAL, UIColors.ACCENT, 6))
	var gv := GymView.new()
	gv.team = t
	card.add_child(gv)
	var ob := t.works
	for key: String in Facilities.KEYS:
		card.add_child(UIKit.separator())
		var lv := Facilities.level(t, key)
		var row := UIKit.hbox(UITokens.S2)
		var info := UIKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Nome em cima, nível (marcas e nome do nível) embaixo: tudo quebra linha, então o botão
		# da obra nunca precisa encolher o preço.
		info.add_child(UIKit.label(Facilities.part_name(key), "H3", true))
		var lvl_row := UIKit.hbox(8)
		lvl_row.add_child(_pips(lv))
		var ln := UIKit.label(Facilities.level_name(key, lv), "Small", true)
		ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lvl_row.add_child(ln)
		info.add_child(lvl_row)
		# O efeito só aparece quando a parte já faz alguma coisa; no nível zero vira dica ao tocar.
		if lv > 0:
			info.add_child(UIKit.colored(Facilities.effect_text(t, key), UIColors.ACCENT, "Small", true))
		else:
			info.tooltip_text = Facilities.effect_text(t, key)
			info.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(info)

		if String(ob.get("key", "")) == key:
			row.add_child(UIKit.colored("Em obra · %s" % Fmt.plural(int(ob["left"]), "semana", "semanas"), UIColors.GOLD, "Small"))
		elif lv < Facilities.MAX:
			var nxt := lv + 1
			var why := Facilities.block_reason(w, key)
			var b := UIKit.button("%s · %d sem." % [Fmt.money(Facilities.cost(key, nxt)), Facilities.weeks(key, nxt)], "GhostButton", func():
				var more := Facilities.upkeep_of(key, nxt) - Facilities.upkeep_of(key, lv)
				UIManager.confirm(I18n.t("Construir %s?") % Facilities.level_name(key, nxt), Facilities.upgrade_text(key, nxt) + "\n" + I18n.t("Custa %s, leva %s e aumenta a manutenção em %s por semana.") % [Fmt.money(Facilities.cost(key, nxt)), Fmt.plural(Facilities.weeks(key, nxt), "semana", "semanas"), Fmt.money(more)], "Começar a obra", func():
					var err := Facilities.start(w, key)
					if err != "":
						UIManager.toast(err, UIColors.RED)
					else:
						Sfx.play("sign", -6.0)
						UIManager.toast("Obra começou: %s." % Facilities.level_name(key, nxt).to_lower(), UIColors.GREEN)
						GameManager.save_now()
					UIManager.refresh_chrome()
					refresh()))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.disabled = why != ""
			if why != "":
				b.tooltip_text = why
			row.add_child(b)
		card.add_child(row)
		if lv < Facilities.MAX:
			var next := UIKit.hbox(UITokens.S1)
			next.add_child(UIKit.icon_rect("up", 24, UIColors.MUTED))
			next.add_child(UIKit.label(Facilities.upgrade_text(key, lv + 1), "Small", true))
			card.add_child(next)
	c.add_child(UIKit.card_panel(card))


## Especialidade da casa: o que a academia ensina melhor.
func _spec_card(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Especialidade da casa", "Section"))
	var cur := Facilities.spec(t)
	var items: Array = []
	for k: String in Facilities.SPEC_ORDER:
		items.append([k, Facilities.spec_name(k), String(Facilities.SPECS[k]["help"])])
	card.add_child(UIKit.option_grid(items, cur, func(k: String):
		if k == Facilities.spec(t):
			return
		var first := not t.facilities.has("_spec_left")
		var go := func():
			var err := Facilities.set_spec(w, k)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				Sfx.play("sign", -6.0)
				UIManager.toast("A casa agora é %s." % Facilities.spec_name(k).to_lower(), UIColors.GREEN)
				GameManager.save_now()
			UIManager.refresh_chrome()
			refresh()
		if first:
			go.call()
		else:
			UIManager.confirm("Mudar para %s?" % Facilities.spec_name(k).to_lower(), "Custa %s e a casa leva %s para pegar o jeito novo." % [Fmt.money(Facilities.SPEC_COST), Fmt.plural(Facilities.SPEC_WEEKS, "semana", "semanas")], "Mudar", go), 1))
	var left := Facilities.spec_settling(t)
	if left > 0:
		card.add_child(UIKit.colored("Pegando o jeito: rende metade por mais %s." % Fmt.plural(left, "semana", "semanas"), UIColors.ORANGE, "Small", true))
	var parts: PackedStringArray = []
	for g: Array in [["st", "trocação"], ["wr", "wrestling"], ["jj", "jiu-jítsu"], ["ph", "físico"]]:
		var k2 := Facilities.spec_k(t, String(g[0]))
		if absf(k2 - 1.0) >= 0.01:
			parts.append("%s %+d%%" % [String(g[1]), int(round((k2 - 1.0) * 100.0))])
	if not parts.is_empty():
		card.add_child(UIKit.label("Treino: " + ", ".join(parts) + ".", "Small", true))
	c.add_child(UIKit.card_panel(card))


## Nível da parte em três quadradinhos (cheios até o nível).
func _pips(lv: int) -> Control:
	var h := UIKit.hbox(3)
	for i in Facilities.MAX:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(12, 12)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.color = UIColors.GOLD if i < lv else UIColors.LINE
		h.add_child(r)
	return h


func _rep_text(r: float) -> String:
	if r < 20:
		return "Desconhecida: só amadores atendem"
	if r < 40:
		return "Notada no regional"
	if r < 60:
		return "Respeitada pelos profissionais"
	if r < 80:
		return "Uma das grandes"
	return "Referência mundial"
