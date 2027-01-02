extends BaseScreen
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Proposta de luta (empresário): o cartaz como ele vai para a parede, quanto paga, a chance e o que acontece com
## o ranking. Dá para aceitar, recusar ou negociar antes: a folha "Negociar" mostra a força do lutador na mesa, a
## paciência da organização e a chance de cada pedido (mais dinheiro, outro formato de bolsa, outra data, um lugar
## melhor no card).


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Proposta de luta"
	show_nav = false


func _offer() -> Dictionary:
	for o: Dictionary in world().offers:
		if int(o["id"]) == int(params["id"]):
			return o
	return {}


func refresh() -> void:
	var w := world()
	var c := reset()
	var o := _offer()
	if o.is_empty():
		c.add_child(UIKit.state_block("empty", "Esta proposta não vale mais"))
		return
	var f := w.fighter(int(o["fighter"]))
	var opp := w.fighter(int(o["opp"]))
	var ev := w.event(int(o["event"]))
	var why := Matchmaker.offer_reason(w, o)
	if f == null or opp == null or ev == null:
		c.add_child(UIKit.state_block("empty", "Proposta indisponível", why))
		return
	var parts: Array = [[HubKit.LOOK, HubKit.sized(FightPoster.of_offer(w, o).meet(), true)]]
	if why != "":
		parts.append([HubKit.ACT, DuelSheet.warn(why, UIColors.RED)])
	parts.append([HubKit.ACT, DuelSheet.facts(_money(w, o, f, opp))])
	var tie := Memoria.laco(w, f, opp, ev)
	if tie != "":
		parts.append([HubKit.ACT, DuelSheet.warn(tie, UIColors.TEXT)])
	var last := LastTime.sheet(w, f, opp)
	if last != null:
		parts.append([HubKit.ACT, last])
	for line: Control in _warnings(w, o, f, opp):
		parts.append([HubKit.ACT, line])
	parts.append([HubKit.ACT, DuelSheet.facts(_terms(w, o, f, ev))])
	parts.append([HubKit.ACT, HubKit.index([
		DuelSheet.compare_line(w, f, opp),
		DuelSheet.hype_line(Hype.pair(w, f, opp, bool(o.get("title", false)), bool(o.get("interim", false)), ev.nation))])])
	HubKit.arrange(c, parts)
	DuelSheet.answers(footer(), [
		[I18n.t("Recusar"), "GhostButton", func():
			# Recusar não tem volta: pede um segundo toque.
			UIManager.confirm("Recusar a proposta?", I18n.t("%s vs %s sai da mesa e não volta.") % [f.short_name(), opp.short_name()], "Recusar", func():
				Memoria.recusou(w, o)
				w.offers.erase(o)
				GameManager.save_now()
				UIManager.toast("Proposta recusada.")
				UIManager.back(), true)],
		[I18n.t("Negociar"), "InkButton", func(): _negotiate(w, o), why != "" or Negotiation.patience(o) <= 0],
		[I18n.t("Aceitar"), "PrimaryButton", func():
			var err := Matchmaker.accept_offer(w, o)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				Sfx.play("sign", -4.0)
				UIManager.toast("Luta fechada: %s vs %s." % [f.short_name(), opp.short_name()], UIColors.GREEN)
			GameManager.save_now()
			UIManager.back(), why != ""]])
	TutorialKit.tip(self, "offer")


## O que decide: quanto paga, a chance nas casas de aposta e para onde o ranking anda.
func _money(w: GameWorld, o: Dictionary, f: Fighter, opp: Fighter) -> Array:
	var cut := float(f.contract.get("cut", 0.2))
	var show := float(o["show"])
	var out := [
		[I18n.t("Para lutar"), Fmt.money(show)],
		[I18n.t("Bônus por vitória"), "+ " + Fmt.money(float(o["win"]))],
		[I18n.t("Fica na academia"), I18n.t("%s a %s") % [Fmt.money(show * cut), Fmt.money((show + float(o["win"])) * cut)]],
		[I18n.t("Chance nas apostas"), Fmt.percent(OfferRead.chance(f, opp))]]
	for r: Array in OfferRead.rows(w, o):
		if String(r[0]) in ["Se vencer", "Se perder", "Plano de carreira"]:
			out.append([I18n.t(String(r[0])), I18n.t(String(r[1])), r[2]])
	return out


