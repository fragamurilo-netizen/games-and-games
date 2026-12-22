class_name Leagues
extends RefCounted
## As ligas rivais do UFC (1.56.0). No MMA de verdade o UFC não está sozinho: há a liga americana
## de temporada com mata-mata e um milhão de dólares para cada campeão, a organização asiática que
## paga fortunas às estrelas e luta no ringue, e as duas vivem de quem o UFC dispensou, de quem
## quer ganhar mais e das promessas que preferem dinheiro garantido à fila do UFC. Aqui:
##
## - **VFL** (Vanguard Fighting League, Nova York): seis categorias por temporada; em abril e maio
##   as quartas de final, em julho e agosto as semifinais e no fim de novembro a noite das finais,
##   com prêmio de US$ 1 milhão para cada campeão da temporada (`season`).
## - **Zenith Championship** (Singapura): uma noite a cada quatro semanas na Ásia, regras asiáticas
##   (ringue, teste de hidratação, juízes olham a luta inteira), cinturão em cada categoria e as
##   maiores bolsas para quem tem nome (`champ`).
##
## Contrato (`Fighter.league`): {o: "vfl"|"zen", n: lutas que faltam, s: semana, pay: bolsa por
## luta, why}. Quem tem contrato só luta nas noites da liga (Matchmaker e Promotions pulam). Fim de
## contrato: renova, vira agente livre (o UFC pode chamar) ou, na equipe do jogador, decisão com
## prazo. A liga também tenta tirar gente do jogador: a proposta chega como decisão ("liga"), com a
## opção de usar o valor para pedir aumento ao UFC.
##
## Estado em `w.leagues`: {v, vfl: {champ: {div: id}, season: {...}, hist: [...]}, zen: {...}}.
## Nada aqui gasta `w.rng`: os sorteios saem de hash da semana e dos ids.

const VERSION := 1
const KINDS := ["vfl", "zen"]
const ORGS := {
	"vfl": {"name": "Vanguard Fighting League", "short": "VFL", "desde": 2018, "sede": "Nova York", "nation": "USA",
		"lema": "Temporada, mata-mata e um milhão na final", "rules": "unificadas",
		"divs": ["M66", "M70", "M77", "M93", "M120", "F57"], "per_div": 9, "card": 9, "pay": 1.0,
		"cities": [["Nova York", "USA"], ["Atlanta", "USA"], ["Orlando", "USA"], ["Las Vegas", "USA"], ["Washington", "USA"], ["Riad", "KSA"], ["Paris", "FRA"]]},
	"zen": {"name": "Zenith Championship", "short": "Zenith", "desde": 2011, "sede": "Singapura", "nation": "SGP",
		"lema": "Ringue, honra e as maiores bolsas da Ásia", "rules": "asiaticas",
		"divs": ["M57", "M61", "M66", "M70", "M77", "M84", "M93", "M120", "F52", "F57"], "per_div": 6, "card": 8, "pay": 1.15,
		"cities": [["Singapura", "SGP"], ["Bangcoc", "THA"], ["Manila", "PHI"], ["Tóquio", "JPN"], ["Jacarta", "IDN"], ["Kuala Lumpur", "MAS"], ["Xangai", "CHN"], ["Dubai", "UAE"]]},
}
## Semanas do ano das noites da VFL: quartas, semifinais e finais (duas categorias por noite nas
## duas primeiras fases; todas as finais na última).
const VFL_QF := [14, 16, 18]
const VFL_SF := [30, 32, 34]
const VFL_F := 46
const PRIZE := 1000000.0
## PFL World Tournament 2025. As seis categorias originais mantêm suas datas.
## Uma carreira antiga pode ter chaves e propostas em curso no formato anterior.
const PFL_EXTRA_QF := 20
const PFL_EXTRA_SF := 36
const PFL_DIVS := ["M66", "M70", "M77", "M93", "M120", "F57", "M61", "M84"]
const PFL_BONUS := 500000.0
## Cards paralelos à chave. Calendário de carreira, com sedes de eventos reais.
const PFL_TOUR := {
	5: ["Dubai", "UAE", "MENA"], 9: ["Madri", "ESP", ""],
	12: ["Lagos", "NGA", "Africa"], 17: ["Paris", "FRA", ""],
	19: ["Riad", "KSA", "MENA"],
	22: ["Riad", "KSA", "MENA"], 25: ["San Diego", "USA", ""],
	28: ["Cidade do Cabo", "RSA", "Africa"], 31: ["Nova York", "USA", ""],
	33: ["Belfast", "NIR", ""],
	37: ["Casablanca", "MAR", "Africa"], 40: ["Dubai", "UAE", "MENA"],
	43: ["Chicago", "USA", ""], 47: ["Lagos", "NGA", "Africa"], 49: ["Lyon", "FRA", ""]}
## Noite da Zenith: a cada quatro semanas.
const ZEN_EVERY := 4
## Semanas mínimas entre duas defesas do cinturão da Zenith.
const ZEN_TITLE_GAP := 20
## Lutas do contrato.
const CONTRACT := 4


# --- Básico ----------------------------------------------------------------------------------

static func world_tournament(w: GameWorld) -> bool:
	return RealWorld.is_real(w) and int(w.event_counters.get("_pfl8", 0)) == 1


static func spec(w: GameWorld, o: String) -> Dictionary:
	var data: Dictionary = ORGS[o]
	if o == "vfl" and world_tournament(w):
		return data.merged({"divs": PFL_DIVS, "per_div": 11, "lema": "Oito categorias, três fases e US$ 500 mil pelo título", "desde": 2017}, true)
	if o == "zen" and RealWorld.is_real(w):
		return data.merged({"lema": "Pesagem hidratada e julgamento da luta inteira"}, true)
	return data


static func prize(w: GameWorld) -> float:
	return PFL_BONUS if world_tournament(w) else PRIZE


static func signed(f: Fighter) -> bool:
	return f != null and not f.retired and String(f.league.get("o", "")) != "" and not f.league.has("ex")


static func org_of(f: Fighter) -> String:
	return String(f.league.get("o", "")) if signed(f) else ""


static func name_of(o: String) -> String:
	var rn := RealWorld.league_name(o, false)
	if rn != "":
		return rn
	return String((ORGS.get(o, {}) as Dictionary).get("name", o))


static func short_of(o: String) -> String:
	var rn := RealWorld.league_name(o, true)
	if rn != "":
		return rn
	return String((ORGS.get(o, {}) as Dictionary).get("short", o))


static func is_league_event(ev: FightEvent) -> bool:
	return ev != null and ev.kind in KINDS


static func state(w: GameWorld, o: String) -> Dictionary:
	if not w.leagues.has(o):
		w.leagues[o] = {"champ": {}, "hist": []}
	return w.leagues[o]


