extends RefCounted
## O empresário procura uma data e propõe a luta à casa. Abrir e comparar as
## datas não consome a sorte da carreira nem reserva vagas ou identificadores.

const TERMS := [["equilibrio", "Tabela"], ["fixo", "Mais fixo"], ["vitoria", "Prêmio"]]


static func blocked(w: GameWorld, f: Fighter) -> String:
	if w.is_president() or f == null or not w.is_user_fighter(f) or f.retired:
		return "Só para atletas ativos da sua academia."
	if f.bout_id >= 0:
		return "Luta marcada"
	if Leagues.signed(f):
		return "Contrato exclusivo · " + Leagues.name_of(Leagues.org_of(f))
	if Rival.signed(f) or Reality.busy(f):
		return "Calendário reservado pela organização."
	if not Matchmaker.bookable(w, f):
		return "Retorno previsto a partir de " + GameWorld.week_short(Matchmaker.free_from(w, f))
	if w.rank_of(f) == 0 or w.is_interim(f) or Promotions._holds_cont_belt(w, f):
		return "A organização negocia a defesa do cinturão."
	for o: Dictionary in w.offers:
		if int(o.fighter) == f.id and (o.get("title", false) or o.get("interim", false) or o.get("dwcs", false) or o.get("belt", "") != ""):
			return "Há uma proposta especial na mesa."
	return ""


static func _in_pool(w: GameWorld, f: Fighter, other: Fighter, tier: int) -> bool:
	if other == f or w.is_user_fighter(other) or other.retired or other.bout_id >= 0 or not other.injury.is_empty():
		return false
	if Leagues.signed(other) or Rival.signed(other) or w.rank_of(other) == 0 or w.is_interim(other) or Promotions._holds_cont_belt(w, other):
		return false
	if Promotions.ready(w) and (tier == 2) != Promotions.on_roster(w, other):
		return false
	if not Promotions.ready(w) and (tier == 2) != (Rankings.tier_of(w, other) == 2):
		return false
	if not Matchmaker.can_face(w, f, other) or int(w.challenge_block.get("%d:%d" % [f.id, other.id], -1)) > w.week:
		return false
	if not f.is_pro():
		return other.fights() <= 3 and absf(f.level() - other.level()) < 12
	if not other.is_pro() or Matchmaker.challenge_block_reason(w, f, other, false) != "":
		return false
	return absi(w.rank_of(f) - w.rank_of(other)) <= Matchmaker.WINDOW[tier]


static func dates(w: GameWorld, f: Fighter) -> Array:
	if blocked(w, f) != "":
		return []
	var tier := Rankings.tier_of(w, f) if f.is_pro() else 0
	var pool := []
	var reserved := {}
	var held := {}
	for offer: Dictionary in w.offers:
		if int(offer.fighter) != f.id:
			reserved[int(offer.opp)] = true
			held[int(offer.event)] = true
	for o: Fighter in w.in_division(f.division):
		if not reserved.has(o.id) and _in_pool(w, f, o, tier):
			pool.append(o)
	var slots := []
	var nights := Calendar.open_events(w, tier, w.week + 3, w.week + Matchmaker.BOOK_AHEAD)
	var home := RealOrgs.roster_code(w, f) if tier < 2 and RealWorld.is_real(w) else ""
	if home != "":
		for guest: FightEvent in Calendar.open_events(w, 1 - tier, w.week + 3, w.week + Matchmaker.BOOK_AHEAD):
			if RealOrgs.host_code(guest) == home:
				nights.append(guest)
	for ev: FightEvent in nights:
		if ev.kind != "" or ev.closed or not Matchmaker.can_fight_on(w, f, ev.week):
			continue
		if held.has(ev.id) and ev.slots - ev.bouts.size() <= 1:
			continue
		var local := Matchmaker.locality(w, ev, f)
		var host := RealOrgs.host_code(ev) if tier < 2 else ""
		var picks := []
		for o: Fighter in pool:
			if not Matchmaker.can_fight_on(w, o, ev.week):
				continue
			var draw := Matchmaker.locality(w, ev, o)
			var odds := OfferRead.chance(f, o, w)
			# Casas menores procuram uma torcida local. O equilíbrio, a audiência
			# e a rivalidade pesam mais que a posição absoluta no ranking.
			var fit := draw * 12.0 + local * 18.0 - absf(0.5 - odds) * 46.0 + Rivalry.pull(w, f, o)
			if host != "":
				fit += 12.0 if home == host else 0.0
				fit += 6.0 if RealOrgs.roster_code(w, o) == host else 0.0
			if tier < 2 and maxf(draw, local) < 0.45:
				fit -= 14.0
			picks.append({"event": ev.id, "week": ev.week, "fighter": f.id, "opp": o.id, "fit": fit})
		picks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fit > b.fit if a.fit != b.fit else a.opp < b.opp)
		if not picks.is_empty():
			slots.append(picks)
	slots.sort_custom(func(a: Array, b: Array) -> bool: return a[0].fit > b[0].fit if a[0].fit != b[0].fit else a[0].week < b[0].week)
	var seen := {}
	var list := []
	for picks: Array in slots:
		for pick: Dictionary in picks:
			if not seen.has(pick.opp):
				seen[pick.opp] = true
				list.append(pick)
				break
		if list.size() == 4:
			break
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.week < b.week)
	return list


