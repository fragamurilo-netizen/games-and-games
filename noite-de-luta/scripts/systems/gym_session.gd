extends RefCounted
## Sparring na sala de treino. Cada bateria tem até dois rounds curtos.
## O registro no plano semanal acompanha o atleta, inclusive ao sair da tela.
## A simulação usa cópias, sem evento, cartel, bolsa ou sorteio da carreira.
const Coach := preload("res://scripts/systems/coaching.gd")
const GUEST := -70
const FEE := 75
const DRILLS := ["maos", "defesa", "queda"]
const SECONDS := 45.0


static func title(drill: String) -> String:
	match drill:
		"defesa": return I18n.t("Resposta")
		"queda": return I18n.t("Quedas")
	return I18n.t("Boxe")


static func report(f: Fighter) -> Dictionary:
	return f.training.get("spar_room", {})


static func rounds(w: GameWorld, f: Fighter) -> int:
	var last := report(f)
	return int(last.n) if int(last.get("week", -999)) == w.week else 0


static func blocked(w: GameWorld, f: Fighter, hard: bool = false) -> String:
	if f == null or w.is_president() or not w.is_user_fighter(f) or w.fighter(f.id) != f:
		return I18n.t("Fora da equipe")
	var paused := Coach.paused(w, f)
	if paused != "":
		return paused
	if not Camp.contact_ok(f) or Doping.suspended(f) or f.conc_until > w.week or f.rest_until > w.week:
		return I18n.t("Sem liberação para contato")
	if Camp.in_window(w, f) and Camp.weeks_left(w, f) <= Camp.TAPER_WEEKS:
		return I18n.t("Reta final do camp")
	if Camp.intensity_for(f) == 0 or f.condition < 75.0:
		return I18n.t("Em recuperação")
	if hard and (f.condition < 88.0 or not Coach.can_push(w, f)):
		return I18n.t("O ritmo forte exige 88% de condição")
	var n := rounds(w, f)
	if n >= 2 or (n > 0 and bool(report(f).stop)):
		return I18n.t("Sessão encerrada nesta semana")
	return ""


static func compatible(a: Fighter, b: Fighter) -> bool:
	return b != null and b != a and a.sex == b.sex and (a.division == b.division or absf(a.natural_kg - b.natural_kg) <= minf(a.natural_kg, b.natural_kg) * 0.10)


## Aluno local e convidado usam uma fonte privada de nomes e artes. Não
## entram no plantel nem consomem os próximos IDs ou sorteios da carreira.
static func visitor(w: GameWorld, a: Fighter = null, slot: int = 0) -> Fighter:
	var scratch := GameWorld.new()
	scratch.rng.seed = hash(["sala", w.seed, w.week, a.id if a != null else -1, slot])
	var div := a.division if a != null else ("F61" if slot % 2 == 0 else "M77")
	var level := clampf(float(a.level()), 42.0, 84.0) if a != null else 48.0
	var f := FighterGenerator.make(scratch, div, level, 26, false, w.user_team().nation)
	f.birth_year = w.year() - 26
	f.id = GUEST - slot
	f.condition = 100.0
	return f


static func partners(w: GameWorld, a: Fighter) -> Array:
	var n := rounds(w, a)
	var pool := []
	if n > 0:
		var id := int(report(a).id)
		if id == GUEST:
			return [visitor(w, a)]
		var mate := w.fighter(id)
		return [mate] if compatible(a, mate) and rounds(w, mate) == 1 and int(report(mate).id) == a.id else []
	for mate: Fighter in w.user_fighters():
		if compatible(a, mate) and blocked(w, mate) == "" and rounds(w, mate) == 0:
			pool.append(mate)
	pool.append(visitor(w, a))
	return pool


static func price(b: Fighter) -> int:
	return FEE if b.id == GUEST else 0


static func load_points(hard: bool) -> int:
	return 4 if hard else 2


static func reason(w: GameWorld, a: Fighter, b: Fighter, hard: bool) -> String:
	var lock := blocked(w, a, hard)
	if not lock.is_empty():
		return lock
	if not compatible(a, b):
		return I18n.t("Escolha alguém de porte parecido.")
	var n := rounds(w, a)
	if n == 1 and int(report(a).id) != b.id:
		return I18n.t("Complete a sessão com a mesma dupla.")
	if b.id == GUEST:
		if w.user_team().balance < FEE:
			return I18n.t("Caixa insuficiente para convidar um parceiro.")
	else:
		lock = blocked(w, b, hard)
		if lock != "":
			return "%s · %s" % [b.short_name(), lock]
		if rounds(w, b) != n or (n == 1 and int(report(b).id) != a.id):
			return I18n.t("O parceiro já treinou com outra pessoa.")
	return ""


static func _plan(drill: String, hard: bool) -> Dictionary:
	var p := FightPlan.DEFAULT.duplicate()
	p.jogo = 2 if drill == "queda" else 0
	p.distancia = 2 if drill == "queda" else (0 if drill == "defesa" else 1)
	p.postura = 0 if drill == "defesa" else (2 if hard else 1)
	p.ritmo = 2 if hard else 1
	p.contra = int(drill == "defesa")
	p.alvo = 2
	p.por_cima = 2
	p.por_baixo = 0
	return p


