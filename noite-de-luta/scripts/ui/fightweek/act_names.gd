extends "res://scripts/ui/fightweek/week_act.gd"
## A noite do Contender Series depois da luta dele: a espera no vestiário enquanto as outras lutas correm na televisão e o
## presidente dizendo, nome por nome, quem fica. Segurar a tela (ou Espaço, ou A) apressa.
const Cs := preload("res://scripts/systems/athlete_contender.gd")
const Path := preload("res://scripts/systems/athlete_path.gd")
const Set := preload("res://scripts/ui/fightweek/contender_set.gd")
const YES := Color("#3CCB7F")
## No máximo três paradas de espera: quem abriu a noite vê duas lutas de uma vez.
const BEATS := 3
## Fora da sala: quem ainda não entrou em cena.
const AWAY := Vector2(14.0, 3.0)
## Testes: que opção a pessoa escolhe sozinha (-1 desligado).
static var ROBOT := -1

var place: Set
var me: RefCounted
var coach: RefCounted
var boss: RefCounted
var host: RefCounted
var others := {} ## fid -> corpo
var night: Array = []
var at := 0 ## a minha luta na ordem da noite
var phase := "abre"
var _beats: Array = []
var _beat := -1
var _names: Array = []
var _n := -1
var _said := {} ## fid -> true/false, o que já foi dito
var _shown := 0.0
var _hit_t := 9.0
var _hit_ok := false
var _pulse := 0.0
var _quiet := 0.0
var _answer := ""
var _faces := {}


func _enter() -> void:
	meter = false
	noise = 0.0
	night = Cs.night(w, ev)
	at = maxi(0, night.find(b))
	_names = ContenderSeries.order(w, ev)
	for i in range(at + 1, night.size()):
		_beats.append([i])
	while _beats.size() > BEATS:
		var first: Array = _beats.pop_front()
		_beats[0] = first + _beats[0]
	stand(me, place.spots.banco, PI * 0.5)
	me.perform("senta", {"seat": 1.84, "lean": 0.20})
	me.tired = 0.5
	stand(coach, place.spots.tecnico, (place.spots.banco as Vector2 - place.spots.tecnico as Vector2).angle() + 0.35)
	coach.perform("cruza", {"blind": true})
	stand(boss, place.spots.presidente, PI * 0.5 + 0.55)
	boss.perform("calmo")
	if host != null:
		stand(host, place.spots.host, PI * 0.5 + 0.9)
		host.perform("anota")
	_rest_of_them()
	_tv(maxi(0, at - 1) if _beats.is_empty() else int((_beats[0] as Array)[0]), _beats.is_empty())
	_room(true)
	after(0.2, func() -> void: AudioManager.play("vento", -24.0))
	after(1.1, _next_beat)


## Quem já lutou espera na mesma sala; quem ainda vai lutar não está aqui.
func _rest_of_them() -> void:
	var spare := ["colega", "colega2"]
	for i in night.size():
		for id: int in [(night[i] as Bout).a, (night[i] as Bout).b]:
			if not others.has(id):
				continue
			var c: RefCounted = others[id]
			if i < at and not spare.is_empty():
				var key: String = spare.pop_front()
				stand(c, place.spots[key], PI * 0.5 - (0.3 if key == "colega" else 0.0))
				if key == "colega":
					c.perform("celular", {"blind": true})
				else:
					c.perform("senta", {"seat": 1.84, "lean": 0.30})
				c.set_meta(&"aqui", true)
			else:
				stand(c, AWAY + Vector2(0, i), 0.0)


func peer() -> Fighter:
	for id: int in others:
		if (others[id] as RefCounted).has_meta(&"aqui"):
			return w.fighter(id)
	# Sem o corpo dele na cena, a conversa ainda acontece: alguém que lutou antes está na sala.
	if at > 0:
		var was: Bout = night[at - 1]
		return w.fighter(int(was.result.winner_id)) if int(was.result.get("winner_id", -1)) >= 0 else w.fighter(was.a)
	return null


