class_name Assistant
extends RefCounted
## O assistente do empresário: alguém contratado no mercado de staff (papel "assistente") que
## toca as áreas que o jogador delegar, uma por uma. Cada área depende de um dos cinco atributos
## dele, e quanto mais baixo o atributo, mais ele erra: fecha a luta errada, deixa passar a boa,
## esquece a renovação, monta o camp errado, gasta antes da hora. Nem o melhor acerta sempre.
##
## Ele decide no começo de cada semana, depois que o mundo andou (`run`, chamado no fim de
## Career.advance_week), e anota o que fez no diário, que o Início e a tela dele mostram. As
## lutas da casa, com a área do córner delegada, ele resolve na virada da semana (`fight`).
##
## w.assist = {"areas": {área: true}, "log": [{wk, a, t, k}], "ch": {"id do lutador": semana}}
## (k: 1 acerto, 0 neutro, -1 erro; "ch" guarda o último desafio de cada lutador).

const ATTRS := ["negocio", "olho", "treino", "trato", "gestao"]
const ATTR_NAMES := {"negocio": "Negociação", "olho": "Olho para talento", "treino": "Treino", "trato": "Trato com gente", "gestao": "Gestão"}
## [área, nome, atributo que manda nela]
const AREAS := [
	["propostas", "Propostas de luta", "negocio"],
	["contratos", "Renovações", "negocio"],
	["contratacoes", "Contratações", "olho"],
	["camp", "Treino e camp", "treino"],
	["lutas", "Córner nas lutas", "treino"],
	["imprensa", "Coletiva e entrevista", "trato"],
	["conversas", "Conversas com a equipe", "trato"],
	["academia", "Staff e obras", "gestao"],
	["negocios", "Negócios da academia", "gestao"],
]
const LOG_MAX := 40
## Funções de staff que ele mesmo contrata quando toca a academia, na ordem.
const HIRE_ORDER := ["striking", "wrestling", "jiujitsu", "fisico", "fisio", "nutri", "olheiro"]
const HIRE_LINES := {
	"striking": "Contratou %s como técnico de striking.",
	"wrestling": "Contratou %s como técnico de wrestling.",
	"jiujitsu": "Contratou %s como professor de jiu-jitsu.",
	"fisico": "Contratou %s como preparador físico.",
	"fisio": "Contratou %s como fisioterapeuta.",
	"nutri": "Contratou %s como nutricionista.",
	"olheiro": "Contratou %s como olheiro.",
}


## Salário por semana: menos que um técnico do mesmo nível (ele não dá aula), mas o bom pesa.
static func wage_for(q: float) -> float:
	return snappedf(200.0 + q * q * 0.2, 50.0)


# --- Quem e o quê --------------------------------------------------------------------------

## O assistente contratado ({} sem ninguém, e sempre {} no papel de presidente).
static func who(w: GameWorld) -> Dictionary:
	if w == null or w.is_president():
		return {}
	var t := w.user_team()
	return t.staff_of("assistente") if t != null else {}


static func attr(w: GameWorld, key: String) -> float:
	var s := who(w)
	if s.is_empty():
		return 0.0
	return float((s.get("attrs", {}) as Dictionary).get(key, s.get("quality", 50.0)))


static func attrs_of(s: Dictionary) -> Dictionary:
	var a: Dictionary = s.get("attrs", {})
	if a.is_empty():
		for k: String in ATTRS:
			a[k] = int(s.get("quality", 50.0))
	return a


static func area_name(area: String) -> String:
	for a: Array in AREAS:
		if a[0] == area:
			return String(a[1])
	return area


static func area_attr(area: String) -> String:
	for a: Array in AREAS:
		if a[0] == area:
			return String(a[2])
	return "gestao"


## O ponto forte e o ponto fraco de um candidato: [atributo forte, atributo fraco].
static func best_worst(s: Dictionary) -> Array:
	var a := attrs_of(s)
	var hi := String(ATTRS[0])
	var lo := String(ATTRS[0])
	for k: String in ATTRS:
		if int(a[k]) > int(a[hi]):
			hi = k
		if int(a[k]) < int(a[lo]):
			lo = k
	return [hi, lo]


## A área está com ele? (só vale com alguém contratado)
static func on(w: GameWorld, area: String) -> bool:
	if who(w).is_empty():
		return false
	return bool((w.assist.get("areas", {}) as Dictionary).get(area, false))


static func count_on(w: GameWorld) -> int:
	var n := 0
	for a: Array in AREAS:
		if on(w, String(a[0])):
			n += 1
	return n


## Liga ou desliga uma área. Ligada, ele já resolve o que estiver pendente nela.
static func set_area(w: GameWorld, area: String, v: bool) -> void:
	var a: Dictionary = w.assist.get("areas", {})
	a[area] = v
	w.assist["areas"] = a
	if v:
		run(w, area)


static func set_all(w: GameWorld, v: bool) -> void:
	var a: Dictionary = w.assist.get("areas", {})
	for it: Array in AREAS:
		a[String(it[0])] = v
	w.assist["areas"] = a
	if v:
		run(w)


## Chegou à academia.
static func hired(w: GameWorld) -> void:
	log_line(w, "Primeira semana na academia.", 0, "")


# --- Diário --------------------------------------------------------------------------------

