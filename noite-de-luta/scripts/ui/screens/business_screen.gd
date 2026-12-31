extends BaseScreen
const HouseKit := preload("res://scripts/ui/house_kit.gd")
## Negócios: o dinheiro da academia fora das bolsas. O preço da mensalidade (com a prévia de
## cada um), as turmas além da de MMA, o patrocínio da academia (a marca atual ou as propostas),
## a loja e os seminários com quem tem nome. No alto, a dívida herdada e o que as lutas rendem.
## Regras em Business e HouseMoney.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Negócios"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var t := w.user_team()
	var net := Career.tuition(w) + Business.net(w)
	screen_subtitle = ("+%s/sem" if net >= 0.0 else "%s/sem") % Fmt.money(net)
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(_summary(w, net))
	if w.role == "empresario":
		var debt := HouseKit.debt(w, _done)
		if debt != null:
			c.add_child(debt)
		c.add_child(HouseKit.fights(w, _done))
	c.add_child(_price(w))
	c.add_child(_sponsor(w))
	c.add_child(_classes(w, t))
	c.add_child(_store(w))
	var sem := _seminars(w)
	if sem != null:
		c.add_child(sem)
	columnize(c, 1, 2)


## 4.34: o resumo no alto. Antes era preciso somar os cartões para saber quanto entra por semana.
func _summary(w: GameWorld, net: float) -> Control:
	var card := UIKit.card("CardHighlight", UITokens.S1)
	var tiles := UIKit.hbox(0)
	tiles.add_child(UIKit.stat_tile("+" + Fmt.money(Career.tuition(w)), "Mensalidades"))
	var side := Business.net(w)
	tiles.add_child(UIKit.stat_tile(("+" if side >= 0.0 else "") + Fmt.money(side), "Turmas, loja e marca", UIColors.RED if side < 0.0 else Color(0, 0, 0, 0)))
	tiles.add_child(UIKit.stat_tile(("+" if net >= 0.0 else "") + Fmt.money(net), "Por semana", UIColors.GREEN if net >= 0.0 else UIColors.RED))
	card.add_child(tiles)
	return UIKit.card_panel(card)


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


## Mensalidade: três preços, cada um com quantos alunos e quanto entra.
func _price(w: GameWorld) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var hh := UIKit.hbox(8)
	var ht := UIKit.label("Mensalidade", "Section")
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	hh.add_child(UIKit.label("Entra por semana", "Caps"))
	card.add_child(hh)
	var items: Array = []
	for p: String in Business.PRICE_ORDER:
		var pv := Business.preview(w, p)
		items.append([p, I18n.tc("mensalidade", String(Business.PRICES[p]["name"])), Fmt.plural(int(pv[0]), "aluno", "alunos") + "\n+" + Fmt.money(float(pv[1]))])
	card.add_child(UIKit.option_grid(items, Business.price(w), func(k: String):
		Business.set_price(w, k)
		GameManager.save_now()
		refresh(), 3, false))
	var dem := Career.student_demand(w)
	var cap := Career.student_capacity(w)
	if dem > cap:
		card.add_child(UIKit.colored("Fila de espera: %d querem treinar, cabem %d." % [dem, cap], UIColors.ORANGE, "Small", true))
	return UIKit.card_panel(card)


