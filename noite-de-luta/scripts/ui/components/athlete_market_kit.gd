extends RefCounted
const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
const Market := preload("res://scripts/systems/athlete_market_read.gd")


static func card(w: GameWorld, f: Fighter, show_potential := true, show_eligibility := true) -> Control:
	var data := Market.profile(w, f)
	var c := UIKit.card("Card", UITokens.S1)
	c.add_child(UIKit.label("Mercado na carreira", "Section"))
	c.add_child(Metrics.line("shield", String(data.league), UIColors.TEXT))
	if show_eligibility:
		var can := bool(data.can_propose)
		c.add_child(UIKit.colored(String(data.proposal) if can else String(data.reason),
			UIColors.GREEN if can else UIColors.MUTED, "Small", true))
	for row: String in data.rows:
		c.add_child(UIKit.label(row, "Small", true))
	if not f.retired:
		var pop := UIKit.hbox(10)
		pop.add_child(UIKit.label(I18n.t("Popularidade"), "Caps"))
		var bar := UIKit.bar(f.popularity, 100, UIColors.ACCENT, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pop.add_child(bar)
		pop.add_child(UIKit.label("%d/100" % roundi(f.popularity), "Value"))
		c.add_child(pop)
	if show_potential and String(data.potential) != "":
		var potential := UIKit.hbox(10)
		potential.add_child(UIKit.label(String(data.potential), "Meta", true))
		var stars := FightKit.potential_stars(w, f, 20)
		if stars != null:
			potential.add_child(stars)
		c.add_child(potential)
	return UIKit.card_panel(c)
