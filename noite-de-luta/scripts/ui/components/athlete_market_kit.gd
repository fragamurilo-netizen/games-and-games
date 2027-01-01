extends RefCounted
## Como o mercado vê o atleta: se ele ouve proposta agora, os sinais da carreira e o tamanho do nome.
const Market := preload("res://scripts/systems/athlete_market_read.gd")


static func card(w: GameWorld, f: Fighter, show_potential := true, show_eligibility := true) -> Control:
	var data := Market.profile(w, f)
	var c := UIKit.card("Card", UITokens.S1)
	c.add_child(UIKit.label("No mercado", "Section"))
	if show_eligibility:
		c.add_child(UIKit.label(String(data.proposal) if bool(data.can_propose) else String(data.reason), "H3", true))
	c.add_child(UIKit.label(String(data.league), "", true))
	for row: String in data.rows:
		c.add_child(UIKit.label(row, "", true))
	if not f.retired:
		var pop := UIKit.hbox(12)
		pop.add_child(UIKit.label(I18n.t("Popularidade"), "H3"))
		pop.add_child(UIKit.meter(f.popularity))
		pop.add_child(UIKit.label(str(roundi(f.popularity)), "Value"))
		c.add_child(pop)
	if show_potential and String(data.potential) != "":
		var potential := UIKit.hbox(10)
		var words := UIKit.label(String(data.potential), "", true)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		potential.add_child(words)
		var stars := FightKit.potential_stars(w, f, 20)
		if stars != null:
			stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			potential.add_child(stars)
		c.add_child(potential)
	return UIKit.card_panel(c)
