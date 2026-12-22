extends RefCounted
## O empresário só pode aceitar uma proposta de luta que a liga atual
## realmente ofereceu. Não assume função de matchmaker nem renova o contrato.
const Agreements := preload("res://scripts/systems/rival_commitments.gd")


static func relevant(w: GameWorld, d: Dictionary) -> bool:
	if w.is_president() or d.get("k","") != "liga" or int(d.get("due",-1)) < w.week:
		return false
	var f := w.fighter(int(d.get("f",-1)))
	return f != null and not f.retired and w.is_user_fighter(f) and not Rival.signed(f) and not Leagues.signed(f) \
		and Promotions.on_roster(w,f) and int(f.promo.get("n",0)) > 0 and int(f.contract.get("fights",0)) > 0


static func options(w: GameWorld,d: Dictionary) -> Array:
	if not relevant(w,d):
		return []
	var out := []
	for o: Dictionary in w.offers:
		if _why(w,d,o) == "":
			out.append(o)
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.id) < int(b.id) if int(a.week) == int(b.week) else int(a.week) < int(b.week))
	return out.slice(0,4)


static func _why(w: GameWorld,d: Dictionary,o: Dictionary) -> String:
	if o.is_empty() or int(o.get("fighter",-1)) != int(d.f):
		return "A proposta de luta não está mais disponível."
	var ev := w.event(int(o.get("event",-1)))
	if ev == null or ev.tier != 2 or ev.week <= w.week:
		return "O card não está no calendário futuro da sua organização atual."
	if int(o.get("expires",-1)) < w.week or ev.week != int(o.get("week",-1)):
		return "A data da oferta mudou ou saiu de validade."
	return Matchmaker.offer_reason(w,o)


static func unavailable_reason(w: GameWorld, d: Dictionary) -> String:
	if not relevant(w, d):
		return "A proposta rival ou o vínculo atual não está disponível."
	for item: Dictionary in w.offers:
		if int(item.get("fighter", -1)) == int(d.f):
			var reason := _why(w, d, item)
			if not reason.is_empty():
				return reason
	return "A organização atual ainda não ofereceu uma luta válida."


static func option_note(w: GameWorld, offer: Dictionary) -> String:
	var o := w.fighter(int(offer.get("opp", -1)))
	if o == null:
		return "Adversário indisponível."
	var rank_now := w.rank_of(o)
	var sport := "Campeão da categoria" if rank_now == 0 else ("#%d no ranking de hoje" % rank_now if rank_now > 0 else "Fora do ranking")
	var decision := "Cinturão em jogo" if bool(offer.get("title", false)) else ("Cinturão interino em jogo" if bool(offer.get("interim", false)) else "Sem cinturão em jogo")
	var time := "%s de preparação" % Fmt.plural(int(offer.week) - w.week, "semana", "semanas")
	return "%s · %s · %s." % [sport, time, decision]

static func find_offer(w: GameWorld,id: int) -> Dictionary:
	for row: Dictionary in w.offers:
		if int(row.id) == id:
			return row
	return {}


static func sign(w: GameWorld,decision_id: int,snapshot: Dictionary) -> Dictionary:
	var d := Decisions.by_id(w,decision_id)
	if not relevant(w,d):
		return {"ok":false,"text":"O contrato da equipe ou a proposta rival não está mais disponível."}
	var o := find_offer(w,int(snapshot.get("id",-1)))
	var why := _why(w,d,o)
	if why != "":
		return {"ok":false,"text":why}
	for term: String in ["week","event","fighter","opp","show","win","title","interim","belt","expires","billing","substituto"]:
		if o.get(term) != snapshot.get(term):
			return {"ok":false,"text":"Os termos da luta mudaram. Confirme a oferta atual antes de aceitar."}
	var f := w.fighter(int(d.f))
	var ev := w.event(int(o.event))
	why = Matchmaker.accept_offer(w,o)
	if why != "":
		return {"ok":false,"text":why}
	var b := w.bout(f.bout_id)
	var rival := Decisions.sender(w,d)
	var before := d.duplicate(true)
	# Fecha a proposta da rival somente depois da confirmação da luta pela
	# organização. Não reaplica o fluxo antigo ("Usar") de transferência.
	w.decisions.erase(d)
	Agreements.record_manager(w,ev,b,f,before,rival)
	return {"ok":true,"text":"Luta confirmada no contrato atual; não houve renovação, luvas nem troca de liga.","event":ev.id,"bout":b.id}
