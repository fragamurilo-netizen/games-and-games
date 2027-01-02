class_name Reality
extends RefCounted
## O reality da organização (presidente): "A Casa da Luta", uma temporada por ano. Em fevereiro o
## presidente escolhe a dupla de técnicos entre três (a rivalidade que ele quer construir); os
## dois treinam quatro ou oito prospectos cada, da mesma categoria, numa chave de 8 ou 16 em
## episódios semanais (lutas de verdade, no motor). Os dois finalistas lutam ao vivo numa noite
## da liga, na mesma noite em que os técnicos se enfrentam. Quem vence a final ganha lugar na liga
## (entra no ranking perto do top 15) e fama; a temporada rende TV, prestígio e a confiança dos
## sócios.
##
## Estado em `GameWorld.reality`: {n (temporadas), y (ano da última), s (a temporada atual), past
## [{n, y, win, name, c, score}]}. A temporada: {n, st ("escolha", "casa", "final", "fim"), until,
## opts [[a, b, div]], c [a, b], div, team {id: 0|1}, pairs [[a, b]], res [vencedor por luta],
## next (próxima luta a marcar), bouts {bout: luta}, score [0, 0], ep, round, fin, fb, cb}.
## No lutador: `promo["rs"]` = na casa; `promo["rc"]` = técnico; `promo["rsw"]` = venceu a temporada.

const SHOW := "A Casa da Luta"
const MONTH := 2
const CHOOSE_WEEKS := 3
## Prazo vencido sem dupla livre: por quantas semanas ainda procura, já com os oito primeiros do ranking.
const EXTRA_WEEKS := 4
const COACH_DEPTH := 4
const LATE_DEPTH := 8
const PROD_COST := 1500000.0
const EPISODE_FEE := 500000.0
const FIGHTS_PER_EP := 2
const PURSE := 5000.0
## Quem pode se inscrever é a regra dos testes de verdade: de 21 a 34 anos, com três lutas profissionais (ufc.com/news/tuf-28-application).
## Entre eles, os de mais potencial entram primeiro.
const MIN_AGE := 21
const MAX_AGE := 34
const MIN_FIGHTS := 3
const MAX_LOSSES := 6
const FINALE_GAP := 3
## A chave leva semanas: um prospecto ainda em descanso cabe nela e luta num episódio mais à frente.
const REST_WEEKS := 4
## Os técnicos só se enfrentam no fim da temporada, uns três meses depois: o descanso da última luta cabe dentro da casa.
const COACH_REST := 9


static func season(w: GameWorld) -> Dictionary:
	return w.reality.get("s", {})


static func state(w: GameWorld) -> String:
	return String(season(w).get("st", ""))


## O save volta com os números em ponto flutuante: as listas usadas com `has` voltam a inteiros.
static func load_fix(d: Dictionary) -> Dictionary:
	var s: Dictionary = d.get("s", {})
	for k: String in ["n", "y", "until", "next", "ep", "round", "start", "fin", "fb", "cb", "win"]:
		if s.has(k):
			s[k] = int(s[k])
	for k: String in ["res", "c", "score"]:
		if s.has(k):
			s[k] = (s[k] as Array).map(func(x) -> int: return int(x))
	if s.has("pairs"):
		s["pairs"] = (s["pairs"] as Array).map(func(p: Array) -> Array: return [int(p[0]), int(p[1])])
	if s.has("opts"):
		s["opts"] = (s["opts"] as Array).map(func(o: Array) -> Array: return [int(o[0]), int(o[1]), String(o[2])])
	for k: String in ["team", "bouts"]:
		if s.has(k):
			var m: Dictionary = s[k]
			for key in m.keys():
				m[key] = int(m[key])
	for k: String in ["n", "y"]:
		if d.has(k):
			d[k] = int(d[k])
	for p: Dictionary in d.get("past", []):
		for k: String in ["n", "y", "win"]:
			p[k] = int(p.get(k, 0))
		p["score"] = (p.get("score", [0, 0]) as Array).map(func(x) -> int: return int(x))
	return d


## Gravando ou esperando a final: não pode ser marcado em outra luta.
static func busy(f: Fighter) -> bool:
	return f != null and (f.promo.has("rs") or f.promo.has("rc"))


static func round_name(n: int) -> String:
	match n:
		2:
			return "Final"
		4:
			return "Semifinal"
		8:
			return "Quartas de final"
	return "Oitavas de final"


