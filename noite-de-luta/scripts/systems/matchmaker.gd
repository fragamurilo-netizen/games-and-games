class_name Matchmaker
extends RefCounted
const Journal := preload("res://scripts/systems/card_journal.gd")
## Quem luta com quem. As equipes rivais casam lutas entre si toda semana (perto no ranking, na
## mesma camada, sem revanche imediata); os lutadores do jogador recebem propostas de
## adversários perto deles no ranking e podem desafiar, como no LEATHER: perder atrasa os
## desafios para cima, e o campeão só defende o cinturão contra os primeiros da fila.

## Semanas mínimas de descanso entre lutas. Depois de uma disputa de cinturão (cinco rounds e
## um camp inteiro) o descanso é bem maior: campeão defende duas vezes por ano, não seis. É o
## que faz disputa de cinturão ser rara: não cabe uma em cada noite.
const REST := 7
const REST_TITLE := 24
## Janela de ranking para casar uma luta, por camada.
const WINDOW := [26, 12, 5]


static func rest_weeks(f: Fighter) -> int:
	if f.history.is_empty():
		return REST
	var last: Dictionary = f.history.back()
	var base := REST_TITLE if bool(last.get("title", false)) or bool(last.get("interim", false)) else REST
	if String(last.get("res", "")) == "D" and String(last.get("method", "")) in ["KO", "TKO"]:
		return base + 4
	return base


## Primeira semana em que o lutador pode lutar: o descanso da última luta (ver Health), a
## suspensão médica, a lesão (mais duas semanas para voltar a treinar) e a suspensão do antidoping.
static func free_from(w: GameWorld, f: Fighter) -> int:
	if f == null or f.retired or preload("res://scripts/systems/real_catalog.gd").memorial_block(w,f):
		return 1 << 30
	var wk := w.week
	if f.rest_until > -900:
		wk = maxi(wk, f.rest_until)
	elif not f.history.is_empty():
		# Save de antes do descanso inteligente: a regra antiga.
		wk = maxi(wk, f.last_fight_week + rest_weeks(f))
	if f.suspension > 0:
		wk = maxi(wk, w.week + f.suspension)
	if not f.injury.is_empty():
		wk = maxi(wk, w.week + int(f.injury.get("weeks", 1)) + 2)
	wk = maxi(wk, Doping.free_week(w, f))
	return wk


## Pode lutar na semana `week` (e não tem luta marcada)?
static func can_fight_on(w: GameWorld, f: Fighter, week: int) -> bool:
	return f != null and not f.retired and f.bout_id < 0 and free_from(w, f) <= week and not Vida.blocked(f, week) and not Reality.busy(f)


## Janela de marcação: as noites fecham o card de três a nove semanas antes.
const BOOK_AHEAD := 9


## Já pode marcar a próxima luta? (Sem luta marcada, sem lesão séria e com data livre dentro da
## janela de marcação: a luta fica para depois do descanso.)
static func bookable(w: GameWorld, f: Fighter) -> bool:
	if f == null or f.retired or f.bout_id >= 0 or Reality.busy(f):
		return false
	if w.role == "atleta" and f.id == int(w.athlete.get("id", -1)) and int((w.athlete.get("am", {"pro": 0}) as Dictionary).get("pro", -1)) < 0:
		# Ainda está no circuito amador: proposta de profissional só depois de assinar.
		return false
	if not f.injury.is_empty() and int(f.injury.get("weeks", 0)) > 2:
		return false
	return free_from(w, f) <= w.week + BOOK_AHEAD


static func ready_to_book(w: GameWorld, f: Fighter, margin: int = 0) -> bool:
	return f != null and f.injury.is_empty() and can_fight_on(w, f, w.week + margin)


## Bolsa pela camada, pelo ranking e pela fama: {show, win}.
## Bolsa no UFC pela posição no ranking, como na vida real: o estreante assina o "12 e 12" (bolsa
## e o mesmo de vitória), o meio do ranking fica entre 30 e 75 mil e o campeão, com a fama e a
## luta de cinturão, passa de meio milhão (a estrela que vende pay-per-view passa de 1 milhão).
## O total de uma noite fica perto do que a liga já pagava (uns 5 milhões): mais no topo, menos
## na base.
const UFC_PURSE := [[0, 300000.0], [1, 95000.0], [5, 70000.0], [10, 42000.0], [15, 28000.0]]
const UFC_ENTRY := 12000.0


static func purse(w: GameWorld, f: Fighter, tier: int, title: bool) -> Dictionary:
	var base: float = [2500.0, 10000.0, UFC_ENTRY][tier]
	var r := w.rank_of(f)
	var mult := 1.0
	if tier == 2:
		if r >= 0:
			for step: Array in UFC_PURSE:
				if r <= int(step[0]):
					base = float(step[1])
					break
	elif tier == 1:
		# Cada circuito paga do seu jeito (a liga asiática paga mais, a africana ainda engatinha)
		var cd: Dictionary = (DataDB.mma().get("circuits", {}) as Dictionary).get(Promotions.circuit_of(f), {})
		mult = float(cd.get("bolsa", 1.0))
		if r > 0 and r <= Rankings.lgc_size(f.division) + 10:
			mult *= 1.4
	mult *= 1.0 + f.popularity / 70.0
	if title:
		mult *= 1.6
	if not f.is_pro():
		# Estreia paga pouco, a não ser para quem os olheiros já viram ganhar medalha.
		mult *= 0.6 + 1.1 * float(f.vida.get("vitrine", 0.0))
	# Contrato renovado com aumento (ver Promotions).
	if tier == 2:
		mult *= float(f.promo.get("k", 1.0))
	var show := maxf(1000.0, snappedf(base * mult, 500.0))
	if tier == 2:
		show = maxf(show, float(f.promo.get("legend_fee", 0.0)))
	return {"show": show, "win": show}


static func make_bout(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, title: bool = false, main: bool = false) -> Bout:
	# Corner vermelho para o mais bem ranqueado (o campeão sempre).
	var ra := w.rank_of(fa)
	var rb := w.rank_of(fb)
	var a_first := (ra >= 0 and (rb < 0 or ra <= rb))
	var x := Bout.new()
	x.id = w.new_id()
	x.event_id = ev.id
	x.week = ev.week
	x.a = fa.id if a_first else fb.id
	x.b = fb.id if a_first else fa.id
	x.division = fa.division
	x.title = title
	if not title and ev.tier == 0 and RealWorld.is_real(w) and not Houses.active(w):
		x.belt = RealOrgs.regional_belt(w, ev, fa, fb)
		if not x.belt.is_empty():
			x.billing = 3
	x.main_event = main or title
	x.rounds = 5 if (title or (main and ev.tier == 2)) else 3
	x.purse_a = purse(w, w.fighter(x.a), ev.tier, title)
	x.purse_b = purse(w, w.fighter(x.b), ev.tier, title)
	w.bouts[x.id] = x
	Promotions.fit_rounds(w, x)
	if x.main_event:
		ev.bouts.append(x.id)
	else:
		ev.bouts.insert(0, x.id)
	fa.bout_id = x.id
	fb.bout_id = x.id
	# A ordem do card sai pelo peso de cada luta. Nas noites do presidente quem escolhe a
	# principal é ele (Org.book); nas outras a mais pesada sobe sozinha.
	Card.refresh(w, ev)
	Journal.started_booking(w,ev,x)
	return x


static func _last_opp(f: Fighter) -> int:
	if f.history.is_empty():
		return -1
	return int((f.history.back() as Dictionary).get("opp", -1))


## Só a disputa de cinturão justifica separar o camp da mesma academia.
static func teammates(a: Fighter, b: Fighter) -> bool:
	return a.team_id >= 0 and a.team_id == b.team_id


static func _earned_shot(w: GameWorld, f: Fighter) -> bool:
	var rank := w.rank_of(f)
	if rank in [0, 1] or w.is_interim(f) or (rank in [2, 3] and f.streak >= 2):
		return true
	if rank < 1 or rank > 15:
		return false
	if shot_promised(w, f):
		return true
	return w.is_president() and w.support.has(Org.Eliminators.KEY) and Org.Eliminators.priority(w, f.division) == f.id


static func can_face(w: GameWorld, fa: Fighter, fb: Fighter, belt := false) -> bool:
	return face_reason(w, fa, fb, belt) == ""


## Por que os dois não podem se enfrentar ("" = podem).
static func face_reason(w: GameWorld, fa: Fighter, fb: Fighter, belt := false) -> String:
	if fa.id == fb.id or fa.division != fb.division:
		return "Os dois precisam ser da mesma categoria."
	if teammates(fa, fb):
		if not belt:
			return I18n.t("Mesma academia · só pelo cinturão.")
		if not _earned_shot(w, fa) or not _earned_shot(w, fb):
			return I18n.t("A equipe só aceita o líder da fila ou um top 3 com duas vitórias seguidas.")
	if Vida.are_siblings(fa, fb):
		return "Os dois são irmãos."
	if Leagues.org_of(fa) != Leagues.org_of(fb):
		var x := fa if Leagues.signed(fa) else fb
		return "%s tem contrato com a %s." % [x.short_name(), Leagues.name_of(Leagues.org_of(x))]
	if Vida.same_clan(fa, fb) and w.rank_of(fa) != 0 and w.rank_of(fb) != 0:
		return "Os dois são da mesma terra e não aceitam lutar entre si."
	var last := _last_opp(fa) == fb.id or _last_opp(fb) == fa.id
	if not last and fa.history.size() < 4 and fb.history.size() < 4:
		return ""
	var n := Rivalry.meetings(fa, fb.id)
	if n >= 4:
		return "Já se enfrentaram %d vezes: essa luta o público não compra mais." % n
	if last and not Rivalry.rematch_ok(w, fa, fb):
		return "Revanche imediata só com motivo: luta apertada, rivalidade quente ou cinturão que trocou de mão."
	return ""


