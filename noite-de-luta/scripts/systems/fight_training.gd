extends RefCounted
## O sparring jogado. O motor é o da luta; esta ficha, presa em `FightEngine.spar`, diz o que muda no treino: quanto o golpe
## pesa, o que o parceiro faz, onde o round recomeça, o que conta ponto e quando o parceiro aperta ou alivia.
## Nenhum atributo muda. O nível do parceiro é o mesmo `fight_level.gd` da luta jogada.
##
## Quem abre o treino usa `Training.open(atleta, parceiro, opções)`; `done` recebe `report()` uma vez.

const Level := preload("res://scripts/systems/fight_level.gd")
const Coach := preload("res://scripts/systems/spar_coach.gd")
const Incidents := preload("res://scripts/systems/fight_incidents.gd")
const Strikes := preload("res://scripts/systems/direct_striking.gd")

const ROUND_S := 180.0
## Abaixo desta força ninguém cai: o golpe se sente, abre o rosto e acabou.
const DROPS := 0.70
## O abalo que o treino leve permite.
const ROCK := 0.30
## Depois deste tempo fora do lugar o treino de posição volta para ela.
const RESET_S := 1.4
## Quanto tempo de round entre uma leitura e outra do nível.
const READ_S := 22.0

## O que cada parceiro faz. `pace`: golpes soltos; `hands`/`feet`: com o que bate; `holds`: quedas e abraços por minuto;
## `still`: não sai do lugar; `open`: quanto ele deixa entrar; `up`: segundos no chão até os dois voltarem para o meio.
const BEHAVIORS := {
	"parado": {"n": "Alvo parado", "pace": 0.0, "still": true, "open": 0.70, "up": 2.5},
	"defende": {"n": "Só defende", "pace": 0.0, "up": 2.5},
	"jab": {"n": "Só jab", "pace": 0.95, "only": ["jab", "jab_corpo", "jab_passo"], "up": 2.5},
	"boxe": {"n": "Só boxe", "pace": 1.15, "hands": true, "up": 2.5},
	"chutes": {"n": "Chutes", "pace": 0.95, "feet": true, "only": ["jab"], "up": 2.5},
	"quedas": {"n": "Busca a queda", "pace": 0.55, "hands": true, "holds": {"queda": 5.5}, "up": 4.0},
	"clinch": {"n": "Briga no clinch", "pace": 0.45, "hands": true, "holds": {"clinch": 5.0}, "up": 4.0},
	"por_cima": {"n": "Começa por cima de você", "pace": 1.0, "floor": 1},
	"por_baixo": {"n": "Começa por baixo", "pace": 1.0, "floor": 0},
	"livre": {"n": "Round livre", "pace": 1.0},
}
const KICKS := [["chute_baixo", 1.3], ["chute_panturrilha", 1.1], ["chute_corpo", 1.0], ["chute_frontal", 0.8], ["chute_alto", 0.35]]
## Distância e jogo do parceiro em cada treino (`fight_plan.gd`): de longe, de perto, em pé ou atrás da queda.
const PLANS := {"chutes": {"distancia": 0, "jogo": 0}, "boxe": {"distancia": 1, "jogo": 0}, "jab": {"distancia": 0, "jogo": 0},
	"quedas": {"distancia": 1, "jogo": 2}, "clinch": {"distancia": 2, "jogo": 1}}
const GOALS := {"jab": "%d jabs", "head": "%d golpes na cabeça", "body": "%d golpes no corpo", "legs": "%d chutes na perna",
	"combo3": "%d sequências de 3", "blocked": "%d golpes bloqueados", "slipped": "%d golpes esquivados", "takedown": "%d quedas",
	"stuffed": "%d quedas defendidas", "control": "%d s de controle", "sub_att": "%d ataques de finalização", "max_taken": "Leve no máximo %d"}

const ME := 0
const MATE := 1