static func roster(w: GameWorld, o: String, div: String = "") -> Array:
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if org_of(f) == o and (div == "" or f.division == div):
			out.append(f)
	if o == "vfl" and world_tournament(w) and w.week <= VFL_QF[0]:
		# A posição de entrada define apenas a primeira chave. As vagas
		# fictícias originais não escolhem o campeão anterior nem os reservas.
		out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			var rank_a := int(a.league.get("seed", 99))
			var rank_b := int(b.league.get("seed", 99))
			return rank_a < rank_b if rank_a != rank_b else a.rating > b.rating)
	else:
		out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.rating > b.rating)
	return out


static func champion(w: GameWorld, o: String, div: String) -> Fighter:
	var f := w.fighter(int((state(w, o)["champ"] as Dictionary).get(div, -1)))
	return f if f != null and org_of(f) == o else null


## Semana do ano (0 a 52) da semana `wk` do jogo.
static func woy(wk: int) -> int:
	var d := GameWorld.date_of(wk)
	var jan1 := Time.get_unix_time_from_datetime_dict({"year": int(d["year"]), "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0})
	var now := Time.get_unix_time_from_datetime_dict({"year": int(d["year"]), "month": int(d["month"]), "day": int(d["day"]), "hour": 12, "minute": 0, "second": 0})
	return int(floor(float(now - jan1) / (7.0 * 86400.0)))


static func _r(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, salt])
	return r


# --- Contrato e bolsa ------------------------------------------------------------------------

## Bolsa por luta que a liga oferece (o mesmo de bônus de vitória). A Zenith paga a fama; a VFL o
## nível e quem veio do UFC.
static func offer_pay(w: GameWorld, f: Fighter, o: String) -> float:
	var lvl := float(f.level())
	var base := 9000.0 + maxf(0.0, lvl - 50.0) * 1500.0
	var fame := 1.0 + f.popularity / (45.0 if o == "zen" else 65.0)
	var ex_ufc := 1.25 if f.promo.has("ex") else 1.0
	var pay := base * fame * ex_ufc * float((ORGS[o] as Dictionary)["pay"])
	# Para tirar alguém do UFC a liga cobre com folga o que ele ganha lá.
	if Promotions.on_roster(w, f):
		pay = maxf(pay, float(Matchmaker.purse(w, f, 2, false)["show"]) * (1.45 if o == "zen" else 1.3))
	return snappedf(pay, 500.0)


static func join(w: GameWorld, f: Fighter, o: String, pay: float, n: int = CONTRACT, why: String = "", announce: bool = true) -> void:
	if f == null or f.retired:
		return
	var from_ufc := Promotions.on_roster(w, f)
	if from_ufc:
		Promotions.release(w, f, "assinou com a %s" % short_of(o))
	f.promo.erase("decl")
	var code := "one" if o == "zen" else "pfl"
	var from := "ufc" if from_ufc else RealOrgs.roster_code(w, f)
	if Houses.active(w):
		Houses.leave(w, f, code, "saiu")
	Promotions._drop_cont_belt(w, f)
	# Campeão da liga do jogador (presidente) que sai deixa o cinturão vago, como na liga rival.
	if int(w.champions.get(f.division, -1)) == f.id:
		Org.record_vacate(w, f.division, f, "foi para a %s" % name_of(o))
		w.champions[f.division] = -1
		Titles.promote(w, f.division)
	if w.is_interim(f):
		w.interim.erase(f.division)
	f.league = {"o": o, "n": n, "s": w.week, "pay": pay, "why": why}
	if Houses.active(w):
		Houses.dirty()
		if announce:
			Houses.log_move(w, code, f, "in", "veio do UFC" if why == "ex_ufc" or from_ufc else ("promessa" if why == "promessa" else "contratado"), from)
			Houses._mark_destination(w, f, code)
	# Luta marcada fora da liga cai: agora ele só luta nela.
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and not is_league_event(w.event(b.event_id)):
		var bev := w.event(b.event_id)
		if w.is_president() and bev != null and bev.tier == 2:
			Org.cancel(w, b)
		else:
			Career.cancel_bout(w, b, "%s assinou com a %s" % [f.display_name(), short_of(o)], f.id)
	# Proposta dele, ou contra ele, some: agora ele só luta na liga.
	w.offers = w.offers.filter(func(x: Dictionary) -> bool: return int(x["fighter"]) != f.id and int(x.get("opp", -1)) != f.id)
	Fortuna.note_contract(w, f, pay * 2.0 * float(n))
	if not announce:
		return
	var mine := w.is_user_fighter(f)
	if mine or w.is_followed(f) or f.level() >= 66 or from_ufc:
		var how := ""
		match why:
			"ex_ufc":
				how = ", depois de sair do %s" % Promotions.top_name()
			"agente_livre":
				how = ", como agente livre"
			"promessa":
				how = ", trocando a fila do %s por dinheiro garantido" % Promotions.top_name()
		w.add_news("liga", "%s assina com a %s%s: %s, %s por luta." % [f.display_name(), name_of(o), how, Fmt.plural(n, "luta", "lutas"), Fmt.money(pay)], [f.id], mine or from_ufc)


## O contrato acabou ou foi rompido: vira agente livre (o UFC e a outra liga podem chamar).
static func let_go(w: GameWorld, f: Fighter, why: String) -> void:
	if not signed(f):
		return
	var o := org_of(f)
	for div: String in (state(w, o)["champ"] as Dictionary).keys():
		if int(state(w, o)["champ"][div]) == f.id:
			(state(w, o)["champ"] as Dictionary).erase(div)
			_hist(w, o, div, f, "deixou o cinturão vago")
	f.league = {"o": o, "ex": w.week, "why": why}
	if Houses.active(w):
		Houses.dirty()
		Houses.log_move(w, "one" if o == "zen" else "pfl", f, "out", why)
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and is_league_event(w.event(b.event_id)):
		Career.cancel_bout(w, b, "%s deixou a %s" % [f.display_name(), short_of(o)], f.id)
	if w.is_user_fighter(f) or w.is_followed(f) or f.level() >= 68:
		w.add_news("liga", "%s deixa a %s: %s." % [f.display_name(), name_of(o), why], [f.id], w.is_user_fighter(f))


static func purse(w: GameWorld, f: Fighter, title: bool) -> Dictionary:
	var pay := float(f.league.get("pay", 10000.0))
	if title:
		pay *= 1.5
	return {"show": pay, "win": pay}


# --- Calendário ------------------------------------------------------------------------------

## Chamado pelo Calendar para cada semana nova: a noite da Zenith (a cada quatro semanas, fora do
## recesso) e as da temporada da VFL.
static func calendar(w: GameWorld, wk: int) -> void:
	if wk % ZEN_EVERY == 2 and not Vida.holiday(wk):
		_new_event(w, wk, "zen")
	var y := woy(wk)
	if y in VFL_QF or y in VFL_SF or y == VFL_F or (world_tournament(w) and y in [PFL_EXTRA_QF, PFL_EXTRA_SF]):
		_new_event(w, wk, "vfl")
	elif world_tournament(w) and w.event_counters.has("_circuitos_reais") and PFL_TOUR.has(y):
		var stop: Array = PFL_TOUR[y]
		var ev := _new_event(w, wk, "vfl")
		ev.name = "%s%s %d" % [short_of("vfl"), " " + String(stop[2]) if stop[2] != "" else "", int(w.event_counters["liga_vfl"])]
		ev.city = String(stop[0])
		ev.nation = String(stop[1])
		ev.slots = 8


static func _new_event(w: GameWorld, wk: int, o: String) -> FightEvent:
	var od := spec(w, o)
	var r := _r(w, [wk, o, "sede"])
	var cities: Array = od["cities"]
	# Metade das noites na casa; o resto gira pelas cidades da liga.
	var c: Array = cities[0] if r.randf() < 0.45 else cities[r.randi_range(0, cities.size() - 1)]
	var key := "liga_" + o
	var n := int(w.event_counters.get(key, (168 if o == "zen" else 40) + int(floor(float(wk) * (0.25 if o == "zen" else 0.13))))) + 1
	w.event_counters[key] = n
	var e := FightEvent.new()
	e.id = w.new_id()
	e.week = wk
	e.tier = 1
	e.kind = o
	e.name = "%s %d" % [short_of(o), n]
	if o == "zen" and RealWorld.is_real(w) and (MirrorWorld.is_mirror(w) or short_of(o) == "ONE"):
		var fight_night := int(w.event_counters.get("one_fight_night", 50)) + 1
		w.event_counters["one_fight_night"] = fight_night
		e.name = ("KAI Prime %d" if MirrorWorld.is_mirror(w) else "ONE Fight Night %d") % fight_night
	if world_tournament(w) and o == "vfl":
		e.name = ("%s World Cup %d" if MirrorWorld.is_mirror(w) else "%s World Tournament %d") % [short_of(o), n]
	e.city = String(c[0])
	e.nation = String(c[1])
	e.slots = int(od["card"])
	e.ppv = o == "vfl" and woy(wk) == VFL_F
	w.events[e.id] = e
	return e


static func stage_of(ev: FightEvent) -> String:
	if ev == null or ev.kind != "vfl":
		return ""
	var y := woy(ev.week)
	if y in VFL_QF or y == PFL_EXTRA_QF:
		return "qf"
	if y in VFL_SF or y == PFL_EXTRA_SF:
		return "sf"
	if y == VFL_F:
		return "f"
	return ""


const STAGE_NAMES := {"qf": "Quartas de final", "sf": "Semifinal", "f": "Final"}


## "Quartas de final da temporada 2027" para o cabeçalho do evento ("" fora da VFL).
static func event_line(w: GameWorld, ev: FightEvent) -> String:
	var st := stage_of(ev)
	if st == "":
		return ""
	return "%s da temporada %d" % [STAGE_NAMES[st] if st != "f" else "Finais", int(GameWorld.date_of(ev.week)["year"])]


## As duas categorias de cada noite das quartas e das semis (as finais têm todas).
static func stage_divs(ev: FightEvent, w: GameWorld = null) -> Array:
	var divs: Array = spec(w, "vfl")["divs"]
	var y := woy(ev.week)
	if y in [PFL_EXTRA_QF, PFL_EXTRA_SF]:
		return divs.slice(6, 8)
	var i := VFL_QF.find(y)
	if i < 0:
		i = VFL_SF.find(y)
	if i < 0:
		return divs
	return divs.slice(i * 2, i * 2 + 2)


# --- Elenco ----------------------------------------------------------------------------------

## Uma vez por save: as duas ligas montam o elenco com quem está fora do UFC e coroam os campeões.
static func ensure(w: GameWorld) -> void:
	if int(w.leagues.get("v", 0)) >= VERSION:
		return
	w.leagues["v"] = VERSION
	for o: String in KINDS:
		state(w, o)
		_fill(w, o, true)
		for div: String in spec(w, o)["divs"]:
			var lst := roster(w, o, div)
			if lst.is_empty():
				continue
			var ch: Fighter = lst[0]
			# No Mundo real, o campeão de verdade do ONE (RealWorld._regional) fica com o cinturão.
			for x: Fighter in lst:
				if int(x.league.get("c", 0)) == 1:
					ch = x
					break
			# Na base oficial não coroamos o primeiro do ranking se a casa
			# não publicou um campeão. A vaga será decidida na carreira.
			if w.event_counters.has("_circuitos_reais") and int(ch.league.get("c", 0)) != 1:
				continue
			if o == "zen" or w.event_counters.has("_circuitos_reais"):
				state(w, o)["champ"][div] = ch.id
				_hist(w, o, div, ch, "campeão quando a carreira começou")
			else:
				# Na VFL o "campeão" é o da temporada passada.
				state(w, o)["champ"][div] = ch.id
				_hist(w, o, div, ch, "campeão da temporada %d" % (w.year() - 1))


## Mensal: completa os elencos (quem o UFC soltou, agentes livres, promessas e, na Zenith, as
## estrelas da Ásia) e tenta tirar gente do UFC e da equipe do jogador.
static func month(w: GameWorld) -> void:
	if int(w.leagues.get("v", 0)) < VERSION:
		return
	for o: String in KINDS:
		_fill(w, o, false)
	_poach(w)


static func _wants(w: GameWorld, o: String, f: Fighter, initial: bool) -> float:
	if f.retired or not f.is_pro() or signed(f) or Rival.signed(f) or Reality.busy(f) or Promotions.on_roster(w, f) or w.is_user_fighter(f):
		return -1.0
	if not initial and (not Houses.can_leave(w, f) or (Houses.of(w, f) != "" and Houses.contract_left(f) > 1)):
		return -1.0
	# No primeiro dia, quem é do KSW, do ACA ou de outra casa de verdade começa nela.
	if initial and Houses.data().has(String(f.vida.get("liga_real", ""))):
		return -1.0
	if w.is_president() and Org.eligible(w, f):
		return -1.0
	var age := w.age_of(f)
	if age > 37 or f.fights() < 4:
		return -1.0
	if not initial and w.week - int(f.league.get("ex", -99)) < 16:
		return -1.0
	var sc := float(f.level()) + f.popularity * 0.25 + float(clampi(f.streak, -2, 4)) * 2.0
	if f.promo.has("ex"):
		sc += 8.0 # quem já foi do UFC vende ingresso
	if o == "zen":
		if Promotions.circuit_of(f) == "AFC":
			sc += 12.0
		sc += f.popularity * 0.2
	else:
		if f.nation == "USA":
			sc += 6.0
	if age > 34:
		sc -= float(age - 34) * 3.0
	# Quem precisa de dinheiro (ou só pensa nele) assina mais fácil.
	if Persona.has(f, "mercenario") or (f.earn.has("c") and Fortuna.broke(f)):
		sc += 6.0
	return sc


static func _fill(w: GameWorld, o: String, initial: bool) -> void:
	var od := spec(w, o)
	var r := _r(w, [w.week, o, "elenco"])
	for div: String in od["divs"]:
		var have := roster(w, o, div).size()
		var need := int(od["per_div"]) - have
		if need <= 0:
			continue
		var cands: Array = []
		for f: Fighter in w.in_division(div):
			var sc := _wants(w, o, f, initial)
			if sc > 0.0:
				cands.append([sc, f])
		cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
		# Fora da criação, no máximo três por mês por categoria.
		for it: Array in cands.slice(0, need if initial else mini(need, 3)):
			var f: Fighter = it[1]
			# Quem está perto da porta do UFC às vezes prefere esperar a chamada.
			var rk := w.rank_of(f)
			if not initial and rk > 0 and rk <= Rankings.lgc_size(div) + 12 and w.age_of(f) <= 29 and not f.promo.has("ex") and r.randf() < 0.55:
				continue
			var why := "ex_ufc" if f.promo.has("ex") and w.week - int(f.promo.get("ex", -999)) < 40 else ("agente_livre" if f.league.has("ex") else ("promessa" if w.age_of(f) <= 27 else ""))
			join(w, f, o, offer_pay(w, f, o), 3 + r.randi_range(0, 2), why, not initial)


## Mensal: a cada tanto uma liga faz proposta a um lutador do jogador (empresário) ou a uma estrela
## da liga do presidente. Só quem tem nível de liga grande.
static func _poach(w: GameWorld) -> void:
	var r := _r(w, [w.week, "assedio"])
	if w.is_president():
		_poach_president(w, r)
		return
	for f: Fighter in w.user_fighters():
		if signed(f) or not f.is_pro() or f.level() < 60 or w.age_of(f) > 35 or not Houses.can_leave(w, f):
			continue
		if not Decisions.find(w, "liga", f.id).is_empty():
			continue
		if w.week - int(f.league.get("ask", -99)) < 26:
			continue
		var on_ufc := Promotions.on_roster(w, f)
		# No UFC, a proposta chega perto do fim do contrato (é quando dá para sair); fora dele, a
		# qualquer hora para quem está em alta.
		var p := 0.0
		if on_ufc:
			p = 0.45 if int(f.promo.get("n", 4)) <= 1 else 0.03
		else:
			p = 0.12 + clampf((float(f.level()) - 60.0) / 60.0, 0.0, 0.3)
		if r.randf() >= p:
			continue
		var o := "zen" if (Promotions.circuit_of(f) == "AFC" or f.popularity > 55.0) and r.randf() < 0.6 else "vfl"
		_offer_user(w, f, o)


static func _offer_user(w: GameWorld, f: Fighter, o: String) -> void:
	f.league["ask"] = w.week
	var pay := offer_pay(w, f, o)
	var n := CONTRACT
	var on_ufc := Promotions.on_roster(w, f)
	var ufc_now := float(Matchmaker.purse(w, f, 2, false)["show"]) if on_ufc else 0.0
	var text := "A %s quer %s: contrato de %s com bolsa de %s por luta (mais o mesmo de vitória)." % [name_of(o), f.short_name(), Fmt.plural(n, "luta", "lutas"), Fmt.money(pay)]
	if on_ufc:
		text += " No %s ele ganha %s." % [Promotions.top_name(), Fmt.money(ufc_now)]
	if o == "vfl":
		text += " Na %s o título da temporada vale mais %s." % [short_of(o), Fmt.money(prize(w))]
	var opts: Array = [["Assinar com a %s" % short_of(o), "Dinheiro garantido, mas ele sai do ranking do %s." % Promotions.top_name()]]
	if on_ufc:
		opts.append(["Usar a proposta no %s" % Promotions.top_name(), "Pede aumento ao %s. Pode cobrir, ou pode deixar ir." % Promotions.top_name()])
	opts.append(["Recusar", "Segue onde está."])
	Decisions.add(w, "liga", f.id, "Proposta da %s" % short_of(o), text, opts, opts.size() - 1, w.week + 3, {"o": o, "pay": pay, "n": n})


static func _poach_president(w: GameWorld, r: RandomNumberGenerator) -> void:
	# Com a liga rival do presidente (Rival) fazendo oferta, uma proposta de cada vez.
	if r.randf() > 0.25 or not Decisions.find(w, "liga", -1).is_empty() or w.rival.has("raid"):
		return
	var cands: Array = []
	for div: String in w.rankings:
		var lst: Array = w.rankings[div]
		for i in mini(8, lst.size()):
			var f := w.fighter(int(lst[i]))
			if f != null and not signed(f) and not Rival.signed(f) and not Reality.busy(f) and f.popularity >= 35.0 and w.age_of(f) <= 34 and w.week - int(f.league.get("ask", -99)) >= 40:
				cands.append(f)
	if cands.is_empty():
		return
	var f: Fighter = cands[r.randi_range(0, cands.size() - 1)]
	var o := "zen" if r.randf() < 0.5 else "vfl"
	f.league["ask"] = w.week
	var pay := offer_pay(w, f, o)
	var keep := snappedf(pay * 2.0 * 0.6, 1000.0)
	var text := "A %s ofereceu a %s um contrato de %s por luta. A equipe dele avisa: com uma luva de %s ele fica na %s." % [name_of(o), f.display_name(), Fmt.money(pay), Fmt.money(keep), w.league_short()]
	var opts := [["Pagar a luva", "Sai %s do caixa e ele segue na sua liga." % Fmt.money(keep)], ["Deixar ir", "Ele assina com a %s e sai do seu ranking." % short_of(o)]]
	Decisions.add(w, "liga", -1, "A %s quer %s" % [short_of(o), f.short_name()], text, opts, 1, w.week + 3, {"o": o, "pay": pay, "t": f.id, "keep": keep})


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	var a: Dictionary = d.get("a", {})
	var o := String(a.get("o", "vfl"))
	if a.has("t"):
		var tf := w.fighter(int(a["t"]))
		if tf == null or tf.retired:
			return ""
		if i == 0:
			var t := w.user_team()
			if t != null:
				t.add_money(w.week, "Luva para %s" % tf.short_name(), -float(a.get("keep", 0.0)))
			Repute.add(w, tf, 2.0, 0.0)
			w.add_news("liga", "%s recusa a %s e fica na %s." % [tf.display_name(), name_of(o), w.league_short()], [tf.id])
			return "%s fica." % tf.short_name()
		join(w, tf, o, float(a.get("pay", 20000.0)), CONTRACT, "agente_livre")
		return "%s foi para a %s." % [tf.short_name(), short_of(o)]
	if f == null:
		return ""
	var opts: Array = d.get("o", [])
	var label := String((opts[i] as Array)[0]) if i < opts.size() else ""
	if label.begins_with("Assinar"):
		join(w, f, o, float(a.get("pay", 20000.0)), int(a.get("n", CONTRACT)), "agente_livre")
		return "%s assinou com a %s." % [f.short_name(), short_of(o)]
	if label.begins_with("Usar"):
		# O UFC cobre quem está no alto do ranking e tem nome; o resto, deixa ir.
		var rk := w.rank_of(f)
		var p := clampf(0.25 + (0.45 if rk >= 0 and rk <= 5 else (0.25 if rk >= 0 and rk <= 15 else 0.0)) + f.popularity / 200.0, 0.1, 0.9)
		var r := _r(w, [w.week, f.id, "cobrir"])
		if r.randf() < p:
			var ufc_now := float(Matchmaker.purse(w, f, 2, false)["show"])
			var raise := clampf(float(a.get("pay", ufc_now)) / maxf(1.0, ufc_now) - 1.0, 0.15, 0.8)
			f.promo["k"] = snappedf(float(f.promo.get("k", 1.0)) * (1.0 + raise), 0.01)
			f.promo["n"] = maxi(int(f.promo.get("n", 1)), CONTRACT)
			w.add_news("contrato", "O %s cobre a proposta da %s e %s renova com bolsa %d%% maior." % [Promotions.top_name(), short_of(o), f.display_name(), int(round(raise * 100.0))], [f.id], true)
			Morale.bump(w, f, 6.0, "Aumento no %s" % Promotions.top_name())
			return "O %s cobriu: bolsa %d%% maior." % [Promotions.top_name(), int(round(raise * 100.0))]
		join(w, f, o, float(a.get("pay", 20000.0)), int(a.get("n", CONTRACT)), "agente_livre")
		return "O %s não cobriu e %s foi para a %s." % [Promotions.top_name(), f.short_name(), short_of(o)]
	return "%s recusou a %s." % [f.short_name(), short_of(o)]


## Fim do contrato na liga: a CPU renova com quem ganha e está inteiro; o do jogador decide.
static func _renewal(w: GameWorld, f: Fighter) -> void:
	var o := org_of(f)
	var wins := 0
	var n := 0
	for h: Dictionary in f.history.slice(maxi(0, f.history.size() - 4)):
		n += 1
		if String(h.get("res", "")) == "V":
			wins += 1
	if w.is_user_fighter(f):
		var pay := offer_pay(w, f, o)
		var text := "O contrato de %s com a %s acabou. A liga oferece mais %s com bolsa de %s por luta." % [f.short_name(), name_of(o), Fmt.plural(CONTRACT, "luta", "lutas"), Fmt.money(pay)]
		var opts := [["Assinar com a %s" % short_of(o), "Renova por mais %s." % Fmt.plural(CONTRACT, "luta", "lutas")], ["Virar agente livre", "Volta aos circuitos; o %s pode chamar." % Promotions.top_name()]]
		f.league["n"] = 1
		Decisions.add(w, "liga", f.id, "Renovação com a %s" % short_of(o), text, opts, 0, w.week + 3, {"o": o, "pay": pay, "n": CONTRACT})
		return
	var age := w.age_of(f)
	if wins * 2 < n or age >= 36:
		let_go(w, f, "contrato não renovado")
		return
	# Quem está no auge às vezes testa o mercado (o UFC pode chamar).
	if f.level() >= 72 and age <= 31 and _r(w, [w.week, f.id, "testa"]).randf() < 0.35:
		let_go(w, f, "quer testar o mercado")
		return
	f.league["n"] = CONTRACT
	f.league["pay"] = maxf(float(f.league.get("pay", 0.0)), offer_pay(w, f, o))


# --- Lutas -----------------------------------------------------------------------------------

## Toda semana, depois do calendário: monta a temporada da VFL, marca as lutas do mata-mata, as
## disputas da Zenith e completa os cards das noites das ligas.
static func book(w: GameWorld) -> void:
	if int(w.leagues.get("v", 0)) < VERSION:
		return
	_check_champs(w)
	_season(w)
	if woy(w.week) > VFL_F:
		for br: Dictionary in (season(w).get("b", {}) as Dictionary).values():
			if int(br.get("ch", -1)) < 0 and br.has("f"):
				_settle(w, br, "f")
	for ev: FightEvent in w.events.values():
		if not is_league_event(ev) or ev.done or ev.week < w.week + 1 or ev.week > w.week + 8:
			continue
		if ev.kind == "vfl":
			_book_stage(w, ev)
		else:
			_book_zen_title(w, ev)
		_fill_card(w, ev)


static func _check_champs(w: GameWorld) -> void:
	for o: String in KINDS:
		var ch: Dictionary = state(w, o)["champ"]
		for div: String in ch.keys():
			var f := w.fighter(int(ch[div]))
			if f == null or f.retired or org_of(f) != o or f.division != div:
				ch.erase(div)
				if f != null:
					_hist(w, o, div, f, "deixou o cinturão vago")


static func _ready_for(w: GameWorld, f: Fighter, ev: FightEvent) -> bool:
	return f != null and signed(f) and f.injury.is_empty() and Matchmaker.can_fight_on(w, f, ev.week)


static func _book(w: GameWorld, ev: FightEvent, fa: Fighter, fb: Fighter, tag: String, main: bool, title: bool) -> Bout:
	var b := Matchmaker.make_bout(w, ev, fa, fb, false, main)
	b.lg = tag
	if title or tag == "vfl:f":
		b.rounds = 5
	b.purse_a = purse(w, w.fighter(b.a), title or tag == "vfl:f")
	b.purse_b = purse(w, w.fighter(b.b), title or tag == "vfl:f")
	Card.refresh(w, ev)
	return b


## Na fila do ringue contam as três últimas lutas na casa no último ano.
## O rating ainda decide a entrada, mas uma vitória recente pode inverter a ordem.
static func zen_form(w: GameWorld, f: Fighter) -> Dictionary:
	var score := f.rating
	var form: Array = []
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		var ago := w.week - int(h.get("week", -999))
		if ago > 52 or form.size() == 3:
			break
		var b := w.bout(int(h.get("bout", -1)))
		if b == null or b.lg not in ["zen", "zen:t"] or b.status != "feita":
			continue
		var code := String(h.get("res", "E"))
		var pts := 38.0 if code == "V" else (-30.0 if code == "D" else 0.0)
		score += pts * (1.0 - ago / 104.0) * (1.0 - form.size() * 0.2)
		form.push_front(code)
	return {"score": score, "form": " · ".join(form)}


static func zen_order(w: GameWorld, div: String) -> Array:
	var lst := roster(w, "zen", div)
	var scores := {}
	for f: Fighter in lst:
		scores[f.id] = zen_form(w, f).score
	lst.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return scores[a.id] > scores[b.id] if scores[a.id] != scores[b.id] else a.id < b.id)
	return lst


