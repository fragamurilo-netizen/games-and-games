class_name Org
extends RefCounted
## Papel de presidente (o "Dana White"): o jogador manda na Liga Global, a organização de elite.
## O mundo é o mesmo do modo empresário (as academias, os circuitos regional e continental, o
## ranking andando sozinho); o que muda é o que passa pela mão do jogador:
## - as noites da liga (a cada duas semanas; numeradas com pay-per-view a cada quatro);
## - o card: quem luta com quem, quem disputa o cinturão, quanto cada um ganha;
## - as academias respondem à oferta de luta (aceitam, recusam e dizem por quê);
## - o fechamento da noite: bônus da noite, público, pay-per-view, TV, patrocínio e custos.
## O matchmaker da organização pode completar sozinho as vagas que sobrarem (delegate_cards).

const START_FUNDS := [6000000.0, 12000000.0, 25000000.0]
## Caixa inicial de quem assume o próprio UFC.
const UFC_FUNDS := [25000000.0, 50000000.0, 100000000.0]
## Folha da organização (escritório, staff, marketing) por semana.
const OVERHEAD := 650000.0
## O que cada ponto de prestígio acrescenta à folha por semana: liga maior tem mais gente, mais
## escritórios, mais marketing, programa antidoping e seguro dos lutadores.
const OVERHEAD_REP := 15000.0
## Fatia do lucro do ano que vai para os sócios na virada (ver Season.year_end).
const DIVIDEND := 0.4
## Bônus da noite: luta da noite (para os dois) e duas performances.
const BONUS := 50000.0
## Multiplicadores da bolsa que o presidente pode oferecer sobre a tabela.
const PURSE_STEPS := [1.0, 1.25, 1.5, 2.0]
const PURSE_NAMES := ["Tabela", "+25%", "+50%", "Dobro"]
## Semanas antes da noite em que o matchmaker completa as vagas.
const DELEGATE_WEEKS := 3
const Eliminators := preload("res://scripts/systems/org_eliminators.gd")


# --- Começo ------------------------------------------------------------------------------

static func new_career(org_name: String, short: String, nation: String, c1: Color, c2: Color, funds: float, seed_v: int, city: String = "", arena: String = "", ufc: bool = false, dana := true) -> GameWorld:
	var w := WorldGenerator.generate(seed_v, ufc)
	w.role = "presidente"
	var t := Team.new()
	t.is_ufc = ufc
	t.id = w.new_id()
	t.kind = "organizacao"
	t.name = org_name
	t.short = short if short != "" else WorldGenerator.short_of(org_name)
	t.nation = nation
	var cities: Array = DataDB.cities(nation)
	t.city = city if city != "" else (String((cities[0] as Array)[0]) if not cities.is_empty() else "")
	t.arena = arena if arena != "" else (IdentityGen.default_arena(t.city) if t.city != "" else "")
	t.color1 = c1
	t.color2 = c2
	if ufc and MirrorWorld.is_mirror(w):
		t.name = MirrorBrands.name_of("UFC")
		t.short = MirrorBrands.short("ufc")
		t.arena = MirrorBrands.mask(t.arena)
		t.color1 = Color("#18D9D0")
		t.color2 = Color("#07172F")
	# O UFC já é a maior organização do mundo: começa com nome feito.
	t.reputation = 82.0 if ufc else 55.0
	t.balance = funds
	t.is_user = true
	w.teams[t.id] = t
	w.user_team_id = t.id
	t.ledger.append({"week": 0, "label": "Caixa inicial", "value": funds})
	TVDeal.ensure(w)
	# No UFC a linhagem e as noites já têm o nome certo (o mundo nasce com o UFC).
	if not w.plays_ufc():
		LeaguePast.rename_lineage(w)
	# As noites já marcadas pela gestão anterior passam a ter o nome da organização.
	for e: FightEvent in w.events.values():
		if e.tier == 2:
			if not w.plays_ufc():
				e.name = event_name(w, e.week)
			if not Calendar.ufc_calendar(w):
				e.ppv = is_ppv_week(e.week)
	# A gestão anterior deixou as noites das próximas semanas fechadas (a primeira é já no sábado).
	for e: FightEvent in upcoming_events(w):
		if e.week - w.week < 4:
			auto_fill(w, e)
	if real_presidency(w):
		var start := I18n.t("Dana White · Presidente do UFC") if dana else I18n.t("Você assume a presidência do UFC")
		w.add_news("organizacao", start, [], true)
	else:
		w.add_news("organizacao", "Você assume a presidência da %s. Os primeiros cards já estão anunciados; os próximos são seus." % t.name, [], true)
	Tutorial.start(w, true)
	Season.ensure(w)
	Publico.abre(w)
	if real_presidency(w):
		w.support["dana"] = dana
	History.post_briefing(w)
	Career.open_houses(w)
	return w


static func real_presidency(w: GameWorld) -> bool:
	return w.plays_ufc() and RealWorld.is_real(w) and not MirrorWorld.is_mirror(w)


static func president(w: GameWorld) -> String:
	return "Dana White" if real_presidency(w) and w.support.get("dana", true) else I18n.t("Presidente")


static func is_ppv_week(wk: int) -> bool:
	return wk % 4 == 0


## "XYZ 41" nas numeradas (pay-per-view) e "XYZ Fight Night 17" nas outras.
static func event_name(w: GameWorld, wk: int) -> String:
	# Presidente do UFC: a numeração de verdade (UFC 341, UFC Fight Night 263).
	if w.plays_ufc():
		return Promotions.event_name(w, wk, is_ppv_week(wk))
	var short := w.league_short()
	if is_ppv_week(wk):
		var n := int(w.event_counters.get("ORG_PPV", Calendar.start_num(w, "ppv"))) + 1
		w.event_counters["ORG_PPV"] = n
		return "%s %d" % [short, n]
	var m := int(w.event_counters.get("ORG_FN", Calendar.start_num(w, "fn"))) + 1
	w.event_counters["ORG_FN"] = m
	return "%s Fight Night %d" % [short, m]


