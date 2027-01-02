extends RefCounted
## A semana de treino vivida por dentro. O treino comum da semana continua em `Development`; aqui ficam as sessões que o
## próprio atleta faz com o jogador na mão. Cada uma puxa as habilidades daquele aparelho. Quem prefere avançar a semana
## não perde nada: o bônus só soma.
const Coach := preload("res://scripts/systems/coaching.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
## Sessões-chave que cabem numa semana.
const SLOTS := 3
const LOG := 40

## `gain`: quanto cada habilidade leva da sessão. `cost`: condição gasta. `hard`: treino com contato.
const STATIONS := {
	"saco": {"name": "Saco de pancada", "gain": {"maos": 0.5, "potencia": 0.3, "cardio": 0.2}, "cost": 2.0, "hard": false},
	"pera": {"name": "Pera", "gain": {"maos": 0.45, "velocidade": 0.55}, "cost": 1.0, "hard": false},
	"teto": {"name": "Teto-solo", "gain": {"maos": 0.35, "defesa": 0.35, "velocidade": 0.3}, "cost": 1.5, "hard": false},
	"manopla": {"name": "Manopla", "gain": {"maos": 0.4, "defesa": 0.35, "movimentacao": 0.25}, "cost": 2.0, "hard": false},
	"chutes": {"name": "Aparador de chute", "gain": {"chutes": 0.65, "clinch": 0.15, "movimentacao": 0.2}, "cost": 3.0, "hard": false},
	"corda": {"name": "Corda", "gain": {"movimentacao": 0.55, "cardio": 0.45}, "cost": 1.0, "hard": false},
	"forca": {"name": "Barra", "gain": {"forca": 0.65, "potencia": 0.35}, "cost": 3.0, "hard": false},
	"corrida": {"name": "Esteira", "gain": {"cardio": 0.75, "velocidade": 0.25}, "cost": 3.0, "hard": false},
	"sprawl": {"name": "Sprawl no apito", "gain": {"def_queda": 0.7, "cardio": 0.3}, "cost": 3.0, "hard": false},
	"queda": {"name": "Wrestling", "gain": {"queda": 0.45, "def_queda": 0.3, "por_cima": 0.25}, "cost": 5.0, "hard": true},
	"chao": {"name": "Jiu-jitsu", "gain": {"finalizacao": 0.35, "def_finalizacao": 0.35, "por_baixo": 0.3}, "cost": 4.0, "hard": true},
	"sparring": {"name": "Sparring", "gain": {"defesa": 0.25, "qi": 0.25, "movimentacao": 0.2, "maos": 0.15, "chutes": 0.15}, "cost": 6.0, "hard": true},
	"video": {"name": "Vídeo do adversário", "gain": {"qi": 1.0}, "cost": 0.0, "hard": false},
}


static func state(w: GameWorld) -> Dictionary:
	var s: Dictionary = w.athlete.get("gym", {})
	if s.is_empty():
		s = {"week": w.week, "done": [], "total": 0, "best": {}, "log": []}
		w.athlete["gym"] = s
	if int(s.get("week", -1)) != w.week:
		s["week"] = w.week
		s["done"] = []
	return s


static func left(w: GameWorld, f: Fighter) -> int:
	return maxi(0, slots(w, f) - (state(w).done as Array).size())


## A luta marcada ou o campeonato amador em que ele se inscreveu.
static func next_of(w: GameWorld, f: Fighter) -> Bout:
	var b := Camp.bout_of(w, f)
	return b if b != null else Am.date(w, f)


## Lutou no campeonato amador neste fim de semana: o que sobra da semana é descanso.
static func fresh_from_cup(w: GameWorld) -> bool:
	return Am.on(w) and int(Am.state(w).get("last", -1)) == w.week


## Lesão, cansaço e semana da luta tiram espaço da agenda.
static func slots(w: GameWorld, f: Fighter) -> int:
	if f == null or f.retired or fresh_from_cup(w):
		return 0
	var b := next_of(w, f)
	if b != null and b.week == w.week:
		return 1
	if f.condition < 45.0 or not f.injury.is_empty():
		return 2
	# Quem tem a chave da academia treina também depois que todo mundo foi embora.
	return SLOTS + (1 if bool(w.athlete.get("chave", false)) else 0)


static func done_this_week(w: GameWorld, id: String) -> bool:
	return (state(w).done as Array).any(func(d: Array) -> bool: return String(d[0]) == id)


## Por que não dá para fazer este treino agora ("" = pode). É a fala do técnico.
static func blocked(w: GameWorld, f: Fighter, id: String) -> String:
	var st: Dictionary = STATIONS[id]
	if f.retired:
		return I18n.t("A carreira terminou.")
	if bool(st.hard) and not Camp.contact_ok(f):
		return I18n.t("Com contato, só depois da liberação médica.")
	if fresh_from_cup(w):
		return I18n.t("Você lutou neste fim de semana. Hoje o treino é dormir.")
	if left(w, f) <= 0:
		return I18n.t("Por esta semana chega. Descanse, que o corpo cresce parado.")
	var b := next_of(w, f)
	if bool(st.hard) and b != null and b.week - w.week <= 1:
		return I18n.t("Falta pouco para a luta. Ninguém se machuca em treino agora.")
	if float(st.cost) >= 3.0 and f.condition < 30.0:
		return I18n.t("Você mal para em pé. Hoje é recuperação.")
	return ""


## Ganho de uma semana comum para esta idade e este espaço até o teto: a mesma régua de `Development._train`.
static func _week_gain(f: Fighter, age: int) -> float:
	var room := f.potential - f.level()
	var gap := clampf(maxf(room / 14.0, minf(room / 8.0, 0.4)), 0.0, 1.5)
	return 0.13 * Development.growth_k(age) * gap


## Fecha uma sessão. `score` vai de 0 a 1 (0,5 é um treino comum). Devolve o que mudou, para a tela mostrar.
static func finish(w: GameWorld, f: Fighter, id: String, score: float, extra := {}) -> Dictionary:
	var out := {"id": id, "score": clampf(score, 0.0, 1.0), "gains": [], "cond": 0.0, "best": false}
	if f == null or not STATIONS.has(id) or left(w, f) <= 0:
		return out
	var st: Dictionary = STATIONS[id]
	var s := state(w)
	(s.done as Array).append([id, snappedf(score, 0.01)])
	s["total"] = int(s.get("total", 0)) + 1
	var tip: Dictionary = s.get("tip", {})
	var asked := String(tip.get("id", "")) == id and int(tip.get("week", -1)) == w.week
	out["asked"] = asked
	var base := _week_gain(f, w.age_of(f)) * (0.55 + coach_quality(w) / 160.0) * lerpf(0.35, 2.1, clampf(score, 0.0, 1.0)) * float(extra.get("k", 1.0))
	base *= bond_k(w) * (1.2 if asked else 1.0)
	# O sparring treina o que o round pediu, e não a média do aparelho.
	var gain: Dictionary = extra.get("gain", st.gain)
	for k: String in gain:
		if k == "queixo" or k == "coracao" or not Coach.can_gain(f, k):
			continue
		var before := float(f.progress.get(k, 0.0))
		var was := f.a(k)
		var plus := base * float(gain[k]) * 2.0 * AttrModel.train_k(k, w.age_of(f))
		var p := minf(before, 0.99) + plus
		if p >= 1.0:
			f.attrs[k] = was + 1.0
			p -= 1.0
			Evolution.note(w, f, k, 1.0, "treino")
		f.progress[k] = minf(p, 0.99)
		out.gains.append([k, was + minf(before, 0.99), f.a(k) + float(f.progress[k])])
	var cost := float(st.cost)
	if cost > 0.0 and f.condition > 40.0:
		var held := f.condition
		f.condition = maxf(40.0, f.condition - cost)
		out.cond = f.condition - held
	var best: Dictionary = s.get("best", {})
	if score > float(best.get(id, 0.0)) and int(s.total) > 3:
		out.best = best.has(id)
	best[id] = maxf(float(best.get(id, 0.0)), snappedf(score, 0.01))
	s["best"] = best
	if extra.has("points"):
		out["points"] = int(extra.points)
		var top: Dictionary = s.get("marks", {})
		var mine := int((top.get(id, [0, 0]) as Array)[0])
		if int(extra.points) > mine:
			out["record"] = mine > 0
			top[id] = [int(extra.points), w.week]
			s["marks"] = top
	var log: Array = s.get("log", [])
	log.append([w.week, id, snappedf(score, 0.01)])
	if log.size() > LOG:
		log = log.slice(log.size() - LOG)
	s["log"] = log
	out["arte"] = load("res://scripts/systems/athlete_arsenal.gd").drill(w, f, id, score, int(extra.get("study", 0)))
	# A sessão feita na mão vale pela do quadro da semana.
	out["session"] = load("res://scripts/systems/athlete_camp.gd").played(w, f, id, score)
	if Camp.in_window(w, f):
		var c := Camp.ensure(w, f)
		var plus := lerpf(0.4, 2.0, clampf(score, 0.0, 1.0)) * (1.35 if id in ["video", "sparring", "manopla"] else 1.0)
		c["pts"] = minf(100.0, float(c.get("pts", 0.0)) + plus)
		out["camp"] = plus
	return out


## Aparelhos com placar: a marca de referência de quem tem nível médio e as habilidades que fazem diferença ali.
const BOARDS := {"saco": [17000.0, ["maos", "potencia", "cardio"]], "pera": [9000.0, ["maos", "velocidade"]], "teto": [12000.0, ["maos", "defesa", "velocidade"]], "manopla": [14000.0, ["maos", "defesa", "movimentacao"]], "chutes": [13000.0, ["chutes", "movimentacao"]], "sparring": [5000.0, ["maos", "defesa", "qi"]]}


## Marca de um colega neste aparelho. Treina como todo mundo: de tempos em tempos ela sobe um pouco.
static func _mate_mark(w: GameWorld, m: Fighter, id: String, week := -1) -> int:
	var row: Array = BOARDS[id]
	var skill := 0.0
	for k: String in row[1]:
		skill += m.a(k)
	skill /= (row[1] as Array).size()
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, m.id, id, "marca"])
	var mark := float(row[0]) * lerpf(0.55, 1.30, clampf((skill - 35.0) / 55.0, 0.0, 1.0)) * r.randf_range(0.82, 1.14)
	var rise := 1.0
	for p in int((w.week if week < 0 else week) / 3) + 1:
		if absi(hash([m.id, id, p])) % 100 < 16:
			rise += 0.02
	return int(mark * minf(rise, 1.3) / 10.0) * 10