## Intervalo que as academias rivais deixam entre uma luta e a próxima (1.56.0): um camp inteiro,
## de 11 a 17 semanas fora do UFC, como no MMA de verdade, onde quase ninguém luta mais de
## três vezes por ano. Fixo por lutador e pela luta anterior. Antes, só o descanso médico separava
## as lutas e os profissionais fora do UFC lutavam mais de quatro vezes por ano.
static func camp_gap(w: GameWorld, f: Fighter) -> int:
	# No UFC o calendário da organização já espaça as lutas (2 a 3 por ano); o intervalo vale para
	# quem luta fora dele, onde se lutava mais de quatro vezes por ano.
	if Promotions.on_roster(w, f):
		return 0
	var gap := 11 + _gap_roll(f)
	if f.is_pro() and w.age_of(f) <= 25:
		if f.streak < 0 or (not f.ko_log.is_empty() and w.week - int(f.ko_log.back()) < 18):
			return maxi(15, gap + 2)
		if f.fights() < 10:
			return maxi(10, gap - 2)
	return gap


## A parte sorteada do intervalo, guardada por lutador enquanto a última luta for a mesma (o
## casamento pergunta isso milhares de vezes por semana). Só depende do lutador: não muda o mundo.
static var _gap_cache := {}


static func _gap_roll(f: Fighter) -> int:
	var c: Variant = _gap_cache.get(f.id)
	if c != null and (c as Vector2i).x == f.last_fight_week:
		return (c as Vector2i).y
	var g := absi(hash([f.id, f.last_fight_week, "camp"])) % 7
	_gap_cache[f.id] = Vector2i(f.last_fight_week, g)
	return g


## Casamentos das equipes rivais para os eventos das próximas semanas.
static func book_cpu(w: GameWorld) -> void:
	_title_fights(w)
	# Cinturões dos circuitos continentais e o Contender Series (ver Promotions).
	Promotions.book_cont_titles(w)
	Promotions.book_dwcs(w)
	# As noites das outras organizações, com o elenco e o cinturão de cada uma (3.65.0).
	var houses := Houses.active(w)
	if houses:
		Houses.book_cards(w)
	var pools := {}
	for f: Fighter in w.fighters.values():
		if f.retired or w.is_user_fighter(f) or not f.is_pro() or Leagues.signed(f):
			continue
		# Quem assinou com a liga rival só luta nas noites dela (Rival.book).
		if f.promo.has("rv") or (houses and Houses.exclusive(w, f)):
			continue
		# Na casa do reality (ou técnico dele): só luta nos episódios e na final (Reality).
		if Reality.busy(f):
			continue
		# Campeão (e interino) só luta valendo cinturão; o primeiro da fila espera a vez dele.
		if w.rank_of(f) == 0 or w.is_interim(f) or waiting_shot(w, f):
			continue
		# Ainda no meio do camp até para a última noite da janela: nem entra na fila (1.56.0).
		var tier := Rankings.tier_of(w, f)
		if not ready_to_book(w, f, 3 if tier < 2 else 6) or w.week + 8 - f.last_fight_week < camp_gap(w, f):
			continue
		var key := "%d|%s" % [tier, f.division]
		if not pools.has(key):
			pools[key] = []
		pools[key].append(f)
	# Amadores sem equipe também estreiam no regional, de vez em quando.
	for f: Fighter in w.fighters.values():
		if not f.retired and not f.is_pro() and f.team_id >= 0 and not w.is_user_fighter(f) and ready_to_book(w, f, 3) and w.week + 8 - f.last_fight_week >= camp_gap(w, f):
			var key := "0|%s" % f.division
			if not pools.has(key):
				pools[key] = []
			pools[key].append(f)
	# Uma organização do Mundo real tem prioridade sobre os próprios atletas,
	# inclusive os que estão um nível acima ou abaixo no circuito aberto.
	if RealWorld.is_real(w) and not houses:
		_book_hosts(w, pools)
	var homes := Ritmo.casas(w)
	for tier in [2, 1, 0]:
		# Presidente: as noites da liga são do jogador (o matchmaker dele completa à parte, Org).
		if tier == 2 and w.is_president():
			continue
		# O primeiro Fight Night do calendário real já chega com card anunciado.
		var first := 1 if tier == 2 and w.week == 0 and Calendar.ufc_calendar(w) else w.week + 2
		for ev: FightEvent in Calendar.open_events(w, tier, first, w.week + 8):
			if ev.kind != "":
				continue
			var cap := ev.slots - house_slots(w, ev)
			if ev.bouts.size() >= cap:
				continue
			# Só quem chega pronto a esta noite (descanso e camp): antes cada sorteio de quem ainda
			# estava no camp custava uma volta inteira do casamento (1.56.0).
			var prefix := "%d|" % tier
			var view := {}
			for key: String in pools:
				if key.begins_with(prefix):
					view[key] = (pools[key] as Array).filter(func(f: Fighter) -> bool: return can_fight_on(w, f, ev.week) and ev.week - f.last_fight_week >= camp_gap(w, f))
			var guard := 0
			var loc := {}
			while ev.bouts.size() < cap and guard < 40:
				guard += 1
				if not (_fill_top(w, ev, view, pools, homes, loc) if tier == 2 else _fill_one(w, ev, tier, view, pools, loc)):
					break
	Rival.book(w)


## Reserva até metade de cada card para confrontos internos. Quem não
## encontra par segue disponível à rotina normal, sem criar uma luta de favor.
static func _book_hosts(w: GameWorld, pools: Dictionary) -> void:
	var home := {}
	for key: String in pools:
		if key.begins_with("2|"):
			continue
		for f: Fighter in pools[key]:
			var org := RealOrgs.roster_code(w, f)
			if org.is_empty() or org in ["ufc", "one", "pfl"] or Promotions._holds_cont_belt(w, f):
				continue
			if not home.has(org):
				home[org] = []
			home[org].append(f)
	for tier in [1, 0]:
		for ev: FightEvent in Calendar.open_events(w, tier, w.week + 2, w.week + 8):
			var code := RealOrgs.host_code(ev)
			if not home.has(code) or ev.closed:
				continue
			var cap := mini(ev.slots - house_slots(w, ev), ceili(ev.slots * 0.5))
			if ev.bouts.size() >= cap:
				continue
			var available: Array = home[code].filter(func(f: Fighter) -> bool:
				return can_fight_on(w, f, ev.week) and ev.week - f.last_fight_week >= camp_gap(w, f))
			available.sort_custom(func(a: Fighter, b: Fighter) -> bool:
				var ac := int(w.cont_belts.get(RealOrgs.belt_key(code, a.division), -1)) == a.id
				var bc := int(w.cont_belts.get(RealOrgs.belt_key(code, b.division), -1)) == b.id
				if ac != bc:
					return ac
				return a.last_fight_week < b.last_fight_week if a.last_fight_week != b.last_fight_week else a.id < b.id)
			for f: Fighter in available:
				if ev.bouts.size() >= cap:
					break
				if f.bout_id >= 0:
					continue
				var best: Fighter = null
				var cost := INF
				for rival: Fighter in available:
					if rival.bout_id >= 0 or not can_face(w, f, rival):
						continue
					var gap := absf(f.rating - rival.rating)
					if gap > 210.0 or absf(f.level() - rival.level()) > 15.0:
						continue
					var diff := gap - Rivalry.pull(w, f, rival) * 2.0
					if diff < cost:
						cost = diff
						best = rival
				if best != null:
					make_bout(w, ev, f, best, false, false)
					for booked: Fighter in [f, best]:
						var key := "%d|%s" % [Rankings.tier_of(w, booked), booked.division]
						if pools.has(key):
							pools[key].erase(booked)


## Vaga da casa: cada noite guarda uma luta para as propostas das academias de fora (a do
## jogador) até duas semanas antes, ou enquanto houver proposta dele em aberto para ela. Sem isso
## o card enchia com nove semanas de antecedência e a luta do jogador sempre caía na última semana
## da janela (a primeira luta de quem acabava de assinar saía três meses depois).
static func house_slots(w: GameWorld, ev: FightEvent) -> int:
	if w.is_president():
		return 0
	if ev.week - w.week > 2:
		return 1
	for o: Dictionary in w.offers:
		if int(o.get("event", -1)) == ev.id:
			return 1
	return 0


## Estreia pela equipe: ainda não lutou desde que assinou (a primeira luta sai logo, na noite
## mais próxima, sem esperar a sorte da semana).
static func first_for_team(f: Fighter) -> bool:
	if f == null or f.bout_id >= 0 or f.team_since < -900:
		return false
	return f.history.is_empty() or int((f.history.back() as Dictionary).get("week", -999)) < f.team_since


## Proposta na hora da assinatura: quem chega à equipe já recebe a primeira luta.
static func first_offer(w: GameWorld, f: Fighter) -> void:
	if w.is_president() or not bookable(w, f) or w.rank_of(f) == 0:
		return
	for o: Dictionary in w.offers:
		if int(o["fighter"]) == f.id:
			return
	var o := _make_offer(w, f, null, true)
	if not o.is_empty():
		w.offers.append(o)


## O quanto o lutador é "da casa" numa noite: no regional, quem é do país do evento (ou treina
## numa academia de lá) e, menos, quem é da mesma região; no continental, quem é da região do
## circuito. O UFC é do mundo todo.
static func locality(w: GameWorld, ev: FightEvent, f: Fighter) -> float:
	if ev == null or ev.tier >= 2:
		return 1.0
	if f.vida.has("liga_real") and RealWorld.is_real(w):
		var host := RealOrgs.host_code(ev)
		if host != "" and RealOrgs.roster_code(w, f) == host:
			return 1.0
	var t := w.team(f.team_id)
	var here := ev.nation
	if f.nation == here or (t != null and t.nation == here):
		return 1.0
	var region := Promotions.circuit_of_nation(here)
	var same := Promotions.circuit_of(f) == region or (t != null and Promotions.circuit_of_nation(t.nation) == region)
	if same and ev.tier == 1:
		return 1.0
	var audience := Venue.following(w, f, ev.city, ev.week)
	return minf(1.0, (0.5 if same else 0.0) + audience * 0.65)