# --- Semana ----------------------------------------------------------------------------------------

## Depois das lutas da semana (Career.advance_week, já com `w.week` da semana nova).
static func week(w: GameWorld) -> void:
	if not w.is_president() or w.user_team() == null:
		return
	var st := state(w)
	if (st == "" or st == "fim") and w.month() == MONTH and int(w.reality.get("y", -1)) < w.year():
		_open(w)
		return
	match st:
		"escolha":
			if w.week >= int(season(w)["until"]):
				var pairs := available_options(w)
				if pairs.is_empty() and w.week < int(season(w)["until"]) + EXTRA_WEEKS:
					# Os anunciados se machucaram ou foram para um card. Espera outro técnico ficar livre.
					return
				if pairs.is_empty():
					season(w)["st"] = "fim"
					w.add_news("organizacao", "%s fica sem temporada. Nenhuma categoria reuniu dois técnicos livres e oito prospectos." % SHOW)
				else:
					choose(w, 0, pairs)
		"casa":
			_house(w)
		"final":
			_finale(w)


## Fevereiro: três duplas de técnicos na mesa.
static func _open(w: GameWorld) -> void:
	# Sem dupla nesta semana, tenta de novo até o fim do mês.
	var opts := options(w)
	if opts.is_empty():
		return
	w.reality["y"] = w.year()
	var n := int(w.reality.get("n", 0)) + 1
	w.reality["n"] = n
	w.reality["s"] = {"n": n, "st": "escolha", "until": w.week + CHOOSE_WEEKS, "opts": opts}
	w.add_news("organizacao", "%s %d vai começar: escolha a dupla de técnicos até %s." % [SHOW, n, GameWorld.week_text(w.week + CHOOSE_WEEKS)], [], true)


## As duplas possíveis: em cada categoria, o campeão (ou o primeiro) contra o melhor nome livre
## entre os três primeiros; rivalidade conta. Só categoria com prospectos para a chave.
static func options(w: GameWorld, depth := COACH_DEPTH) -> Array:
	var scored: Array = []
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var np := prospects(w, div).size()
		if np < 8:
			continue
		var top: Array = []
		var champ := w.fighter(int(w.champions.get(div, -1)))
		if champ != null:
			top.append(champ)
		for id: int in (w.rankings.get(div, []) as Array).slice(0, depth):
			top.append(w.fighter(id))
		top = top.filter(func(f: Fighter) -> bool: return _coach_free(w, f, div))
		if top.size() < 2:
			continue
		var a: Fighter = top[0]
		var best: Fighter = null
		var best_s := -1.0
		for b: Fighter in top.slice(1, 4):
			var sc := b.popularity + Rivalry.heat(w, a, b) * 2.0
			if sc > best_s:
				best_s = sc
				best = b
		# Casa cheia (16) vale mais que meia casa.
		scored.append([a.popularity + best_s + (40.0 if np >= 16 else 0.0), [a.id, best.id, div]])
	scored.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	return scored.slice(0, 3).map(func(x: Array) -> Array: return x[1])


## Prospectos da categoria: profissionais fora da liga, na idade e com as lutas dos testes, livres (ver
## `_free`); os de mais potencial primeiro.
static func prospects(w: GameWorld, div: String) -> Array:
	var out: Array = []
	for f: Fighter in w.in_division(div):
		if f.retired or not f.is_pro() or Org.eligible(w, f) or busy(f) or Rival.signed(f) or Leagues.signed(f):
			continue
		if Promotions.expanded(w) and not Promotions._outside(w, f):
			continue
		if not _free(w, f) or not _admissible(w,f,REST_WEEKS) or w.age_of(f) < MIN_AGE or w.age_of(f) > MAX_AGE or f.fights() < MIN_FIGHTS or int(f.record["l"]) > MAX_LOSSES:
			continue
		out.append(f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.potential > b.potential)
	return out


## Livre para a casa: sem luta marcada, ou com luta de evento regional ou continental que ainda
## não chegou à semana da luta (sai do card para entrar no reality).
static func _free(w: GameWorld, f: Fighter) -> bool:
	if f.bout_id < 0:
		return true
	var b := w.bout(f.bout_id)
	if b == null or b.status != "marcada":
		return b == null
	var ev := w.event(b.event_id)
	return ev != null and ev.tier < 2 and ev.kind == "" and ev.week > w.week + 1


