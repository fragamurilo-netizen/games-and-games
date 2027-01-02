class_name GameWorld
extends RefCounted
## Estado inteiro de uma carreira: lutadores, equipes, eventos, lutas, propostas, notícias e o
## relógio (uma semana por vez, de segunda a segunda; as lutas são no sábado).

const Archive := preload("res://scripts/models/career_archive.gd")
const SAVE_VERSION := 1
## Segunda-feira da semana 0.
const START := {"year": 2027, "month": 1, "day": 4}

var seed: int = 0
var week: int = 0
var rng := RandomNumberGenerator.new()
var next_id: int = 1
var fighters: Dictionary = {} # id -> Fighter
var teams: Dictionary = {} # id -> Team
var events: Dictionary = {} # id -> FightEvent
var bouts: Dictionary = {} # id -> Bout
## Propostas e desafios em aberto para os lutadores do jogador:
## {id, fighter, opp, event, week, rounds, title, show, win, expires, kind ("proposta"/"desafio")}
var offers: Array = []
## Notícias: {week, kind, text, fighters [ids], important}
var news: Array = []
## Campeão de cada categoria (id do lutador ou -1 = vago).
var champions: Dictionary = {}
## Ranking de cada categoria: ids do melhor para o pior (refeito toda semana).
var rankings: Dictionary = {}
## O topo do ranking como estava na semana anterior (para "Subiu 2", "Desceu 1", "Novo").
var rank_prev: Dictionary = {}
var rank_week: int = -1
var user_team_id: int = -1
## Candidatos a staff no mercado: [{id, name, role, quality, age, wage, nation}]
var staff_market: Array = []
## Lutas da semana já resolvidas com o jogador (a semana só fecha depois delas).
var played_this_week: Array = []
## Numeração dos eventos por nome ("LGC" → 41) e semanas do calendário já montadas.
var event_counters: Dictionary = {}
## Índice derivado do ranking em memória. Refeito sob demanda ao abrir um save.
var circuit_tiers: Dictionary = {}
var calendar_weeks: Array = []
## Desafios recusados: "meu_id:alvo_id" → semana em que pode tentar de novo.
var challenge_block: Dictionary = {}
## Contratações recusadas: id do lutador → semana em que ele volta a ouvir propostas.
var sign_block: Dictionary = {}
## Papel do jogador: "empresario" (dono de uma academia, como no LEATHER) ou "presidente" (manda
## na Liga Global: marca as noites, monta os cards, paga as bolsas). Nos dois o jogo é o mesmo
## mundo andando sozinho; o papel é o jeito de participar dele.
var role: String = "empresario"
## Carreira individual. A referência é o ID do lutador, inclusive após a aposentadoria.
var athlete: Dictionary = {}
## Lutadores que o jogador acompanha (como fã): aparecem no Início com a próxima luta e o último
## resultado, em qualquer papel.
var followed: Array = []
## História de cada cinturão: divisão → [{week, id, name, how, event}] (quem ganhou e quando).
var title_history: Dictionary = {}
## As lutas na liga de antes do jogo, com gente de verdade dos dois lados (LeaguePast).
var league_past: Array = []
## A história feita à mão (History): {v, ids: chave da lenda → id, fill: campeões dos anos do meio}.
var lore: Dictionary = {}
## Presidente: o matchmaker da organização completa sozinho as vagas que sobrarem nos cards
## duas semanas antes da noite (o jogador cuida das lutas grandes).
var delegate_cards: bool = true
## Presidente: a organização pede este bloqueio quando uma academia recusa uma luta
## ("id_a:id_b" → semana em que dá para tentar de novo).
var bout_block: Dictionary = {}
## Presidente: imprevistos da semana da luta (lesão, peso) que esperam decisão. Ver FightWeek.
var incidents: Array = []
## Candidatos aos prêmios do ano em curso (luta, nocaute e finalização). Ver Legacy.
var season: Dictionary = {}
## Prêmios de cada ano: [{year, items: [{key, title, id?, name, text, a?, b?}]}]
var awards: Array = []
## Hall da Fama: [{id, name, year, div, nation, text, score}]
var hall: Array = []
## Olheiro: {jobs: [{id, left, total}] (observações em andamento), finds: [{id, week, src, reg}] (indicações),
## rede: {região: cobertura}, foco: [região], pedidos: [busca em andamento]}. Ver Scouting e ScoutNetwork.
var scouting: Dictionary = {}
## Rivalidades: "id_menor:id_maior" → {heat (0 a 100), why, since, last}. Ver Rivalry.
## Cinturões dos circuitos continentais: "UEFA|M70" → id do campeão. Ver Promotions.
var cont_belts: Dictionary = {}
var rivalries: Dictionary = {}
## Campeão interino de cada categoria (só existe a chave enquanto houver um). Ver Titles.
var interim: Dictionary = {}
## Cinturão BMF (3.31): {"id": dono (-1 vago), "since": semana, "line": [[semana, id, como, evento]]}.
## Ver Bmf.
var bmf: Dictionary = {}
## Categoria -> semana até a qual a liga espera a resposta do jogador para a disputa de interino.
var belt_wait: Dictionary = {}
## Presidente: contrato de TV em vigor e as propostas na mesa. Ver TVDeal.
var tv: Dictionary = {}
var tv_offers: Array = []
## Caixa de entrada do jogador: pendências e avisos (ver Inbox).
var inbox: Array = []
var inbox_seq: int = 0
var inbox_news_week: int = 0
## Temporada do jogador: {year, items: as três metas, c: contadores do ano, past: os anos
## fechados, v0/cash0/rep0: como o ano começou}. Ver Season.
var goals: Dictionary = {}
## Quem cobra o jogador: o apoio da cidade (academia) ou a confiança dos sócios (presidente).
## {v (0 a 100), log, why: [[semana, variação, motivo, etiqueta]], low, ult, strikes, terms}. Ver Season.
var support: Dictionary = {}
## Contadores da carreira inteira (vitórias, cinturões, noites, público...). Ver Season.bump.
var life: Dictionary = {}
## Conquistas: chave -> semana em que saiu. Ver Achievements.
var feats: Dictionary = {}
## Cerimônia de fim de ano à espera do jogador: {year, seen}. Ver Season.year_end.
var gala: Dictionary = {}
## Tutorial guiado: {on, done: {passo: semana}, tips: {dica: true}, seen: {tela: true}}. Ver Tutorial.
var tut: Dictionary = {}
## Cenário com objetivo (Scenarios): {id, start, due, fid, state ("" em jogo, "ok", "falhou"), at}.
## Vazio na carreira livre.
var scenario: Dictionary = {}
## Troca de papel no fim de jogo (RoleSwap): o convite para presidir o UFC e, depois de aceitar, a
## academia de onde o presidente veio. Vazio enquanto não houve convite.
var swap: Dictionary = {}
## Liga rival do presidente (Rival): nome, caixa, prestígio, a oferta em aberto. Vazio antes dela.
var rival: Dictionary = {}
## O reality da organização (Reality): temporadas, a da vez e as passadas. Vazio antes da primeira.
var reality: Dictionary = {}
## O assistente do empresário (ver Assistant): as áreas delegadas e o que ele fez.
var assist: Dictionary = {}
## Negócios da academia (ver Business): preço, turmas, loja, patrocínio e seminários.
var biz: Dictionary = {}
## O site Combate: edições guardadas, ranking peso por peso da semana e quem já saiu (Combate).
var site: Dictionary = {}
## Decisões com prazo da equipe do jogador (ver Decisions) e a numeração delas.
var decisions: Array = []
var decision_seq: int = 0
## Versão do modelo de atributos do save (ver AttrModel). Mundo novo já nasce no modelo atual.
var attr_v: int = AttrModel.VERSION
## O que a interface ainda tem para comemorar (meta cumprida, conquista): [{k, t, x}]. Não vai
## para o save: quem perdeu a festa encontra tudo na caixa de entrada.
var pops: Array = []
## Ligas rivais do UFC (ver Leagues): {v, vfl: {...}, zen: {...}}. Vazio em save antigo (monta na
## primeira semana).
var leagues: Dictionary = {}
## Livro de recordes do UFC no Mundo real (RecordBook, 3.48): bônus, defesas de partida, quem
## tem cada recorde e as quebras. Vazio até a primeira semana com noite do UFC.
var records: Dictionary = {}