## Quanto pesa (em posições de ranking) casar alguém de fora da casa, por camada.
const AWAY_COST := [14.0, 9.0, 0.0]


## Quanto cada lutador é da casa nesta noite, guardado por noite: a conta não muda enquanto o card
## é montado, e o peso de cada categoria passava por todos os lutadores a cada luta casada (1.64).
static func _loc(w: GameWorld, ev: FightEvent, f: Fighter, cache: Dictionary) -> float:
	var v: Variant = cache.get(f.id)
	if v == null:
		v = locality(w, ev, f)
		cache[f.id] = v
	return v


## Promessa invicta do circuito: até os 29 anos e a oitava vitória, o promotor escolhe quem ela deve vencer.
static func protegida(w: GameWorld, f: Fighter) -> bool:
	return int(f.record.l) == 0 and int(f.record.w) < DEGRAU.size() and w.age_of(f) <= 29


## Quantos pontos de nível abaixo da promessa fica o adversário que o promotor procura, por número de vitórias: começa longe e vai
## subindo até quase parelho. Metade dos chamados para o Contender Series chega lá sem derrota por causa disso.
const DEGRAU := [13.0, 13.0, 12.0, 12.0, 11.0, 9.0, 7.0, 5.0]


## Quem assinou no Contender Series estreia contra quem dá para vencer: 56 de 81 venceram a primeira luta no UFC (temporadas 8 e 9).
static func _calouro(w: GameWorld, a: Fighter, b: Fighter) -> float:
	var na := String(a.promo.get("how", "")) == "dwcs" and Ritmo.experiencia(w, a) == 0
	var nb := String(b.promo.get("how", "")) == "dwcs" and Ritmo.experiencia(w, b) == 0
	if na == nb:
		return 0.0
	return clampf(0.35 * ((b.level() - a.level()) if na else (a.level() - b.level())) + 1.0, -1.5, 4.0)


## A promessa luta mais que os outros: entra na fila como se esperasse há quatro meses a mais (duas a três lutas por ano).
const VEZ := 16.0
## Ninguém do circuito está muito abaixo disto: o novato ainda verde pega outro novato.
const CHAO := 49.0


## A distância entre os dois na fila do circuito (`d`) vira a distância até o degrau que o promotor quer. Dois invictos só se cruzam
## quando a luta já vale alguma coisa.
static func promessa_cost(w: GameWorld, a: Fighter, b: Fighter, d: float) -> float:
	var pa := protegida(w, a)
	var pb := protegida(w, b)
	if not pa and not pb:
		return d
	if pa and pb:
		return d + (14.0 if int(a.record.w) > 0 and int(b.record.w) > 0 else 0.0)
	var f := a if pa else b
	var o := b if pa else a
	var off := o.level() - maxf(CHAO, f.level() - float(DEGRAU[int(f.record.w)]))
	return minf(9.0, off * 1.3) if off > 0.0 else off * -0.8


## `pools` é a fila desta noite (só quem chega pronto); `master`, a da semana, de onde sai quem já
## foi casado ou ficou sem par; `loc`, o quanto cada um é da casa nesta noite.
static func _fill_one(w: GameWorld, ev: FightEvent, tier: int, pools: Dictionary, master: Dictionary = {}, loc: Dictionary = {}) -> bool:
	var keys: Array = []
	var weights: Array = []
	for key: String in pools:
		if key.begins_with("%d|" % tier) and (pools[key] as Array).size() >= 2:
			keys.append(key)
			# A categoria com mais gente da casa disponível tem mais chance de entrar no card.
			var local := 0.0
			if tier < 2:
				for f: Fighter in pools[key]:
					local += _loc(w, ev, f, loc)
			weights.append(float((pools[key] as Array).size()) * (0.35 if tier < 2 else 1.0) + local)
	if keys.is_empty():
		return false
	var key: String = keys[RngUtil.weighted_index(w.rng, weights)]
	var pool: Array = pools[key]
	# Quem está parado há mais tempo luta primeiro (com um pouco de sorte no meio); quem é da casa
	# passa na frente, como se esperasse dois meses a mais.
	var wait := {}
	for f: Fighter in pool:
		wait[f.id] = float(f.last_fight_week) - (_loc(w, ev, f, loc) * 14.0 + (VEZ if protegida(w, f) else 0.0) if tier < 2 else 0.0)
	pool.sort_custom(func(x: Fighter, y: Fighter) -> bool: return float(wait[x.id]) < float(wait[y.id]))
	# 1.68: rivalidade quente vira luta. Se os dois estão na fila desta categoria e prontos para
	# esta noite, a organização casa os dois (é a luta que vende).
	var hot := _hot_pair(w, ev, pool)
	if not hot.is_empty():
		make_bout(w, ev, hot[0], hot[1], false, false)
		for arr: Array in [pool, master.get(key, pool)]:
			arr.erase(hot[0])
			arr.erase(hot[1])
		return true
	var fa: Fighter = pool[mini(pool.size() - 1, w.rng.randi_range(0, 2))]
	if tier < 2:
		var home: Array = pool.slice(0, 10).filter(func(x: Fighter) -> bool: return _loc(w, ev, x, loc) >= 0.5)
		if not home.is_empty():
			fa = home[mini(home.size() - 1, w.rng.randi_range(0, 1))]
	var full: Array = master.get(key, pool)
	if not can_fight_on(w, fa, ev.week) or ev.week - fa.last_fight_week < camp_gap(w, fa):
		pool.erase(fa)
		full.erase(fa)
		return true
	var ra := w.rank_of(fa)
	var best: Fighter = null
	var best_d := 9999.0
	for fb: Fighter in pool:
		if not can_face(w, fa, fb) or not can_fight_on(w, fb, ev.week) or ev.week - fb.last_fight_week < camp_gap(w, fb):
			continue
		var rb := w.rank_of(fb)
		if tier == 2 and Calendar.ufc_calendar(w) and not ufc_pair(ra, rb):
			continue
		var d := absf(float(ra if ra >= 0 else 999) - float(rb if rb >= 0 else 999))
		if tier < 2:
			d = promessa_cost(w, fa, fb, d)
		d += w.rng.randf_range(0.0, 3.0)
		d += (1.0 - _loc(w, ev, fb, loc)) * float(AWAY_COST[tier])
		# Rivalidade puxa a luta: quem tem história se encontra de novo. 1.68: puxa de verdade (a
		# 0,06 por grau, uma rivalidade com nome virava luta duas vezes por ano no mundo todo).
		# Em posições vizinhas, aproximar nível comprovado e momento esportivo.
		# O ranking e a rivalidade continuam tendo mais peso que o desempate.
		d += minf(1.6, absf(fa.rating - fb.rating) / 165.0)
		d += form_cost(fa, fb)
		d -= Rivalry.pull(w, fa, fb)
		# Trocação contra agarrada vende mais e varia o card; dois da mesma família se afastam um pouco.
		d -= style_pull(fa, fb)
		# Quem está subindo pega alguém da frente: a organização quer saber logo se é de verdade.
		if tier == 2:
			d -= Fase.pull(w, fa, fb, ra, rb)
		if d < best_d:
			best_d = d
			best = fb
	if best == null or best_d > WINDOW[tier] + 3.0:
		pool.erase(fa)
		full.erase(fa)
		return true
	make_bout(w, ev, fa, best, false, false)
	for arr: Array in [pool, full]:
		arr.erase(fa)
		arr.erase(best)
	return true


## Parte das lutas de quem está no ranking que é contra gente de fora dele: o nome que sobe contra quem guarda a porta.
## UFC de 2018 a 2026, pela posição seis semanas antes da luta.
const FORA_DO_RANKING := [0.13, 0.22, 0.60]


static func _abre_porta(rank: int) -> float:
	return 0.0 if rank < 1 or rank > 15 else float(FORA_DO_RANKING[0 if rank <= 5 else (1 if rank <= 10 else 2)])


## Abaixo do 15º a fila é só uma conta: dez posições ali valem três no ranking.
static func _degrau(r: int) -> float:
	return float(r) if r >= 0 and r <= 15 else 15.0 + (float(r if r >= 0 else 70) - 15.0) * 0.3


