class_name Doping
extends RefCounted
## Antidoping. Quem luta é testado depois da luta (sempre na organização de topo, às vezes nas
## outras) e, no topo, também fora de competição. O risco de cada lutador sai do jeito dele
## (mercenário e encrenqueiro arriscam mais, humilde e disciplinado menos), da idade, da volta de
## lesão séria e do corte de peso (diurético); o programa antidoping da academia do jogador corta
## o risco de suplemento contaminado e ajuda a provar a contaminação.
##
## Caso positivo: suspensão provisória na hora (sai da luta marcada), vitória vira "sem resultado"
## (e o cinturão volta para quem perdeu, ou fica vago), imagem e respeito caem. Na equipe do
## jogador, a decisão é aceitar e colaborar (pena menor) ou contestar com advogado (custa, pode
## livrar ou piorar). Reincidente pega o dobro. Anabolizante faz a organização rescindir.
##
## Estado em `Fighter.dope`: {left (semanas de suspensão), cases, last (semana do último caso),
## sub (substância do caso aberto), st ("" | "prov" decisão pendente | "aud" audiência marcada),
## aud (semana da audiência), pen (pena se perder), ok (chance de ganhar a audiência)}.
## Nada aqui gasta `w.rng` ou `w.new_id`: os sorteios saem de hash da semana e do lutador.

const SUBS := {
	"suplemento": {"name": "Suplemento contaminado", "short": "um suplemento contaminado", "weeks": 26, "coop": 17, "lose": 30, "win": 0.38, "win_prog": 0.7, "k": 0.45},
	"diuretico": {"name": "Diurético", "short": "diurético", "weeks": 39, "coop": 26, "lose": 52, "win": 0.22, "win_prog": 0.3, "k": 0.3},
	"anabolizante": {"name": "Anabolizante", "short": "anabolizante", "weeks": 104, "coop": 78, "lose": 130, "win": 0.1, "win_prog": 0.12, "k": 0.25},
}
## Custo do advogado (US$) por substância.
const LAWYER := {"suplemento": 9000.0, "diuretico": 12000.0, "anabolizante": 18000.0}
## Programa antidoping da academia: custo semanal por atleta ativo (US$).
const PROGRAM_COST := 120.0
## Chance de o lutador ser testado depois da luta, por nível de organização.
const POST_TEST := [0.3, 0.65, 1.0]
## Chance semanal de teste surpresa no topo.
const OOC_TEST := 0.025
## Chance de dar positivo num teste, antes do risco pessoal.
const BASE := 0.0055


static func _roll(w: GameWorld, f: Fighter, salt: String) -> float:
	return float(absi(hash([w.seed, w.week, f.id, salt])) % 100000) / 100000.0


static func sub_name(key: String) -> String:
	return String((SUBS.get(key, SUBS["suplemento"]) as Dictionary)["name"])


static func free_week(w: GameWorld, f: Fighter) -> int:
	return w.week + int(f.dope.get("left", 0))


static func suspended(f: Fighter) -> bool:
	return int(f.dope.get("left", 0)) > 0


static func program_on(w: GameWorld, f: Fighter) -> bool:
	var t := w.team(f.team_id)
	return t != null and t.is_user and t.dope_prog


## Custo semanal do programa da academia do jogador (0 quando desligado).
static func program_cost(w: GameWorld) -> float:
	var t := w.user_team()
	if t == null or not t.dope_prog:
		return 0.0
	return PROGRAM_COST * maxi(1, w.user_fighters().size())


## Risco pessoal (multiplica `BASE`): 0,25 a 4.
static func risk(w: GameWorld, f: Fighter) -> float:
	var r := 0.55 + float(absi(hash([f.id, "integridade"])) % 1000) / 1000.0 * 0.9
	if Persona.has(f, "mercenario"):
		r *= 1.8
	if Persona.has(f, "encrenqueiro"):
		r *= 1.35
	if Persona.has(f, "humilde"):
		r *= 0.6
	if Persona.has(f, "disciplinado"):
		r *= 0.75
	var age := w.age_of(f)
	if age >= 33:
		r *= 1.0 + (age - 32) * 0.12
	# Voltou há pouco de lesão séria: a tentação de acelerar.
	for il: Array in f.inj_log:
		if w.week - int(il[0]) <= 30 and int(il[2]) >= 8:
			r *= 1.3
			break
	if int(f.dope.get("cases", 0)) > 0:
		r *= 1.6
	if program_on(w, f):
		r *= 0.55
	return clampf(r, 0.25, 4.0)


