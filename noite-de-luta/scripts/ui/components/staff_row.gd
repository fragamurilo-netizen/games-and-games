class_name StaffRow
extends RefCounted
## Linha de quem trabalha no corner, igual à do atleta: o rosto, o nome em letra de cartaz, o jeito dele e, na ponta, a
## qualidade e o salário da semana.


static func make(w: GameWorld, s: Dictionary, cb: Callable, note := "") -> PanelContainer:
	var pc := AppSettings.only_3d()
	var h := UIKit.hbox(UITokens.S2)
	var t := w.user_team()
	h.add_child(FightKit.staff_portrait(s, 68 if pc else 84, t.color1 if t != null else UIColors.ACCENT))
	var v := UIKit.vbox(0 if pc else 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := NamePlate.of(String(s["name"]), 27 if pc else 32)
	v.add_child(n)
	var low := UIKit.hbox(8)
	var fl := UIKit.flag(String(s.get("nation", "BRA")), 26)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	low.add_child(fl)
	# O jeito de cada um pesa no clima da academia (Crew).
	var sub := UIKit.label(note if note != "" else I18n.t("%d anos · %s") % [int(s["age"]), I18n.t(Crew.pers_name(s)).to_lower()], "Small")
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	low.add_child(sub)
	v.add_child(low)
	h.add_child(v)
	var rv := UIKit.vbox(0)
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var q := UIKit.label(str(roundi(float(s["quality"]))), "Stat")
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	q.add_theme_font_size_override(&"font_size", 28 if pc else 33)
	rv.add_child(q)
	var wage := UIKit.label(I18n.t("%s/sem.") % Fmt.money(float(s["wage"])), "Caps")
	wage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(wage)
	h.add_child(rv)
	var row := UIKit.tap_row(h, cb)
	row.custom_minimum_size.y = 76 if pc else 98
	var tap := row.find_child("Tap", true, false) as Button
	if tap != null:
		n.watch(tap)
		tap.accessibility_name = String(s["name"])
	return row