static func log_line(w: GameWorld, text: String, k: int = 1, area: String = "") -> Dictionary:
	var lg: Array = w.assist.get("log", [])
	var n := int(w.assist.get("n", 0)) + 1
	w.assist["n"] = n
	var e := {"wk": w.week, "a": area, "t": text, "k": k, "n": n}
	lg.append(e)
	if lg.size() > LOG_MAX:
		lg = lg.slice(lg.size() - LOG_MAX)
	w.assist["log"] = lg
	return e


## As anotações mais novas primeiro.
static func recent(w: GameWorld, n: int) -> Array:
	var lg: Array = (w.assist.get("log", []) as Array).duplicate()
	lg.reverse()
	return lg.slice(0, n)


## O que ele fez a partir da semana `wk`.
static func since(w: GameWorld, wk: int) -> Array:
	return (w.assist.get("log", []) as Array).filter(func(e: Dictionary) -> bool: return int(e["wk"]) >= wk)


# --- Acerto e erro -------------------------------------------------------------------------

## Chance de errar uma decisão da área: 45% com o atributo em 10, uns 5% com ele em 90.
static func err_p(w: GameWorld, area: String) -> float:
	return clampf((100.0 - attr(w, area_attr(area))) / 100.0 * 0.5, 0.03, 0.45)


static func _rng(w: GameWorld, salt: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, salt, int(who(w).get("id", 0))])
	return r


## Ele errou esta? (o sorteio é fixo por semana e por decisão: rever não muda nada)
static func _slip(w: GameWorld, area: String, salt: Variant) -> bool:
	return _rng(w, [area, salt]).randf() < err_p(w, area)


## Erro fixo do olho dele para um lutador, de -1 a 1 (erra sempre para o mesmo lado).
static func _eye(w: GameWorld, f: Fighter) -> float:
	return float(absi(hash([f.id, int(who(w).get("id", 0)), "olho"])) % 2001) / 1000.0 - 1.0


# --- A semana ------------------------------------------------------------------------------

## Toca as áreas delegadas (ou só `only`). Chamado no começo de cada semana e quando o jogador
## liga uma área.
static func run(w: GameWorld, only: String = "") -> void:
	if who(w).is_empty():
		return
	var now := only != ""
	for a: Array in AREAS:
		var k := String(a[0])
		if (only != "" and only != k) or not on(w, k):
			continue
		match k:
			"propostas":
				_offers(w)
				_challenges(w)
			"contratos":
				_contracts(w)
			"contratacoes":
				_signings(w, now)
			"camp":
				_camp(w)
			"imprensa":
				_press(w)
			"conversas":
				_talks(w)
			"academia":
				_gym(w, now)
			"negocios":
				_business(w, now)


# --- Propostas -----------------------------------------------------------------------------

## Um pouco a mais na bolsa para quem sabe negociar (até uns 9%).
static func _haggle(w: GameWorld) -> float:
	return 1.0 + maxf(0.0, attr(w, "negocio") - 55.0) / 450.0


static func _offer_rank(o: Dictionary) -> float:
	var belt := bool(o.get("title", false)) or bool(o.get("interim", false))
	return (1000000.0 if belt else 0.0) + float(o.get("show", 0.0)) + float(o.get("win", 0.0))


## Luta boa para ele? Cinturão sempre; senão, adversário no máximo um pouco acima, ou o lutador
## parado há tempo demais.
static func good_offer(w: GameWorld, o: Dictionary) -> bool:
	return bool(offer_verdict(w, o)["ok"])


## A leitura da proposta, com o motivo (vai para o diário e para as recomendações):
## cinturão sempre; lesão, camp curto contra alguém acima, promessa ainda verde e quem vem de
## derrotas seguidas recusam; chance de subir no ranking, rivalidade quente e adversário do mesmo
## nível aceitam; parado há quatro meses aceita quase tudo. {ok, why}
static func offer_verdict(w: GameWorld, o: Dictionary) -> Dictionary:
	var me := w.fighter(int(o["fighter"]))
	var opp := w.fighter(int(o["opp"]))
	var ev := w.event(int(o.get("event", -1)))
	if me == null or opp == null:
		return {"ok": false, "why": "a proposta não vale mais"}
	if bool(o.get("title", false)) or bool(o.get("interim", false)):
		return {"ok": true, "why": "é disputa de cinturão"}
	var gap := opp.level() - me.level()
	var idle := w.week - me.last_fight_week
	var weeks := (ev.week - w.week) if ev != null else 8
	if not me.injury.is_empty():
		return {"ok": false, "why": "%s ainda se recupera de lesão" % me.short_name()}
	if weeks < 3 and gap > 0:
		return {"ok": false, "why": "luta daqui a %s, sem camp, contra alguém acima" % Fmt.plural(maxi(weeks, 1), "semana", "semanas")}
	if w.age_of(me) <= 24 and me.fights() < 8 and gap > 1:
		return {"ok": false, "why": "promessa de %d anos ainda não deve pegar adversário acima" % w.age_of(me)}
	if me.streak <= -2 and gap > 0:
		return {"ok": false, "why": "vem de %s seguidas e precisa de uma luta para se reerguer" % Fmt.plural(-me.streak, "derrota", "derrotas")}
	var rm := w.rank_of(me)
	var ro := w.rank_of(opp)
	if ro > 0 and (rm < 0 or ro < rm) and gap <= 5:
		return {"ok": true, "why": "vencer o %dº do ranking faz %s subir" % [ro, me.short_name()]}
	if Rivalry.heat(w, me, opp) >= 40.0 and gap <= 6:
		return {"ok": true, "why": "a rivalidade vende a luta e aumenta a bolsa"}
	if gap <= 3:
		return {"ok": true, "why": "adversário do nível dele"}
	if idle >= 16:
		return {"ok": true, "why": "%s está parado há %s e precisa lutar" % [me.short_name(), Fmt.plural(idle, "semana", "semanas")]}
	return {"ok": false, "why": "adversário acima demais"}