static func _book_zen_title(w: GameWorld, ev: FightEvent) -> void:
	var st := state(w, "zen")
	var last: Dictionary = st.get("last_t", {})
	# O cinturão há mais tempo sem defesa tem prioridade. Copiar evita
	# reordenar a constante e trocar a fila de outra carreira.
	var divisions: Array = (spec(w, "zen")["divs"] as Array).duplicate()
	divisions.sort_custom(func(a: String, b: String) -> bool:
		var gap := int(last.get(a, -999)) - int(last.get(b, -999))
		return gap < 0 if gap != 0 else a < b)
	for div: String in divisions:
		if ev.bouts.size() >= ev.slots or _has_tag(w, ev, "zen:t"):
			return
		if ev.week - int(last.get(div, -999)) < ZEN_TITLE_GAP:
			continue
		var lst := zen_order(w, div).filter(func(f: Fighter) -> bool: return _ready_for(w, f, ev))
		var ch := champion(w, "zen", div)
		var a: Fighter = null
		var b: Fighter = null
		if ch != null:
			if not _ready_for(w, ch, ev):
				continue
			a = ch
			for f: Fighter in lst:
				if f != ch and Matchmaker.can_face(w, ch, f):
					b = f
					break
		elif lst.size() >= 2:
			a = lst[0]
			for f: Fighter in lst.slice(1):
				if Matchmaker.can_face(w, a, f):
					b = f
					break
		if a == null or b == null:
			continue
		_book(w, ev, a, b, "zen:t", true, true)
		last[div] = ev.week
		st["last_t"] = last
		return