## Lugares na arena padrão da cidade (a lotação de uma noite está em Venue.capacity).
static func capacity(city: String) -> int:
	return Venue.arena_cap(city)


# --- Elenco e regras do card ---------------------------------------------------------------

## Pode lutar na liga: está entre os de elite da categoria, é o campeão ou vem do topo do circuito
## continental (estreia na liga).
static func eligible(w: GameWorld, f: Fighter) -> bool:
	if f == null or f.retired or not f.is_pro() or Leagues.signed(f):
		return false
	if Promotions.expanded(w):
		return Promotions.on_roster(w, f)
	var r := w.rank_of(f)
	return r == 0 or (r > 0 and r <= Rankings.lgc_size(f.division) + 15)


## Lutadores da liga numa categoria (campeão primeiro, depois o ranking).
static func roster(w: GameWorld, div: String) -> Array:
	var out: Array = []
	var champ := w.fighter(int(w.champions.get(div, -1)))
	if champ != null and not champ.retired:
		out.append(champ)
	for id: int in w.rankings.get(div, []):
		var f := w.fighter(id)
		if f != null and eligible(w, f):
			out.append(f)
	return out


## Noites da liga daqui para a frente (a desta semana inclusive, se ainda não foi fechada).
static func upcoming_events(w: GameWorld) -> Array:
	var out: Array = []
	for e: FightEvent in w.events.values():
		if e.tier == 2 and e.week >= w.week and not e.closed:
			out.append(e)
	out.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	return out


static func past_events(w: GameWorld) -> Array:
	var out: Array = []
	for e: FightEvent in w.events.values():
		if e.tier == 2 and e.closed:
			out.append(e)
	out.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week > b.week)
	return out


static func event_bouts(w: GameWorld, ev: FightEvent) -> Array:
	return Card.bouts(w, ev)


static func has_main(w: GameWorld, ev: FightEvent) -> bool:
	return Card.has_main(w, ev)


## Disputa de cinturão (ou de interino) já marcada na categoria.
static func title_booked(w: GameWorld, div: String) -> Bout:
	return Titles.booked(w, div)


## Pode valer cinturão? Campeão contra um dos 15 primeiros, ou cinturão vago entre dois dos 10.
## Com interino na categoria, a disputa do campeão é a unificação contra ele.
static func title_reason(w: GameWorld, fa: Fighter, fb: Fighter) -> String:
	var champ := int(w.champions.get(fa.division, -1))
	if title_booked(w, fa.division) != null:
		return "Já há uma disputa de cinturão marcada nessa categoria."
	if w.support.has(Eliminators.KEY):
		var reason := Eliminators.blocking(w, fa, fb)
		if reason != "":
			return reason
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	if champ >= 0:
		if fa.id != champ and fb.id != champ:
			return "Só vale cinturão com o campeão no octógono."
		var it := Titles.interim_of(w, fa.division)
		if it != null:
			if fa.id != it.id and fb.id != it.id:
				return "A categoria tem campeão interino: a próxima disputa é a unificação contra %s." % it.short_name()
			return ""
		var other := rb if fa.id == champ else ra
		if other < 1 or other > 15:
			return "O desafiante precisa estar entre os 15 primeiros."
		return ""
	if ra < 1 or ra > 10 or rb < 1 or rb > 10:
		return "Cinturão vago: os dois precisam estar entre os 10 primeiros."
	return ""


## Por que a luta não pode ser oferecida (vazio = pode).
static func book_reason(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, belt := false) -> String:
	if w == null or fa == null or fb == null or fa.id == fb.id or w.fighter(fa.id) != fa or w.fighter(fb.id) != fb:
		return "Escolha dois atletas do elenco."
	if ev == null or ev.closed or ev.done or ev.week < w.week or w.event(ev.id) != ev:
		return "Essa noite já aconteceu."
	if event_bouts(w, ev).size() >= ev.slots:
		return "O card da %s está cheio." % ev.name
	if fa.division != fb.division:
		return "Os dois precisam ser da mesma categoria."
	for f: Fighter in [fa, fb]:
		if Reality.busy(f):
			return "%s está no reality até a final." % f.display_name()
		if Leagues.signed(f) or Rival.signed(f):
			return "%s está sob contrato com outra promoção." % f.display_name()
		if Promotions.expanded(w) and Promotions.on_roster(w, f) and f.promo.has("n") and int(f.promo["n"]) <= 0:
			return "O contrato de %s precisa ser renovado antes de marcar a luta." % f.display_name()
		if not eligible(w, f):
			return "%s não está no elenco elegível da liga." % f.display_name()
		if f.bout_id >= 0:
			var b := w.bout(f.bout_id)
			if b != null and b.status == "marcada":
				return "%s já tem luta marcada." % f.display_name()
		if not f.injury.is_empty() or f.suspension > ev.week - w.week:
			return "%s está machucado ou suspenso." % f.display_name()
		if not Matchmaker.ready_to_book(w, f, ev.week - w.week):
			return "%s precisa de mais tempo de descanso até essa data." % f.display_name()
	return Matchmaker.face_reason(w, fa, fb, belt)


## A lista de adversários antecede a escolha do tipo de disputa.
static func selection_reason(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter) -> String:
	if fa == null or fb == null or not Matchmaker.teammates(fa, fb):
		return book_reason(w, ev, fa, fb)
	var why := book_reason(w, ev, fa, fb, true)
	if why != "":
		return why
	if title_reason(w, fa, fb) != "" and Titles.interim_reason(w, fa, fb) != "":
		return I18n.t("Mesma academia · sem disputa de cinturão disponível.")
	return ""


## Bolsa da tabela da liga para o lutador (antes do multiplicador do presidente).
static func table_purse(w: GameWorld, f: Fighter, title: bool) -> Dictionary:
	return Matchmaker.purse(w, f, 2, title)