## Qual substância: o programa da academia derruba o suplemento contaminado; corte duro puxa o
## diurético.
static func _pick_sub(w: GameWorld, f: Fighter, x: float) -> String:
	var wts := {}
	for k: String in SUBS:
		wts[k] = float((SUBS[k] as Dictionary)["k"])
	if program_on(w, f):
		wts["suplemento"] *= 0.2
	var cut := WeightPlan.cut(f, WeightPlan.limit_of(f.division))
	wts["diuretico"] *= 1.6 if cut >= 0.1 else 0.7
	var tot := 0.0
	for k: String in wts:
		tot += float(wts[k])
	var acc := 0.0
	for k: String in wts:
		acc += float(wts[k]) / tot
		if x < acc:
			return k
	return "anabolizante"


## Depois da luta (Career.resolve, com o histórico já escrito): exame dos dois.
static func after_fight(w: GameWorld, b: Bout, tier: int) -> void:
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		if f == null or f.retired or suspended(f):
			continue
		if _roll(w, f, "teste:%d" % b.id) >= float(POST_TEST[clampi(tier, 0, 2)]):
			continue
		if _roll(w, f, "positivo:%d" % b.id) >= BASE * risk(w, f):
			continue
		positive(w, f, _pick_sub(w, f, _roll(w, f, "substancia")), b)


## Semanal: teste surpresa no topo, a suspensão que corre e a audiência que chega.
static func week(w: GameWorld) -> void:
	var cost := program_cost(w)
	if cost > 0.0:
		w.user_team().add_money(w.week, "Programa antidoping", -cost)
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		if not f.dope.is_empty():
			_tick(w, f)
			continue
		if f.bout_id >= 0 or not f.is_pro() or Rankings.tier_of(w, f) < 2:
			continue
		if _roll(w, f, "surpresa") < OOC_TEST and _roll(w, f, "surpresa+") < BASE * 0.7 * risk(w, f):
			positive(w, f, _pick_sub(w, f, _roll(w, f, "substancia")), null)


static func _tick(w: GameWorld, f: Fighter) -> void:
	var d := f.dope
	if String(d.get("st", "")) == "aud" and w.week >= int(d.get("aud", w.week)):
		_hearing(w, f)
	var left := int(d.get("left", 0))
	if left <= 0:
		return
	d["left"] = left - 1
	if int(d["left"]) <= 0 and String(d.get("st", "")) == "":
		d["left"] = 0
		var mine := w.is_user_fighter(f)
		if mine or w.is_followed(f) or w.rank_of(f) <= 15:
			w.add_news("antidoping", "%s cumpre a suspensão do antidoping e pode voltar a lutar." % f.display_name(), [f.id], mine)