## Pode entrar na produção agora. Para os prospectos que vieram de outro
## card, a liberação da vaga antiga continua sob responsabilidade de choose.
## `wait`: até quantas semanas de descanso ainda servem.
static func _admissible(w: GameWorld, f: Fighter, wait := 1) -> bool:
	return f.injury.is_empty() and f.suspension <= 0 and not Doping.suspended(f) and Matchmaker.free_from(w,f) <= w.week + wait and not Vida.blocked(f,w.week + 1)


static func _coach_free(w: GameWorld, f: Fighter, div: String) -> bool:
	return f != null and f.division == div and not f.retired and f.bout_id < 0 and _admissible(w, f, COACH_REST) and not busy(f) and not Rival.signed(f) and not Leagues.signed(f)


static func _viable(w: GameWorld, pair: Array) -> bool:
	var div := String(pair[2])
	return _coach_free(w, w.fighter(int(pair[0])), div) and _coach_free(w, w.fighter(int(pair[1])), div) and prospects(w, div).size() >= 8


## As três semanas de prazo podem mudar o elenco. Mantém a ordem das
## duplas anunciadas que ainda podem assumir. Só refaz a seleção se faltar dupla.
static func available_options(w: GameWorld) -> Array:
	if state(w) != "escolha":
		return []
	var s := season(w)
	var valid: Array = s.get("opts", []).filter(func(pair: Array) -> bool: return _viable(w, pair))
	if not valid.is_empty():
		return valid
	return options(w, LATE_DEPTH if w.week >= int(s["until"]) else COACH_DEPTH)


## A escolha do presidente: monta a casa (chave, times) e paga a produção.
static func choose(w: GameWorld, i: int, offered: Array = []) -> void:
	var s := season(w)
	var opts: Array = s.get("opts", []) if offered.is_empty() else offered
	if state(w) != "escolha" or i < 0 or i >= opts.size():
		return
	var o: Array = opts[i]
	var ca := w.fighter(int(o[0]))
	var cb := w.fighter(int(o[1]))
	var div := String(o[2])
	var pool := prospects(w, div)
	var size := 16
	while size > pool.size() and size > 8:
		size /= 2
	if not _coach_free(w, ca, div) or not _coach_free(w, cb, div) or pool.size() < 8:
		# Nunca substituir uma escolha manual nem cobrar uma produção sem elenco.
		return
	pool = pool.slice(0, size)
	for f: Fighter in pool:
		f.promo["rs"] = int(s["n"])
	for f: Fighter in pool:
		if f.bout_id >= 0 and w.bout(f.bout_id) != null:
			Career.cancel_bout(w, w.bout(f.bout_id), "entrou em %s" % SHOW, f.id)
	# Escolha dos times: um de cada vez, o técnico A primeiro.
	var team := {}
	var a_side: Array = []
	var b_side: Array = []
	for k in pool.size():
		var f: Fighter = pool[k]
		var side := 0 if (k % 4 == 0 or k % 4 == 3) else 1
		team[str(f.id)] = side
		(a_side if side == 0 else b_side).append(f.id)
	# Primeira rodada: sempre um de cada time.
	var pairs: Array = []
	for k in mini(a_side.size(), b_side.size()):
		pairs.append([a_side[k], b_side[b_side.size() - 1 - k]])
	# Quem já está descansado abre a temporada; os outros lutam nos episódios seguintes.
	var rested := func(p: Array) -> int: return maxi(w.week + 1, maxi(Matchmaker.free_from(w, w.fighter(p[0])), Matchmaker.free_from(w, w.fighter(p[1]))))
	var order: Array = range(pairs.size()).map(func(k: int) -> Array: return [rested.call(pairs[k]), k])
	order.sort()
	pairs = order.map(func(o2: Array) -> Array: return pairs[int(o2[1])])
	ca.promo["rc"] = int(s["n"])
	cb.promo["rc"] = int(s["n"])
	s.erase("opts")
	s.merge({"st": "casa", "c": [ca.id, cb.id], "div": div, "team": team, "pairs": pairs, "res": [], "next": 0, "bouts": {}, "score": [0, 0],
		"ep": 0, "round": pairs.size() * 2, "start": w.week}, true)
	s["res"].resize(pairs.size())
	s["res"].fill(-1)
	w.user_team().add_money(w.week, "%s %d: produção" % [SHOW, int(s["n"])], -PROD_COST)
	Rivalry.add(w, ca, cb, 20.0, "técnicos rivais em %s" % SHOW)
	w.add_news("organizacao", "%s %d: %s e %s comandam %d prospectos dos %s. Os dois técnicos se enfrentam na final." % [
		SHOW, int(s["n"]), ca.display_name(), cb.display_name(), pool.size(), Matchmaker.division_name(div, true)], [ca.id, cb.id], true)
	_schedule(w)


