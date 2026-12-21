extends RefCounted
## A leitura usa o estado desta carreira e não muda estado, RNG ou reputação.
## Poder oferecer um contrato e parecer uma oportunidade são coisas distintas.

static func proposal_reason(w: GameWorld, f: Fighter) -> String:
	if not w.is_president():
		return Signing.block_reason(w, f)
	if f == null or w.fighter(f.id) != f:
		return "A ficha do atleta não está disponível nesta carreira."
	if f.retired:
		return "Aposentadoria registrada nesta carreira."
	if not w.plays_ufc() or not Promotions.expanded(w):
		return "Este mandato não gerencia o mercado de contratos da liga de topo."
	if Promotions.on_roster(w, f):
		return "Já tem contrato com a sua organização."
	if Rival.signed(f):
		return "Exclusividade da %s até %s." % [Rival.name(w), GameWorld.week_short(int(f.promo.rv))]
	if Leagues.signed(f):
		return "Exclusividade da %s: %s no contrato." % [Leagues.name_of(Leagues.org_of(f)),
			Fmt.plural(maxi(0, int(f.league.get("n", 0))), "luta restante", "lutas restantes")]
	var b := w.bout(f.bout_id)
	if (b != null and b.status == "marcada") or Reality.busy(f):
		return "Tem uma luta ou seletiva no calendário."
	if not f.is_pro():
		return "O contrato da liga exige experiência profissional."
	if not Promotions.has_division(w, f.division):
		return "Sua organização não tem esta categoria."
	if Doping.suspended(f) or f.suspension > 12 or int(f.injury.get("weeks", 0)) > 12:
		return "Aguarde a liberação médica ou da comissão."
	if not Decisions.find(w, "promo", f.id).is_empty():
		return "Já há uma proposta da organização em aberto."
	if Promotions._waiting(w, f):
		var due := maxi(int(f.promo.get("decl", -99)) + 12, int(f.promo.get("ex", -99)) + 26)
		var needs := Promotions.wins_needed(w, f)
		var parts := PackedStringArray()
		if due > w.week:
			parts.append(I18n.t("Carência até %s") % GameWorld.week_short(due))
		if needs > 0:
			parts.append(Fmt.plural(needs, "vitória fora", "vitórias fora") + " " + I18n.t("para voltar"))
		return " · ".join(parts)
	var reason := Promotions.recruit_block(w, f)
	if reason == "O atleta não está disponível para assinar.":
		var road := UfcPath.status(w, f)
		var missing: Array = road.get("missing", [])
		if not missing.is_empty():
			return "Para contrato direto: " + String(missing[0]).to_lower() + "."
		return "Fora dos critérios de contrato direto nesta fase da carreira."
	return reason