## Marcas de quem já passou por aqui e deixou o nome no quadro.
static func _old_marks(w: GameWorld, id: String, count: int) -> Array:
	var t := home(w)
	if t == null:
		return []
	var out: Array = []
	for i in count:
		var r := RandomNumberGenerator.new()
		r.seed = hash([w.seed, t.id, id, i, "quadro"])
		var origin := NameGenerator.pick_origin(r, t.nation if t.nation != "" else "BRA")
		var nm := NameGenerator.generate(r, String(origin["c"]), {}, false, null, t.nation, NameGenerator.recall(w, {"eth": origin.eth, "city": t.city}))
		out.append([String(nm.last if String(nm.main) == "" else nm.main), int(float(BOARDS[id][0]) * (0.52 + 0.21 * i + r.randf_range(0.0, 0.14)) / 10.0) * 10, false])
	return out


## O quadro da casa: [[nome, marca, é o jogador], ...], da maior para a menor.
static func board(w: GameWorld, f: Fighter, id: String, rows := 5) -> Array:
	if not BOARDS.has(id):
		return []
	var out: Array = []
	for m: Fighter in mates(w, f, 24):
		out.append([m.short_name(), _mate_mark(w, m, id), false])
	out.append_array(_old_marks(w, id, clampi(5 - out.size(), 1, 4)))
	var mine := int(((state(w).get("marks", {}) as Dictionary).get(id, [0, 0]) as Array)[0])
	if mine > 0:
		out.append([f.short_name(), mine, true])
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	for i in out.size():
		out[i].append(i + 1)
	var top := out.slice(0, rows)
	if mine > 0 and not top.any(func(r: Array) -> bool: return bool(r[2])):
		for r: Array in out:
			if bool(r[2]):
				top[rows - 1] = r
	return top


