extends "res://scripts/ui/fightweek/week_act.gd"
## Coletiva: duelo de respostas. O rival (ou o repórter) fala e quatro respostas aparecem enquanto o pavio queima. Duas cabem na
## conversa, cada uma num tom; as outras respondem a outra coisa. Acertou, a sala explode e o rival perde a pose. O tom que mais
## saiu da boca do atleta é o que fica para a luta, e resposta boa entra no caderno.
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const FUSE := [18.0, 16.5, 15.0, 13.5]
const TONE := {"respeito": "Respeito", "provocar": "Provocação", "prometer": "Promessa"}

var _duel: Array = []
var _at := -1
var _phase := "abre"
var _points := 0
var _chain := 0
var _right := 0
var _fast := 0.0
var _tones := {"respeito": 0, "provocar": 0, "prometer": 0}
var _last_tone := "respeito"
var _fresh := 0
var _marks: Array = []
var _hit_t := 9.0
var _hit_text := ""
var _hit_ok := true
var _float: Array = []


func _enter() -> void:
	_duel = Press.duel(w, b, [2, 3, 3, 4][n])
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var host: RefCounted = cast.host
	stand(me, stage.spots.cadeira_a, PI * 0.5 - 0.35)
	stand(op, stage.spots.cadeira_b, PI * 0.5 + 0.35)
	stand(host, stage.spots.apresentador, PI * 0.5)
	for c: RefCounted in [me, op]:
		c.perform("mesa", {"mic": 0.0})
		mic_for(c)
	host.perform("cruza", {})
	me.gaze = Vector3(0, 1.2, 9) * M
	op.gaze = Vector3(0.6, 1.2, 9) * M
	noise = 0.30
	_flash_rate = [0.5, 1.0, 1.6, 2.4][n]
	frame(Vector3(0, 1.25 if tall() else 1.05, 0.2), Vector2((5.4 if tall() else 7.4) if n > 0 else 5.0, 2.6), Vector3(0.10, 0.16, 1.0), 34.0, free_area(false), true, 0.16, 3.4)
	after(0.5, func() -> void: roar(0.55, "aplauso"))
	var hello := I18n.t("%s contra %s. Podem começar.") % [f.short_name(), o.short_name()]
	after(0.9, func() -> void: say(host, host.label, hello, 2))
	after(3.5, _next)


func _next() -> void:
	_at += 1
	if _at >= _duel.size():
		_end()
		return
	_phase = "fala"
	options = []
	var row: Dictionary = _duel[_at]
	var op: RefCounted = cast.op
	var me: RefCounted = cast.me
	(cast.host as RefCounted).perform("cruza", {}, true)
	me.perform("mesa", {"mic": 0.0}, true)
	me.act_data["mic"] = 0.0
	if bool(row.press) and not row.has("heard"):
		# O repórter parte do que o rival acabou de dizer: primeiro a fala, depois a pergunta.
		row["heard"] = true
		_phase = "antes"
		_face(op, 1)
		op.act_data["mic"] = 1.0
		op.gaze = Vector3(-1.2, 0.6, 8) * M
		say(op, o.short_name(), String(row.said), 1, 50.0)
	elif bool(row.press):
		_wide(true)
		op.act_data["mic"] = 0.0
		me.gaze = Vector3(-1.2, 0.6, 8) * M
		op.gaze = Vector3(-1.2, 0.6, 8) * M
		say(null, String(row.name), String(row.t), 2, 52.0)
	else:
		_face(op, 1)
		op.act_data["mic"] = 1.0
		op.gaze = me.head
		me.gaze = op.head
		say(op, o.short_name(), String(row.t), 1, 44.0)


func _ask() -> void:
	_phase = "resposta"
	var row: Dictionary = _duel[_at]
	var book: Array = Promo.state(w).book
	var rows: Array = []
	for x: Dictionary in row.opts:
		rows.append({"k": String(x.id), "t": String(x.t), "tag": I18n.t(String(TONE[x.tone])), "known": bool(x.ok) and String(x.id) in book})
	offer(rows, float(FUSE[n]))
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	op.act_data["mic"] = 0.0
	me.gaze = op.head if not bool(row.press) else Vector3(-1.2, 0.6, 8) * M
	_face(me, 0, true)


