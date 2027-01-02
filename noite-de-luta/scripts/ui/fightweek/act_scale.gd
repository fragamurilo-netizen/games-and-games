extends "res://scripts/ui/fightweek/week_act.gd"
## Pesagem: o rival sobe primeiro, depois é a vez do atleta. O número demora um segundo a mais do que devia, e quem bateu o peso ganha
## oito segundos de palco: poses na onda dos flashes, sem repetir, com a plateia respondendo. Quem estourou ouve a casa inteira.
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const WAVE := 1.5 ## segundos entre uma onda de flashes e a outra
const SHOW := 10.0
## Gesto -> [pose, dados, segundos]
const POSES := {"serio": [["muque", {"kind": 1}], ["muque", {"kind": 0}]], "torcida": [["plateia", {}]], "festa": [["orelha", {}], ["muque", {"kind": 2}]], "apontar": [["aponta", {}], ["quieto", {}]]}

var _res := {}
var _side := 0
var _digits := ""
var _lock := false
var _phase := "abre"
var _shake := 0.0
var _target := 0.0
var _show_t := 0.0
var _score := 0.0
var _points := 0
var _last := ""
var _count := {"serio": 0, "torcida": 0, "festa": 0, "apontar": 0}
var _word_t := 9.0
var _word := ""
var _word_ok := true
var _pose_t := 9.0
var _best_wave := -1
var _float: Array = []


func _enter() -> void:
	_side = 0 if f.id == b.a else 1
	_res = Career.weigh_in(w, b)
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var host: RefCounted = cast.host
	stand(me, stage.spots.entrada_a, 0.0)
	stand(host, Vector2(-1.15, -0.70), 0.55)
	host.perform("cruza", {})
	stand(op, stage.spots.entrada_b * Vector2(0.62, 1.0), PI)
	if cast.has("oficial"):
		stand(cast.oficial, stage.spots.oficial, PI + 0.5)
		cast.oficial.perform("anota", {})
	noise = 0.35
	_flash_rate = [0.4, 1.0, 1.8, 3.0][n]
	_digits = "--"
	if stage.screen != null:
		stage.screen.text = "--"
	frame(Vector3(0.1, 1.25, -0.3), Vector2(6.4 if not tall() else 3.4, 3.0), Vector3(0.12, 0.09, 1.0), 32.0, free_area(false), true, 0.14, 5.0, true)
	after(0.3, func() -> void: say(host, host.label, I18n.t("Na balança: %s!") % o.display_name(), 2, 60.0))
	after(0.6, func() -> void: walk(op, stage.spots.balanca, PI * 0.5, 1.5, _rival_up))


## O número fica no alto da tela; o rosto cabe embaixo dele.
func _stage_area() -> Rect2:
	return Rect2(0.03, 0.22, 0.94, 0.55) if tall() else Rect2(0.15, 0.24, 0.70, 0.62)


func _kg(i: int, first := false) -> float:
	var list: Array = _res.get("first_kg", _res.kg) if first else _res.kg
	return float(list[i])


# --- O rival ----------------------------------------------------------------------------------

func _rival_up() -> void:
	hush()
	_phase = "rival"
	_roll(_kg(1 - _side), 1.0, func() -> void:
		var missed: bool = o.id in (_res.missed as Array)
		_call_weight(o, _kg(1 - _side), missed)
		var pick := "serio"
		for e: Dictionary in SemanaLuta.estado(w, b).feitos:
			if int(e.fid) == o.id and String(e.passo) == "pesagem":
				pick = String(e.k)
		if missed:
			roar(0.9, "vaia")
			noise = 0.55
		else:
			roar(0.75, "grito")
			var p: Array = (POSES[pick] as Array)[0]
			(cast.op as RefCounted).perform(String(p[0]), (p[1] as Dictionary).duplicate())
		after(2.0, func() -> void:
			hush()
			(cast.op as RefCounted).perform("")
			walk(cast.op, stage.spots.fica_b, PI * 0.62, 1.4)
			after(0.5, _call_me)))


