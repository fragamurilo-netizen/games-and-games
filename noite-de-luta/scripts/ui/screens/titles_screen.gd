extends BaseScreen
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Cinturões: o campeão de cada categoria e a linhagem (quem teve o cinturão, quando e contra
## quem). É a página que o fã abre para saber quem manda em cada divisão.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Cinturões"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(UIKit.menu_group([UIKit.menu_row("book", "História da liga", "Campeões de cada categoria desde 1993", func(): UIManager.push("history")),
		UIKit.menu_row("trophy", "Legado da liga", "", func(): UIManager.push("legacy")),
		UIKit.menu_row("bolt", "Rivalidades", "Quem não se suporta, e por quê", func(): UIManager.push("rivalidade")),
		UIKit.menu_row("globe", "Organizações do mundo", "Circuitos, promoções e os cinturões de cada casa", func(): UIManager.push("competicao"))]))
	var divs := Promotions.divisions(w)
	if UILayout.columns_for(content_width(), 2) <= 1:
		# No celular (uma coluna) as três primeiras categorias saem na hora e o resto chega nos
		# quadros seguintes: a tela abria em 70 a 85 ms montando as 13 de uma vez (3.35).
		var first := divs.size() if int(get_meta(&"scroll_y", 0)) > 200 else 3
		UIKit.fill_rows(c, divs.size(), func(i: int) -> Control: return _division(w, String(divs[i]["id"])), first, 2)
		return
	for d: Dictionary in divs:
		c.add_child(_division(w, String(d["id"])))
	columnize(c, 1, 2)


func _division(w: GameWorld, div: String) -> Control:
	var card := UIKit.card("Card", UITokens.S1)
	var head := UIKit.hbox(8)
	var t := UIKit.label(Matchmaker.division_title(div), "Section")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(t)
	head.add_child(UIKit.label(Fmt.kg(float(DataDB.division(div).get("limit_kg", 0.0))), "Caps"))
	card.add_child(head)
	var champ := w.fighter(int(w.champions.get(div, -1)))
	# 1.62.0: o cinturão da casa desenhado (vago fica em prata apagada).
	var photo := UfcArt.belt() if w.plays_ufc() else null
	var art: Control
	if photo != null:
		var shown := TextureRect.new()
		shown.texture = photo
		shown.custom_minimum_size = Vector2(330, 120)
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		shown.modulate = Color(1, 1, 1, 0.45) if champ == null else Color.WHITE
		art = shown
	else:
		var belt := BeltArt.make(OrgLook.top(w), 170.0, champ == null)
		belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		art = belt
	card.add_child(_stage(art))
	if champ == null:
		card.add_child(UIKit.colored("Cinturão vago", UIColors.GOLD, "H3"))
	else:
		var cid := champ.id
		var line := "%s · %s" % [champ.record_text(), "%d defesas" % champ.title_defenses if champ.title_defenses != 1 else "1 defesa"]
		card.add_child(FightKit.fighter_row(w, champ, func(): UIManager.push("fighter", {"id": cid}), line, UIColors.GOLD, "Campeão"))
		var b := w.bout(champ.bout_id)
		var it := Titles.interim_of(w, div)
		if b != null and b.status == "marcada" and b.title:
			var ev := w.event(b.event_id)
			var unify := it != null and b.has(it.id)
			card.add_child(UIKit.label("%s %s na %s, %s." % ["Unifica o cinturão contra" if unify else "Defende contra", w.fighter(b.other(champ.id)).display_name(), ev.name if ev != null else "", w.weeks_from_now(b.week)], "Small", true))
		var out := Titles.champion_out(w, div)
		if out != "":
			card.add_child(UIKit.colored("%s." % (out.substr(0, 1).to_upper() + out.substr(1)), UIColors.ORANGE, "Small", true))
		if it != null:
			var iid := it.id
			card.add_child(FightKit.fighter_row(w, it, func(): UIManager.push("fighter", {"id": iid}), "%s · espera a unificação" % it.record_text(), UIColors.GOLD, "Interino"))
		else:
			var ib := Titles.booked(w, div)
			if ib != null and ib.interim:
				var iev := w.event(ib.event_id)
				card.add_child(UIKit.colored("Cinturão interino em jogo: %s vs %s na %s, %s." % [w.fighter(ib.a).short_name(), w.fighter(ib.b).short_name(), iev.name if iev != null else "", w.weeks_from_now(ib.week)], UIColors.GOLD, "Small", true))
	# Fora do UFC: os cinturões dos circuitos continentais (o campeão de lá entra na fila do UFC).
	if Promotions.ready(w):
		var cont: Array = []
		for confed: String in (DataDB.mma()["continental"] as Dictionary):
			var cc := Promotions.cont_champ(w, confed, div)
			if cc != null:
				cont.append([confed, cc])
		if not cont.is_empty():
			card.add_child(UIKit.label("Cinturões continentais", "Caps"))
			for it: Array in cont:
				var cf: Fighter = it[1]
				var cfid := cf.id
				var kv := UIKit.kv(Promotions.circuit_name(String(it[0])), "%s · %s" % [cf.short_name(), cf.record_text()], UIColors.GOLD if w.is_user_fighter(cf) else UIColors.TEXT)
				kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				# O emblema do circuito ao lado do cinturão.
				var row := UIKit.hbox(8)
				var eb := BeltArt.make(OrgLook.of(Promotions.circuit_ident(String(it[0]))), 72.0)
				eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(eb)
				row.add_child(kv)
				card.add_child(UIKit.tap_row(row, func(): UIManager.push("fighter", {"id": cfid})))
	var hist: Array = w.title_history.get(div, [])
	if hist.size() > 1 or (hist.size() == 1 and champ == null):
		card.add_child(UIKit.label("Linhagem", "Caps"))
		for i in range(hist.size() - 1, maxi(-1, hist.size() - 7), -1):
			var h: Dictionary = hist[i]
			var txt := "%s · %s" % [String(h.get("name", "")), GameWorld.fight_date_text(int(h.get("week", 0)))]
			var how := String(h.get("how", ""))
			if how != "":
				txt += " · " + how
			var l := UIKit.label(txt, "Small", true)
			var hid := int(h.get("id", -1))
			card.add_child(UIKit.tap_row(l, func(): if w.fighter(hid) != null: UIManager.push("fighter", {"id": hid})))
		if hist.size() > 6:
			# Só a contagem dos reinados de linha (os interinos não contam): History.reigns calcula as
			# defesas de cada um, e a tela pagava isso nas 13 categorias.
			var reigns := 0
			for h: Dictionary in hist:
				if not String(h.get("how", "")).begins_with("interino,"):
					reigns += 1
			var all := UIKit.button("Todos os %d campeões" % reigns, "GhostButton",
				func(): UIManager.push("history", {"tab": "campeoes", "div": div}))
			all.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			card.add_child(all)
	return UIKit.card_panel(card)


## 3.36: o cinturão num palco escuro, com o holofote e a grade da jaula atrás (ver tools/fundos.py),
## como a vitrine de campeões do site do UFC.
func _stage(art: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if UIColors.light else Color("#000000")
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	sb.corner_radius_top_right = UITokens.CUT
	sb.corner_detail = 1
	sb.anti_aliasing = true
	p.add_theme_stylebox_override(&"panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.backdrop(p, UIKit.ARENA, UITokens.CUT, Vector2(0.5, 0.0))
	p.add_child(art)
	return p