var behavior := "livre"
var intensity := 0.5
var goals: Array = []
var adapt := false
var coach: Coach
## Números do treino inteiro, do ponto de vista de quem joga.
var landed := [0, 0]
var thrown := [0, 0]
var takedowns := [0, 0]
var control := [0.0, 0.0]
var taps := [0, 0]
var by := {}
var taken := {"head": 0, "body": 0, "legs": 0}
var tally := {}
var best_combo := 0
var points := 0
var round_points := 0
## Golpes seguidos sem levar nenhum.
var run := 0
var _run_t := -9.0
var _reads := [0, 0]
var _next_read := READ_S
var _start_level := Level.NORMAL
var _off := 0.0
var _sheet := {}
var _seen := 0
var _fresh := true


## As opções do contrato, com os valores de quem não disse nada.
static func params(me: Fighter, mate: Fighter, opts: Dictionary = {}) -> Dictionary:
	var out := {"me": me, "mate": mate, "round_s": ROUND_S, "rounds": 3, "level": Level.NORMAL, "intensity": 0.5, "behavior": "livre",
		"start": {}, "goals": [], "adapt": false, "scenery": Callable(), "done": Callable()}
	out.merge(opts, true)
	out.round_s = clampf(float(out.round_s), 30.0, 600.0)
	out.rounds = clampi(int(out.rounds), 1, 12)
	out.level = Level.clean(int(out.level))
	out.intensity = clampf(float(out.intensity), 0.0, 1.0)
	if not BEHAVIORS.has(out.behavior):
		out.behavior = "livre"
	return out


static func open(me: Fighter, mate: Fighter, opts: Dictionary = {}) -> void:
	(Engine.get_main_loop() as SceneTree).root.get_node(^"UIManager").push("sparring", params(me, mate, opts))


## O motor do treino. Os dois entram como cópia: nada do que acontece aqui fica na ficha deles.
static func engine(p: Dictionary, seed_value: int) -> FightEngine:
	var e := FightEngine.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var a := Fighter.from_dict((p.me as Fighter).to_dict().duplicate(true))
	var b := Fighter.from_dict((p.mate as Fighter).to_dict().duplicate(true))
	if a.id == b.id:
		b.id = a.id + 1
	var own: RefCounted = (load("res://scripts/systems/fight_training.gd") as GDScript).new()
	var kg: Array = p.get("night_kg", [])
	e.setup(a, b, int(p.rounds), false, rng, {"narrate": true, "timeline": false, "adjustments": true, "ko": float(DataDB.division(a.division).get("ko", 1.0)),
		"rules": {"round_s": float(p.round_s), "cage": true, "elbows": float(p.intensity) >= DROPS}, "night_kg": kg})
	e.play_rules = true
	e.set_level(int(p.level))
	own._join(e, p)
	return e


func _join(e: FightEngine, p: Dictionary) -> void:
	e.spar = self
	e.incidents = Calm.new()
	behavior = p.behavior
	intensity = p.intensity
	adapt = p.adapt
	_sheet = BEHAVIORS[behavior]
	_start_level = e.level
	coach = Coach.new(self, e.rng.randi())
	for g: Dictionary in p.goals:
		goals.append({"k": String(g.k), "n": maxi(0, int(g.n)), "t": String(g.get("t", I18n.t(String(GOALS.get(g.k, "%d"))) % int(g.n))), "at": 0})
	var st: Array = (p.start as Dictionary).get("st", [])
	for i in mini(2, st.size()):
		e.s[i].st = clampf(float(st[i]), 0.1, 1.0)
	e.own_towel = [true, true]
	if PLANS.has(behavior):
		var plan: Dictionary = e.plans[MATE].duplicate()
		plan.merge(PLANS[behavior], true)
		e.set_plan(MATE, plan)


