extends BaseScreen
const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
## Desafio: escolher quem da academia chama o alvo, ver se é possível, quanto a luta interessa
## ao público, pedir uma bolsa maior (derruba a chance) e a chance de aceitarem.

var _mine := -1
var _ask := 0


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Desafio"
	show_nav = false
	_mine = int(p.get("mine", -1))
	if world() != null and world().role == "atleta":
		_mine = int(world().athlete.id)


func refresh() -> void:
	var w := world()
	var target := w.fighter(int(params.get("target", -1)))
	var c := reset()
	if target == null:
		c.add_child(UIKit.state_block("empty", "Alvo do desafio indisponível"))
		return
	var options := w.user_fighters().filter(func(m: Fighter) -> bool: return m.division == target.division)
	var eligible_only := bool(params.get("eligible_only",false))
	if eligible_only:
		options = options.filter(func(m: Fighter) -> bool: return Matchmaker.challenge_block_reason(w,m,target) == "")
		if _mine >= 0 and not options.any(func(m: Fighter) -> bool: return m.id == _mine):
			_mine = -1
	if _mine < 0 and options.size() == 1:
		_mine = (options[0] as Fighter).id
	screen_subtitle = "contra " + target.display_name()
	UIManager.refresh_chrome()
	if options.is_empty():
		var reason := "Não há representante elegível para esta luta agora." if eligible_only else "Ninguém da academia nessa categoria"
		c.add_child(UIKit.state_block("empty", reason))
		return
	if _mine < 0:
		c.add_child(UIKit.section_header("Quem desafia?"))
		for m: Fighter in options:
			c.add_child(FightKit.fighter_row(w, m, func():
				_mine = m.id
				refresh(), String(FightKit.status_text(w, m, true)[0])))
		return
	var mine := w.fighter(_mine)
	if mine == null:
		c.add_child(UIKit.state_block("empty", "Atleta da academia indisponível"))
		return
	var why := Matchmaker.challenge_block_reason(w, mine, target)
	var date := Matchmaker.challenge_date(w, mine, target) if why == "" else null
	var title := why == "" and Matchmaker.challenge_title(w, mine, target)
	var interim := why == "" and Matchmaker.challenge_interim(w, mine, target)
	var card := UIKit.card("CardHighlight", UITokens.S2)
	card.add_child(FightKit.faceoff(w, mine, target, 130, false))
	if title:
		card.add_child(UIKit.colored("Valendo o cinturão, em 5 rounds.", UIColors.GOLD, "H3", true))
	elif interim:
		var out := Titles.champion_out(w, mine.division)
		card.add_child(UIKit.colored("Valendo o cinturão interino, em 5 rounds.", UIColors.GOLD, "H3", true))
		card.add_child(UIKit.label("%s. Quem vencer enfrenta o campeão na volta." % (out.substr(0, 1).to_upper() + out.substr(1)), "Small", true))
	c.add_child(UIKit.card_panel(card))
	var info := UIKit.card("Card", UITokens.S1)
	if why != "":
		info.add_child(UIKit.colored("Não dá para desafiar", UIColors.RED, "Section"))
		info.add_child(UIKit.label(why, "", true))
	else:
		var p := Matchmaker.challenge_chance(w, mine, target, _ask)
		info.add_child(UIKit.label("A equipe de %s responde na hora" % target.short_name(), "Section"))
		if date != null:
			info.add_child(UIKit.label("Primeiro card com vaga: %s · %s." % [date.name, GameWorld.fight_date_text(date.week)], "Small", true))
		info.add_child(UIKit.label("Bolsa pedida", "Caps"))
		var items: Array = []
		var short := ["Tabela", "20% a mais", "40% a mais"]
		for i in Matchmaker.CHALLENGE_ASKS.size():
			items.append([str(i), String(short[i])])
		info.add_child(UIKit.segment(items, str(_ask), func(k: String):
			_ask = int(k)
			refresh()))
		var tier := 2 if title or interim else maxi(Rankings.tier_of(w, mine), Rankings.tier_of(w, target))
		var pr := Matchmaker.purse(w, mine, tier, title)
		var k := float((Matchmaker.CHALLENGE_ASKS[_ask] as Array)[1]) * (Titles.PURSE_K if interim else 1.0)
		info.add_child(UIKit.kv("Bolsa de %s" % mine.short_name(), "%s + %s" % [Fmt.money(snappedf(float(pr["show"]) * k, 100.0)), Fmt.money(snappedf(float(pr["win"]) * k, 100.0))]))
		info.add_child(UIKit.kv("Chance de aceitar", Signing.chance_label(p), UIColors.GREEN if p >= 0.5 else UIColors.ORANGE))
		info.add_child(UIKit.label("Recusou, só em seis semanas. Derrota trava desafios para cima por oito.", "Small", true))
	c.add_child(UIKit.card_panel(info))
	if why == "":
		c.add_child(EventKit.thermometer(Hype.pair(w, mine, target, title, interim), "Hype da luta", "", true, 5))
	c.add_child(ReadKit.duel(w, mine, target))
	var tape := UIKit.card("Card", UITokens.S1)
	tape.add_child(FightKit.tape(w, mine, target))
	c.add_child(UIKit.card_panel(tape))
	if why == "":
		footer().add_child(UIKit.button("Desafiar", "PrimaryButton", func():
			var r := Matchmaker.challenge(w, mine, target, _ask)
			if w.role == "atleta":
				preload("res://scripts/systems/athlete_program.gd").note(w,"Desafio a " + target.short_name(),r.text)
				if bool(r.ok):
					w.offers = w.offers.filter(func(o: Dictionary): return int(o.fighter) != mine.id)
					Camp.ensure(w,mine)
			UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
			GameManager.save_now()
			if bool(r["ok"]):
				Sfx.play("sign", -4.0)
				UIManager.goto("hub")
			else:
				refresh()))
