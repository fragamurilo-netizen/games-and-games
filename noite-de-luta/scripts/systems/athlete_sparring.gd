extends RefCounted
## O sparring da carreira: com quem ele sobe no octógono da academia, o que cada um veio fazer, a força da mão e o que fica
## depois do gongo. O round em si é de `fight_training.gd`; aqui mora a escolha, a fila de parceiros e a conta.
const Day := preload("res://scripts/systems/gym_day.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Talk := preload("res://scripts/systems/athlete_talk.gd")

## Peso da mão em cada força do camp (leve, vivo, guerra). Abaixo de 0,70 ninguém cai.
const FORCE := [0.34, 0.55, 0.90]
## Cada treino: nome, o que acontece, o que o parceiro faz, rounds, segundos, sessão que gasta na semana, o que ele ganha e
## as metas de um round ([contagem, número]).
const JOBS := {
	"rival": {"n": "Fazer o %s", "say": "%s imita o seu adversário: a base, as armas e a distância dele.", "beh": "livre", "r": 3, "s": 90.0, "day": "sparring",
		"gain": {"qi": 0.40, "defesa": 0.35, "movimentacao": 0.25}, "goals": [["slipped", 4], ["head", 7]], "k": 1.55},
	"jab": {"n": "Só jab", "say": "Uma mão só para os dois. Ganha quem acha a distância primeiro.", "beh": "jab", "r": 2, "s": 90.0, "day": "sparring",
		"gain": {"maos": 0.40, "defesa": 0.35, "movimentacao": 0.25}, "goals": [["jab", 9], ["slipped", 4]], "k": 1.25, "of": "pe"},
	"boxe": {"n": "Só boxe", "say": "Sem chute e sem queda. Três golpes e sai.", "beh": "boxe", "r": 2, "s": 90.0, "day": "sparring",
		"gain": {"maos": 0.50, "defesa": 0.50}, "goals": [["combo3", 3], ["slipped", 4]], "k": 1.3, "of": "pe"},
	"chutes": {"n": "Chute contra chute", "say": "O parceiro chuta de longe. Bloqueie e devolva na perna.", "beh": "chutes", "r": 2, "s": 90.0, "day": "sparring",
		"gain": {"chutes": 0.55, "defesa": 0.45}, "goals": [["legs", 5], ["blocked", 4]], "k": 1.3, "of": "pe"},
	"quedas": {"n": "Defender a queda", "say": "O parceiro só quer as suas pernas. Fique de pé e faça ele pagar a entrada.", "beh": "quedas", "r": 2, "s": 90.0, "day": "queda",
		"gain": {"def_queda": 0.65, "maos": 0.15, "cardio": 0.20}, "goals": [["stuffed", 3], ["head", 7]], "k": 1.3, "of": "luta"},
	"clinch": {"n": "Briga na grade", "say": "Peito com peito. Quem descansa, perde a posição.", "beh": "clinch", "r": 2, "s": 90.0, "day": "queda",
		"gain": {"clinch": 0.60, "forca": 0.20, "cardio": 0.20}, "goals": [["control", 10], ["body", 4]], "k": 1.3, "of": "luta"},
	"por_cima": {"n": "Sair de baixo", "say": "Começa com o parceiro por cima. Saiu, começa de novo.", "beh": "por_cima", "r": 2, "s": 90.0, "day": "chao",
		"gain": {"por_baixo": 0.55, "def_finalizacao": 0.45}, "goals": [["escape", 3]], "k": 1.3, "of": "chao"},
	"por_baixo": {"n": "Segurar por cima", "say": "Começa por cima. Passe, bata e procure a finalização.", "beh": "por_baixo", "r": 2, "s": 90.0, "day": "chao",
		"gain": {"por_cima": 0.55, "finalizacao": 0.45}, "goals": [["control", 45], ["sub_att", 1]], "k": 1.3, "of": "chao"},
	"fila": {"n": "Tubarões", "say": "Cinco rounds de um minuto. Cada round entra um descansado, e você não sai.", "beh": "livre", "r": 1, "s": 60.0, "day": "sparring",
		"gain": {"cardio": 0.55, "defesa": 0.25, "qi": 0.20}, "goals": [], "k": 1.6, "len": 5, "tire": 0.13},
	"rei": {"n": "Rei do tatame", "say": "Ganhou o round, fica. Perdeu, sai. Cada um que entra é melhor do que o anterior.", "beh": "livre", "r": 1, "s": 60.0, "day": "sparring",
		"gain": {"maos": 0.25, "defesa": 0.30, "qi": 0.25, "cardio": 0.20}, "goals": [], "k": 1.35, "len": 99, "tire": 0.07},
}
const QUEUES := ["fila", "rei"]
const GOALS := {"escape": "Sair de baixo %d vezes"}
## Menos do que isto de round não conta como treino.
const MIN_S := 20.0


static func state(w: GameWorld) -> Dictionary:
	if not w.athlete.has("sp"):
		w.athlete["sp"] = {"rei": 0, "vez": {}}
	return w.athlete["sp"]


# --- Com quem ------------------------------------------------------------------------------------

## Os parceiros de hoje, do mais parecido com o próximo adversário para o menos. Casa vazia recebe gente de fora.
static func mates(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var s := Rt.state(w, f)
	for r: Dictionary in Rt.partners(w, f):
		# Quem cobra só aparece se já foi contratado na tela do camp.
		if float(r.cost) <= 0.0 or int(s.partner) == (r.f as Fighter).id:
			out.append(r.f)
	if out.size() < 3:
		var near := w.in_division(f.division).filter(func(o: Fighter) -> bool:
			return o.id != f.id and not o.retired and o.bout_id < 0 and o.sex == f.sex and Camp.contact_ok(o) and not out.has(o) and absf(o.level() - f.level()) < 9.0)
		near.sort_custom(func(a: Fighter, b: Fighter) -> bool: return _far(w, f, a) < _far(w, f, b))
		out.append_array(near.slice(0, 4 - out.size()))
	return out


static func _far(w: GameWorld, f: Fighter, o: Fighter) -> float:
	return absf(o.level() - f.level()) + (0.0 if o.nation == f.nation else 12.0) + float(absi(hash([w.seed, w.week, o.id])) % 100) * 0.03


## A fila do tatame: do mais fraco ao mais forte. Acabou a turma, ela volta mais descansada e mais esperta.
static func queue(w: GameWorld, f: Fighter) -> Array:
	var out := mates(w, f)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() < b.level())
	return out


## O parceiro fazendo o papel do adversário: a guarda, a escola, as armas e o desenho do jogo dele, com o corpo e o tamanho
## de habilidade de quem está ajudando.
static func mimic(mate: Fighter, opp: Fighter) -> Fighter:
	var m := Fighter.from_dict(mate.to_dict().duplicate(true))
	m.base = opp.base
	m.base2 = opp.base2
	m.southpaw = opp.southpaw
	var shift := mate.level() - opp.level()
	for k: String in Fighter.ATTRS:
		if k not in ["queixo", "coracao"]:
			m.attrs[k] = clampf(lerpf(mate.a(k), opp.a(k) + shift, 0.65), 20.0, 97.0)
	var card := OwnStyle.card(opp)
	var game := {"pe": String(card.get("pe", ""))}
	var arms: Array = card.get("armas", [])
	for i in mini(StrikesDesign.ARMS, arms.size()):
		game["arma%d" % (i + 1)] = String(arms[i])
	m.vida[StrikesDesign.KEY] = game
	return m


# --- O que fazer hoje ------------------------------------------------------------------------------

## Os treinos de hoje, com o que o técnico escolheu na frente. `first` é o que a pessoa veio fazer.
static func jobs(w: GameWorld, f: Fighter, first := "") -> Array:
	var out: Array = []
	var opp := Rt.rival(w, f, Rt.bout(w, f))
	if opp != null:
		out.append("rival")
	for side: String in ["pe", "luta", "chao"]:
		var k := _pick(w, f, opp, side)
		if k != "":
			out.append(k)
	out.append_array(QUEUES)
	if first != "" and JOBS.has(first):
		out.erase(first)
		out.push_front(first)
	elif first in ["queda", "chao"]:
		var want := out.filter(func(k: String) -> bool: return String(JOBS[k].day) == first)
		for k: String in want:
			out.erase(k)
			out.push_front(k)
	return out


## O treino daquele lado que mais falta a ele: o ponto fraco conta, a arma do adversário conta mais, e o da semana passada
## dá a vez a outro.
static func _pick(w: GameWorld, f: Fighter, opp: Fighter, side: String) -> String:
	var best := ""
	var top := -INF
	for k: String in JOBS:
		if String(JOBS[k].get("of", "")) != side:
			continue
		var need := 0.0
		for a: String in JOBS[k].gain:
			need += (70.0 - f.a(a)) * float(JOBS[k].gain[a])
		if opp != null:
			need += {"quedas": opp.a("queda") - 60.0, "por_cima": opp.a("por_cima") - 60.0, "chutes": opp.a("chutes") - 60.0, "boxe": opp.a("maos") - 62.0, "clinch": opp.a("clinch") - 62.0}.get(k, -4.0)
		need -= 30.0 if int((state(w).vez as Dictionary).get(k, -9)) >= w.week - 1 else 0.0
		if need > top:
			top = need
			best = k
	return best


static func job_name(w: GameWorld, f: Fighter, k: String) -> String:
	if k == "rival":
		var opp := Rt.rival(w, f, Rt.bout(w, f))
		return I18n.t(String(JOBS[k].n)) % (opp.short_name() if opp != null else "")
	return I18n.t(String(JOBS[k].n))


static func blocked(w: GameWorld, f: Fighter, k: String) -> String:
	if f.retired:
		return I18n.t("A carreira terminou.")
	return Day.blocked(w, f, String(JOBS[k].day))


static func hit(w: GameWorld, f: Fighter) -> int:
	return clampi(int(Rt.state(w, f).hit), 0, 2)


## As opções do round número `i` (0 no primeiro) contra `mate`. `done` recebe o resumo.
static func round_of(w: GameWorld, f: Fighter, k: String, mate: Fighter, i: int, level: int, house: Dictionary, done: Callable) -> Dictionary:
	var job: Dictionary = JOBS[k]
	var opp := Rt.rival(w, f, Rt.bout(w, f))
	var goals: Array = []
	for g: Array in job.goals:
		var n := int(g[1]) * int(job.r)
		var row := {"k": g[0], "n": n}
		if GOALS.has(g[0]):
			row["t"] = I18n.t(String(GOALS[g[0]])) % n
		goals.append(row)
	var out := {"behavior": job.beh, "rounds": job.r, "round_s": job.s, "intensity": FORCE[hit(w, f)], "goals": goals, "gym": house, "done": done, "adapt": k not in QUEUES,
		"level": clampi(level + (i / 2 if k == "rei" else 0), 0, 4), "mate_as": mimic(mate, opp) if k == "rival" and opp != null else mate}
	if k in QUEUES:
		out["start"] = {"st": [maxf(0.42, 1.0 - float(job.tire) * i), 1.0]}
		out["one"] = true
	return out


# --- Depois do gongo --------------------------------------------------------------------------------

## Quem levou o round, na conta do tatame: golpe certo, queda, quem bateu e quem mandou na posição.
static func tally(r: Dictionary, side: int) -> float:
	var held: Array = r.control_s
	var down := 20.0 if bool(r.knockout) and int(r.get("winner", -1)) == side else 0.0
	return float(r.landed[side]) + 4.0 * float(r.takedowns[side]) + 9.0 * float(r.taps[side]) + float(held[side]) / 6.0 + down


static func won(r: Dictionary) -> bool:
	return tally(r, 0) > tally(r, 1)


## Nota de 0 a 1 do treino inteiro.
static func grade(k: String, all: Array, planned: int) -> float:
	if all.is_empty():
		return 0.0
	var mine := 0.0
	var his := 0.0
	var done := 0.0
	var asked := 0.0
	var met := 0.0
	var goals := 0.0
	var wins := 0
	for r: Dictionary in all:
		mine += tally(r, 0)
		his += tally(r, 1)
		done += float(r.calls[0])
		asked += float(r.calls[1])
		for g: Dictionary in r.goals:
			goals += 1.0
			met += 1.0 if bool(g.ok) else clampf(float(g.at) / maxf(1.0, float(g.n)), 0.0, 1.0) * 0.5
		wins += 1 if won(r) else 0
	var duel := smoothstep(0.22, 0.78, mine / maxf(1.0, mine + his))
	var heard := done / maxf(1.0, asked)
	if k == "rei":
		return clampf(0.24 + 0.13 * wins + 0.10 * heard, 0.0, 1.0)
	if k == "fila":
		return clampf(0.12 + 0.11 * all.size() + 0.20 * duel + 0.05 * wins, 0.0, 1.0) * clampf(float(all.size()) / planned, 0.3, 1.0)
	return clampf(0.14 + 0.36 * met / maxf(1.0, goals) + 0.16 * heard + 0.38 * duel, 0.0, 1.0)


## Fecha o treino: o que ele aprendeu, o que doeu e o que o parceiro achou. `faced` traz os parceiros na ordem.
static func close(w: GameWorld, f: Fighter, k: String, faced: Array, all: Array) -> Dictionary:
	var job: Dictionary = JOBS[k]
	var secs := 0.0
	var points := 0
	var taken := 0.0
	var streak := 0
	var study := 0
	var now := Arms.studying(w, f)
	for r: Dictionary in all:
		secs += float(r.seconds)
		points += int(r.points)
		taken += float(r.taken.get("head", 0)) + 0.5 * float(r.taken.get("body", 0)) + 0.5 * float(r.taken.get("legs", 0))
		streak += 1 if won(r) else 0
		if not now.is_empty():
			study += int((r.by as Dictionary).get(String(now.k), 0))
	if secs < MIN_S:
		return {}
	var force := hit(w, f)
	var full := float(job.r) * float(job.s) * (int(job.len) if k == "fila" else 1)
	var k2: float = float(job.k) * lerpf(0.5, 1.0, clampf(secs / full, 0.0, 1.0)) * float([0.88, 1.0, 1.14][force])
	var extra := {"k": k2, "gain": job.gain, "study": study}
	if k == "rei":
		extra["points"] = points
		extra["board"] = "sparring"
	var out := Day.finish(w, f, String(job.day), grade(k, all, int(job.get("len", 1))), extra)
	(state(w).vez as Dictionary)[k] = w.week
	out["secs"] = secs
	out["streak"] = streak
	out["lines"] = []
	var said: Array = out.lines
	var fell: bool = all.any(func(r: Dictionary) -> bool: return bool(r.knockout) and int(r.get("winner", -1)) == 1)
	var dropped: bool = all.any(func(r: Dictionary) -> bool: return bool(r.knockout) and int(r.get("winner", -1)) == 0)
	# A cabeça que levou na mão pesada cobra no resto da semana.
	var toll := minf(9.0, taken * FORCE[force] * 0.16) + (16.0 if fell else 0.0)
	if f.condition > 35.0:
		f.condition = maxf(35.0, f.condition - toll)
	if fell:
		said.append(I18n.t("Nocaute no treino. O corpo vai cobrar a semana inteira."))
	elif toll >= 6.0:
		said.append(I18n.t("Levou muito golpe. Amanhã vai doer."))
	for i in faced.size():
		var m: Fighter = faced[i]
		var row := Talk.mate_row(w, m)
		if dropped and i == faced.size() - 1:
			People.feel(w, row, -9.0, I18n.t("Nocaute no treino"))
			m.condition = maxf(40.0, m.condition - 14.0)
			said.append(I18n.t("%s saiu apagado. A turma não gostou.") % m.short_name())
		else:
			People.feel(w, row, 1.6 if force < 2 else 0.4, I18n.t("Round no tatame"))
	if k == "rei" and streak > int(state(w).rei):
		out["crown"] = int(state(w).rei)
		state(w)["rei"] = streak
	if k == "rival" and float(out.score) >= 0.5:
		# Quem já viu o jogo dele por três rounds chega sabendo de onde vem.
		var g := Rt.state(w, f)
		if g.has("read"):
			g["read"] = minf(100.0, float(g.read) + 6.0 * float(out.score))
	var hurt := _worst(all)
	if hurt != "":
		said.append(hurt)
	return out


## Onde mais entrou: é o que o técnico repete no dia seguinte.
static func _worst(all: Array) -> String:
	var sum := {"head": 0, "body": 0, "legs": 0}
	for r: Dictionary in all:
		for z: String in sum:
			sum[z] += int(r.taken.get(z, 0))
	var z := "head"
	for other: String in sum:
		if int(sum[other]) > int(sum[z]):
			z = other
	if int(sum[z]) < 5:
		return ""
	return I18n.t({"head": "%d na cabeça. Mão alta na saída.", "body": "%d no corpo. Cotovelo colado.", "legs": "%d na perna. Levanta a canela."}[z]) % int(sum[z])