## Sem dedo no olho, golpe baixo nem osso quebrado: no treino os dois param antes.
class Calm extends Incidents:
	func on_strike(_e: Variant, _a: int, _z: String, _h: bool, _l: bool) -> void:
		pass

	func on_fence(_e: Variant, _d: int) -> void:
		pass

	func on_ground_strike(_e: Variant, _t: int, _g: String, _k: String) -> void:
		pass

	func on_clash(_e: Variant, _i: int) -> void:
		pass

	func on_punch_impact(_e: Variant, _a: int, _p: float, _b: bool) -> void:
		pass

	func on_checked_kick(_e: Variant, _a: int, _p: float) -> void:
		pass

	func on_body(_e: Variant, _d: int, _v: float) -> void:
		pass

	func on_head(_e: Variant, _d: int, _v: float) -> void:
		pass

	func on_takedown(_e: Variant, _i: int, _o: int) -> void:
		pass


# --- O que o motor pergunta ---------------------------------------------------------------

func light() -> bool:
	return intensity < DROPS


## A luva do treino e o braço solto: o mesmo golpe chega com menos peso. O desgaste de quem bate não muda.
func soften(dmg: float) -> float:
	return dmg * lerpf(0.14, 1.0, pow(intensity, 1.25))


## Quem treina deixa entrar mais ou menos. Só o alvo parado muda isso.
func aim(att: int, acc: float) -> float:
	return lerpf(acc, 0.97, float(_sheet.get("open", 0.0))) if att == ME else acc


func still() -> bool:
	return _sheet.get("still", false)


func floor_side() -> int:
	return int(_sheet.get("floor", -1))


func pace() -> float:
	return float(_sheet.pace)


## Quedas e abraços por segundo, ou menos que zero para valer o hábito do atleta.
func hold_rate(what: String) -> float:
	if behavior == "livre" or floor_side() >= 0:
		return -1.0
	return float((_sheet.get("holds", {}) as Dictionary).get(what, 0.0)) / 60.0


## Este golpe faz parte do que o parceiro veio fazer?
func allows(kind: String) -> bool:
	if behavior == "livre" or floor_side() >= 0:
		return true
	if kind in _sheet.get("only", []):
		return true
	var skill := String(FightEngine.STRIKES[kind].skill)
	return skill == "maos" and _sheet.get("hands", false) or skill == "chutes" and _sheet.get("feet", false) \
		or skill == "clinch" and behavior == "clinch"


## Quanto ele gosta deste golpe hoje: quem veio treinar chute chuta.
func taste(kind: String) -> float:
	return (2.6 if FightEngine.STRIKES[kind].skill == "chutes" else 0.5) if behavior == "chutes" else 1.0


## O parceiro escolheu `a`. Devolve o que ele de fato faz neste treino ("" para esperar).
func steer(e: FightEngine, i: int, a: String) -> String:
	if a.is_empty() or behavior == "livre" or floor_side() >= 0:
		return a
	if pace() <= 0.0:
		if e.pos == "solto" or still():
			return ""
		# Só defende: sai do abraço e do chão, sem bater.
		if e.pos == "clinch":
			return "soltar"
		return a if a in ["repor", "levantar", "ponte", "dominar"] else ("dominar" if i == e.top else "repor")
	if e.pos == "clinch" and hold_rate("clinch") <= 0.0 and hold_rate("queda") <= 0.0:
		# O dia dele é em pé: abraçou, solta.
		return "soltar"
	var kind := Strikes.family(a)
	if behavior == "chutes" and kind.begins_with("jab") and e.rng.randf() < 0.55:
		return _kick(e, i)
	if e.STRIKES.has(kind):
		if e.pos != "solto" or allows(kind):
			return a
		if behavior == "chutes":
			return _kick(e, i)
		return "jab" if e.dist < 2 and allows("jab") else ""
	match a:
		"queda", "finta_queda":
			return a if e.pos != "solto" or hold_rate("queda") > 0.0 else ""
		"clinch":
			return a if hold_rate("clinch") > 0.0 else ""
	return a


