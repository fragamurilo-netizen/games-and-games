extends BaseScreen
## Negócios: o dinheiro da academia fora das bolsas. O preço da mensalidade (com a prévia de
## cada um), as turmas além da de MMA, o patrocínio da academia (a marca atual ou as propostas),
## a loja e os seminários com quem tem nome. Regras em Business.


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
	c.add_child(_price(w))
	c.add_child(_sponsor(w))
	c.add_child(_classes(w, t))
	c.add_child(_store(w))
	var sem := _seminars(w)
	if sem != null:
		c.add_child(sem)
	columnize(c, 0, 2)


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
		card.add_child(_brand(s, false))
		card.add_child(UIKit.label("Faltam %s" % Fmt.plural(maxi(0, int(s["until"]) - w.week), "semana", "semanas"), "Small"))
	var lst := Business.offers(w)
	for o: Dictionary in lst:
		var oo := o
		var v := UIKit.vbox(UITokens.S1)
		v.add_child(_brand(o, true))
		v.add_child(UIKit.button("Fechar com a marca", "PrimaryButton", func():
			Business.accept_offer(w, oo)
			_done("", "Patrocínio fechado.")))
		card.add_child(v)
	if not lst.is_empty():
		card.add_child(UIKit.button("Recusar todas", "GhostButton", func():
			Business.decline_offers(w)
			_done("")))
	if s.is_empty() and lst.is_empty():
		card.add_child(UIKit.label("Nenhuma marca na mesa. Nome e vitórias chamam patrocínio.", "Muted", true))
	return UIKit.card_panel(card)


## Uma marca: nome, ramo, quanto paga e por quanto tempo.
func _brand(o: Dictionary, offer: bool) -> Control:
	var v := UIKit.vbox(2)
	var h := UIKit.hbox(8)
	var n := UIKit.label(String(o["name"]), "H3")
	n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(n)
	h.add_child(UIKit.colored("+%s/sem" % Fmt.money(float(o["wk"])), UIColors.GREEN, "Caps"))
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
			h.add_child(UIKit.button("Fechar", "GhostButton", func():
				Business.close_class(w, key)
				_done("")))
		else:
			h.add_child(UIKit.button(I18n.tc("turma", "Abrir"), "PrimaryButton", func(): _done(Business.open_class(w, key), "Turma aberta.")))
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
		card.add_child(UIKit.button("Abrir por %s" % Fmt.money(Business.store_next_cost(w)), "PrimaryButton", func(): _done(Business.upgrade_store(w), "Loja aberta.")))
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
			h.add_child(UIKit.button("Marcar", "PrimaryButton", func():
				var res := Business.seminar(w, ff)
				_done("", String(res["text"]))))
		card.add_child(h)
	return UIKit.card_panel(card)