## Uma luta da noite da liga principal (4.63.0). Chama quem quer lutar agora (Ritmo.volta) e, fora dos Estados Unidos, quem é
## da casa; escolhe o adversário pela distância no ranking, pelo momento e pela experiência; e pergunta aos dois. Quem recusa
## fica anotado, e a liga passa ao nome seguinte. Réguas em tools/ritmo_real.json ("casamento").
static func _fill_top(w: GameWorld, ev: FightEvent, pools: Dictionary, master: Dictionary, homes: Dictionary, fila: Dictionary) -> bool:
	var abroad := ev.nation != "USA"
	var late := ev.week - w.week <= 4
	var keys: Array = []
	var weights: Array = []
	for key: String in pools:
		if not key.begins_with("2|"):
			continue
		var n := 0.0
		for f: Fighter in pools[key]:
			# A vontade de cada um nesta noite não muda enquanto o card se completa.
			if not fila.has(f.id):
				fila[f.id] = float(Ritmo.falta(w, f, ev.week)) - Ritmo.chamado(f, ev, homes)
			var k: float = fila[f.id]
			n += 1.0 if k <= 2.0 else (0.25 if k <= 8.0 else 0.0)
			if abroad and f.nation == ev.nation:
				n += 4.0
		if (pools[key] as Array).size() >= 2 and (n > 0.0 or late):
			keys.append(key)
			weights.append(n + 0.05)
	if keys.is_empty():
		return false
	var key: String = keys[RngUtil.weighted_index(w.rng, weights)]
	var pool: Array = pools[key]
	pool.sort_custom(func(x: Fighter, y: Fighter) -> bool: return float(fila[x.id]) < float(fila[y.id]) if fila[x.id] != fila[y.id] else x.id < y.id)
	var full: Array = master.get(key, pool)
	var hot := _hot_pair(w, ev, pool)
	if not hot.is_empty():
		make_bout(w, ev, hot[0], hot[1], false, false)
		for arr: Array in [pool, full]:
			arr.erase(hot[0])
			arr.erase(hot[1])
		return true
	var fa: Fighter = pool[mini(pool.size() - 1, w.rng.randi_range(0, 2))]
	if float(fila[fa.id]) > 8.0 and not late:
		fa = pool[0]
		if float(fila[fa.id]) > 8.0:
			# Ninguém desta categoria quer lutar agora: a noite se completa com as outras.
			pools.erase(key)
			return true
	var ra := w.rank_of(fa)
	var xa := Ritmo.experiencia(w, fa)
	var opens := w.rng.randf() < _abre_porta(ra)
	var cands: Array = []
	for fb: Fighter in pool:
		if not can_face(w, fa, fb):
			continue
		var rb := w.rank_of(fb)
		var d := w.rng.randf_range(0.0, 3.4)
		var a_in := ra >= 1 and ra <= 15
		var b_in := rb >= 1 and rb <= 15
		var gap := absf(_degrau(ra) - _degrau(rb))
		if a_in and b_in:
			if gap > (8.0 if mini(ra, rb) <= 5 else 10.0):
				continue
			d += gap * 0.6 + (4.0 if opens else 0.0)
		elif a_in or b_in:
			# Um no ranking e o outro não: só quando a porta abre, e quem entra por ela vem ganhando.
			var inside := fa if a_in else fb
			var coming := fb if a_in else fa
			if not (opens if a_in else float(absi(hash([w.seed, inside.id, inside.last_fight_week, "porta"])) % 100) < _abre_porta(rb) * 100.0):
				continue
			if coming.streak < 0 and inside.streak > 0:
				continue
			# Para o top 10, só quem está batendo na porta; do 11º ao 15º, qualquer nome que sobe.
			d += (gap * 0.4 if mini(ra if a_in else rb, 15) <= 10 else minf(gap * 0.45, 4.0)) - 0.5 * clampf(float(coming.streak), 0.0, 4.0)
		else:
			d += gap * 0.5
		d += clampf(float(fila[fb.id]), -8.0, 14.0) * 0.24
		d += minf(1.6, absf(fa.rating - fb.rating) / 165.0)
		d += _momento(fa, fb) + _calouro(w, fa, fb)
		var xb := Ritmo.experiencia(w, fb)
		if xa == 0 and xb == 0:
			d += 0.5
		elif mini(xa, xb) == 0:
			d += -0.9 if maxi(xa, xb) <= 3 else (1.2 if maxi(xa, xb) >= 9 else 0.0)
		var met := Rivalry.meetings(fa, fb.id)
		if met > 0:
			if not _de_novo(w, fa, fb):
				continue
			if Rivalry.heat(w, fa, fb) < Rivalry.REMATCH_HEAT:
				d += 4.5 * met
		if abroad and fa.nation == ev.nation and fb.nation == ev.nation:
			d += 2.0
		d -= Rivalry.pull(w, fa, fb) + style_pull(fa, fb) + Fase.pull(w, fa, fb, ra, rb)
		cands.append([d, fb])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]) if x[0] != y[0] else (x[1] as Fighter).id < (y[1] as Fighter).id)
	for i in mini(5, cands.size()):
		if float(cands[i][0]) > 13.0:
			break
		var fb: Fighter = cands[i][1]
		var no := Ritmo.recusa(w, fa, fb)
		if no != "":
			Ritmo.anota_recusa(w, fa, fb, no)
			continue
		no = Ritmo.recusa(w, fb, fa)
		if no != "":
			Ritmo.anota_recusa(w, fb, fa, no)
			continue
		make_bout(w, ev, fa, fb, false, false)
		for arr: Array in [pool, full]:
			arr.erase(fa)
			arr.erase(fb)
		return true
	# Sem par para esta noite: fica na fila para a próxima.
	pool.erase(fa)
	return true


## Podem se enfrentar de novo agora? Quem acabou de lutar um contra o outro só repete uma vez em cada dez.
static func _de_novo(w: GameWorld, a: Fighter, b: Fighter) -> bool:
	if a.history.is_empty() or b.history.is_empty() or int(a.history.back().get("opp", -1)) != b.id or int(b.history.back().get("opp", -1)) != a.id:
		return true
	return absi(hash([w.seed, mini(a.id, b.id), maxi(a.id, b.id), a.last_fight_week, "de novo"])) % 100 < 10


## Quem vem de vitória pega quem vem de vitória em 36% das lutas do UFC, derrota com derrota em 27% e um de cada em 34%.
static func _momento(a: Fighter, b: Fighter) -> float:
	var sa := clampi(a.streak, -3, 3)
	var sb := clampi(b.streak, -3, 3)
	if sa == 0 or sb == 0:
		return 0.0
	return 0.2 * absi(sa - sb) - (0.35 if signi(sa) == signi(sb) else 0.0)


## Momento e experiência parecidos (em posições de ranking), como o matchmaker do UFC faz: quem
## vem de vitória enfrenta quem vem de vitória, quem vem de derrota enfrenta quem vem de derrota
## (a luta de quem precisa reagir), e ninguém joga o embalado de três vitórias contra quem perdeu
## as duas últimas. Estreante enfrenta estreante ou quem tem poucas lutas, não o veterano de vinte.
## Negativo puxa a dupla; positivo afasta.
static func form_cost(a: Fighter, b: Fighter) -> float:
	if a == null or b == null:
		return 0.0
	var sa := clampi(a.streak, -3, 3)
	var sb := clampi(b.streak, -3, 3)
	var c := 0.0
	if sa != 0 and sb != 0:
		c += 0.35 * absi(sa - sb)
		if signi(sa) == signi(sb):
			c -= 0.5 + (0.4 if mini(absi(sa), absi(sb)) >= 2 else 0.0)
	var na := a.fights()
	var nb := b.fights()
	if mini(na, nb) <= 3:
		c += clampf((maxi(na, nb) - mini(na, nb) - 4) * 0.18, 0.0, 2.2)
	return c


## Quanto esta dupla puxa o card por contraste de escola (posições de ranking).
## Trocação × agarrada aproxima; dois da mesma família afastam. MMA completo não puxa.
static func style_pull(a: Fighter, b: Fighter) -> float:
	if a == null or b == null:
		return 0.0
	var fa := String(Styles.base(a.base).get("family", ""))
	var fb := String(Styles.base(b.base).get("family", ""))
	if fa == "" or fb == "" or fa == "completa" or fb == "completa":
		return 0.0
	if fa != fb:
		return 0.75
	return -0.2


## Regra do matchmaker do UFC na carreira real, inclusive quando a rivalidade
## ou a delegação ao assistente pularia a comparação de posições. O presidente
## continua livre para negociar exceções pessoalmente.
static func ufc_pair(ra: int, rb: int) -> bool:
	var top := mini(ra, rb)
	if top < 1:
		return false
	if top > 15:
		return true
	var gap := absi(ra - rb)
	return gap <= (5 if top <= 5 else 8)


## A rivalidade mais quente com os dois lados nesta fila e prontos para a noite ([a, b] ou []).
static func _hot_pair(w: GameWorld, ev: FightEvent, pool: Array) -> Array:
	# A revanche já na luta seguinte, sem cinturão, é rara no UFC: a rivalidade espera os dois lutarem com outros.
	if w.rivalries.is_empty() or pool.size() < 2:
		return []
	var ids := {}
	for f: Fighter in pool:
		ids[f.id] = f
	for k: String in w.rivalries:
		var h := float((w.rivalries[k] as Dictionary).get("heat", 0.0))
		if h < Rivalry.REMATCH_HEAT:
			continue
		var parts := k.split(":")
		var fa: Fighter = ids.get(int(parts[0]))
		var fb: Fighter = ids.get(int(parts[1]))
		if fa == null or fb == null or not can_face(w, fa, fb):
			continue
		if ev.tier == 2 and Calendar.ufc_calendar(w) and not ufc_pair(w.rank_of(fa), w.rank_of(fb)):
			continue
		if ev.tier == 2 and not _de_novo(w, fa, fb):
			continue
		if not can_fight_on(w, fa, ev.week) or not can_fight_on(w, fb, ev.week):
			continue
		if ev.week - fa.last_fight_week < camp_gap(w, fa) or ev.week - fb.last_fight_week < camp_gap(w, fb):
			continue
		if w.rng.randf() < 0.35 + h / 200.0:
			return [fa, fb]
	return []


## Disputas de cinturão nas noites da Liga Global: campeão contra o melhor desafiante disponível
## (ou os dois primeiros pelo cinturão vago).
## Chance (em 100) de a liga guardar a disputa de cinturão para um lutador do jogador, do 1º
## ao 5º do ranking, e por quantas semanas ela espera a resposta antes de chamar outro.
const SHOT_ODDS := [85, 55, 30, 15, 7]
const SHOT_WINDOW := 6


## A liga quer este lutador do jogador contra o campeão? Decide uma vez por luta do campeão
## (sempre igual até ele lutar de novo), para o empresário poder esperar pela proposta.
static func shot_promised(w: GameWorld, f: Fighter) -> bool:
	if f == null or not w.is_user_fighter(f) or w.is_president():
		return false
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ == null or w.is_user_fighter(champ) or Titles.interim_of(w, f.division) != null:
		return false
	var r := w.rank_of(f)
	if r < 1 or r > SHOT_ODDS.size():
		return false
	if w.week - champ.last_fight_week > maxi(12, rest_weeks(champ) - 4) + SHOT_WINDOW:
		return false
	if _last_opp(champ) == f.id and not Rivalry.rematch_ok(w, champ, f):
		return false
	# Quem pediu o cinturão (rivalidade com o campeão) entra na frente da fila.
	var merit := roundi(float(Rankings.claim(w, f).form) * 11.0)
	return absi(hash([champ.id, champ.last_fight_week, f.id])) % 100 < int(SHOT_ODDS[r - 1]) + merit + int(Rivalry.heat(w, champ, f) * 0.5)