func _tick(delta: float) -> void:
	_hit_t += delta
	for q: Array in _float:
		q[1] = float(q[1]) + delta
	_float = _float.filter(func(q: Array) -> bool: return float(q[1]) < 1.3)
	match _phase:
		"antes":
			if spoken() and _said_left <= 0.0:
				_at -= 1
				_next()
		"fala":
			if spoken():
				_ask()
		"resposta":
			burn(delta)


func _chosen(_k: String, i: int) -> void:
	_reply((_duel[_at].opts as Array)[i], fuse)


func _late() -> void:
	# Ninguém responde por ele: silêncio, e o rival aproveita.
	options = []
	_phase = "reacao"
	_marks.append(0)
	_chain = 0
	noise = 0.22
	hush()
	var op: RefCounted = cast.op
	_face(op, 1)
	op.smile = 0.9
	op.talk = 0.5
	_slam(I18n.t("Sem resposta"), false)
	roar(0.4, "uuuh")
	after(1.7, func() -> void:
		op.smile = 0.0
		op.talk = 0.0
		_next())


func _reply(x: Dictionary, _left: float) -> void:
	_phase = "reacao"
	var quick := clampf(1.0 - options_t / float(FUSE[n]), 0.0, 1.0)
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	me.act_data["mic"] = 1.0
	_tones[x.tone] = int(_tones[x.tone]) + 1
	_last_tone = String(x.tone)
	after(0.30, func() -> void:
		options = []
		_face(me, 0)
		me.gaze = op.head
		var long := say(me, f.short_name(), String(x.t), 0, 58.0)
		after(long + 0.20, _judge.bind(x, quick)))


func _judge(x: Dictionary, quick: float) -> void:
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var hot := String(x.tone) != "respeito"
	if bool(x.ok):
		_right += 1
		_chain += 1
		_fast += quick
		var got := roundi((100.0 + 60.0 * quick) * (1.0 + 0.5 * (_chain - 1)))
		_points += got
		_float.append(["+%d" % got, 0.0])
		_marks.append(1)
		if Promo.learn(w, String(x.id)):
			_fresh += 1
		_slam(I18n.t("Na lata") if hot else I18n.t("Com classe"), true)
		noise = minf(0.85, 0.45 + 0.14 * _chain)
		roar(0.95 if hot else 0.7, "explode" if hot and _chain > 1 else ("grito" if hot else "aplauso"))
		AudioManager.vibrate(30)
		view.kick_camera(0.35)
		_flash_rate = 5.0
		after(0.9, func() -> void: _flash_rate = [0.5, 1.0, 1.6, 2.4][n])
		after(0.35, func() -> void:
			_face(op, 1)
			if hot:
				op.act_data["slam"] = 0.0
				op.act_data["slam_at"] = clock
				view.kick_camera(0.3)
			else:
				op.gaze = Vector3(2.0, 0.4, 6) * M)
	else:
		_chain = 0
		_marks.append(0)
		_slam(I18n.t("Ninguém entendeu"), false)
		noise = 0.20
		roar(0.30)
		after(0.35, func() -> void:
			_face(op, 1)
			op.smile = 0.9
			op.gaze = me.head)
	after(2.1, func() -> void:
		op.smile = 0.0
		hush()
		_next())


func _slam(text: String, good: bool) -> void:
	_hit_t = 0.0
	_hit_text = text
	_hit_ok = good


func _end() -> void:
	_phase = "fim"
	options = []
	hush()
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var tone := _last_tone
	for t: String in _tones:
		if int(_tones[t]) > int(_tones[tone]):
			tone = t
	var total := maxi(1, _duel.size())
	var score := clampf(0.10 + 0.68 * float(_right) / total + 0.22 * _fast / total, 0.0, 1.0)
	_wide(false)
	# Coletiva quente acaba com os dois de pé.
	if tone != "respeito" and _right >= ceili(total * 0.5):
		me.perform("mesa", {"mic": 0.0, "rise": 0.0}, true)
		_rising = true
		roar(0.9, "grito")
	else:
		roar(0.6, "aplauso")
	me.gaze = op.head
	op.gaze = me.head
	var heads := [I18n.t("Engoliu seco"), I18n.t("Saiu na média"), I18n.t("Ganhou a sala"), I18n.t("Calou o rival")]
	var head: String = heads[0 if _right == 0 else (3 if _right == total else (2 if float(_right) / total >= 0.6 else 1))]
	after(1.9, func() -> void:
		close({"k": tone, "s": score, "mark": float(_points), "head": head, "unit": " " + I18n.t("pts"), "said": I18n.t("Caderno: %d respostas") % (Promo.state(w).book as Array).size() + (" (+%d)" % _fresh if _fresh > 0 else "") if not (Promo.state(w).book as Array).is_empty() else ""}))


