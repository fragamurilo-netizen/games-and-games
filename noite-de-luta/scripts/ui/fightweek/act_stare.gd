extends "res://scripts/ui/fightweek/week_act.gd"
## Encarada: olho no olho, na altura do rosto do rival. O olhar escorrega sozinho e ele ajuda com o que tem: avança a cabeça, fala,
## ri, balança. Segurar os olhos dele no meio vai empurrando a linha até um dos dois desviar. Três segundos firmes e o atleta
## chega mais perto: vale mais e treme mais. Depois vem o gesto que fica na foto, e ele pode virar confusão.
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const LONG := 21.0
## Raio do olhar firme e do olhar perdido, em radianos.
const NEAR := 0.040
const FAR := 0.105
## Dos olhos ao centro do crânio, em metros, com o rival virado para -X.
const EYES := Vector3(-0.09, -0.006, 0)
const TAUNTS := ["Olha para mim quando eu falo.", "Você está tremendo.", "Bonito esse olhar. Vai durar quanto?", "Já vi medo antes. É igualzinho.", "Sábado a gente conversa de novo.", "Pisca. Pode piscar."]
const MINE := ["Olha bem. Sábado vai ser de perto assim.", "Você não devia ter assinado.", "Guarda essa cara para depois.", "Eu já ganhei. Você só não sabe."]
const TRICKS := {"frio": ["lado", "finta"], "cumprimentar": ["sorri", "lado"], "falar": ["fala", "fala", "finta"], "sorrir": ["sorri", "sorri", "fala"], "testa": ["finta", "finta", "fala"]}

var _phase := "abre"
var _style := "frio"
var _look := Vector2.ZERO ## para onde ele olha, em radianos a partir do meio do rosto do rival
var _err := Vector2.ZERO
var _rest := Vector3.ZERO
var _eye0 := Vector3.ZERO
var _tug := 0.0
var _t := 0.0
var _firm := 0.0 ## segundos seguidos no centro
var _step := 0 ## quantos passos ele já ganhou
var _close := 0.0
var _points := 0.0
var _held_s := 0.0
var _wob := 1.0
var _nerve := 1.0
var _next_trick := 2.6
var _trick := ""
var _trick_t := 9.0
var _pull := Vector2.ZERO
var _won := 0
var _word := ""
var _word_t := 9.0
var _word_ok := true
var _beat := 0.0
var _out := {}
var _mid_y := 1.62
var _op_at := Vector2.ZERO


func _enter() -> void:
	meter = true
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var host: RefCounted = cast.host
	for e: Dictionary in SemanaLuta.estado(w, b).feitos:
		if int(e.fid) == o.id and String(e.passo) == "encarada":
			_style = String(e.k)
	if not TRICKS.has(_style):
		_style = "testa"
	_nerve = lerpf(0.78, 1.34, clampf(float(Persona.profile(o)["composure"]), 0.0, 1.0))
	_wob = lerpf(1.28, 0.82, clampf(float(Persona.profile(f)["composure"]), 0.0, 1.0)) * (0.92 + 0.08 * n)
	if me.at.distance_to(stage.spots.fica_a * M) > 0.6 * M:
		stand(me, Vector2(-2.7, -0.2), 0.5)
		stand(op, Vector2(2.7, -0.2), PI - 0.5)
	stand(host, stage.spots.dirigente, PI * 0.5)
	host.perform("separa", {"push": 0.0})
	if cast.has("oficial"):
		stand(cast.oficial, stage.spots.fica_b + Vector2(0.9, -0.5), PI - 0.6)
		cast.oficial.perform("cruza", {})
	for c: RefCounted in [me, op]:
		c.perform("")
		c.smile = 0.0
	noise = 0.5
	_flash_rate = [0.6, 1.4, 2.4, 3.6][n]
	if stage.screen != null and float(b.weigh.get("limit", 0.0)) > 0.0:
		stage.screen.text = Fmt.dec(float((b.weigh.kg as Array)[0 if f.id == b.a else 1]), 1)
	frame(Vector3(0, 1.28, 0.9), Vector2(3.8 if not tall() else 3.3, 1.9), Vector3(0.10, 0.03, 1.0), 30.0, free_area(false), true, 0.34, 4.0, true)
	after(0.3, func() -> void:
		say(host, host.label, I18n.t("Frente a frente!"), 2)
		roar(0.9, "grito"))
	me.gaze = op.head
	op.gaze = me.head
	after(0.5, func() -> void:
		var left := [2]
		var there := func() -> void:
			left[0] -= 1
			if left[0] == 0:
				_lock()
		walk(me, stage.spots.encarada_a, 0.0, 1.15, there)
		walk(op, stage.spots.encarada_b, PI, 1.15, there))


