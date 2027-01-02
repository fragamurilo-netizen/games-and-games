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


static func _summary(w: GameWorld, f: Fighter) -> String:
	return "%s, %s. %s" % [Matchmaker.division_short(f.division), w.rank_text(f), I18n.t("Condição %d%%") % roundi(f.condition)]


## Um atleta que pede atenção: o rosto, o que está acontecendo e, ao tocar, o lugar onde se resolve.
static func line(w: GameWorld, row: Dictionary) -> Control:
	var f := w.fighter(row.id)
	var item: Dictionary = row.issue
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(FightKit.portrait(w, f, 76 if AppSettings.only_3d() else 92))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var plate := NamePlate.of(f.short_name(), 26 if AppSettings.only_3d() else 30)
	v.add_child(plate)
	v.add_child(UIKit.colored(String(item.title), UIColors.ORANGE if int(item.score) >= 85 else UIColors.TEXT, "Body", true))
	v.add_child(UIKit.label(String(item.detail).replace("\n", ". "), "Small", true))
	h.add_child(v)
	var go := UIKit.label(verb(item), "Small")
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)
	var panel := UIKit.tap_row(h, UIManager.push.bind(item.route, item.args))
	var tap := panel.find_child("Tap", true, false) as Button
	tap.accessibility_name = "%s, %s, %s" % [f.display_name(), item.title, verb(item)]
	tap.accessibility_description = _summary(w, f)
	plate.watch(tap)
	return panel
