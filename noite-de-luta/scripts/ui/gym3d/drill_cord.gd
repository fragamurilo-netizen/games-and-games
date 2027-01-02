extends "res://scripts/ui/gym3d/drill_strike.gd"
## Teto-solo: bola presa por elástico que volta na cara. Soco leve marca o ritmo; soco forte pontua mais e faz a bola
## voltar com vontade: ou o jogador sai da linha, ou acerta de novo quando ela vem.
const Ball := preload("res://scripts/ui/gym3d/cord_ball.gd")
const Sounds := preload("res://scripts/ui/gym3d/gym_sounds.gd")
const REF := 15000.0
const FACE := 0.43 ## quanto a bola volta até chegar no rosto, em metros

var ball: Ball
var counters := 0
var slipped := 0
var eaten := 0
var combo_gap := 2.0
var _out := 0.0 ## tempo fora da linha
var _past := false
var _ear: Sounds


func _setup() -> void:
	title = I18n.t("Teto-solo")
	length = 40.0
	left = length
	pause = 1.25
	tires = false
	ball = ctx.gym.balls[0]
	ball.set_process(false)
	var c := Vector2(ball.global_position.x, ball.global_position.z)
	var away: Vector2 = ((ctx.spot as Vector2) - c).normalized()
	hero.place(c + away * 0.66 * M, (-away).angle())
	_way = -away
	_ear = Sounds.new()
	add_child(_ear)
	_arm(false, true, true)
	hero.pose()
	ball.fit(hero.head.y / M + 0.02)
	_profile(c, [], true, 0.84)


func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(ball):
		ball.set_process(true)


func _bank() -> Array:
	return [
		{"k": "contra", "n": 10, "t": I18n.t("10 golpes na volta da bola")},
		{"k": "esquiva", "n": 6, "t": I18n.t("6 esquivas")},
		{"k": "chain", "n": 30, "t": I18n.t("30 sem perder")},
		{"k": "calls", "n": 4, "t": I18n.t("4 combinações do técnico")},
		{"k": "limpo", "n": 20, "t": I18n.t("20 segundos sem tomar")},
	]


func _target(_name: String) -> Vector3:
	return ball.middle() - Vector3(_way.x, 0, _way.y) * 0.10 * M


func _slip(side: float) -> void:
	if not on or over or _out > 0.0:
		return
	touch = hands.touch
	pad = hands.pad
	_out = 0.52
	_past = false
	var lean := side * (1.0 if hands.ahead > 0.0 else -1.0)
	hero.perform("esquiva", {"side": lean if lean != 0.0 else (-1.0 if southpaw() else 1.0)})
	_free_at = maxf(_free_at, _clock + 0.18)


func _run(delta: float) -> void:
	_strikes(delta)
	_out = maxf(0.0, _out - delta)
	_ball(delta)
	if chain > 0 and idle > pause:
		_drop(I18n.t("Parou"))
	if combo.is_empty():
		combo_gap -= delta
		if combo_gap <= 0.0:
			var bank := [["jab", "jab"], ["jab", "direto"], ["jab", "jab", "direto"], ["jab", "direto", "gancho"], ["direto", "gancho"], ["jab", "direto", "jab", "direto"], ["gancho", "direto", "gancho"]]
			_order(bank[rng.randi() % clampi(3 + int((length - left) / 8.0), 3, bank.size())], 4.2)
	else:
		combo_t -= delta
		if combo_t <= 0.0:
			combo = []
			combo_gap = 1.5
	_score_goal("limpo", int(length - left) if eaten == 0 else 0, false)
	_tick_view(delta)


func _run_out(delta: float) -> void:
	ball.tick(delta)
	super._run_out(delta)