static func _offers(w: GameWorld) -> void:
	var lst: Array = w.offers.duplicate()
	lst.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _offer_rank(x) > _offer_rank(y))
	for o: Dictionary in lst:
		if not w.offers.has(o):
			continue
		var me := w.fighter(int(o["fighter"]))
		var opp := w.fighter(int(o["opp"]))
		var ev := w.event(int(o["event"]))
		if me == null or opp == null or ev == null:
			continue
		var belt := bool(o.get("title", false)) or bool(o.get("interim", false))
		var verdict := offer_verdict(w, o)
		var good := bool(verdict["ok"])
		var slip := not belt and _slip(w, "propostas", int(o["id"]))
		var left := int(o["expires"]) - w.week
		if good != slip:
			var k := _haggle(w)
			if k > 1.0:
				o["show"] = snappedf(float(o["show"]) * k, 100.0)
				o["win"] = snappedf(float(o["win"]) * k, 100.0)
			if Matchmaker.accept_offer(w, o) != "":
				continue
			var why := String(verdict["why"])
			if slip:
				log_line(w, "Fechou %s vs %s na %s, contra alguém bem acima." % [me.short_name(), opp.short_name(), ev.name], -1, "propostas")
			elif k >= 1.02:
				log_line(w, "Fechou %s vs %s na %s, com %d%% a mais na bolsa: %s." % [me.short_name(), opp.short_name(), ev.name, int(round((k - 1.0) * 100.0)), why], 1, "propostas")
			else:
				log_line(w, "Fechou %s vs %s na %s: %s." % [me.short_name(), opp.short_name(), ev.name, why], 1, "propostas")
		elif left <= 0:
			w.offers.erase(o)
			if slip:
				log_line(w, "Deixou passar a proposta de %s vs %s." % [me.short_name(), opp.short_name()], -1, "propostas")
			else:
				log_line(w, "Recusou %s vs %s: %s." % [me.short_name(), opp.short_name(), String(verdict["why"])], 1, "propostas")


## Lutador parado há três meses, sem proposta: ele desafia alguém pelo ranking.
static func _challenges(w: GameWorld) -> void:
	var ch: Dictionary = w.assist.get("ch", {})
	for f: Fighter in w.user_fighters():
		if not f.is_pro() or f.bout_id >= 0 or not f.available() or w.week - f.last_fight_week < 12:
			continue
		if w.week - int(ch.get(str(f.id), -99)) < 4:
			continue
		if w.offers.any(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id):
			continue
		if not Matchmaker.ready_to_book(w, f, 4):
			continue
		var slip := _slip(w, "desafio", f.id)
		var ask := 1 if attr(w, "negocio") >= 75.0 else 0
		if slip:
			ask = 2
		var best: Fighter = null
		var best_v := -99.0
		for o: Fighter in w.in_division(f.division):
			if w.is_user_fighter(o) or o.retired or Matchmaker.challenge_block_reason(w, f, o) != "":
				continue
			var p := Matchmaker.challenge_chance(w, f, o, ask)
			var rm := w.rank_of(f)
			var ro := w.rank_of(o)
			var up := ro >= 0 and (rm < 0 or ro < rm)
			var v := p * (1.25 if up else 1.0) - maxf(0.0, float(o.level() - f.level() - 3)) * 0.08
			if v > best_v:
				best_v = v
				best = o
		ch[str(f.id)] = w.week
		w.assist["ch"] = ch
		if best == null:
			continue
		var res := Matchmaker.challenge(w, f, best, ask)
		if bool(res["ok"]):
			log_line(w, "Desafio aceito: %s vs %s." % [f.short_name(), best.short_name()], 1, "propostas")
		elif slip:
			log_line(w, "Pediu bolsa alta demais e a equipe de %s recusou o desafio de %s." % [best.short_name(), f.short_name()], -1, "propostas")
		else:
			log_line(w, "A equipe de %s recusou o desafio de %s." % [best.short_name(), f.short_name()], 0, "propostas")


# --- Renovações ----------------------------------------------------------------------------

static func _contracts(w: GameWorld) -> void:
	for f: Fighter in w.user_fighters():
		if not f.contract.has("fights") or int(f.contract["fights"]) > 0:
			continue
		if _slip(w, "contratos", f.id):
			log_line(w, "Ainda não sentou com %s para renovar." % f.short_name(), -1, "contratos")
			continue
		# A comissão mais alta que ele acha que passa (quem negocia mal erra a conta).
		var r := _rng(w, ["renova", f.id])
		var sd := (100.0 - attr(w, "negocio")) / 400.0
		var cut := 0.15
		for c: float in [0.25, 0.2]:
			if Signing.renew_chance(w, f, c, 5) + r.randfn(0.0, sd) >= 0.86:
				cut = c
				break
		var res := Signing.renew(w, f, cut, 5)
		if bool(res["ok"]):
			log_line(w, "Renovou com %s: 5 lutas, %d%% de comissão." % [f.short_name(), int(round(cut * 100.0))], 1, "contratos")
		else:
			log_line(w, "%s não renovou e saiu da equipe." % f.display_name(), -1, "contratos")


