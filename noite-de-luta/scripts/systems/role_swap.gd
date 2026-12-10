class_name RoleSwap
extends RefCounted
## Troca de papel no fim de jogo: depois de alguns anos de sucesso, o empresário recebe o convite
## para presidir a organização de topo (o UFC, ou a liga inventada com a opção desligada) no mesmo
## mundo. Leva a história da carreira (temporadas, conquistas, Hall da Fama, o histórico de cada
## luta) e passa a seguir os lutadores que formou; a academia fica com a equipe técnica e anda
## sozinha, como as outras. Liga os dois papéis, que antes eram jogos separados.
##
## Estado em `GameWorld.swap`: {y (ano do último convite), until (semana em que ele vence), no
## (convites recusados), from {t, n, w, y} (a academia de onde veio, depois de aceitar)}.

## Temporadas fechadas, reputação da academia e cinturões do UFC conquistados por ela.
const MIN_YEARS := 4
const MIN_REP := 75.0
const MIN_BELTS := 1
## Semanas para responder ao convite.
const WINDOW := 8
## Recusou três vezes: o convite não volta.
const MAX_NO := 3
## Caixa da organização na posse (o do meio das três opções da carreira nova de presidente).
const FUNDS := 12000000.0
## Quantos ex-atletas da casa passam a ser seguidos.
const FOLLOW_MAX := 24


static func org_name() -> String:
	return Promotions.top_name()


static func org_short() -> String:
	return Promotions.top_short()


# --- Convite -----------------------------------------------------------------------------------

## Pode receber o convite: empresário fora de cenário em andamento, anos de casa, academia
## respeitada e pelo menos um cinturão do UFC conquistado. Não sorteia nada (roda na virada do ano).
static func eligible(w: GameWorld) -> bool:
	var t := w.user_team()
	if t == null or w.is_president() or w.swap.has("from"):
		return false
	if Scenarios.active(w) and Scenarios.state(w) == "":
		return false
	if int(w.swap.get("no", 0)) >= MAX_NO:
		return false
	return missing(w).is_empty()


## O que ainda falta para o convite: [[texto, feito, valor, alvo], ...] só com o que não foi feito.
static func missing(w: GameWorld) -> Array:
	return steps(w).filter(func(s: Array) -> bool: return not bool(s[1]))


## Os três passos até o convite: [texto, feito, valor, alvo].
static func steps(w: GameWorld) -> Array:
	var t := w.user_team()
	var years := int(Season.life(w, "years"))
	var rep := int(floor(t.reputation)) if t != null else 0
	var belts := int(Season.life(w, "belts"))
	return [
		["%s fechadas" % Fmt.plural(MIN_YEARS, "temporada", "temporadas"), years >= MIN_YEARS, years, MIN_YEARS],
		["Reputação da academia em %d" % int(MIN_REP), rep >= int(MIN_REP), rep, int(MIN_REP)],
		["Um cinturão do %s conquistado pela academia" % org_short(), belts >= MIN_BELTS, belts, MIN_BELTS],
	]


## Convite na mesa (ainda dentro do prazo e sem resposta)?
static func open(w: GameWorld) -> bool:
	return w.swap.has("until") and not w.swap.has("from") and w.week <= int(w.swap["until"]) and not w.is_president()


static func deadline(w: GameWorld) -> int:
	return int(w.swap.get("until", w.week))


## Na virada do ano (depois de Season.year_end): um convite por ano enquanto der.
static func year_end(w: GameWorld, year: int) -> void:
	if not eligible(w) or open(w) or int(w.swap.get("y", -1)) >= year:
		return
	invite(w, year)


static func invite(w: GameWorld, year: int) -> void:
	w.swap["y"] = year
	w.swap["until"] = w.week + WINDOW
	w.add_news("organizacao", "Os donos do %s querem você na presidência da organização. O convite vale até %s." % [org_short(), GameWorld.week_text(deadline(w))], [], true)


