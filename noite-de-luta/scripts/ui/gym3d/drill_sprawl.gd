extends "res://scripts/ui/gym3d/drill.gd"
## Sprawl no apito: reação pura. O técnico apita, o quadril desce. Quem cai na finta perde a vez.
const M := ArenaBowl.METER
const TURNS := 10

var coach: RefCounted
var turn := 0
var wait := 1.0
var live := 0.0 ## tempo desde o apito; -1 fora da vez
var fake := 0.0
var clean := 0
var early := 0
var late := 0
var quick := 0.0
var _busy := 0.0
var _mates: Array = []
var _offs: Array[float] = []


func _setup() -> void:
	title = I18n.t("Sprawl no apito")
	length = 36.0
	left = length
	live = -1.0
	buttons = [["sprawl", "Sprawl"]]
	coach = ctx.coach
	var spot: Vector2 = ctx.get("spot", hero.at)
	var face: float = ctx.get("face", hero.yaw)
	var way := Vector2.from_angle(face)
	var side := way.orthogonal()
	hero.place(spot, face)
	hero.perform("sprawl", {"k": 0.0})
	hero.gaze = Vector3.INF
	coach.place(spot + way * 2.1 * M - side * 0.35 * M, face + PI)
	coach.perform("cruza")
	coach.gaze = hero.head
	_mates = (ctx.get("mates", []) as Array).slice(0, 2)
	var tall := size.y > size.x
	var from := Vector3(spot.x, 1.05 * M, spot.y) + Vector3(way.x, 0, way.y) * (1.5 if tall else 1.35) * M + Vector3(side.x, 0, side.y) * (2.7 if tall else 2.3) * M
	var lens: Vector3 = view.frame_shot(from, Vector3(spot.x, 0.72 * M, spot.y), 54.0 if tall else 46.0, [coach] + _mates)
	# Os colegas ficam do lado de lá: ninguém entra na frente da lente.
	var away := -signf(side.dot(Vector2(lens.x, lens.z) - spot))
	for i in _mates.size():
		var b: RefCounted = _mates[i]
		b.place(spot - way * (0.15 + 0.75 * i) * M + side * away * (1.35 + 1.15 * i) * M, face)
		b.perform("sprawl", {"k": 0.0, "blind": true})
		b.gaze = Vector3.INF
		_offs.append(-1.0)
	_arm()


func _arm() -> void:
	wait = rng.randf_range(0.85, 2.3)
	fake = rng.randf_range(0.35, wait - 0.35) if turn > 2 and rng.randf() < 0.34 and wait > 1.2 else -1.0
	live = -1.0


func _pressed(_id: String) -> void:
	if _busy > 0.0:
		return
	if live < 0.0:
		early += 1
		turn += 1
		flash(I18n.t("Antes do apito"), false)
		_drop()
		return
	var t := live
	live = -1.0
	turn += 1
	quick += 1.0 - smoothstep(0.24, 0.72, t)
	if t < 0.62:
		clean += 1
		flash(I18n.t("Relâmpago") if t < 0.34 else I18n.t("Boa"), true)
	else:
		late += 1
		flash(I18n.t("Devagar"), false)
	_drop()


func _drop() -> void:
	_busy = 0.95
	hero.act_data["k"] = 0.0
	AudioManager.play("queda_lona", -13.0, 0.08)
	AudioManager.vibrate(22)


func _run(delta: float) -> void:
	_move(delta)
	hero.tired = float(turn) / TURNS * 0.95
	if _busy > 0.0:
		return
	if turn >= TURNS:
		stop()
		return
	if live >= 0.0:
		live += delta
		if live > 1.0:
			late += 1
			turn += 1
			live = -1.0
			flash(I18n.t("Foi derrubado"), false)
			_drop()
		return
	wait -= delta
	if fake > 0.0:
		fake -= delta
		if fake <= 0.0:
			coach.perform("aquece", {"clip": "aquece_ombros"})
			flash(I18n.t("Fica…"), true)
	if wait <= 0.0:
		live = 0.0
		coach.perform("fala")
		AudioManager.play("batida_10s", -5.0)
		for i in _mates.size():
			_offs[i] = rng.randf_range(0.28, 0.60)


func _move(delta: float) -> void:
	if _busy > 0.0:
		_busy = maxf(0.0, _busy - delta)
		hero.act_data["k"] = 1.0 - _busy / 0.95
		if _busy <= 0.0:
			hero.act_data["k"] = 0.0
			coach.perform("cruza")
			_arm()
	for i in _mates.size():
		if _offs[i] >= 0.0:
			_offs[i] -= delta
			if _offs[i] < 0.0:
				_mates[i].act_data["going"] = 0.001
		var go := float(_mates[i].act_data.get("going", 0.0))
		if go > 0.0:
			go = minf(1.0, go + delta / 1.05)
			_mates[i].act_data["k"] = go if go < 1.0 else 0.0
			_mates[i].act_data["going"] = go if go < 1.0 else 0.0


func _run_out(delta: float) -> void:
	_move(delta)


func _parts() -> Array:
	return [[I18n.t("Reação"), clampf(quick / maxf(1.0, turn - early) * 1.15, 0.0, 1.0), 0.5], [I18n.t("Acerto"), float(clean) / TURNS, 0.5]]


func _paint(s: float) -> void:
	var r := 9.0 * s
	var x := size.x * 0.5 - (TURNS - 1) * 13.0 * s
	for i in TURNS:
		var c := Vector2(x + 26.0 * s * i, 96 * s)
		draw_circle(c, r, INK, true, -1.0, true)
		if i < turn:
			draw_circle(c, r * 0.72, Color.WHITE, true, -1.0, true)
	if live >= 0.0:
		var text := I18n.t("Já!").to_upper()
		draw_rect(Rect2(size.x * 0.5 - 90 * s, 118 * s, 180 * s, 78 * s), RED)
		draw_string(_bold, Vector2(size.x * 0.5 - 90 * s, 176 * s), text, HORIZONTAL_ALIGNMENT_CENTER, 180 * s, roundi(56 * s), Color.WHITE)