# --- Contratações --------------------------------------------------------------------------

## Quantos lutadores a casa comporta: cresce com a estrutura e com o nome.
static func roster_target(w: GameWorld) -> int:
	var t := w.user_team()
	return clampi(4 + Facilities.total(t) / 5 + int(t.reputation / 30.0), 4, 8)


## Quanto ele acha que o lutador vale (o nível, um pouco do teto que a casa enxerga e o erro do
## olho dele).
static func value_seen(w: GameWorld, f: Fighter) -> float:
	var lv := float(f.level())
	var est := Scouting.estimate(w, f)
	var top := lv + 4.0 if bool(est.get("none", false)) else float(est["mid"])
	var young := clampf((30.0 - float(w.age_of(f))) / 10.0, 0.0, 1.0)
	return lv + maxf(0.0, top - lv) * 0.35 * young + _eye(w, f) * (100.0 - attr(w, "olho")) * 0.16


static func _signings(w: GameWorld, now: bool) -> void:
	var mine := w.user_fighters()
	# Todo mês (e na hora, com o elenco vazio), até completar o elenco que a casa comporta.
	if not now and w.week % 4 != 1 and not mine.is_empty():
		return
	var t := w.user_team()
	var want := roster_target(w) - mine.size()
	if want <= 0 or t.balance < 20000.0:
		return
	var y := w.year()
	var m := w.month()
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.team_id < 0 and not f.retired and f.stage(y, m) != "veterano" and Signing.block_reason(w, f) == "")
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var scored: Array = []
	for f: Fighter in free.slice(0, 160):
		var fee := 0.0 if f.is_pro() else 0.5
		var p := Signing.chance(w, f, 0.2, 5, 0.0, fee)
		if p < 0.3:
			continue
		scored.append([value_seen(w, f) * (0.6 + p * 0.4), f, fee])
	if scored.is_empty():
		return
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var tries := mini(want, 3 if mine.is_empty() else 1) * 2
	var got := 0
	for i in mini(tries, scored.size()):
		if got >= mini(want, 3):
			break
		var pick: Array = scored[i]
		var slip := _slip(w, "contratacoes", [w.week, i])
		if slip:
			pick = scored[_rng(w, ["contrata", i]).randi_range(0, mini(scored.size() - 1, 14))]
		var f: Fighter = pick[1]
		if f.team_id >= 0 or Signing.block_reason(w, f) != "":
			continue
		var res := Signing.offer(w, f, 0.2, 5, 0.0, float(pick[2]))
		if bool(res["ok"]):
			got += 1
			var worse := slip and float(pick[0]) < float((scored[i] as Array)[0]) * 0.85
			log_line(w, "Contratou %s, %d anos, %s." % [f.display_name(), w.age_of(f), Matchmaker.division_short(f.division)], 0 if worse else 1, "contratacoes")
			if worse:
				log_line(w, "Tinha nome melhor no mercado.", -1, "contratacoes")
		else:
			log_line(w, "%s recusou a proposta de contrato." % f.display_name(), 0, "contratacoes")


# --- Treino e camp -------------------------------------------------------------------------

## O foco do camp que ele escolheria olhando o lutador, o adversário e a balança.
static func camp_focus(w: GameWorld, f: Fighter, b: Bout) -> String:
	var opp := w.fighter(b.other(f.id))
	var limit := float(DataDB.division(b.division).get("limit_kg", 70.0))
	var cut := maxf(0.0, (f.natural_kg - limit) / f.natural_kg)
	if cut >= 0.12 or (cut >= 0.09 and Persona.has(f, "preguicoso")):
		return "peso"
	if b.rounds >= 5 and f.a("cardio") < 66.0:
		return "folego"
	if opp != null and opp.level() >= f.level() - 2:
		return "plano"
	return "forte"


## O camp que ele montou, por foco: [em casa, fora de casa].
const CAMP_LINES := {
	"plano": ["Camp de %s: estudar o adversário, em casa.", "Camp de %s: estudar o adversário, fora de casa."],
	"forte": ["Camp de %s: afiar o ponto forte, em casa.", "Camp de %s: afiar o ponto forte, fora de casa."],
	"folego": ["Camp de %s: fôlego, em casa.", "Camp de %s: fôlego, fora de casa."],
	"peso": ["Camp de %s: corte de peso, em casa.", "Camp de %s: corte de peso, fora de casa."],
}