## Chance de a academia de `f` aceitar a luta contra `opp` (0–1) e o motivo principal se recusar.
static func acceptance(w: GameWorld, ev: FightEvent, f: Fighter, opp: Fighter, title: bool, mult: float) -> Array:
	var p := 0.9
	var why := ""
	var rf := w.rank_of(f)
	var ro := w.rank_of(opp)
	var nf := 99 if rf < 0 else rf
	var no := 99 if ro < 0 else ro
	var gap := no - nf
	if gap > 5:
		p -= minf(0.5, (gap - 5) * 0.045)
		why = "A equipe de %s diz que ele não ganha nada lutando com alguém tão abaixo no ranking." % f.short_name()
	if rf == 0 and not title:
		p -= 0.35
		why = "Campeão só aceita luta valendo o cinturão."
	if rf == 0 and title and no > 5:
		p -= 0.3
		why = "O campeão quer defender o cinturão contra alguém do top 5."
	if title and rf != 0:
		p += 0.12
	var notice := ev.week - w.week
	if notice < 3:
		p -= 0.22 if notice == 2 else 0.4
		if why == "":
			why = "Aviso curto demais: a equipe de %s não tem tempo de preparar o camp." % f.short_name()
	# Ele já tem uma data na cabeça (Ritmo). Cinturão faz voltar antes.
	var early := Ritmo.volta(w, f) - ev.week
	if early > 4:
		p -= minf(0.5, (early - 4) * 0.03) * (0.45 if title else 1.0)
		if why == "":
			why = Ritmo.frase(w, f)
	if f.condition < 85.0:
		p -= 0.2
		if why == "":
			why = "%s ainda não está 100%% fisicamente." % f.short_name()
	if f.popularity > opp.popularity + 30.0 and mult < 1.5:
		p -= 0.15
		if why == "":
			why = "%s é estrela; para enfrentar alguém desconhecido, quer uma bolsa maior." % f.short_name()
	p += [0.0, 0.08, 0.14, 0.2][maxi(0, PURSE_STEPS.find(mult))]
	# Rival ninguém recusa: os dois querem resolver.
	p += Rivalry.heat(w, f, opp) / 100.0 * 0.3
	p += Persona.accept_mod(f, gap, mult, notice < 3)
	p += Publico.em_casa(w, f, ev)
	if title and Matchmaker.teammates(f, opp):
		p -= 0.12 if notice >= 8 else 0.27
		why = I18n.t("%s recusou dividir a equipe para esta luta.") % f.short_name()
	if why == "":
		why = "A equipe de %s pediu mais dinheiro e um adversário melhor." % f.short_name()
	return [clampf(p, 0.03, 0.97), why]


## Mesma leitura usada pela oferta real. Não muda o estado nem consome sorteio.
static func offer_block(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, title: bool, main: bool, mult: float, interim: bool = false) -> String:
	if w == null or not w.is_president() or ev == null or ev.tier != 2:
		return "Só a presidência da liga pode oferecer esta luta."
	if ev.report.has("sales"):
		return "A noite já começou e o card está fechado para ofertas."
	if mult not in PURSE_STEPS or (title and interim):
		return "A oferta não está mais disponível."
	var why := book_reason(w, ev, fa, fb, title or interim)
	if why != "":
		return why
	if main and not title and not interim and Calendar.ufc_calendar(w) and Card.has_belt(w, ev):
		return "Uma disputa de cinturão já encabeça o card."
	if title:
		why = title_reason(w, fa, fb)
		if why != "":
			return why
	elif interim:
		why = Titles.interim_reason(w, fa, fb)
		if why != "":
			return why
	if w.support.has(Eliminators.KEY):
		var fid := Eliminators.priority(w, fa.division)
		if not title and not interim and fid >= 0 and fid in [fa.id, fb.id]:
			return "A luta está reservada para o cinturão. Libere a prioridade em Divisões."
		if interim and fid >= 0 and w.rank_of(w.fighter(fid)) <= 8 and fid not in [fa.id, fb.id]:
			return "O vencedor da eliminatória tem prioridade para o interino."
	var key := "%d:%d" % [mini(fa.id, fb.id), maxi(fa.id, fb.id)]
	var blk: Dictionary = w.bout_block.get(key, {})
	if not blk.is_empty() and int(blk.get("until", -1)) > w.week and mult <= float(blk.get("mult", 1.0)):
		return "As equipes já recusaram essa luta nesta semana. Só com uma bolsa maior."
	return ""


## Oferece a luta às duas academias. {ok, text, bout}
static func offer_bout(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, title: bool, main: bool, mult: float, interim: bool = false) -> Dictionary:
	var why := offer_block(w, ev, fa, fb, title, main, mult, interim)
	if not why.is_empty():
		return {"ok": false, "text": why}
	var key := "%d:%d" % [mini(fa.id, fb.id), maxi(fa.id, fb.id)]
	for pair: Array in [[fa, fb], [fb, fa]]:
		var acc := acceptance(w, ev, pair[0], pair[1], title or interim, mult)
		if w.rng.randf() >= float(acc[0]):
			w.bout_block[key] = {"until": w.week + 1, "mult": mult}
			return {"ok": false, "text": String(acc[1])}
	var b := book(w, ev, fa, fb, title, main or title or interim, mult)
	if interim:
		Titles.mark_interim(w, b)
		Eliminators.track(w, b)
	Season.bump(w, "booked")
	return {"ok": true, "text": "Fechado: %s vs %s %s%s." % [fa.short_name(), fb.short_name(), Pauta.at(ev.name), ", valendo o cinturão" if title else (", valendo o cinturão interino" if interim else "")], "bout": b.id}


