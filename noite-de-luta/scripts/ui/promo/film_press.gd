extends "res://scripts/ui/promo/film_base.gd"
## A coletiva vista do fundo da sala: os dois na mesa, cada um com o microfone, trocando o que pensam um do outro (`Press.film`).
## Fala quente levanta a sala; no fim eles ficam de pé para as fotos. Tocar passa à próxima fala.
var _rows: Array = []
var _at := -1
var _phase := "abre"
var _wait := 0.0
var _rise := -1.0


func _enter() -> void:
	meter = false
	_rows = Press.film(w, b, 3)
	stand(cast.me, stage.spots.cadeira_a, FRONT - 0.35)
	stand(cast.op, stage.spots.cadeira_b, FRONT + 0.35)
	stand(cast.host, stage.spots.apresentador, FRONT)
	for c: RefCounted in [cast.me, cast.op]:
		c.perform("mesa", {"mic": 0.0})
		mic_for(c)
	cast.host.perform("cruza", {})
	cast.host.settle()
	cast.me.gaze = Vector3(0, 1.2, 9) * M
	cast.op.gaze = Vector3(0.6, 1.2, 9) * M
	noise = 0.28
	_flash_rate = [0.5, 1.0, 1.6, 2.4][n]
	frame(Vector3(0, 1.25 if tall() else 1.05, 0.2), Vector2((5.4 if tall() else 7.4) if n > 0 else 5.0, 2.6), Vector3(0.10, 0.16, 1.0), 34.0, Rect2(0, 0, 1, 1), true, 0.14, 6.0, true)
	after(0.6, func() -> void: roar(0.5, "aplauso"))
	after(2.2, func() -> void: _wait = say(cast.host, cast.host.label, I18n.t("%s contra %s. Podem começar.") % [f.short_name(), o.short_name()], 2, 36.0))
	after(5.4, _next)


func _next() -> void:
	clear_queue()
	_at += 1
	if _at >= _rows.size():
		_end()
		return
	_phase = "fala"
	var row: Dictionary = _rows[_at]
	var i := 0 if int(row.fid) == f.id else 1
	var who: RefCounted = [cast.me, cast.op][i]
	var other: RefCounted = [cast.op, cast.me][i]
	other.act_data["mic"] = 0.0
	who.act_data["mic"] = 1.0
	who.gaze = eyes_of(other) if bool(row.hot) or _at % 2 == 1 else Vector3(-1.0 if i == 0 else 1.0, 1.1, 8) * M
	other.gaze = eyes_of(who)
	who.smile = 0.0
	other.smile = 0.0
	_face(i)
	if _at < 2:
		var x: Fighter = [f, o][i]
		said = ""
		tag(x.display_name(), x.record_text(), i, 2.0)
		who.talk = 0.0
		after(1.5, _speak_row.bind(row, i, who))
	else:
		after(0.45, _speak_row.bind(row, i, who))


func _speak_row(row: Dictionary, i: int, who: RefCounted) -> void:
	untag()
	_wait = say(who, [f, o][i].short_name(), String(row.t), i, 26.0)
	after(_wait + 0.25, _react.bind(row, i))


## Depois da fala, o rosto de quem ouviu.
func _react(row: Dictionary, i: int) -> void:
	_phase = "reage"
	var other: RefCounted = [cast.op, cast.me][i]
	([cast.me, cast.op][i] as RefCounted).act_data["mic"] = 0.0
	if bool(row.hot):
		noise = 0.5
		roar(0.8, "uuuh")
		_flash_rate = 5.0
	else:
		noise = 0.28
		roar(0.35, "aplauso")
	after(0.5, func() -> void:
		hush()
		_face(1 - i)
		other.smile = 0.75 if bool(row.hot) and hash([ev.id, _at]) % 2 == 0 else 0.0)
	after(2.4, func() -> void:
		_flash_rate = [0.5, 1.0, 1.6, 2.4][n]
		_next())


func _face(i: int) -> void:
	var who: RefCounted = [cast.me, cast.op][i]
	var s := -1.0 if i == 0 else 1.0
	frame(Vector3(who.head.x, who.head.y, who.head.z) / M + Vector3(0, -0.18, 0.05), Vector2(0.94, 0.90), Vector3(-s * 0.55, 0.05, 1.0), 26.0, clear_area(), true, 0.08, 8.0)


func _end() -> void:
	_phase = "fim"
	hush()
	for c: RefCounted in [cast.me, cast.op]:
		c.act_data["mic"] = 0.0
		c.smile = 0.0
	cast.me.gaze = eyes_of(cast.op)
	cast.op.gaze = eyes_of(cast.me)
	_rise = 0.0
	frame(Vector3(0, 1.10, 0.2), Vector2(6.2 if n > 0 else 4.8, 2.3), Vector3(0.18, 0.11, 1.0), 33.0, Rect2(0, 0, 1, 1), true, 0.10, 5.0, true)
	tag("%s × %s" % [f.short_name(), o.short_name()], RealOrgs.title_of(w, ev, false), 2, 3.8)
	roar(0.75, "grito")
	_flash_rate = 6.0
	after(5.0, func() -> void: close({}))


func _tick(delta: float) -> void:
	super(delta)
	if _rise >= 0.0:
		_rise = minf(1.0, _rise + delta * 0.9)
		for c: RefCounted in [cast.me, cast.op]:
			c.act_data["rise"] = smoothstep(0.0, 1.0, _rise)


func _tap() -> void:
	match _phase:
		"fim":
			close({})
		_:
			_next()