func new_id() -> int:
	next_id += 1
	return next_id


func fighter(id: int) -> Fighter:
	return fighters.get(id, null)


func team(id: int) -> Team:
	return teams.get(id, null)


func bout(id: int) -> Bout:
	return bouts.get(id, null)


func event(id: int) -> FightEvent:
	return events.get(id, null)


func user_team() -> Team:
	return teams.get(user_team_id, null)


func is_president() -> bool:
	return role == "presidente"


## Nome da Liga Global: no papel de presidente é a organização do jogador.
## Presidente do próprio UFC (licenciado), não de uma liga inventada (1.50).
func plays_ufc() -> bool:
	var t := user_team()
	return is_president() and t != null and t.is_ufc and Promotions.licensed()


func league_name() -> String:
	var t := user_team()
	if plays_ufc():
		return Promotions.top_name()
	if is_president() and t != null:
		return t.name
	return Promotions.top_name()


func league_short() -> String:
	var t := user_team()
	if plays_ufc():
		return Promotions.top_short()
	if is_president() and t != null:
		return t.short
	return Promotions.top_short()


func is_followed(f: Fighter) -> bool:
	return f != null and followed.has(f.id)


func toggle_follow(f: Fighter) -> void:
	if scouting.has("contract_watch"):
		scouting.contract_watch.erase(str(f.id))
	if followed.has(f.id):
		followed.erase(f.id)
	else:
		followed.append(f.id)