# --- Câmera -----------------------------------------------------------------------------------

func _eye_on(spot: Vector3, span: Vector2, dir: Vector3, fov: float, area: Rect2, cut: bool, push := 0.0, sec := 6.0) -> void:
	frame(spot, span, dir, fov, area, cut, push, sec)
	_cam["stop"] = 5.1
	_shoot(cut)


func _room(cut := false) -> void:
	if tall():
		_eye_on(Vector3(-2.92, 0.98, -2.5), Vector2(1.72, 1.9), Vector3(0.20, 0.16, 1.0), 34.0, Rect2(0.0, 0.12, 1.0, 0.50), cut, 0.05, 8.0)
	else:
		_eye_on(Vector3(-3.25, 1.10, -2.6), Vector2(3.9, 2.1), Vector3(0.16, 0.08, 1.0), 32.0, Rect2(0.36, 0.05, 0.62, 0.80), cut, 0.06, 9.0)


func _on(c: RefCounted, cut := true, wide := 1.0, push := 0.10) -> void:
	var p := Vector3(c.at.x / M, float(c.head.y) / M - 0.05, c.at.y / M)
	var f2: Vector2 = c.facing()
	var dir := Vector3(f2.x * 0.55, 0.02, maxf(0.55, f2.y))
	_eye_on(p, Vector2(0.95, 0.78) * wide, dir, 27.0, Rect2(0.05, 0.14, 0.90, 0.42) if tall() else Rect2(0.44, 0.08, 0.50, 0.78), cut, push, 5.0)


func _line(cut := true) -> void:
	if tall():
		# Em pé não cabe a fila inteira: os últimos dela e o presidente.
		_eye_on(Vector3(3.35, 1.15, -1.9), Vector2(3.0, 2.0), Vector3(-0.10, 0.05, 1.0), 34.0, Rect2(0.0, 0.12, 1.0, 0.58), cut, 0.05, 7.0)
		return
	_eye_on(Vector3(2.55, 1.15, -1.9), Vector2(5.4, 2.1), Vector3(-0.10, 0.05, 1.0), 34.0, Rect2(0.02, 0.05, 0.96, 0.70), cut, 0.05, 7.0)


# --- A espera ---------------------------------------------------------------------------------

func _head(i: int) -> String:
	return I18n.t("Luta %d de %d") % [i + 1, night.size()]


func _tv(i: int, done: bool) -> void:
	var x: Bout = night[i]
	var who := -1
	if done and int(x.result.get("winner_id", -1)) >= 0:
		who = 0 if int(x.result.winner_id) == x.a else 1
	place.screen.put(_head(i), w.fighter(x.a).short_name(), w.fighter(x.b).short_name(), Path.how(x.result) if done else I18n.t("Ao vivo"), who)


func _next_beat() -> void:
	_beat += 1
	phase = "espera"
	if _beat >= _beats.size():
		_called()
		return
	_room()
	var i := int((_beats[_beat] as Array)[0])
	_tv(i, false)
	me.gaze = Set.TV_AT * M
	coach.gaze = Set.TV_AT * M
	var rows := Cs.choices(w, f, peer())
	after(0.7, func() -> void: offer(rows))


func _chosen(what: String, _i: int) -> void:
	match phase:
		"espera":
			after(0.25, _spend.bind(what))
		"reacao":
			after(0.25, _react.bind(what))