## Lutador do jogador para quem a liga está segurando a disputa (pronto para lutar), ou null.
static func user_shot(w: GameWorld, champ: Fighter) -> Fighter:
	if champ == null:
		return null
	for c: Fighter in Rankings.title_queue(w, champ.division):
		if shot_promised(w, c) and ready_to_book(w, c, 4) and can_face(w, champ, c, true):
			return c
	return null


static func _title_fights(w: GameWorld) -> void:
	if w.is_president():
		return # quem decide as disputas de cinturão é o presidente
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		if _title_booked(w, div):
			continue
		var champ := w.fighter(int(w.champions.get(div, -1)))
		# Com interino na categoria, a próxima luta do campeão é a unificação (ver Titles.week).
		if champ != null and Titles.interim_of(w, div) != null:
			continue
		if champ != null and (w.is_user_fighter(champ) or not ready_to_book(w, champ, 4) or w.week - champ.last_fight_week < 12 or Ritmo.volta(w, champ) > w.week + 9):
			continue
		var contenders: Array = []
		for c: Fighter in Rankings.title_queue(w, div):
			if ready_to_book(w, c, 4) and not w.is_user_fighter(c) and Ritmo.volta(w, c) <= w.week + 26:
				contenders.append(c)
		if champ != null:
			var star := _atalho(w, div, champ)
			if star != null:
				contenders.push_front(star)
		# Ex-campeão com direito a revanche passa na frente da fila.
		if champ != null:
			var ex := w.fighter(_last_opp(champ))
			if ex != null and (not Promotions.ready(w) or Promotions.on_roster(w, ex)) and not ex.retired and not w.is_user_fighter(ex) and ex.division == div and ready_to_book(w, ex, 4) and Rivalry.rematch_ok(w, champ, ex) and absi(hash([champ.id, ex.id, "revanche"])) % 100 < 45:
				contenders.erase(ex)
				contenders.push_front(ex)
		# Na estreia, o primeiro numerado já está a três semanas. Os atletas
		# continuam sujeitos a descanso, impedimentos e disponibilidade na data.
		var first := 3 if w.week == 0 and Calendar.ufc_calendar(w) else w.week + 4
		var evs := Calendar.open_events(w, 2, first, w.week + 9)
		# O campeão também tem a data dele: a defesa não sai muito antes do que ele quer.
		var due := Ritmo.volta(w, champ) - 2 if champ != null else 0
		evs = evs.filter(func(e: FightEvent) -> bool: return _title_slot(w, e) and e.week >= due)
		if evs.is_empty():
			continue
		if champ == null:
			# Pular um par incompatível em vez de travar a divisão inteira.
			_vacant_pair(w, div, contenders, evs)
			continue
		# A vez é de um lutador do jogador: a liga espera a proposta ser respondida.
		if user_shot(w, champ) != null:
			continue
		for c: Fighter in contenders:
			if not can_face(w, champ, c, true):
				continue
			var event := _title_date(w, evs, champ, c)
			if event == null:
				continue
			make_bout(w, event, champ, c, true, true)
			var resume := Rankings.claim(w, c)
			var line := I18n.t("%s defende o cinturão dos %s contra %s %s.") % [champ.display_name(), division_name(div, true), c.display_name(), Pauta.at(event.name)]
			if resume.wins > 0 and resume.last == "V" and resume.idle <= 44:
				line += " " + c.short_name() + " " + Rankings.claim_line(resume).to_lower() + "."
			w.add_news("cinturao", line, [champ.id, c.id])
			break


## Nem todo desafiante sai da fila: no UFC, um em cada sete vem de fora do top 5. É a estrela que trocou de categoria, o
## ex-campeão que voltou a vencer ou o nome que vende a noite. Uma decisão por luta do campeão.
static func _atalho(w: GameWorld, div: String, champ: Fighter) -> Fighter:
	if not Calendar.ufc_calendar(w) or absi(hash([w.seed, champ.id, champ.last_fight_week, "atalho"])) % 100 >= 16:
		return null
	var best: Fighter = null
	var top := 82.0
	for f: Fighter in Promotions.roster(w, div):
		var rk := w.rank_of(f)
		if (rk >= 0 and rk <= 5) or f.streak < 1 or w.is_user_fighter(f) or not ready_to_book(w, f, 4) or Ritmo.volta(w, f) > w.week + 12 or not can_face(w, champ, f, true):
			continue
		var cats: Array = f.vida.get("cats", [])
		var moved := not cats.is_empty() and w.week - int((cats.back() as Array)[0]) <= 60
		var s := f.popularity + 4.0 * mini(f.streak, 4) + (18.0 if f.titles_won > 0 else 0.0) + (10.0 if moved else 0.0) - 1.2 * float(rk if rk > 0 else 16)
		if s > top:
			top = s
			best = f
	return best


static func _vacant_pair(w: GameWorld, div: String, candidates: Array, events: Array) -> void:
	for i in candidates.size():
		var a: Fighter = candidates[i]
		for j in range(i + 1, candidates.size()):
			var b: Fighter = candidates[j]
			if not can_face(w, a, b, true):
				continue
			var ev := _title_date(w, events, a, b)
			if ev == null:
				continue
			make_bout(w, ev, a, b, true, true)
			w.add_news("cinturao", I18n.t("%s e %s disputam o cinturão vago dos %s %s.") % [a.display_name(), b.display_name(), division_name(div, true), Pauta.at(ev.name)], [a.id, b.id])
			return


static func _title_date(w: GameWorld, events: Array, a: Fighter, b: Fighter) -> FightEvent:
	var best: FightEvent = null
	var priority := -1
	for ev: FightEvent in events:
		if not _title_slot(w, ev) or not can_fight_on(w, a, ev.week) or not can_fight_on(w, b, ev.week):
			continue
		if not Calendar.ufc_calendar(w):
			return ev
		# Os numerados recebem as defesas. Só recorrer ao Fight Night para
		# evitar que o cinturão fique vago ou parado por um ano inteiro.
		var holder := w.fighter(int(w.champions.get(a.division, -1)))
		if not ev.ppv and holder != null and ev.week - holder.last_fight_week < 52:
			continue
		var score := (1 if Card.has_belt(w, ev) else 2) if ev.ppv else 0
		if score > priority:
			priority = score
			best = ev
	return best


static func _title_slot(w: GameWorld, ev: FightEvent) -> bool:
	if ev.done or ev.closed or ev.bouts.size() >= ev.slots:
		return false
	if Calendar.ufc_calendar(w) and ev.ppv and ev.tier == 2:
		var count := 0
		for b: Bout in Card.bouts(w, ev):
			if b.title or b.interim:
				count += 1
		return count < 2
	return not Card.has_belt(w, ev)


## O primeiro da fila espera a disputa em vez de arriscar a vaga noutra luta, quando o campeão
## (ou o interino) vai poder defender logo.
static func waiting_shot(w: GameWorld, f: Fighter) -> bool:
	if w.rank_of(f) not in [1, 2, 3, 4, 5] or Titles.booked(w, f.division) != null:
		return false
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ == null:
		return false
	var it := Titles.interim_of(w, f.division)
	var holder := it if it != null and it.id != f.id else champ
	var queue := Rankings.title_queue(w, f.division)
	if queue.is_empty() or queue[0] != f:
		return false
	return maxi(free_from(w, holder), Ritmo.volta(w, holder)) <= w.week + 20 and can_face(w, f, holder, true)


static func _title_booked(w: GameWorld, div: String) -> bool:
	return Titles.booked(w, div) != null


## Já tem uma luta que não sai do topo do card (cinturão ou interino)?
static func _has_main(w: GameWorld, e: FightEvent) -> bool:
	return Card.has_belt(w, e)


## "peso-leve masculino" / "peso-palha feminino" (`plural`: "pesos-leves").
static func division_name(div: String, plural: bool = false) -> String:
	var d := DataDB.division(div)
	var fem := String(d.get("sex", "m")) == "f"
	if not I18n.is_pt():
		# Fora do português o nome vem do catálogo, já com a maiúscula do idioma.
		var nm := I18n.t(String(d.get("name", div)))
		return I18n.t("peso-%s feminino" if fem else "peso-%s") % nm
	var n := String(d.get("name", div)).to_lower()
	if plural:
		return "pesos-%s%s" % [_plural(n), " femininos" if fem else ""]
	return "peso-%s%s" % [n, " feminino" if fem else ""]


static func _plural(n: String) -> String:
	if n.ends_with("o") or n.ends_with("a") or n.ends_with("e"):
		return n + "s"
	if n == "leve":
		return "leves"
	return n


## "Peso-meio-médio" (título de tela).
static func division_title(div: String) -> String:
	var n := division_name(div)
	return n.substr(0, 1).to_upper() + n.substr(1)


## Nome curto para listas: "Leve", "Palha (F)".
static func division_short(div: String) -> String:
	var d := DataDB.division(div)
	return I18n.t(String(d.get("name", div))) + (" (F)" if String(d.get("sex", "m")) == "f" else "")


# --- Propostas e desafios do jogador --------------------------------------------------------