func is_user_fighter(f: Fighter) -> bool:
	return f != null and f.team_id == user_team_id and user_team_id >= 0


func user_fighters() -> Array:
	var out: Array = []
	for f: Fighter in fighters.values():
		if f.team_id == user_team_id and not f.retired:
			out.append(f)
	out.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.level() > y.level())
	return out


func team_fighters(team_id: int) -> Array:
	var out: Array = []
	for f: Fighter in fighters.values():
		if f.team_id == team_id and not f.retired:
			out.append(f)
	return out


func in_division(div: String) -> Array:
	var out: Array = []
	for f: Fighter in fighters.values():
		if f.division == div and not f.retired:
			out.append(f)
	return out


## Posição no ranking (1 = primeiro contendor; o campeão fica fora da lista e é 0). -1 = fora.
func rank_of(f: Fighter) -> int:
	if f == null:
		return -1
	if int(champions.get(f.division, -1)) == f.id:
		return 0
	var lst: Array = rankings.get(f.division, [])
	var i := lst.find(f.id)
	return i + 1 if i >= 0 else -1


func is_interim(f: Fighter) -> bool:
	return f != null and int(interim.get(f.division, -1)) == f.id


func rank_text(f: Fighter) -> String:
	var r := rank_of(f)
	if r == 0:
		return I18n.t("Campeã") if f.is_female() else I18n.t("Campeão")
	if is_interim(f):
		return I18n.t("Interina") if f.is_female() else I18n.t("Interino")
	if r < 0:
		return I18n.t("Sem ranking")
	return "#%d" % r


# --- Datas -------------------------------------------------------------------------------

static func _unix_of(w: int, day_offset: int) -> int:
	var base := Time.get_unix_time_from_datetime_dict({"year": START.year, "month": START.month, "day": START.day, "hour": 12, "minute": 0, "second": 0})
	return int(base) + (w * 7 + day_offset) * 86400


static func date_of(w: int, day_offset: int = 0) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(_unix_of(w, day_offset))


func year() -> int:
	return int(date_of(week)["year"])


func month() -> int:
	return int(date_of(week)["month"])


## "sáb, 9 jan 2027" (o sábado da semana `w`, dia das lutas).
static func fight_date_text(w: int, with_year: bool = true, weekday: int = 5) -> String:
	var d := date_of(w, weekday)
	return Fmt.fight_day(int(d["day"]), int(d["month"]), int(d["year"]) if with_year else -1, weekday == 1)


static func week_text(w: int) -> String:
	var d := date_of(w)
	return Fmt.date_long(int(d["day"]), int(d["month"]), int(d["year"]))


## A mesma data, curta, para os títulos: "18 jan 2027".
static func week_short(w: int) -> String:
	var d := date_of(w)
	return Fmt.date_short(int(d["day"]), int(d["month"]), int(d["year"]))


## "em 3 semanas", "nesta semana", "há 2 semanas".
func weeks_from_now(w: int) -> String:
	var n := w - week
	if n == 0:
		return "nesta semana"
	if n == 1:
		return "na próxima semana"
	if n > 1:
		return "em %d semanas" % n
	if n == -1:
		return "semana passada"
	return "há %d semanas" % -n