func _profile(cut := true, area := Rect2(), push := 0.10, wide := 1.0) -> void:
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	_mid_y = (me.head.y + op.head.y) * 0.5 / M
	frame(Vector3((me.at.x + op.at.x) * 0.5 / M, _mid_y - 0.14, (me.at.y + op.at.y) * 0.5 / M), Vector2(1.28, 0.92) * wide, Vector3(0.04, 0.03, 1.0), 26.0, area if area.size.x > 0.0 else free_area(false), cut, push, 6.0)


func _lock() -> void:
	hush()
	_phase = "trava"
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	me.perform("encara", {"lean": 0.05})
	op.perform("encara", {"lean": 0.05, "fists": 1.0 if _style == "testa" else 0.0})
	me.gaze = op.head
	op.gaze = me.head
	roar(0.8, "uuuh")
	_profile()
	after(1.5, _begin_stare)


func _begin_stare() -> void:
	_phase = "olho"
	_hide_bar = true
	noise = 0.06
	_flash_rate = 0.5
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	_op_at = op.at / M
	me.root.visible = false
	_eye0 = me.head + Vector3(0.10, 0.02, 0) * M
	_rest = op.head + EYES * M
	op.gaze = _eye0
	_cam = {}
	_look = Vector2(0.05, -0.04)
	_t = 0.0
	mouse = Vector2.ZERO
	_pov(true)


## Direção do ponto em radianos (lado, altura) visto do olho do atleta.
func _angle(to: Vector3) -> Vector2:
	var d := to - _eye0
	return Vector2(atan2(d.z, d.x), atan2(d.y, Vector2(d.x, d.z).length()))


func _pov(cut := false) -> void:
	var base := _angle(_rest)
	var a := base + _look
	var dir := Vector3(cos(a.y) * cos(a.x), sin(a.y), cos(a.y) * sin(a.x))
	var from := _eye0 + Vector3(0.055 * _close, 0, 0) * M
	var fov := 31.0 if not tall() else 46.0
	view.shot(from, from + dir * 2.0, fov, cut)
	view._shot_w = 1.0


func _tick(delta: float) -> void:
	_word_t += delta
	match _phase:
		"olho":
			_stare(delta)
		"caiu":
			# Quem perdeu sente o próprio olhar ir embora.
			_look = _look.lerp(Vector2(0.55, -0.16), 1.0 - exp(-delta * 3.2))
			_pov()
		"gesto":
			burn(delta)


func _stare(delta: float) -> void:
	_t += delta
	var op: RefCounted = cast.op
	# O que empurra o olhar: o balanço do corpo, a instabilidade de quem já saiu do meio e a manha do outro.
	var sway := Vector2(sin(_t * 1.13 + 0.4) + 0.6 * sin(_t * 2.71), 0.8 * cos(_t * 0.93) + 0.5 * sin(_t * 2.17 + 1.0))
	var grow := _wob * (0.75 + 0.020 * _t + 0.16 * _step)
	var push := steer() * Vector2(1, -1) * 0.36
	if not touch:
		_look += mouse * Vector2(0.00105, -0.00105) / k()
	mouse = Vector2.ZERO
	_look += (sway * 0.052 * grow + _err * 0.85 + _pull * grow + push) * delta
	_look = _look.limit_length(0.30)
	_play_trick(delta)
	var eyes := _angle(op.head + EYES * M) - _angle(_rest)
	_err = _look - eyes
	var off := _err.length()
	var good := 1.0 - smoothstep(NEAR, FAR, off)
	if off < NEAR:
		_firm += delta
		if _firm > 3.0 and _step < 3:
			_step += 1
			_firm = 0.0
			roar(0.35 + 0.15 * _step, "uuuh")
			AudioManager.play("impacto_grave", -14.0)
			AudioManager.vibrate(30)
	elif off > FAR:
		_firm = 0.0
		if _step > 0:
			_step = 0
	_close = lerpf(_close, float(_step), 1.0 - exp(-delta * 3.0))
	op.at = (_op_at + Vector2(-0.030 * _close, 0)) * M + Vector2(0, op.at.y - _op_at.y * M)
	_held_s += delta * good
	_points += delta * 60.0 * good * (1.0 + 0.5 * _step)
	_tug += delta * (good * 0.074 * (1.0 + 0.28 * _step) / _nerve - smoothstep(FAR * 0.8, 0.22, off) * 0.24)
	noise = 0.05 + 0.10 * absf(_tug) + (0.20 if _trick_t < 0.8 else 0.0)
	_flash_rate = 0.5 + 2.2 * clampf(_t / LONG, 0.0, 1.0)
	_beat -= delta
	if _beat <= 0.0:
		_beat = lerpf(0.95, 0.42, clampf(off / FAR, 0.0, 1.0))
		AudioManager.play("impacto_grave", lerpf(-27.0, -17.0, clampf(off / FAR, 0.0, 1.0)), 0.03)
	_pov()
	if _tug >= 1.0:
		_result(1)
	elif _tug <= -1.0:
		_result(-1)
	elif _t >= LONG:
		_result(0)