## Marca a luta (já aceita) no card, com a bolsa da tabela vezes `mult`.
static func book(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, title: bool, main: bool, mult: float) -> Bout:
	if main and not ev.manual:
		# Uma luta principal por noite: a anterior vira co-principal.
		for ob: Bout in event_bouts(w, ev):
			if ob.main_event and not ob.title and not ob.interim:
				ob.main_event = false
				ob.rounds = 3
	var b := Matchmaker.make_bout(w, ev, fa, fb, title, main)
	if main and not title:
		b.rounds = 5
	if ev.manual:
		# Card arrumado à mão: a luta nova entra no topo se for a principal, senão abre a noite.
		if main:
			Card.set_main(w, ev, b)
		else:
			Card._fix_main(w, ev)
	for side: Array in [[b.a, b.purse_a], [b.b, b.purse_b]]:
		var p: Dictionary = side[1]
		p["show"] = snappedf(float(p["show"]) * mult, 500.0)
		p["win"] = snappedf(float(p["win"]) * mult, 500.0)
	_reorder(w, ev)
	if title:
		Eliminators.track(w, b)
		w.add_news("cinturao", "Luta pelo cinturão dos %s: %s vs %s %s (%s)." % [Matchmaker.division_name(b.division, true), w.fighter(b.a).display_name(), w.fighter(b.b).display_name(), Pauta.at(ev.name), GameWorld.fight_date_text(ev.week, true, ev.weekday())], [b.a, b.b], true)
	elif main and (b.main_event or not Calendar.ufc_calendar(w)):
		w.add_news("organizacao", "Luta principal %s: %s vs %s." % ["d" + Pauta.at(ev.name).substr(1), w.fighter(b.a).display_name(), w.fighter(b.b).display_name()], [b.a, b.b])
	return b


## Ordem do card: a principal por último, antes dela as de cinturão, depois por peso (ver Card).
static func _reorder(w: GameWorld, ev: FightEvent) -> void:
	Card.sort(w, ev)


static func _weight(w: GameWorld, b: Bout) -> float:
	return Card.weight(w, b)


## Tira a luta do card (as equipes não gostam: a organização perde um pouco de reputação).
static func cancel(w: GameWorld, b: Bout) -> void:
	if b == null or b.status != "marcada":
		return
	Career.cancel_bout(w, b, "decisão da organização")
	var t := w.user_team()
	if t != null:
		t.reputation = maxf(1.0, t.reputation - 0.4)


## Adversários sugeridos para `f` numa noite, pela nota de casamento (`MatchIdeas.rate`): o que
## a luta vende, se é parelha, o que vale no ranking e a história dos dois. Para o campeão, a fila
## do cinturão pesa junto.
static func suggestions(w: GameWorld, ev: FightEvent, f: Fighter, limit: int = 12) -> Array:
	var rf := w.rank_of(f)
	var out: Array = []
	for o: Fighter in roster(w, f.division):
		if o.id == f.id or selection_reason(w, ev, f, o) != "":
			continue
		var sc := MatchIdeas.promoter_score(w, f, o, MatchIdeas.rate(w, ev, f, o))
		var ro := w.rank_of(o)
		if rf == 0 and ro >= 1:
			sc += float(Rankings.claim(w, o).priority) * 3.0
		out.append([sc, o])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	return out.slice(0, limit).map(func(x: Array) -> Fighter: return x[1])


## Completa as vagas do card com as melhores lutas do quadro (`MatchIdeas.board`), variando as
## categorias: cada luta a mais na mesma categoria pesa contra. Sem cinturão (isso é com o
## presidente) e, no calendário do UFC, só com a distância de ranking que o UFC aceita.
static func auto_fill(w: GameWorld, ev: FightEvent) -> int:
	var made := 0
	var left := ev.slots - event_bouts(w, ev).size()
	if left <= 0:
		ensure_main(w, ev)
		return 0
	var per_div := {}
	for b: Bout in event_bouts(w, ev):
		per_div[b.division] = int(per_div.get(b.division, 0)) + 1
	var ideas := MatchIdeas.board(w, ev, left * 3, "", false, Calendar.ufc_calendar(w))
	# O caixa manda: liga apertada não enche o card de bolsa grande que pouco vende.
	var t := w.user_team()
	var afford := maxf(60000.0, (t.balance if t != null else 0.0) / 6.0)
	var used := {}
	while made < left and not ideas.is_empty():
		var best := -1
		var best_v := -INF
		for i in ideas.size():
			var idea: Dictionary = ideas[i]
			var v := float(idea["rate"]["score"]) - 9.0 * float(per_div.get(idea["div"], 0)) - _cost_pen(w, idea, afford)
			if v > best_v:
				best_v = v
				best = i
		var pick: Dictionary = ideas[best]
		ideas.remove_at(best)
		var fa: Fighter = pick["a"]
		var fb: Fighter = pick["b"]
		if used.has(fa.id) or used.has(fb.id) or book_reason(w, ev, fa, fb) != "":
			continue
		book(w, ev, fa, fb, false, false, 1.0)
		used[fa.id] = true
		used[fb.id] = true
		per_div[pick["div"]] = int(per_div.get(pick["div"], 0)) + 1
		made += 1
	ensure_main(w, ev)
	return made


## Quanto a bolsa da tabela das duas pesa contra a luta, pelo que a liga pode pagar por luta.
static func _cost_pen(w: GameWorld, idea: Dictionary, afford: float) -> float:
	var cost := 0.0
	for f: Fighter in [idea["a"], idea["b"]]:
		var p := table_purse(w, f, false)
		cost += float(p["show"]) + float(p["win"]) * 0.5
	return 10.0 * cost / afford


## Card sem luta principal: a mais vendável vira a principal (5 rounds).
static func ensure_main(w: GameWorld, ev: FightEvent) -> void:
	Card.ensure_main(w, ev)


