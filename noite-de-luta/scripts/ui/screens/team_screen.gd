extends BaseScreen
## Equipe: os lutadores da academia, com a situação de cada um (luta marcada, descanso,
## lesão) e o caminho para o perfil.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Equipe"


func refresh() -> void:
	var w := world()
	var c := reset()
	var mine := w.user_fighters()
	screen_subtitle = Fmt.plural(mine.size(), "lutador", "lutadores")
	UIManager.refresh_chrome()
	if mine.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhum lutador ainda", "Contrate no Mercado. Um amador com potencial e um profissional que já lute no regional é um bom começo.", "Ir ao Mercado", func(): UIManager.switch_area("market")))
		return
	# O vestiário: a equipe em fila, do mais leve ao mais pesado, cada um na sua guarda e com o
	# calção da academia.
	var line_up := mine.duplicate()
	line_up.sort_custom(func(a: Fighter, b: Fighter) -> bool: return float(DataDB.division(a.division).get("limit_kg", 70.0)) < float(DataDB.division(b.division).get("limit_kg", 70.0)))
	var room := FighterStage.lineup(w, line_up.slice(0, 6))
	# Nos menus, sem os cones de luz (no escuro eles viravam degradês no fundo).
	room.cone = false
	room.custom_minimum_size = Vector2(0, 230 if mine.size() <= 3 else 200)
	var club := w.user_team()
	c.add_child(UIKit.ink_card(func(card: VBoxContainer):
		var banner := Control.new()
		banner.clip_contents = true
		banner.custom_minimum_size.y = room.custom_minimum_size.y
		ArenaArt.house(banner, club, true)
		banner.add_child(room)
		room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(banner)
		var head := UIKit.hbox(10)
		var name_label := UIKit.label(club.name, "Section")
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_label.uppercase = true
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(UIKit.fit_font(name_label, 18))
		var booked := mine.filter(func(f: Fighter) -> bool: return f.bout_id >= 0).size()
		head.add_child(UIKit.kicker(I18n.t("%d com luta") % booked, UIColors.ON_INK_MUTED))
		card.add_child(head), UITokens.S1))
	c.add_child(RosterKit.view_switch(func(): refresh()))
	var cards: Array = []
	for f: Fighter in mine:
		var st := FightKit.status_text(w, f, true)
		var div := Matchmaker.division_short(f.division)
		# O humor só aparece quando pede atenção (ou quando ele está voando), ao lado do nome.
		var mood := ""
		var mood_col := Color(0, 0, 0, 0)
		if Morale.tone(f) < 0:
			mood = Morale.label(f).to_lower()
			mood_col = UIColors.RED if Morale.tone(f) <= -2 else UIColors.ORANGE
		elif Morale.tone(f) >= 2:
			mood = Morale.label(f).to_lower()
			mood_col = UIColors.GREEN
		elif Fase.kind(f) != "":
			var phase := CareerMoment.tag(f)
			mood = String(phase[0])
			mood_col = phase[1]
		var rec := f.record_text() if f.is_pro() else "estreante"
		var line := "%s · %s · %s" % [div, rec, String(st[0])]
		# Com luta marcada a linha fica curta (adversário e prazo), senão não cabe no celular.
		var b := Camp.bout_of(w, f)
		if b != null and f.injury.is_empty() and f.suspension <= 0:
			var left := b.week - w.week
			line = "%s · contra %s · %s" % [rec, w.fighter(b.other(f.id)).short_name(), "sábado" if left <= 0 else "em %d sem." % left]
		if RosterKit.cards_on():
			cards.append(RosterKit.fighter_card(w, f, func(): UIManager.push("fighter", {"id": f.id}), "", String(st[0]), st[1]))
		else:
			c.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": f.id}), line, st[1], "", null, mood, mood_col))
	if not cards.is_empty():
		c.add_child(RosterKit.grid(cards))
	c.add_child(UIKit.menu_group([
		UIKit.menu_row("swap", "Buscar reforço", "", func(): UIManager.switch_area("market")),
	]))
	# Quem passou pela casa e saiu (ou pendurou as luvas aqui).
	c.add_child(CareerKit.alumni_block(w))
	TutorialKit.tip(self, "team")