func _call_me() -> void:
	var host: RefCounted = cast.host
	_phase = "chama"
	_digits = "--"
	_lock = false
	noise = 0.5
	say(host, host.label, I18n.t("E agora: %s!") % f.display_name(), 2, 60.0)
	(cast.op as RefCounted).gaze = (cast.me as RefCounted).head
	walk(cast.me, stage.spots.balanca, PI * 0.5, 1.45, _me_up)
	frame(Vector3(-1.0, 1.10, -0.9), Vector2(3.6 if not tall() else 2.5, 2.2), Vector3(0.45, 0.06, 1.0), 32.0, free_area(false), true, 0.10, 4.0, tall())
	after(0.8, func() -> void: roar(0.8, "grito"))


# --- O número ---------------------------------------------------------------------------------

func _roll(to: float, sec: float, done: Callable) -> void:
	_target = to
	_lock = false
	_shake = sec
	after(sec, func() -> void:
		_lock = true
		_digits = Fmt.dec(to, 1)
		AudioManager.play("bate", -14.0)
		done.call())


func _me_up() -> void:
	hush()
	_phase = "balanca"
	var me: RefCounted = cast.me
	me.gaze = Vector3(0, 1.5, 9) * M
	noise = 0.12
	AudioManager.play("torcida_suspense", -12.0)
	frame(Vector3(0.14, 1.22, -0.75), Vector2(1.20, 1.15), Vector3(0.14, -0.02, 1.0), 26.0, _stage_area(), true, 0.12, 3.4)
	_roll(_kg(_side, true), 3.0, _told)


func _told() -> void:
	var top := float(_res.limit)
	var first := _kg(_side, true)
	if first <= top + 0.001:
		_made()
		return
	# Passou: a sala percebe antes do locutor.
	roar(0.85, "uuuh")
	noise = 0.4
	AudioManager.vibrate(120)
	_stamp("+" + Fmt.kg(first - top), false)
	(cast.me as RefCounted).perform("cruza", {})
	say(cast.host, cast.host.label, I18n.t("%s. Acima do limite.") % Fmt.kg(first), 2, 60.0)
	if _res.has("first_kg") and _kg(_side) <= top + 0.001:
		after(2.6, func() -> void:
			hush()
			_phase = "volta"
			_digits = "--"
			say(cast.host, cast.host.label, I18n.t("Uma hora depois, atrás da toalha."), 2, 60.0)
			_roll(_kg(_side), 2.2, _made))
	else:
		after(2.4, _missed)


func _made() -> void:
	_call_weight(f, _kg(_side), false)
	_stamp(I18n.t("Peso batido"), true)
	roar(1.0, "explode")
	noise = 0.5
	AudioManager.vibrate(50)
	view.kick_camera(0.3)
	(cast.me as RefCounted).perform("muque", {"kind": 1})
	after(1.5, _spotlight)


func _call_weight(who: Fighter, kg: float, missed: bool) -> void:
	say(cast.host, cast.host.label, (I18n.t("%s: %s. Não bateu o peso!") if missed else I18n.t("%s: %s!")) % [who.short_name(), Fmt.kg(kg)], 2, 64.0)


# --- Oito segundos de palco -------------------------------------------------------------------

func _spotlight() -> void:
	hush()
	_phase = "palco"
	_show_t = 0.0
	_gestures()
	frame(Vector3(0.0, 1.16, -0.75), Vector2(1.45 if not tall() else 1.25, 1.85), Vector3(-0.10, -0.06, 1.0), 30.0, free_area(true) if not tall() else Rect2(0.0, 0.10, 1.0, 0.52), true, 0.06, SHOW)


func _gestures() -> void:
	var rows: Array = []
	for it: Array in [["serio", "Muque"], ["torcida", "Pedir barulho"], ["festa", "Mão no ouvido"], ["apontar", "Apontar para %s"]]:
		var text := I18n.t(String(it[1]))
		rows.append({"k": it[0], "t": text % o.short_name() if text.contains("%s") else text})
	offer(rows)
	options_t = 1.0


func _wave() -> float:
	return 0.5 - 0.5 * cos(_show_t / WAVE * TAU)