## Semana a semana: o matchmaker completa os cards que estão chegando (se o presidente deixou).
static func delegate_fill(w: GameWorld) -> void:
	if w.support.has(Eliminators.KEY):
		Eliminators.update(w)
	if not w.delegate_cards:
		return
	_fill_vacant_belts(w)
	for ev: FightEvent in upcoming_events(w):
		if ev.week - w.week <= DELEGATE_WEEKS and ev.week > w.week:
			auto_fill(w, ev)


## Cinturão vago há mais de `VACANT_WEEKS` semanas sem disputa marcada: com o card delegado, o
## matchmaker fecha a disputa entre os dois mais bem colocados que estiverem livres. Quem quer
## escolher os nomes marca antes.
const VACANT_WEEKS := 10

static func _fill_vacant_belts(w: GameWorld, now: bool = false) -> int:
	var made := 0
	var vac: Dictionary = w.support.get("vac", {})
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		if int(w.champions.get(div, -1)) >= 0 or title_booked(w, div) != null:
			continue
		if not now and (not vac.has(div) or w.week - int(vac[div]) < VACANT_WEEKS):
			continue
		for ev: FightEvent in upcoming_events(w):
			var ahead := ev.week - w.week
			if ahead < (3 if now else 4) or ahead > (14 if now else 10) or event_bouts(w, ev).size() >= ev.slots:
				continue
			if event_bouts(w, ev).filter(func(b: Bout) -> bool: return b.title).size() >= (2 if ev.ppv else 1):
				continue
			var pool: Array = []
			for f: Fighter in Rankings.title_queue(w, div, 10):
				if f != null and f.bout_id < 0 and f.injury.is_empty() and f.suspension <= ahead and eligible(w, f) and not Reality.busy(f) and Matchmaker.ready_to_book(w, f, ahead):
					pool.append(f)
			var done := false
			for i in pool.size():
				for j in range(i + 1, pool.size()):
					if done or book_reason(w, ev, pool[i], pool[j], true) != "" or title_reason(w, pool[i], pool[j]) != "":
						continue
					book(w, ev, pool[i], pool[j], true, true, 1.0)
					w.add_news("cinturao", "Cinturão vago dos %s: o matchmaker fechou %s vs %s %s." % [Matchmaker.division_name(div, true), (pool[i] as Fighter).display_name(), (pool[j] as Fighter).display_name(), Pauta.at(ev.name)], [(pool[i] as Fighter).id, (pool[j] as Fighter).id], true)
					done = true
					made += 1
			if done:
				break
	return made


## "Deixar com o matchmaker": fecha de uma vez as disputas dos cinturões vagos e completa os
## cards que já estão pedindo luta. Devolve {belts, fights}.
static func matchmaker_now(w: GameWorld, weeks: int) -> Dictionary:
	var belts := _fill_vacant_belts(w, true)
	var fights := 0
	for ev: FightEvent in upcoming_events(w):
		var left := ev.week - w.week
		if left > 0 and left <= weeks and not ev.done and event_bouts(w, ev).size() < ev.slots:
			fights += auto_fill(w, ev)
	return {"belts": belts, "fights": fights}


# --- Noite de luta ------------------------------------------------------------------------

## Noite da liga desta semana ainda aberta (com lutas por fazer ou por fechar), ou null.
static func night_this_week(w: GameWorld) -> FightEvent:
	for e: FightEvent in w.events.values():
		if e.tier == 2 and e.week == w.week and not e.closed:
			return e
	return null


static func pending_bouts(w: GameWorld) -> Array:
	var ev := night_this_week(w)
	if ev == null:
		return []
	return event_bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "marcada")


## Apelo da noite (0–100): o termômetro de hype (ver Hype.event, que também dá os motivos).
static func draw(w: GameWorld, ev: FightEvent) -> float:
	return Hype.event_value(w, ev)


## A primeira luta encerra a venda. Um resultado inesperado não pode
## alterar retroativamente a procura, a renda da transmissão ou o patrocínio.
static func lock_sales(w: GameWorld, ev: FightEvent) -> void:
	if ev == null or ev.tier != 2 or ev.closed or ev.report.has("sales") or not w.is_president():
		return
	ev.report["sales"] = projection(w, ev)


## As vendas nas propostas de TV e no fechamento usam a mesma curva.
static func purchases(w: GameWorld, appeal: float, rep: float) -> int:
	return int((10000.0 + 300000.0 * pow(appeal / 100.0, 3.0) * (0.5 + rep / 100.0 * 0.7)) * Rival.market_k(w) * Publico.forca(w))


const PPV_NET := 64.99 * 0.5