## O patrocínio da academia: a marca atual, ou as propostas na mesa.
func _sponsor(w: GameWorld) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Patrocínio", "Section"))
	var s := Business.sponsor(w)
	if not s.is_empty():
		card.add_child(_brand(w, s, false))
		var left := int(s.until) - w.week + 1
		card.add_child(UIKit.kv("Parcelas a vencer", str(left)))
		card.add_child(UIKit.kv("Receita restante", Fmt.money(left * Business.receipt(w, s)), UIColors.GREEN))
		if float(s.get("upfront", 0.0)) > 0.0:
			card.add_child(UIKit.kv("Já adiantado", Fmt.money(s.upfront)))
		if s.has("next"):
			card.add_child(UIKit.separator())
			card.add_child(UIKit.eyebrow("A partir de " + GameWorld.week_short(int(s.next.start))))
			card.add_child(_brand(w, s.next, false))
	var lst := Business.offers(w).filter(func(offer: Dictionary) -> bool: return int(offer.expires) >= w.week)
	if not lst.is_empty():
		card.add_child(UIKit.label("Assine com repasses semanais ou antecipe 20% do valor fixo. O desconto de 6% vale só para a parte antecipada. O contrato atual será cumprido até o fim.", "Small", true))
	for o: Dictionary in lst:
		var offer := o
		var quote := Business.sponsor_quote(w, o, true)
		card.add_child(UIKit.separator())
		card.add_child(_brand(w, o, true))
		card.add_child(UIKit.kv("Prazo para assinar", GameWorld.week_short(int(o.expires))))
		card.add_child(UIKit.kv("Total sem antecipação", Fmt.money(float(quote.total) + float(quote.fee))))
		card.add_child(UIKit.button("Receber por semana", "InkButton", func(): _accept(w, offer, false)))
		card.add_child(UIKit.kv("Adiantamento líquido", Fmt.money(quote.upfront), UIColors.GREEN))
		card.add_child(UIKit.kv("Custo financeiro", Fmt.money(-float(quote.fee)), UIColors.RED))
		card.add_child(UIKit.kv("Parcela com antecipação", Fmt.money(quote.net)))
		card.add_child(UIKit.button("Antecipar ao assinar", "GhostButton", func(): _accept(w, offer, true)))
	if not lst.is_empty():
		card.add_child(UIKit.button("Recusar todas", "GhostButton", func():
			Business.decline_offers(w)
			_done("")))
	if s.is_empty() and lst.is_empty():
		card.add_child(UIKit.label("Nenhuma marca na mesa. Nome e vitórias chamam patrocínio.", "Muted", true))
	return UIKit.card_panel(card)


func _accept(w: GameWorld, offer: Dictionary, advance: bool) -> void:
	var terms := Business.sponsor_quote(w, offer, advance)
	var text := "De %s a %s, %s por semana. Total de %s com o estúdio atual, sem contar bônus." % [GameWorld.week_short(terms.start), GameWorld.week_short(terms.until), Fmt.money(terms.net), Fmt.money(terms.total)]
	if advance:
		text += " Você recebe %s hoje, já com o desconto de %s." % [Fmt.money(terms.upfront), Fmt.money(terms.fee)]
	UIManager.confirm("Assinar com %s?" % String(offer.name), text, "Assinar", func():
		if Business.accept_offer(w, offer, advance):
			_done("", "Patrocínio fechado.")
		else:
			UIManager.toast("Esta proposta perdeu a validade.", UIColors.RED)
			refresh())


## Uma marca: nome, ramo, quanto paga e por quanto tempo.
func _brand(w: GameWorld, o: Dictionary, offer: bool) -> Control:
	var v := UIKit.vbox(2)
	var h := UIKit.hbox(8)
	var n := UIKit.label(String(o["name"]), "H3")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(n)
	h.add_child(UIKit.colored("+%s/sem" % Fmt.money(Business.receipt(w, o)), UIColors.GREEN, "Caps"))
	v.add_child(h)
	v.add_child(UIKit.colored(String(o["kind"]), UIColors.GOLD, "Caps"))
	var line := Business.deal_name(o)
	if offer:
		line = "%s · %s" % [line, Fmt.plural(int(o["weeks"]), "semana", "semanas")]
	v.add_child(UIKit.label(line, "Small"))
	if float(o.get("bonus", 0.0)) > 0.0:
		v.add_child(UIKit.colored("+%s por vitória da equipe" % Fmt.money(float(o["bonus"])), UIColors.GREEN, "Small"))
	return v