## Na casa: lê o episódio da semana passada e marca o próximo.
static func _house(w: GameWorld) -> void:
	var s := season(w)
	var bouts: Dictionary = s["bouts"]
	var res: Array = s["res"]
	for key: String in bouts.keys():
		var b := w.bout(int(key))
		_verify(w,b)
		var k := int(bouts[key])
		if b != null and b.status == "marcada":
			continue
		var pair: Array = (s["pairs"] as Array)[k]
		var fa := w.fighter(int(pair[0]))
		var fb := w.fighter(int(pair[1]))
		var wid := int(b.result.get("winner_id", -1)) if b != null and b.status == "feita" else -1
		if wid < 0:
			# Empate ou luta que caiu: avança quem está inteiro e, entre os dois, o mais forte.
			var ok_a := fa.injury.is_empty()
			var ok_b := fb.injury.is_empty()
			wid = fa.id if (ok_a and not ok_b) or (ok_a == ok_b and fa.level() >= fb.level()) else fb.id
		res[k] = wid
		var side := int((s["team"] as Dictionary).get(str(wid), 0))
		(s["score"] as Array)[side] = int(s["score"][side]) + 1
		var winner := w.fighter(wid)
		Fame.add(w, winner, 4.0)
		bouts.erase(key)
	# Rodada fechada: os vencedores seguem.
	if not res.has(-1) and bouts.is_empty():
		if res.size() == 1:
			return
		if res.size() == 2:
			_book_finale(w)
			return
		var pairs: Array = []
		for k in range(0, res.size(), 2):
			pairs.append([res[k], res[k + 1]])
		for f: Fighter in w.fighters.values():
			if int(f.promo.get("rs", -1)) == int(s["n"]) and not res.has(f.id):
				f.promo.erase("rs")
		s["pairs"] = pairs
		var nr: Array = []
		nr.resize(pairs.size())
		nr.fill(-1)
		s["res"] = nr
		s["next"] = 0
		s["round"] = pairs.size() * 2
		w.add_news("organizacao", "%s %d: %s. Time %s %d × %d time %s." % [SHOW, int(s["n"]), round_name(int(s["round"])).to_lower() + " definidas" if int(s["round"]) > 2 else "final definida",
			w.fighter(int(s["c"][0])).short_name(), int(s["score"][0]), int(s["score"][1]), w.fighter(int(s["c"][1])).short_name()], [])
	_schedule(w)


## O vínculo com a própria casa impede o agendamento externo, mas não
## dispensa o descanso médico ou a suspensão entre duas lutas da chave.
static func _ready(w: GameWorld, f: Fighter, at: int, booked := -1) -> bool:
	return f != null and not f.retired and f.bout_id == booked and Matchmaker.free_from(w,f) <= at and not Vida.blocked(f,at)


## Se a situação mudou após marcar (inclusive em um save antigo), a
## produção não põe um suspenso na arena. O fluxo de luta caída resolve.
static func _verify(w: GameWorld, b: Bout) -> void:
	if b == null or b.status != "marcada":
		return
	for id: int in [b.a,b.b]:
		if not _ready(w,w.fighter(id),b.week,b.id):
			Career.cancel_bout(w,b,"indisponibilidade no reality")
			return


## Sem afastamento longo, conserva quem se classificou e adia a data.
## Quem perdeu a vaga por afastamento prolongado é substituído por um
## prospecto ainda fora da chave e sem compromisso em outro evento.
static func _prepare_pair(w: GameWorld, pair: Array) -> bool:
	var s := season(w)
	for side in 2:
		var old := int(pair[side])
		var f := w.fighter(old)
		if f != null and not f.retired and f.bout_id < 0 and f.division == s.div and Matchmaker.free_from(w,f) <= w.week + Matchmaker.BOOK_AHEAD:
			continue
		var reserve: Fighter
		for candidate: Fighter in prospects(w,s.div):
			if candidate.bout_id < 0 and not s.team.has(str(candidate.id)):
				reserve = candidate
				break
		if reserve == null:
			if f != null and not f.retired and f.division == s.div and f.bout_id < 0 and Matchmaker.free_from(w,f) < (1 << 30):
				continue
			# A temporada não pode prender todo o elenco se alguém se
			# aposentar e não restar ninguém habilitado na divisão.
			_release(w,s)
			s.st = "fim"
			w.add_news("organizacao","%s encerra a temporada sem campeão por falta de atletas aptos." % SHOW)
			return false
		if f != null:
			f.promo.erase("rs")
		reserve.promo.rs = int(s.n)
		s.team[str(reserve.id)] = int(s.team.get(str(old),side))
		pair[side] = reserve.id
		w.add_news("organizacao","%s entra como reserva em %s." % [reserve.display_name(),SHOW],[reserve.id])
	return true