## Projeção das contas da noite (usada antes, na tela do card, e no fechamento). A procura vem
## do hype, da sede e do preço do ingresso (Venue); a TV paga o que está no contrato (TVDeal).
static func projection(w: GameWorld, ev: FightEvent, appeal_delta: float = 0.0) -> Dictionary:
	if ev.report.has("sales"):
		return ev.report.sales.duplicate()
	var t := w.user_team()
	var rep := t.reputation if t != null else 50.0
	var dr := clampf(draw(w, ev) + appeal_delta, 0.0, 100.0)
	var deal := TVDeal.deal_at(w, ev.week)
	var partner := TVDeal.partner(String(deal.get("partner", "cabo")))
	if not w.tv.is_empty() and deal.get("partner") != w.tv.get("partner"):
		dr = clampf(dr + float(partner.hype) - float(TVDeal.partner_of(w).hype), 0.0, 100.0)
	var cap := Venue.capacity(ev)
	var wanted := Venue.demand(w, ev, dr)
	var crowd := int(minf(float(cap), wanted))
	var ticket := Venue.price(ev, dr)
	var gate := crowd * ticket
	var ppv_buys := 0
	var ppv_k := float(partner.ppv_k)
	if ev.ppv and ppv_k > 0.0:
		# A liga rival, com estrelas, come parte das compras e do patrocínio (Rival.market_k).
		ppv_buys = purchases(w, dr, rep)
	var ppv := ppv_buys * PPV_NET * ppv_k
	var tvf := TVDeal.night_terms(deal, ev.ppv, dr)
	var tv := float(tvf["fee"]) + float(tvf["bonus"])
	var sponsors := 400000.0 * (0.5 + rep / 100.0) * float(partner.sponsor_k) * Rival.market_k(w) * Publico.forca(w)
	var purses := 0.0
	for b: Bout in event_bouts(w, ev):
		for p: Dictionary in [b.purse_a, b.purse_b]:
			purses += float(p["show"])
			# Projeção: metade dos bônus de vitória (um dos dois ganha).
			purses += float(p["win"]) * 0.5
	var host_fee := Venue.site_fee(w, ev, crowd, dr)
	var production := Venue.cost(ev)
	var pr := {"draw": dr, "crowd": crowd, "capacity": cap, "demand": int(wanted), "ticket": ticket, "gate": gate, "ppv_buys": ppv_buys, "ppv": ppv,
		"tv": tv, "tv_bonus": float(tvf["bonus"]), "viewers": TVDeal.projected_viewers(partner, dr), "sponsors": sponsors, "purses": purses,
		"production": production, "bonuses": BONUS * 4.0, "venue": ev.venue, "price_level": ev.ticket, "ppv_in_deal": ev.ppv and ppv_k <= 0.0,
		"host_fee":host_fee, "profit": gate + ppv + tv + sponsors + host_fee - purses - production - BONUS * 4.0}
	if ev.report.has("retail"):
		var store := Venue.retail_result(ev.report.retail, crowd, dr)
		pr["retail"] = store
		pr.profit += float(store.net)
	return pr


## Sugestão de bônus: a luta mais movimentada que foi para a decisão (ou a mais disputada) e as
## duas finalizações mais bonitas (mais rápidas, mais importantes no card).
static func auto_bonuses(w: GameWorld, ev: FightEvent) -> Dictionary:
	var lst := event_bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "feita")
	var fotn := -1
	var best := -1.0
	for b: Bout in lst:
		var st: Array = b.result.get("stats", [])
		var act := 0.0
		for s: Dictionary in st:
			act += float(s.get("sig_land", 0)) + float(s.get("kd", 0)) * 12.0 + float(s.get("sub_att", 0)) * 4.0
		if String(b.result.get("method", "")) == "DEC":
			act *= 1.0 + 0.1 * int(b.rounds)
		if act > best:
			best = act
			fotn = b.id
	var fins: Array = []
	for b: Bout in lst:
		var m := String(b.result.get("method", ""))
		if m in ["KO", "TKO", "FIN"] and b.id != fotn and int(b.result.get("winner_id", -1)) >= 0:
			var quick := float(b.result.get("round", 1)) * 300.0 + float(b.result.get("time", 0.0))
			var score := 2000.0 - quick + (_weight(w, b) * 2.0)
			fins.append([score, int(b.result["winner_id"])])
	fins.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var potn: Array = []
	for it: Array in fins.slice(0, 2):
		potn.append(int(it[1]))
	return {"fotn": fotn, "potn": potn}