## Caso positivo. `b` é a luta do exame (null no teste surpresa).
static func positive(w: GameWorld, f: Fighter, sub: String, b: Bout) -> void:
	var s: Dictionary = SUBS[sub]
	var repeat := int(f.dope.get("cases", 0)) > 0
	var pen := int(s["weeks"]) * (2 if repeat else 1)
	f.dope["cases"] = int(f.dope.get("cases", 0)) + 1
	f.dope["last"] = w.week
	f.dope["sub"] = sub
	f.dope["left"] = pen
	var mine := w.is_user_fighter(f)
	# Frases inteiras (sem pedaço colado): a tradução casa o molde certo.
	var news := ""
	if b != null:
		news = "Antidoping: %s testa positivo para %s no exame depois da luta e está suspensa provisoriamente." if f.is_female() else "Antidoping: %s testa positivo para %s no exame depois da luta e está suspenso provisoriamente."
	else:
		news = "Antidoping: %s testa positivo para %s num teste surpresa e está suspensa provisoriamente." if f.is_female() else "Antidoping: %s testa positivo para %s num teste surpresa e está suspenso provisoriamente."
	w.add_news("antidoping", news % [f.display_name(), String(s["short"])], [f.id], true)
	# Sai da luta marcada.
	var booked := w.bout(f.bout_id)
	if booked != null and booked.status == "marcada":
		Career.cancel_bout(w, booked, "%s foi suspenso no antidoping" % f.display_name(), f.id)
	if b != null and int(b.result.get("winner_id", -1)) == f.id:
		_overturn(w, f, b)
	Repute.add(w, f, -14.0 if sub == "suplemento" else -24.0, -10.0 if sub == "suplemento" else -22.0, "antidoping")
	f.popularity = maxf(1.0, f.popularity * (0.92 if sub == "suplemento" else 0.8))
	Morale.bump(w, f, -10.0, "Pego no antidoping")
	_drop_belts(w, f)
	if sub == "anabolizante":
		PromoDeal.rescind(w, f, "anabolizante no antidoping")
	if mine:
		f.dope["st"] = "prov"
		_ask(w, f, pen, repeat)
	else:
		_cpu_choice(w, f, pen)


## Vitória anulada: os dois cartéis trocam a vitória e a derrota por "sem resultado".
static func _overturn(w: GameWorld, f: Fighter, b: Bout) -> void:
	var o := w.fighter(b.other(f.id))
	var method := String(b.result.get("method", "DEC"))
	var kw := "ko_w" if method in ["KO", "TKO"] else ("sub_w" if method == "FIN" else "dec_w")
	var kl := "ko_l" if method in ["KO", "TKO"] else ("sub_l" if method == "FIN" else "dec_l")
	f.record["w"] = maxi(0, int(f.record["w"]) - 1)
	f.record[kw] = maxi(0, int(f.record.get(kw, 0)) - 1)
	f.record["nc"] = int(f.record.get("nc", 0)) + 1
	f.streak = 0
	f.rating -= 22.0
	_mark_nc(f, b.id)
	if o != null:
		o.record["l"] = maxi(0, int(o.record["l"]) - 1)
		o.record[kl] = maxi(0, int(o.record.get(kl, 0)) - 1)
		o.record["nc"] = int(o.record.get("nc", 0)) + 1
		o.rating += 14.0
		o.challenge_lock = mini(o.challenge_lock, w.week)
		_mark_nc(o, b.id)
	b.result["overturned"] = true
	var archive: Dictionary = w.site.get("classics",{})
	var year := str(GameWorld.date_of(b.week).year)
	if archive.has(year):
		archive[year] = archive[year].filter(func(item: Dictionary) -> bool: return int(item.bout) != b.id)
	var candidate: Dictionary = w.season.get("luta", {})
	if int(candidate.get("week",-1)) == b.week and int(candidate.get("a",-1)) == b.a and int(candidate.get("b",-1)) == b.b:
		w.season.erase("luta")
	# Cinturão: quem perdeu o título volta a ser campeão; vencedor de cinturão vago devolve.
	if b.title and int(w.champions.get(b.division, -1)) == f.id:
		var back := o != null and not o.retired and o.division == b.division and bool(_hist(o, b.id).get("dethroned", false))
		f.titles_won = maxi(0, f.titles_won - (0 if f.title_defenses > 0 and not bool(_hist(f, b.id).get("dethroned_other", false)) else 1))
		if back:
			w.champions[b.division] = o.id
			o.titles_won += 1
			Org.record_title(w, b.division, o, "devolvido: %s pego no antidoping" % f.display_name(), "")
			w.add_news("cinturao", "Resultado anulado: o cinturão dos %s volta para %s." % [Matchmaker.division_name(b.division, true), o.display_name()], [o.id, f.id], true)
		else:
			Org.record_vacate(w, b.division, f, "teve a vitória anulada no antidoping e o cinturão ficou vago")
			w.champions[b.division] = -1
			w.add_news("cinturao", "Resultado anulado: o cinturão dos %s fica vago." % Matchmaker.division_name(b.division, true), [f.id], true)
			Titles.promote(w, b.division)
	elif b.interim and int(w.interim.get(b.division, -1)) == f.id:
		w.interim.erase(b.division)
		w.add_news("cinturao", "Resultado anulado: o cinturão interino dos %s fica vago." % Matchmaker.division_name(b.division, true), [f.id], true)