static func decline(w: GameWorld) -> void:
	w.swap["no"] = int(w.swap.get("no", 0)) + 1
	w.swap.erase("until")
	var last := int(w.swap["no"]) >= MAX_NO
	w.add_news("organizacao", "Você recusou a presidência do %s e segue na %s.%s" % [org_short(), w.user_team().name,
		" Os donos não devem insistir de novo." if last else " Os donos prometem voltar a falar no ano que vem."], [], true)


# --- Posse ---------------------------------------------------------------------------------------

## Quem a academia formou e ainda luta: o elenco de hoje e os ex-atletas da casa, os melhores primeiro.
static func formed(w: GameWorld, team_id: int) -> Array:
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		if f.team_id == team_id:
			out.append(f)
			continue
		for st: Dictionary in f.past_teams:
			if int(st.get("t", -1)) == team_id:
				out.append(f)
				break
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	return out


## Aceita: a academia passa para a equipe técnica (fica com o elenco, o caixa e a estrutura) e o
## jogador assume a organização de topo do mesmo mundo, como na carreira nova de presidente, mas
## com a numeração das noites, a história e as temporadas de antes. Devolve a organização.
static func accept(w: GameWorld) -> Team:
	var old := w.user_team()
	var year := w.year()
	var head := old.staff_of("striking")
	var formed_ids: Array = formed(w, old.id).slice(0, FOLLOW_MAX).map(func(f: Fighter) -> int: return f.id)
	# A academia segue sem o jogador.
	old.is_user = false
	for f: Fighter in w.fighters.values():
		if f.team_id == old.id:
			f.plan = {}
	w.offers.clear()
	w.decisions.clear()
	w.sign_block.clear()
	# A organização: a de topo do mundo, com o nome e a sigla que o mundo já usa.
	var t := Team.new()
	t.id = w.new_id()
	t.kind = "organizacao"
	t.name = org_name()
	t.short = org_short()
	t.nation = "USA"
	t.city = "Las Vegas"
	t.arena = IdentityGen.default_arena(t.city)
	t.color1 = old.color1
	t.color2 = old.color2
	t.reputation = 55.0
	t.balance = FUNDS
	t.is_user = true
	w.teams[t.id] = t
	t.ledger.append({"week": w.week, "label": "Caixa da organização na posse", "value": FUNDS})
	w.role = "presidente"
	w.user_team_id = t.id
	w.delegate_cards = true
	# A numeração continua a do UFC (Calendar.start_num lê "_heir"): a próxima numerada é a seguinte.
	w.event_counters["_heir"] = 1
	w.event_counters["ORG_PPV"] = int(w.event_counters.get("UFC_PPV", Calendar.num_at(w, "ufc_ppv", "", w.week)))
	w.event_counters["ORG_FN"] = int(w.event_counters.get("UFC_FN", Calendar.num_at(w, "ufc_fn", "", w.week)))
	TVDeal.ensure(w)
	# A gestão anterior deixou os cards das próximas semanas fechados.
	for e: FightEvent in Org.upcoming_events(w):
		if e.week - w.week < 4:
			Org.auto_fill(w, e)
	# A temporada recomeça com as metas e o termômetro de presidente; os anos fechados ficam.
	var past: Array = w.goals.get("past", [])
	w.goals = {}
	w.support = {}
	Season.ensure(w)
	w.goals["past"] = past
	for id: int in formed_ids:
		if not w.followed.has(id):
			w.followed.append(id)
	w.swap.erase("until")
	w.swap["from"] = {"t": old.id, "n": old.name, "w": w.week, "y": year}
	var coach := String(head.get("name", ""))
	w.add_news("organizacao", "Você deixa a %s%s e assume a presidência do %s. Os lutadores que você formou seguem na sua lista; o resto do mundo é o mesmo." % [
		old.name, (" com %s" % coach) if coach != "" else "", t.short], formed_ids.slice(0, 2), true)
	Tutorial.start(w, true)
	History.post_briefing(w)
	return t


## A academia de onde o presidente veio (ou null).
static func old_team(w: GameWorld) -> Team:
	if not w.swap.has("from"):
		return null
	return w.team(int((w.swap["from"] as Dictionary).get("t", -1)))