## Quem passou a marca do jogador desde a última vez que ele olhou o quadro: {"who", "id", "mark"} ou vazio.
static func overtaken(w: GameWorld, f: Fighter) -> Dictionary:
	var s := state(w)
	var since := int(s.get("looked", w.week))
	s["looked"] = w.week
	if since >= w.week:
		return {}
	var mine: Dictionary = s.get("marks", {})
	for id: String in mine:
		var best := int((mine[id] as Array)[0])
		for m: Fighter in mates(w, f, 24):
			var now := _mate_mark(w, m, id)
			if now > best and _mate_mark(w, m, id, since) <= best:
				return {"who": m, "id": id, "mark": now}
	return {}


static func marks(w: GameWorld, f: Fighter, id: String) -> Dictionary:
	var mine := int(((state(w).get("marks", {}) as Dictionary).get(id, [0, 0]) as Array)[0])
	var rows := board(w, f, id, 99)
	rows.reverse()
	return {"mine": mine, "rows": rows}


## Quanto a relação com o técnico rende no treino: de 0,9 a 1,12.
static func bond_k(w: GameWorld) -> float:
	for p: Dictionary in w.athlete.get("gente", []):
		if String(p.k) == "tecnico" and not bool(p.get("gone", false)):
			return lerpf(0.90, 1.12, clampf(float(p.bond) / 100.0, 0.0, 1.0))
	return 1.0


