extends RefCounted
## As viradas da carreira: mudar de peso, sair de uma luta, ser cortado e voltar, a revanche que alguém prometeu, a última
## noite e o que vem depois dela. Aqui quem decide é o atleta; o mundo só bate na porta.
##
## Estado em `w.athlete.tn`:
## - "peso": {"de","para","wk","ate","modo"}: a troca de categoria em andamento (modo "massa" sobe devagar e forte);
## - "massa": [quilos no fim, semana em que chega];
## - "duvida": semana em que o corpo começou a cobrar; "adeus": semana em que ele anunciou a última luta;
## - "ultima": luta da despedida; "fim": {"wk","como"}: como ele parou;
## - "corte": {"wk","liga"}: saiu do elenco grande; "volta": semana em que voltou a ele;
## - "quer": [id do rival, até que semana o empresário procura a revanche];
## - "abre": página que a última conversa pediu.
## `w.athlete.legado` = quem ele já foi nesta carreira: [{"id","nome","cartel","cintas","de","ate","rumo"}].
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const ADAPT := {"sobe": 6, "massa": 12, "desce": 9}
const HARD_STOP := 47
## Motivo para sair da luta: [o que ele diz, o que custa].
const REASONS := {
	"corpo": ["O corpo não chegou", "Três semanas sem contato", 3, -1.0, -1.0],
	"peso": ["Não vou bater o peso", "Perde respeito. A imprensa não perdoa", 1, -3.0, -5.0],
	"cabeca": ["Não estou bem para lutar", "Perde público. Quem é de casa apoia", 2, -2.0, -1.0],
}
## Depois do esporte: [nome, o que é a vida dele agora].
const PATHS := {
	"tecnico": ["Técnico", "Fica no canto dos outros, na mesma academia."],
	"academia": ["Academia própria", "O nome {dele|dela} na fachada e a chave no bolso."],
	"comentarista": ["Comentarista", "Terno, fone e opinião toda semana."],
	"negocios": ["Longe das lutas", "Acorda sem despertador."],
}
const GYM_COST := 30000.0


static func state(w: GameWorld) -> Dictionary:
	if not w.athlete.has("tn"):
		w.athlete["tn"] = {}
	return w.athlete.tn


# --- Mudar de peso -------------------------------------------------------------------------------