## A bola anda; se voltou até o rosto, ou ele saiu da linha ou tomou.
func _ball(delta: float) -> void:
	var before: float = ball.drive(_way).x
	ball.tick(delta)
	var now: Vector2 = ball.drive(_way)
	if before > -FACE and now.x <= -FACE and now.y < 0.0:
		if _out > 0.0:
			slipped += 1
			idle = 0.0
			_gain(90.0 * mult())
			_grow(2)
			_pop(I18n.t("Passou"), true, hero.head + Vector3(0, 0.3 * M, 0))
			_score_goal("esquiva", 1)
			AudioManager.play("resvala", -12.0, 0.1)
		else:
			eaten += 1
			_drop(I18n.t("Na cara"))
			chain = 0
			_pop(I18n.t("Na cara"), false, hero.head + Vector3(0, 0.3 * M, 0))
			AudioManager.play("golpe_jab", -6.0, 0.06)
			AudioManager.vibrate(45)
			view.kick_camera(0.5)
			ball.hit(_way, 1.7)
			combo = []
			combo_gap = 1.0
			for g: Dictionary in goals:
				if String(g.k) == "limpo" and not bool(g.won):
					g.now = 0


func _contact(move: String) -> void:
	var st: Dictionary = Moves.STRIKES[move]
	var drive: Vector2 = ball.drive(_way)
	var wide := Vector2(ball.off).slide(_way).length()
	if drive.x > 0.20 or wide > 0.26:
		_pop(I18n.t("No ar"), false, ball.middle() + Vector3(0, 0.3 * M, 0))
		AudioManager.play("sopro_m", -10.0, 0.1)
		chain = chain / 2
		idle = 0.0
		return
	idle = 0.0
	landed += 1
	_studied(ball.middle() + Vector3(0, 0.3 * M, 0))
	_same = _same + 1 if move == _last else 0
	_last = move
	used[move] = int(used.get(move, 0)) + 1
	var power := float(st.power)
	var coming := clampf((-drive.y - 0.5) / 1.6, 0.0, 1.0)
	var counter := coming > 0.0
	_gain(70.0 * (0.55 + 0.55 * power) * (1.0 + 0.8 * coming) * ([1.0, 0.95, 0.7, 0.45][mini(_same, 3)] as float) * mult())
	_grow(2 if counter else 1)
	if counter:
		counters += 1
		_pop(I18n.t("Na volta"), true, ball.middle() + Vector3(0, 0.3 * M, 0))
		_score_goal("contra", 1)
	var flip := -1.0 if southpaw() else 1.0
	ball.hit(_way.rotated(float(st.z) * 0.55 * flip), 1.7 + 1.9 * power + 0.6 * coming)
	_smack(move, 0.35 + 0.35 * power, counter)
	_ear.hit("elastico", -12.0, 0.9 + 0.25 * power)
	if _follow(move):
		_gain(120.0 * combo.size() * mult())
		flash([I18n.t("Limpo"), I18n.t("Boa"), I18n.t("Isso!")][rng.randi() % 3], true)
		AudioManager.play("notify_good", -11.0)
		_score_goal("calls", 1)
		combo = []
		combo_gap = 1.2


func _tick_view(delta: float) -> void:
	super._tick_view(delta)
	_breathe(delta)


func bot(_at: float) -> void:
	var d: Vector2 = ball.drive(_way)
	if d.x < -0.10 and d.y < -1.6 and _clock < _free_at and _out <= 0.0:
		_slip(1.0)
		return
	if _clock < _free_at + 0.02 or _queue != "" or _out > 0.0:
		return
	# Solta o golpe para chegar quando a bola passar pelo meio.
	var w := TAU / Ball.LAP
	var t := 0.17
	var x := d.x * cos(w * t) + d.y / w * sin(w * t)
	if landed > 0 and (x > 0.14 or x < -0.30) and idle < 1.0:
		return
	_want(String(combo[combo_i]) if not combo.is_empty() else ["jab", "direto", "jab", "gancho"][landed % 4])


func _parts() -> Array:
	return [[I18n.t("Ritmo"), clampf(points / (REF * lerpf(0.9, 1.1, skill_k())), 0.0, 1.0), 0.5], [I18n.t("Tempo da bola"), clampf(float(counters) / maxf(1.0, landed) * 2.0, 0.0, 1.0), 0.25], [I18n.t("Defesa"), clampf(1.0 - eaten * 0.22 + slipped * 0.05, 0.0, 1.0), 0.25]]


func _paint(s: float) -> void:
	_board(s)
	_call_row(s, size.y > size.x)
	_floaters(s)
