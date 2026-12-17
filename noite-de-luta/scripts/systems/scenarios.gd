class_name Scenarios
extends RefCounted
## Cenários com objetivo: inícios prontos com uma meta, um prazo e uma medalha. Reaproveitam o
## gerador do mundo e a história da liga; o que muda é o ponto de partida (caixa, reputação,
## elenco) e a meta (`goal`). A carreira continua depois do prazo, ganhando ou não.
## - "vermelho": academia endividada em Recife; caixa de US$ 150 mil em três anos;
## - "promessa": um amador de 19 anos; ele no top 15 do UFC (o ranking oficial) em cinco anos;
## - "liga": a liga quase sem dinheiro e sem nome; prestígio 60 em quatro anos, sem quebrar.
## O estado fica em `GameWorld.scenario`; as medalhas valem para o aparelho todo
## (`user://medalhas.cfg`), para mostrar na escolha mesmo depois de apagar a carreira.

const MEDALS_PATH := "user://medalhas.cfg"

const LIST := {
	"vermelho": {"name": "Academia no vermelho", "role": "empresario", "weeks": 156,
		"blurb": "Uma academia de Recife com tatame grande, um professor, dois lutadores medianos e uma dívida que o dono anterior deixou.",
		"goal": "Chegar a US$ 150 mil em caixa em 3 anos.",
		"team": "Academia Maré Alta", "nation": "BRA", "city": "Recife", "c1": "#1F6E5A", "c2": "#F1F0EC"},
	"promessa": {"name": "A promessa de 19 anos", "role": "empresario", "weeks": 260,
		"blurb": "Pouco dinheiro, ninguém conhecido e um amador de 19 anos com talento de campeão.",
		"goal": "Levar ele ao top 15 do %s em 5 anos.",
		"team": "Equipe Serra Azul", "nation": "BRA", "city": "Belo Horizonte", "c1": "#1F3A6E", "c2": "#FFCF0D"},
	"liga": {"name": "A liga quase falida", "role": "presidente", "weeks": 208,
		"blurb": "Uma organização sem nome, com caixa para poucos eventos e patrocinador nenhum.",
		"goal": "Chegar a 60 de prestígio em 4 anos sem o caixa ficar negativo.",
		"team": "Liga Atlântica", "nation": "USA", "city": "Miami", "c1": "#B3262E", "c2": "#111214"},
}
const ORDER := ["vermelho", "promessa", "liga"]
## Ponto de partida de cada um.
const VERMELHO_DEBT := 40000.0
const VERMELHO_CASH := 150000.0
const PROMESSA_FUNDS := 100000.0
const PROMESSA_TOP := 15
const LIGA_FUNDS := 1200000.0
const LIGA_REP := 25.0
const LIGA_PRESTIGE := 60.0


static func info(id: String) -> Dictionary:
	return LIST.get(id, {})


## A meta em texto; "%s" vira o nome da organização de topo (UFC, ou o nome inventado).
static func goal(id: String) -> String:
	var g := String(info(id).get("goal", ""))
	return g % Promotions.top_short() if g.contains("%s") else g


static func active(w: GameWorld) -> bool:
	return not w.scenario.is_empty()


static func id_of(w: GameWorld) -> String:
	return String(w.scenario.get("id", ""))


static func state(w: GameWorld) -> String:
	return String(w.scenario.get("state", ""))


static func weeks_left(w: GameWorld) -> int:
	return maxi(0, int(w.scenario.get("due", 0)) - w.week)


# --- Começar ---------------------------------------------------------------------------------

