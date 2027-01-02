extends RefCounted
## Compartilhado entre a ficha e a triagem do assistente.
const Review := preload("res://scripts/systems/weekly_review.gd")


## O que se faz com a prioridade, em um verbo: vai na ponta da linha da ficha.
static func verb(item: Dictionary) -> String:
	match String(item.route):
		"book":
			return I18n.t("Escolher")
		"offer":
			return I18n.t("Responder")
		"fighter":
			return I18n.t("Renovar") if String((item.args as Dictionary).get("tab", "")) == "contrato" else I18n.t("Ajustar")
	return I18n.t("Ver")


static func _action(item: Dictionary) -> Control:
	var caption := I18n.t("Abrir card")
	match item.route:
		"book":
			caption = I18n.t("Escolher desafiante")
		"fighter":
			caption = I18n.t("Ver contrato") if item.args.tab == "contrato" else I18n.t("Ver treino")
		"talentos":
			caption = I18n.t("Ver contrato")
		"offer":
			caption = I18n.t("Ver proposta")
		"titles":
			caption = I18n.t("Ver cinturões")
		"rivalidade":
			caption = I18n.t("Ver rivalidade")
		"rankings":
			caption = I18n.t("Ver ranking")
	var v := UIKit.vbox(UITokens.S1)
	var color := UIColors.ORANGE if item.score >= 85 else UIColors.TEXT
	v.add_child(UIKit.colored(item.title, color, "H3", true))
	v.add_child(UIKit.label(item.detail, "Small", true))
	v.add_child(UIKit.kicker(caption + "  ›", UIColors.ACCENT))
	var row := UIKit.tap_row(v, UIManager.push.bind(item.route, item.args))
	row.find_child("Tap", true, false).accessibility_name = "%s · %s · %s" % [item.title, item.detail, caption]
	return row


static func _summary(w: GameWorld, f: Fighter) -> String:
	var text := "%s · %s · " % [Matchmaker.division_short(f.division), w.rank_text(f)]
	text += I18n.t("Condição %d%%") % roundi(f.condition)
	var recent := FightJourney.recent(f, w.week + 1)
	if recent.count > 0:
		text += " · " + I18n.t("%.1f min de luta em 26 semanas") % recent.minutes
	return text


static func profile(w: GameWorld, f: Fighter) -> Control:
	var report := Review.review(w, f)
	if report.is_empty():
		return null
	var v := UIKit.card("Card", UITokens.S2)
	v.add_child(UIKit.kicker(I18n.t("Prioridades da semana"), UIColors.ACCENT))
	v.add_child(UIKit.label(_summary(w, f), "Small", true))
	v.add_child(_action(report.items[0]))
	if report.items.size() > 1:
		var more := UIKit.vbox(UITokens.S1)
		more.hide()
		for item: Dictionary in report.items.slice(1):
			more.add_child(_action(item))
		var label := I18n.t("Ver todas as prioridades (%d)") % report.items.size()
		var btn := UIKit.button(label, "TextButton", func(): more.visible = not more.visible)
		more.visibility_changed.connect(func():
			btn.text = I18n.t("Recolher") if more.visible else label)
		v.add_child(more)
		v.add_child(btn)
	return UIKit.card_panel(v)


static func line(w: GameWorld, row: Dictionary) -> Control:
	var f := w.fighter(row.id)
	var v := UIKit.card("Card", UITokens.S1)
	v.add_child(UIKit.menu_row("user", f.display_name(), _summary(w,f), UIManager.push.bind("fighter", {"id":f.id})))
	v.add_child(_action(row.issue))
	return UIKit.card_panel(v)


static func training(w: GameWorld, f: Fighter) -> Control:
	var prep := Review.training(w, f)
	if prep.is_empty():
		return null
	var v := UIKit.card("Card", UITokens.S1)
	v.add_child(UIKit.kicker(I18n.t("Risco de lesão no treino"), UIColors.ACCENT))
	var names := [I18n.tc("treino", "Leve"), I18n.t("Normal"), I18n.tc("treino", "Pesado")]
	for i in 3:
		var selected: bool = prep.current == i
		var title := String(names[i]) + (" · " + I18n.t("atual") if selected else "")
		v.add_child(UIKit.kv(title, Review.percent(prep.risks[i]), UIColors.ACCENT if selected else UIColors.TEXT))
	v.add_child(UIKit.label(I18n.t("Estimativa semanal com a equipe e a dieta atuais. Sparring e pesagem têm riscos próprios."), "Small", true))
	return UIKit.card_panel(v)