static func _hist(f: Fighter, bout_id: int) -> Dictionary:
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		if int(h.get("bout", -1)) == bout_id:
			return h
	return {}


static func _mark_nc(f: Fighter, bout_id: int) -> void:
	var h := _hist(f, bout_id)
	if h.is_empty():
		return
	h["was"] = String(h.get("res", ""))
	h["res"] = "SR"
	h["detail"] = "Anulada: antidoping"


## Suspenso não segura cinturão: o campeão perde o título, o interino também.
static func _drop_belts(w: GameWorld, f: Fighter) -> void:
	if int(w.champions.get(f.division, -1)) == f.id:
		Org.record_vacate(w, f.division, f, "perdeu o cinturão no escritório: suspenso no antidoping")
		w.champions[f.division] = -1
		w.add_news("cinturao", "%s perde o cinturão dos %s por causa do antidoping." % [f.display_name(), Matchmaker.division_name(f.division, true)], [f.id], true)
		Titles.promote(w, f.division)
	if int(w.interim.get(f.division, -1)) == f.id:
		w.interim.erase(f.division)


# --- Decisão do jogador ----------------------------------------------------------------------

static func _win_chance(w: GameWorld, f: Fighter, sub: String) -> float:
	var s: Dictionary = SUBS[sub]
	return float(s["win_prog"] if program_on(w, f) else s["win"])


static func _ask(w: GameWorld, f: Fighter, pen: int, repeat: bool) -> void:
	var sub := String(f.dope.get("sub", "suplemento"))
	var s: Dictionary = SUBS[sub]
	var k := 2 if repeat else 1
	var coop := int(s["coop"]) * k
	var lose := int(s["lose"]) * k
	var win_txt := "provar a contaminação" if sub == "suplemento" else "reduzir a pena"
	var win_pen := 0 if sub == "suplemento" else int(round(pen * 0.5))
	var text := ("%s testou positivo para %s. A suspensão provisória já vale. Pena prevista: %s, por ser reincidente." if repeat else "%s testou positivo para %s. A suspensão provisória já vale. Pena prevista: %s.") % [f.display_name(), String(s["short"]), Health.weeks_text(pen)]
	var opts := [
		["Aceitar e colaborar", "A pena cai para %s. O caso fecha agora e a imagem sofre menos." % Health.weeks_text(coop), coop],
		["Contestar com advogado", "Custa %s. Chance de %s: %d%%. Se perder, a pena sobe para %s." % [Fmt.money(LAWYER[sub]), win_txt, int(round(_win_chance(w, f, sub) * 100.0)), Health.weeks_text(lose)], win_pen],
	]
	Decisions.add(w, "dope", f.id, "Antidoping: %s" % f.short_name(), text, opts, 0, w.week + 2, {"pen": pen, "lose": lose})