static func _release(w: GameWorld, s: Dictionary) -> void:
	for f: Fighter in w.fighters.values():
		if int(f.promo.get("rs", -1)) == int(s["n"]) or int(f.promo.get("rc", -1)) == int(s["n"]):
			f.promo.erase("rs")
			f.promo.erase("rc")


## As duas lutas do mesmo episódio aguardam uma semana permitida para todos.
static func _schedule(w: GameWorld) -> void:
	var s := season(w)
	var pairs: Array = s["pairs"]
	var nxt := int(s["next"])
	if nxt >= pairs.size() or pairs.size() < 2 and int(s["round"]) <= 2:
		return
	var when := w.week + 1
	for ep: FightEvent in w.events.values():
		if ep.kind == "reality" and not ep.done:
			when = maxi(when,ep.week + 1)
	var lineup: Array[Fighter] = []
	for k in range(nxt, mini(nxt + FIGHTS_PER_EP,pairs.size())):
		if not _prepare_pair(w,pairs[k]):
			return
		for id: int in pairs[k]:
			var f := w.fighter(id)
			lineup.append(f)
			when = maxi(when,Matchmaker.free_from(w,f))
	# Um período religioso de um atleta pode coincidir com a volta do outro.
	while lineup.any(func(f: Fighter) -> bool: return Vida.blocked(f,when)):
		when += 1
	s["ep"] = int(s["ep"]) + 1
	var e := Calendar._new_event(w, when, 1, "Casa da Luta · ep. %d" % int(s["ep"]), "Las Vegas", "USA", FIGHTS_PER_EP)
	e.kind = "reality"
	for k in range(nxt, mini(nxt + FIGHTS_PER_EP, pairs.size())):
		var fa := w.fighter(int(pairs[k][0]))
		var fb := w.fighter(int(pairs[k][1]))
		var b := Matchmaker.make_bout(w, e, fa, fb, false, false)
		b.purse_a = {"show": PURSE, "win": PURSE}
		b.purse_b = {"show": PURSE, "win": PURSE}
		(s["bouts"] as Dictionary)[str(b.id)] = k
		s["next"] = k + 1
	if not w.tv.is_empty():
		w.user_team().add_money(w.week, "%s %d: episódio %d na TV" % [SHOW, int(s["n"]), int(s["ep"])], EPISODE_FEE)


## Os dois finalistas e os técnicos vão para a primeira noite da liga daqui a três semanas ou mais.
static func _book_finale(w: GameWorld) -> void:
	var s := season(w)
	var res: Array = s["res"]
	if not _prepare_pair(w,res):
		return
	var f1 := w.fighter(int(res[0]))
	var f2 := w.fighter(int(res[1]))
	var ev: FightEvent = null
	for e: FightEvent in Org.upcoming_events(w):
		if e.week >= w.week + FINALE_GAP and _ready(w,f1,e.week) and _ready(w,f2,e.week):
			ev = e
			break
	if ev == null:
		return
	for f: Fighter in w.fighters.values():
		if int(f.promo.get("rs", -1)) == int(s["n"]) and not res.has(f.id):
			f.promo.erase("rs")
	var room := ev.slots - Org.event_bouts(w, ev).size()
	if room < 2:
		ev.slots += 2 - room
	var fb := Matchmaker.make_bout(w, ev, f1, f2, false, false)
	s["fb"] = fb.id
	var ca := w.fighter(int(s["c"][0]))
	var cb := w.fighter(int(s["c"][1]))
	var coaches_ok := _ready(w,ca,ev.week) and _ready(w,cb,ev.week) and ca.promo.has("rc") and cb.promo.has("rc") \
		and ca.injury.is_empty() and cb.injury.is_empty() and not Rival.signed(ca) and not Rival.signed(cb) and not Leagues.signed(ca) and not Leagues.signed(cb) and ca.division == cb.division
	if coaches_ok:
		var champ := int(w.champions.get(ca.division, -1))
		var title := (champ == ca.id or champ == cb.id) and Org.title_reason(w, ca, cb) == ""
		var cbout := Org.book(w, ev, ca, cb, title, true, 1.5)
		s["cb"] = cbout.id
	else:
		for c: Fighter in [ca, cb]:
			if c != null:
				c.promo.erase("rc")
	s["fin"] = ev.id
	s["st"] = "final"
	w.add_news("organizacao", "Final de %s %d na %s (%s): %s vs %s%s." % [SHOW, int(s["n"]), ev.name, GameWorld.fight_date_text(ev.week, true, ev.weekday()),
		f1.display_name(), f2.display_name(), (", e os técnicos %s e %s na luta principal" % [ca.short_name(), cb.short_name()]) if coaches_ok else ""], [f1.id, f2.id], true)