var _rising := false
var _lift := 0.0


func step(delta: float) -> void:
	super.step(delta)
	if _rising:
		_lift = minf(1.0, _lift + delta * 1.6)
		for c: RefCounted in [cast.me, cast.op]:
			c.act_data["rise"] = smoothstep(0.0, 1.0, _lift)
	var op: RefCounted = cast.op
	if op.act_data.has("slam_at"):
		op.act_data["slam"] = clock - float(op.act_data.slam_at)
		if float(op.act_data.slam) > 0.17 and not op.act_data.has("thud"):
			op.act_data["thud"] = true
			AudioManager.play("bate", -6.0, 0.1)
		if float(op.act_data.slam) > 0.6:
			for key: String in ["slam_at", "thud"]:
				op.act_data.erase(key)
			op.act_data["slam"] = 9.0


## Robô de teste: responde depois de um tempo de leitura.
func bot(_t: float, bad := false) -> void:
	if _phase == "resposta" and options_t > 3.0 and chosen < 0:
		for i in options.size():
			if bool((_duel[_at].opts as Array)[i].ok) != bad:
				_take(i)
				return


# --- Planos -----------------------------------------------------------------------------------

func _face(who: RefCounted, side: int, choosing := false) -> void:
	var at := Vector3(who.head.x, who.head.y, who.head.z) / M
	var s := -1.0 if side == 0 else 1.0
	frame(at + Vector3(0, -0.16, 0.05), Vector2(1.05, 1.0) if not choosing else Vector2(1.25, 1.15), Vector3(-s * 0.55, 0.05, 1.0), 26.0, free_area(choosing), true, 0.10, 8.0)


func _wide(room: bool) -> void:
	if room:
		frame(Vector3(0, 1.05, 0.2), Vector2(6.2 if n > 0 else 4.8, 2.0), Vector3(-0.35, 0.10, 1.0), 34.0, free_area(false), true, 0.08, 6.0)
	else:
		frame(Vector3(0, 1.10, 0.2), Vector2(6.0 if n > 0 else 4.6, 2.2), Vector3(0.22, 0.12, 1.0), 32.0, Rect2(0.02, 0.06, 0.96, 0.42) if tall() else Rect2(0.02, 0.06, 0.52, 0.80), true, 0.10, 3.0)


func _paint(s: float) -> void:
	# Trocas da coletiva: um risco por resposta, cheio quando acertou.
	var total := _duel.size()
	var wide := 30.0 * s
	var x0 := size.x * 0.5 - (wide * total + 6.0 * s * (total - 1)) * 0.5
	var y := (92.0 if tall() else 50.0) * s
	for i in total:
		var r := Rect2(x0 + i * (wide + 6.0 * s), y, wide, 6.0 * s)
		draw_rect(r, Color(1, 1, 1, 0.28))
		if i < _marks.size():
			draw_rect(r, GREEN if int(_marks[i]) == 1 else RED)
	if _points > 0:
		draw_string(_bold, Vector2(0, y + 40.0 * s), Fmt.thousands(_points), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(32.0 * s), Color.WHITE)
	for q: Array in _float:
		var t := float(q[1])
		draw_string(_bold, Vector2(0, y + (82.0 - 26.0 * t) * s), String(q[0]), HORIZONTAL_ALIGNMENT_CENTER, size.x, roundi(28.0 * s), Color(GREEN, 1.0 - smoothstep(0.8, 1.3, t)))
	shout(s, _hit_text, _hit_t, Color.WHITE if _hit_ok else Color("#FF8A7A"), 0.27 if tall() else 0.34, 58.0)