func _chosen(key: String, _i: int) -> void:
	if _phase == "culpa":
		_own_up(key)
		return
	var me: RefCounted = cast.me
	var gap := absf(fposmod(_show_t / WAVE + 0.5, 1.0) - 0.5) * WAVE
	# O pico da onda fica no meio do ciclo.
	var off := absf(fposmod(_show_t / WAVE, 1.0) - 0.5) * WAVE
	var wave := floori(_show_t / WAVE)
	var hit := off < 0.24
	var fresh := key != _last
	var gain := (1.0 if hit else 0.35) * (1.0 if fresh else 0.4)
	if wave == _best_wave:
		gain *= 0.35
	elif hit:
		_best_wave = wave
	gap = gain
	_score += gap
	var got := roundi(100.0 * gain)
	_points += got
	_float.append(["+%d" % got, 0.0, hit and fresh])
	_last = key
	_count[key] = int(_count[key]) + 1
	var rows: Array = POSES[key]
	var p: Array = rows[int(_count[key]) % rows.size()]
	if key == "apontar":
		me.turn_to(((cast.op as RefCounted).at - me.at).angle(), 1.0, 30.0)
		(cast.op as RefCounted).gaze = me.head
	else:
		me.turn_to(PI * 0.5, 1.0, 30.0)
	me.gaze = (cast.op as RefCounted).head if key == "apontar" else Vector3(0, 1.5, 9) * M
	me.perform(String(p[0]), (p[1] as Dictionary).duplicate())
	_pose_t = 0.0
	if hit and fresh:
		roar(0.65 + 0.35 * minf(1.0, _score / 4.0), "grito" if key != "festa" else "aplauso")
		for i in 3:
			view.pop(1.0)
		AudioManager.play("flash", -14.0, 0.1)
		AudioManager.vibrate(25)
		if key == "apontar":
			roar(0.9, "uuuh")
	chosen = -1
	options_t = 1.0
	_down = -1


func _missed() -> void:
	hush()
	_phase = "culpa"
	noise = 0.45
	roar(0.7, "vaia")
	offer([{"k": "serio", "t": I18n.t("Olhar para a frente e assumir")}, {"k": "torcida", "t": I18n.t("Pedir desculpa para a torcida")}, {"k": "apontar", "t": I18n.t("Encarar %s assim mesmo") % o.short_name()}], 9.0)
	frame(Vector3(0.0, 1.20, -0.75), Vector2(1.2, 1.45), Vector3(0.10, 0.0, 1.0), 28.0, free_area(true), true, 0.08, 8.0)


func _own_up(key: String) -> void:
	_phase = "fim"
	after(0.3, func() -> void:
		options = []
		if key == "torcida":
			(cast.me as RefCounted).perform("fala", {})
			roar(0.5, "aplauso")
		elif key == "apontar":
			(cast.me as RefCounted).perform("aponta", {})
			roar(0.85, "vaia"))
	after(2.2, _finish.bind(key, 0.12, true))


func _late() -> void:
	_own_up("serio")


func _tick(delta: float) -> void:
	_word_t += delta
	_pose_t += delta
	for q: Array in _float:
		q[1] = float(q[1]) + delta
	_float = _float.filter(func(q: Array) -> bool: return float(q[1]) < 1.1)
	if _shake > 0.0:
		_shake -= delta
		var wide := clampf(_shake, 0.1, 1.6)
		_digits = Fmt.dec(maxf(0.0, _target + sin(clock * 23.0) * 0.45 * wide + sin(clock * 9.0) * 0.3 * wide), 1)
	if stage.screen != null and stage.screen.text != _digits:
		stage.screen.text = _digits
	if _phase == "culpa":
		burn(delta)
	elif _phase == "palco":
		_show_t += delta
		noise = 0.22 + 0.48 * _wave()
		_flash_rate = lerpf(0.5, 9.0, pow(_wave(), 4.0))
		if _pose_t > 1.35 and (cast.me as RefCounted).act != "":
			(cast.me as RefCounted).perform("")
		if _show_t >= SHOW:
			var key := "serio"
			for it: String in _count:
				if int(_count[it]) > int(_count[key]):
					key = it
			_phase = "fim"
			options = []
			_flash_rate = 2.0
			after(0.8, _finish.bind(key, clampf(0.12 + _score / 5.6, 0.0, 1.0), false))


