extends RefCounted
## Observação de organizações. Só a escolha explícita do jogador grava
## preferências. O histórico de um alvo continua acessível após a transferência.
const Market := preload("res://scripts/systems/athlete_market_read.gd")
const MODES := ["off", "cards", "belts", "targets"]


static func watches(w: GameWorld) -> Dictionary:
	return w.site.get("radar", {})


static func settings(w: GameWorld, series: String) -> Dictionary:
	return watches(w).get(series, {})


static func _write(w: GameWorld, series: String, cfg: Dictionary) -> void:
	var all := watches(w)
	if cfg.get("mode", "off") == "off" and cfg.get("targets", {}).is_empty():
		all.erase(series)
	else:
		all[series] = cfg
	if all.is_empty():
		w.site.erase("radar")
	else:
		w.site["radar"] = all


static func configure(w: GameWorld, series: String, mode: String, division := "") -> void:
	if series.is_empty() or mode not in MODES:
		return
	var cfg := settings(w, series)
	cfg["mode"] = mode
	cfg["div"] = division
	cfg["wk"] = w.week
	_write(w, series, cfg)


static func targets(w: GameWorld, series: String) -> Dictionary:
	return settings(w, series).get("targets", {})


## Na liga criada pelo jogador a decisão é escalar, sem contrato de topo.
static func available(w: GameWorld, f: Fighter) -> bool:
	if w.is_president() and not w.plays_ufc():
		return Org.eligible(w,f) and not Rival.signed(f) and f.bout_id < 0
	return Market.proposal_reason(w,f).is_empty()


static func toggle_target(w: GameWorld, series: String, f: Fighter) -> void:
	if series.is_empty() or not f or w.fighter(f.id) != f:
		return
	var cfg := settings(w, series)
	var pinned := targets(w, series)
	var fid := str(f.id)
	if pinned.has(fid):
		pinned.erase(fid)
	elif not f.retired:
		if cfg.is_empty():
			cfg = {"mode":"targets", "wk":w.week}
		pinned[fid] = {"wk":w.week, "record":f.record_text(), "role":w.role,
			"open":available(w,f)}
	cfg["targets"] = pinned
	_write(w, series, cfg)


## A estrela de seguir é uma só no jogo. Quem foi marcado como alvo de uma liga, antes dela, também conta.
static func marked(w: GameWorld, f: Fighter) -> bool:
	return w.is_followed(f) or watches(w).values().any(func(cfg: Dictionary) -> bool: return (cfg.get("targets", {}) as Dictionary).has(str(f.id)))


## Liga ou desliga a estrela e devolve como ficou.
static func follow(w: GameWorld, f: Fighter) -> bool:
	var on := marked(w, f)
	if on:
		for series: String in watches(w).keys():
			if targets(w, series).has(str(f.id)):
				toggle_target(w, series, f)
	if w.is_followed(f) == on:
		w.toggle_follow(f)
	return not on


## Os alvos desta liga e todos que o jogador segue.
static func _eyes(w: GameWorld, pinned: Dictionary) -> Dictionary:
	var out := pinned.duplicate()
	for id: Variant in w.followed:
		out[str(int(id))] = true
	return out


## Distingue campeonatos nacionais com o mesmo tipo de marca.
static func key(ident: Dictionary) -> String:
	var org := String(ident.get("key", ""))
	if ident.has("league"):
		return "league/" + String(ident.league)
	if org in ["reg", "real"]:
		return org + "/" + String(ident.get("name", ""))
	return org


static func champion(w: GameWorld, ident: Dictionary, div: String) -> Fighter:
	var league := String(ident.get("league",""))
	var org := String(ident.get("key",""))
	if league in Leagues.KINDS:
		return Leagues.champion(w,league,div) if w.leagues.has(league) else null
	if org in ["ufc","lgc","org"]:
		return w.fighter(int(w.champions.get(div,-1)))
	var real := RealOrgs.of(ident)
	var code := String(real.get("elenco",real.get("id","")))
	if not code.is_empty():
		var fighter := RealOrgs.champion(w,code,div)
		if fighter:
			return fighter
	if org in DataDB.mma()["continental"]:
		return Promotions.cont_champ(w,org,div)
	return null