func age_of(f: Fighter) -> int:
	return f.age(year(), month())


func add_news(kind: String, text: String, ids: Array = [], important: bool = false) -> void:
	if MirrorWorld.is_mirror(self):
		text = MirrorBrands.mask(text)
	news.append({"week": week, "kind": kind, "text": text, "fighters": ids, "important": important})
	if news.size() > 300:
		news = news.slice(news.size() - 300)


# --- Save --------------------------------------------------------------------------------

func to_dict(archive_history: bool = true) -> Dictionary:
	var fs: Array = []
	for f: Fighter in fighters.values():
		fs.append(f.to_dict())
	var ts: Array = []
	for t: Team in teams.values():
		ts.append(t.to_dict())
	var es: Array = []
	for e: FightEvent in events.values():
		es.append(e.to_dict())
	var bs: Array = []
	for b: Bout in bouts.values():
		bs.append(b.to_dict())
	var snapshot := {"v": SAVE_VERSION, "seed": seed, "week": week, "rng": str(rng.state), "rng_seed": str(rng.seed), "next_id": next_id,
		"fighters": fs, "teams": ts, "events": es, "bouts": bs, "offers": offers, "news": news,
		"champions": champions, "rankings": rankings, "user_team": user_team_id, "staff_market": staff_market,
		"played": played_this_week, "ev_count": event_counters, "cal": calendar_weeks, "ch_block": challenge_block,
		"sign_block": sign_block, "role": role, "athlete": athlete, "followed": followed, "titles": title_history, "lp": league_past, "lore": lore,
		"delegate": delegate_cards, "bout_block": bout_block, "incidents": incidents,
		"season": season, "awards": awards, "hall": hall, "scouting": scouting,
		"rival": rivalries, "cbelt": cont_belts, "interim": interim, "bmf": bmf, "tv": tv, "tv_offers": tv_offers, "belt_wait": belt_wait, "rprev": rank_prev, "rweek": rank_week,
		"inbox": inbox, "inbox_seq": inbox_seq, "inbox_nw": inbox_news_week,
		"goals": goals, "support": support, "life": life, "feats": feats, "gala": gala, "tut": tut, "asst": assist, "biz": biz, "site": site,
		"dec": decisions, "decq": decision_seq, "attr_v": attr_v, "scn": scenario, "lgs": leagues, "swap": swap, "rv": rival, "rs": reality, "recs": records}
	if archive_history:
		Archive.pack(snapshot)
	return snapshot


