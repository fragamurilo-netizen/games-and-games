extends RefCounted
## Como o mercado vê o atleta: se ele ouve proposta agora, os sinais da carreira e o tamanho do nome.
const Market := preload("res://scripts/systems/athlete_market_read.gd")


static func card(w: GameWorld, f: Fighter, show_potential := true, show_eligibility := true) -> Control:
	var data := Market.profile(w, f)
	var c := UIKit.vbox(0)
	c.add_child(UIKit.section_header(I18n.t("No mercado")))
	if show_eligibility:
		c.add_child(UIKit.label(String(data.proposal) if bool(data.can_propose) else String(data.reason), "H3", true))
	var facts: Array = [_pair(String(data.league), I18n.t("Vínculo"))]
	var ending := I18n.t("Contrato com %s perto do fim") % Promotions.top_name()
	for row: String in data.rows:
		# A data da luta e o fim do contrato já estão escritos nas linhas de cima.
		if row == ending or row.begins_with("Próxima luta em"):
			continue
		facts.append(_pair(row, ""))
	c.add_child(DuelSheet.facts(facts))
	if not f.retired:
		c.add_child(_line(I18n.t("Popularidade"), UIKit.meter(f.popularity), str(roundi(f.popularity))))
	if show_potential and String(data.potential) != "":
		var words := String(data.potential).split(" · ")
		var stars := FightKit.potential_stars(w, f, 20)
		if stars != null:
			stars.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
			stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.add_child(_line(words[0], stars, words[1] if words.size() > 1 else ""))
	return c


## "Em alta · 3 vitórias seguidas" vira nome e valor; frase sem valor fica inteira.
static func _pair(row: String, key: String) -> Array:
	var cut := row.find(" · ")
	return [row.left(cut), row.substr(cut + 3)] if cut > 0 else [key, row.trim_suffix(".")]


static func _line(key: String, body: Control, value: String) -> Control:
	var h := UIKit.hbox(14)
	h.custom_minimum_size.y = 46
	h.add_child(UIKit.label(key, "Muted"))
	if body != null:
		h.add_child(body)
	else:
		h.add_child(UIKit.leader())
	if value != "":
		h.add_child(UIKit.label(value, "Value"))
	return h