## O recorte inclui quem luta na série e quem de fato pertence à casa.
## Uma participação avulsa não é anunciada como vínculo contratual.
static func pool(w: GameWorld, series: String, ident: Dictionary) -> Dictionary:
	var league := String(ident.get("league", ""))
	var org := String(ident.get("key", ""))
	var real := RealOrgs.of(ident)
	var code := String(real.get("elenco",real.get("id","")))
	var top := org in ["ufc","lgc","org"]
	var scope := key(ident)
	var ids := {}
	var trips := []
	for ev: FightEvent in w.events.values():
		if ev.week < w.week - 52 or key(Promotions.identity(w, ev)) != scope:
			continue
		if Scouting.visitable(w,ev):
			trips.append(ev)
		for b: Bout in Card.bouts(w,ev):
			for id in [b.a,b.b]:
				if not ids.has(id) or ev.week > int(ids[id].week):
					ids[id] = {"week":ev.week, "event":ev.id}
	trips.sort_custom(func(a: FightEvent,b: FightEvent) -> bool: return a.week < b.week)
	var list: Array[Fighter] = []
	var divisions := {}
	var scores := {}
	var tracked := targets(w, series)
	for f: Fighter in w.fighters.values():
		var pinned := tracked.has(str(f.id))
		if f.retired and not pinned:
			continue
		var member := false
		if league != "":
			member = Leagues.org_of(f) == league
		elif top:
			member = Org.eligible(w,f) if w.is_president() else Promotions.on_roster(w,f)
		elif org == "rival":
			member = Rival.signed(f)
		elif not code.is_empty():
			member = RealOrgs.roster_code(w,f) == code
		elif org in DataDB.mma()["continental"]:
			member = Promotions.circuit_of(f) == org and f.is_pro() and Rankings.tier_of(w,f) == 1
		# As promoções locais não têm elenco fixo. Use histórico da carreira.
		if not member and not ids.has(f.id) and not pinned:
			continue
		list.append(f)
		divisions[f.division] = true
		var finishes := int(f.record.ko_w) + int(f.record.sub_w)
		scores[f.id] = 4 * clampi(f.streak, -4, 5) + 12.0 * finishes / maxi(1, f.fights()) + 0.18 * f.popularity
	list.sort_custom(func(a: Fighter,b: Fighter) -> bool:
		return scores[a.id] > scores[b.id] if scores[a.id] != scores[b.id] else a.id < b.id)
	return {"list":list,"dates":ids,"trips":trips,"divisions":divisions}


static func title(b: Bout) -> bool:
	return b.title or b.interim or b.bmf or b.belt != "" or b.lg in ["zen:t","vfl:f"]


static func _event(w: GameWorld, ev: FightEvent, mode: String, div: String, pinned: Dictionary) -> Dictionary:
	var last := ev.week == w.week - 1 and ev.done
	var next := ev.week == w.week and not ev.done
	if not last and not next:
		return {}
	var best: Bout = null
	var score := -1
	for b: Bout in Card.bouts(w,ev):
		if (last and b.status != "feita") or (next and b.status != "marcada"):
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if not fa or not fb:
			continue
		var marked := pinned.has(str(b.a)) or pinned.has(str(b.b))
		if not marked and (mode == "targets" or (mode == "belts" and not title(b))):
			continue
		if not marked and div != "" and div != b.division:
			continue
		var priority := int(marked) * 8 + int(title(b)) * 4 + int(b.main_event) * 2
		if priority > score:
			best = b
			score = priority
	if not best:
		return {}
	var a := w.fighter(best.a)
	var b := w.fighter(best.b)
	var event_name := RealOrgs.title_of(w,ev)
	var line := "%s vs %s" % [a.short_name(), b.short_name()]
	if last:
		var winner := w.fighter(int(best.result.get("winner_id",-1)))
		if winner in [a,b]:
			line = I18n.t("%s venceu %s") % [winner.short_name(), (b if winner == a else a).short_name()]
		line += " · " + String(best.result.get("method",""))
	else:
		line += " · " + GameWorld.fight_date_text(ev.week, false, ev.weekday())
	if title(best):
		line = I18n.t("Cinturão") + " • " + line
	return {"text":event_name + " • " + line, "ids":[a.id,b.id], "score":score}


## Uma única passagem pelos eventos desta virada. No máximo um aviso por
## organização e semana, sem pendência nem interrupção do avanço automático.
static func week(w: GameWorld) -> void:
	if watches(w).is_empty():
		return
	var calendar := {}
	for ev: FightEvent in w.events.values():
		if ev.week not in [w.week - 1,w.week]:
			continue
		var scope := Promotions.series_route(Promotions.identity(w,ev))
		if not calendar.has(scope):
			calendar[scope] = []
		calendar[scope].append(ev)
	for series: String in watches(w):
		var cfg := settings(w, series)
		if int(cfg.get("wk",-1)) >= w.week:
			continue
		cfg["wk"] = w.week
		var mode := String(cfg.get("mode","off"))
		var div := String(cfg.get("div",""))
		var pinned := targets(w,series)
		var opened := []
		var ids := []
		for fid: String in pinned:
			var f := w.fighter(int(fid))
			if not f:
				continue
			var mark: Dictionary = pinned[fid]
			var now := available(w,f)
			if now and not mark.open and mark.role == w.role:
				opened.append(f.display_name())
				ids.append(f.id)
			mark.open = now
			mark.role = w.role
		if mode == "off":
			continue
		var lines := PackedStringArray()
		if not opened.is_empty():
			var msg := "No elenco e sem luta marcada • %s" if w.is_president() and not w.plays_ufc() else "Já pode negociar com %s."
			lines.append(I18n.t(msg) % ", ".join(opened))
		var events := []
		var eyes := _eyes(w, pinned)
		for ev: FightEvent in calendar.get(series,[]):
			var notice := _event(w,ev,mode,div,eyes)
			if not notice.is_empty():
				events.append(notice)
		events.sort_custom(func(a: Dictionary,b: Dictionary): return a.score > b.score)
		for item: Dictionary in events.slice(0,2):
			lines.append(item.text)
			ids.append_array(item.ids)
		if not lines.is_empty():
			var title := I18n.t("Radar • %s") % series
			var notice := Inbox._c("radar:%d:%s" % [w.week,series], "mundo", I18n.t("Olheiro"),
				title, "\n".join(lines), ids.slice(0,2), "radar", {"series":series}, 12)
			Inbox._add(w,notice,false)