## Fecha a noite: paga bolsas e bônus, recebe bilheteria, pay-per-view, TV e patrocínio, ajusta a
## reputação da organização e a fama de quem levou bônus, e escreve as notícias. Uma vez só.
static func close_event(w: GameWorld, ev: FightEvent, bonuses: Dictionary) -> Dictionary:
	if ev.closed:
		return ev.report
	var t := w.user_team()
	var pr := projection(w, ev)
	Memoria.noite(w, ev)
	# Bolsas de verdade (o bônus de vitória só de quem ganhou).
	var purses := 0.0
	var finishes := 0
	for b: Bout in event_bouts(w, ev):
		if b.status != "feita":
			continue
		var wid := int(b.result.get("winner_id", -1))
		purses += float(b.purse_a["show"]) + float(b.purse_b["show"])
		if wid == b.a:
			purses += float(b.purse_a["win"])
		elif wid == b.b:
			purses += float(b.purse_b["win"])
		if String(b.result.get("method", "")) in ["KO", "TKO", "FIN"]:
			finishes += 1
	var paid_bonus := 0.0
	var fotn := int(bonuses.get("fotn", -1))
	var potn: Array = bonuses.get("potn", [])
	var names: Array = []
	var fb := w.bout(fotn)
	if fb != null:
		paid_bonus += BONUS * 2.0
		for fid: int in [fb.a, fb.b]:
			var f := w.fighter(fid)
			Fame.add(w, f, 3.0)
		names.append(I18n.t("luta da noite para %s e %s") % [w.fighter(fb.a).short_name(), w.fighter(fb.b).short_name()])
	for fid: int in potn:
		var f := w.fighter(int(fid))
		if f == null:
			continue
		paid_bonus += BONUS
		Fame.add(w, f, 3.0)
		names.append(I18n.t("performance da noite para %s") % f.short_name())
	var rep := t.reputation if t != null else 50.0
	if event_bouts(w, ev).filter(func(b: Bout) -> bool: return b.status == "feita").is_empty():
		# Noite cancelada: só o prejuízo da produção montada e o prestígio que vai embora.
		var loss := float(pr["production"]) * 0.3
		var cancelled := Venue.retail_result(ev.report.get("retail", {}), 0, 0.0, true)
		var wasted := float(cancelled.get("cost", 0.0))
		if t != null:
			t.add_money(w.week, "%s cancelada" % ev.name, -loss)
			if wasted > 0.0:
				t.add_money(w.week, "%s · lote e montagem da loja" % ev.name, -wasted)
			t.reputation = maxf(1.0, rep - 3.0)
		ev.closed = true
		var keep0 := ev.report
		ev.report = {"crowd": 0, "capacity": pr["capacity"], "gate": 0.0, "ppv_buys": 0, "ppv": 0.0, "tv": 0.0, "sponsors": 0.0,
			"purses": 0.0, "production": loss, "bonus": 0.0, "profit": -loss - wasted, "draw": 0.0, "finishes": 0, "fotn": -1, "potn": []}
		if not cancelled.is_empty():
			ev.report["retail"] = cancelled
		_keep_week_notes(ev, keep0)
		w.add_news("organizacao", "%s cancelada: sem lutas no card. A organização perde dinheiro e prestígio." % ev.name, [], true)
		Season.on_night(w, ev, true)
		return ev.report
	var host_fee := float(pr.get("host_fee", 0.0))
	var income: float = host_fee + float(pr["gate"]) + float(pr["ppv"]) + float(pr["tv"]) + float(pr["sponsors"])
	var cost: float = purses + float(pr["production"]) + paid_bonus
	var store: Dictionary = pr.get("retail", {})
	income += float(store.get("gross", 0.0))
	cost += float(store.get("cost", 0.0))
	if t != null:
		t.add_money(w.week, "%s: bilheteria (%s pessoas)" % [ev.name, Fmt.thousands(int(pr["crowd"]))], float(pr["gate"]))
		if ev.ppv and float(pr["ppv"]) > 0.0:
			t.add_money(w.week, "%s: pay-per-view (%s compras)" % [ev.name, Fmt.thousands(int(pr["ppv_buys"]))], float(pr["ppv"]))
		t.add_money(w.week, "%s: direitos de TV%s" % [ev.name, " com bônus de audiência" if float(pr["tv_bonus"]) > 0.0 else (" com desconto de audiência" if float(pr["tv_bonus"]) < 0.0 else "")], float(pr["tv"]))
		t.add_money(w.week, "%s: patrocínio" % ev.name, float(pr["sponsors"]))
		if host_fee > 0.0:
			t.add_money(w.week, "%s: acordo de sede em %s" % [ev.name, ev.city], host_fee)
		if not store.is_empty():
			if store.mode == "own":
				t.add_money(w.week, "%s · vendas da loja" % ev.name, store.gross)
				t.add_money(w.week, "%s · lote, equipe e taxa da arena" % ev.name, -float(store.cost))
			else:
				t.add_money(w.week, "%s · licença da loja" % ev.name, store.gross)
		t.add_money(w.week, "%s: bolsas" % ev.name, -purses)
		t.add_money(w.week, "%s: produção e arena" % ev.name, -float(pr["production"]))
		if paid_bonus > 0.0:
			t.add_money(w.week, "%s: bônus da noite" % ev.name, -paid_bonus)
		# Reputação: noite cheia de estrelas e de finalizações faz a organização crescer. Casa
		# cheia dá prestígio; arena vazia na transmissão tira.
		var n := event_bouts(w, ev).size()
		var gain := (float(pr["draw"]) - 50.0) / 60.0 + finishes * 0.06 - maxf(0.0, ev.slots - n) * 0.25 + Venue.fill_rep(ev, int(pr["crowd"]))
		t.reputation = clampf(rep + prestige_gain(rep, gain), 1.0, 100.0)
	ev.closed = true
	var keep := ev.report
	ev.report = {"crowd": pr["crowd"], "capacity": pr["capacity"], "gate": pr["gate"], "ppv_buys": pr["ppv_buys"], "ppv": pr["ppv"],
		"host_fee":host_fee, "tv": pr["tv"], "sponsors": pr["sponsors"], "purses": purses, "production": pr["production"], "bonus": paid_bonus,
		"profit": income - cost, "draw": pr["draw"], "finishes": finishes, "fotn": fotn, "potn": potn,
		"ticket": pr["ticket"], "viewers": pr["viewers"], "tv_bonus": pr["tv_bonus"], "venue": ev.venue, "price_level": ev.ticket,
		"ppv_in_deal": pr["ppv_in_deal"], "partner": String(w.tv.get("partner", ""))}
	if not store.is_empty():
		ev.report["retail"] = store
	_keep_week_notes(ev, keep)
	Publico.noite(w, ev)
	var txt := "%s em %s: %s pessoas" % [ev.name, ev.city, Fmt.thousands(int(pr["crowd"]))]
	if ev.ppv:
		txt += ", %s compras de pay-per-view" % Fmt.thousands(int(pr["ppv_buys"]))
	txt += ". Resultado da noite: %s." % Fmt.money(income - cost)
	if not names.is_empty():
		txt += " Bônus: " + ", ".join(names) + "."
	w.add_news("organizacao", txt, [], true)
	Season.on_night(w, ev)
	if w.support.has(Eliminators.KEY):
		Eliminators.update(w)
	Achievements.check(w)
	return ev.report


## O relatório da noite é refeito no fechamento: as marcas da semana (coletiva já sorteada,
## falas da coletiva) continuam nele.
static func _keep_week_notes(ev: FightEvent, old: Dictionary) -> void:
	for k: String in old:
		if k != "sales" and not ev.report.has(k):
			ev.report[k] = old[k]


## Quanto do resultado de uma noite vira prestígio: quanto maior a liga, mais difícil crescer
## (de 55 para 65 é um ano bom; de 85 para 95 são anos de noites grandes). O tombo de uma noite
## ruim pesa mais para quem tem mais nome a perder.
static func prestige_gain(rep: float, raw: float) -> float:
	if raw <= 0.0:
		return raw * clampf(rep / 100.0, 0.25, 0.9) * 0.6
	return raw * clampf((106.0 - rep) / 100.0, 0.05, 0.6) * 0.45


## Estrutura contratada e orçamento de expansão no ritmo normal da liga.
static func budget(w: GameWorld) -> float:
	var t := w.user_team()
	var rep := t.reputation if t != null else 50.0
	return snappedf(OVERHEAD + rep * OVERHEAD_REP, 10000.0)


## Abaixo de oito semanas de caixa, a direção adia campanhas e expansão.
## Custos fixos e a maior parte da verba variável continuam obrigatórios.
const RESERVE_WEEKS := 8.0
const FLEX_SHARE := 0.45


