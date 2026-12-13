class_name FightTells
extends RefCounted
## Leitura do adversário: cada lutador tem até três tendências que saem dos atributos dele
## (o ponto fraco bem abaixo da média dele, a arma bem acima). O plano que responde a uma
## tendência rende um pouco a mais no motor (`effects`, somado em `FightEngine._at`): é isso que
## faz o plano premiar quem lê o adversário. O olheiro mostra as tendências na noite da luta
## (`known`), e o técnico do jogador acerta a resposta conforme a qualidade dele (`coach_plan`).
## Nada aqui gasta sorteio: o mesmo lutador tem sempre as mesmas tendências.

## [id, atributo, fraqueza (true) ou arma (false), nome, dica]
const LIST := [
	["gas", "cardio", true, "Cansa no fim da luta", "Ritmo alto cobra isso."],
	["tdd", "def_queda", true, "Defende mal a queda", "Levar ao chão."],
	["guard", "defesa", true, "Entra de guarda aberta", "O contragolpe pune."],
	["chin", "queixo", true, "Queixo duvidoso", "Mirar a cabeça."],
	["legs", "movimentacao", true, "Base pesada, perna da frente exposta", "Chutar as pernas."],
	["clinch", "clinch", true, "Sofre no clinch", "Distância curta, colar na grade."],
	["bottom", "por_baixo", true, "Não sabe sair de baixo", "Derrubar e controlar ou bater por cima."],
	["power", "potencia", false, "Mão pesada", "Postura cautelosa ou distância longa."],
	["subs", "finalizacao", false, "Finaliza de qualquer posição", "Ficar em pé ou controlar por cima."],
	["kicks", "chutes", false, "Chuta muito de longe", "Encurtar a distância."],
	["wrestle", "queda", false, "Derruba bem", "Só em pé, defendendo a queda."],
]
const BASE := ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa", "queda", "def_queda",
	"por_cima", "por_baixo", "finalizacao", "def_finalizacao", "cardio", "queixo"]
## Distância da média do próprio lutador para virar tendência.
const WEAK_GAP := 5.0
const STRONG_GAP := 6.0
const MAX := 3
## Peso das respostas (calibrado em tools/plan_read_probe.gd): o ganho próprio de cada uma e um
## ganho geral em todos os atributos menos o queixo (como a forma do dia), chave "*".
static var gain_k := 1.0
static var general := 4.0


## As tendências do lutador (ids), da mais marcada para a menos.
static func of(f: Fighter) -> Array:
	if f == null:
		return []
	var mean := 0.0
	for k: String in BASE:
		mean += f.a(k)
	mean /= BASE.size()
	var rows: Array = []
	for t: Array in LIST:
		var v := f.a(String(t[1]))
		var gap := (mean - v - WEAK_GAP) if bool(t[2]) else (v - mean - STRONG_GAP)
		rows.append([String(t[0]), gap])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]) or (float(a[1]) == float(b[1]) and String(a[0]) < String(b[0])))
	var out: Array = []
	for r: Array in rows.slice(0, MAX):
		if float(r[1]) > 0.0:
			out.append(String(r[0]))
	# Até o lutador mais completo tem um jeito: a tendência mais marcada dele, mesmo que leve.
	if out.is_empty() and not rows.is_empty():
		out.append(String(rows[0][0]))
	return out


static func info(id: String) -> Array:
	for t: Array in LIST:
		if String(t[0]) == id:
			return t
	return []


static func name_of(id: String) -> String:
	var t := info(id)
	return String(t[3]) if not t.is_empty() else id


static func hint_of(id: String) -> String:
	var t := info(id)
	return String(t[4]) if not t.is_empty() else ""


## O plano responde a essa tendência do adversário?
static func answered(id: String, plan: Dictionary) -> bool:
	if plan.is_empty():
		return false
	match id:
		"gas":
			return int(plan.get("ritmo", 1)) == 2
		"tdd":
			return int(plan.get("jogo", 1)) == 2
		"guard":
			return int(plan.get("contra", 0)) == 1
		"chin":
			return int(plan.get("alvo", 0)) == 1
		"legs":
			return int(plan.get("alvo", 0)) == 3
		"clinch":
			return int(plan.get("distancia", 1)) == 2
		"bottom":
			return int(plan.get("jogo", 1)) == 2 and int(plan.get("por_cima", 0)) in [0, 2]
		"power":
			return int(plan.get("postura", 1)) == 0 or int(plan.get("distancia", 1)) == 0
		"subs":
			return int(plan.get("jogo", 1)) == 0 or int(plan.get("por_cima", 0)) == 2
		"kicks":
			return int(plan.get("distancia", 1)) == 2
		"wrestle":
			return int(plan.get("jogo", 1)) == 0
	return false


