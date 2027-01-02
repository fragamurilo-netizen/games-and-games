extends "res://scripts/ui/fightweek/week_act.gd"
## Treino aberto: a praça cheia, o tatame no palco e trinta segundos de manopla. Antes de calçar a luva ele escolhe o que vai mostrar,
## e a escolha muda a regra do treino (`open_drill.gd`).
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Drill := preload("res://scripts/ui/fightweek/open_drill.gd")
## Golpe que é a cara dele (OwnStyle) -> golpe do treino.
const WEAPON := {"jab": "jab", "direto": "direto", "gancho": "gancho", "gancho_tras": "gancho", "uppercut": "upper", "overhand": "direto", "chute_baixo": "chute", "chute_corpo": "chute", "chute_troca": "chute",
	"chute_alto": "chute_alto", "chute_pergunta": "chute_alto", "joelhada": "joelho", "joelhada_voadora": "joelho", "cotovelada": "gancho", "backfist": "gancho", "superman": "direto"}

var _drill: Drill
var _phase := "abre"
var _rule := "serio"


func _enter() -> void:
	var me: RefCounted = cast.me
	var coach: RefCounted = cast.coach
	stand(me, stage.spots.entrada_a * Vector2(0.62, 1.0), 0.3)
	stand(coach, stage.spots.tecnico, PI)
	coach.perform("manopla", {"marks": [null, null], "give": 0.0, "blind": true})
	me.gaze = Vector3(0, 1.4, 9) * M
	noise = 0.45
	_flash_rate = [0.5, 1.0, 1.8, 2.6][n]
	frame(Vector3(-0.5, 1.15, -0.6), Vector2(4.4 if not tall() else 2.9, 2.3), Vector3(0.16, 0.08, 1.0), 32.0, free_area(false), true, 0.16, 4.0, n > 0)
	after(0.3, func() -> void:
		say(null, I18n.t("Locutor"), I18n.t("Treino aberto de %s!") % f.display_name(), 2)
		roar(0.85, "grito"))
	after(0.5, func() -> void: walk(me, stage.spots.meio, PI * 0.5 - 0.3, 1.5, _pick))


func _pick() -> void:
	if _phase != "abre":
		return
	hush()
	_phase = "escolha"
	var me: RefCounted = cast.me
	me.perform("plateia", {})
	after(1.6, func() -> void:
		if _phase == "escolha":
			me.perform("encara", {"fists": 1.0}))
	frame(Vector3(stage.spots.meio.x, 1.10, stage.spots.meio.y), Vector2(1.5, 1.9), Vector3(-0.15, 0.02, 1.0), 30.0, free_area(true), true, 0.08, 8.0)
	var rows: Array = []
	for it: Array in [["show", "Dar show"], ["torcida", "Fazer o que a torcida pedir"], ["serio", "Treinar sério"], ["esconder", "Esconder o jogo"]]:
		rows.append({"k": it[0], "t": I18n.t(String(it[1]))})
	offer(rows)


func _chosen(key: String, _i: int) -> void:
	_rule = key
	after(0.3, _start)


## As duas armas que o rival mais quer ver.
func _weapons() -> Array:
	var out: Array = []
	for key: String in (OwnStyle.card(f)["armas"] as Array):
		var move := String(WEAPON.get(key, ""))
		if move != "" and move not in out and move not in ["jab"]:
			out.append(move)
	for move: String in ["chute_alto", "gancho", "joelho"]:
		if out.size() < 2 and move not in out:
			out.append(move)
	return out.slice(0, 2)


func _start() -> void:
	options = []
	hush()
	_phase = "treino"
	_cam = {}
	_hide_bar = true
	stage.crowd.clear(0.0)
	var me: RefCounted = cast.me
	me.perform("")
	me.gaze = Vector3.INF
	_drill = Drill.new()
	_drill.rule = _rule
	_drill.secret = _weapons() if _rule == "esconder" else []
	var best := float((Promo.state(w).rec as Dictionary).get("treino_aberto", 0.0))
	_drill.ctx = {"coach": cast.coach, "spot": ((stage.spots.meio + stage.spots.tecnico) * 0.5) * M, "face": 0.0, "w": w, "f": f,
		"marks": {"rows": [[f.short_name(), best, true]] if best > 0.0 else []}}
	_drill.touch = touch
	_drill.pad = pad
	add_child(_drill)
	_drill.shouted.connect(roar)
	_drill.finished.connect(_ended)
	_drill.begin(view, me, f.a("boxe"), rng.randi())
	if _rule == "esconder":
		var names: Array = _drill.secret.map(func(x: String) -> String: return I18n.t(String(Drill.Hands.NAMES[x])).to_lower())
		say(cast.coach, cast.coach.label, I18n.t("Tem gente do rival filmando. Guarda %s e %s.") % names, 2, 60.0)


func _tick(delta: float) -> void:
	if _phase == "treino" and _drill != null:
		_drill.step(delta)
		if _drill == null:
			return
		if _drill.on and said != "":
			hush()
		noise = _drill.heat * 0.85
		_flash_rate = 0.6 + 4.0 * _drill.heat


func _ended(score: float, parts: Array) -> void:
	_phase = "fim"
	_hide_bar = false
	var d := _drill
	var head_ := I18n.t("Bom treino")
	if _rule == "esconder":
		head_ = I18n.t("Nada vazou") if d.leaks == 0 else I18n.t("Mostrou demais")
	elif score > 0.74 or d.booms >= 3:
		head_ = I18n.t("Levantou a casa")
	elif score < 0.35:
		head_ = I18n.t("Treino morno")
	var rows: Array = []
	if _rule == "show":
		rows.append([I18n.t("A casa veio abaixo"), "%dx" % d.booms, d.booms > 0])
	for p: Array in parts:
		rows.append([String(p[0]), "%d%%" % roundi(float(p[1]) * 100.0), float(p[1]) >= 0.5])
	var mark := float(d.total())
	_drill = null
	d.queue_free()
	var me: RefCounted = cast.me
	var coach: RefCounted = cast.coach
	coach.perform("")
	coach.gaze = me.head
	stand(me, stage.spots.meio, PI * 0.5)
	me.perform("plateia", {})
	me.gaze = Vector3(0, 1.4, 9) * M
	roar(0.6 + 0.4 * score, "explode" if score > 0.6 else "aplauso")
	noise = 0.5
	frame(Vector3(stage.spots.meio.x, 1.10, stage.spots.meio.y), Vector2(1.9, 1.9), Vector3(-0.15, 0.02, 1.0), 30.0, free_area(false), true, 0.08, 4.0)
	after(2.2, func() -> void: close({"k": _rule, "s": score, "mark": mark, "unit": " " + I18n.t("pts"), "head": head_, "rows": rows}))


func bot(t: float, bad := false) -> void:
	if _phase == "escolha" and options_t > 0.9 and chosen < 0:
		_take(ROBOT)
	elif _phase == "treino" and _drill != null and not bad:
		_drill.bot(t)


## Qual das quatro o robô de teste escolhe.
static var ROBOT := 0