static func from_dict(d: Dictionary) -> GameWorld:
	if d.has(Archive.KEY):
		d = Archive.expand(d)
		if d.is_empty():
			return null
	var w := GameWorld.new()
	w.seed = int(d.get("seed", 0))
	w.week = int(d.get("week", 0))
	w.rng.seed = int(String(d.get("rng_seed", "0")))
	w.rng.state = int(String(d.get("rng", "0")))
	w.next_id = int(d.get("next_id", 1))
	for fd: Dictionary in d.get("fighters", []):
		var f := Fighter.from_dict(fd)
		w.fighters[f.id] = f
		# Antes da 4.2, a idade atual decidia a tatuagem. Fixar exatamente
		# a que o save antigo exibiria hoje, antes de avançar o calendário.
		if not f.look.has("ink_age"):
			f.look["ink_age"] = w.age_of(f)
		if not f.look.has("ms"):
			# Save de antes do físico: sorteia o físico uma vez, fixo pelo id.
			var pr := RandomNumberGenerator.new()
			pr.seed = hash([f.id, f.face_seed, "fisico"])
			FighterGenerator.physique(f, pr)
		if f.traits.is_empty():
			var tr := RandomNumberGenerator.new()
			tr.seed = hash([f.id, f.face_seed, "jeito"])
			Persona.make(f, tr)
	for td: Dictionary in d.get("teams", []):
		var t := Team.from_dict(td)
		w.teams[t.id] = t
	w.attr_v = int(d.get("attr_v", 0))
	if w.attr_v < AttrModel.VERSION:
		AttrModel.migrate(w)
		w.attr_v = AttrModel.VERSION
	RealRep.migrate(w)
	RealBouts.migrate(w)
	RealPhotos.migrate(w)
	for ed: Dictionary in d.get("events", []):
		var e := FightEvent.from_dict(ed)
		w.events[e.id] = e
	for bd: Dictionary in d.get("bouts", []):
		var b := Bout.from_dict(bd)
		w.bouts[b.id] = b
	w.offers = d.get("offers", [])
	w.news = d.get("news", [])
	for k in (d.get("champions", {}) as Dictionary):
		w.champions[String(k)] = int(d["champions"][k])
	for k in (d.get("rankings", {}) as Dictionary):
		w.rankings[String(k)] = (d["rankings"][k] as Array).map(func(v): return int(v))
	w.user_team_id = int(d.get("user_team", -1))
	w.staff_market = d.get("staff_market", [])
	w.played_this_week = (d.get("played", []) as Array).map(func(v): return int(v))
	w.event_counters = d.get("ev_count", {})
	w.calendar_weeks = (d.get("cal", []) as Array).map(func(v): return int(v))
	w.challenge_block = d.get("ch_block", {})
	for k in (d.get("sign_block", {}) as Dictionary):
		w.sign_block[int(k)] = int(d["sign_block"][k])
	w.role = String(d.get("role", "empresario"))
	w.athlete = d.get("athlete", {})
	w.followed = (d.get("followed", []) as Array).map(func(v): return int(v))
	w.title_history = d.get("titles", {})
	w.delegate_cards = bool(d.get("delegate", true))
	w.bout_block = d.get("bout_block", {})
	w.incidents = d.get("incidents", [])
	w.season = d.get("season", {})
	w.awards = d.get("awards", [])
	w.hall = d.get("hall", [])
	w.scouting = d.get("scouting", {})
	w.rivalries = d.get("rival", {})
	w.cont_belts = d.get("cbelt", {})
	for k in (d.get("interim", {}) as Dictionary):
		w.interim[String(k)] = int(d["interim"][k])
	w.bmf = d.get("bmf", {})
	w.tv = d.get("tv", {})
	w.tv_offers = d.get("tv_offers", [])
	w.belt_wait = d.get("belt_wait", {})
	for k in (d.get("rprev", {}) as Dictionary):
		w.rank_prev[String(k)] = (d["rprev"][k] as Array).map(func(v): return int(v))
	w.rank_week = int(d.get("rweek", -1))
	w.inbox = d.get("inbox", [])
	w.inbox_seq = int(d.get("inbox_seq", 0))
	w.inbox_news_week = int(d.get("inbox_nw", w.week))
	for i: Dictionary in w.incidents:
		i["refused"] = (i.get("refused", []) as Array).map(func(v): return int(v))
	w.goals = d.get("goals", {})
	w.support = d.get("support", {})
	w.life = d.get("life", {})
	w.feats = d.get("feats", {})
	w.records = d.get("recs", {})
	w.gala = d.get("gala", {})
	# Save de antes do tutorial: quem já está jogando não volta para os primeiros passos.
	w.tut = d.get("tut", Tutorial.for_old_save())
	w.assist = d.get("asst", {})
	w.biz = d.get("biz", {})
	w.site = d.get("site", {})
	w.scenario = d.get("scn", {})
	w.leagues = d.get("lgs", {})
	w.swap = d.get("swap", {})
	w.rival = d.get("rv", {})
	w.reality = Reality.load_fix(d.get("rs", {}))
	w.decisions = d.get("dec", [])
	w.decision_seq = int(d.get("decq", 0))
	# Save de antes da liga de antes do jogo: monta agora, com quem está no mundo.
	if d.has("lp"):
		w.league_past = (d["lp"] as Array).map(func(e: Array) -> Array: return _lp_row(e))
	else:
		LeaguePast.build(w)
	# Save de antes da história feita à mão: as lendas aposentadas, a linhagem antiga e o Hall.
	w.lore = d.get("lore", {})
	History.build(w)
	# Save de antes das metas: a temporada começa de onde o jogador está, e o que ele já tem
	# (reputação, caixa, campeões) vira conquista sem foguetório.
	var fresh := w.goals.is_empty()
	Season.ensure(w)
	if fresh:
		Achievements.check(w, true)
	# Save de antes dos marcos de carreira: o passado de cada um entra sem data, de uma vez.
	CareerStats.ensure_all_marks(w)
	return w


static func _lp_row(e: Array) -> Array:
	var r: Array = [int(e[0]), int(e[1]), int(e[2]), String(e[3]), int(e[4])]
	for i in range(5, e.size()):
		r.append(String(e[i]))
	return r