func _spend(what: String) -> void:
	options = []
	phase = "ouve"
	var last: int = (_beats[_beat] as Array).back()
	var it: Bout = night[last]
	if what == "tv":
		for i: int in _beats[_beat]:
			_tv(i, false)
		_eye_on(Set.TV_AT, Vector2(1.9, 1.2), Vector3(sin(0.96), 0.02, cos(0.96)), 30.0, Rect2(0.04, 0.12, 0.92, 0.44) if tall() else Rect2(0.20, 0.06, 0.60, 0.66), false, 0.08, 5.0)
	var got := Cs.spend(w, f, b, it, what, peer())
	var who: RefCounted = null
	match String(got.who):
		"coach":
			who = coach
		"colega":
			for id: int in others:
				if (others[id] as RefCounted).has_meta(&"aqui"):
					who = others[id]
					break
	var wait := 0.3
	if what == "tv":
		wait = 1.5
		after(1.1, func() -> void:
			_tv(last, true)
			AudioManager.play("gongo", -16.0))
	elif who != null:
		who.gaze = me.head
		me.gaze = who.head
		var mid: Vector2 = ((me.at as Vector2) + (who.at as Vector2)) * 0.5 / M
		_eye_on(Vector3(mid.x, 1.32, mid.y), Vector2(2.3, 1.3), Vector3(0.05, 0.04, 1.0), 30.0, Rect2(0.03, 0.14, 0.94, 0.42) if tall() else Rect2(0.12, 0.06, 0.76, 0.66), false, 0.06, 6.0)
		if who == coach:
			coach.perform("fala", {"blind": true}, true)

	elif what == "casa":
		me.perform("senta", {"seat": 1.84, "lean": 0.16, "phone": true})
		me.gaze = Vector3.INF
		AudioManager.play("mail", -12.0)
		wait = 1.0
	elif what == "toalha":
		me.perform("toalha", {"seat": 1.84})
		me.gaze = Vector3.INF
		_quiet = 1.0
	after(wait, func() -> void:
		var long := say(who, String(got.name), String(got.t), 0 if who == coach else 2, 44.0)
		after(long + 1.3, func() -> void:
			if what != "tv":
				_tv(last, true)
				AudioManager.play("gongo", -18.0)
			hush()
			me.perform("senta", {"seat": 1.84, "lean": 0.20}, true)
			me.act_data.erase("phone")
			coach.perform("cruza", {"blind": true}, true)
			_quiet = 0.0
			_room()
			after(1.2, _next_beat)))


func _called() -> void:
	phase = "chamam"
	_room()
	me.gaze = Vector3(1.0, 1.5, 1.0) * M
	coach.gaze = Vector3.INF
	AudioManager.play("gongo", -12.0)
	var won := Cs.won(b, f)
	after(say(null, I18n.t("Produção"), I18n.t("Acabou a última. Todo mundo lá fora, ele vai falar.") if won else I18n.t("Acabou a última. Quem quiser ouvir, pode chegar."), 2, 46.0) + 1.0, _line_up)


# --- Os nomes ---------------------------------------------------------------------------------

func _line_up() -> void:
	hush()
	phase = "nomes"
	_quiet = 0.0
	AudioManager.play("sopro_arena", -18.0)
	var row: Array = _names.filter(func(id: int) -> bool: return id == f.id or others.has(id))
	if f.id not in row:
		row.append(f.id)
	for i in row.size():
		var c: RefCounted = me if int(row[i]) == f.id else others[row[i]]
		stand(c, Set.lane(i, row.size()), PI * 0.5 - 0.42)
		c.perform("calmo", {"blind": true})
		c.gaze = boss.head
	for id: int in others:
		if id not in row:
			stand(others[id], AWAY, 0.0)
	stand(coach, place.spots.torcida, 0.35)
	coach.perform("cruza", {"blind": true})
	coach.gaze = boss.head
	_line()
	after(1.2, func() -> void:
		boss.perform("fala", {"blind": true})
		boss.gaze = Vector3(1.6, 1.5, -1.6) * M
		var open := say(boss, boss.label, Cs.words(f, String(Cs.OPEN[absi(hash([w.seed, ev.id, "abre"])) % Cs.OPEN.size()])), 2, 42.0)
		after(open + 1.1, _next_name))