static func _league_line(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return "Aposentadoria registrada nesta carreira."
	if Rival.signed(f):
		return "%s · contrato até %s" % [Rival.name(w), GameWorld.week_short(int(f.promo.rv))]
	if Leagues.signed(f):
		return "%s · %s no contrato" % [Leagues.name_of(Leagues.org_of(f)),
			Fmt.plural(maxi(0, int(f.league.get("n", 0))), "luta restante", "lutas restantes")]
	if Promotions.on_roster(w, f):
		return "%s · %s no contrato" % [Promotions.top_name(),
			Fmt.plural(maxi(0, int(f.promo.get("n", 0))), "luta restante", "lutas restantes")]
	return "Sem vínculo exclusivo com as principais promoções."


static func _signals(w: GameWorld, f: Fighter) -> Array[String]:
	var rows: Array[String] = []
	if f.retired:
		return rows
	if Rival.signed(f):
		var due := int(f.promo.rv)
		rows.append("Revisão em %s. Pode haver renovação." % GameWorld.week_text(due) if due > w.week else "Prazo atingido. Aguarde o fim da luta marcada ou a decisão de renovação.")
	elif Leagues.signed(f):
		rows.append("O vínculo termina por número de lutas. A organização pode renovar.")
	if not w.is_president() and f.team_id >= 0 and f.contract.has("fights"):
		rows.append("Representação · %s no contrato." % Fmt.plural(int(f.contract.fights), "luta restante", "lutas restantes"))
	var bout := w.bout(f.bout_id)
	if bout != null and bout.status == "marcada":
		rows.append("Próxima luta em %s." % GameWorld.fight_date_text(bout.week))
	if not w.is_president() and int(w.sign_block.get(f.id, 0)) > w.week:
		rows.append("Volta a ouvir propostas em %s." % GameWorld.week_text(int(w.sign_block[f.id])))
	var idle := maxi(0, w.week - f.last_fight_week)
	if f.streak >= 2 and idle <= 32 and f.popularity >= 30.0 and f.fights() > 0:
		rows.append(I18n.t("Em alta · %s") % Fmt.plural(f.streak, "vitória seguida", "vitórias seguidas"))
	elif f.popularity >= 65.0:
		rows.append(I18n.t("Nome conhecido"))
	if f.is_pro() and f.fights() > 0 and f.bout_id < 0 and w.age_of(f) >= 34 and (f.streak <= -3 or idle > 52):
		var form := "sem lutar há %s" % Fmt.plural(idle, "semana", "semanas") if idle > 52 else "%s" % Fmt.plural(-f.streak, "derrota seguida", "derrotas seguidas")
		rows.append(I18n.t("Possível fim de carreira · %d anos, %s") % [w.age_of(f), form])
	if Promotions.on_roster(w, f) and int(f.promo.get("n", 0)) <= 2:
		rows.append(I18n.t("Contrato com %s perto do fim") % Promotions.top_name())
	if Promotions.on_roster(w, f) and (w.is_user_fighter(f) or w.is_president()):
		var incoming := Decisions.find(w, "liga", f.id)
		var raid := Rival.raid(w) if w.is_president() else {}
		var president_offer := Decisions.find(w, "liga", -1) if w.is_president() else {}
		var data: Dictionary = president_offer.get("a", {})
		if (not incoming.is_empty() and int(incoming.get("due", -1)) >= w.week) \
				or (int(raid.get("f", -1)) == f.id and int(raid.get("until", -1)) >= w.week) \
				or (int(data.get("t", -1)) == f.id and int(president_offer.get("due", -1)) >= w.week):
			rows.append(I18n.t("Proposta de outra liga em análise"))
	return rows


static func profile(w: GameWorld, f: Fighter) -> Dictionary:
	var reason := proposal_reason(w, f)
	var rows: Array[String] = []
	if f == null:
		return {"reason":reason, "can_propose":false, "rows":rows, "potential":"", "league":""}
	var e := Scouting.estimate(w, f)
	var potential := ""
	if not f.retired:
		if bool(e.get("none", false)):
			potential = I18n.t("Potencial ainda desconhecido")
		else:
			var lo := roundi(float(e.lo))
			var hi := roundi(float(e.hi))
			potential = I18n.t("Potencial estimado · %s/100") % (
				str(lo) if lo == hi else "%d–%d" % [lo, hi])
	return {"reason":reason, "can_propose":reason == "", "rows":_signals(w, f),
		"potential":potential, "league":_league_line(w, f),
		"proposal":I18n.t("Pode propor contrato de representação")
			if not w.is_president() else I18n.t("Pode propor contrato com a organização")}

## Observa quem o jogador segue sem mexer na proposta, na agenda ou no sorteio da carreira.
static func snapshot(w: GameWorld) -> Dictionary:
	var states := {}
	for id in w.followed:
		var f := w.fighter(int(id))
		if f == null or f.retired:
			continue
		var due := int(f.promo.get("rv", -1))
		var left := int(f.league.get("n", -1)) if Leagues.signed(f) else -1
		var team_left := int(f.contract.get("fights", -1)) if not w.is_president() else -1
		var org := Rival.name(w) if Rival.signed(f) else Leagues.org_of(f)
		var near := (due >= 0 and due <= w.week + 4) or left == 1 or team_left == 1
		states[str(f.id)] = {"open":proposal_reason(w, f) == "", "org":org, "near":near, "due":due, "left":left, "team":team_left}
	return states


static func notify_changes(w: GameWorld, before: Dictionary) -> void:
	var after := snapshot(w)
	# As lutas jogadas à mão podem já ter terminado antes de fechar a semana.
	var previous: Dictionary = w.scouting.get("contract_watch", {})
	w.scouting["contract_watch"] = after
	if before.is_empty():
		return
	for id in after:
		if not before.has(id):
			continue
		var old: Dictionary = previous.get(id, before[id])
		var now: Dictionary = after[id]
		var f := w.fighter(int(id))
		var msg := ""
		if now.open and not old.open:
			msg = "Já dá para propor contrato com o UFC." if w.is_president() else "Já dá para propor representação."
		elif old.org != "" and now.org != old.org:
			msg = "O vínculo anterior terminou. " + (_league_line(w, f) if now.open else proposal_reason(w, f))
		elif now.org != "" and old.org == now.org and (now.due > old.due or now.left > old.left):
			msg = "Contrato renovado. " + _league_line(w, f)
		elif now.due > 0 and old.due == w.week and now.due == w.week:
			msg = "Prazo atingido. Aguardando decisão da %s." % now.org
		elif now.near and not old.near:
			msg = "Última luta do contrato de representação." if now.team == 1 else "Contrato perto do fim. " + _league_line(w, f)
		if msg != "":
			w.add_news("market_watch", "%s · %s" % [f.display_name(), msg], [f.id], true)
