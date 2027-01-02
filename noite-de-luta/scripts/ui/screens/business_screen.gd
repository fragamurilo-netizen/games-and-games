extends BaseScreen
## Negócios: o dinheiro da academia fora das bolsas. A conta da semana impressa no alto; embaixo, o preço da
## mensalidade e uma linha para cada coisa que rende ou custa. Os termos ficam na folha que a linha abre.
## Regras em Business e HouseMoney.
const HouseKit := preload("res://scripts/ui/house_kit.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Negócios"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = I18n.t(HouseKit.House.pulse_name(w))
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", 22)
	var page := beside(_bill(w), 0.72)
	if w.role == "empresario":
		var debt := HouseKit.debt(w, _done)
		if debt != null:
			page.add_child(debt)
	page.add_child(_price(w))
	if w.role == "empresario":
		page.add_child(HouseKit.fights(w, _done))
	page.add_child(_sponsor(w))
	page.add_child(_classes(w))
	var sem := _seminars(w)
	if sem != null:
		page.add_child(sem)


static func signed(v: float) -> String:
	return ("+" if v >= 0.0 else "") + Fmt.money(v)


## A conta da semana: cada fonte em uma linha e a soma no pé. O que não existe ainda não aparece.
func _bill(w: GameWorld) -> Control:
	var rows := [[I18n.t("Mensalidades"), signed(Career.tuition(w))]]
	var classes := Business.classes_fees(w) - Business.classes_wages(w)
	var store := Business.store_income(w)
	var brand := Business.sponsor_weekly(w)
	for it: Array in [[I18n.t("Turmas"), classes], [I18n.t("Loja"), store], [I18n.t("Patrocínio"), brand]]:
		if absf(it[1]) >= 1.0:
			rows.append([it[0], signed(it[1])])
	rows.append([I18n.t("Total"), signed(Career.tuition(w) + Business.net(w))])
	var v := UIKit.vbox(0)
	if HubKit.wide():
		v.add_child(HubKit.sized(CoverPoster.make(HouseKit.House.pulse_name(w), "academia", I18n.t("A academia hoje"))))
		v.add_child(UIKit.gap(UITokens.S2))
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Por semana"), [""], rows).bill()))
	return v


func _done(err: String, ok_text: String = "") -> void:
	if err != "":
		UIManager.toast(err, UIColors.RED)
		return
	Sfx.play("coins", -6.0)
	if ok_text != "":
		UIManager.toast(ok_text, UIColors.GREEN)
	GameManager.save_now()
	UIManager.refresh_chrome()
	refresh()


static func group(title: String, rows: Array) -> VBoxContainer:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(title))
	for row: Control in rows:
		v.add_child(row)
	return v


## Mensalidade: três preços; embaixo, quantos alunos ficam e quanto entra com o que está escolhido.
func _price(w: GameWorld) -> Control:
	var v := UIKit.vbox(2)
	var items := []
	for p: String in Business.PRICE_ORDER:
		items.append([p, I18n.tc("mensalidade", String(Business.PRICES[p]["name"]))])
	v.add_child(OptionRow.pick(I18n.t("Mensalidade"), items, Business.price(w), func(k: String):
		Business.set_price(w, k)
		GameManager.save_now()
		refresh.call_deferred()))
	var words := Fmt.plural(int(Career.students(w)), "aluno", "alunos")
	var dem := Career.student_demand(w)
	var cap := Career.student_capacity(w)
	if dem > cap:
		words = I18n.t("%s. Há fila: %d querem treinar e cabem %d.") % [words, dem, cap]
	v.add_child(UIKit.label(words, "Small", true))
	return v