static func _simulate(w: GameWorld, a: Fighter, b: Fighter, drill: String, hard: bool, n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.seed, w.week, a.id, b.id, n, "sparring"])
	var e := FightEngine.new()
	var mods := {"potencia": -24.0, "queixo": 12.0}
	e.setup(Fighter.from_dict(a.to_dict().duplicate(true)), Fighter.from_dict(b.to_dict().duplicate(true)), 1, false, rng,
		{"ko": 0.0, "mods": [mods, mods.duplicate()], "narrate": true, "timeline": false})
	e.set_plan(0, _plan(drill, hard))
	var other: Dictionary = e.plans[1].duplicate()
	other.ritmo = 2 if hard else 1
	other.por_cima = 2
	other.alvo = 2
	e.set_plan(1, other)
	e.begin_round()
	var stop := false
	while e.t < SECONDS and not e.finished and not stop:
		var first := e.beats.size()
		var running := e.step_round()
		for i in range(first, e.beats.size()):
			if e.beats[i].type in ["fim", "kd", "balanca"]:
				stop = true
				break
		if not running:
			break
	var beats := []
	# Interrompe no primeiro sinal de perigo. Só passa os dados de
	# movimento ao palco. Não há dano visual de uma luta oficial no treino.
	stop = stop or e.finished
	for b0: Dictionary in e.beats:
		if b0.type in ["fim", "kd", "balanca", "gongo", "intervalo"]:
			stop = true
			break
		if b0.type == "round":
			continue
		var beat := b0.duplicate()
		for key in ["damage", "sites", "flows", "bleed", "cut", "swell", "rock", "head", "body", "legs", "residual", "wound", "harm"]:
			beat.erase(key)
		beat.dmg = minf(0.18, float(beat.get("dmg", 0.0)))
		beats.append(beat)
	return {"beats": beats, "stop": stop, "stats": e.round_stats[0]}


static func _apply(w: GameWorld, f: Fighter, opponent: Fighter, key: String, hard: bool, n: int, sim: Dictionary, side: int) -> Dictionary:
	var stats: Dictionary = sim.stats[side]
	var opp: Dictionary = sim.stats[1 - side]
	var hits := int(stats.sig_land)
	var taken := int(opp.sig_land)
	var td := int(stats.td)
	var useful := float(hits if key == "maos" else (td * 3 if key == "queda" else int(opp.sig_att) - taken))
	if key == "def_queda":
		useful = 3.0 * maxi(0, int(opp.td_att) - int(opp.td))
	var progress := 0.0
	var promoted := false
	var t := w.user_team()
	if Coach.can_gain(f, key):
		var teacher := t.staff_quality("wrestling" if key in ["queda", "def_queda"] else "striking")
		var space := Facilities.level(t, "tatame" if key in ["queda", "def_queda"] else "ringue")
		var fit := clampf(1.0 - absf(f.level() - opponent.level()) / 90.0, 0.60, 1.0)
		var gain := (0.028 + minf(0.018, useful * 0.003)) * (1.28 if hard else 1.0)
		progress = snappedf(gain * fit * (1.0 + teacher * 0.002 + space * 0.05) * (0.5 if sim.stop else 1.0), 0.0001)
		var accumulated := float(f.progress.get(key, 0.0)) + progress
		if accumulated >= 1.0:
			f.attrs[key] = f.a(key) + 1.0
			Evolution.note(w, f, key, 1.0, "treino")
			promoted = true
			accumulated -= 1.0
		f.progress[key] = snappedf(accumulated, 0.0001)
	var fatigue := load_points(hard) + int(sim.stop)
	f.condition -= fatigue
	var data := {"week": w.week, "n": n, "id": opponent.id, "with": opponent.short_name(), "skill": key, "hard": hard,
		"gain": progress, "up": promoted, "fatigue": fatigue, "stop": sim.stop, "hits": hits, "taken": taken,
		"attempts": int(stats.sig_att), "td": td, "td_opp": int(opp.td), "control": roundi(float(stats.ctrl))}
	f.training.spar_room = data
	return data


## Confere todas as condições de novo no toque. O custo e o resultado
## pertencem ao round, mesmo se a pessoa pular a reprodução ou sair.
static func start(w: GameWorld, a: Fighter, b: Fighter, drill: String, hard: bool, expected_round: int) -> Dictionary:
	var why := reason(w, a, b, hard)
	if why != "":
		return {"error": why}
	if not drill in DRILLS or expected_round != rounds(w, a) + 1:
		return {"error": I18n.t("Esse round já foi realizado.")}
	var sim := _simulate(w, a, b, drill, hard, expected_round)
	if price(b) > 0:
		w.user_team().add_money(w.week, I18n.t("Sparring de %s") % a.short_name(), -FEE)
	var data := _apply(w, a, b, drill, hard, expected_round, sim, 0)
	if b.id != GUEST:
		_apply(w, b, a, "def_queda" if drill == "queda" else ("maos" if drill == "defesa" else "defesa"), hard, expected_round, sim, 1)
	return {"error": "", "data": data, "beats": sim.beats}