## Propostas da semana para os lutadores do jogador (adversários perto no ranking). Campeão da
## equipe recebe defesa de cinturão; quem está no alto da fila recebe disputa de cinturão, de
## interino ou a unificação quando é a vez dele.
static func user_offers(w: GameWorld) -> void:
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o["expires"]) >= w.week and w.fighter(int(o["fighter"])) != null and w.fighter(int(o["fighter"])).bout_id < 0)
	var team := w.user_team()
	if team == null:
		return
	for f: Fighter in w.user_fighters():
		# Com contrato numa liga rival, quem marca as lutas é a liga (Leagues).
		if not bookable(w, f) or Leagues.signed(f):
			continue
		var mine := w.offers.filter(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id)
		if mine.size() >= 4:
			continue
		var belt := mine.filter(func(o: Dictionary) -> bool: return bool(o.get("title", false)) or bool(o.get("interim", false)))
		if belt.is_empty():
			var bo := _belt_offer(w, f)
			if not bo.is_empty():
				w.offers.append(bo)
				continue
		# Campeão só luta valendo o cinturão.
		if w.rank_of(f) == 0:
			continue
		# Agosto e setembro: convite para o Contender Series (a vitrine de contratos do UFC).
		if mine.filter(func(o: Dictionary) -> bool: return bool(o.get("dwcs", false))).is_empty() and absi(hash([w.week, f.id, "dwcs"])) % 100 < 35:
			var dw := Promotions.dwcs_offer(w, f)
			if not dw.is_empty():
				w.offers.append(dw)
				continue
		# Uma proposta comum (ou um lote) por vez: as próximas chegam quando esta sair da mesa.
		if mine.any(func(o: Dictionary) -> bool: return not bool(o.get("title", false)) and not bool(o.get("interim", false)) and not bool(o.get("dwcs", false)) and String(o.get("belt", "")) == ""):
			continue
		# Modo atleta: quem assinou no Contender Series tem noite de estreia combinada, e só ela vem à mesa.
		var debut := debut_week(w, f)
		if debut >= 0:
			if debut <= w.week + 9:
				var d := debut_offer(w, f, debut)
				if not d.is_empty():
					w.offers.append(d)
			continue
		var first := first_for_team(f)
		if w.rng.randf() > 0.38 + team.reputation / 350.0 and not first:
			continue
		if first:
			var o := _make_offer(w, f, null, true)
			if not o.is_empty():
				w.offers.append(o)
			continue
		w.offers.append_array(_offer_set(w, f))


## Proposta que vale cinturão para o lutador do jogador, quando é a vez dele: defesa (ele é o
## campeão), unificação, disputa do cinturão vago ou do interino, ou a chance contra o campeão.
static func _belt_offer(w: GameWorld, f: Fighter) -> Dictionary:
	var div := f.division
	if not f.is_pro() or Titles.booked(w, div) != null:
		return {}
	# Cinturão do UFC é só para quem tem contrato.
	if Promotions.ready(w) and not Promotions.on_roster(w, f):
		return {}
	var champ := w.fighter(int(w.champions.get(div, -1)))
	var it := Titles.interim_of(w, div)
	var r := w.rank_of(f)
	var opp: Fighter = null
	var title := false
	var interim := false
	var chance := 0.0
	if r == 0:
		# Defesa: contra o interino (unificação) ou o melhor da fila, de tempos em tempos.
		if w.week - f.last_fight_week < 10:
			return {}
		title = true
		chance = 0.45
		if it != null and it.id != f.id:
			opp = it
			chance = 0.7
		else:
			opp = _contender_for(w, f, 5)
	elif champ == null:
		# Cinturão vago: os dois primeiros disputam.
		if r >= 1 and r <= 3:
			title = true
			chance = 0.5
			opp = _contender_for(w, f, 4)
	elif it != null and it.id == f.id:
		# Interino da equipe: a unificação quando o campeão puder lutar.
		if not w.is_user_fighter(champ) and ready_to_book(w, champ, 4):
			title = true
			opp = champ
			chance = 0.7
	elif it == null and Titles.champion_out(w, div) != "":
		if r >= 1 and r <= 5:
			interim = true
			chance = 0.85 if Titles.waiting_user(w, div) and r <= 4 else 0.2
			opp = _contender_for(w, f, 6)
	elif r >= 1 and r <= SHOT_ODDS.size() and it == null:
		# A chance contra o campeão.
		if not w.is_user_fighter(champ) and ready_to_book(w, champ, 4) and w.week - champ.last_fight_week >= 12 and can_face(w, f, champ, true):
			title = true
			opp = champ
			chance = 0.8 if shot_promised(w, f) else [0.0, 0.1, 0.08, 0.05, 0.03, 0.015][r] + Rivalry.heat(w, f, champ) * 0.004
	if opp == null:
		return {}
	var from := maxi(w.week + 5, maxi(free_from(w, f), free_from(w, opp)))
	var evs := Calendar.open_events(w, 2, from, w.week + 10).filter(func(e: FightEvent) -> bool: return e.kind == "" and not Card.has_belt(w, e) and slot_reason(w, e, f, opp, true) == "")
	if evs.is_empty() or w.rng.randf() >= chance:
		return {}
	var ev: FightEvent = evs[0]
	var p := purse(w, f, 2, title)
	var k := Titles.PURSE_K if interim else 1.0
	return {"id": w.new_id(), "fighter": f.id, "opp": opp.id, "event": ev.id, "week": ev.week,
		"rounds": 5, "show": snappedf(float(p["show"]) * k, 500.0), "win": snappedf(float(p["win"]) * k, 500.0), "expires": w.week + 3, "kind": "proposta",
		"title": title, "interim": interim}


## Melhor adversário disponível entre os `top` primeiros do ranking (fora a equipe do jogador).
static func _contender_for(w: GameWorld, f: Fighter, top: int) -> Fighter:
	for c: Fighter in Rankings.title_queue(w, f.division, top):
		if c.id != f.id and not w.is_user_fighter(c) and ready_to_book(w, c, 4) and can_face(w, f, c, true):
			return c
	return null


## Com `soon` (estreia pela equipe) fica com a noite mais próxima que tenha adversário, em vez de
## sortear entre as quatro primeiras.
static func _make_offer(w: GameWorld, f: Fighter, opp_override: Fighter = null, soon: bool = false) -> Dictionary:
	var tier := Rankings.tier_of(w, f)
	if not f.is_pro():
		tier = 0
	elif w.rng.randf() < 0.15 and tier < 2 and (tier == 0 or not Promotions.expanded(w)):
		tier += 1 # chance de subir de nível
	# Sem noite na semana em que ele não luta (Ramadã): a proposta cairia ao aceitar.
	var evs := Calendar.open_events(w, tier, maxi(w.week + 3, free_from(w, f)), w.week + 9).filter(func(e: FightEvent) -> bool: return not e.closed and e.kind == "" and can_fight_on(w, f, e.week) and Houses.event_ok(w, e, f))
	if evs.is_empty():
		return {}
	var pick := w.rng.randi_range(0, mini(evs.size() - 1, 3))
	var tries: Array = evs.slice(0, 4) if soon else [evs[pick]]
	var opp := opp_override
	for e: FightEvent in tries:
		if opp_override == null:
			opp = _opp_for(w, f, e, tier)
		if opp != null and slot_reason(w, e, f, opp) == "":
			return _offer_dict(w, f, opp, e)
	return {}


## A proposta comum: a bolsa da camada da noite, mais alta quando o público quer ver a luta.
## `path` é o caminho dentro de um lote (OfferRead.PATHS).
static func _offer_dict(w: GameWorld, f: Fighter, opp: Fighter, ev: FightEvent, path: String = "", sid: int = -1) -> Dictionary:
	var p := purse(w, f, ev.tier, false)
	# Luta que o público quer ver paga mais.
	var hv := float(Hype.pair(w, f, opp, false, false, ev.nation)["value"])
	var k := (1.0 + maxf(0.0, hv - 40.0) / 150.0) * float(OfferRead.PURSE_K.get(path, 1.0))
	# Luta grande em cima da hora paga o aviso curto.
	if path == "grande" and ev.week - w.week <= 4:
		k *= 1.15
	var o := {"id": w.new_id(), "fighter": f.id, "opp": opp.id, "event": ev.id, "week": ev.week,
		"rounds": 3, "show": snappedf(float(p["show"]) * k, 100.0), "win": snappedf(float(p["win"]) * k, 100.0), "expires": w.week + 2, "kind": "proposta"}
	if sid >= 0:
		o["set"] = sid
		o["path"] = path
	return o


## A semana da estreia combinada com o atleta do jogador (ContenderSeries.sign), enquanto ainda dá para marcar. -1: nada combinado.
static func debut_week(w: GameWorld, f: Fighter) -> int:
	if w.role != "atleta" or f.bout_id >= 0 or f.last_fight_week > int(f.promo.get("s", -1)):
		return -1
	var at := int(f.promo.get("deb", -1))
	return at if at >= maxi(w.week + 3, free_from(w, f)) else -1


static func debut_offer(w: GameWorld, f: Fighter, at: int) -> Dictionary:
	for e: FightEvent in Calendar.events_in_week(w, at):
		if e.tier != 2 or e.kind != "" or e.closed or not can_fight_on(w, f, e.week):
			continue
		var opp := _opp_for(w, f, e, 2)
		if opp != null and slot_reason(w, e, f, opp) == "":
			return _offer_dict(w, f, opp, e)
	return {}