## Cria o mundo do cenário. A semente muda a cada partida (o mundo é outro, a meta é a mesma).
static func new_world(id: String, seed_v: int) -> GameWorld:
	var d := info(id)
	var w: GameWorld
	if String(d["role"]) == "presidente":
		w = Org.new_career(String(d["team"]), "", String(d["nation"]), Color(String(d["c1"])), Color(String(d["c2"])), LIGA_FUNDS, seed_v, String(d["city"]))
		w.user_team().reputation = LIGA_REP
	else:
		var funds := PROMESSA_FUNDS if id == "promessa" else 60000.0
		w = Career.new_career(String(d["team"]), "", String(d["nation"]), String(d["city"]), Color(String(d["c1"])), Color(String(d["c2"])), funds, seed_v)
	var t := w.user_team()
	w.scenario = {"id": id, "start": w.week, "due": w.week + int(d["weeks"]), "state": "", "fid": -1, "bail": float(w.life.get("bailout", 0.0))}
	match id:
		"vermelho":
			# O dono anterior fez o tatame grande e contratou um professor, e a conta não fechou:
			# a casa tem estrutura e alunos, mas começa devendo.
			t.reputation = 10.0
			t.facilities["tatame"] = 1
			var prof: Array = w.staff_market.filter(func(c: Dictionary) -> bool: return String(c["role"]) != "assistente")
			prof.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["wage"]) < float(b["wage"]))
			if not prof.is_empty():
				StaffMarket.hire(w, prof[0])
			t.add_money(w.week, "Dívida herdada do dono anterior", -VERMELHO_DEBT - t.balance)
			for f: Fighter in _locals(w, 2, 44.0, 54.0, true):
				_join(w, f, 0.2, 5)
		"promessa":
			var div := _promessa_div(w)
			var p := FighterGenerator.make(w, div, 58.0, 19, true, String(d["nation"]))
			p.potential = 92.0
			w.fighters[p.id] = p
			Vida.on_new_fighter(w, p)
			_join(w, p, 0.2, 8)
			w.scenario["fid"] = p.id
	w.add_news("equipe", "%s: %s" % [String(d["name"]), goal(id)], [], true)
	return w


## Lutadores da cena local, sem equipe, entre os níveis pedidos. Se a faixa não tiver gente
## bastante, completa com os mais perto dela (do país, sem equipe).
static func _locals(w: GameWorld, n: int, lo: float, hi: float, pro: bool) -> Array:
	var t := w.user_team()
	var y := w.year()
	var m := w.month()
	var cands: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.team_id < 0 and not f.retired and f.nation == t.nation and (f.stage(y, m) == "profissional") == pro)
	var mid := (lo + hi) / 2.0
	var off := func(f: Fighter) -> float: return 0.0 if f.level() >= lo and f.level() <= hi else absf(f.level() - mid)
	cands.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var da: float = off.call(a)
		var db: float = off.call(b)
		return da < db or (da == db and a.id < b.id))
	return cands.slice(0, n)


static func _join(w: GameWorld, f: Fighter, cut: float, fights: int) -> void:
	f.team_id = w.user_team_id
	Alumni.joined(w, f)
	f.contract = {"cut": cut, "fights": fights}
	f.training = {"focus": "equilibrado", "intensity": 1}
	f.known = maxf(f.known, 0.6)
	f.team_since = w.week
	if f.snaps.is_empty():
		CareerStats.snapshot(w, f)
	Matchmaker.first_offer(w, f)


## A categoria da promessa: a masculina com mais gente no ranking (mais caminho até o topo).
static func _promessa_div(w: GameWorld) -> String:
	var best := "M70"
	var most := -1
	for d: Dictionary in DataDB.divisions():
		if String(d["sex"]) != "m":
			continue
		var n: int = (w.rankings.get(String(d["id"]), []) as Array).size()
		if n > most:
			most = n
			best = String(d["id"])
	return best


# --- A semana --------------------------------------------------------------------------------

## Confere a meta na virada da semana: cumpriu (medalha), passou do prazo, ou segue.
static func week(w: GameWorld) -> void:
	if not active(w) or state(w) != "":
		return
	var id := id_of(w)
	var d := info(id)
	if d.is_empty():
		return
	var t := w.user_team()
	if float(w.life.get("bailout", 0.0)) > float(w.scenario.get("bail", 0.0)):
		_end(w, "falhou", "A academia quebrou e um investidor assumiu a dívida. O cenário acabou, a academia continua.")
		return
	if id == "liga":
		if t.balance < 0.0:
			_end(w, "falhou", "O caixa da liga ficou negativo. O cenário acabou, a liga continua.")
			return
	if reached(w):
		_end(w, "ok", "%s: objetivo cumprido em %s." % [String(d["name"]), Fmt.plural(w.week - int(w.scenario.get("start", 0)), "semana", "semanas")])
		return
	if w.week >= int(w.scenario.get("due", 0)):
		_end(w, "falhou", "%s: o prazo acabou. A carreira continua, sem a medalha." % String(d["name"]))


static func reached(w: GameWorld) -> bool:
	var t := w.user_team()
	match id_of(w):
		"vermelho":
			return t.balance >= VERMELHO_CASH
		"promessa":
			# O ranking é o da liga principal (o UFC): o campeão (0) ou do 1º ao 15º, e da casa.
			var f := w.fighter(int(w.scenario.get("fid", -1)))
			if f == null or f.team_id != w.user_team_id:
				return false
			var r := w.rank_of(f)
			return r >= 0 and r <= PROMESSA_TOP and (not Promotions.ready(w) or Promotions.on_roster(w, f))
		"liga":
			return t.reputation >= LIGA_PRESTIGE
	return false