## O patrocínio da academia: a marca atual e as propostas na mesa.
func _sponsor(w: GameWorld) -> Control:
	var rows := []
	var s := Business.sponsor(w)
	if not s.is_empty():
		var left := int(s.until) - w.week + 1
		rows.append(ProgrammeLine.say(String(s.name), signed(Business.receipt(w, s)), _brand_sheet.bind(w, s), I18n.t("Até %s") % GameWorld.week_short(int(s.until)) if left > 0 else "", UIColors.GREEN))
		if s.has("next"):
			rows.append(ProgrammeLine.say(String(s.next.name), signed(Business.receipt(w, s.next)), _brand_sheet.bind(w, s.next), I18n.t("A partir de %s") % GameWorld.week_short(int(s.next.start)), UIColors.GREEN))
	var open := Business.offers(w).filter(func(offer: Dictionary) -> bool: return int(offer.expires) >= w.week)
	for o: Dictionary in open:
		rows.append(ProgrammeLine.say(I18n.t("Proposta da %s") % String(o.name), signed(Business.receipt(w, o)), _offer_sheet.bind(w, o), I18n.t("%s. Responder até %s") % [Fmt.plural(int(o.weeks), "semana", "semanas"), GameWorld.week_short(int(o.expires))], UIColors.GREEN))
	if rows.is_empty():
		rows.append(UIKit.label(I18n.t("Nenhuma marca na mesa. Nome e vitórias chamam patrocínio."), "Small", true))
	elif not open.is_empty():
		rows.append(ProgrammeLine.say(I18n.t("Recusar as propostas"), "", func():
			UIManager.confirm(I18n.t("Recusar as propostas?"), "", I18n.t("Recusar"), func():
				Business.decline_offers(w)
				_done(""))))
	return group(I18n.t("Patrocínio"), rows)


func _brand_sheet(w: GameWorld, s: Dictionary) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(String(s.name), "Title", true))
	var start := maxi(w.week, int(s.get("start", w.week)))
	var left := int(s.until) - start + 1
	v.add_child(DuelSheet.facts([
		[I18n.t("Ramo"), I18n.t(String(s.kind))],
		[I18n.t("Acordo"), I18n.t(Business.deal_name(s))],
		[I18n.t("Por semana"), signed(Business.receipt(w, s)), UIColors.GREEN],
		[I18n.t("Por vitória da equipe"), signed(float(s.bonus)) if float(s.get("bonus", 0.0)) > 0.0 else "", UIColors.GREEN],
		[I18n.t("Parcelas a vencer"), str(left)],
		[I18n.t("Ainda entra"), Fmt.money(left * Business.receipt(w, s))],
		[I18n.t("Já adiantado"), Fmt.money(s.upfront) if float(s.get("upfront", 0.0)) > 0.0 else ""]]))
	UIManager.show_modal(v, true)


## A proposta inteira: o que ela paga e as duas maneiras de receber.
func _offer_sheet(w: GameWorld, o: Dictionary) -> void:
	var quote := Business.sponsor_quote(w, o, true)
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(String(o.name), "Title", true))
	v.add_child(DuelSheet.facts([
		[I18n.t("Ramo"), I18n.t(String(o.kind))],
		[I18n.t("Acordo"), I18n.t(Business.deal_name(o))],
		[I18n.t("Duração"), Fmt.plural(int(o.weeks), "semana", "semanas")],
		[I18n.t("Por vitória da equipe"), signed(float(o.bonus)) if float(o.get("bonus", 0.0)) > 0.0 else "", UIColors.GREEN]]))
	var rows := UIKit.vbox(0)
	rows.add_child(AnswerRow.make(I18n.t("Receber por semana"), I18n.t("Total de %s até o fim.") % Fmt.money(float(quote.total) + float(quote.fee)), _accept.bind(w, o, false), [], signed(Business.receipt(w, o))))
	rows.add_child(AnswerRow.make(I18n.t("Receber uma parte hoje"), I18n.t("Entram %s agora e depois %s por semana. O adiantamento custa %s.") % [Fmt.money(quote.upfront), Fmt.money(quote.net), Fmt.money(quote.fee)], _accept.bind(w, o, true), [], signed(float(quote.upfront))))
	v.add_child(rows)
	if not Business.sponsor(w).is_empty():
		v.add_child(UIKit.label(I18n.t("O contrato atual será cumprido até o fim."), "Small", true))
	UIManager.show_modal(v, true)


func _accept(w: GameWorld, offer: Dictionary, advance: bool) -> void:
	var terms := Business.sponsor_quote(w, offer, advance)
	var text := "De %s a %s, %s por semana. Total de %s com o estúdio atual, sem contar bônus." % [GameWorld.week_short(terms.start), GameWorld.week_short(terms.until), Fmt.money(terms.net), Fmt.money(terms.total)]
	if advance:
		text += " Você recebe %s hoje, já com o desconto de %s." % [Fmt.money(terms.upfront), Fmt.money(terms.fee)]
	UIManager.confirm("Assinar com %s?" % String(offer.name), text, "Assinar", func():
		UIManager.close_all_modals()
		if Business.accept_offer(w, offer, advance):
			_done("", "Patrocínio fechado.")
		else:
			UIManager.toast("Esta proposta perdeu a validade.", UIColors.RED)
			refresh())


