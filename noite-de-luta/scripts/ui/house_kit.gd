extends RefCounted
## Os dois cartões de Negócios que dependem de lutar: a dívida herdada e o que as próximas lutas
## rendem para a casa. Regras em HouseMoney.
const House := preload("res://scripts/systems/house_money.gd")


## Dívida: a próxima parcela contra o caixa, o que falta e as duas saídas. Sem dívida, some.
static func debt(w: GameWorld, done: Callable) -> Control:
	var l := House.loan(w)
	var share := House.partner_cut(w)
	if l.is_empty() and share <= 0.0:
		return null
	var card := UIKit.card("Card", UITokens.S1)
	card.name = "HouseDebt"
	if l.is_empty():
		card.add_child(UIKit.label("Sócio", "Section"))
		card.add_child(UIKit.kv("Parte do sócio nas lutas", "%d%%" % roundi(share * 100.0), UIColors.RED))
		card.add_child(UIKit.kv("Sai em", GameWorld.week_short(int(w.biz.partner))))
		return UIKit.card_panel(card)
	var t := w.user_team()
	var part := House.part(w)
	var short := part > t.balance
	var head := UIKit.hbox(8)
	var title := UIKit.label("Dívida herdada", "Section")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if int(l.late) > 0:
		head.add_child(UIKit.pill(I18n.t("ATRASO %d DE %d") % [int(l.late), House.STRIKES], UIColors.RED))
	card.add_child(head)
	card.add_child(UIKit.colored(Fmt.money(part), UIColors.RED if short else UIColors.TEXT, "H2"))
	card.add_child(UIKit.kv("Vence", GameWorld.week_short(int(l.due))))
	card.add_child(UIKit.kv("Caixa depois da parcela", Fmt.money(t.balance - part), UIColors.RED if short else UIColors.GREEN))
	card.add_child(UIKit.kv("Parcelas que faltam", str(int(l.n))))
	card.add_child(UIKit.kv("Total em aberto", Fmt.money(float(l.left))))
	var early := House.early_price(w)
	var pay := UIKit.button(I18n.t("Pagar agora por %s") % Fmt.money(early), "InkButton", func(): done.call(House.pay_early(w), "Parcela paga com desconto."))
	pay.disabled = t.balance < early
	card.add_child(pay)
	if House.can_stretch(w):
		card.add_child(UIKit.button("Renegociar o prazo", "GhostButton", func():
			UIManager.confirm("Renegociar a dívida?", I18n.t("Ficam %d parcelas de %s, com %d%% de juros. O banco só aceita uma vez.") % [int(l.n) * 2, Fmt.money(House.stretched_part(w)), roundi(House.STRETCH * 100.0)],
				"Renegociar", func(): done.call(House.stretch(w), "Prazo renegociado."))))
	return UIKit.card_panel(card)


## As próximas lutas da casa: ingressos e a marca do calção, com a escolha entre fixo e vitória.
static func fights(w: GameWorld, done: Callable) -> Control:
	var rows: Array = []
	for f: Fighter in w.user_fighters():
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada" and b.week >= w.week:
			rows.append([b, f])
	var card := UIKit.card("Card", UITokens.S1)
	card.name = "HouseFights"
	var head := UIKit.hbox(8)
	var title := UIKit.label("Lutas da casa", "Section")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UIKit.pill(House.pulse_name(w).to_upper(), UIColors.GREEN if House.pulse(w) >= 0.5 else UIColors.ORANGE))
	card.add_child(head)
	if rows.is_empty():
		card.add_child(UIKit.label("Nenhuma luta marcada. Sem luta não há ingresso nem marca, e os alunos somem.", "Muted", true))
		return UIKit.card_panel(card)
	rows.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Bout).week < (b[0] as Bout).week)
	for row: Array in rows:
		var b: Bout = row[0]
		var f: Fighter = row[1]
		card.add_child(UIKit.separator())
		var h := UIKit.hbox(8)
		var who := UIKit.label("%s vs %s" % [f.short_name(), w.fighter(b.other(f.id)).short_name()], "H3")
		who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(who)
		h.add_child(UIKit.label(GameWorld.week_short(b.week), "Caps"))
		card.add_child(h)
		card.add_child(UIKit.kv(Fmt.plural(House.tickets(w, b, f), "ingresso", "ingressos"), "+" + Fmt.money(House.gate(w, b, f)), UIColors.GREEN))
		card.add_child(UIKit.option_grid([
			["0", "Marca fixa", "+" + Fmt.money(House.patch(w, b, f, false))],
			["1", "Só se vencer", "+" + Fmt.money(House.patch(w, b, f, true))]],
			"1" if House.on_risk(w, b, f) else "0", func(k: String):
				House.set_risk(w, b, f, k == "1")
				done.call("", ""), 2, false))
	return UIKit.card_panel(card)