## Lote de propostas comuns: até três caminhos com adversários diferentes, cada um numa noite
## (ver OfferRead): o degrau acima (o mais forte que ainda dá para vencer, na noite mais distante,
## às vezes numa camada acima), a luta segura (a maior chance) e a luta grande (a de mais hype,
## na noite maior ou na mais próxima). Com um caminho só, sai uma proposta comum, sem lote.
static func _offer_set(w: GameWorld, f: Fighter) -> Array:
	var tier := Rankings.tier_of(w, f)
	if not f.is_pro():
		tier = 0
	var lo := maxi(w.week + 3, free_from(w, f))
	var evs := Calendar.open_events(w, tier, lo, w.week + 9).filter(func(e: FightEvent) -> bool: return not e.closed and e.kind == "" and can_fight_on(w, f, e.week) and Houses.event_ok(w, e, f)).slice(0, 4)
	var up: Array = []
	if f.is_pro() and tier < 2 and w.rng.randf() < 0.3 and (tier == 0 or not Promotions.expanded(w)):
		up = Calendar.open_events(w, tier + 1, lo, w.week + 9).filter(func(e: FightEvent) -> bool: return not e.closed and e.kind == "" and can_fight_on(w, f, e.week)).slice(0, 3)
	if evs.is_empty() and up.is_empty():
		return []
	# Cada adversário possível com as noites em que ele pode lutar.
	var pool := {}
	for pair: Array in [[evs, tier], [up, tier + 1]]:
		for e: FightEvent in pair[0]:
			for c: Array in _cands(w, f, e, int(pair[1]), 6.0):
				var o: Fighter = c[1]
				if not pool.has(o.id):
					pool[o.id] = {"f": o, "evs": [], "odds": OfferRead.chance(f, o, w), "hype": float(Hype.pair(w, f, o, false, false, e.nation)["value"]) - c[0] * 0.3}
				(pool[o.id]["evs"] as Array).append(e)
	if pool.is_empty():
		return []
	var left: Array = pool.values()
	var picks: Array = []
	# Degrau acima: a chance mais perto de STEP_AIM entre o mínimo e a luta parelha, na noite mais
	# distante (camp inteiro).
	var step: Dictionary = {}
	for c: Dictionary in left:
		var p := float(c["odds"])
		if p >= OfferRead.STEP_MIN and p < OfferRead.SAFE_MIN and (step.is_empty() or absf(p - OfferRead.STEP_AIM) < absf(float(step["odds"]) - OfferRead.STEP_AIM)):
			step = c
	if not step.is_empty():
		var se: Array = step["evs"]
		se.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.tier > b.tier or (a.tier == b.tier and a.week > b.week))
		picks.append(["degrau", step, se[0]])
		left.erase(step)
	# Luta segura: a maior chance, numa noite da camada do lutador.
	var safe: Dictionary = {}
	for c: Dictionary in left:
		if float(c["odds"]) >= OfferRead.SAFE_MIN and (safe.is_empty() or float(c["odds"]) > float(safe["odds"])):
			safe = c
	if not safe.is_empty():
		var sv: Array = safe["evs"]
		sv.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.tier < b.tier or (a.tier == b.tier and a.week < b.week))
		picks.append(["segura", safe, sv[0]])
		left.erase(safe)
	# Luta grande: a de mais hype entre as que sobraram, na noite maior (ou na mais próxima).
	var big: Dictionary = {}
	for c: Dictionary in left:
		if big.is_empty() or float(c["hype"]) > float(big["hype"]):
			big = c
	if not big.is_empty():
		var bv: Array = big["evs"]
		bv.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return int(a.ppv) > int(b.ppv) or (a.ppv == b.ppv and (a.tier > b.tier or (a.tier == b.tier and a.week < b.week))))
		picks.append(["grande", big, bv[0]])
	if picks.size() == 1:
		return [_offer_dict(w, f, (picks[0][1] as Dictionary)["f"], picks[0][2])]
	var sid := w.new_id()
	var out: Array = []
	for pk: Array in picks:
		out.append(_offer_dict(w, f, (pk[1] as Dictionary)["f"], pk[2], String(pk[0]), sid))
	return out


## Adversário para o lutador do jogador numa noite (fora a equipe dele), ou null.
static func _opp_for(w: GameWorld, f: Fighter, ev: FightEvent, tier: int) -> Fighter:
	var cands := _cands(w, f, ev, tier)
	if cands.is_empty():
		return null
	cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return (cands[mini(cands.size() - 1, w.rng.randi_range(0, 2))] as Array)[1]


## Quem pode enfrentar o lutador do jogador numa noite: [[distância no ranking com sorteio, lutador]].
## `extra` alarga a janela do ranking (o lote de propostas procura também um degrau acima).
static func _cands(w: GameWorld, f: Fighter, ev: FightEvent, tier: int, extra: float = 2.0) -> Array:
	var r := w.rank_of(f)
	var cands: Array = []
	for o: Fighter in w.in_division(f.division):
		if w.is_user_fighter(o) or (not o.is_pro() and f.is_pro()) or Leagues.signed(o):
			continue
		if w.rank_of(o) == 0:
			continue # o campeão só luta valendo o cinturão (ver _belt_offer)
		if slot_reason(w, ev, f, o) != "":
			continue
		# No UFC só tem gente do elenco; nos circuitos, só quem não é do UFC.
		if Promotions.ready(w) and (ev.tier == 2) != Promotions.on_roster(w, o):
			continue
		var ro := w.rank_of(o)
		if ev.tier == 2 and Calendar.ufc_calendar(w) and not ufc_pair(r, ro):
			continue
		var gap := absf(float(r if r >= 0 else 999) - float(ro if ro >= 0 else 999))
		if not f.is_pro():
			# Estreia: contra outro amador ou um profissional de poucas lutas.
			gap = o.fights() * 2.5 + absf(o.level() - f.level()) * 0.6
		if gap <= WINDOW[tier] + extra:
			# Quem parou por uma temporada não entra na conversa, e quem ainda descansa vem depois dos outros (Ritmo).
			var early := Ritmo.volta(w, o) - ev.week if ev.tier == 2 else 0
			if early > 12:
				continue
			# Rival tem preferência: a organização quer vender a história.
			cands.append([gap + w.rng.randf_range(0.0, 4.0) - Rivalry.pull(w, f, o) - Memoria.quer(w, o) + form_cost(f, o) + 0.25 * clampf(early, 0.0, 12.0), o])
	return cands


## A data e a disponibilidade são regras, não pesos do ranking ou do hype.
static func slot_reason(w: GameWorld, ev: FightEvent, f: Fighter, o: Fighter, belt := false) -> String:
	if ev == null or ev != w.event(ev.id) or ev.closed or ev.done or ev.week < w.week:
		return "Essa data não está mais aberta."
	if ev.bouts.size() >= ev.slots:
		return "O card da %s está cheio." % ev.name
	if f == null or o == null or f.id == o.id or f.division != o.division:
		return "O confronto não pertence à mesma categoria."
	for athlete: Fighter in [f, o]:
		if athlete.retired:
			return "%s se aposentou." % athlete.short_name()
		if Leagues.signed(athlete):
			return "%s tem contrato exclusivo com a %s." % [athlete.short_name(), Leagues.name_of(Leagues.org_of(athlete))]
		if Rival.signed(athlete) or Reality.busy(athlete):
			return "%s já tem compromisso exclusivo em outra organização." % athlete.short_name()
		if not Houses.event_ok(w, ev, athlete):
			return "%s tem contrato exclusivo com o %s." % [athlete.short_name(), Houses.name_of(Houses.of(w, athlete))]
		if athlete.bout_id >= 0:
			return "%s já tem luta marcada." % athlete.short_name()
		if not can_fight_on(w, athlete, ev.week) or (not athlete.injury.is_empty() and (athlete == o or int(athlete.injury.get("weeks", 0)) > 2)):
			return "%s não tem liberação ou descanso suficiente para essa data." % athlete.short_name()
	return face_reason(w, f, o, belt)

## Validação sem gastar proposta ou salvamento; a confirmação repete a consulta.
static func offer_reason(w: GameWorld, offer: Dictionary) -> String:
	var f := w.fighter(int(offer.get("fighter", -1)))
	var o := w.fighter(int(offer.get("opp", -1)))
	var ev := w.event(int(offer.get("event", -1)))
	if w.is_president() or f == null or o == null or ev == null or not w.is_user_fighter(f):
		return "A proposta não vale mais para sua equipe."
	if ev.week != int(offer.get("week", ev.week)) or int(offer.get("expires", ev.week)) < w.week:
		return "A data ou o prazo da proposta mudou."
	var slot := slot_reason(w, ev, f, o, bool(offer.get("title", false)) or bool(offer.get("interim", false)))
	if slot != "":
		return slot
	if Leagues.is_league_event(ev) or (ev.kind != "" and ev.kind != "dwcs"):
		return "Essa data pertence ao calendário exclusivo de outra competição."
	if ev.kind == "dwcs" and (not bool(offer.get("dwcs", false)) or not Promotions.dwcs_eligible(w, f) or not Promotions.dwcs_eligible(w, o)):
		return "O convite do Contender Series perdeu a validade."
	if Promotions.expanded(w):
		if Promotions.on_roster(w, o) != (ev.tier == 2):
			return "O adversário mudou de organização."
		if Promotions.on_roster(w, f) != (ev.tier == 2):
			if ev.tier != 2 or not offer.get("substituto", false) or Promotions._candidate(w, f).is_empty():
				return "A proposta não vale para o contrato atual."
	var title := bool(offer.get("title", false))
	var interim := bool(offer.get("interim", false))
	if title:
		return Org.title_reason(w, f, o)
	if interim:
		return Titles.interim_reason(w, f, o)
	if w.rank_of(f) == 0 or w.rank_of(o) == 0:
		return "O campeão só luta valendo o cinturão."
	return ""


static func _active_offer(w: GameWorld, id: int) -> Dictionary:
	if id < 0:
		return {}
	for o: Dictionary in w.offers:
		if int(o.get("id", -1)) == id:
			return o
	return {}

## Aceita uma proposta: confere se o adversário e a vaga ainda existem.
## Preserva o comportamento anterior de retirar proposta recusada ou vencida.
static func accept_offer(w: GameWorld, offer: Dictionary) -> String:
	var active := _active_offer(w, int(offer.get("id", -1)))
	if active.is_empty():
		return "Essa proposta já foi respondida ou não está mais na Caixa."
	for term: String in ["fighter","opp","event","week","expires","show","win","title","interim","belt","bint","billing","dwcs","substituto"]:
		if active.get(term) != offer.get(term):
			return "Os termos da proposta mudaram; confira a oferta atual."
	offer = active
	w.offers.erase(active)
	var why := offer_reason(w, offer)
	if why != "":
		return why
	var f := w.fighter(int(offer["fighter"]))
	var o := w.fighter(int(offer["opp"]))
	var ev := w.event(int(offer["event"]))
	var title := bool(offer.get("title", false))
	var interim := bool(offer.get("interim", false))
	var belt := String(offer.get("belt", ""))
	var b := make_bout(w, ev, f, o, title, title or belt != "")
	if interim:
		Titles.mark_interim(w, b)
	if belt != "":
		b.belt = belt
		b.belt_interim = bool(offer.get("bint", false))
		b.rounds = 5
		Promotions.fit_rounds(w, b)
	if bool(offer.get("substituto", false)):
		b.short_notice = f.id
	b.billing = int(offer.get("billing", 0))
	b.purse_of(f.id)["show"] = float(offer["show"])
	b.purse_of(f.id)["win"] = float(offer["win"])
	Card.refresh(w, ev)
	w.offers = w.offers.filter(func(x: Dictionary) -> bool: return int(x["fighter"]) != f.id)
	var what := " valendo o cinturão" if title else (" valendo o cinturão interino" if interim else (" valendo o cinturão%s do %s" % [" interino" if b.belt_interim else "", Houses.belt_house(w, belt)] if belt != "" else ""))
	w.add_news("equipe", "%s enfrenta %s %s (%s)%s." % [f.display_name(), o.display_name(), Pauta.at(ev.name), GameWorld.fight_date_text(ev.week, true, ev.weekday()), what], [f.id, o.id], title or interim)
	return ""