static func _has_tag(w: GameWorld, ev: FightEvent, tag: String) -> bool:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.lg == tag and b.status != "cancelada":
			return true
	return false


static func _fill_card(w: GameWorld, ev: FightEvent) -> void:
	var o := ev.kind
	var busy := _bracket_ids(w) if o == "vfl" else {}
	if o == "vfl" and w.event_counters.has("_circuitos_reais") and woy(w.week) == 0:
		# O primeiro card da filial pode ser montado antes da abertura da chave.
		for div: String in PFL_DIVS:
			var eligible := roster(w, o, div).filter(func(f: Fighter) -> bool: return w.age_of(f) <= 38)
			for f: Fighter in eligible.slice(0, 8):
				busy[f.id] = true
	if o == "zen":
		# Preservar os campeões disponíveis para a próxima defesa.
		for fid: Variant in state(w, "zen")["champ"].values():
			busy[int(fid)] = true
	var pool: Array = roster(w, o).filter(func(f: Fighter) -> bool: return _ready_for(w, f, ev) and not busy.has(f.id) and f.bout_id < 0 and ev.week - f.last_fight_week >= Matchmaker.camp_gap(w, f))
	if o == "vfl" and w.event_counters.has("_circuitos_reais") and stage_of(ev) == "":
		var circuit := "Africa" if ev.name.begins_with(short_of("vfl") + " Africa ") else ("MENA" if ev.name.begins_with(short_of("vfl") + " MENA ") else "")
		# As vagas de cada filial vão primeiro para o elenco local e para
		# quem aguarda há mais tempo. A chave oficial continua reservada.
		pool.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			var local_a := String(a.league.get("circuito", "")) == circuit
			var local_b := String(b.league.get("circuito", "")) == circuit
			if local_a != local_b:
				return local_a
			return a.last_fight_week < b.last_fight_week if a.last_fight_week != b.last_fight_week else a.id < b.id)
	var guard := 0
	while ev.bouts.size() < ev.slots and pool.size() >= 2 and guard < 30:
		guard += 1
		var fa: Fighter = pool.pop_front()
		var best: Fighter = null
		var best_d := 9999.0
		for fb: Fighter in pool:
			if fb.division != fa.division or not Matchmaker.can_face(w, fa, fb):
				continue
			var d := absf(fa.rating - fb.rating) - Rivalry.heat(w, fa, fb) * 2.0
			if d < best_d:
				best_d = d
				best = fb
		if best == null:
			continue
		pool.erase(best)
		_book(w, ev, fa, best, o, false, false)
	if not ev.bouts.is_empty():
		Card.refresh(w, ev)