## Um chute que chega de onde ele está. Perto demais, espera e abre espaço.
func _kick(e: FightEngine, i: int) -> String:
	var options: Array = []
	var weights: Array = []
	for row: Array in KICKS:
		if e.pos == "solto" and e._pilot._rhythm.reaches(e, i, row[0]):
			options.append(row[0])
			weights.append(float(row[1]))
	return options[RngUtil.weighted_index(e.rng, weights)] if not options.is_empty() else ""


## Alguém bateu, ou o motor encerraria a luta. Devolve se o round continua: bateu, solta e recomeça.
func goes_on(e: FightEngine, winner: int, method: String, scene: Dictionary) -> bool:
	if method == "FIN":
		taps[winner] += 1
		if winner == ME:
			_score(600, e)
		e._beat("bateu", winner, {"sub": scene.get("sub", ""), "how": "tap"})
		e.s[1 - winner].rock = 0.0
		regroup(e)
		return true
	if not light():
		return false
	if winner in [0, 1]:
		e.s[1 - winner].rock = 0.0
		e.s[1 - winner].unans = 0
	return true


## Os dois voltam ao começo: em pé no meio, ou na posição do dia.
func regroup(e: FightEngine) -> void:
	_off = 0.0
	e._resume_standing()
	if floor_side() >= 0:
		e.pos = "chao"
		e.top = MATE if floor_side() == 1 else ME
		e.gpos = ["guarda", "meia", "lateral"][e.rng.randi_range(0, 2)]
		e.pin_edge = 0.0
		e._hip_space = 0.0
		e._pilot.reset_position(e)
		e._beat("posicao", e.top, {})


# --- O relógio do treino --------------------------------------------------------------------

func bell(e: FightEngine) -> void:
	round_points = 0
	run = 0
	_run_t = -9.0
	_reads = [0, 0]
	_next_read = READ_S
	_start_level = e.level
	_seen = e.beats.size()
	_off = 0.0
	_fresh = true
	coach.bell(e)


## Um passo do motor já andou.
func tick(e: FightEngine, dt: float) -> void:
	if _fresh:
		_fresh = false
		if floor_side() >= 0:
			regroup(e)
	while _seen < e.beats.size():
		var b: Dictionary = e.beats[_seen]
		_seen += 1
		_note(e, b)
		coach.see(e, b)
	if e.pos == "chao" and e.top in [0, 1]:
		control[e.top] += dt
	elif e.pos == "clinch" and e.cage and e.tie_owner in [0, 1]:
		control[e.tie_owner] += dt
	tally["control"] = int(control[ME])
	if run > 0 and e.t - _run_t > 1.25:
		run = 0
	if floor_side() >= 0 and e.direct_duel == null and e._submission == null:
		var lost: bool = e.pos != "chao" or e.top != (MATE if floor_side() == 1 else ME)
		_off = _off + dt if lost else 0.0
		if _off > RESET_S:
			# Saiu de baixo ou inverteu: era esse o exercício. Ponto dele e de novo.
			if floor_side() == 1:
				tally["escape"] = int(tally.get("escape", 0)) + 1
				_score(200, e)
			regroup(e)
	elif _sheet.has("up"):
		_off = _off + dt if e.pos == "chao" else 0.0
		if _off > float(_sheet.up):
			regroup(e)
			e._beat("de_pe", -1, {})
	if adapt and e.t >= _next_read:
		_next_read += READ_S
		_judge(e)
	coach.tick(e, dt)


## O parceiro sobe ou desce um ponto no round, conforme quem está levando a melhor.
func _judge(e: FightEngine) -> void:
	var gap: int = _reads[ME] - _reads[MATE]
	var total: int = _reads[ME] + _reads[MATE]
	_reads = [0, 0]
	if total < 4 and behavior not in ["parado", "defende"]:
		return
	if gap >= 3 + total / 4:
		e.set_level(mini(e.level + 1, _start_level + 1))
	elif gap <= -3 - total / 4:
		e.set_level(maxi(e.level - 1, _start_level - 1))