## Por que não dá para desafiar (vazio = pode).
static func challenge_block_reason(w: GameWorld, mine: Fighter, target: Fighter, check_date := true) -> String:
	if w.is_president() or mine == null or target == null or mine != w.fighter(mine.id) or target != w.fighter(target.id) or not w.is_user_fighter(mine):
		return "Só o empresário pode desafiar com atletas da própria equipe."
	if mine.retired:
		return "%s se aposentou." % mine.short_name()
	for f: Fighter in [mine, target]:
		if Leagues.signed(f):
			return "%s tem contrato exclusivo com a %s." % [f.short_name(), Leagues.name_of(Leagues.org_of(f))]
		if Rival.signed(f) or Reality.busy(f):
			return "%s já tem compromisso exclusivo em outra organização." % f.short_name()
	if mine.division != target.division:
		return "Eles não são da mesma categoria."
	if target.retired:
		return "%s se aposentou." % target.display_name()
	if w.is_user_fighter(target):
		return "Os dois são da sua equipe."
	if mine.bout_id >= 0 or (not mine.injury.is_empty() and int(mine.injury.get("weeks", 0)) > 2):
		return "%s não está disponível (luta marcada, lesão ou suspensão)." % mine.short_name()
	if not bookable(w, mine):
		return "%s ainda precisa descansar: pode lutar a partir de %s." % [mine.short_name(), GameWorld.week_short(free_from(w, mine))]
	if target.bout_id >= 0 or not target.injury.is_empty() or free_from(w, target) > w.week + 10:
		return "%s já tem luta marcada ou está machucado." % target.display_name()
	if not mine.is_pro():
		return "Amador não desafia: precisa estrear com uma proposta do circuito regional."
	if not target.is_pro():
		return "O alvo ainda não compete como profissional."
	var facing := face_reason(w, mine, target)
	if facing != "":
		return facing
	# O UFC só casa gente do elenco; quem é do UFC não desce para os circuitos.
	if Promotions.ready(w):
		var m_in := Promotions.on_roster(w, mine)
		var t_in := Promotions.on_roster(w, target)
		if t_in and not m_in:
			return "%s é do %s. Para enfrentar, primeiro é preciso um contrato." % [target.display_name(), Promotions.top_name()]
		if m_in and not t_in:
			return "%s não é do %s: quem tem contrato só luta no %s." % [target.display_name(), Promotions.top_name(), Promotions.top_name()]
	var key := "%d:%d" % [mine.id, target.id]
	if int(w.challenge_block.get(key, -1)) > w.week:
		return "A equipe de %s já recusou. Tente de novo em %d semanas." % [target.short_name(), int(w.challenge_block[key]) - w.week]
	var rm := w.rank_of(mine)
	var rt := w.rank_of(target)
	if Rivalry.meetings(mine, target.id) >= 4:
		return "Já se enfrentaram %d vezes: essa luta o público não compra mais." % Rivalry.meetings(mine, target.id)
	if _last_opp(mine) == target.id and not Rivalry.rematch_ok(w, mine, target):
		return "Revanche imediata ninguém aceita sem motivo: só depois de luta apertada ou com rivalidade quente."
	if challenge_title(w, mine, target):
		var challenger := rm if rt == 0 else rt
		if challenger < 1 or challenger > 3:
			return "O campeão só defende o cinturão contra os três primeiros do ranking."
		var title_block := Org.title_reason(w, mine, target)
		if title_block != "":
			return title_block
	var above := rt >= 0 and (rm < 0 or rt < rm)
	if above and w.week < mine.challenge_lock:
		return "Depois da derrota, ninguém de cima aceita por enquanto. Libera em %d semanas." % (mine.challenge_lock - w.week)
	if above and rt > 0:
		var window := 5 if rm >= 0 and rm <= 20 else 10
		if rm < 0 or rm - rt > window:
			return "%s está muito acima no ranking. Suba mais antes de chamar." % target.short_name()
	if check_date and challenge_date(w, mine, target) == null:
		return "Não há card com vaga e descanso suficiente nas próximas semanas."
	return ""


static func challenge_title(w: GameWorld, mine: Fighter, target: Fighter) -> bool:
	return w.rank_of(mine) == 0 or w.rank_of(target) == 0


## A UI e o envio veem o mesmo primeiro card disponível, sem consumir sorteio.
static func challenge_date(w: GameWorld, mine: Fighter, target: Fighter) -> FightEvent:
	if mine == null or target == null:
		return null
	var title := challenge_title(w, mine, target)
	var interim := challenge_interim(w, mine, target)
	var tier := 2 if title or interim else maxi(Rankings.tier_of(w, mine), Rankings.tier_of(w, target))
	var from := maxi(w.week + 4, maxi(free_from(w, mine), free_from(w, target)))
	var events := Calendar.open_events(w, tier, from, w.week + 10)
	for ev: FightEvent in events:
		if ev.kind != "" or slot_reason(w, ev, mine, target) != "":
			continue
		if (title or interim) and (_has_main(w, ev) or Card.has_belt(w, ev)):
			continue
		return ev
	return null

## Pedidos de bolsa que o empresário pode pôr no desafio: [nome, multiplicador, o que custa na chance].
const CHALLENGE_ASKS := [["Bolsa da tabela", 1.0, 0.0], ["Pedir 20% a mais", 1.2, 0.12], ["Pedir 40% a mais", 1.4, 0.28]]


## Chance de a equipe do alvo aceitar (0–1), para a interface mostrar antes. `ask` é o índice do
## pedido de bolsa (CHALLENGE_ASKS): pedir mais derruba a chance de o evento bancar a luta.
static func challenge_chance(w: GameWorld, mine: Fighter, target: Fighter, ask: int = 0) -> float:
	var rm := w.rank_of(mine)
	var rt := w.rank_of(target)
	var p := 0.82
	if rt >= 0 and rm >= 0 and rt < rm:
		p -= (rm - rt) * 0.07
	if rt == 0:
		p = 0.75 if rm == 1 else 0.45
	if rm >= 0 and rt >= 0 and rt > rm:
		p = 0.9
	p += (mine.popularity - target.popularity) / 250.0
	# Rival aceita mais fácil: os dois querem resolver.
	p += Rivalry.heat(w, mine, target) / 100.0 * 0.25
	# Quem ainda quer descansar costuma dizer não (Ritmo); cinturão faz voltar antes.
	if target.is_pro():
		p -= clampf((Ritmo.volta(w, target) - w.week - 10) * 0.02, 0.0, 0.36) * (0.4 if rt == 0 or rm == 0 else 1.0)
	p -= float((CHALLENGE_ASKS[clampi(ask, 0, CHALLENGE_ASKS.size() - 1)] as Array)[2])
	return clampf(p, 0.05, 0.95)


## O desafio valeria o cinturão interino? (campeão fora, sem interino, os dois no alto da fila)
static func challenge_interim(w: GameWorld, mine: Fighter, target: Fighter) -> bool:
	return not challenge_title(w, mine, target) and Titles.interim_reason(w, mine, target) == ""


## Desafio: a equipe do alvo responde na hora. {ok, text, bout}
static func challenge(w: GameWorld, mine: Fighter, target: Fighter, ask: int = 0) -> Dictionary:
	var why := challenge_block_reason(w, mine, target)
	if why != "":
		return {"ok": false, "text": why}
	var ev := challenge_date(w, mine, target)
	if ev == null:
		return {"ok":false,"text":"Não há card com vaga para este confronto."}
	var title := challenge_title(w, mine, target)
	var interim := challenge_interim(w, mine, target)
	var p := challenge_chance(w, mine, target, ask)
	if w.rng.randf() >= p:
		w.challenge_block["%d:%d" % [mine.id, target.id]] = w.week + 6
		if Ritmo.volta(w, target) > w.week + 13:
			return {"ok": false, "text": I18n.t("A equipe de %s não marca nada agora. %s") % [target.short_name(), Ritmo.frase(w, target)]}
		var excuses := ["A equipe de %s diz que ele não ganha nada lutando com %s.", "%s tem outros planos para este ano, responde a equipe.", "A equipe de %s pede uma bolsa que nenhum evento paga. Recusado."]
		var t: String = excuses[w.rng.randi_range(0, excuses.size() - 1)]
		if ask > 0 and w.rng.randf() < 0.6:
			t = "O evento não banca a bolsa que você pediu para %s. Recusado."
		var txt := t % [target.short_name(), mine.short_name()] if t.count("%s") == 2 else t % (mine.short_name() if t.begins_with("O evento") else target.short_name())
		return {"ok": false, "text": txt}
	var b := make_bout(w, ev, mine, target, title, title)
	if interim:
		Titles.mark_interim(w, b)
	var k := float((CHALLENGE_ASKS[clampi(ask, 0, CHALLENGE_ASKS.size() - 1)] as Array)[1])
	if k != 1.0:
		var pm := b.purse_of(mine.id)
		pm["show"] = snappedf(float(pm["show"]) * k, 100.0)
		pm["win"] = snappedf(float(pm["win"]) * k, 100.0)
	var what := " valendo o cinturão" if title else (" valendo o cinturão interino" if interim else "")
	w.add_news("equipe", "Desafio aceito: %s enfrenta %s %s%s." % [mine.display_name(), target.display_name(), Pauta.at(ev.name), what], [mine.id, target.id], title or interim)
	return {"ok": true, "text": "Desafio aceito! %s vs %s %s, %s%s." % [mine.short_name(), target.short_name(), Pauta.at(ev.name), GameWorld.fight_date_text(ev.week, true, ev.weekday()), what], "bout": b.id}
