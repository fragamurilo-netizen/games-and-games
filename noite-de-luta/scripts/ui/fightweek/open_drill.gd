extends "res://scripts/ui/gym3d/drill_mitts.gd"
## Treino aberto: a mesma manopla, agora com plateia. A regra vem da escolha do atleta: dar show (variedade e golpe bonito levantam a
## casa), atender a torcida (ela grita o golpe), treinar sério (a manopla de sempre) ou esconder o jogo (a arma boa não sai).

## Quanto cada golpe mexe com quem está vendo.
const SPARK := {"jab": 10, "jab_corpo": 12, "direto": 14, "direto_corpo": 15, "gancho": 17, "gancho_tras": 18, "corpo": 18, "corpo_tras": 18, "upper": 20, "upper_frente": 20,
	"overhand": 22, "cotovelo": 26, "cotovelo_frente": 25, "chute_baixo": 16, "baixo_frente": 15, "chute": 24, "chute_frente": 23, "frontal": 24, "frontal_frente": 22,
	"joelho": 28, "lateral": 32, "alto_frente": 36, "chute_alto": 38}
## O que a torcida pede.
const ASKS := [["chute_alto"], ["joelho"], ["chute", "chute"], ["jab", "direto", "gancho"], ["upper", "gancho"], ["jab", "jab", "chute_alto"], ["esquiva", "direto"], ["gancho", "corpo"],
	["jab", "chute"], ["direto", "joelho"], ["corpo", "upper", "gancho"]]
## Onde a manopla recebe o que a da academia não pede.
const SPOTS := {
	"gancho_tras": [1, Vector3(1.42, -0.02, -0.80), Vector3(-0.35, 0, 0.9)],
	"overhand": [1, Vector3(1.50, 0.18, -0.35), Vector3(-0.7, 0.6, 0.2)],
	"upper_frente": [0, Vector3(1.32, -0.62, 0.30), Vector3(-0.3, 0.95, 0)],
	"jab_corpo": [0, Vector3(1.45, -1.20, 0.40), Vector3(-1, 0, 0)],
	"direto_corpo": [1, Vector3(1.45, -1.20, -0.40), Vector3(-1, 0, 0)],
	"corpo_tras": [1, Vector3(1.18, -1.20, -0.72), Vector3(-0.35, 0, 0.9)],
	"cotovelo": [1, Vector3(1.10, 0.05, -0.62), Vector3(-0.4, 0, 0.9)],
	"cotovelo_frente": [0, Vector3(1.10, 0.05, 0.62), Vector3(-0.4, 0, -0.9)],
	"chute_frente": [0, Vector3(1.15, -1.25, 0.95), Vector3(-0.5, 0, -0.85)],
	"alto_frente": [0, Vector3(1.15, 0.05, 0.95), Vector3(-0.5, 0, -0.85)],
	"frontal": [1, Vector3(1.25, -1.25, 0.05), Vector3(-1, 0.1, 0)],
	"frontal_frente": [0, Vector3(1.25, -1.25, -0.05), Vector3(-1, 0.1, 0)],
	"lateral": [0, Vector3(1.25, -1.10, 0.05), Vector3(-1, 0, 0)],
	"chute_baixo": [1, Vector3(0.95, -2.15, -0.70), Vector3(-0.5, 0.3, 0.8)],
	"baixo_frente": [0, Vector3(0.95, -2.15, 0.70), Vector3(-0.5, 0.3, -0.8)],
}

signal shouted(power: float, kind: String)

var rule := "serio"
var heat := 0.18 ## a casa, de 0 a 1
var booms := 0
var secret: Array = []
var kept := 0
var leaks := 0
var asked := 0
var pleased := 0
var _recent: Array = []
var _hide_t := -1.0 ## tempo desde que a mão pediu a arma guardada
var _heat_sum := 0.0
var _heat_n := 0


func _setup() -> void:
	super._setup()
	title = I18n.t("Treino aberto")
	length = 30.0
	left = length
	heat = 0.25 if rule != "serio" else 0.15
	if rule == "show":
		pause = 1.7
		hands.ask = ""