static func _camp(w: GameWorld) -> void:
	var t := w.user_team()
	for f: Fighter in w.user_fighters():
		var b := Camp.bout_of(w, f)
		if b == null or not Camp.in_window(w, f):
			# Fora do camp: ritmo de sempre, leve quando o corpo pede.
			f.training["intensity"] = 0 if f.condition < 65.0 or not f.injury.is_empty() else 1
			continue
		var c := Camp.ensure(w, f)
		var left := Camp.weeks_left(w, f)
		if not c.has("asst"):
			c["asst"] = true
			var slip := _slip(w, "camp", b.id)
			var focus := camp_focus(w, f, b)
			if slip:
				var others: Array = Camp.FOCUS_ORDER.filter(func(k: String) -> bool: return k != focus)
				focus = others[_rng(w, ["foco", b.id]).randi_range(0, others.size() - 1)]
			c["focus"] = focus
			# Fora de casa quando os técnicos da academia são fracos; sparring quando o caixa deixa.
			var weeks := maxi(1, left)
			var away := Morale.gym_quality(w, t) < Camp.AWAY_QUALITY - 12.0 and t.balance > Camp.away_cost(w, f) * weeks * 4.0
			c["place"] = Camp.suggest_place(f, w.fighter(b.other(f.id)), focus) if away else "casa"
			c["spar"] = t.balance > (Camp.weekly_cost(w, f) + Camp.spar_cost(w, f)) * weeks * 4.0
			# Errar a mão no fim do camp (chegar cansado na luta) é o outro erro comum.
			c["taper_slip"] = _slip(w, "camp", [b.id, "fim"])
			log_line(w, String(CAMP_LINES[focus][1 if away else 0]) % f.short_name(), 0 if slip else 1, "camp")
			if slip:
				log_line(w, "O foco do camp de %s não era o melhor para essa luta." % f.short_name(), -1, "camp")
		var want := 2 if left >= 4 and f.condition >= 75.0 else (1 if left >= 2 else 0)
		if left <= 1 and bool(c.get("taper_slip", false)):
			want = 2
			if not c.has("taper_said"):
				c["taper_said"] = true
				log_line(w, "Não aliviou o treino de %s na semana da luta." % f.short_name(), -1, "camp")
		if not f.injury.is_empty():
			want = 0
		f.training["intensity"] = want


# --- Córner --------------------------------------------------------------------------------

## A luta da casa com ele no córner: o plano é o da comissão técnica; quando ele erra, o plano
## sai torto (dois pontos mudados sem motivo).
static func fight(w: GameWorld, b: Bout) -> void:
	var side := 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if side == 0 else b.b)
	var opp := w.fighter(b.b if side == 0 else b.a)
	var e := Career.engine_for(w, b, false)
	var plan := FightPlan.suggest(me, opp)
	var slip := _slip(w, "lutas", b.id)
	if slip:
		var r := _rng(w, ["plano", b.id])
		for _i in 2:
			var fld: Array = FightPlan.FIELDS[r.randi_range(0, FightPlan.FIELDS.size() - 1)]
			plan[String(fld[0])] = r.randi_range(0, (fld[2] as Array).size() - 1)
	e.set_plan(side, plan)
	var res := e.run_all()
	Career.resolve(w, b, res, e)
	if slip:
		log_line(w, "O plano de luta de %s não encaixou." % me.short_name(), -1, "lutas")
	var wid := int(b.result.get("winner_id", -1))
	var how := String(b.result.get("method", "DEC"))
	if wid < 0:
		log_line(w, ("A luta de %s com %s acabou sem resultado." if how == "SR" else "%s empatou com %s.") % [me.short_name(), opp.short_name()], 0, "lutas")["r"] = true
	elif wid == me.id:
		var t := "%s venceu %s na decisão."
		if how in ["KO", "TKO"]:
			t = "%s venceu %s por nocaute."
		elif how == "FIN":
			t = "%s venceu %s por finalização."
		log_line(w, t % [me.short_name(), opp.short_name()], 1, "lutas")["r"] = true
	else:
		var t2 := "%s perdeu para %s na decisão."
		if how in ["KO", "TKO"]:
			t2 = "%s perdeu para %s por nocaute."
		elif how == "FIN":
			t2 = "%s perdeu para %s por finalização."
		log_line(w, t2 % [me.short_name(), opp.short_name()], -1, "lutas")["r"] = true


# --- Coletiva e entrevista -----------------------------------------------------------------

## A resposta da coletiva que ele daria: o falastrão provoca, o favorito promete, o resto respeita.
static func presser_key(w: GameWorld, b: Bout) -> String:
	var me := Press.mine(w, b)
	var opp := w.fighter(b.other(me.id))
	if Persona.hothead(me):
		return "provocar"
	if opp != null and me.level() - opp.level() >= 4 and not Persona.has(me, "nervoso"):
		return "prometer"
	return "respeito"


## A fala da entrevista: pedir o cinturão ou chamar alguém depois de vencer; reconhecer a
## derrota (ou pedir revanche quando foi apertado e a rivalidade ferve).
static func talk_key(w: GameWorld, b: Bout, opts: Array) -> Dictionary:
	var keys: Array = opts.map(func(o: Dictionary) -> String: return String(o["key"]))
	for k: String in ["cinturao", "chamar"]:
		if keys.has(k):
			return opts[keys.find(k)]
	if keys.has("revanche"):
		var me := Press.mine(w, b)
		var opp := w.fighter(b.other(me.id))
		var wid := int(b.result.get("winner_id", -1))
		if wid < 0 or (String(b.result.get("method", "")) == "DEC" and Rivalry.heat(w, me, opp) >= 20.0):
			return opts[keys.find("revanche")]
	for k: String in ["aceitar", "equipe"]:
		if keys.has(k):
			return opts[keys.find(k)]
	return opts[0]


