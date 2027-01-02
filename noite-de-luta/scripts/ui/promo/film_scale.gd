extends "res://scripts/ui/promo/film_base.gd"
## A pesagem vista da plateia: um sobe, o número treme e trava, ele posa; depois o outro. Quem passou do limite ouve a casa. Os quilos
## são os de `Career.weigh_in`, já resolvidos no mundo.
const POSE := {"serio": ["muque", {"kind": 1}], "torcida": ["plateia", {}], "festa": ["orelha", {}], "apontar": ["aponta", {"up": 0.06}]}

var _digits := "--"
var _lock := false
var _shake := 0.0
var _target := 0.0
var _turn := -1
var _show := false


func _enter() -> void:
	meter = false
	stand(cast.me, stage.spots.entrada_a, 0.0)
	stand(cast.op, stage.spots.entrada_b, PI)
	stand(cast.host, Vector2(-1.15, -0.70), 0.55)
	cast.host.settle()
	mic_for(cast.host)
	cast.host.perform("quieto", {"low": 0.52})
	if cast.has("oficial"):
		stand(cast.oficial, stage.spots.oficial, PI + 0.5)
		cast.oficial.perform("anota", {})
	noise = 0.35
	_flash_rate = [0.4, 1.0, 1.6, 2.4][n]
	frame(Vector3(0.1, 1.25, -0.3), Vector2(6.4 if not tall() else 3.4, 3.0), Vector3(0.12, 0.09, 1.0), 32.0, Rect2(0, 0, 1, 1), true, 0.12, 6.0, true)
	after(2.2, _call.bind(0))


func _kg(i: int) -> float:
	return float((b.weigh.kg as Array)[i])


func _missed(i: int) -> bool:
	return [f, o][i].id in (b.weigh.get("missed", []) as Array)


func _call(i: int) -> void:
	clear_queue()
	hush()
	_turn = i
	_show = false
	_digits = "--"
	_lock = false
	var who: RefCounted = [cast.me, cast.op][i]
	var x: Fighter = [f, o][i]
	var side := -1.0 if i == 0 else 1.0
	cast.host.gaze = eyes_of(who)
	say(cast.host, cast.host.label, I18n.t("Na balança: %s!") % x.display_name(), 2, 40.0)
	frame(Vector3(side * 1.9, 1.10, -0.9), Vector2(3.5 if not tall() else 2.3, 2.2), Vector3(-side * 0.42, 0.05, 1.0), 32.0, clear_area(), true, 0.12, 4.0)
	roar(0.7, "grito")
	after(2.0, func() -> void:
		hush()
		tag(x.display_name(), x.record_text(), i, 3.0))
	walk(who, stage.spots.balanca, FRONT, 1.2, _up.bind(i))


func _up(i: int) -> void:
	var who: RefCounted = [cast.me, cast.op][i]
	hush()
	untag()
	who.perform("calmo")
	who.gaze = Vector3(0, 1.5, 9) * M
	_show = true
	noise = 0.14
	frame(Vector3(0.14, 1.22, -0.75), Vector2(1.25, 1.18), Vector3(0.16, -0.01, 1.0), 26.0, Rect2(0.03, 0.22, 0.94, 0.50) if tall() else Rect2(0.15, 0.20, 0.70, 0.64), true, 0.10, 5.0)
	_target = _kg(i)
	_lock = false
	_shake = 2.4
	after(2.4, _told.bind(i))


func _told(i: int) -> void:
	_lock = true
	_shake = 0.0
	_digits = Fmt.dec(_target, 1)
	AudioManager.play("bate", -14.0)
	var who: RefCounted = [cast.me, cast.op][i]
	var x: Fighter = [f, o][i]
	var over := _missed(i)
	say(cast.host, cast.host.label, (I18n.t("%s: %s. Não bateu o peso!") if over else I18n.t("%s: %s!")) % [x.short_name(), Fmt.kg(_target)], 2, 46.0)
	if over:
		noise = 0.5
		roar(0.9, "vaia")
		after(0.5, func() -> void: who.perform("baixa", {}))
	else:
		noise = 0.45
		_flash_rate = 6.0
		roar(0.85, "grito")
		var pose: Array = POSE.get(_way(x), POSE.serio)
		after(0.4, func() -> void: who.perform(String(pose[0]), (pose[1] as Dictionary).duplicate()))
		after(1.2, func() -> void: frame(Vector3(0.0, 1.10, -0.75), Vector2(1.9, 2.0), Vector3(-0.10, -0.03, 1.0), 30.0, clear_area(), true, 0.06, 4.0, true))
	after(3.9, _down_.bind(i))


func _way(x: Fighter) -> String:
	for e: Dictionary in SemanaLuta.estado(w, b).feitos:
		if int(e.fid) == x.id and String(e.passo) == "pesagem":
			return String(e.k)
	return SemanaLuta.jeito(w, b, x, "pesagem")


func _down_(i: int) -> void:
	hush()
	_flash_rate = [0.4, 1.0, 1.6, 2.4][n]
	var who: RefCounted = [cast.me, cast.op][i]
	who.perform("calmo")
	who.gaze = Vector3.INF
	walk(who, stage.spots.fica_a if i == 0 else stage.spots.fica_b, PI * (0.38 if i == 0 else 0.62), 1.2)
	if i == 0:
		after(0.7, _call.bind(1))
		return
	_show = false
	frame(Vector3(0, 1.10, -0.3), Vector2(5.4 if not tall() else 2.8, 2.3), Vector3(0.05, 0.06, 1.0), 32.0, clear_area(), true, 0.10, 5.0)
	tag("%s × %s" % [f.short_name(), o.short_name()], "%s · %s" % [Fmt.kg(_kg(0)), Fmt.kg(_kg(1))], 2, 4.0)
	after(5.0, func() -> void: close({}))


func _tick(delta: float) -> void:
	super(delta)
	if _shake > 0.0 and not _lock:
		_shake -= delta
		var wide := clampf(_shake, 0.1, 1.6)
		_digits = Fmt.dec(maxf(0.0, _target + sin(clock * 23.0) * 0.45 * wide + sin(clock * 9.0) * 0.3 * wide), 1)
	if stage.screen != null and stage.screen.text != _digits:
		stage.screen.text = _digits
		stage.screen.modulate = Color("#FF4A3C") if not _lock or _missed(_turn) else Color("#4BE38A")


func _tap() -> void:
	if _turn < 0:
		_call(0)
	elif not _show and _turn >= 0 and walking([cast.me, cast.op][_turn]):
		clear_queue()
		stand([cast.me, cast.op][_turn], stage.spots.balanca, FRONT)
		_up(_turn)
	elif _show and not _lock:
		clear_queue()
		_told(_turn)
	elif _show:
		clear_queue()
		_down_(_turn)
	else:
		close({})
