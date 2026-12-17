extends RefCounted
## Atalho do início. Evita montar as análises de turmas ou de cards no hub.
const Desk := preload("res://scripts/systems/assistant_desk.gd")


static func make(w: GameWorld) -> Control:
	var s := Desk.secretary(w)
	var detail := ""
	if w.is_president():
		var n := FightWeek.pending(w).size()
		detail = Fmt.plural(n, "incidente", "incidentes") if n else I18n.t("Revisar a agenda de eventos")
	elif s.is_empty():
		detail = I18n.t("Agenda e candidatos")
	else:
		detail = I18n.t("%d áreas delegadas") % Assistant.count_on(w)
	if s.is_empty():
		return UIKit.menu_group([UIKit.menu_row("user", I18n.t("Assistente"), detail, func(): UIManager.push("assistant"))])
	var h := UIKit.hbox(14)
	h.add_child(FightKit.staff_portrait(s, 68, w.user_team().color1))
	var names := UIKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UIKit.fit_font(UIKit.label(I18n.t("Assistente · %s") % s.name, "H3"), 19))
	names.add_child(UIKit.label(detail, "Small"))
	h.add_child(names)
	h.add_child(UIKit.icon_rect("forward", 20, UIColors.DIM))
	return UIKit.menu_group([UIKit.tap_row(h, func(): UIManager.push("assistant"))])