## Depois da noite da final: o campeão ganha lugar na liga e a temporada fecha.
static func _finale(w: GameWorld) -> void:
	var s := season(w)
	var ev := w.event(int(s.get("fin", -1)))
	if ev != null and not ev.closed and not ev.done and ev.week >= w.week:
		_verify(w,w.bout(int(s.get("fb",-1))))
		_verify(w,w.bout(int(s.get("cb",-1))))
		return
	var b := w.bout(int(s.get("fb", -1)))
	var res: Array = s["res"]
	var wid := -1
	if b == null or b.status != "feita" or b.result.get("overturned",false):
		# Reagendar a disputa, não entregar o título sem uma final válida.
		s.st = "casa"
		s.erase("cb")
		s.erase("fb")
		s.erase("fin")
		for id: int in s.c:
			w.fighter(id).promo.erase("rc")
		_book_finale(w)
		return
	wid = int(b.result.get("winner_id", -1))
	if wid < 0:
		var f1 := w.fighter(int(res[0]))
		var f2 := w.fighter(int(res[1]))
		wid = f1.id if f1.level() >= f2.level() else f2.id
	var champ := w.fighter(wid)
	Fame.add(w, champ, 12.0)
	if Promotions.expanded(w) and not Promotions.on_roster(w, champ):
		Promotions.sign_up(w, champ, "reality", Promotions.CONTRACT, false)
	champ.promo["rsw"] = int(s["n"])
	# Lugar na liga: entra no ranking perto do 15º da categoria.
	var lst: Array = w.rankings.get(champ.division, [])
	var at := mini(lst.size() - 1, Rankings.lgc_size(champ.division) + 4)
	if at >= 0:
		var ref := w.fighter(int(lst[at]))
		if ref != null and ref.rating > champ.rating:
			champ.rating = ref.rating + 1.0
	_release(w,s)
	Rankings.rebuild(w)
	var t := w.user_team()
	t.reputation = minf(100.0, t.reputation + 1.5)
	Season.nudge(w, 2.0, "%s %d foi ao ar até a final" % [SHOW, int(s["n"])])
	var ca := w.fighter(int(s["c"][0]))
	var cb := w.fighter(int(s["c"][1]))
	var past: Array = w.reality.get("past", [])
	var side := int((s["team"] as Dictionary).get(str(wid), 0))
	past.append({"n": int(s["n"]), "y": w.year(), "win": wid, "name": champ.display_name(), "c": [ca.display_name(), cb.display_name()], "score": s["score"],
		"wc": (ca if side == 0 else cb).short_name()})
	w.reality["past"] = past
	s["st"] = "fim"
	s["win"] = wid
	w.add_news("organizacao", "%s vence %s %d e ganha lugar na %s." % [champ.display_name(), SHOW, int(s["n"]), w.league_short()], [champ.id], true)


# --- Leitura para a interface ---------------------------------------------------------------------

## Quem ainda está na chave (os da rodada atual).
static func alive(w: GameWorld) -> Array:
	var s := season(w)
	var out: Array = []
	for p: Array in s.get("pairs", []):
		for id in p:
			var f := w.fighter(int(id))
			if f != null:
				out.append(f)
	return out


static func next_episode(w: GameWorld) -> FightEvent:
	var best: FightEvent = null
	for e: FightEvent in w.events.values():
		if e.kind == "reality" and e.week >= w.week and not e.done and (best == null or e.week < best.week):
			best = e
	return best
