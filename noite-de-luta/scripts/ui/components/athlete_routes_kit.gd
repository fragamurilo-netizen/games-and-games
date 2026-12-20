extends RefCounted
## Próximos passos da ficha. Representar o atleta e marcar uma luta usam
## permissões independentes. As leituras não enviam proposta nem mudam a agenda.
const LegendSheet := preload("res://scripts/ui/components/legend_return_sheet.gd")
const Market := preload("res://scripts/systems/athlete_market_read.gd")


static func _route(label: String, text: String, screen: String, params: Dictionary) -> Dictionary:
	return {"label":label, "text":text, "screen":screen, "params":params}


static func _unavailable(text: String) -> Dictionary:
	return {"text":text}


static func _night(ev: FightEvent) -> String:
	return "%s · %s" % [ev.name, GameWorld.fight_date_text(ev.week)]


static func agenda(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null or w.fighter(f.id) != f:
		return _unavailable("Ficha indisponível nesta carreira.")
	if f.retired:
		return _unavailable("Aposentadoria registrada; não há novo confronto.")
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var ev := w.event(b.event_id)
		if ev != null:
			var route := "org_event" if w.is_president() and ev.tier == 2 and ev.kind == "" else "event"
			return _route("Abrir card", "Luta marcada: " + _night(ev), route, {"id":ev.id})
		return _unavailable("Luta marcada; os detalhes do card não estão disponíveis.")
	if w.is_president():
		return _president_agenda(w, f)
	if w.is_user_fighter(f):
		for o: Dictionary in w.offers:
			if int(o.get("fighter",-1)) != f.id or Matchmaker.offer_reason(w,o) != "":
				continue
			var lot := OfferRead.siblings(w,o).filter(func(x: Dictionary) -> bool: return Matchmaker.offer_reason(w,x) == "")
			if lot.size() >= 2 and OfferRead.set_of(o) >= 0:
				return _route("Comparar caminhos (%d)" % lot.size(), "Convites de luta aguardam decisão.", "offer_set", {"set":OfferRead.set_of(o)})
			return _route("Ver proposta de luta", "Convite disponível; confira os termos.", "offer", {"id":int(o.id)})
		if f.is_pro() and Matchmaker.bookable(w,f):
			return _route("Consultar adversários", "Sem convite em aberto. Consulte o ranking da categoria.", "rankings", {"challenger":f.id,"div":f.division})
		return _unavailable("Sem convite ou desafio disponível para este atleta agora.")
	var eligible: Array[int] = []
	var first := ""
	var near: FightEvent = null
	for mine: Fighter in w.user_fighters():
		if mine.division != f.division:
			continue
		var why := Matchmaker.challenge_block_reason(w, mine, f)
		if why != "":
			if first.is_empty():
				first = why
			continue
		var ev := Matchmaker.challenge_date(w, mine, f)
		if ev == null:
			continue
		eligible.append(mine.id)
		if near == null or near.week > ev.week:
			near = ev
	if near == null:
		if first.is_empty():
			first = "Nenhum atleta da sua equipe pode desafiar nesta categoria."
		return _unavailable(first)
	var label := "Revisar desafio" if eligible.size() == 1 else "Escolher quem desafia"
	var hint := "Primeiro card com vaga: " + _night(near) if eligible.size() == 1 else "Há %d atletas elegíveis. A primeira data depende de quem você escolher." % eligible.size()
	return _route(label, hint, "challenge",
		{"target":f.id,"mine":eligible[0] if eligible.size() == 1 else -1,"eligible_only":true})


static func _president_agenda(w: GameWorld, f: Fighter) -> Dictionary:
	if Rival.signed(f) or Leagues.signed(f) or not Org.eligible(w,f):
		return _unavailable("Não está no elenco elegível para os cards da sua organização.")
	if Promotions.expanded(w) and Promotions.on_roster(w,f) and f.promo.has("n") and int(f.promo.n) <= 0:
		return _unavailable("Renove o contrato antes de marcar outra luta.")
	if not f.injury.is_empty() or Reality.busy(f):
		return _unavailable("Indisponível por lesão ou compromisso com seletiva.")
	var pool := Org.roster(w,f.division)
	if pool.size() <= 1:
		return _unavailable("Não há adversário da mesma categoria no elenco.")
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.done or ev.kind != "" or ev.report.has("sales") or ev.week - w.week < 2 or Org.event_bouts(w,ev).size() >= ev.slots:
			continue
		if not MatchIdeas.free_for(w,ev,f):
			continue
		for opponent: Fighter in pool:
			if opponent.id == f.id or not MatchIdeas.free_for(w,ev,opponent):
				continue
			var title := MatchIdeas.title_ok(w,f,opponent)
			var eligible := Org.offer_block(w,ev,f,opponent,title,title,1.0) == ""
			if not eligible and not title:
				eligible = Org.offer_block(w,ev,f,opponent,false,true,1.0,true) == ""
			if eligible:
				return _route("Selecionar adversário", "Primeiro card elegível: " + _night(ev), "book", {"event":ev.id,"a":f.id})
	return _unavailable("Nenhum card com descanso e adversário disponíveis agora.")


static func _current(w: GameWorld, f: Fighter) -> bool:
	return w != null and w == GameManager.world and f != null and w.fighter(f.id) == f


static func _send_president(w: GameWorld, f: Fighter, done: Callable) -> void:
	if not _current(w,f):
		return
	var why := Market.proposal_reason(w,f)
	if why != "":
		UIManager.toast(why,UIColors.RED)
	else:
		var msg := Promotions.recruit(w,f)
		var ok := Promotions.on_roster(w,f)
		if ok:
			GameManager.save_now()
		UIManager.toast(msg,UIColors.GREEN if ok else UIColors.RED)
	if done.is_valid():
		done.call()


static func _contract(w: GameWorld, f: Fighter, done: Callable) -> void:
	if not _current(w,f):
		return
	var why := Market.proposal_reason(w,f)
	if why != "":
		UIManager.toast(why,UIColors.RED)
		if done.is_valid():
			done.call()
		return
	if not w.is_president():
		ContractSheet.open(w,f,done)
		return
	var terms := "Contrato de %d lutas na categoria %s. Nada será enviado sem confirmar." % [
		Promotions.CONTRACT, Matchmaker.division_short(f.division)]
	UIManager.confirm(f.display_name(), terms, "Confirmar proposta", _send_president.bind(w,f,done))


static func _open_agenda(w: GameWorld, f: Fighter, expected: Dictionary, done: Callable) -> void:
	if not _current(w,f):
		return
	var route := agenda(w,f)
	if route.get("screen") != expected.get("screen") or route.get("params") != expected.get("params"):
		UIManager.toast(String(route.text),UIColors.MUTED)
		if done.is_valid():
			done.call()
		return
	UIManager.push(String(route.screen), route.params)


static func contract_button(w: GameWorld, f: Fighter, done: Callable, style := "GhostButton") -> Button:
	if Market.proposal_reason(w,f) != "":
		return null
	var label := "Propor contrato ao atleta" if w.is_president() else "Fazer proposta"
	return UIKit.button(I18n.t(label),style,_contract.bind(w,f,done))


static func agenda_button(w: GameWorld, f: Fighter, route: Dictionary, done: Callable, style := "GhostButton") -> Button:
	if not route.has("screen"):
		return null
	return UIKit.button(String(route.label),style,_open_agenda.bind(w,f,route,done))


static func card(w: GameWorld, f: Fighter, done: Callable) -> Control:
	if LegendSheet.Return.candidate(w, f):
		return LegendSheet.invitation(w, f, done)
	var v := UIKit.card("Card",UITokens.S1)
	v.add_child(UIKit.label("Contrato e agenda", "Section"))
	v.add_child(UIKit.label("Contrato", "Caps"))
	var why := Market.proposal_reason(w,f)
	if f.promo.has("legend_fee") and Promotions.on_roster(w,f):
		v.add_child(UIKit.kicker(I18n.t("Despedida") if int(f.promo.legend_n) == 1 else I18n.t("Volta ao UFC"), UIColors.GOLD))
		v.add_child(UIKit.kv(I18n.t("Contrato"), Fmt.plural(int(f.promo.n),"luta restante","lutas restantes")))
		v.add_child(UIKit.kv(I18n.t("Bolsa mínima"), Fmt.money(float(f.promo.legend_fee))))
		if f.bout_id < 0 and f.rest_until > w.week:
			v.add_child(UIKit.kv(I18n.t("Pode lutar a partir de"), GameWorld.week_short(Matchmaker.free_from(w,f))))
	elif why.is_empty():
		var type := "com a organização" if w.is_president() else "de representação"
		v.add_child(UIKit.label("Pode propor contrato %s. Confira os termos antes de enviar; isso não marca luta." % type,"Small",true))
		v.add_child(contract_button(w,f,done))
	else:
		v.add_child(UIKit.label(why,"Small",true))
	v.add_child(UIKit.separator())
	v.add_child(UIKit.label("Agenda de lutas", "Caps"))
	var route := agenda(w,f)
	v.add_child(UIKit.label(String(route.text),"Small",true))
	if route.has("screen"):
		v.add_child(agenda_button(w,f,route,done))
	var panel := UIKit.card_panel(v)
	panel.name = "ContratoEAgenda"
	return panel