func _score(n: int, e: FightEngine) -> void:
	var worth := roundi(n * (0.70 + 0.15 * e.level) / 5.0) * 5
	points += worth
	round_points += worth


func _count(key: String, n := 1) -> void:
	tally[key] = int(tally.get(key, 0)) + n


func _note(e: FightEngine, b: Dictionary) -> void:
	var i := int(b.side)
	match String(b.type):
		"golpe", "gnp":
			if i not in [0, 1]:
				return
			thrown[i] += 1
			var hit := bool(b.get("hit", false))
			if hit:
				landed[i] += 1
				_reads[i] += 1
			if i == ME:
				if hit:
					_landed(e, b)
			elif hit:
				var z := String(b.get("z", "head"))
				taken[z] = int(taken.get(z, 0)) + 1
				_count("max_taken")
				run = 0
			else:
				match String(b.get("def", "")):
					"block", "cover", "check", "parry":
						_count("blocked")
						_score(25 if b.def != "check" else 40, e)
					"slip", "roll", "lean", "legback":
						_count("slipped")
						_score(50, e)
					"back":
						# Passo para trás também é defesa, mas só conta o golpe que vinha mesmo.
						if float(b.get("gap", 0.0)) < 0.30:
							_count("slipped")
							_score(20, e)
		"queda", "mat_return":
			if b.get("ok", true):
				if i in [0, 1]:
					takedowns[i] += 1
				if i == ME:
					_count("takedown")
					_score(250, e)
			elif i == MATE:
				_count("stuffed")
				_score(200, e)
		"fin", "aperta":
			if i == ME and b.type == "fin":
				_count("sub_att")
				_score(80, e)
		"passa", "raspa":
			if i == ME:
				_count(b.type)
				_score(120, e)


func _landed(e: FightEngine, b: Dictionary) -> void:
	var kind := String(b.get("k", b.get("gk", "soco")))
	by[kind] = int(by.get(kind, 0)) + 1
	var z := String(b.get("z", "head"))
	_count(z)
	if kind.begins_with("jab"):
		_count("jab")
	run = run + 1 if e.t - _run_t <= 1.25 else 1
	_run_t = e.t
	best_combo = maxi(best_combo, run)
	if run == 3:
		_count("combo3")
	_score(roundi(60.0 * lerpf(0.5, 1.0, float(b.get("quality", 0.5)))) + 30 * mini(run - 1, 5) + (60 if b.get("ctr", false) else 0), e)


# --- Metas e resumo -------------------------------------------------------------------------

func goal_at(g: Dictionary) -> int:
	return int(tally.get(g.k, 0))


func goal_met(g: Dictionary) -> bool:
	return goal_at(g) <= int(g.n) if g.k == "max_taken" else goal_at(g) >= int(g.n)


func report(e: FightEngine, finished: bool, rounds: int, seconds: float, marks: Array = []) -> Dictionary:
	return {"finished": finished, "rounds": rounds, "seconds": seconds, "landed": landed.duplicate(), "thrown": thrown.duplicate(),
		"blocked": int(tally.get("blocked", 0)), "slipped": int(tally.get("slipped", 0)), "takedowns": takedowns.duplicate(),
		"stuffed": int(tally.get("stuffed", 0)), "taps": taps.duplicate(), "escapes": int(tally.get("escape", 0)),
		"control_s": [control[0], control[1]], "best_combo": best_combo, "marks": marks,
		"goals": goals.map(func(g: Dictionary) -> Dictionary: return {"k": g.k, "n": g.n, "t": g.t, "at": goal_at(g), "ok": goal_met(g)}),
		"by": by.duplicate(), "taken": taken.duplicate(), "level_end": e.level, "points": points,
		"calls": [coach.done, coach.asked], "best_streak": coach.best, "knockout": e.finished, "winner": int(e.result.get("winner", -1)) if e.finished else -1}
