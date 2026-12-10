extends BaseScreen
## Academia: identidade e reputação, a estrutura (a maquete que cresce e as obras), caixa e
## lançamentos, staff contratado, opções e sair.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Academia"


func refresh() -> void:
	var w := world()
	var t := w.user_team()
	screen_subtitle = t.name
	UIManager.refresh_chrome()
	var c := reset()
	var id := UIKit.card("CardHighlight", UITokens.S2)
	var h := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.team = t
	badge.custom_minimum_size = Vector2(112, 112)
	h.add_child(badge)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(t.name, "Section", true))
	v.add_child(UIKit.label("%s · %s" % [t.city, DataDB.nation_name(t.nation)], "Small"))
	var st := StarsView.new()
	st.star_size = 20
	st.stars = StarsView.from_value(t.reputation)
	v.add_child(st)
	v.add_child(UIKit.label(_rep_text(t.reputation), "Small"))
	v.add_child(UIKit.colored(Facilities.spec_name(Facilities.spec(t)), UIColors.ACCENT, "Caps"))
	h.add_child(v)
	id.add_child(h)
	id.add_child(UIKit.button("Refazer o logo", "TextButton", func(): UIManager.push("gym_logo"), "swap"))
	c.add_child(UIKit.card_panel(id))
	_structure(w, t, c)
	_spec_card(w, t, c)
	# Finanças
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
	fh.add_child(UIKit.pill(("+" if net > 0.0 else "") + Fmt.money(net) + " por semana", UIColors.GREEN if net >= 0.0 else UIColors.RED))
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
	var biz_n := Business.offers(w).size()
	fin.add_child(UIKit.button(("Negócios · %s" % Fmt.plural(biz_n, "proposta", "propostas")) if biz_n > 0 else "Negócios", "PrimaryButton" if biz_n > 0 else "GhostButton", func(): UIManager.push("business")))
	c.add_child(UIKit.card_panel(fin))
	# Staff
	var sc := UIKit.card("Card", UITokens.S1)
	sc.add_child(UIKit.label("Staff", "Section"))
	if t.staff.is_empty():
		sc.add_child(UIKit.label("Sem técnicos, o treino rende pouco.", "Muted", true))
		sc.add_child(UIKit.button("Ver candidatos", "GhostButton", func(): UIManager.switch_area("market")))
	for s: Dictionary in t.staff:
		var sid := int(s["id"])
		if String(s["role"]) == "assistente":
			sc.add_child(StaffRow.make(w, s, func(): UIManager.push("assistant")))
			sc.add_child(UIKit.label(StaffMarket.role_name("assistente"), "Caps"))
			continue
		var row := StaffRow.make(w, s, func():
			UIManager.confirm("Dispensar %s?" % String(s["name"]), "Custa duas semanas de salário.", "Dispensar", func():
				StaffMarket.fire(w, sid)
				GameManager.save_now()
				UIManager.refresh_chrome()
				refresh()))
		sc.add_child(row)
		var role := UIKit.label(StaffMarket.role_name(String(s["role"])), "Caps")
		role.tooltip_text = Crew.pers_desc(s)
		role.mouse_filter = Control.MOUSE_FILTER_PASS
		sc.add_child(role)
	c.add_child(UIKit.card_panel(sc))
	# Clima da comissão e o programa antidoping da casa.
	var cc := CareerKit.crew_card(w)
	if cc != null:
		c.add_child(cc)
	var dp := CareerKit.dope_program_card(w, refresh)
	if dp != null:
		c.add_child(dp)
	var menu := UIKit.menu_group([
		UIKit.menu_row("user", "Assistente", "", func(): UIManager.push("assistant")),
		UIKit.menu_row("gear", "Opções", "", func(): UIManager.push("settings")),
		UIKit.menu_row("save", "Salvar e sair", "", func():
			SessionHook.open(world(), func(): UIManager.goto("menu"))),
	])
	c.add_child(menu)
	columnize(c, 1, 2, 1)
	TutorialKit.tip(self, "gym")


## Estrutura: a maquete da academia e as cinco partes, cada uma com o nível, o que faz agora e a
## próxima obra (preço e semanas). Uma obra por vez.
func _structure(w: GameWorld, t: Team, c: VBoxContainer) -> void:
	var card := UIKit.card("Card", UITokens.S1)
	var hh := UIKit.hbox(8)
	var ht := UIKit.label("Estrutura", "Section")
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	hh.add_child(UIKit.label("%s · %d/%d" % [Facilities.tier_name(t), Facilities.total(t), Facilities.MAX_TOTAL], "Caps"))
	card.add_child(hh)
	var gv := GymView.new()
	gv.team = t
	card.add_child(gv)
	var ob := t.works
	for key: String in Facilities.KEYS:
		var lv := Facilities.level(t, key)
		var row := UIKit.hbox(UITokens.S2)
		var info := UIKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Nome em cima, nível (marcas e nome do nível) embaixo: tudo quebra linha, então o botão
		# da obra nunca precisa encolher o preço.
		info.add_child(UIKit.label(Facilities.part_name(key), "Body", true))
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
				UIManager.confirm("Obra: %s?" % Facilities.level_name(key, nxt), "Custa %s, leva %s e aumenta a manutenção em %s por semana." % [Fmt.money(Facilities.cost(key, nxt)), Fmt.plural(Facilities.weeks(key, nxt), "semana", "semanas"), Fmt.money(more)], "Começar a obra", func():
					var err := Facilities.start(w, key)
					if err != "":
						UIManager.toast(err, UIColors.RED)
					else:
						Sfx.play("sign", -6.0)
						UIManager.toast("Obra começou: %s." % Facilities.level_name(key, nxt).to_lower(), UIColors.GREEN)
						GameManager.save_now()
					UIManager.refresh_chrome()
					refresh()))
			b.disabled = why != ""
			if why != "":
				b.tooltip_text = why
			row.add_child(b)
		card.add_child(row)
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