func _bank() -> Array:
	match rule:
		"show":
			return [{"k": "casa", "n": 2, "t": I18n.t("Levantar a casa 2 vezes")}, {"k": "tipos", "n": 9, "t": I18n.t("9 golpes diferentes")}, {"k": "altos", "n": 4, "t": I18n.t("4 chutes altos")}]
		"torcida":
			return [{"k": "calls", "n": 7, "t": I18n.t("7 pedidos da torcida")}, {"k": "chain", "n": 16, "t": I18n.t("16 sem errar")}, {"k": "afiado", "n": 9, "t": I18n.t("9 respostas rápidas")}]
		"esconder":
			return [{"k": "guardou", "n": 4, "t": I18n.t("Guardar a arma 4 vezes")}, {"k": "despiste", "n": 3, "t": I18n.t("3 despistes")}, {"k": "chain", "n": 18, "t": I18n.t("18 sem errar")}]
	return super._bank()


func _spot(key: String) -> Array:
	return SPOTS[key] if SPOTS.has(key) else MARKS[key]


func _hand(key: String) -> int:
	var s := int(_spot(key)[0])
	return 1 - s if southpaw() else s


func _mark(key: String) -> Vector3:
	var v: Vector3 = _spot(key)[1]
	return Vector3(v.x, v.y, -v.z) if southpaw() else v


func _palm(key: String) -> Vector3:
	var v: Vector3 = _spot(key)[2]
	return Vector3(v.x, v.y, -v.z) if southpaw() else v


## Onde a manopla vai estar quando o golpe chegar.
func _pad_at(key: String) -> Vector3:
	var face: Basis = coach.root.global_transform.basis
	return (coach.chest_at as Vector3) + face.y * 0.45 * coach.u + face * (_mark(key) * coach.u)


# --- O que a casa sente -----------------------------------------------------------------------

func _warm(v: float) -> void:
	heat = clampf(heat + v, 0.05, 1.0)
	if heat >= 1.0:
		booms += 1
		heat = 0.34
		flash(I18n.t("A casa veio abaixo"), true)
		_gain(400.0 * mult())
		_score_goal("casa", 1)
		shouted.emit(1.0, "explode")
		AudioManager.vibrate(60)


func _next() -> void:
	match rule:
		"show":
			return
		"torcida":
			if combo.is_empty() or combo_i >= combo.size():
				_order(ASKS[rng.randi() % ASKS.size()], 1.0)
				asked += 1
				shouted.emit(0.45, "grito")
		"esconder":
			if (combo.is_empty() or combo_i >= combo.size()) and not secret.is_empty() and rng.randf() < 0.42:
				_ask_secret()
				return
	super._next()
	cue_len *= 1.18 if rule == "torcida" else 1.0


func _ask_secret() -> void:
	combo = []
	cue = String(secret[rng.randi() % secret.size()])
	cue_len = lerpf(1.25, 0.85, 1.0 - left / length)
	cue_t = 0.0
	_hide_t = 0.0
	hands.ask = ""
	var marks: Array = [null, null]
	marks[_hand(cue)] = _mark(cue)
	coach.act_data.marks = marks
	AudioManager.play("bate", -12.0, 0.1)


func _want(move: String) -> void:
	if not on or over:
		return
	if rule == "show":
		touch = hands.touch
		pad = hands.pad
		if _clock < _free_at:
			_queue = move
			_queue_t = 0.30
			return
		_free(move)
		return
	if _hide_t >= 0.0:
		touch = hands.touch
		pad = hands.pad
		if _clock < _free_at:
			return
		_decoy(move)
		return
	super._want(move)


## Pediram a arma guardada. Soltar outra engana quem está filmando; soltar a própria entrega o jogo.
func _decoy(move: String) -> void:
	var shown := _kin(move, cue)
	hero.perform("golpe", {"k": move, "pick": rng.randi() % 4, "target": coach.hands[_hand(cue)]})
	hero._blend = maxf(hero._blend, 0.5)
	_hits.append([Moves.seconds_to_hit(move), move])
	_free_at = _clock + Moves.seconds_to_hit(move) * 0.7
	if shown:
		leaks += 1
		chain = 0
		flash(I18n.t("O rival anotou"), false)
		AudioManager.play("notify_bad", -8.0)
		AudioManager.vibrate(50)
		shouted.emit(0.6, "uuuh")
	else:
		kept += 1
		_gain(150.0 * mult())
		_grow(2)
		_score_goal("guardou", 1)
		_score_goal("despiste", 1)
		flash(I18n.t("Despistou"), true)
		_warm(0.10)
	_clear_cue(0.55)