## As categorias ao alcance, da mais leve para a mais pesada: {"div","step","cut","champ","names","enter","weeks"}.
static func classes(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for step: int in [-1, 0, 1]:
		var div := f.division if step == 0 else WeightPlan.neighbor(f, step)
		if div == "" or (Promotions.on_roster(w, f) and not Promotions.has_division(w, div)):
			continue
		var champ := w.fighter(int(w.champions.get(div, -1)))
		var names: Array = w.in_division(div).filter(func(o: Fighter) -> bool: return o.id != f.id and w.rank_of(o) >= 1 and w.rank_of(o) <= 5)
		names.sort_custom(func(a: Fighter, b: Fighter) -> bool: return w.rank_of(a) < w.rank_of(b))
		out.append({"div": div, "step": step, "cut": WeightPlan.cut_for(f, div), "champ": champ if champ != null and champ.id != f.id else null,
			"names": names, "enter": _enter(w, f) if step != 0 else -1, "small": not WeightPlan.size_mods(f, WeightPlan.limit_of(div)).is_empty(),
			"weeks": 0 if step == 0 else int(ADAPT.sobe if step > 0 else ADAPT.desce)})
	return out


## Posição em que ele aparece no ranking novo (0 = de fora), pela regra de WeightPlan.change.
static func _enter(w: GameWorld, f: Fighter) -> int:
	var rank := w.rank_of(f)
	return 4 if rank == 0 else (8 if rank >= 1 and rank <= 5 else (13 if rank >= 6 and rank <= 10 else 0))


## Por que não dá para mudar agora ("" = pode).
static func move_block(w: GameWorld, f: Fighter, div: String) -> String:
	if div == f.division:
		return I18n.t("Já é a sua categoria.")
	if f.bout_id >= 0:
		return I18n.t("Primeiro a luta que já está assinada.")
	if not f.injury.is_empty():
		return I18n.t("Lesão não combina com balança nova.")
	if Leagues.signed(f) or Rival.signed(f) or Reality.busy(f):
		return I18n.t("O contrato de agora é nesta categoria.")
	if WeightPlan.cut_for(f, div) >= WeightPlan.DANGER:
		return I18n.t("O corte seria de %d%%. Nenhum médico assina isso.") % roundi(WeightPlan.cut_for(f, div) * 100.0)
	var moves: Array = f.vida.get("cats", [])
	if not moves.is_empty() and w.week - int(moves.back()[0]) < 20:
		return I18n.t("Última troca em %s. Seu corpo ainda está chegando.") % GameWorld.week_short(int(moves.back()[0]))
	return ""


## Muda de peso. Subir com massa demora mais, e ele chega do tamanho dos outros, um pouco mais lento.
static func move(w: GameWorld, f: Fighter, div: String, bulk := false) -> String:
	var why := move_block(w, f, div)
	if why != "":
		return why
	var old := f.division
	var up := WeightPlan.limit_of(div) > WeightPlan.limit_of(old)
	WeightPlan.change(w, f, div, "decidiu subir de categoria" if up else "decidiu descer de categoria")
	if f.division != div:
		return I18n.t("Essa mudança não está disponível.")
	var n := int(ADAPT.massa if up and bulk else (ADAPT.sobe if up else ADAPT.desce))
	f.rest_until = maxi(f.rest_until, w.week + n)
	var s := state(w)
	s["peso"] = {"de": old, "para": div, "wk": w.week, "ate": w.week + n, "modo": "massa" if up and bulk else ""}
	if up and bulk:
		s["massa"] = [snappedf(clampf(WeightPlan.limit_of(div) * 1.045, f.natural_kg, f.natural_kg * 1.08), 0.1), w.week + n]
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o.fighter) != f.id)
	Rankings.rebuild(w)
	UfcPath._cache.clear()
	Story.launch(w, f, "peso_sobe" if up else "peso_desce")
	return ""


# --- Sair da luta --------------------------------------------------------------------------------

static func pull_block(w: GameWorld, f: Fighter) -> String:
	var b := Camp.bout_of(w, f)
	if b == null:
		return I18n.t("Não há luta marcada.")
	if b.week <= w.week:
		return I18n.t("É nesta semana. Agora é com você.")
	return ""


## Sai da luta. Alguém fica sem adversário, e ele vai lembrar.
static func pull_out(w: GameWorld, f: Fighter, why: String) -> String:
	if pull_block(w, f) != "" or not REASONS.has(why):
		return pull_block(w, f)
	var b := Camp.bout_of(w, f)
	var o := w.fighter(b.other(f.id))
	var ev := w.event(b.event_id)
	var row: Array = REASONS[why]
	Career.cancel_bout(w, b, {"corpo": "%s se machucou no camp", "peso": "%s não ia bater o peso", "cabeca": "%s saiu por motivo pessoal"}[why] % f.display_name(), f.id)
	f.rest_until = maxi(f.rest_until, w.week + int(row[2]))
	Repute.add(w, f, float(row[3]), float(row[4]), "Saiu da luta")
	Morale.bump(w, f, 3.0 if why == "cabeca" else -3.0, "Saiu da luta")
	var late := b.week - w.week <= 3
	People.feel(w, People.one(w, "empresario"), -9.0 if late else -5.0, I18n.t("Saiu da luta"))
	People.feel(w, People.one(w, "tecnico"), -4.0 if why == "peso" else 1.0, I18n.t("Saiu da luta"))
	if why == "cabeca":
		for p: Dictionary in People.kin(w):
			People.feel(w, p, 3.0)
	if o != null:
		Rivalry.add(w, f, o, 16.0 if late else 9.0, "Saiu da luta", "", "")
		if late and not People.real(w, o):
			Social.callout(w, o, f, I18n.t("%s, eu bati o peso sozinho.") % f.short_name())
	var outs: Array = state(w).get("saidas", [])
	outs.append(w.week)
	state(w)["saidas"] = outs
	if ev != null and Promotions.on_roster(w, f) and outs.filter(func(x: int) -> bool: return w.week - x < 78).size() >= 3:
		Story.launch(w, f, "saiu_demais")
	else:
		Story.launch(w, f, "saiu_" + why)
	return ""


