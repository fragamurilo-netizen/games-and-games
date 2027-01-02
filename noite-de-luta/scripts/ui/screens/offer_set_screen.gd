extends BaseScreen
## Caminhos de luta (empresário): as propostas de um lote, uma embaixo da outra (OfferRead). Cada uma é um ingresso
## com o adversário, a noite e a bolsa, a chance pelas apostas e para onde o ranking anda. Aceitar uma recusa as
## outras; tocar no ingresso abre a proposta inteira, com a negociação.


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
	c.add_theme_constant_override(&"separation", 34)
	c.add_child(UIKit.label(I18n.t("Escolher um caminho recusa os outros. Responder até %s.") % I18n.t(w.weeks_from_now(int(lot[0]["expires"]))), "Small", true))
	for o: Dictionary in lot:
		c.add_child(_path(w, o))
	columnize(c, 1, 3)
	var list: Array = [[I18n.t("Recusar todas"), "GhostButton", func():
		# 4.30: recusar não tem volta, então pede um segundo toque, como na proposta e na caixa.
		UIManager.confirm("Recusar todas as propostas?", f.display_name(), "Recusar todas", func():
			Memoria.recusou(w, lot[0])
			for o: Dictionary in lot:
				w.offers.erase(o)
			GameManager.save_now()
			UIManager.toast("Propostas recusadas.")
			UIManager.back(), true)]]
	if f.is_pro():
		list.append([I18n.t("Pedir outro"), "GhostButton", func(): UIManager.push("rankings", {"challenger": f.id, "div": f.division})])
	DuelSheet.answers(footer(), list)


func _path(w: GameWorld, o: Dictionary) -> Control:
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UIKit.hbox(UITokens.S2)
	var name_l := PosterLabel.make(I18n.t(OfferRead.path_name(String(o.get("path", "")))), 44, UIColors.TEXT, 100.0)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	v.add_child(head)
	var why := Matchmaker.offer_reason(w, o)
	var paper := FightTicket.of_offer(w, o)
	if paper == null or why != "":
		v.add_child(DuelSheet.warn(why if why != "" else I18n.t("Proposta indisponível"), UIColors.MUTED))
		return v
	v.add_child(paper.open(UIManager.push.bind("offer", {"id": int(o["id"])})))
	var f := w.fighter(int(o["fighter"]))
	var opp := w.fighter(int(o["opp"]))
	var list: Array = [[I18n.t("Chance nas apostas"), Fmt.percent(OfferRead.chance(f, opp))]]
	for r: Array in OfferRead.rows(w, o):
		if String(r[0]) in ["Se vencer", "Se perder", "Tempo de camp", "Plano de carreira"]:
			list.append([I18n.t("Preparação") if String(r[0]) == "Tempo de camp" else I18n.t(String(r[0])), I18n.t(String(r[1]).get_slice(" de ", 0) if String(r[0]) == "Tempo de camp" else String(r[1])), r[2]])
	v.add_child(DuelSheet.facts(list))
	v.add_child(HubKit.tapes([
		[I18n.t("Negociar"), "GhostButton", UIManager.push.bind("offer", {"id": int(o["id"])})],
		[I18n.t("Aceitar"), "InkButton", _accept.bind(w, o, f, opp)]]))
	return v


func _accept(w: GameWorld, o: Dictionary, f: Fighter, opp: Fighter) -> void:
	var err := Matchmaker.accept_offer(w, o)
	GameManager.save_now()
	if err != "":
		UIManager.toast(err, UIColors.RED)
		refresh()
		return
	Sfx.play("sign", -4.0)
	UIManager.toast("Luta fechada: %s vs %s." % [f.short_name(), opp.short_name()], UIColors.GREEN)
	UIManager.back()