func _clear_cue(pause_s: float) -> void:
	cue = ""
	combo = []
	_hide_t = -1.0
	wait = pause_s
	coach.act_data.marks = [null, null]


## Golpe livre: a manopla corre para receber.
func _free(move: String) -> void:
	_queue = ""
	idle = 0.0
	var marks: Array = [null, null]
	marks[_hand(move)] = _mark(move)
	coach.act_data.marks = marks
	cue = move
	hero.perform("golpe", {"k": move, "pick": rng.randi() % 4, "target": _pad_at(move)})
	hero._blend = maxf(hero._blend, 0.45)
	_hits.append([Moves.seconds_to_hit(move), move])
	_free_at = _clock + Moves.seconds_to_hit(move) + (0.22 if int((Moves.STRIKES[move] as Dictionary).hand) < 0 else 0.03)
	hit += 1


func _contact(move: String) -> void:
	super._contact(move)
	if rule != "show":
		_warm(float(SPARK[move]) * 0.0011 * (1.0 + 0.15 * mult()) * (1.7 if rule == "torcida" else 1.0))
		return
	var spark := float(SPARK[move])
	var same := not _recent.is_empty() and _kin(String(_recent[-1]), move)
	var seen := _recent.slice(-4).any(func(x: String) -> bool: return _kin(x, move))
	var fresh := 0.22 if same else (0.60 if seen else 1.0)
	_recent.append(move)
	if not used.has(move):
		used[move] = true
		_score_goal("tipos", 1)
	if move in ["chute_alto", "alto_frente"]:
		_score_goal("altos", 1)
	_gain(spark * 4.0 * fresh * mult())
	if same:
		_drop(I18n.t("De novo?"))
	else:
		_grow(1 if fresh < 1.0 else 2)
	_warm(spark / 38.0 * 0.135 * fresh * (1.0 + 0.10 * (mult() - 1)))
	if spark >= 26.0 and fresh > 0.5:
		shouted.emit(0.5 + spark / 90.0, "uuuh")
		_pop("+%d" % roundi(spark * 4.0 * fresh * mult()), true, _pad_at(move))


func _step() -> void:
	super._step()
	if combo.is_empty() and rule == "torcida":
		pleased += 1
		_warm(0.22)
		shouted.emit(0.8, "grito")


func _wrong() -> void:
	super._wrong()
	_warm(-0.10)


func _run(delta: float) -> void:
	_heat_sum += heat * delta
	_heat_n += 1
	heat = maxf(0.05, heat - delta * (0.055 if rule != "show" else 0.075 + 0.10 * smoothstep(0.8, 1.8, idle)))
	if rule == "show":
		var was := idle
		_strikes_free(delta)
		if was < pause and idle >= pause:
			_drop(I18n.t("Esfriou"))
		_follow_hands(delta)
		_tick_view(delta)
		return
	if _hide_t >= 0.0:
		_hide_t += delta
		cue_t = 0.0
		if _hide_t >= cue_len:
			kept += 1
			_gain(70.0 * mult())
			_grow(1)
			_score_goal("guardou", 1)
			flash(I18n.t("Guardou"), true)
			_clear_cue(0.45)
	super._run(delta)


func _strikes_free(delta: float) -> void:
	_clock += delta
	idle += delta
	_land(delta)
	if _queue != "":
		_queue_t -= delta
		if _clock >= _free_at:
			_free(_queue)
		elif _queue_t <= 0.0:
			_queue = ""


