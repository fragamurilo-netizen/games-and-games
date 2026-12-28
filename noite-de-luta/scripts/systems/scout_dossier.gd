extends RefCounted
## Dossiê do olheiro (4.21.0): o que vem depois da nota. O raio X por área com a margem de erro da
## equipe, a projeção dos próximos anos, como ele ganha, como se ganha dele, com quem se parece, o
## que faria hoje na liga e o que ainda falta descobrir. Tudo passa pelo conhecimento da equipe:
## quanto menos se sabe, mais larga a faixa. Consultar não sorteia.

const Splits := preload("res://scripts/systems/fight_splits.gd")
const Stats := preload("res://scripts/systems/fighter_stats.gd")
const AREAS := [
	["Em pé", ["maos", "chutes", "potencia", "movimentacao", "defesa"]],
	["Agarrado", ["clinch", "queda", "def_queda", "por_cima"]],
	["Chão", ["por_baixo", "finalizacao", "def_finalizacao"]],
	["Físico", ["forca", "velocidade", "cardio"]],
	["Dureza", ["queixo", "coracao", "qi"]],
]
## O que cada nível de conhecimento abre, na ordem em que a equipe descobre.
const GATES := [
	[0.35, "Pontos fracos"], [0.50, "Idade do auge"], [0.50, "Como vencer"], [0.55, "Cabeça"], [0.60, "Vida fora do octógono"], [0.75, "Margem estreita do teto"],
]

static var _marks := {}
static var _marks_key := ""


## Média de cada área entre os quinze melhores da categoria: a régua do raio X.
static func _bar(w: GameWorld, div: String) -> Array:
	var key := "%d:%d" % [w.get_instance_id(), w.week]
	if key != _marks_key:
		_marks.clear()
		_marks_key = key
	if _marks.has(div):
		return _marks[div]
	var out: Array = []
	var list: Array = (w.rankings.get(div, []) as Array).slice(0, 15).map(func(id: int) -> Fighter: return w.fighter(id)).filter(func(f: Fighter) -> bool: return f != null)
	for it: Array in AREAS:
		var total := 0.0
		for f: Fighter in list:
			total += _area(f, it[1])
		out.append(total / list.size() if not list.is_empty() else 70.0)
	_marks[div] = out
	return out


static func _area(f: Fighter, keys: Array) -> float:
	var total := 0.0
	for k: String in keys:
		total += f.a(k)
	return total / keys.size()


## [{name, lo, hi, mid, bar}, ...]: a leitura da equipe em cada área e a régua do top 15.
static func areas(w: GameWorld, f: Fighter, k: float) -> Array:
	var bar := _bar(w, f.division)
	var out: Array = []
	for i in AREAS.size():
		var doubt := 1.0 - k
		var mid := _area(f, AREAS[i][1]) + Scouting._noise(f, "area-" + str(i)) * doubt * 6.0
		out.append({"name": String(AREAS[i][0]), "mid": clampf(mid, 1.0, 99.0), "lo": clampf(mid - doubt * 9.0, 1.0, 99.0), "hi": clampf(mid + doubt * 9.0, 1.0, 99.0), "bar": float(bar[i])})
	return out


## O caminho dos próximos anos: [{age, lo, mid, hi}, ...] a partir de hoje. Sobe para o teto que o
## olheiro enxerga no ritmo da idade e desce depois do auge, com a faixa abrindo a cada ano.
static func path(w: GameWorld, f: Fighter, est: Dictionary, years := 5) -> Array:
	var now := float(f.level())
	var age := w.age_of(f)
	var peak := Scouting.peak_guess(w, f)
	if peak < 0:
		peak = 30
	var out := [{"age": age, "lo": now, "mid": now, "hi": now}]
	var line := [now, now, now]
	var tops := [float(est.lo), float(est.mid), float(est.hi)]
	for y in range(1, years + 1):
		var at := age + y
		var pull := 0.34 * Development.growth_k(at)
		var fall := maxf(0.0, float(at - peak - 3)) * 0.55
		for i in 3:
			line[i] = maxf(1.0, float(line[i]) + maxf(0.0, float(tops[i]) - float(line[i])) * clampf(pull, 0.0, 0.6) - fall)
		out.append({"age": at, "lo": minf(line[0], line[1]), "mid": line[1], "hi": maxf(line[2], line[1])})
	return out