# --- As manhas do rival -----------------------------------------------------------------------

func _play_trick(delta: float) -> void:
	var op: RefCounted = cast.op
	_trick_t += delta
	_next_trick -= delta
	_pull = _pull.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.0))
	if _next_trick <= 0.0:
		var deck: Array = (TRICKS[_style] as Array) + ["lado", "finta", "fala", "sorri"]
		_trick = String(deck[rng.randi() % deck.size()])
		_trick_t = 0.0
		_next_trick = rng.randf_range(2.9, 4.2) * (1.0 - 0.012 * _t)
		match _trick:
			"fala":
				say(op, o.short_name(), I18n.t(String(TAUNTS[rng.randi() % TAUNTS.size()])), 1, 30.0)
			"sorri":
				op.smile = 1.0
			"finta":
				op.act_data["fists"] = 0.0
	match _trick:
		"finta":
			# A cabeça vem e volta num estalo.
			var go := smoothstep(0.0, 0.10, _trick_t) * (1.0 - smoothstep(0.20, 0.55, _trick_t))
			op.act_data["lean"] = 0.05 + 0.26 * go
			if _trick_t - delta < 0.06 and _trick_t >= 0.06:
				_pull = Vector2(rng.randf_range(-0.5, 0.5), 0.55) * 0.9
				roar(0.55, "uuuh")
				AudioManager.vibrate(45)
				view.kick_camera(0.5)
		"fala":
			# Dá vontade de olhar para a boca.
			if _trick_t < 2.2:
				_look.y -= delta * 0.040 * _wob
		"lado":
			var go := smoothstep(0.0, 0.5, _trick_t) * (1.0 - smoothstep(1.9, 2.5, _trick_t))
			op.at.y = _op_at.y * M + 0.055 * M * go * sin(_trick_t * 3.0)
		"sorri":
			if _trick_t < 1.8:
				_look.x += delta * 0.045 * _wob * (1.0 if int(_t) % 2 == 0 else -1.0)
			elif op.smile > 0.0:
				op.smile = maxf(0.0, op.smile - delta * 1.5)


func _result(side: int) -> void:
	_won = side
	_phase = "caiu" if side < 0 else "fica"
	hush()
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	op.smile = 0.0
	op.act_data["lean"] = 0.05
	if side > 0:
		_points += 300.0 + maxf(0.0, LONG - _t) * 12.0
		op.gaze = op.head + Vector3(-0.5, -0.7, 1.4) * M
		_stamp(I18n.t("%s desviou") % o.short_name(), true)
		roar(1.0, "explode")
		AudioManager.vibrate(80)
	elif side < 0:
		_stamp(I18n.t("Você desviou"), false)
		op.smile = 1.0
		roar(0.8, "uuuh")
	else:
		_stamp(I18n.t("Ninguém desviou"), true)
		roar(0.9, "grito")
	noise = 0.6
	_flash_rate = 6.0
	after(1.25, func() -> void:
		me.root.visible = true
		_hide_bar = false
		op.at = _op_at * M
		op.gaze = me.head if _won <= 0 else op.head + Vector3(-0.4, -0.5, 1.4) * M
		_phase = "gesto"
		_profile(true, free_area(true), 0.06)
		var rows: Array = []
		for it: Array in [["frio", "Ficar frio"], ["cumprimentar", "Estender a mão"], ["falar", "Falar na cara"], ["sorrir", "Sorrir"], ["testa", "Colar a testa"]]:
			rows.append({"k": it[0], "t": I18n.t(String(it[1]))})
		offer(rows, 7.0))


