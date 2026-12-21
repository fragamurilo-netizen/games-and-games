extends RefCounted
## Painéis da presidência. O botão de contrato e as listas usam a mesma validação.
const Market := preload("res://scripts/systems/athlete_market_read.gd")
const Legends := preload("res://scripts/systems/legend_return.gd")
const TABS := {"open":"Assinar já", "back":"Podem voltar", "watch":"De saída?", "left":"Saíram", "real":"Promessas reais", "tracked":"Seguindo"}


static func former(w: GameWorld, f: Fighter) -> bool:
	if Promotions.on_roster(w, f):
		return false
	if f.promo.has("ex"):
		return true
	# Uma passagem publicada anterior ao save também vale. Uma luta avulsa
	# como substituto na simulação não comprova contrato.
	return RealBouts.ufc_passage(w, f)


static func _alert(w: GameWorld, f: Fighter) -> Dictionary:
	var n := int(f.promo.get("n", 0))
	var raid := Rival.raid(w)
	var tag := ""
	var priority := 0
	if int(raid.get("f", -1)) == f.id and int(raid.get("until", -1)) >= w.week:
		tag = I18n.t("Proposta rival · até %s") % GameWorld.week_short(int(raid.until))
		priority = 4
	elif n <= 1 and int(f.promo.get("legend_n", 0)) == 1:
		tag = I18n.t("Luta de despedida")
		priority = 3
	elif not Promotions._protected(w, f) and Promotions.ufc_losses(f) >= 2:
		tag = I18n.t("Em risco · %d derrotas seguidas") % Promotions.ufc_losses(f)
		priority = 2
	elif n <= 1:
		tag = I18n.t("Última luta do contrato") if n == 1 else I18n.t("Renovação pendente")
		priority = 1
	else:
		return {}
	var b := w.bout(f.bout_id)
	var date := GameWorld.fight_date_text(b.week) if b != null and b.status == "marcada" else I18n.t("Sem luta marcada")
	if priority >= 2:
		date += " · " + Fmt.plural(maxi(n, 0), "luta restante", "lutas restantes")
	return _item(f, tag, date, priority * 1000 + Promotions.ufc_losses(f), "alert")


static func _item(f: Fighter, tag: String, info: String, score: int, tone: String) -> Dictionary:
	return {"id":f.id, "tag":tag, "info":info, "score":score, "tone":tone}


static func _departures(w: GameWorld, div: String) -> Array:
	# O extrato é limitado a 160 movimentos. Preserva também a saída mais
	# recente de quem ainda está fora, mesmo quando ela já saiu do extrato.
	var exits := {}
	for m: Dictionary in Promotions.movements(w):
		if m.kind == "saida" and not exits.has(m.id):
			exits[m.id] = m
	for f: Fighter in w.fighters.values():
		if f.promo.has("ex") and not exits.has(f.id):
			exits[f.id] = {"id":f.id, "div":f.division, "week":int(f.promo.ex), "reason":f.promo.get("why","")}
	var rows := []
	for m: Dictionary in exits.values():
		var f := w.fighter(int(m.id))
		if f == null or (div != "" and div != m.div):
			continue
		var tag := GameWorld.week_short(int(m.week))
		if Promotions.on_roster(w,f):
			tag += " · " + I18n.t("Já voltou")
		elif f.retired:
			tag += " · " + I18n.t("Aposentadoria")
		elif Market.proposal_reason(w, f).is_empty():
			tag += " · " + I18n.t("Pode voltar")
		rows.append(_item(f, tag, String(m.reason), int(m.week), "exit"))
	return rows


static func _outside(w: GameWorld, f: Fighter, key: String) -> Dictionary:
	var ex := former(w, f)
	if key in ["back", "comeback"] and not ex:
		return {}
	var why := Market.proposal_reason(w, f)
	if not why.is_empty() and key in ["open", "back"]:
		return {}
	var tag := I18n.t("Ex-UFC") if ex else I18n.t("Estreia")
	if key == "real":
		tag = String(f.vida.get("liga_real", "")).to_upper()
		if tag == "":
			tag = I18n.t("Promessa")
	var score := roundi(Promotions.prospect_score(w, f))
	if why.is_empty():
		var terms := I18n.t("Pode voltar") if ex else I18n.t("Livre para assinar")
		return _item(f, terms, "%s · %s" % [tag, Fmt.plural(maxi(0, f.streak), "vitória seguida", "vitórias seguidas")], 1000 + score, "ready")
	if Leagues.signed(f) and int(f.league.get("n", 0)) == 1:
		score += 500
	if Rival.signed(f) and int(f.promo.rv) <= w.week + 4:
		score += 500
	return _item(f, tag, why, score, "wait")


static func rows(w: GameWorld, key: String, div: String) -> Array:
	var result := []
	if key == "left":
		result = _departures(w, div)
	else:
		for f: Fighter in w.fighters.values():
			if div != "" and div != f.division:
				continue
			if key == "tracked" and not w.is_followed(f):
				continue
			if key == "real" and not (RealWorld.is_real_fighter(f) and f.vida.has("promessa")):
				continue
			if f.retired:
				if key == "back" and Legends.block(w, f).is_empty() and former(w, f):
					result.append(_item(f, I18n.t("Conversar sobre retorno"), I18n.t("Lenda aposentada"), 900, "legend"))
				continue
			var entry := {}
			if Promotions.on_roster(w, f):
				if key in ["watch","tracked"]:
					entry = _alert(w, f)
					if entry.is_empty() and key == "tracked":
						entry = _item(f, I18n.t("No UFC"), Market._league_line(w, f), 0, "wait")
			elif key != "watch" and f.is_pro():
				if key == "open" and Promotions._candidate(w, f).is_empty():
					continue
				entry = _outside(w, f, key)
			if not entry.is_empty():
				result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.score > b.score if a.score != b.score else a.id < b.id)
	return result
