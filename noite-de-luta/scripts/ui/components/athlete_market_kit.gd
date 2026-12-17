extends RefCounted
const Market := preload("res://scripts/systems/athlete_market_read.gd")


static func card(w: GameWorld, f: Fighter, show_potential := true, show_eligibility := true) -> Control:
	var data := Market.profile(w, f)
	var c := UIKit.card("Card", UITokens.S1)
	c.add_child(UIKit.label("Mercado na carreira", "Section"))
	c.add_child(UIKit.label(String(data.league), "Small", true))
	if show_eligibility:
		var can := bool(data.can_propose)
		c.add_child(UIKit.colored(String(data.proposal) if can else String(data.reason),
			UIColors.GREEN if can else UIColors.MUTED, "Small", true))
	for row: String in data.rows:
		c.add_child(UIKit.label(row, "Small", true))
	if show_potential and String(data.potential) != "":
		c.add_child(UIKit.label(String(data.potential), "Meta", true))
	return UIKit.card_panel(c)