# --- Temporada da VFL ------------------------------------------------------------------------

static func season(w: GameWorld) -> Dictionary:
	return state(w, "vfl").get("season", {})


static func _bracket_ids(w: GameWorld) -> Dictionary:
	var out := {}
	var s := season(w)
	for div: String in (s.get("b", {}) as Dictionary):
		var br: Dictionary = s["b"][div]
		if int(br.get("ch", -1)) >= 0:
			continue
		for fid: Variant in _alive(br):
			out[int(fid)] = true
	return out


## Quem ainda está vivo no mata-mata de uma categoria.
static func _alive(br: Dictionary) -> Array:
	for st: String in ["f", "sf", "qf"]:
		var ms: Array = br.get(st, [])
		if not ms.is_empty():
			var out: Array = []
			for m: Dictionary in ms:
				if int(m.get("w", -1)) >= 0:
					out.append(int(m["w"]))
				else:
					out.append(int(m["a"]))
					out.append(int(m["b"]))
			return out
	return br.get("q", [])


static func _season(w: GameWorld) -> void:
	var y := w.year()
	var s := season(w)
	if int(s.get("y", 0)) == y or woy(w.week) > VFL_QF[0] - 3:
		return
	if woy(w.week) < 1:
		return
	s = {"y": y, "b": {}}
	for div: String in spec(w, "vfl")["divs"]:
		var lst: Array = roster(w, "vfl", div).filter(func(f: Fighter) -> bool: return w.age_of(f) <= 38)
		if lst.size() < 4:
			continue
		s["b"][div] = {"q": lst.slice(0, 8).map(func(f: Fighter) -> int: return f.id)}
	state(w, "vfl")["season"] = s
	var names: Array = []
	for div: String in s["b"]:
		names.append(Matchmaker.division_name(div, true))
	if not names.is_empty():
		w.add_news("liga", "A %s abre a temporada %d. Cada título vale %s. Categorias em disputa: %s." % [short_of("vfl"), y, Fmt.money(prize(w)), ", ".join(names)], [])