static func _end(w: GameWorld, st: String, text: String) -> void:
	w.scenario["state"] = st
	w.scenario["at"] = w.week
	w.add_news("equipe", text, [], true)
	if st == "ok":
		award(id_of(w), w.week - int(w.scenario.get("start", 0)))


## Quanto falta, em uma linha: "US$ 48 mil de US$ 150 mil", "Fulano é o 12º", "prestígio 41 de 60".
static func progress(w: GameWorld) -> String:
	var t := w.user_team()
	match id_of(w):
		"vermelho":
			return "Caixa: %s de %s" % [Fmt.money(t.balance), Fmt.money(VERMELHO_CASH)]
		"promessa":
			var f := w.fighter(int(w.scenario.get("fid", -1)))
			if f == null or f.retired:
				return "A promessa parou de lutar"
			if f.team_id != w.user_team_id:
				return "%s saiu da equipe" % f.short_name()
			var r := w.rank_of(f)
			return ("%s é campeão" % f.short_name()) if r == 0 else (("%s é o %s do ranking" % [f.short_name(), Fmt.ordinal(r)]) if r > 0 else ("%s ainda é amador" % f.short_name()))
		"liga":
			return "Prestígio: %d de %d" % [int(round(t.reputation)), int(LIGA_PRESTIGE)]
	return ""


## Quanto ainda falta. O ritmo é a média necessária, sem supor renda ou prestígio garantidos.
static func checkpoint(w: GameWorld) -> String:
	if not active(w) or state(w) != "":
		return ""
	if reached(w):
		return I18n.t("Objetivo atingido. Mantenha até a virada da semana.")
	var left := weeks_left(w)
	if left == 0:
		return I18n.t("Última semana do desafio.")
	var t := w.user_team()
	match id_of(w):
		"vermelho":
			var weekly := ceili(maxf(0.0, VERMELHO_CASH - t.balance) / left)
			return I18n.t("Meta de saldo líquido por semana  ·  %s") % Fmt.money(weekly)
		"liga":
			var gap := maxf(0.0, LIGA_PRESTIGE - t.reputation)
			return I18n.t("Faltam %s de prestígio. Evite saldo negativo.") % ("%.1f" % gap).replace(".", ",")
		"promessa":
			var f := w.fighter(int(w.scenario.get("fid", -1)))
			if f == null or f.retired:
				return I18n.t("O atleta encerrou a carreira.")
			if f.team_id != w.user_team_id:
				return I18n.t("Traga o atleta de volta à equipe.")
			if not f.is_pro():
				return I18n.t("Próximo passo  ·  Estreia profissional")
			if Promotions.ready(w) and not Promotions.on_roster(w, f):
				return I18n.t("Próximo passo  ·  Entrar no elenco do %s") % Promotions.top_short()
			var position := w.rank_of(f)
			if position < 0:
				return I18n.t("Próximo passo  ·  Entrar no ranking")
			return I18n.t("Até o top 15  ·  %s") % Fmt.plural(position - PROMESSA_TOP, "posição", "posições")
	return ""


## Uma linha para o Início: o objetivo e o prazo (ou como terminou).
static func line(w: GameWorld) -> String:
	if not active(w):
		return ""
	match state(w):
		"ok":
			return "Medalha conquistada: %s" % String(info(id_of(w)).get("name", ""))
		"falhou":
			return "Cenário encerrado sem a medalha"
	return "%s · faltam %s" % [progress(w), Fmt.plural(weeks_left(w), "semana", "semanas")]


# --- Medalhas (valem para o aparelho) ---------------------------------------------------------

## {id: semanas da melhor marca}.
static func medals() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(MEDALS_PATH) != OK:
		return {}
	var out := {}
	for k: String in cfg.get_section_keys("medalhas") if cfg.has_section("medalhas") else PackedStringArray():
		out[k] = int(cfg.get_value("medalhas", k, 0))
	return out


static func award(id: String, weeks: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(MEDALS_PATH)
	var best := int(cfg.get_value("medalhas", id, 0))
	if best <= 0 or weeks < best:
		cfg.set_value("medalhas", id, weeks)
		cfg.save(MEDALS_PATH)