func _next_name() -> void:
	hush()
	_n += 1
	if _n >= _names.size():
		_over_names()
		return
	var id: int = _names[_n]
	_shown = 0.0
	phase = "nome"
	boss.talk = 0.0
	var mine := id == f.id
	var c: RefCounted = me if mine else others.get(id)
	# Quem ainda comemorava volta a esperar: braço aberto do lado entra na frente do rosto do próximo.
	for o: int in others:
		if o != id:
			others[o].perform("calmo", {"blind": true})
	if _n > 0 and not mine and _said.has(f.id):
		me.perform("calmo", {})
	if c != null:
		c.perform("baixa" if mine else "calmo", {}, true)
		_on(c, true, 1.0, 0.16 if mine else 0.08)
		boss.gaze = c.head
	else:
		_on(boss, true, 1.1)
		boss.gaze = Vector3(1.6, 1.5, -1.6) * M
	AudioManager.play("click", -20.0)
	_quiet = 1.0 if mine else 0.0
	after(3.1 if mine else 1.25, _verdict)


func _verdict() -> void:
	var id: int = _names[_n]
	var who := w.fighter(id)
	var note := ContenderSeries.nota_de(_bout_of(id), id)
	var mine := id == f.id
	var c: RefCounted = me if mine else others.get(id)
	_quiet = 0.0
	boss.perform("fala", {"blind": true}, true)
	var long := say(boss, boss.label, String(note.say), 2, 44.0)
	after(maxf(0.9, long * 0.9), func() -> void:
		_said[id] = bool(note.ok)
		_hit_t = 0.0
		_hit_ok = bool(note.ok)
		if _hit_ok:
			AudioManager.react("explode" if mine else "aplauso", -4.0 if mine else -12.0)
			AudioManager.play("win" if mine else "notify_good", -6.0 if mine else -14.0)
		else:
			AudioManager.play("lose" if mine else "tab", -8.0 if mine else -18.0)
		if c != null:
			if _hit_ok:
				c.smile = 1.0
				c.perform("plateia" if who.id % 2 == 0 or mine else "peito", {})
			else:
				c.perform("baixa", {})
		if mine:
			AudioManager.vibrate(60 if _hit_ok else 25)
			view.kick_camera(0.5 if _hit_ok else 0.15)
			if _hit_ok:
				coach.perform("plateia", {})
				coach.smile = 1.0
		after(1.9 if mine else 1.5, _mine if mine else _next_name))


func _bout_of(id: int) -> Bout:
	for x: Bout in night:
		if x.has(id):
			return x
	return null


func _mine() -> void:
	hush()
	phase = "reacao"
	_on(me, false, 1.25, 0.0)
	offer(Cs.reactions(w, f, b))


func _react(what: String) -> void:
	options = []
	phase = "fala"
	_answer = what
	var back := Cs.react(w, f, b, what)
	var ok := bool(ContenderSeries.nota_de(b, f.id).get("ok", false))
	var wait := 1.6
	match what:
		"grito":
			me.perform("muque", {})
			me.gaze = view.cam.position
			_flash_rate = 3.0
			AudioManager.react("explode", -8.0)
			after(1.5, func() -> void: _flash_rate = 0.0)
		"tecnico":
			_line(false)
			var spot: Vector2 = (me.at as Vector2) / M
			walk(coach, spot + Vector2(-0.52, 0.10), 0.0, 2.1, func() -> void:
				coach.perform("aperto", {"reach": 1.0, "met": 1.0})
				me.perform("aperto", {"reach": 1.0, "met": 1.0}))
			me.gaze = coach.head
			me.turn_to(PI, 0.2, 9.0)
			me.place(me.at, PI)
			wait = 2.6
		"familia":
			me.perform("peito", {})
			me.gaze = view.cam.position
		"volto", "obrigado", "discordo":
			me.perform("calmo", {})
			me.gaze = boss.head
	if back != "":
		after(0.7, func() -> void:
			_on(boss, true, 1.1)
			boss.gaze = me.head
			after(say(boss, boss.label, back, 2, 44.0) + 1.3, _next_name if _names.has(f.id) else _leave))
	else:
		after(wait, func() -> void:
			me.perform("calmo" if ok else "baixa", {})
			_next_name())