## Pares das quartas: 1×8, 4×5, 2×7, 3×6 (com menos de oito, quem sobra passa direto).
static func _pairs(ids: Array) -> Array:
	var order := [[0, 7], [3, 4], [1, 6], [2, 5]]
	var out: Array = []
	for p: Array in order:
		var a := int(ids[p[0]]) if int(p[0]) < ids.size() else -1
		var b := int(ids[p[1]]) if int(p[1]) < ids.size() else -1
		if a >= 0 or b >= 0:
			out.append({"a": a, "b": b, "w": a if b < 0 else (b if a < 0 else -1), "bt": -1})
	return out


static func _book_stage(w: GameWorld, ev: FightEvent) -> void:
	var st := stage_of(ev)
	var s := season(w)
	if st == "" or int(s.get("y", 0)) != int(GameWorld.date_of(ev.week)["year"]):
		return
	for div: String in stage_divs(ev, w):
		if not (s.get("b", {}) as Dictionary).has(div):
			continue
		var br: Dictionary = s["b"][div]
		if not br.has(st):
			var src: Array = br.get("q", []) if st == "qf" else _winners(br.get("qf" if st == "sf" else "sf", []))
			if st != "qf" and src.size() < (br.get("qf" if st == "sf" else "sf", []) as Array).size():
				_settle(w, br, "qf" if st == "sf" else "sf")
				src = _winners(br.get("qf" if st == "sf" else "sf", []))
			if st != "qf" and src.size() < (br.get("qf" if st == "sf" else "sf", []) as Array).size():
				continue # a fase de antes ainda não acabou
			if st == "qf":
				br[st] = _pairs(src)
			else:
				var ms: Array = []
				for i in range(0, src.size(), 2):
					var a := int(src[i])
					var b := int(src[i + 1]) if i + 1 < src.size() else -1
					ms.append({"a": a, "b": b, "w": a if b < 0 else -1, "bt": -1})
				br[st] = ms
		for m: Dictionary in br[st]:
			if int(m.get("w", -1)) >= 0:
				continue
			var bt := w.bout(int(m.get("bt", -1)))
			if bt != null and bt.status != "cancelada":
				continue
			var fa := w.fighter(int(m["a"]))
			var fb := w.fighter(int(m["b"]))
			# Quem não pode lutar dá lugar a um reserva do elenco (como nas temporadas de verdade).
			if org_of(fa) != "vfl" or not _ready_for(w, fa, ev):
				fa = _reserve(w, div, ev, [fb])
				if fa != null:
					m["a"] = fa.id
			if org_of(fb) != "vfl" or not _ready_for(w, fb, ev):
				fb = _reserve(w, div, ev, [fa])
				if fb != null:
					m["b"] = fb.id
			if fa != null and fb != null and not Matchmaker.can_face(w, fa, fb):
				# Companheiros de equipe e parentes não se enfrentam na chave.
				var alternate := _reserve(w, div, ev, [fa])
				if alternate != null:
					fb = alternate
					m["b"] = fb.id
			if fa == null or fb == null or not Matchmaker.can_face(w, fa, fb):
				# Ninguém para entrar: quem está inteiro passa.
				var ok: Fighter = fa if _ready_for(w, fa, ev) else (fb if _ready_for(w, fb, ev) else null)
				if ok != null and ev.week - w.week <= 2:
					m["w"] = ok.id
				continue
			var b := _book(w, ev, fa, fb, "vfl:" + st, st == "f", false)
			m["bt"] = b.id