static func quote(w: GameWorld, pick: Dictionary, term: String) -> Dictionary:
	var f := w.fighter(pick.fighter)
	var o := w.fighter(pick.opp)
	var ev := w.event(pick.event)
	var base := float(Matchmaker.purse(w, f, ev.tier, false).show)
	var heat := float(Hype.pair(w, f, o, false, false, ev.nation).value)
	var scale := 1.0 + maxf(0.0, heat - 40.0) / 150.0
	var chance := Matchmaker.challenge_chance(w, f, o) if f.is_pro() else 0.80
	chance += clampf((float(pick.fit) - 12.0) / 100.0, -0.26, 0.08)
	var show := base * scale
	var win := show
	if term == "fixo":
		show *= 1.35
		win *= 0.35
		chance -= 0.10
	elif term == "vitoria":
		show *= 0.75
		win *= 1.50
		chance += 0.04 - 0.22 * maxf(0.0, OfferRead.chance(f, o, w) - 0.5)
	return pick.merged({"show": snappedf(show, 50.0), "win": snappedf(win, 50.0),
		"chance": clampf(chance, 0.08, 0.95), "term": term, "at": w.week})


static func send(w: GameWorld, bid: Dictionary) -> Dictionary:
	var stale := {"ok": false, "text": "A data ou as condições mudaram."}
	if int(bid.get("at", -1)) != w.week or String(bid.get("term", "")) not in ["equilibrio", "fixo", "vitoria"]:
		return stale
	var f := w.fighter(int(bid.get("fighter", -1)))
	for pick: Dictionary in dates(w, f):
		if pick.opp != bid.get("opp") or pick.event != bid.get("event"):
			continue
		var offer := quote(w, pick, bid.term)
		if offer != bid:
			return stale
		var why := Matchmaker.offer_reason(w, offer)
		if why != "":
			return {"ok":false,"text":why}
		var o := w.fighter(pick.opp)
		if w.rng.randf() >= float(offer.chance):
			w.challenge_block["%d:%d" % [f.id, o.id]] = w.week + 6
			return {"ok": false, "text": "%s recusou. Nova tentativa em seis semanas." % o.short_name()}
		# O Circuito envia um acordo novo, não ressuscita um convite recusado.
		offer["id"] = w.new_id()
		offer["expires"] = w.week
		w.offers.append(offer)
		var err := Matchmaker.accept_offer(w, offer)
		return {"ok": err == "", "text": err if err != "" else "Luta confirmada · " + RealOrgs.title_of(w, w.event(offer.event))}
	return stale


static func cards(w: GameWorld, scope: String, past: bool) -> Array:
	var list := []
	for ev: FightEvent in w.events.values():
		if past != ev.done or ev.week < w.week - 6 or ev.week >= w.week + Calendar.AHEAD:
			continue
		if not past and ev.week < w.week:
			continue
		var key := ev.kind if ev.kind != "" else str(ev.tier)
		if scope == "other":
			if key not in ["rival", "dwcs", "reality"]:
				continue
		elif scope != "all" and key != scope:
			continue
		list.append(ev)
	list.sort_custom(func(a: FightEvent, b: FightEvent) -> bool:
		if a.week == b.week:
			return a.tier > b.tier if a.tier != b.tier else a.id < b.id
		return a.week > b.week if past else a.week < b.week)
	return list


static func spotlight(w: GameWorld, ev: FightEvent) -> Bout:
	var main: Bout = null
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b == null or b.status == "cancelada":
			continue
		main = b
		if b.title or b.interim or b.belt != "" or b.lg in ["zen:t", "vfl:f"]:
			return b
	return main


static func result_line(w: GameWorld, b: Bout) -> String:
	var win := w.fighter(int(b.result.get("winner_id", -1)))
	var method := String(b.result.get("method", ""))
	if win == null or not b.has(win.id):
		return "Empate" if method == "EMP" else "Sem resultado"
	var rd := int(b.result.get("round", 0))
	return "%s venceu  ·  %s" % [win.short_name(), method] + ("  R%d" % rd if rd > 0 and method in ["KO", "TKO", "FIN"] else "")


## Para a chave ainda sem card montado, informa a data da fase daquela divisão
## sem abrir um evento fictício nem antecipar os atletas que vão avançar.
static func stage_date(w: GameWorld, year: int, div: String, stage: String) -> String:
	for wk in range(w.week, w.week + 54):
		var y := int(GameWorld.date_of(wk).year)
		if y > year:
			break
		if y != year:
			continue
		var ev := FightEvent.new()
		ev.kind = "vfl"
		ev.week = wk
		if Leagues.stage_of(ev) == stage and Leagues.stage_divs(ev, w).has(div):
			return GameWorld.fight_date_text(wk, false)
	return ""