static func overhead(w: GameWorld) -> float:
	var t := w.user_team()
	var full := budget(w)
	if t == null:
		return full
	return overhead_for(full, t.balance)


static func overhead_for(full: float, cash: float) -> float:
	var shortfall := clampf(1.0 - cash / (RESERVE_WEEKS * full), 0.0, 1.0)
	var saving := snappedf((full - OVERHEAD) * FLEX_SHARE * shortfall, 10000.0)
	return full - saving


## Só o lucro disponível acima da reserva operacional pode sair da liga.
static func dividend(w: GameWorld, result: float) -> float:
	var t := w.user_team()
	if result <= 0.0 or t == null:
		return 0.0
	var free := maxf(0.0, t.balance - budget(w) * 6.0)
	return floorf(minf(result * DIVIDEND, free) / 10000.0) * 10000.0


## Folha semanal da organização.
static func weekly(w: GameWorld) -> void:
	var t := w.user_team()
	if t == null:
		return
	t.add_money(w.week, "Folha e estrutura da organização", -overhead(w))
	# Prestígio não se sustenta sozinho: acima de 50 ele escorre sem noites boas, e escorre
	# bem mais rápido lá no alto (perto de 1 ponto por ano em 70, 4 em 90, 5 em 95).
	if t.reputation > 50.0:
		t.reputation -= pow(t.reputation - 50.0, 2.0) * 0.00005
	elif t.reputation < 40.0:
		# Liga com história não some: lá embaixo o prestígio se recupera devagar sozinho.
		t.reputation += (40.0 - t.reputation) * 0.003


## Registra um campeão novo na história do cinturão.
## O cinturão ficou vago sem luta: a linhagem guarda quando e por quê (`fim`, `fim_w`).
static func record_vacate(w: GameWorld, div: String, f: Fighter, why: String) -> void:
	# A abertura de uma carreira pode não ter a ficha completa do reinado.
	# Registra a saída sem inventar a data em que o atleta ganhou o título.
	var last: Dictionary = w.event_counters.get("_vacated", {})
	last[div] = {"id": f.id, "name": f.display_name(), "fim": why, "fim_w": w.week}
	w.event_counters["_vacated"] = last
	var hist: Array = w.title_history.get(div, [])
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		if String(h.get("how", "")).begins_with("interino,"):
			continue
		if int(h.get("id", -1)) == f.id and not h.has("fim_w"):
			h["fim"] = why
			h["fim_w"] = w.week
		return


## Só descreve o reinado que encerrou a vaga atual. O histórico serve
## para as carreiras anteriores à criação do registro de vacância.
static func vacancy(w: GameWorld, div: String) -> Dictionary:
	if int(w.champions.get(div, -1)) >= 0:
		return {}
	var last: Dictionary = w.event_counters.get("_vacated", {}).get(div, {})
	if not last.is_empty():
		return last
	var hist: Array = w.title_history.get(div, [])
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		if not String(h.get("how","")).begins_with("interino,"):
			return h if h.has("fim_w") and h.has("fim") else {}
	return {}


static func vacancy_text(w: GameWorld, div: String) -> String:
	var h := vacancy(w, div)
	if h.is_empty():
		return I18n.t("Sem motivo registrado nesta carreira.")
	return "%s · %s · %s" % [GameWorld.week_short(int(h.fim_w)), h.get("name",""), I18n.t(h.fim)]


static func record_title(w: GameWorld, div: String, f: Fighter, how: String, ev_name: String) -> void:
	if not how.begins_with("interino,") and w.event_counters.has("_vacated"):
		w.event_counters["_vacated"].erase(div)
	if not w.title_history.has(div):
		w.title_history[div] = []
	(w.title_history[div] as Array).append({"week": w.week, "id": f.id, "name": f.display_name(), "how": how, "event": ev_name})


## Uma eliminatória disputa a preferência pela próxima oferta de cinturão,
## sem alterar o ranking ou transformar o vencedor em campeão interino.
static func division_reason(w: GameWorld, fa: Fighter, fb: Fighter, kind: String) -> String:
	if not w.is_president() or fa == null or fb == null or fa.id == fb.id or fa.division != fb.division:
		return "Confronto indisponível."
	if kind == "title":
		return title_reason(w, fa, fb)
	if kind == "interim":
		var fid := Eliminators.priority(w, fa.division)
		if fid >= 0 and w.rank_of(w.fighter(fid)) <= 8 and fid not in [fa.id, fb.id]:
			return "O vencedor da eliminatória tem prioridade para o interino."
		return Titles.interim_reason(w, fa, fb)
	if kind != "qualifier" or Eliminators.active(w, fa.division):
		return "Já há uma eliminatória ou prioridade em vigor."
	for f: Fighter in [fa, fb]:
		if w.rank_of(f) < 1 or w.rank_of(f) > 10 or w.is_interim(f):
			return "Escolha dois desafiantes do top 10."
	return ""


## Uma data listada na tela segue os mesmos bloqueios usados no envio.
static func division_date_reason(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, kind: String) -> String:
	if ev == null or w.event(ev.id) != ev or ev.week <= w.week or ev.tier != 2 or ev.report.has("sales"):
		return "A data não está mais disponível."
	var why := division_reason(w,fa,fb,kind)
	return why if not why.is_empty() else book_reason(w, ev, fa, fb, kind in ["title", "interim"])


static func division_offer(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, kind: String, mult: float) -> Dictionary:
	if mult not in PURSE_STEPS:
		return {"ok":false, "text":"A oferta não está mais disponível."}
	var why := division_date_reason(w,ev,fa,fb,kind)
	if why != "":
		return {"ok":false,"text":why}
	var result := offer_bout(w, ev, fa, fb, kind == "title", false, mult, kind == "interim")
	if result.ok and kind == "qualifier":
		Eliminators.record(w, w.bout(result.bout))
	return result