func _over_names() -> void:
	_shown = 9.0
	phase = "fim"
	boss.talk = 0.0
	var ok := bool(ContenderSeries.nota_de(b, f.id).get("ok", false))
	if ok:
		_welcome()
	elif _names.has(f.id):
		_leave()
	else:
		# Quem perdeu e não foi chamado: o presidente passa por ele na saída.
		_line(true)
		me.perform("baixa", {})
		after(0.8, func() -> void:
			walk(boss, (me.at as Vector2) / M + Vector2(0.80, 0.18), PI, 1.5, func() -> void:
				var mid: Vector2 = ((me.at as Vector2) + (boss.at as Vector2)) * 0.5 / M
				me.gaze = boss.head
				boss.gaze = me.head
				_eye_on(Vector3(mid.x, 1.42, mid.y), Vector2(1.9, 1.0), Vector3(-0.1, 0.02, 1.0), 28.0, Rect2(0.03, 0.14, 0.94, 0.36) if tall() else Rect2(0.44, 0.06, 0.54, 0.80), true, 0.05)
				boss.perform("fala", {"blind": true})
				after(say(boss, boss.label, String(ContenderSeries.nota_de(b, f.id).get("say", "")), 2, 44.0) + 0.9, func() -> void:
					hush()
					phase = "reacao"
					offer(Cs.reactions(w, f, b)))))


## O presidente atravessa o palco e estende a mão: dali para o contrato.
func _welcome() -> void:
	_line(true)
	var spot: Vector2 = (me.at as Vector2) / M
	me.perform("calmo", {})
	me.gaze = boss.head
	after(0.5, func() -> void:
		walk(me, Vector2(maxf(spot.x, 3.0), -1.30), 0.0, 1.5)
		walk(boss, Vector2(maxf(spot.x, 3.0) + 0.86, -1.30), PI, 1.5, _handshake))


func _handshake() -> void:
	if walking(me):
		after(0.15, _handshake)
		return
	me.perform("aperto", {"reach": 1.42, "met": 1.0})
	boss.perform("aperto", {"reach": 1.42, "met": 1.0})
	me.smile = 1.0
	boss.smile = 0.7
	me.gaze = boss.head
	boss.gaze = me.head
	var mid: Vector2 = ((me.at as Vector2) + (boss.at as Vector2)) * 0.5 / M
	_eye_on(Vector3(mid.x, 1.32, mid.y), Vector2(1.9, 1.15), Vector3(-0.06, 0.02, 1.0), 28.0, Rect2(0.03, 0.14, 0.94, 0.44) if tall() else Rect2(0.14, 0.06, 0.72, 0.68), true, 0.05)
	_flash_rate = 2.0
	after(0.5, func() -> void:
		after(say(boss, boss.label, Cs.words(f, String(Cs.HELLO[absi(hash([w.seed, f.id, "ola"])) % Cs.HELLO.size()])), 2, 44.0) + 1.1, func() -> void: close({"ok": true, "k": _answer})))


func _leave() -> void:
	hush()
	close({"ok": false, "k": _answer})


# --- Quadro -----------------------------------------------------------------------------------

func step(delta: float) -> void:
	super.step(delta * (2.6 if held and options.is_empty() else 1.0))


func _tick(delta: float) -> void:
	place.step(delta)
	_shown += delta
	_hit_t += delta
	if ROBOT >= 0 and not options.is_empty() and options_t > 0.9 and chosen < 0:
		_take(mini(ROBOT, options.size() - 1))
	# Na vez dele só se ouve o coração.
	if _quiet > 0.0 and phase in ["nome", "ouve"]:
		_pulse -= delta
		if _pulse <= 0.0:
			_pulse = 0.86
			AudioManager.play("coracao", -9.0 if phase == "nome" else -18.0)
			if phase == "nome":
				AudioManager.vibrate(18)


func _paint(s: float) -> void:
	if not phase in ["nome", "nomes", "reacao", "fala", "fim"] or _n < 0:
		return
	_board(s)
	if _n < _names.size() and phase == "nome":
		_plate(s)