## O que a resposta rende: [atributos de quem respondeu, atributos do adversário].
static func gain(id: String) -> Array:
	match id:
		"gas":
			return [{}, {"cardio": -7.0}]
		"tdd":
			return [{"queda": 7.0}, {}]
		"guard":
			return [{"maos": 5.0, "velocidade": 3.0}, {}]
		"chin":
			return [{"potencia": 6.0}, {}]
		"legs":
			return [{"chutes": 7.0}, {}]
		"clinch":
			return [{"clinch": 7.0}, {}]
		"bottom":
			return [{"por_cima": 7.0}, {}]
		"power":
			return [{"defesa": 6.0}, {}]
		"subs":
			return [{"def_finalizacao": 4.0}, {}]
		"kicks":
			return [{"clinch": 4.0, "defesa": 3.0}, {}]
		"wrestle":
			return [{"def_queda": 7.0}, {}]
	return [{}, {}]


## Ajustes de atributo dos dois lados pelos planos e tendências da luta: [lado 0, lado 1].
static func effects(plans: Array, tells: Array) -> Array:
	var out := [{}, {}]
	for i in 2:
		var plan: Dictionary = plans[i] if i < plans.size() else {}
		var theirs: Array = tells[1 - i] if 1 - i < tells.size() else []
		for id: String in theirs:
			if not answered(id, plan):
				continue
			var g := gain(id)
			out[i]["*"] = float(out[i].get("*", 0.0)) + general
			for k: String in g[0]:
				out[i][k] = float(out[i].get(k, 0.0)) + float(g[0][k]) * gain_k
			for k: String in g[1]:
				out[1 - i][k] = float(out[1 - i].get(k, 0.0)) + float(g[1][k]) * gain_k
	return out


## Muda o plano para responder à tendência (o que o jogador faria ao ler a dica).
static func apply(id: String, plan: Dictionary) -> void:
	match id:
		"gas":
			plan["ritmo"] = 2
		"tdd":
			plan["jogo"] = 2
		"guard":
			plan["contra"] = 1
		"chin":
			plan["alvo"] = 1
		"legs":
			plan["alvo"] = 3
		"clinch", "kicks":
			plan["distancia"] = 2
		"bottom":
			plan["jogo"] = 2
			if int(plan.get("por_cima", 0)) not in [0, 2]:
				plan["por_cima"] = 2
		"power":
			plan["postura"] = 0
		"subs":
			if int(plan.get("jogo", 1)) == 2:
				plan["por_cima"] = 2
			else:
				plan["jogo"] = 0
		"wrestle":
			plan["jogo"] = 0


## Quantas tendências do adversário o jogador enxerga: uma sempre (a fita das lutas), mais uma
## com olheiro razoável e todas com um bom.
static func known(w: GameWorld) -> int:
	var q := Scouting.quality(w)
	return 1 + (1 if q >= 25.0 else 0) + (1 if q >= 55.0 else 0)


## O plano do técnico: o de sempre (`FightPlan.suggest`) e, para cada tendência do adversário,
## a resposta com chance pela qualidade do técnico (sem sorteio: o mesmo técnico, a mesma luta,
## a mesma sugestão). Um técnico bom acerta metade; quem lê a ficha e responde a tudo vai mais
## longe (tools/plan_read_probe.gd: sugerido 48%, técnico médio 53%, lê tudo 64%).
static func coach_plan(w: GameWorld, me: Fighter, opp: Fighter, b: Bout = null) -> Dictionary:
	var team := w.team(me.team_id) if w != null else null
	var q := team.staff_quality("striking") if team != null else 30.0
	var p := plan_for(me, opp, q, b.id if b != null else opp.id)
	if b != null and w != null and not opp.history.is_empty():
		var report := FightStudy.tape(w, opp, me.id)
		if report.style != "":
			var studied := Camp.focus_of(w, me, b) == "plano"
			var depth := Camp.points(w, me, b) * (0.007 if studied else 0.002)
			var read := q * 0.004 + depth + (0.28 if report.rematch != "" else 0.0)
			var roll := float(absi(hash([me.id, opp.id, b.id, "video"])) % 1000) / 1000.0
			if roll < read:
				FightStudy.prepare(p, me, report)
	return p


## O plano de um técnico de qualidade `q` (0 a 100). `salt` muda o sorteio fixo de luta para luta.
static func plan_for(me: Fighter, opp: Fighter, q: float, salt: int) -> Dictionary:
	var p := FightPlan.suggest(me, opp)
	var chance := clampf(q / 160.0, 0.05, 0.7)
	for id: String in of(opp):
		var roll := float(absi(hash([me.id, opp.id, salt, id, "tecnico"])) % 1000) / 1000.0
		if roll < chance:
			apply(id, p)
	return p


## O plano de quem leu tudo: a sugestão de sempre com a resposta a cada tendência do adversário.
static func full_read(me: Fighter, opp: Fighter) -> Dictionary:
	var p := FightPlan.suggest(me, opp)
	for id: String in of(opp):
		apply(id, p)
	return p