## Fase que já passou com luta caída e sem remarcação: segue quem está inteiro (ou o cabeça de chave),
## para a categoria não travar no meio da temporada.
static func _settle(w: GameWorld, br: Dictionary, st: String) -> void:
	var last := VFL_F if st == "f" else int((VFL_QF if st == "qf" else VFL_SF).back())
	if world_tournament(w) and st != "f":
		last = PFL_EXTRA_QF if st == "qf" else PFL_EXTRA_SF
	if woy(w.week) <= last:
		return
	for m: Dictionary in br.get(st, []):
		if m.get("vacant", false):
			continue
		if int(m.get("w", -1)) >= 0 and (st != "f" or int(br.get("ch", -1)) >= 0):
			continue
		var bt := w.bout(int(m.get("bt", -1)))
		if bt != null and bt.status == "marcada":
			continue
		var fa := w.fighter(int(m.get("a", -1)))
		var fb := w.fighter(int(m.get("b", -1)))
		var ok_a := org_of(fa) == "vfl" and fa.injury.is_empty()
		var ok_b := org_of(fb) == "vfl" and fb.injury.is_empty()
		m["w"] = fa.id if ok_a else (fb.id if ok_b else -1)
		if st == "f" and int(m["w"]) >= 0 and int(br.get("ch", -1)) < 0:
			var wf := w.fighter(int(m["w"]))
			br["ch"] = wf.id
			state(w, "vfl")["champ"][wf.division] = wf.id
			_hist(w, "vfl", wf.division, wf, "campeão da temporada sem a final")
			Fortuna.prize(w, wf, prize(w), "Prêmio da temporada da %s" % short_of("vfl"))
			w.add_news("liga", "Sem final na %s (%s), %s fica com o título da temporada e recebe %s." % [short_of("vfl"), Matchmaker.division_name(wf.division, true), wf.display_name(), Fmt.money(prize(w))], [wf.id])


static func _winners(ms: Array) -> Array:
	var out: Array = []
	for m: Dictionary in ms:
		if int(m.get("w", -1)) >= 0:
			out.append(int(m["w"]))
	return out


static func _reserve(w: GameWorld, div: String, ev: FightEvent, avoid: Array) -> Fighter:
	var busy := _bracket_ids(w)
	for f: Fighter in roster(w, "vfl", div):
		if busy.has(f.id) or avoid.has(f) or not _ready_for(w, f, ev) or f.bout_id >= 0:
			continue
		if not avoid.is_empty() and _ready_for(w, avoid[0], ev) and org_of(avoid[0]) == "vfl" and not Matchmaker.can_face(w, f, avoid[0]):
			continue
		return f
	return null


