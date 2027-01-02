extends "res://scripts/ui/promo/film_base.gd"
## O fim da noite do Contender Series: os vencedores em fila na jaula, a repórter e o presidente da casa no microfone. Ele chama
## nome por nome, conta o que viu e diz se assina. Quem ganha o contrato comemora e cumprimenta; quem não ganha ouve em pé. No fim
## os contratados posam com ele. Nada é decidido aqui: tudo vem de `ContenderSeries.order` e `nota_de`. Tocar passa ao próximo.
## Distância entre um e outro na fila.
const GAP := 0.96
const YES := ["peito", "muque", "plateia", "aponta"]

var _ids: Array = []
var _rows: Array = [] ## {"who", "f", "b", "note", "x"}
var _now := -1
var _phase := "abre" ## abre, nome, fala, resposta, sai, foto, fim
var _mark := 0.0 ## quando a fase começou
var _signed := 0
var _count_t := 9.0
var _wait := 0.0
var _boss: RefCounted
var _host: RefCounted


func _enter() -> void:
	meter = false
	_ids = ContenderSeries.order(w, ev)
	_boss = cast.host
	_host = cast["repórter"]
	var line: Vector2 = stage.spots.fila
	for i in _ids.size():
		var who: RefCounted = cast.get("c%d" % i)
		if who == null:
			continue
		var fid := int(_ids[i])
		var bout := _bout_of(fid)
		var x := line.x + (i - (_ids.size() - 1) * 0.5) * GAP
		_rows.append({"who": who, "f": w.fighter(fid), "b": bout, "note": ContenderSeries.nota_de(bout, fid), "x": x})
		stand(who, Vector2(x, line.y + 0.05 * absf(i - (_ids.size() - 1) * 0.5)), FRONT - 0.05 * (i - (_ids.size() - 1) * 0.5))
		who.settle()
		who.perform(["calmo", "cintura", "cruza", "calmo", "cintura", "calmo"][hash([fid, "fila"]) % 6], {})
		who.gaze = eyes_of(_boss)
	stand(_boss, stage.spots.dirigente, -FRONT - 0.30)
	stand(_host, stage.spots.reporter, PI - 0.55)
	_boss.settle()
	_host.settle()
	_host.smile = 0.5
	mic_for(_host)
	mic_for(_boss)
	_boss.perform("calmo")
	_host.perform("calmo")
	noise = 0.30
	_flash_rate = 0.5
	_go("abre")
	# A casa inteira primeiro, por cima da grade; depois a fila.
	frame(Vector3(0.2, 0.95, -0.9), Vector2(8.2 if not tall() else 4.6, 4.2), Vector3(0.34, 0.50, 1.0), 34.0, Rect2(0, 0, 1, 1), true, 0.10, 5.0, true)
	after(3.4, func() -> void:
		_two()
		say(_host, _host.label if _host.label != "" else I18n.t("Repórter"), I18n.t("Presidente, acabou a noite. Quem sai daqui com contrato?"), 2)
		_host.gaze = eyes_of(_boss)
		_boss.gaze = eyes_of(_host)
		_host.perform("quieto", {"low": 0.52}))
	after(7.0, func() -> void:
		_boss.gaze = eyes_of((_rows[0] as Dictionary).who)
		_host.perform("calmo")
		_boss.perform("quieto", {"low": 0.52})
		say(_boss, _boss.label, _hello(), 2))
	after(10.4, _next)


func _bout_of(fid: int) -> Bout:
	for bid: int in ev.bouts:
		var x := w.bout(bid)
		if x != null and x.has(fid):
			return x
	return b


func _hello() -> String:
	var total := ev.bouts.size()
	return I18n.t("Foram %d lutas e muita gente pedindo emprego. Vamos aos nomes.") % total


func _go(phase: String) -> void:
	_phase = phase
	_mark = clock


func _since() -> float:
	return clock - _mark


# --- Câmeras ----------------------------------------------------------------------------------

