extends BaseScreen
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Caminhos de luta (empresário): as propostas de um lote lado a lado (OfferRead), cada uma com a
## chance pelas apostas, onde o lutador fica no ranking se vencer e se perder, a bolsa e o tempo
## de camp. Aceitar uma recusa as outras; "Negociar" abre a proposta inteira (Negotiation).
## Nenhuma serve? Dá para recusar todas ou desafiar alguém pelo ranking.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Caminhos de luta"
	show_nav = false


func refresh() -> void:
	var w := world()
	var c := reset()
	var lot := OfferRead.of_set(w, int(params.get("set", -1)))
	if lot.is_empty():
		c.add_child(UIKit.state_block("empty", "Estas propostas não valem mais"))
		return
	var f := w.fighter(int((lot[0] as Dictionary).get("fighter", -1)))
	if f == null:
		c.add_child(UIKit.state_block("empty", "Propostas sem atleta disponível"))
		return
	screen_subtitle = f.display_name()
	UIManager.refresh_chrome()
	var head := UIKit.card("CardHighlight", UITokens.S1)
	head.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": f.id}), "%s · %s" % [Matchmaker.division_short(f.division), f.record_text()]))
	head.add_child(UIKit.label("Aceitar um caminho recusa os outros. Responder até %s." % w.weeks_from_now(int(lot[0]["expires"])), "Small", true))
	c.add_child(UIKit.card_panel(head))
	for o: Dictionary in lot:
		c.add_child(_path_card(w, o))
	columnize(c, 1, 3, 1)
	var foot := footer()
	var row := UIKit.hbox(UITokens.S1)
	var no := UIKit.button("Recusar todas", "GhostButton", func():
		# 4.30: recusar não tem volta, então pede um segundo toque, como na proposta e na caixa.
		UIManager.confirm("Recusar todas as propostas?", f.display_name(), "Recusar todas", func():
			for o: Dictionary in lot:
				w.offers.erase(o)
			GameManager.save_now()
			UIManager.toast("Propostas recusadas.")
			UIManager.back(), true))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(no)
	if f.is_pro():
		var ask := UIKit.button("Pedir outro adversário", "GhostButton", func(): UIManager.push("rankings", {"challenger": f.id, "div": f.division}))
		ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ask)
	foot.add_child(row)


func _path_card(w: GameWorld, o: Dictionary) -> PanelContainer:
	var path := String(o.get("path", ""))
	var opp := w.fighter(int(o["opp"]))
	var ev := w.event(int(o["event"]))
	var card := UIKit.card("Card", UITokens.S1)
	card.add_child(UIKit.eyebrow(OfferRead.path_name(path), OfferRead.path_color(path)))
	var why := Matchmaker.offer_reason(w, o)
	var hint := UIKit.label(OfferRead.selection_reason(w, o), "Small", true)
	hint.add_theme_color_override(&"font_color", UIColors.MUTED)
	card.add_child(hint)
	if why != "" or opp == null:
		return UIKit.card_panel(card)
	var where := "%s, %s" % [ev.name, GameWorld.fight_date_text(ev.week)] if ev != null else ""
	card.add_child(FightKit.fighter_row(w, opp, func(): UIManager.push("offer", {"id": int(o["id"])}), where))
	for r: Array in OfferRead.rows(w, o):
		card.add_child(UIKit.kv(String(r[0]), String(r[1]), r[2]))
	var row := UIKit.hbox(UITokens.S1)
	OfferPreview.append_to(card, w, o)
	var neg := UIKit.button("Negociar", "GhostButton", func(): UIManager.push("offer", {"id": int(o["id"])}))
	neg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(neg)
	var yes := UIKit.button("Aceitar", "InkButton", func():
		var f := w.fighter(int(o["fighter"]))
		var err := Matchmaker.accept_offer(w, o)
		if err != "":
			UIManager.toast(err, UIColors.RED)
			GameManager.save_now()
			refresh()
			return
		Sfx.play("sign", -4.0)
		UIManager.toast("Luta fechada: %s vs %s." % [f.short_name(), opp.short_name()], UIColors.GREEN)
		GameManager.save_now()
		UIManager.back())
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(yes)
	card.add_child(row)
	return UIKit.card_panel(card)