func _terms(w: GameWorld, o: Dictionary, f: Fighter, ev: FightEvent) -> Array:
	var slot := Negotiation.slot_of(w, o)
	var five := bool(o.get("title", false)) or bool(o.get("interim", false)) or (slot == "principal" and ev.tier == 2)
	var camp := clampi(int(o["week"]) - w.week, 0, Camp.WEEKS)
	var fame := Card.fame_k(slot)
	var home := w.team(f.team_id)
	var gap := FightJourney.zone_gap(home.city, home.nation, ev) if home != null else 0.0
	var asked: Array = o.get("asked", [])
	var names := {"bolsa": "valor", "formato": "formato da bolsa", "data": "data", "card": "lugar no card"}
	return [
		[I18n.t("Lugar no card"), I18n.t("%s · %d rounds") % [I18n.t(Card.slot_name(slot)), 5 if five else 3]],
		[I18n.t("Fama"), "%+d%%" % int(round((fame - 1.0) * 100.0)) if absf(fame - 1.0) > 0.01 else "", UIColors.GREEN if fame > 1.0 else UIColors.TEXT],
		[I18n.t("Preparação"), Fmt.plural(camp, "semana", "semanas"), UIColors.ORANGE if camp <= 3 else UIColors.TEXT],
		[I18n.t("Condição de %s") % f.short_name(), "%d%%" % roundi(f.condition) if f.condition < 90.0 else "", UIColors.ORANGE if f.condition < 70.0 else UIColors.TEXT],
		[I18n.t("Fuso horário"), I18n.t("%s h de diferença") % str(gap).replace(".0", "").replace(".", ",") if gap >= 3.0 else "", UIColors.ORANGE],
		[I18n.t("Já negociado"), ", ".join(asked.map(func(g: String) -> String: return I18n.t(String(names.get(g, g)))))],
		[I18n.t("Responder até"), I18n.t(w.weeks_from_now(int(o["expires"])))]]


## Só o que a pessoa pode perder ao aceitar: a vez na fila do cinturão, a unificação ou outra proposta melhor.
func _warnings(w: GameWorld, o: Dictionary, f: Fighter, opp: Fighter) -> Array:
	var out: Array = []
	var title := bool(o.get("title", false))
	var interim := bool(o.get("interim", false))
	if title:
		var it := Titles.interim_of(w, f.division)
		if it != null and (it.id == f.id or it.id == opp.id) and int(w.champions.get(f.division, -1)) >= 0:
			out.append(DuelSheet.warn(I18n.t("Unificação do cinturão."), UIColors.TEXT))
	elif interim:
		var gone := Titles.champion_out(w, f.division)
		if gone != "":
			out.append(DuelSheet.warn("%s. Quem vencer enfrenta o campeão na volta." % (gone.substr(0, 1).to_upper() + gone.substr(1)), UIColors.TEXT))
	elif Matchmaker.shot_promised(w, f):
		out.append(DuelSheet.warn("A liga sinalizou a próxima disputa de cinturão para %s. Aceitar esta luta tira a vez %s." % [f.short_name(), "dela" if f.is_female() else "dele"]))
	var others := w.offers.filter(func(x: Dictionary) -> bool: return int(x.fighter) == f.id and int(x.id) != int(o.id) and Matchmaker.offer_reason(w, x) == "")
	if not others.is_empty():
		out.append(DuelSheet.warn(OfferPreview.opportunity(w, f, o), UIColors.MUTED))
	return out


## Folha de negociação: a força na mesa com os motivos, a paciência que resta e cada pedido com a chance de ser
## aceito.
func _negotiate(w: GameWorld, o: Dictionary) -> void:
	var f := w.fighter(int(o["fighter"]))
	var lev := Negotiation.leverage(w, o)
	var lv := float(lev["value"])
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Negociar"), "Title"))
	v.add_child(DuelSheet.facts([
		[I18n.t("Força de %s na mesa") % f.short_name(), I18n.t(Negotiation.leverage_label(lv).capitalize()), UIColors.GREEN if lv >= 0.18 else (UIColors.ORANGE if lv >= 0.02 else UIColors.RED)],
		[I18n.t("A liga ainda escuta"), Fmt.plural(Negotiation.patience(o), "pedido", "pedidos")]]))
	var rs: Array = []
	for r: Array in lev["reasons"]:
		rs.append([String(r[0]), float(r[1]) * 100.0])
	EventKit.reasons(v, rs)
	var rows: Array = []
	for key: String in Negotiation.ORDER:
		var a: Dictionary = Negotiation.ASKS[key]
		var why := Negotiation.block_reason(w, o, key)
		var sub := I18n.t(String(a["help"]))
		if key == "data":
			var e := Negotiation.later_event(w, o)
			if e != null:
				sub = I18n.t("Passa para a %s, %s.") % [e.name, GameWorld.fight_date_text(e.week, true, e.weekday())]
		var p := Negotiation.chance(w, o, key)
		var tint := UIColors.GREEN if p >= 0.5 else (UIColors.ORANGE if p >= 0.3 else UIColors.RED)
		rows.append(ProgrammeLine.say(I18n.t(String(a["name"])), I18n.t(Signing.chance_label(p)) if why == "" else "", _ask.bind(w, o, key) if why == "" else Callable(), I18n.t(why) if why != "" else sub, tint))
		if why != "":
			(rows[-1] as Control).modulate.a = 0.5
	v.add_child(HubKit.index(rows))
	UIManager.show_modal(v, true)


func _ask(w: GameWorld, o: Dictionary, key: String) -> void:
	UIManager.close_modal()
	var r := Negotiation.ask(w, o, key)
	GameManager.save_now()
	if bool(r["gone"]):
		UIManager.info("Proposta retirada", String(r["text"]))
		UIManager.back()
		return
	if bool(r["ok"]):
		Sfx.play("sign", -6.0)
	UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
	refresh()