## O presidente e a repórter, vistos da fila.
func _two() -> void:
	var mid: Vector2 = (_boss.at + _host.at) * 0.5 / M
	frame(Vector3(mid.x, 1.36, mid.y), Vector2(1.75, 1.20), Vector3(-0.50, 0.03, -1.0), 34.0, clear_area(), true, 0.06, 6.0, true)


func _boss_shot() -> void:
	_boss.perform("quieto", {"low": 0.52})
	frame(Vector3(_boss.at.x / M, 1.46, _boss.at.y / M), Vector2(0.90, 0.86), Vector3(-0.62, 0.02, -1.0), 30.0, clear_area(), true, 0.10, 5.0, true)


func _fighter_shot(row: Dictionary, wide := 1.0, cut := true) -> void:
	var at: Vector2 = row.who.at / M
	var high: float = 1.36 * row.who.root.scale.y
	frame(Vector3(at.x, high, at.y), Vector2(1.30, 1.20) * wide, Vector3(clampf(-at.x * 0.10 - 0.16, -0.5, 0.3), 0.02, 1.0), 31.0, clear_area(), cut, 0.08, 5.0, true)


## A fila inteira, com o presidente de costas no canto do quadro.
func _line_shot() -> void:
	frame(Vector3(stage.spots.fila.x, 1.10, stage.spots.fila.y), Vector2(4.9 if not tall() else 2.3, 2.0), Vector3(-0.42, 0.14, 1.0), 48.0, Rect2(0, 0, 1, 1), true, 0.05, 5.0, true)


# --- O roteiro --------------------------------------------------------------------------------

func _next() -> void:
	clear_queue()
	hush()
	_now += 1
	if _now >= _rows.size():
		_photo()
		return
	var row: Dictionary = _rows[_now]
	_go("nome")
	untag()
	tag((row.f as Fighter).display_name(), "%s   %s" % [(row.f as Fighter).record_text(), _how(row)], 2, 30.0)
	_fighter_shot(row)
	var who: RefCounted = row.who
	who.perform("calmo")
	who.gaze = eyes_of(_boss)
	_boss.gaze = eyes_of(who)
	_host.gaze = eyes_of(who)
	noise = 0.20
	# Um passo à frente quando ouve o próprio nome.
	walk(who, who.at / M + Vector2(0, 0.42), FRONT, 0.75, func() -> void: who.perform("calmo"))
	after(0.35, func() -> void: roar(0.45, "aplauso"))
	after(2.5, func() -> void:
		_go("fala")
		_boss_shot()
		_wait = say(_boss, _boss.label, _line(row), 2, 32.0))


func _line(row: Dictionary) -> String:
	var said_ := String(row.note.get("say", ""))
	if said_ != "":
		return said_
	return I18n.t("Está dentro.") if bool(row.note.get("ok", false)) else I18n.t("Hoje não.")


func _answer() -> void:
	var row: Dictionary = _rows[_now]
	var who: RefCounted = row.who
	_go("resposta")
	hush()
	_boss.perform("calmo")
	_fighter_shot(row, 1.22)
	if bool(row.note.get("ok", false)):
		answer(I18n.t("Contratada" if (row.f as Fighter).is_female() else "Contratado"), GOLD, INK)
		_signed += 1
		_count_t = 0.0
		who.smile = 1.0
		_boss.smile = 0.7
		var deed: String = YES[hash([row.f.id, ev.id]) % YES.size()]
		who.perform(deed, {"kind": hash([row.f.id, "k"]) % 3, "up": 0.5})
		who.gaze = Vector3.INF
		roar(0.95, "explode" if _signed == 1 else "grito")
		_flash_rate = 5.0
		noise = 0.6
		AudioManager.vibrate(40)
		# Vai até ele e aperta a mão.
		after(2.3, func() -> void:
			_flash_rate = 0.8
			who.perform("")
			_handshake(row))
	else:
		answer(I18n.t("Hoje não"), Color(0.20, 0.21, 0.23, 0.92))
		who.smile = 0.0
		who.perform("baixa", {})
		who.gaze = Vector3.INF
		roar(0.35, "aplauso")
		noise = 0.18
		after(1.9, func() -> void:
			who.perform("cintura", {})
			who.gaze = eyes_of(_boss))
		after(3.3, func() -> void:
			walk(who, Vector2(row.x, stage.spots.fila.y), FRONT, 0.7, func() -> void: who.perform("calmo"))
			_next())