## As turmas além da de MMA e a loja: o que já rende e o que dá para abrir. Abrir e fechar pedem confirmação,
## porque a linha continua no mesmo lugar e o dinheiro da abertura não volta.
func _classes(w: GameWorld) -> Control:
	var rows := []
	for k: String in Business.CLASS_ORDER:
		var key := k
		var title := I18n.t(String((Business.CLASSES[k] as Dictionary)["name"]))
		var net := Business.class_net(w, k, true)
		var money := signed(net)
		if Business.class_open(w, k):
			rows.append(ProgrammeLine.say(title, money, func():
				UIManager.confirm(I18n.t("Fechar a turma de %s?") % title, I18n.t("O valor pago para abrir não volta."), I18n.t("Fechar turma"), func():
					Business.close_class(w, key)
					_done(""), true), Fmt.plural(Business.class_students(w, k), "aluno", "alunos"), UIColors.GREEN if net > 0.0 else UIColors.RED))
			continue
		var cost := Fmt.money(float((Business.CLASSES[k] as Dictionary)["setup"]))
		rows.append(ProgrammeLine.say(title, cost, func():
			UIManager.confirm(I18n.t("Abrir a turma de %s?") % title, I18n.t("Custa %s agora. Com a procura de hoje, o saldo é de %s por semana.") % [cost, money], I18n.t("Abrir"), func():
				_done(Business.open_class(w, key), "Turma aberta.")), I18n.t("Abrir rende cerca de %s por semana") % Fmt.money(net) if net > 0.0 else I18n.t("Hoje daria prejuízo"), UIColors.MUTED))
	rows.append(_store(w))
	return group(I18n.t("Turmas e loja"), rows)


func _store(w: GameWorld) -> Control:
	var l := Business.store_level(w)
	var income := Business.store_income(w)
	var title := I18n.t(String((Business.STORE[l] as Array)[0]))
	if l + 1 >= Business.STORE.size():
		return ProgrammeLine.say(title, signed(income), Callable(), "", UIColors.GREEN)
	var nxt := I18n.t(String((Business.STORE[l + 1] as Array)[0]))
	var cost := Fmt.money(Business.store_next_cost(w))
	var ask := func():
		UIManager.confirm("%s?" % nxt, I18n.t("Custa %s agora e rende cerca de +%s por semana.") % [cost, Fmt.money(Business.store_income(w, l + 1))], I18n.t("Abrir"), func():
			_done(Business.upgrade_store(w), "Loja aberta."))
	var sub := I18n.t("%s por %s") % [nxt, cost]
	if l == 0:
		return ProgrammeLine.say(nxt, cost, ask, I18n.t("Abrir rende cerca de %s por semana") % Fmt.money(Business.store_income(w, 1)), UIColors.MUTED)
	return ProgrammeLine.say(title, signed(income), ask, sub, UIColors.GREEN)


## Seminários: quem tem nome e quanto cada um rende, ou por que não dá agora.
func _seminars(w: GameWorld) -> Control:
	var lst: Array = w.user_fighters().filter(func(f: Fighter) -> bool: return f.is_pro())
	if lst.is_empty():
		return null
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	var rows := []
	for f: Fighter in lst.slice(0, 6):
		var why := Business.seminar_block(w, f)
		var row := PaperRow.of(w, f, _seminar.bind(w, f) if why == "" else Callable())
		row.under = I18n.t(why)
		row.side = signed(Business.seminar_fee(f)) if why == "" else ""
		rows.append(row)
	return PaperSheet.list(I18n.t("Seminários"), rows)


func _seminar(w: GameWorld, f: Fighter) -> void:
	UIManager.confirm(I18n.t("Marcar um seminário com %s?") % f.short_name(), I18n.t("A academia recebe %s.") % Fmt.money(Business.seminar_fee(f)), I18n.t("Marcar"), func():
		_done("", String(Business.seminar(w, f)["text"])))