# --- A revanche ----------------------------------------------------------------------------------

static func want(w: GameWorld, fid: int) -> void:
	state(w)["quer"] = [fid, w.week + 30]


## Quem ele quer de novo, enquanto a promessa vale.
static func wanted(w: GameWorld) -> Fighter:
	var q: Array = state(w).get("quer", [])
	return w.fighter(int(q[0])) if q.size() == 2 and w.week <= int(q[1]) else null


## A proposta da revanche, se os dois puderem se encontrar: o empresário tenta toda semana.
static func rematch(w: GameWorld, f: Fighter) -> Dictionary:
	var o := wanted(w)
	if o == null or o.retired or f.bout_id >= 0:
		return {}
	var tier := Rankings.tier_of(w, f) if f.is_pro() else 0
	var evs: Array = Calendar.open_events(w, tier, w.week + 5, w.week + 16)
	evs.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week)
	for ev: FightEvent in evs:
		if ev.kind == "" and (not Promotions.ready(w) or (ev.tier == 2) == Promotions.on_roster(w, o)) and Matchmaker.slot_reason(w, ev, f, o) == "":
			var offer := Matchmaker._offer_dict(w, f, o, ev)
			offer["show"] = snappedf(float(offer.show) * 1.25, 50.0)
			offer["win"] = snappedf(float(offer.win) * 1.25, 50.0)
			offer["revanche"] = true
			state(w).erase("quer")
			return offer
	return {}


# --- Parar ---------------------------------------------------------------------------------------

## O mundo sorteou a hora dele (Development.month). Devolve true quando a decisão fica com o atleta.
static func knock(w: GameWorld, f: Fighter) -> bool:
	if w.role != "atleta" or int(w.athlete.get("id", -1)) != f.id or w.age_of(f) >= HARD_STOP:
		return false
	var s := state(w)
	if not s.has("duvida") or w.week - int(s.duvida) > 30:
		s["duvida"] = w.week
	return true