func _handshake(row: Dictionary) -> void:
	var who: RefCounted = row.who
	_go("sai")
	untag()
	var boss_at: Vector2 = _boss.at / M
	var way: Vector2 = (who.at / M - boss_at).normalized()
	var to: Vector2 = boss_at + way * 0.80
	_boss.gaze = eyes_of(who)
	who.gaze = eyes_of(_boss)
	# O corte já o pega chegando; a repórter fica fora deste quadro.
	stand(who, to + way * 1.1, (-way).angle())
	_host.root.position.y = -40.0 * M
	frame(Vector3((to.x + boss_at.x) * 0.5, 1.28, (to.y + boss_at.y) * 0.5), Vector2(1.9, 1.35), Vector3(-1.0, 0.04, 0.10 if who.at.x < _boss.at.x else 0.5), 34.0, clear_area(), true, 0.05, 4.0, true)
	walk(who, to, (-way).angle(), 1.05, func() -> void:
		who.perform("aperto", {"reach": 1.42, "met": 1.0})
		_boss.perform("aperto", {"reach": 1.42, "met": 1.0})
		_boss.place(_boss.at, way.angle())
		after(1.5, func() -> void:
			who.perform("")
			_boss.perform("calmo")
			_boss.smile = 0.2
			stand(who, Vector2(row.x, stage.spots.fila.y), FRONT)
			who.perform("cruza" if _now % 2 == 0 else "calmo")
			_host.root.position.y = 0.0
			_next()))


## Os contratados e o presidente, de frente para os fotógrafos.
func _photo() -> void:
	_go("foto")
	untag()
	var inside := _rows.filter(func(x: Dictionary) -> bool: return bool(x.note.get("ok", false)))
	noise = 0.5
	if inside.is_empty():
		_line_shot()
		after(3.0, func() -> void: close({}))
		return
	_line_shot()
	for row: Dictionary in _rows:
		if row not in inside:
			walk(row.who, stage.spots.saida + Vector2(0.0, 0.25 * _rows.find(row)), PI, 1.0)
	_boss.perform("quieto", {"low": 0.52})
	after(0.4, func() -> void: say(_boss, _boss.label, (I18n.t("Um contrato hoje. Bem-vindo.") if inside.size() == 1 else I18n.t("São %d contratos hoje. Bem-vindos.") % inside.size()), 2))
	var spot: Vector2 = stage.spots.foto
	var n_ := inside.size() + 1
	var seat := 0
	for i in n_:
		var at := Vector2(spot.x + (i - (n_ - 1) * 0.5) * 0.72, spot.y - 0.62 + 0.05 * absf(i - (n_ - 1) * 0.5))
		if i == n_ / 2:
			walk(_boss, at, FRONT, 1.05, func() -> void: _boss.perform("calmo"))
			_boss.gaze = Vector3.INF
			_boss.smile = 0.8
			continue
		var who: RefCounted = (inside[seat] as Dictionary).who
		var kind := seat % 3
		seat += 1
		walk(who, at, FRONT, 1.0, func() -> void: who.perform(["muque", "cruza", "calmo"][kind], {"kind": 1}))
		who.gaze = Vector3.INF
		who.smile = 0.9
	walk(_host, Vector2(3.1, 0.9), PI, 1.0)
	after(3.6, func() -> void:
		hush()
		frame(Vector3(spot.x, 1.02, spot.y - 0.6), Vector2(maxf(3.0, 0.78 * n_), 2.0), Vector3(0.0, 0.05, 1.0), 40.0, Rect2(0.02, 0.02, 0.96, 0.86), true, 0.08, 5.0, true)
		_flash_rate = 9.0
		roar(0.9, "grito"))
	after(8.6, func() -> void: close({}))


