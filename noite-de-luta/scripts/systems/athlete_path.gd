extends RefCounted
## A trajetória do atleta já lida: as lutas uma a uma, os campeonatos de amador, o que mudou em cada atributo e por quê,
## e a caça: quem está logo à frente dele em cada conta, na academia, na categoria, no mundo e na história.
##
## Nada aqui sorteia nem mexe no mundo. Só `week` grava, em `w.athlete.caca`, as contas da última luta, para o técnico
## saber quem ficou para trás.

const Am := preload("res://scripts/systems/amateur_circuit.gd")
const People := preload("res://scripts/systems/athlete_people.gd")

const YEAR := 52
## O que se conta: [chave, nome, um, vários]. Os nomes entram na frase do que falta.
const COUNTS := [
	["v", "Vitórias", "vitória", "vitórias"],
	["ko", "Nocautes", "nocaute", "nocautes"],
	["sub", "Finalizações", "finalização", "finalizações"],
	["seq", "Sequência de vitórias", "vitória seguida", "vitórias seguidas"],
	["cint", "Cinturões", "cinturão", "cinturões"],
	["def", "Defesas de cinturão", "defesa", "defesas"],
]
## De perto para longe. O degrau só muda quando ele é o primeiro do anterior.
const SCOPES := ["casa", "cat", "ativa", "todos"]
const WHERE := {"casa": "na academia", "cat": "na categoria", "ativa": "entre quem ainda luta", "todos": "na história"}
const GROUPS := [
	["Em pé", ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa"]],
	["Na luta agarrada", ["queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "def_finalizacao"]],
	["Corpo e cabeça", ["forca", "velocidade", "cardio", "queixo", "coracao", "qi"]],
]
const BY := {"treino": "no treino", "camp": "nos camps", "luta": "nas lutas", "idade": "pela idade", "sequela": "pelas sequelas", "lesao": "pelas lesões", "editor": "no editor"}
const PASSED := [
	"Viu a conta? Você passou #n em #c #o. Já são #v.",
	"#n ficou para trás: #v em #c #o. Próximo.",
	"Anotei aqui: #v em #c. Agora é #n quem corre atrás de você #o.",
]


# --- Lutas --------------------------------------------------------------------------------------

## As lutas de profissional, da mais nova para a mais antiga: linhas do `CareerLog`.
static func fights(w: GameWorld, f: Fighter) -> Array:
	var rows: Array = (CareerLog.of(w, f).rows as Array).duplicate()
	rows.reverse()
	return rows


## Os campeonatos de amador, do mais novo para o mais antigo.
static func cups(w: GameWorld) -> Array:
	var rows: Array = (Am.state(w).get("log", []) as Array).duplicate()
	rows.reverse()
	return rows


## [vitórias, derrotas] no amador que o jogo viu.
static func cup_record(w: GameWorld) -> Array:
	var out := [0, 0]
	for c: Dictionary in cups(w):
		for x: Array in c.f:
			out[0 if bool(x[3]) else 1] += 1
	return out


## Como acabou, com a primeira letra grande: "Nocaute (chute alto), 2º round".
static func how(h: Dictionary) -> String:
	# A mesma leitura de `FightKit.result_text_hist`, que é de tela e não entra aqui.
	var t := String(h.get("detail", ""))
	if t == "":
		t = String(h.get("method", ""))
	if not Bout.full_time(h):
		t += ", %dº round" % int(h.get("round", 1))
	t = I18n.t(t)
	return t.substr(0, 1).to_upper() + t.substr(1)


## O momento dele em uma frase.
static func form(w: GameWorld, f: Fighter) -> String:
	var log := CareerLog.of(w, f)
	var run := int(log.get("run", 0))
	if f.fights() == 0:
		return I18n.t("Ainda não estreou como profissional")
	if f.retired:
		return I18n.t("Carreira encerrada")
	if f.fights() > 1 and bool(log.get("clean", false)) and int(f.record.l) == 0 and int(f.record.get("d", 0)) == 0:
		return Pedidos.gender(f, I18n.t("{Invicto|Invicta}"))
	if run >= 2:
		return I18n.t("%d vitórias seguidas") % run
	if run <= -2:
		return I18n.t("%d derrotas seguidas") % -run
	return I18n.t("Vem de vitória") if run == 1 else (I18n.t("Vem de derrota") if run == -1 else I18n.t("Vem de empate"))


# --- Evolução -----------------------------------------------------------------------------------

## A curva de um atributo: [[semana, valor], ...], com o valor de hoje no fim.
static func curve(w: GameWorld, f: Fighter, key: String) -> Array:
	var out: Array = []
	for row: Array in w.athlete.get("trail", []):
		out.append([int(row[0]), float((row[1] as Dictionary).get(key, f.a(key)))])
	if out.is_empty():
		out.append([int(w.athlete.get("start", w.week)), float((w.athlete.get("attrs", {}) as Dictionary).get(key, f.a(key)))])
	if int((out.back() as Array)[0]) < w.week:
		out.append([w.week, f.a(key)])
	else:
		(out.back() as Array)[1] = f.a(key)
	return out


## Quanto mudou no último ano, ou desde o começo para quem chegou há menos.
static func gain(w: GameWorld, f: Fighter, key: String) -> int:
	var line := curve(w, f, key)
	var was := float((line[0] as Array)[1])
	for p: Array in line:
		if int(p[0]) <= w.week - YEAR:
			was = float(p[1])
	return roundi(f.a(key)) - roundi(was)


## O que mais mexeu nele no último ano: a causa, ou "".
static func cause(w: GameWorld, f: Fighter, key: String, up: bool) -> String:
	var sums := {}
	for e: Array in f.alog:
		if int(e[0]) < w.week - YEAR or String(e[1]) != key or (float(e[2]) > 0.0) != up:
			continue
		sums[String(e[3])] = float(sums.get(String(e[3]), 0.0)) + absf(float(e[2]))
	var best := ""
	for c: String in sums:
		if best == "" or float(sums[c]) > float(sums[best]):
			best = c
	return best


## "Subiu 6 pontos em um ano, a maior parte no treino."
static func growth_text(w: GameWorld, f: Fighter, key: String) -> String:
	var n := gain(w, f, key)
	var since := w.week - int((curve(w, f, key)[0] as Array)[0])
	var span := I18n.t("em um ano") if since >= YEAR else I18n.t("desde o começo")
	if n == 0:
		return I18n.t("Está no mesmo lugar há um ano.") if since >= YEAR else I18n.t("Ainda não mudou.")
	var why := cause(w, f, key, n > 0)
	var out := ((I18n.t("Subiu %s %s") if n > 0 else I18n.t("Caiu %s %s")) % [Fmt.plural(absi(n), "ponto", "pontos"), span])
	return out + (", " + I18n.t(String(BY[why])) if BY.has(why) else "") + "."


## Os três mais altos e os três mais baixos: {atributo: "forte" | "fraco"}.
static func edges(f: Fighter) -> Dictionary:
	var keys: Array = Fighter.ATTRS.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b) if f.a(a) != f.a(b) else a < b)
	var out := {}
	for i in 3:
		out[keys[i]] = "forte"
		out[keys[keys.size() - 1 - i]] = "fraco"
	return out


# --- A caça -------------------------------------------------------------------------------------

static func count_of(w: GameWorld, f: Fighter, k: String) -> int:
	match k:
		"v":
			return int(f.record.w)
		"ko":
			return int(f.record.get("ko_w", 0))
		"sub":
			return int(f.record.get("sub_w", 0))
		"seq":
			return streak(w, f)
		"cint":
			return f.titles_won
		"def":
			return f.title_defenses
	return 0


static var _runs := {}


## A maior sequência da carreira inteira, com as lutas de antes do jogo. Só muda quando ele luta.
static func streak(w: GameWorld, f: Fighter) -> int:
	var key := "%d:%d:%d" % [w.get_instance_id(), f.fights(), f.history.size()]
	var hit: Array = _runs.get(f.id, ["", 0])
	if String(hit[0]) == key:
		return hit[1]
	var best := 0
	var run := 0
	for h: Dictionary in PastFights.of(w, f) + f.history:
		if String(h.get("res", "")) == "V":
			run += 1
			best = maxi(best, run)
		elif String(h.get("res", "")) in ["D", "E"]:
			run = 0
	_runs[f.id] = [key, best]
	return best


static func _pool(w: GameWorld, f: Fighter, scope: String) -> Array:
	var out: Array = w.fighters.values()
	if scope == "casa":
		# A casa é a academia onde ele treina; a equipe dele no mundo leva só o nome dele.
		var t: Team = load("res://scripts/systems/gym_day.gd").home(w)
		out = w.team_fighters(t.id) if t != null else []
	return out.filter(func(x: Fighter) -> bool:
		if x == f or not x.is_pro() or x.is_female() != f.is_female():
			return false
		match scope:
			"cat":
				return not x.retired and x.division == f.division
			"ativa", "casa":
				return not x.retired
		return true)


## Quem vem logo à frente em cada conta: [{"k","name","mine","goal","who": Fighter,"scope","place","tie"}]. `who` nulo quer
## dizer que ninguém em `scope` tem mais; `tie`, que alguém tem o mesmo.
static func hunts(w: GameWorld, f: Fighter) -> Array:
	var pools := {}
	for s: String in SCOPES:
		pools[s] = _pool(w, f, s)
	var out: Array = []
	for row: Array in COUNTS:
		var k := String(row[0])
		var mine := count_of(w, f, k)
		if k == "def" and f.titles_won == 0 and mine == 0:
			continue
		var hit := {"k": k, "name": row[1], "one": row[2], "many": row[3], "mine": mine, "goal": mine, "who": null, "scope": "todos", "place": 1, "tie": false}
		# A sequência pede a carreira inteira de cada um: fica na academia e na categoria.
		for s: String in SCOPES.slice(0, 2) if k == "seq" else SCOPES:
			hit["scope"] = s
			var near: Fighter = null
			var goal := 0
			var ahead := 0
			for x: Fighter in pools[s]:
				var v := count_of(w, x, k)
				if v <= mine:
					hit["tie"] = bool(hit.tie) or v == mine
					continue
				ahead += 1
				if near == null or v < goal or (v == goal and x.popularity > near.popularity):
					near = x
					goal = v
			if near != null:
				hit.merge({"goal": goal, "who": near, "scope": s, "place": ahead + 1}, true)
				break
		if hit.who == null and mine == 0:
			continue
		out.append(hit)
	return out


## Quanto falta, em palavras: "Falta 1 nocaute para alcançar Silva na academia".
static func hunt_text(h: Dictionary) -> String:
	if h.who == null:
		return I18n.t("Ninguém tem mais") if bool(h.tie) or String(h.scope) != "todos" else I18n.t("O recorde é seu")
	var n := int(h.goal) - int(h.mine)
	return (I18n.t("Falta %s para alcançar %s") if n == 1 else I18n.t("Faltam %s para alcançar %s")) % [Fmt.plural(n, String(h.one), String(h.many)), (h.who as Fighter).display_name()]


static func where(h: Dictionary) -> String:
	return I18n.t(String(WHERE[h.scope]))


## Recordes oficiais da liga que ele já persegue de perto: [{"def","mine","goal","name","fid"}], do mais perto ao mais longe.
static func book(w: GameWorld, f: Fighter, most := 3) -> Array:
	if not RecordBook.applies(w):
		return []
	var out: Array = []
	for d: Dictionary in RecordBook.defs():
		if RecordBook.lower_wins(d):
			continue
		var mine := RecordBook.value(w, f, d)
		if mine <= 0:
			continue
		var rows := RecordBook.rows(w, d)
		if rows.is_empty():
			continue
		var top: Dictionary = rows[0]
		out.append({"def": d, "mine": mine, "goal": int(top.value), "name": String(top.name), "fid": int(top.fid)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.mine) / float(a.goal) > float(b.mine) / float(b.goal))
	return out.slice(0, most)


## Depois de cada luta: quem ele acabou de passar na academia ou na categoria. Devolve [fala, mais] ou [].
static func week(w: GameWorld, f: Fighter) -> Array:
	var old: Dictionary = w.athlete.get("caca", {})
	if int(old.get("n", -1)) == f.history.size():
		return []
	var now := {"n": f.history.size()}
	for row: Array in COUNTS:
		now[row[0]] = count_of(w, f, String(row[0]))
	w.athlete["caca"] = now
	if old.is_empty() or not f.is_pro():
		return []
	var best := {}
	for row: Array in COUNTS:
		var k := String(row[0])
		var was := int(old.get(k, 0))
		var mine := int(now[k])
		if mine <= was or mine < 3:
			continue
		for s: String in ["cat", "casa"]:
			for x: Fighter in _pool(w, f, s):
				var v := count_of(w, x, k)
				if v < was or v >= mine:
					continue
				var weight := x.popularity + (30.0 if s == "casa" else 0.0) + v * 2.0
				if best.is_empty() or weight > float(best.weight):
					best = {"weight": weight, "x": x, "k": k, "row": row, "v": mine, "s": s}
	if best.is_empty():
		return []
	var r := hash([w.seed, w.week, "caca", f.id])
	return [PASSED[absi(r) % PASSED.size()], {"n": (best.x as Fighter).display_name(), "c": I18n.t(String(best.row[3])), "o": I18n.t(String(WHERE[best.s])), "v": str(int(best.v))}]