static func _press(w: GameWorld) -> void:
	for b: Bout in Career.pending_user_bouts(w):
		if not Press.presser_open(w, b):
			continue
		var key := presser_key(w, b)
		var slip := _slip(w, "imprensa", b.id)
		if slip:
			key = ["respeito", "provocar", "prometer"][_rng(w, ["coletiva", b.id]).randi_range(0, 2)]
		var res := Press.presser_pick(w, b, key)
		if String(res["text"]) != "":
			log_line(w, String(res["text"]), 0 if slip and key != presser_key(w, b) else 1, "imprensa")
	# A entrevista das lutas da semana que passou (e desta, se já foram).
	for wk: int in [w.week - 1, w.week]:
		for ev: FightEvent in Calendar.events_in_week(w, wk):
			for bid: int in ev.bouts:
				var b := w.bout(bid)
				if b == null or b.status != "feita" or Press.mine(w, b) == null or Press.talk_done(b):
					continue
				var opts := Press.talk_options(w, b)
				if opts.is_empty():
					continue
				var o := talk_key(w, b, opts)
				var slip := _slip(w, "imprensa", [b.id, "entrevista"])
				if slip:
					o = opts[_rng(w, ["entrevista", b.id]).randi_range(0, opts.size() - 1)]
				var res := Press.talk_pick(w, b, o)
				if String(res["text"]) != "":
					log_line(w, String(res["text"]), 0 if slip and String(o["key"]) != String(talk_key(w, b, opts)["key"]) else 1, "imprensa")


# --- Conversas -----------------------------------------------------------------------------

## A conversa que ele puxaria com um lutador de cabeça baixa.
static func talk_choice(w: GameWorld, f: Fighter, opts: Array) -> String:
	var keys: Array = opts.map(func(o: Dictionary) -> String: return String(o["key"]))
	var last := ""
	if not f.history.is_empty() and w.week - f.last_fight_week <= 8:
		last = String((f.history.back() as Dictionary).get("res", ""))
	if last == "V" and not Persona.has(f, "preguicoso"):
		return "elogiar"
	if (Persona.has(f, "disciplinado") or Persona.has(f, "guerreiro")) and f.streak < 3:
		return "cobrar"
	if keys.has("folga") and not Persona.has(f, "disciplinado"):
		return "folga"
	if last == "D" and not Persona.has(f, "humilde"):
		return "cobrar" if keys.has("cobrar") and not Persona.has(f, "nervoso") else String(keys[0])
	return "elogiar"


static func _talks(w: GameWorld) -> void:
	for f: Fighter in w.user_fighters():
		if Morale.tone(f) >= 0 or Morale.talk_wait(w, f) > 0:
			continue
		var opts := Morale.talk_options(w, f)
		var key := talk_choice(w, f, opts)
		if _slip(w, "conversas", f.id):
			key = String((opts[_rng(w, ["conversa", f.id]).randi_range(0, opts.size() - 1)] as Dictionary)["key"])
		var res := Morale.talk(w, f, key)
		if String(res["text"]) != "":
			log_line(w, String(res["text"]), 1 if int(res["delta"]) > 0 else (-1 if int(res["delta"]) < 0 else 0), "conversas")


# --- Staff e obras -------------------------------------------------------------------------

## Quanto o caixa aguenta gastar a mais por semana: o saldo da semana mais o que sobra acima de
## uma reserva, espalhado por dois anos.
const CUSHION := 40000.0

static func spare(w: GameWorld) -> float:
	return Career.weekly_net(w) + maxf(0.0, w.user_team().balance - CUSHION) / 104.0


## O que um técnico novo traz de volta em mensalidade (vagas novas no tatame que a procura enche).
static func seats_gain(w: GameWorld, cand: Dictionary) -> float:
	var cap := Career.student_capacity(w)
	var dem := Career.student_demand(w)
	var add := int(round(25.0 + float(cand.get("quality", 50.0)) * 0.4))
	var seats := mini(dem, cap + add) - mini(dem, cap)
	return float(seats) * (Career.FEE * Facilities.fee_k(w.user_team()) - Career.PER_STUDENT)


## O que a casa perde em mensalidade se esse técnico sair.
static func seats_lost(w: GameWorld, s: Dictionary) -> float:
	var cap := Career.student_capacity(w)
	var dem := Career.student_demand(w)
	var add := int(round(25.0 + float(s.get("quality", 50.0)) * 0.4))
	var seats := mini(dem, cap) - mini(dem, cap - add)
	return float(seats) * (Career.FEE * Facilities.fee_k(w.user_team()) - Career.PER_STUDENT)


