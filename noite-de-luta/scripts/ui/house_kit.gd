extends RefCounted
## O que em Negócios depende de lutar: a dívida herdada e o que as próximas lutas rendem para a casa. Regras em
## HouseMoney.
const House := preload("res://scripts/systems/house_money.gd")


static func _group(title: String, rows: Array) -> VBoxContainer:
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(title))
	for row: Control in rows:
		v.add_child(row)
	return v


## Dívida: a parcela e o dia dela; a folha traz o que falta e as duas saídas. Sem dívida, some.
static func debt(w: GameWorld, done: Callable) -> Control:
	var l := House.loan(w)
	var share := House.partner_cut(w)
	if l.is_empty() and share <= 0.0:
		return null
	if l.is_empty():
		return _group(I18n.t("Sócio"), [ProgrammeLine.say(I18n.t("Parte do sócio nas lutas"), "%d%%" % roundi(share * 100.0), Callable(), I18n.t("Sai em %s") % GameWorld.week_short(int(w.biz.partner)))])
	var part := House.part(w)
	var tight := part > w.user_team().balance or int(l.late) > 0
	var sub := I18n.t("Vence em %s") % GameWorld.week_short(int(l.due))
	if int(l.late) > 0:
		sub = I18n.t("%s. Atraso %d de %d") % [sub, int(l.late), House.STRIKES]
	return _group(I18n.t("Dívida herdada"), [ProgrammeLine.say(I18n.t("Próxima parcela"), Fmt.money(part), _debt_sheet.bind(w, done), sub, UIColors.RED if tight else Color(0, 0, 0, 0))])


static func _debt_sheet(w: GameWorld, done: Callable) -> void:
	var l := House.loan(w)
	var t := w.user_team()
	var part := House.part(w)
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Dívida herdada"), "Title"))
	v.add_child(DuelSheet.facts([
		[I18n.t("Próxima parcela"), Fmt.money(part)],
		[I18n.t("Vence"), GameWorld.week_short(int(l.due))],
		[I18n.t("Caixa depois da parcela"), Fmt.money(t.balance - part), UIColors.RED if part > t.balance else UIColors.TEXT],
		[I18n.t("Parcelas que faltam"), str(int(l.n))],
		[I18n.t("Total em aberto"), Fmt.money(float(l.left))]]))
	var early := House.early_price(w)
	if t.balance >= early:
		v.add_child(UIKit.button(I18n.t("Pagar agora por %s") % Fmt.money(early), "InkButton", func():
			UIManager.close_all_modals()
			done.call(House.pay_early(w), "Parcela paga com desconto.")))
	else:
		v.add_child(UIKit.label(I18n.t("Pagar antes do dia sai por %s, mais do que há em caixa.") % Fmt.money(early), "Small", true))
	if House.can_stretch(w):
		v.add_child(UIKit.button(I18n.t("Renegociar o prazo"), "GhostButton", func():
			UIManager.confirm("Renegociar a dívida?", I18n.t("Ficam %d parcelas de %s, com %d%% de juros. O banco só aceita uma vez.") % [int(l.n) * 2, Fmt.money(House.stretched_part(w)), roundi(House.STRETCH * 100.0)],
				"Renegociar", func():
					UIManager.close_all_modals()
					done.call(House.stretch(w), "Prazo renegociado."))))
	UIManager.show_modal(v, true)


## As próximas lutas da casa: os ingressos e a marca do calção, com a escolha entre fixo e vitória.
static func fights(w: GameWorld, done: Callable) -> Control:
	var list: Array = []
	for f: Fighter in w.user_fighters():
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada" and b.week >= w.week:
			list.append([b, f])
	if list.is_empty():
		return _group(I18n.t("Lutas da casa"), [UIKit.label(I18n.t("Nenhuma luta marcada. Sem luta não há ingresso nem marca, e os alunos somem."), "Small", true)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Bout).week < (b[0] as Bout).week)
	var rows := []
	for it: Array in list:
		var b: Bout = it[0]
		var f: Fighter = it[1]
		rows.append(ProgrammeLine.say("%s vs %s" % [f.short_name(), w.fighter(b.other(f.id)).short_name()], "+" + Fmt.money(House.gate(w, b, f)), Callable(),
			"%s, %s" % [GameWorld.week_short(b.week), Fmt.plural(House.tickets(w, b, f), "ingresso", "ingressos")], UIColors.GREEN))
		rows.append(OptionRow.pick(I18n.t("Marca do calção"), [
			[false, I18n.t("%s fixos") % Fmt.money(House.patch(w, b, f, false))],
			[true, I18n.t("%s se vencer") % Fmt.money(House.patch(w, b, f, true))]],
			House.on_risk(w, b, f), func(risk: bool):
				House.set_risk(w, b, f, risk)
				GameManager.save_now()))
	return _group(I18n.t("Lutas da casa"), rows)