func _finish(key: String, score: float, missed: bool) -> void:
	var me: RefCounted = cast.me
	me.perform("")
	var rows: Array = [[f.short_name(), Fmt.kg(_kg(_side)), not missed], [o.short_name(), Fmt.kg(_kg(1 - _side)), not (o.id in (_res.missed as Array))], [I18n.t("Limite"), Fmt.kg(float(_res.limit)), true]]
	close({"k": key, "s": score, "mark": 0.0 if missed else float(_points), "unit": " " + I18n.t("pts"), "head": I18n.t("Não bateu o peso") if missed else I18n.t("Peso batido"), "rows": rows})


func _stamp(text: String, good: bool) -> void:
	_word = text
	_word_ok = good
	_word_t = 0.0


func bot(_t: float, bad := false) -> void:
	if _phase == "palco" and _pose_t > (0.5 if bad else 0.9):
		var off := absf(fposmod(_show_t / WAVE, 1.0) - 0.5) * WAVE
		if bad or off < 0.10:
			_take(0 if bad else floori(_show_t / WAVE) % 4)
	elif _phase == "culpa" and options_t > 1.0 and chosen < 0:
		_take(1)


func _paint(s: float) -> void:
	# O número grande, para quem está vendo de casa.
	if _phase in ["rival", "balanca", "volta"] or _phase in ["abre", "chama"] and _lock:
		var wide := 220.0 * s
		var y := (90.0 if tall() else 46.0) * s
		var x := (size.x - wide) * 0.5
		var over := _lock and _target > float(_res.limit) + 0.001
		draw_rect(Rect2(x, y, wide, 74.0 * s), PLATE)
		draw_string(_bold, Vector2(x, y + 57.0 * s), _digits, HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(62.0 * s), Color.WHITE if not _lock else (Color("#FF5A4A") if over else GREEN))
	if _phase == "palco":
		var first: Rect2 = _cells[0] if not _cells.is_empty() else Rect2(16.0 * s, size.y - 250.0 * s, 300.0 * s, 1.0)
		var wide := first.size.x
		var x := first.position.x
		var y := first.position.y - 34.0 * s
		# A onda chega no centro: pose ali.
		var t := fposmod(_show_t / WAVE, 1.0)
		var mid := x + wide * 0.5
		var near := absf(t - 0.5) * WAVE < 0.24
		draw_rect(Rect2(x, y, wide, 3.0 * s), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(mid - 30.0 * s, y - 7.0 * s, 60.0 * s, 17.0 * s), Color(1, 1, 1, 0.95 if near else 0.30), near, -1.0 if near else 2.0 * s)
		for side: float in [-1.0, 1.0]:
			var px := mid + side * (0.5 - t) * wide if t < 0.5 else mid + side * (t - 0.5) * wide * 0.25
			draw_circle(Vector2(px, y + 1.5 * s), 9.0 * s, Color(RED, 1.0 if t < 0.5 else 1.0 - (t - 0.5) * 3.0))
		draw_string(_bold, Vector2(x, y - 20.0 * s), Fmt.thousands(_points), HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(36.0 * s), Color.WHITE)
		draw_rect(Rect2(x, y + 18.0 * s, wide * clampf(1.0 - _show_t / SHOW, 0.0, 1.0), 4.0 * s), RED)
		for q: Array in _float:
			var k2 := float(q[1])
			draw_string(_bold, Vector2(x, y - (54.0 + 30.0 * k2) * s), String(q[0]), HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(28.0 * s), Color(GREEN if bool(q[2]) else Color.WHITE, 1.0 - smoothstep(0.7, 1.1, k2)))
	shout(s, _word, _word_t, Color.WHITE if _word_ok else Color("#FF8A7A"), 0.66, 60.0)