## Como ele costuma ganhar, pelo cartel e pelos números.
static func wins_by(w: GameWorld, f: Fighter) -> String:
	var wins := int(f.record.w)
	if wins <= 0:
		return I18n.t("Ainda sem vitória profissional")
	var ko := int(f.record.ko_w)
	var sub := int(f.record.sub_w)
	var early := 0
	for it: Array in Splits.endings(w, f).slice(0, 1):
		early = int(it[1])
	var out := I18n.t("No nocaute: %d de %d") % [ko, wins] if ko * 2 >= wins else (I18n.t("Na finalização: %d de %d") % [sub, wins] if sub * 2 >= wins else (
		I18n.t("Nos pontos: %d de %d") % [wins - ko - sub, wins] if (wins - ko - sub) * 2 >= wins else I18n.t("De todo jeito: %d nocautes e %d finalizações") % [ko, sub]))
	if early >= 3 and early * 2 >= wins:
		out += "  ·  " + I18n.t("%d no 1º round") % early
	return out


## Como se ganha dele: a área mais aberta contra a régua do top 15 e o jeito das derrotas.
static func beaten_by(f: Fighter, read: Array, k: float) -> String:
	if k < 0.5:
		return ""
	var worst: Dictionary = read[0]
	for it: Dictionary in read:
		if float(it.mid) - float(it.bar) < float(worst.mid) - float(worst.bar):
			worst = it
	var how := {"Em pé": "Trocar em pé e mandar no volume", "Agarrado": "Levar para a grade e para a queda", "Chão": "Derrubar e trabalhar o chão", "Físico": "Impor ritmo e alongar a luta", "Dureza": "Apertar cedo e testar a cabeça"}
	var out := I18n.t(String(how[String(worst.name)]))
	var losses := int(f.record.l)
	if losses >= 2:
		var ko := int(f.record.ko_l)
		var sub := int(f.record.sub_l)
		if ko * 2 >= losses and ko >= 2:
			out += "  ·  " + I18n.t("%d de %d derrotas por nocaute") % [ko, losses]
		elif sub * 2 >= losses and sub >= 2:
			out += "  ·  " + I18n.t("%d de %d derrotas por finalização") % [sub, losses]
	return out


## O nome conhecido que luta mais parecido (top 15 da categoria). null sem base para dizer.
static func lookalike(w: GameWorld, f: Fighter) -> Fighter:
	if f.fights() < Stats.MIN_BOUTS:
		return null
	var rows := {f.id: Stats.values(f)}
	for id: int in (w.rankings.get(f.division, []) as Array).slice(0, 15):
		var o := w.fighter(id)
		if o != null and o != f and o.fights() >= Stats.MIN_BOUTS:
			rows[id] = Stats.values(o)
	var near := Splits.similar(rows, f.id, 1)
	return w.fighter(int(near[0][0])) if not near.is_empty() else null


## Onde o nível de hoje e o do teto entrariam no ranking da categoria.
static func ladder(w: GameWorld, f: Fighter, top: float) -> String:
	var ids: Array = (w.rankings.get(f.division, []) as Array).filter(func(id: int) -> bool: return id != f.id).slice(0, 15)
	if ids.is_empty():
		return ""
	var now := 1
	var then := 1
	for id: int in ids:
		var o := w.fighter(id)
		if o == null:
			continue
		now += int(o.level() > f.level())
		then += int(float(o.level()) > top)
	var a := I18n.t("Hoje: nível de top %d") % now if now <= 15 else I18n.t("Hoje: fora do top 15")
	var b := I18n.t("no teto: top %d") % then if then <= 15 else I18n.t("no teto: fora do top 15")
	return a + "  ·  " + b


## O que ainda falta saber e como descobrir. Vazio quando a equipe já viu tudo.
static func unknown(w: GameWorld, f: Fighter, k: float) -> Array:
	var out: Array = []
	for it: Array in GATES:
		if k < float(it[0]):
			out.append(I18n.t(String(it[1])))
	return out


static func build(w: GameWorld, f: Fighter) -> Dictionary:
	var est := Scouting.estimate(w, f)
	if bool(est.get("none", false)):
		return {}
	var k := float(est.known)
	var read := areas(w, f, k)
	return {"known": k, "areas": read, "path": path(w, f, est), "wins": wins_by(w, f), "beat": beaten_by(f, read, k),
		"like": lookalike(w, f), "ladder": ladder(w, f, float(est.mid)), "unknown": unknown(w, f, k)}