## Um detalhe aprendido fora das sessões: soma na barra da habilidade, sem gastar a semana.
static func teach(w: GameWorld, f: Fighter, k: String, plus: float) -> void:
	if not Coach.can_gain(f, k):
		return
	var p := minf(float(f.progress.get(k, 0.0)), 0.99) + plus
	if p >= 1.0:
		f.attrs[k] = f.a(k) + 1.0
		p -= 1.0
		Evolution.note(w, f, k, 1.0, "treino")
	f.progress[k] = minf(p, 0.99)


## Nota em palavras de ginásio.
static func verdict(score: float) -> String:
	if score >= 0.90:
		return "Treino de campeão"
	if score >= 0.72:
		return "Grande treino"
	if score >= 0.50:
		return "Bom treino"
	if score >= 0.30:
		return "Treino morno"
	return "Dia ruim"


# --- Quem está na academia -------------------------------------------------------------------

static func home(w: GameWorld) -> Team:
	return w.team(int(w.athlete.get("home", -1)))


## A casa onde ele treina: 0 bairro, 1 cidade, 2 alto rendimento.
static func tier(w: GameWorld) -> int:
	var t := home(w)
	if t == null:
		return 0
	return 2 if t.reputation >= 66.0 else (1 if t.reputation >= 34.0 else 0)


static func coach_quality(w: GameWorld) -> float:
	var t := home(w)
	return clampf(t.reputation, 15.0, 95.0) if t != null else 22.0


static func gym_name(w: GameWorld) -> String:
	var t := home(w)
	return t.name if t != null else I18n.t("Academia do bairro")


## Treinador principal da casa: a mesma pessoa a carreira toda, enquanto ele treinar ali.
static func coach(w: GameWorld) -> Dictionary:
	var t := home(w)
	var key := t.id if t != null else 0
	var kept: Dictionary = w.athlete.get("coach", {})
	if int(kept.get("gym", -99)) == key and kept.has("name"):
		return kept
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, key, "treinador"])
	var s := StaffMarket.make(w, "striking", coach_quality(w), r, 0)
	s.age = clampi(int(s.age), 41, 66)
	# O mundo já conhece o treinador desta casa pelo nome: aqui ele ganha rosto.
	var known := Vida.head_coach(w, t)
	if known != "":
		s["name"] = known
		s["fem"] = 0
	s["gym"] = key
	s["since"] = w.week
	w.athlete["coach"] = s
	return s


## Colegas que dividem o tatame com ele: gente de verdade da mesma casa e de peso perto.
static func mates(w: GameWorld, f: Fighter, count := 3) -> Array:
	var t := home(w)
	if t == null:
		return []
	var di := DataDB.divisions().map(func(d: Dictionary) -> String: return String(d["id"]))
	var mine := di.find(f.division)
	var out: Array = []
	for m: Fighter in w.team_fighters(t.id):
		if m.id == f.id or m.retired or not m.injury.is_empty() or m.sex != f.sex:
			continue
		if f.bout_id >= 0 and m.bout_id == f.bout_id:
			continue
		out.append(m)
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var ka := absi(di.find(a.division) - mine) * 9 + absi(a.level() - f.level())
		var kb := absi(di.find(b.division) - mine) * 9 + absi(b.level() - f.level())
		return ka < kb if ka != kb else a.id < b.id)
	return out.slice(0, count)


## Cartazes de noites em que alguém da casa lutou, da mais recente para trás.
static func wall_posters(w: GameWorld, f: Fighter, count := 5) -> Array:
	var rows: Array = []
	var t := home(w)
	var cast: Array = [f]
	if t != null:
		cast.append_array(w.team_fighters(t.id).slice(0, 14))
	for m: Fighter in cast:
		for h: Dictionary in m.history.slice(maxi(0, m.history.size() - 3)):
			var at := int(h.get("week", -99999))
			if at > -99999 and String(h.get("opp_name", "")) != "":
				rows.append([at + (4 if m == f else 0), m.last_name() if m.has_method("last_name") else m.short_name(), String(h.opp_name), at])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var out: Array = []
	var seen := {}
	for row: Array in rows:
		var key := [row[3], row[1]]
		if seen.has(key):
			continue
		seen[key] = true
		out.append({"a": _surname(String(row[1])), "b": _surname(String(row[2])), "when": GameWorld.fight_date_text(int(row[3]))})
		if out.size() >= count:
			break
	return out


static func _surname(name: String) -> String:
	var parts := name.strip_edges().split(" ", false)
	return parts[parts.size() - 1] if parts.size() > 0 else name


static func wall_flags(w: GameWorld, f: Fighter) -> Array:
	var out: Array = [f.nation]
	var t := home(w)
	if t != null:
		if not out.has(t.nation):
			out.append(t.nation)
		for m: Fighter in w.team_fighters(t.id):
			if not out.has(m.nation):
				out.append(m.nation)
			if out.size() >= 6:
				break
	return out