# --- O gesto da foto --------------------------------------------------------------------------

func _late() -> void:
	_gesture("frio")


func _chosen(key: String, _i: int) -> void:
	after(0.25, func() -> void:
		options = []
		_gesture(key))


func _score() -> float:
	var held := clampf(_held_s / maxf(1.0, _t), 0.0, 1.0)
	return clampf([0.10 + 0.25 * held, 0.35 + 0.30 * held, 0.62 + 0.38 * held][_won + 1], 0.0, 1.0)


func _gesture(key: String) -> void:
	_phase = "foto"
	options = []
	fuse = -1.0
	_out = Promo.finish(w, f, "encarada", key, _score(), float(roundi(_points)))
	var fx: Dictionary = _out.fx
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var host: RefCounted = cast.host
	_flash_rate = 7.0
	me.gaze = op.head
	op.gaze = me.head
	_profile(false, free_area(false), 0.12, 1.25)
	var last := 3.0
	match key:
		"cumprimentar":
			me.perform("aperto", {"reach": 1.42, "met": 0.0})
			if String(_said_as()) == "recusa":
				after(0.9, func() -> void:
					op.perform("cruza", {})
					op.smile = 1.0
					roar(0.85, "uuuh")
					_stamp(I18n.t("Mão no ar"), false))
				after(2.0, func() -> void: me.act_data["drop"] = 1.0)
			else:
				after(0.7, func() -> void:
					op.perform("aperto", {"reach": 1.42, "met": 1.0})
					me.act_data["met"] = 1.0
					roar(0.8, "aplauso"))
		"falar":
			me.perform("aponta", {"up": 0.06})
			say(me, f.short_name(), I18n.t(String(MINE[rng.randi() % MINE.size()])), 0, 34.0)
			after(0.7, func() -> void: roar(0.85, "uuuh"))
			last = 3.4
		"sorrir":
			me.smile = 1.0
			me.perform("orelha", {})
			after(0.5, func() -> void: roar(0.75, "grito"))
		"testa":
			_clash(bool(fx.get("briga", false)))
			last = 4.2 if bool(fx.get("briga", false)) else 3.2
		_:
			me.perform("encara", {"lean": 0.07})
			noise = 0.25
			after(1.3, func() -> void:
				me.perform("cruza", {})
				roar(0.7, "aplauso"))
	host.perform("separa", {"push": 1.0 if key == "testa" else 0.0})
	after(last, _close_up)


## O que a cena virou: a escolha pode ter saído como "recusa" ou "briga".
func _said_as() -> String:
	for e: Dictionary in SemanaLuta.estado(w, b).feitos:
		if int(e.fid) == f.id and String(e.passo) == "encarada":
			return String(e.k)
	return ""


func _clash(fight: bool) -> void:
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var host: RefCounted = cast.host
	me.perform("encara", {"lean": 0.22, "fists": 0.0})
	op.perform("encara", {"lean": 0.20, "fists": 0.0})
	after(0.28, func() -> void:
		roar(1.0, "explode")
		AudioManager.play("resvala", -8.0)
		AudioManager.vibrate(70)
		view.kick_camera(0.6))
	if not fight:
		after(1.6, func() -> void:
			me.perform("encara", {"lean": 0.06})
			op.perform("encara", {"lean": 0.04}))
		return
	after(1.0, func() -> void:
		me.perform("empurra", {})
		op.perform("cambaleia", {})
		walk(op, _op_at + Vector2(0.55, 0.0), PI, 2.6, func() -> void: op.perform("empurra", {}))
		AudioManager.play("impacto_grave", -6.0)
		view.kick_camera(1.0)
		AudioManager.vibrate(120)
		_stamp(I18n.t("Confusão"), false)
		frame(Vector3(0, 1.20, 0.9), Vector2(2.9 if not tall() else 1.9, 1.8), Vector3(-0.16, 0.05, 1.0), 32.0, free_area(false), true, -0.05, 3.0))
	after(2.0, func() -> void:
		host.act_data["push"] = 1.0
		roar(1.0, "grito"))