static func _cpu_choice(w: GameWorld, f: Fighter, pen: int) -> void:
	var sub := String(f.dope.get("sub", "suplemento"))
	var proud := Persona.has(f, "encrenqueiro") or Persona.has(f, "falastrao") or sub == "suplemento"
	if proud and _roll(w, f, "contesta") < 0.6:
		var s: Dictionary = SUBS[sub]
		var k := 2 if int(f.dope.get("cases", 1)) > 1 else 1
		_contest(w, f, int(s["lose"]) * k, 0 if sub == "suplemento" else int(round(pen * 0.5)))
	else:
		_accept(w, f, int((SUBS[sub] as Dictionary)["coop"]) * (2 if int(f.dope.get("cases", 1)) > 1 else 1))


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null:
		return ""
	var a: Dictionary = d.get("a", {})
	var opts: Array = d.get("o", [])
	if i == 0:
		_accept(w, f, int((opts[0] as Array)[2]))
		return "%s cumpre %s de suspensão." % [f.short_name(), Health.weeks_text(int(f.dope.get("left", 0)))]
	var sub := String(f.dope.get("sub", "suplemento"))
	var t := w.user_team()
	if t != null:
		t.add_money(w.week, "Advogado de %s" % f.short_name(), -float(LAWYER.get(sub, 10000.0)))
	_contest(w, f, int(a.get("lose", 52)), int((opts[1] as Array)[2]))
	return "A audiência de %s fica para %s." % [f.short_name(), GameWorld.week_short(int(f.dope.get("aud", w.week)))]


static func _accept(w: GameWorld, f: Fighter, weeks: int) -> void:
	var served := w.week - int(f.dope.get("last", w.week))
	f.dope["left"] = maxi(1, weeks - served)
	f.dope["st"] = ""
	f.dope.erase("aud")
	Repute.add(w, f, 3.0, 2.0, "colaborou com o antidoping")
	var mine := w.is_user_fighter(f)
	if mine or w.is_followed(f) or w.rank_of(f) <= 15:
		w.add_news("antidoping", "%s aceita a punição do antidoping: suspensão de %s." % [f.display_name(), Health.weeks_text(weeks)], [f.id], mine)


static func _contest(w: GameWorld, f: Fighter, lose: int, win_pen: int) -> void:
	f.dope["st"] = "aud"
	f.dope["aud"] = w.week + 6
	f.dope["pen"] = lose
	f.dope["win_pen"] = win_pen
	f.dope["ok"] = _win_chance(w, f, String(f.dope.get("sub", "suplemento")))


static func _hearing(w: GameWorld, f: Fighter) -> void:
	var d := f.dope
	var won := _roll(w, f, "audiencia") < float(d.get("ok", 0.2))
	var served := w.week - int(d.get("last", w.week))
	var mine := w.is_user_fighter(f)
	var big := mine or w.is_followed(f) or w.rank_of(f) <= 15
	d["st"] = ""
	d.erase("aud")
	d.erase("ok")
	if won:
		var wp := int(d.get("win_pen", 0))
		d["left"] = maxi(0, wp - served)
		Repute.add(w, f, 8.0 if wp == 0 else 3.0, 6.0 if wp == 0 else 2.0, "venceu a audiência do antidoping")
		if big:
			if wp == 0:
				w.add_news("antidoping", "%s prova a contaminação do suplemento e está liberado para lutar." % f.display_name() if not f.is_female() else "%s prova a contaminação do suplemento e está liberada para lutar." % f.display_name(), [f.id], mine)
			else:
				w.add_news("antidoping", "%s consegue reduzir a pena do antidoping: volta em %s." % [f.display_name(), Health.weeks_text(int(d["left"]))], [f.id], mine)
	else:
		d["left"] = maxi(1, int(d.get("pen", 52)) - served)
		Repute.add(w, f, -4.0, -4.0, "perdeu a audiência do antidoping")
		if big:
			w.add_news("antidoping", "%s perde a audiência do antidoping e a pena sobe: fora por %s." % [f.display_name(), Health.weeks_text(int(d["left"]))], [f.id], mine)
	d.erase("pen")
	d.erase("win_pen")


## Texto curto da situação (ficha e lista da equipe).
static func status_text(w: GameWorld, f: Fighter) -> String:
	var d := f.dope
	if d.is_empty():
		return ""
	match String(d.get("st", "")):
		"prov":
			return "Suspensão provisória: %s" % sub_name(String(d.get("sub", "")))
		"aud":
			return "Audiência do antidoping em %s" % GameWorld.week_short(int(d.get("aud", w.week)))
	if int(d.get("left", 0)) > 0:
		return "Suspenso no antidoping até %s" % GameWorld.week_short(free_week(w, f))
	return ""