## Está na hora? O que pesa para parar, em frases curtas, da mais séria para a menos.
static func signs(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var age := w.age_of(f)
	if f.ko_log.size() >= 3:
		out.append(I18n.t("%d nocautes sofridos") % f.ko_log.size())
	if f.streak <= -2:
		out.append(I18n.t("%d derrotas seguidas") % -f.streak)
	if f.sequelae.size() > 0:
		out.append(I18n.t("%s que não some") % Fmt.plural(f.sequelae.size(), "lesão", "lesões"))
	if age >= 35:
		out.append(I18n.t("%d anos") % age)
	return out


## Anuncia que a próxima é a última. O público quer estar lá.
static func announce(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	if s.has("adeus") or f.retired:
		return
	s["adeus"] = w.week
	w.add_news("aposentadoria", "%s anuncia que a próxima luta será a última da carreira, aos %d anos." % [f.display_name(), w.age_of(f)], [f.id], true)
	Fame.add(w, f, 3.0)
	Repute.add(w, f, 3.0, 4.0, "Despedida")
	var b := Camp.bout_of(w, f)
	if b != null:
		_farewell(w, f, b)


static func saying_bye(w: GameWorld) -> bool:
	return state(w).has("adeus")


## Mudou de ideia antes da última luta. Uma vez, tudo bem.
static func take_back(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	if not s.has("adeus"):
		return
	s.erase("adeus")
	s.erase("ultima")
	s["desdisse"] = int(s.get("desdisse", 0)) + 1
	Repute.add(w, f, -4.0, -3.0, "Voltou atrás na despedida")
	w.add_news("equipe", "%s muda de ideia e diz que a próxima luta não será a última." % f.display_name(), [f.id], true)


## A despedida vende: a bolsa fixa sobe uma vez, na luta que já estiver marcada.
static func _farewell(w: GameWorld, f: Fighter, b: Bout) -> void:
	var s := state(w)
	if int(s.get("ultima", -1)) == b.id:
		return
	s["ultima"] = b.id
	var deal := b.purse_of(f.id)
	var k := 1.1 + clampf(f.popularity, 0.0, 100.0) * 0.003 + 0.1 * mini(3, f.titles_won)
	deal["show"] = snappedf(float(deal["show"]) * k, 50.0)


## A última noite já aconteceu e ele ainda não tirou as luvas.
static func due(w: GameWorld, f: Fighter) -> bool:
	var s := state(w)
	if f == null or f.retired or not s.has("adeus"):
		return false
	var b := w.bout(int(s.get("ultima", -1)))
	return f.last_fight_week > int(s.adeus) or (b != null and b.status == "feita")


const LAST_WORDS := ["Você chegou aqui com a mochila rasgada. Lembra?", "Eu guardei a sua ficha de inscrição. O nome está errado até hoje.", "Amanhã não tem treino. Eu não sei o que fazer com isso.", "Não precisa dizer nada. Anda comigo."]


## A última apresentação do locutor.
static func bill(w: GameWorld, f: Fighter) -> String:
	var n := f.fights()
	if f.titles_won > 0:
		return I18n.t("Foram %d lutas e %s. Ele já foi o dono desta jaula. Esta foi a última." if not f.is_female() else "Foram %d lutas e %s. Ela já foi a dona desta jaula. Esta foi a última.") % [n, Fmt.plural(f.titles_won, "cinturão", "cinturões")]
	if f.record.w >= f.record.l * 2:
		return I18n.t("%d lutas, %d vitórias. Guardem o barulho para agora, porque esta foi a última.") % [n, int(f.record.w)]
	return I18n.t("%d vezes a porta desta jaula fechou, e %d vezes %s ficou até o fim. Esta foi a última.") % [n, n, f.first]


## O que ele pode dizer no microfone: [{"k","t","say"}].
static func farewells(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var mine := not People.real(w, f)
	if mine and not People.one(w, "mae").is_empty():
		out.append({"k": "familia", "t": I18n.t("Falar com a mãe"), "say": I18n.t("Mãe, pode fechar a torneira. Acabou, e eu estou de pé.")})
	else:
		out.append({"k": "familia", "t": I18n.t("Agradecer em casa"), "say": I18n.t("Obrigado a quem me esperou acordado. Hoje eu chego cedo.") if not f.is_female() else I18n.t("Obrigada a quem me esperou acordado. Hoje eu chego cedo.")})
	out.append({"k": "tecnico", "t": I18n.t("Apontar para o córner"), "say": I18n.t("No primeiro dia eu não tinha luva. Usei a de quem está ali atrás, e nunca devolvi.")})
	out.append({"k": "publico", "t": I18n.t("Falar com a arquibancada"), "say": I18n.t("Teve noite em que eu já não ouvia o meu córner. Vocês eu ouvi sempre.")})
	out.append({"k": "calado", "t": I18n.t("Devolver o microfone"), "say": ""})
	return out


static func speak(w: GameWorld, f: Fighter, k: String) -> void:
	match k:
		"familia":
			for p: Dictionary in People.kin(w):
				People.feel(w, p, 10.0, I18n.t("A última luta"))
		"tecnico":
			People.feel(w, People.one(w, "tecnico"), 20.0, I18n.t("A última luta"))
		"publico":
			Fame.add(w, f, 3.0)
		"calado":
			Repute.add(w, f, 0.0, 5.0, "Despedida")


static func stop(w: GameWorld, f: Fighter) -> void:
	if f.retired or f.bout_id >= 0:
		return
	var s := state(w)
	var last: Dictionary = f.history.back() if not f.history.is_empty() else {}
	s["fim"] = {"wk": w.week, "como": ("vitoria" if String(last.get("res", "")) == "V" else "derrota") if due(w, f) else "parou", "age": w.age_of(f), "rank": w.rank_of(f)}
	s.erase("adeus")
	Development.retire(w, f)
	w.offers = w.offers.filter(func(o: Dictionary) -> bool: return int(o.fighter) != f.id)
	Story.threads(w).clear()
	for k: String in PARTING:
		var p := People.one(w, k)
		if not p.is_empty():
			for line: String in PARTING[k]:
				Story.say(w, f, p, line)


const PARTING := {
	"mae": ["Hoje eu durmo.", "Há anos eu não sei o que é um sábado sem torneira aberta."],
	"pai": ["Passei o dia contando para os outros. Em casa eu só fiquei olhando a foto.", "Foi bonito. Tudo."],
	"par": ["Então agora você é só me[u|a].", "Brincadeira. Um pouco. Descansa."],
	"tecnico": ["Pendurei o seu protetor na parede da frente. O primeiro que entra vê.", "A porta é sua. Sempre foi."],
	"empresario": ["Acabou o meu melhor telefonema da semana.", "Se coçar, me liga. Coça em todo mundo."],
}


## O que ele escolheu fazer. Abrir academia custa; técnico e academia formam a próxima geração.
static func path_block(w: GameWorld, f: Fighter, k: String) -> String:
	if k == "academia" and Story.wallet(w, f) < GYM_COST:
		return I18n.t("Faltam %s") % Fmt.money(GYM_COST - Story.wallet(w, f))
	if k == "comentarista" and f.popularity < 24.0 and f.titles_won == 0:
		return I18n.t("Ainda falta nome para a televisão ligar")
	return ""


static func choose(w: GameWorld, f: Fighter, k: String) -> void:
	if not f.retired or not PATHS.has(k) or path_block(w, f, k) != "":
		return
	f.vida["path"] = k
	f.vida["path_wk"] = w.week
	state(w)["rumo"] = k
	if k != "academia" or f.vida.has("casa_dele"):
		return
	Story.spend(w, f, I18n.t("Academia própria"), GYM_COST)
	var t := Team.new()
	t.id = w.new_id()
	t.name = "%s Fight Team" % f.last
	t.short = WorldGenerator.short_of(t.name)
	t.nation = f.nation
	t.city = f.city
	t.kind = "academia"
	t.reputation = clampf(24.0 + f.popularity * 0.35 + 6.0 * mini(3, f.titles_won), 24.0, 72.0)
	w.teams[t.id] = t
	f.vida["gym"] = t.name
	f.vida["casa_dele"] = t.id


# --- Voltar --------------------------------------------------------------------------------------

## Por que não dá para voltar a lutar ("" = dá).
static func back_block(w: GameWorld, f: Fighter) -> String:
	if not f.retired:
		return " "
	if f.vida.has("noback"):
		return I18n.t("A porta fechou de vez.")
	if w.age_of(f) > 43:
		return I18n.t("Nenhuma comissão dá licença nessa idade.")
	if f.ko_log.size() >= 6 or f.sequelae.size() >= 3:
		return I18n.t("Os exames não deixam.")
	var wait := 12 - (w.week - f.retired_week)
	return I18n.t("As luvas ainda estão quentes. Espera %s.") % Fmt.plural(wait, "semana", "semanas") if wait > 0 else ""


static func come_back(w: GameWorld, f: Fighter) -> String:
	var why := back_block(w, f)
	if why != "":
		return why
	Vida._comeback(w, f)
	if f.retired:
		return I18n.t("A porta fechou de vez.")
	f.vida.erase("path")
	f.vida.erase("path_wk")
	var s := state(w)
	s.erase("fim")
	s.erase("rumo")
	s.erase("ultima")
	s.erase("duvida")
	s["desdisse"] = int(s.get("desdisse", 0)) + 1
	if f.promo.has("ex"):
		# Aposentado não foi cortado: se a casa grande quiser, ela liga.
		f.promo.erase("ex")
	return ""


# --- O próximo -----------------------------------------------------------------------------------

## Quem pode seguir a história: gente nova da casa dele (ou da cidade), sem inventar futuro para atleta real.
static func heirs(w: GameWorld, f: Fighter, most := 3) -> Array:
	var home := int(w.athlete.get("home", -1))
	var blood := People.one(w, "irmao")
	var rows: Array = []
	for o: Fighter in w.fighters.values():
		if o.retired or o.id == f.id or o.sex != f.sex and o.id != int(blood.get("fid", -1)) or w.age_of(o) < 18 or w.age_of(o) > 23 or o.bout_id >= 0:
			continue
		if People.real(w, o) or o.fights() > 6 or Leagues.signed(o) or Rival.signed(o) or Reality.busy(o) or w.is_user_fighter(o):
			continue
		var near := 60.0 if o.id == int(blood.get("fid", -1)) else (34.0 if o.team_id == home and home >= 0 else 0.0)
		near += (14.0 if o.city == f.city and f.city != "" else 0.0) + (8.0 if o.nation == f.nation else 0.0) + (5.0 if o.division == f.division else 0.0)
		near += float(o.potential) * 0.25 + float(posmod(hash([w.seed, o.id, "herdeiro"]), 100)) * 0.08
		rows.append([near, o])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1].id < b[1].id)
	return rows.slice(0, most).map(func(r: Array) -> Fighter: return r[1])


## A linha que a próxima carreira guarda de quem ele foi.
static func chapter(w: GameWorld, f: Fighter) -> Dictionary:
	return {"id": f.id, "nome": f.display_name(), "cartel": f.record_text(), "cintas": f.titles_won, "de": int(w.athlete.get("start", 0)), "ate": w.week,
		"rumo": String(f.vida.get("path", "negocios"))}


## Passa a vida para outro atleta do mesmo mundo. Se o antigo virou técnico (ou abriu academia), é ele quem fica no canto.
static func pass_on(w: GameWorld, f: Fighter, next: Fighter) -> bool:
	var Mode: GDScript = load("res://scripts/systems/athlete_career.gd")
	if f == null or not f.retired or next == null or not Mode.eligible(next) or not heirs(w, f, 12).has(next):
		return false
	var past: Array = (w.athlete.get("legado", []) as Array).duplicate(true)
	past.append(chapter(w, f))
	var path := String(f.vida.get("path", "negocios"))
	var home := int(w.athlete.get("home", -1))
	var old := w.user_team()
	# O que sobrou no fundo de treino é dele, não do próximo.
	if old != null:
		if old.balance > 0.0:
			Fortuna.earn(w, f, old.balance)
		w.teams.erase(old.id)
	w.user_team_id = -1
	w.offers = []
	w.decisions = w.decisions.filter(func(d: Dictionary) -> bool: return int(d.f) != f.id)
	f.team_id = int(f.vida.get("casa_dele", home)) if path in ["academia", "tecnico"] else -1
	if path in ["academia", "tecnico"] and w.team(f.team_id) != null:
		next.team_id = f.team_id
	if not Mode.begin(w, next):
		return false
	w.athlete["legado"] = past
	if path in ["academia", "tecnico"]:
		_corner(w, f, next)
	return true


## O ex-lutador assume o canto: o mesmo rosto, o mesmo nome, e ele já conhece o caminho.
static func _corner(w: GameWorld, f: Fighter, next: Fighter) -> void:
	var c: Dictionary = GymDay.coach(w)
	c.merge({"name": f.display_name(), "fem": 1 if f.is_female() else 0, "age": w.age_of(f), "eth": f.eth, "face": f.face_seed, "nation": f.nation, "fid": f.id}, true)
	w.athlete["coach"] = c
	for p: Dictionary in People.all(w).duplicate():
		if String(p.k) == "tecnico":
			People.all(w).erase(p)
	People._team(w, next)
	var t := People.one(w, "tecnico")
	t["bond"] = 72.0
	t["fid"] = f.id
	for line: String in ["Eu já lutei com essa dor aí. Ela passa antes do gongo.", "Não vou te ensinar a ser eu. Vou te ensinar o que eu aprendi tarde."]:
		Story.say(w, next, t, line)


const GymDay := preload("res://scripts/systems/gym_day.gd")


# --- A semana ------------------------------------------------------------------------------------

## Roda com a semana nova na mesa: a massa que chega, quem foi cortado, quem voltou, a última luta marcada.
static func week(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	if s.has("massa"):
		var m: Array = s.massa
		var left := int(m[1]) - w.week + 1
		f.natural_kg = float(m[0]) if left <= 1 else f.natural_kg + (float(m[0]) - f.natural_kg) / float(left)
		if left <= 1:
			s.erase("massa")
			f.attrs["forca"] = minf(99.0, f.a("forca") + 1.5)
			f.attrs["velocidade"] = maxf(10.0, f.a("velocidade") - 1.0)
	var on := Promotions.ready(w) and Promotions.on_roster(w, f)
	if bool(s.get("elenco", false)) and not on and f.promo.has("ex"):
		s["corte"] = {"wk": w.week, "liga": Promotions.top_name()}
		s.erase("volta")
		Story.launch(w, f, "cortado")
	elif not bool(s.get("elenco", false)) and on and s.has("corte"):
		s["volta"] = w.week
		s.erase("corte")
		Story.launch(w, f, "de_volta")
	s["elenco"] = on
	if s.has("adeus"):
		var b := Camp.bout_of(w, f)
		if b != null:
			_farewell(w, f, b)


## O que falta para a liga grande ligar de novo: [vitórias que faltam, semanas de espera], ou vazio.
static func way_back(w: GameWorld, f: Fighter) -> Array:
	if not state(w).has("corte") or not f.promo.has("ex"):
		return []
	return [Promotions.wins_needed(w, f), maxi(0, 26 - (w.week - int(f.promo.ex)))]


## O que as histórias perguntam (Story.holds). Devolve null quando a pergunta não é daqui.
static func holds(w: GameWorld, f: Fighter, key: String) -> Variant:
	var s := state(w)
	match key:
		"tn_duvida":
			return s.has("duvida") and w.week - int(s.duvida) <= 30 and not s.has("adeus") and f.bout_id < 0
		"tn_nocautes":
			return f.ko_log.size() >= 3 and w.age_of(f) >= 29 and not s.has("adeus")
		"tn_cortado":
			return s.has("corte") and w.week - int(s.corte.wk) >= 8
		"tn_volta_perto":
			return s.has("corte") and Promotions.wins_needed(w, f) == 0
		"tn_perdeu_dele":
			return not _met(w, f, "D").is_empty()
		"tn_ganhou_dele":
			return not _met(w, f, "V").is_empty()
		"tn_trilogia":
			var o := _foe(w, f)
			return o != null and Rivalry.meetings(f, o.id) >= 3
		"tn_adeus":
			return s.has("adeus") and f.bout_id >= 0
	return null


## O rival das histórias (o mesmo de Story._rival_row), como lutador.
static func _foe(w: GameWorld, f: Fighter) -> Fighter:
	var p := Story._rival_row(w, f)
	return w.fighter(int(p.get("fid", -1))) if not p.is_empty() else null


static func _met(w: GameWorld, f: Fighter, res: String) -> Dictionary:
	var o := _foe(w, f)
	if o == null:
		return {}
	for i in range(f.history.size() - 1, -1, -1):
		var h: Dictionary = f.history[i]
		if int(h.opp) == o.id:
			return h if String(h.res) == res else {}
	return {}