## Os nomes da noite na ordem em que são ditos. Verde de quem fica; quem não fica perde a tinta.
func _board(s: float) -> void:
	var x := (18.0 if tall() else 30.0) * s
	var y := (66.0 if tall() else 30.0) * s
	var px := roundi((21.0 if tall() else 23.0) * s)
	for i in _names.size():
		var id: int = _names[i]
		if i > _n and phase != "fim" and id != f.id and i >= night.size():
			continue # Perdedor que assina é surpresa: só entra na lista quando é chamado.
		var words := w.fighter(id).short_name().to_upper()
		var known := _said.has(id)
		var tint := Color(1, 1, 1, 1.0 if i == _n and phase == "nome" else 0.62)
		if known:
			tint = YES if bool(_said[id]) else Color(1, 1, 1, 0.34)
		var line := Vector2(x, y + px * (0.95 + 1.28 * i))
		draw_string_outline(_bold, line, words, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, px, roundi(5.0 * s), Color(0, 0, 0, 0.55 * tint.a))
		draw_string(_bold, line, words, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, px, tint)
		if known and not bool(_said[id]):
			var wide := _bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_line(line + Vector2(-3.0 * s, -px * 0.32), line + Vector2(wide + 4.0 * s, -px * 0.38), Color(1, 1, 1, 0.45), 2.0 * s)


## De quem ele está falando: o nome grande, como foi a luta e a resposta carimbada.
func _plate(s: float) -> void:
	var who := w.fighter(int(_names[_n]))
	var x := (18.0 if tall() else 30.0) * s
	var wide := size.x - 36.0 * s if tall() else size.x * 0.42
	var y := size.y * (0.60 if tall() else 0.46)
	var a := smoothstep(0.0, 0.25, _shown)
	var it := _bout_of(who.id)
	draw_rect(Rect2(x, y, 64.0 * s * a, 7.0 * s), Color("#D20A0A"))
	PosterLabel.print_line(self, Rect2(x + 2.0 * s, y + 16.0 * s, wide, 62.0 * s), who.short_name().to_upper(), roundi(58.0 * s), Color(0, 0, 0, 0.5 * a), 110.0)
	PosterLabel.print_line(self, Rect2(x, y + 14.0 * s, wide, 62.0 * s), who.short_name().to_upper(), roundi(58.0 * s), Color(1, 1, 1, a), 110.0)
	var sub := "%s   %s" % [who.record_text(), (Path.how(it.result) if int(it.result.get("winner_id", -1)) == who.id else I18n.t("Perdeu a luta"))]
	draw_string_outline(_mid, Vector2(x, y + 98.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(21.0 * s), roundi(5.0 * s), Color(0, 0, 0, 0.5 * a))
	draw_string(_mid, Vector2(x, y + 98.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, wide, roundi(21.0 * s), Color(1, 1, 1, 0.86 * a))
	if not _said.has(who.id):
		return
	var ok: bool = _said[who.id]
	var words := I18n.t("Contrato") if ok else I18n.t("Hoje não")
	var q := smoothstep(0.0, 0.14, _hit_t)
	var grow := lerpf(1.55, 1.0, q) if not AppSettings.reduce_motion else 1.0
	var tint := YES if ok else Color("#C9C6BC")
	var px := roundi(46.0 * s)
	var font := Fonts.cut(900.0, 96.0)
	var w0 := font.get_string_size(words.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Rect2(-Vector2(w0 * 0.5 + 18.0 * s, 32.0 * s), Vector2(w0 + 36.0 * s, 64.0 * s))
	draw_set_transform(Vector2(x + box.size.x * 0.5 + 4.0 * s, y + 150.0 * s), -0.045, Vector2(grow, grow))
	draw_rect(box, Color(0.02, 0.02, 0.025, 0.72 * q))
	draw_rect(box, Color(tint, q), false, 5.0 * s)
	draw_string(font, Vector2(-w0 * 0.5, px * 0.36), words.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(tint, q))
	draw_set_transform(Vector2.ZERO)