static func _gym(w: GameWorld, now: bool) -> void:
	if not now and w.week % 4 != 2:
		return
	var t := w.user_team()
	var net := Career.weekly_net(w)
	var slip := _slip(w, "academia", w.week)
	# Caixa apertado (menos de meio ano de fôlego): corta quem custa mais do que traz de alunos,
	# nunca ele mesmo. Quem se paga fica.
	if t.balance < 15000.0 or (net < 0.0 and t.balance < -net * 26.0):
		var out: Dictionary = {}
		var save := 0.0
		for s: Dictionary in t.staff:
			if String(s["role"]) == "assistente":
				continue
			var v := float(s["wage"]) - seats_lost(w, s)
			if v > save:
				save = v
				out = s
		if not out.is_empty():
			StaffMarket.fire(w, int(out["id"]))
			log_line(w, "Dispensou %s para segurar o caixa." % String(out["name"]), 0, "academia")
			return
	# Falta alguém na comissão técnica: o melhor que o caixa aguenta, contando o que ele traz de
	# alunos (errando, paga caro por um fraco ou estoura a conta).
	var room := spare(w)
	for role: String in HIRE_ORDER:
		if not t.staff_of(role).is_empty():
			continue
		var cands: Array = w.staff_market.filter(func(c: Dictionary) -> bool:
			return String(c["role"]) == role and float(c["wage"]) - seats_gain(w, c) <= maxf(room, 0.0) * (1.6 if slip else 1.0) and float(c["wage"]) * 4.0 <= t.balance)
		if cands.is_empty():
			continue
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["quality"]) > float(b["quality"]))
		var c: Dictionary = cands.back() if slip and cands.size() > 1 else cands.front()
		var nm := String(c["name"])
		if StaffMarket.hire(w, c) == "":
			log_line(w, String(HIRE_LINES[role]) % nm, 0 if slip and cands.size() > 1 else 1, "academia")
			if slip and cands.size() > 1:
				log_line(w, "Tinha nome melhor no mercado para a vaga.", -1, "academia")
			return
	# Obra: a parte mais barata, quando sobra caixa (errando, com o caixa apertado).
	if not t.works.is_empty():
		return
	var best := ""
	for k: String in Facilities.KEYS:
		var lv := Facilities.level(t, k)
		if lv < Facilities.MAX and (best == "" or Facilities.cost(k, lv + 1) < Facilities.cost(best, Facilities.level(t, best) + 1)):
			best = k
	if best == "":
		return
	var to := Facilities.level(t, best) + 1
	var cost := Facilities.cost(best, to)
	var up := Facilities.upkeep_of(best, to) - Facilities.upkeep_of(best, to - 1)
	if t.balance - cost > (CUSHION * 0.5 if slip else CUSHION * 1.5) and net - up > -(t.balance - cost) / 104.0:
		if Facilities.start(w, best) == "":
			if slip:
				log_line(w, "Começou a obra com o caixa apertado: %s." % Facilities.level_name(best, to).to_lower(), -1, "academia")
			else:
				log_line(w, "Começou a obra: %s." % Facilities.level_name(best, to).to_lower(), 1, "academia")


# --- Negócios da academia ------------------------------------------------------------------

## Patrocínio, preço da mensalidade, turmas, loja e seminários (ver Business). Quem é bom de
## gestão escolhe a marca que paga mais e só abre o que se paga; errando, fecha a pior marca ou
## abre turma que dá prejuízo.
static func _business(w: GameWorld, now: bool) -> void:
	var t := w.user_team()
	# Marca: a proposta que mais paga no contrato inteiro.
	var bo := Business.offers(w)
	if not bo.is_empty():
		var val := func(o: Dictionary) -> float: return (float(o["wk"]) + float(o.get("bonus", 0.0)) * 0.35) * float(o["weeks"])
		var lst: Array = bo.duplicate()
		lst.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return val.call(a) > val.call(b))
		var slip := lst.size() > 1 and _slip(w, "negocios", ["marca", int(lst[0]["id"])])
		var o: Dictionary = lst.back() if slip else lst.front()
		Business.accept_offer(w, o)
		log_line(w, "Fechou patrocínio com a %s: %s por semana." % [String(o["name"]), Fmt.money(float(o["wk"]))], 0 if slip else 1, "negocios")
		if slip:
			log_line(w, "Tinha marca pagando mais.", -1, "negocios")
	if not now and w.week % 4 != 3:
		_seminars(w)
		return
	# Preço: premium com a casa cheia, popular com o tatame vazio.
	var dem := Career.student_demand(w)
	var cap := Career.student_capacity(w)
	var want := "normal"
	var pv: Dictionary = {}
	for p: String in Business.PRICE_ORDER:
		pv[p] = float(Business.preview(w, p)[1])
	for p: String in Business.PRICE_ORDER:
		if float(pv[p]) > float(pv[want]) * 1.03:
			want = p
	# Errando, lê mal a procura e põe o preço que menos rende.
	var worst := "normal"
	for p: String in Business.PRICE_ORDER:
		if float(pv[p]) < float(pv[worst]):
			worst = p
	var pslip := worst != want and float(pv[want]) - float(pv[worst]) > 150.0 and _slip(w, "negocios", ["preço", w.week / 4])
	if pslip:
		want = worst
	if want != Business.price(w) and dem > 0 and cap > 0:
		Business.set_price(w, want)
		log_line(w, String(PRICE_LINES[want]), 0 if pslip else 1, "negocios")
		if pslip:
			log_line(w, "Leu mal a procura: o outro preço rendia mais.", -1, "negocios")
	# Turmas que se pagam (errando, abre a que não se paga).
	for k: String in Business.CLASS_ORDER:
		if Business.class_open(w, k):
			if Business.class_net(w, k) < -150.0:
				Business.close_class(w, k)
				log_line(w, String(CLASS_CLOSE[k]), 0, "negocios")
			continue
		var setup := float(Business.CLASSES[k]["setup"])
		var slip2 := _slip(w, "negocios", ["turma", k])
		var gain := Business.class_net(w, k, true)
		if (gain > 60.0 or slip2) and t.balance > setup * 4.0 + CUSHION * 0.5:
			if Business.open_class(w, k) == "":
				log_line(w, String(CLASS_LINES[k]), -1 if gain <= 0.0 else 1, "negocios")
				return
	# Loja quando o caixa sobra.
	var sc := Business.store_next_cost(w)
	if sc > 0.0 and t.balance > sc * 3.0 + CUSHION and Business.store_income(w, Business.store_level(w) + 1) - Business.store_income(w) > sc / 80.0:
		if Business.upgrade_store(w) == "":
			log_line(w, String(STORE_LINES[Business.store_level(w)]), 1, "negocios")
	_seminars(w)