## Depois de cada luta (Career.resolve): mata-mata, cinturão da Zenith, contrato.
static func after_fight(w: GameWorld, b: Bout, winner_id: int) -> void:
	var ev := w.event(b.event_id)
	if not is_league_event(ev):
		return
	var o := ev.kind
	var valid := winner_id >= 0
	if w.event_counters.has("_circuitos_reais"):
		valid = valid and not b.result.get("overturned", false) and b.result.get("method") != "SR" and winner_id not in b.weigh.get("missed", [])
		if b.lg == "zen:t" and int(state(w, o)["champ"].get(b.division, -1)) in b.weigh.get("missed", []):
			state(w, o)["champ"].erase(b.division)
	if b.lg == "zen:t" and valid:
		var champ_before := int((state(w, o)["champ"] as Dictionary).get(b.division, -1))
		state(w, o)["champ"][b.division] = winner_id
		var wf := w.fighter(winner_id)
		var lf := w.fighter(b.other(winner_id))
		var mine := w.is_user_fighter(wf) or w.is_user_fighter(lf)
		if champ_before == winner_id:
			w.add_news("liga", "%s defende o cinturão da %s (%s) contra %s." % [wf.display_name(), short_of(o), Matchmaker.division_name(b.division, true), lf.display_name()], [wf.id, lf.id], mine)
		else:
			_hist(w, o, b.division, wf, "venceu %s" % lf.display_name())
			Fame.add(w, wf, 6.0)
			w.add_news("liga", "%s vence %s e é %s da %s (%s)." % [wf.display_name(), lf.display_name(), "a nova campeã" if wf.is_female() else "o novo campeão", short_of(o), Matchmaker.division_name(b.division, true)], [wf.id, lf.id], mine)
	elif b.lg.begins_with("vfl:"):
		_bracket_result(w, b, winner_id)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if not signed(f) or org_of(f) != o:
			continue
		f.league["n"] = int(f.league.get("n", 1)) - 1
		if int(f.league["n"]) <= 0:
			_renewal(w, f)


## Desempate administrativo só da chave. O empate permanece no cartel.
## Havendo cartões, usa a soma dos pontos. Na igualdade, prevalece a
## classificação inicial. Reservas sem posição empatados usam sorteio estável.
static func _advance_on_draw(br: Dictionary, b: Bout) -> int:
	var margin := 0
	for card: Array in b.result.get("cards", []):
		if card.size() == 2:
			margin += int(card[0]) - int(card[1])
	if margin != 0:
		return b.a if margin > 0 else b.b
	var order: Array = br.get("q", [])
	var a := order.find(b.a)
	var c := order.find(b.b)
	if a != c:
		return b.a if c < 0 or (a >= 0 and a < c) else b.b
	return mini(b.a, b.b) if hash([b.id, "chave"]) % 2 == 0 else maxi(b.a, b.b)


static func _bracket_result(w: GameWorld, b: Bout, winner_id: int) -> void:
	var s := season(w)
	var br: Dictionary = (s.get("b", {}) as Dictionary).get(b.division, {})
	var st := b.lg.substr(4)
	var ev := w.event(b.event_id)
	if ev == null or ev.kind != "vfl" or int(GameWorld.date_of(ev.week).year) != int(s.get("y",-1)):
		return
	var pairs: Array = br.get(st, [])
	for slot in pairs.size():
		var m: Dictionary = pairs[slot]
		if int(m.get("bt",-1)) != b.id or int(m.get("w",-1)) >= 0 or bool(m.get("vacant",false)):
			continue
		if b.result.has("tournament"):
			return
		var method := String(b.result.get("method",""))
		if bool(b.result.get("overturned",false)) or method in ["NC","SR"] or (winner_id < 0 and method != "EMP") or (winner_id >= 0 and not b.has(winner_id)):
			m["notice"] = {"kind":"void","week":b.week,"text":"","out":-1,"bout":b.id,"event":b.event_id}
			b.result["tournament"] = {"slot":slot,"qualified":-1,"decision":"void"}
			return
		# Empate: passa quem estava na frente nas papeletas (ou o cabeça de chave).
		var wid := winner_id if winner_id >= 0 else _advance_on_draw(br, b)
		if st == "f" and w.event_counters.has("_circuitos_reais") and wid in b.weigh.get("missed", []):
			m["vacant"] = true
			br["ch"] = -1
			state(w, "vfl")["champ"].erase(b.division)
			b.result["tournament"] = {"slot":slot,"qualified":-1,"decision":"weight"}
			w.add_news("liga", "Título vago na %s (%s) após falha na balança." % [short_of("vfl"), Matchmaker.division_name(b.division, true)], [b.a, b.b], true)
			return
		if _winners(pairs).has(wid):
			return
		m["w"] = wid
		m["advance"] = "draw" if winner_id < 0 else "fight"
		b.result["tournament"] = {"slot":slot,"qualified":wid,"decision":m["advance"]}
		var wf := w.fighter(wid)
		var lf := w.fighter(b.other(wid))
		if wf == null or lf == null:
			return
		var mine := w.is_user_fighter(wf) or w.is_user_fighter(lf)
		var outcome := "%s vence %s" % [wf.display_name(), lf.display_name()] if winner_id >= 0 else "Após empate com %s, %s leva o desempate da chave" % [lf.display_name(), wf.display_name()]
		if st == "f":
			br["ch"] = wid
			state(w, "vfl")["champ"][b.division] = wid
			_hist(w, "vfl", b.division, wf, "campeão da temporada %d" % int(s.get("y", w.year())))
			Fame.add(w, wf, 8.0)
			Fortuna.prize(w, wf, prize(w), "Prêmio da temporada da %s" % short_of("vfl"))
			b.result["tournament"]["award"] = prize(w)
			w.add_news("liga", "%s na final da %s (%s) e leva %s pelo título da temporada %d." % [outcome, short_of("vfl"), Matchmaker.division_name(b.division, true), Fmt.money(prize(w)), int(s.get("y", w.year()))], [wf.id, lf.id], true)
		elif mine or w.is_followed(wf) or wf.level() >= 70:
			w.add_news("liga", "%s e vai %s da %s (%s)." % [outcome, "à final" if st == "sf" else "às semifinais", short_of("vfl"), Matchmaker.division_name(b.division, true)], [wf.id, lf.id], mine)
		return


static func _hist(w: GameWorld, o: String, div: String, f: Fighter, how: String) -> void:
	var h: Array = state(w, o)["hist"]
	h.append({"wk": w.week, "div": div, "id": f.id, "n": f.display_name(), "how": how})
	if h.size() > 80:
		state(w, o)["hist"] = h.slice(h.size() - 80)


## "VFL" ou "Zenith" se ele já foi campeão de uma liga rival (para a festa da chegada ao UFC).
static func former_champ(w: GameWorld, f: Fighter) -> String:
	if f == null:
		return ""
	for o: String in KINDS:
		for h: Dictionary in state(w, o)["hist"]:
			if int(h.get("id", -1)) == f.id and String(h.get("how", "")) != "deixou o cinturão vago":
				return short_of(o)
	return ""


## Linha curta para a ficha do atleta: "VFL · 3 lutas no contrato · US$ 40 mil por luta".
static func contract_line(f: Fighter) -> String:
	if not signed(f):
		return ""
	return "%s · %s no contrato · %s por luta" % [name_of(org_of(f)), Fmt.plural(int(f.league.get("n", 0)), "luta", "lutas"), Fmt.money(float(f.league.get("pay", 0.0)))]