## As turmas além da de MMA: abertas (alunos e saldo) ou para abrir (custo e o que renderia).
func _classes(w: GameWorld, t: Team) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Turmas", "Section"))
	for k: String in Business.CLASS_ORDER:
		var key := k
		var c: Dictionary = Business.CLASSES[k]
		var h := UIKit.hbox(UITokens.S2)
		h.custom_minimum_size.y = UITokens.H_ROW
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(UIKit.label(String(c["name"]), "H3"))
		var open := Business.class_open(w, k)
		var netv := Business.class_net(w, k, true)
		var col := UIColors.GREEN if netv > 0.0 else UIColors.RED
		if open:
			v.add_child(UIKit.colored("%s · %s%s/sem" % [Fmt.plural(Business.class_students(w, k), "aluno", "alunos"), "+" if netv >= 0.0 else "−", Fmt.money(absf(netv))], col, "Small"))
		else:
			v.add_child(UIKit.colored("Abre por %s · %s%s/sem" % [Fmt.money(float(c["setup"])), "+" if netv >= 0.0 else "−", Fmt.money(absf(netv))], UIColors.MUTED, "Small"))
		h.add_child(v)
		if open:
			# Fechar não devolve o que a abertura custou: pede confirmação (um segundo toque no
			# mesmo lugar, logo depois de abrir, fechava a turma recém-paga).
			h.add_child(UIKit.button("Fechar", "GhostButton", func():
				UIManager.confirm(I18n.t("Fechar a turma de %s?") % I18n.t(String(c["name"])), I18n.t("O valor pago para abrir não volta."), I18n.t("Fechar turma"), func():
					Business.close_class(w, key)
					_done(""), true)))
		else:
			h.add_child(UIKit.button(I18n.tc("turma", "Abrir"), "InkButton", func(): _done(Business.open_class(w, key), "Turma aberta.")))
		card.add_child(h)
	return UIKit.card_panel(card)


func _store(w: GameWorld) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Loja", "Section"))
	var l := Business.store_level(w)
	card.add_child(UIKit.kv(String((Business.STORE[l] as Array)[0]), ("+%s/sem" % Fmt.money(Business.store_income(w))) if l > 0 else "—", UIColors.GREEN if l > 0 else UIColors.MUTED))
	if l + 1 < Business.STORE.size():
		var nxt := String((Business.STORE[l + 1] as Array)[0])
		card.add_child(UIKit.label("%s: cerca de +%s/sem" % [nxt, Fmt.money(Business.store_income(w, l + 1))], "Small"))
		var cost := Fmt.money(Business.store_next_cost(w))
		# Cada nível custa mais que o anterior e o botão volta no mesmo lugar: a compra confirma.
		card.add_child(UIKit.button("Abrir por %s" % cost, "InkButton", func():
			UIManager.confirm("%s?" % nxt, I18n.t("Custa %s agora e rende cerca de +%s por semana.") % [cost, Fmt.money(Business.store_income(w, l + 1))], I18n.t("Abrir"), func():
				_done(Business.upgrade_store(w), "Loja aberta."))))
	return UIKit.card_panel(card)


## Seminários: quem tem nome, quanto rende e o botão (ou por que não dá agora).
func _seminars(w: GameWorld) -> Control:
	var lst: Array = w.user_fighters().filter(func(f: Fighter) -> bool: return f.is_pro())
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	if lst.is_empty():
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.label("Seminários", "Section"))
	for f: Fighter in lst.slice(0, 6):
		var ff := f
		var h := UIKit.hbox(UITokens.S2)
		h.add_child(FightKit.portrait(w, f, 56))
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var n := UIKit.label(f.short_name(), "H3")
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(n)
		var why := Business.seminar_block(w, f)
		if why == "":
			v.add_child(UIKit.colored("+%s para a academia" % Fmt.money(Business.seminar_fee(f)), UIColors.GREEN, "Small"))
		else:
			v.add_child(UIKit.label(why, "Muted", true))
		h.add_child(v)
		if why == "":
			h.add_child(UIKit.button("Marcar", "InkButton", func():
				var res := Business.seminar(w, ff)
				_done("", String(res["text"]))))
		card.add_child(h)
	return UIKit.card_panel(card)
