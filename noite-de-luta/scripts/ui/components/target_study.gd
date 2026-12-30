extends RefCounted
## Antes da luta. A escolha é explícita e muda só o campo de alvo do
## plano local. O usuário ainda pode mudar tudo no editor normal.
static func open(opp: Fighter, report: Dictionary, plan: Dictionary, changed: Callable) -> void:
	var panel := UIKit.vbox(UITokens.S2)
	var title := UIKit.hbox(UITokens.S2)
	var name := UIKit.fit_font(UIKit.label(opp.short_name(), "Section"), UITokens.F_META)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(name)
	title.add_child(UIKit.icon_button("close", UIManager.close_modal, I18n.t("Fechar")))
	panel.add_child(title)
	var history := I18n.t("Últimas %d lutas") % report.n if report.n > 1 else I18n.t("Última luta")
	panel.add_child(UIKit.label(I18n.t("%s  ·  %d golpes sofridos") % [history, report.total], "Caps", true))
	for i in 3:
		var title_row := UIKit.hbox(UITokens.S1)
		var zone := UIKit.label(I18n.t(FightPlan.label_of("alvo", i + 1)), "H3")
		zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(zone)
		var n := int(report.hits[i])
		title_row.add_child(UIKit.label("%d   ·   %d%%" % [n, roundi(n * 100.0 / report.total)], "Small"))
		panel.add_child(title_row)
		panel.add_child(UIKit.bar(n, report.total, UIColors.ACCENT, 10))
	panel.add_child(UIKit.separator())
	panel.add_child(UIKit.label(I18n.t("Alvo do primeiro round"), "H3"))
	var options := []
	for i in 4:
		options.append([str(i), I18n.t(FightPlan.label_of("alvo", i))])
	var draft := [int(plan.alvo)]
	var picker := UIKit.segment(options, str(draft[0]), func(k: String): draft[0] = int(k))
	picker.name = "TargetOptions"
	panel.add_child(picker)
	var apply := UIKit.button(I18n.t("Aplicar ao plano"), "InkButton", func():
		plan.alvo = draft[0]
		UIManager.close_modal()
		changed.call())
	apply.name = "ApplyTarget"
	panel.add_child(apply)
	UIManager.show_modal(panel, true)