func _tick(delta: float) -> void:
	super(delta)
	_count_t += delta
	if _phase == "fala" and _since() > _wait + 0.75:
		_answer()


## Tocar adianta: a fala que está saindo termina; depois, o próximo nome.
func _tap() -> void:
	if _since() < 0.35:
		return
	match _phase:
		"abre":
			_next()
		"nome":
			clear_queue()
			_go("fala")
			_boss_shot()
			_wait = say(_boss, _boss.label, _line(_rows[_now]), 2, 32.0)
		"fala":
			_answer()
		"resposta", "sai":
			var row: Dictionary = _rows[_now]
			stand(row.who, Vector2(row.x, stage.spots.fila.y), FRONT)
			row.who.perform("")
			_boss.place(_boss.at, -FRONT - 0.30)
			_host.root.position.y = 0.0
			_boss.perform("calmo")
			_next()
		"foto":
			close({})


# --- Grafismo ---------------------------------------------------------------------------------

func _paint(s: float) -> void:
	super(s)
	if _phase != "abre":
		_counter(s)
	if _phase == "foto" and _since() > 3.8 and _signed > 0:
		var t := _since() - 3.8
		var a := smoothstep(0.0, 0.3, t)
		var words := (I18n.t("1 contrato") if _signed == 1 else I18n.t("%d contratos") % _signed).to_upper()
		var box := Rect2(size.x * 0.05, size.y - (150.0 if tall() else 112.0) * s, size.x * 0.9, 76.0 * s)
		PosterLabel.print_line(self, Rect2(box.position + Vector2(0, 3.0 * s), box.size), words, roundi(66.0 * s), Color(0, 0, 0, 0.6 * a), 112.0, HORIZONTAL_ALIGNMENT_CENTER)
		PosterLabel.print_line(self, box, words, roundi(66.0 * s), Color(GOLD, a), 112.0, HORIZONTAL_ALIGNMENT_CENTER)


func _how(row: Dictionary) -> String:
	var bout: Bout = row.b
	var won := int(bout.result.get("winner_id", -1)) == int(row.f.id)
	var method := String(bout.result.get("method", "DEC"))
	var how := I18n.t({"KO": "Nocaute", "TKO": "Nocaute técnico", "FIN": "Finalização"}.get(method, "Decisão"))
	if method in ["KO", "TKO", "FIN"]:
		how += " · R%d %s" % [int(bout.result.get("round", 1)), Fmt.clock(float(bout.result.get("time", 300.0)))]
	return how if won else I18n.t("Perdeu a luta")


## Quantos já saíram com contrato: uma ficha por nome chamado.
func _counter(s: float) -> void:
	var n_ := _rows.size()
	var step_ := 20.0 * s
	var x := 24.0 * s
	var y := (66.0 if tall() else 24.0) * s
	draw_rect(Rect2(x - 12.0 * s, y - 8.0 * s, maxf(126.0 * s, n_ * step_ + 18.0 * s), 56.0 * s), Color(0.045, 0.047, 0.055, 0.82))
	PosterLabel.print_line(self, Rect2(x, y, 300.0 * s, 26.0 * s), I18n.t("Contratos").to_upper(), roundi(22.0 * s), Color(1, 1, 1, 0.85), 104.0)
	for i in n_:
		var done := i < _now or (i == _now and _phase in ["resposta", "sai"]) or _phase == "foto"
		var ok := bool((_rows[i] as Dictionary).note.get("ok", false))
		var pop := 1.0 + 0.6 * exp(-7.0 * _count_t) if i == _now and ok else 1.0
		var box := Rect2(x + i * step_, y + 32.0 * s, 14.0 * s, 7.0 * s)
		var c := box.get_center()
		box = Rect2(c - box.size * 0.5 * pop, box.size * pop)
		draw_rect(box, (GOLD if ok else Color(1, 1, 1, 0.20)) if done else Color(1, 1, 1, 0.45))