func _close_up() -> void:
	hush()
	var head_: String = [I18n.t("Você desviou"), I18n.t("Ninguém desviou"), I18n.t("%s desviou") % o.short_name()][_won + 1]
	close({"k": "", "out": _out, "mark": float(roundi(_points)), "unit": " " + I18n.t("pts"), "head": head_, "rows": [[I18n.t("Olho no olho"), "%s s" % Fmt.dec(_held_s, 1), _won >= 0]]})


func _stamp(text: String, good: bool) -> void:
	_word = text
	_word_ok = good
	_word_t = 0.0


func bot(_t2: float, bad := false) -> void:
	if _phase == "olho":
		stick = (-_err * Vector2(1, -1) * (26.0 if not bad else -3.0)).limit_length(1.0)
	elif _phase == "gesto" and options_t > 0.8 and chosen < 0:
		_take(4 if not bad else 1)


# --- Desenho ----------------------------------------------------------------------------------

func _paint(s: float) -> void:
	if _phase in ["olho", "fica", "caiu"]:
		_brackets(s)
		_rope_bar(s)
	shout(s, _word, _word_t, Color.WHITE if _word_ok else Color("#FF8A7A"), 0.66 if tall() else 0.72, 60.0)


## Os colchetes do olhar: fecham no alvo quando está firme, abrem e avermelham quando escapa.
func _brackets(s: float) -> void:
	if _phase != "olho":
		return
	var c := size * 0.5
	var off := clampf(_err.length() / FAR, 0.0, 1.6)
	var calm := 1.0 - smoothstep(NEAR / FAR, 1.0, off)
	var tint := Color.WHITE.lerp(Color("#FF4A3C"), 1.0 - calm)
	var wide := lerpf(150.0, 104.0, calm) * s * (1.0 + 0.16 * _close)
	var high := lerpf(58.0, 34.0, calm) * s * (1.0 + 0.16 * _close)
	var arm := 20.0 * s
	var thick := (3.0 + 0.8 * _step) * s
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var q := c + Vector2(sx * wide, sy * high)
			draw_line(q, q - Vector2(sx * arm, 0), tint, thick)
			draw_line(q + Vector2(0, sy * thick * 0.5), q - Vector2(0, sy * arm * 0.7), tint, thick)
	if _step > 0:
		draw_string(_bold, Vector2(c.x + wide + 12.0 * s, c.y + 11.0 * s), "x%s" % Fmt.dec(1.0 + 0.5 * _step, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(30.0 * s), Color.WHITE)


## O cabo de guerra: a divisa anda para o lado de quem está cedendo.
func _rope_bar(s: float) -> void:
	var wide := minf(size.x - 48.0 * s, 620.0 * s)
	var x := (size.x - wide) * 0.5
	var y := (92.0 if tall() else 44.0) * s
	var h := 12.0 * s
	var cut := wide * (0.5 + 0.5 * clampf(_tug, -1.0, 1.0))
	var left: Color = art.get("left", RED)
	var right: Color = art.get("right", Color("#2F6BD8"))
	while left.get_luminance() < 0.30:
		left = left.lightened(0.12)
	while right.get_luminance() < 0.30:
		right = right.lightened(0.12)
	draw_rect(Rect2(x - 3.0 * s, y - 3.0 * s, wide + 6.0 * s, h + 6.0 * s), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(x, y, cut, h), left)
	draw_rect(Rect2(x + cut, y, wide - cut, h), right)
	draw_rect(Rect2(x + cut - 2.0 * s, y - 7.0 * s, 4.0 * s, h + 14.0 * s), Color.WHITE)
	PosterLabel.print_line(self, Rect2(x, y - 36.0 * s, wide * 0.48, 28.0 * s), f.short_name().to_upper(), roundi(25.0 * s), Color.WHITE, 100.0)
	PosterLabel.print_line(self, Rect2(x + wide * 0.52, y - 36.0 * s, wide * 0.48, 28.0 * s), o.short_name().to_upper(), roundi(25.0 * s), Color.WHITE, 100.0, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_string(_bold, Vector2(x, y + h + 30.0 * s), Fmt.thousands(roundi(_points)), HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(28.0 * s), Color.WHITE)