func _parts() -> Array:
	var house := clampf(booms * 0.24 + _heat_sum / length * 0.9, 0.0, 1.0)
	match rule:
		"show":
			return [[I18n.t("Casa"), house, 0.55], [I18n.t("Variedade"), clampf(used.size() / 10.0, 0.0, 1.0), 0.25], [I18n.t("Embalo"), clampf(top_chain / 26.0, 0.0, 1.0), 0.20]]
		"torcida":
			return [[I18n.t("Pedidos"), clampf(float(pleased) / maxf(1.0, asked) * minf(1.0, pleased / 7.0 + 0.2), 0.0, 1.0), 0.50], [I18n.t("Reflexo"), quick / maxf(1.0, hit + ducked), 0.20], [I18n.t("Casa"), house, 0.30]]
		"esconder":
			return [[I18n.t("Segredo"), clampf(1.0 - 0.34 * leaks, 0.0, 1.0) * minf(1.0, kept / 4.0 + 0.3), 0.60], [I18n.t("Precisão"), clampf(float(hit + ducked) / maxf(1.0, cues) - _late * 0.02, 0.0, 1.0), 0.40]]
	return super._parts()


func bot(_at: float) -> void:
	if rule == "show":
		if _clock >= _free_at + 0.12:
			var deck := ["jab", "direto", "gancho", "chute_alto", "upper", "joelho", "corpo", "chute", "cotovelo", "lateral"]
			_want(deck[(_recent.size()) % deck.size()])
		return
	if _hide_t >= 0.0:
		if _hide_t > 0.4:
			_want("jab" if cue != "jab" else "direto")
		return
	super.bot(_at)


# --- Desenho ----------------------------------------------------------------------------------

func _paint(s: float) -> void:
	_board(s)
	if _hide_t >= 0.0:
		_secret_sign(s)
	elif rule != "show":
		_call_row(s, size.y > size.x)
	_floaters(s)
	_house(s)


## O barulho da casa em pé, do lado direito: encheu, ela vem abaixo.
func _house(s: float) -> void:
	var tall := size.y > size.x
	var bars := 22
	var high := (236.0 if tall else 300.0) * s
	var wide := 30.0 * s
	var x := size.x - 20.0 * s - wide
	var y := (100.0 if tall else 74.0) * s
	draw_rect(Rect2(x - 7.0 * s, y - 7.0 * s, wide + 14.0 * s, high + 14.0 * s), Color(INK, 0.72))
	var cell := high / bars
	for i in bars:
		var v := float(i) / bars
		var on_it := v < heat
		var tint := (RED if v > 0.72 else Color.WHITE) if on_it else Color(1, 1, 1, 0.13)
		var w := wide * (0.52 + 0.48 * v) * (1.0 if not on_it or AppSettings.reduce_motion else 0.86 + 0.14 * absf(sin(_clock * 13.0 + i * 1.7)))
		draw_rect(Rect2(x + (wide - w) * 0.5, y + high - (i + 1) * cell, w, cell * 0.62), tint)
	for i in mini(booms, 6):
		draw_circle(Vector2(x + wide * 0.5 + (i - (mini(booms, 6) - 1) * 0.5) * 11.0 * s, y + high + 20.0 * s), 4.0 * s, RED)


## A mão pede a arma guardada: o nome vem riscado com fita.
func _secret_sign(s: float) -> void:
	var tall := size.y > size.x
	var text := I18n.t(String(Hands.NAMES[cue])).to_upper()
	var px := roundi(46.0 * s)
	var w := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var y := (400.0 if tall else 128.0) * s
	var x := (size.x - w) * 0.5
	draw_rect(Rect2(x - 20.0 * s, y - 44.0 * s, w + 40.0 * s, 62.0 * s), Color(INK, 0.80))
	draw_string(_bold, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, 0.9))
	TapeBox.paint(get_canvas_item(), Rect2(x - 26.0 * s, y - 21.0 * s, (w + 52.0 * s) * clampf(_hide_t / 0.16, 0.0, 1.0), 9.0 * s), RED, 4.0 * s)
	draw_rect(Rect2(x - 20.0 * s, y + 20.0 * s, (w + 40.0 * s) * clampf(1.0 - _hide_t / cue_len, 0.0, 1.0), 4.0 * s), Color.WHITE)