const PRICE_LINES := {"popular": "Baixou a mensalidade para o preço popular.", "normal": "Pôs a mensalidade no preço normal.", "premium": "Subiu a mensalidade para o preço premium."}
const CLASS_LINES := {"kids": "Abriu a turma infantil.", "fem": "Abriu a turma feminina.", "fit": "Abriu a turma de condicionamento."}
const CLASS_CLOSE := {"kids": "Fechou a turma infantil: dava prejuízo.", "fem": "Fechou a turma feminina: dava prejuízo.", "fit": "Fechou a turma de condicionamento: dava prejuízo."}
const STORE_LINES := {1: "Abriu uma lojinha no balcão.", 2: "Abriu a loja online."}


## Seminário com quem pode dar e não tem luta perto.
static func _seminars(w: GameWorld) -> void:
	for f: Fighter in w.user_fighters():
		if Business.seminar_block(w, f) != "":
			continue
		var res := Business.seminar(w, f)
		if float(res["fee"]) > 0.0:
			log_line(w, "Seminário de %s: %s para a academia." % [f.short_name(), Fmt.money(float(res["fee"]))], 1, "negocios")


# --- Recomendações -------------------------------------------------------------------------

## O que ele recomenda nas áreas que o jogador não delegou, da mais urgente para a menos:
## propostas na mesa (aceitar ou recusar, com o motivo), renovação, lutador parado, moral baixa,
## o caixa e vaga no elenco. [{t, act, arg}] (act: "offer", "fighter", "market", "gym" ou "").
static func advice(w: GameWorld, n: int = 4) -> Array:
	var out: Array = []
	if who(w).is_empty():
		return out
	var t := w.user_team()
	if not on(w, "propostas"):
		var offs: Array = w.offers.duplicate()
		offs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["expires"]) < int(y["expires"]))
		for o: Dictionary in offs.slice(0, 2):
			var me := w.fighter(int(o["fighter"]))
			var opp := w.fighter(int(o["opp"]))
			if me == null or opp == null:
				continue
			var v := offer_verdict(w, o)
			out.append({"t": ("Aceite %s vs %s: %s." if bool(v["ok"]) else "Recuse %s vs %s: %s.") % [me.short_name(), opp.short_name(), String(v["why"])],
				"act": "offer", "arg": {"id": int(o["id"])}})
	if not on(w, "contratos"):
		for f: Fighter in w.user_fighters():
			if f.contract.has("fights") and int(f.contract["fights"]) <= 0:
				out.append({"t": "Renove com %s: o contrato acabou e outras equipes já ligaram." % f.short_name(), "act": "fighter", "arg": {"id": f.id}})
	if not on(w, "propostas"):
		for f: Fighter in w.user_fighters():
			var idle := w.week - f.last_fight_week
			if f.is_pro() and f.bout_id < 0 and f.available() and idle >= 12 and idle < 500 \
					and not w.offers.any(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id):
				out.append({"t": "%s está parado há %s: desafie alguém do ranking." % [f.short_name(), Fmt.plural(idle, "semana", "semanas")], "act": "fighter", "arg": {"id": f.id}})
	if not on(w, "conversas"):
		for f: Fighter in w.user_fighters():
			if f.morale < 40.0:
				out.append({"t": "Converse com %s: anda %s." % [f.short_name(), Morale.label(f).to_lower()], "act": "fighter", "arg": {"id": f.id}})
	if not on(w, "negocios") and t != null:
		var net := Career.weekly_net(w)
		if net < 0.0 and t.balance > 0.0 and t.balance / -net < 16.0:
			out.append({"t": "O caixa aguenta %s no ritmo atual: feche lutas ou corte custos." % Fmt.plural(int(t.balance / -net), "semana", "semanas"), "act": "gym", "arg": {}})
	if not on(w, "contratacoes") and w.user_fighters().size() < roster_target(w):
		var free: Array = Combate.prospects(w, 30).filter(func(f: Fighter) -> bool: return f.team_id < 0)
		if not free.is_empty():
			var f: Fighter = free[0]
			out.append({"t": "Cabe mais gente na equipe. A promessa sem contrato que eu olharia: %s, %d anos, %s." % [f.display_name(), w.age_of(f), Matchmaker.division_name(f.division)],
				"act": "fighter", "arg": {"id": f.id}})
	return out.slice(0, n)
