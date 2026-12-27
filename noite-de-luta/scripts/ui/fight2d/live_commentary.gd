extends RefCounted
## A cabine só lê as fotos do placar já entregues ao público. O relógio da
## luta, e não a quantidade de quadros, determina o intervalo das chamadas.
const GAP := 24.0
const DURATION := 6.0
var _names: Array[String] = []
var _opening := ""
var _last := -GAP
var _seen := {}
var _trailing := -1
var _home := -1
var _big := false
var _round := 0
var _peak := 0.0
var _peak_at := 0.0
var title := ""
var reaction := ""


func setup(w: GameWorld, bout: Bout) -> void:
	var a := w.fighter(bout.a)
	var b := w.fighter(bout.b)
	var ev := w.event(bout.event_id)
	_names = [a.short_name(), b.short_name()]
	var belt := bout.title or bout.interim or not bout.belt.is_empty() or bout.lg == "zen:t"
	var hot := Rivalry.heat(w, a, b) >= Rivalry.NAMED
	_big = belt or hot or bout.main_event or bout.lg == "vfl:f"
	if ev != null and a.nation != b.nation:
		_home = 0 if ev.nation == a.nation else (1 if ev.nation == b.nation else -1)
	var series := Rivalry.h2h_text(a, b.id)
	if not series.is_empty():
		_opening = I18n.t("Reencontro  ·  %s %s %s") % [_names[0], series, _names[1]]
	elif hot:
		_opening = I18n.t("Rivalidade  ·  %s vs %s") % [_names[0], _names[1]]
	elif belt:
		_opening = I18n.t("Vale o cinturão  ·  %s") % Matchmaker.division_name(bout.division)
	elif _home >= 0:
		_opening = I18n.t("%s luta em casa, em %s.") % [_names[_home], ev.city] if not ev.city.is_empty() else I18n.t("%s luta em casa.") % _names[_home]
	elif a.base == b.base:
		_opening = I18n.t("A mesma escola nos dois cantos  ·  %s") % I18n.t(Styles.short(a.base))
	else:
		_opening = I18n.t("Estilos  ·  %s vs %s") % [I18n.t(Styles.short(a.base)), I18n.t(Styles.short(b.base))]


func audience(scale: float) -> float:
	return minf(1.35, scale * (1.13 if _big else 1.0))


## Nas vistas com imagem o palco faz a mixagem no instante do impacto.
## No texto a empolgação cai ao longo dos segundos depois de cada ataque.
func crowd(now: float) -> float:
	return maxf(0.24 if _big else 0.16, _peak - maxf(0, now - _peak_at) * 0.085)


func current(now: float) -> String:
	return title if now >= _last and now < _last + DURATION else ""


func _say(now: float, key: String, line: String, sound: String = "") -> String:
	_seen[key] = true
	_last = now
	title = line
	reaction = sound
	return line


func _start(number: int, previous: Array) -> String:
	_round = number
	_last = -GAP
	_peak = 0.0
	_peak_at = 0.0
	_seen.clear()
	_trailing = -1
	title = ""
	if number == 1 or previous.size() != 2:
		return _say(0.0, "start", _opening)
	for i in 2:
		var row: Dictionary = previous[i]
		if int(row.get("kd", 0)) > 0:
			return _say(0.0, "start", I18n.t("%s já conseguiu um knockdown.") % _names[i])
		if float(row.get("ctrl", 0)) >= 90.0:
			return _say(0.0, "start", I18n.t("%s já soma %s de controle.") % [_names[i], Fmt.clock(row.ctrl)])
	var diff := int(previous[0].get("sig_land", 0)) - int(previous[1].get("sig_land", 0))
	if absi(diff) >= 5:
		return _say(0.0, "start", I18n.t("%s acertou %d golpes significativos a mais.") % [_names[0 if diff > 0 else 1], absi(diff)])
	return ""


func receive(ev: Dictionary, previous: Array) -> String:
	reaction = ""
	var now := float(ev.t)
	if int(ev.r) != _round:
		return _start(int(ev.r), previous)
	var kind := String(ev.kind)
	var side := int(ev.side)
	if kind in ["fim", "round"]:
		title = ""
		return ""
	if kind in ["forte", "kd", "fin", "queda"]:
		var energy := 1.0 if kind == "kd" else (0.76 if kind == "fin" else 0.55)
		_peak = maxf(crowd(now), minf(1.0, energy + (0.14 if side >= 0 and side == _home else 0.0)))
		_peak_at = now
	var rows: Array = ev.get("ls", [])
	if rows.size() != 2:
		return ""
	var diff := int(rows[0].get("sig_land", 0)) - int(rows[1].get("sig_land", 0))
	if _trailing < 0 and absi(diff) >= 6:
		_trailing = 1 if diff > 0 else 0
	# Deixe o narrador descrever as interrupções e os sustos primeiro.
	if now - _last < GAP or kind in ["kd", "fin"] or now >= FightEngine.ROUND_S - 6.0:
		return ""
	if not _seen.has("turn") and _trailing >= 0 and (diff if _trailing == 0 else -diff) > 0:
		return _say(now, "turn", I18n.t("%s virou a conta dos golpes significativos no round!") % _names[_trailing], "aplauso")
	for i in 2:
		var row: Dictionary = rows[i]
		var rival: Dictionary = rows[1 - i]
		var attempts := int(rival.get("td_att", 0))
		if not _seen.has("defense") and attempts >= 3 and int(rival.get("td", 0)) == 0:
			return _say(now, "defense", I18n.t("%s defendeu as %d quedas deste round.") % [_names[i], attempts], "aplauso")
		if not _seen.has("chain") and int(row.get("linked", 0)) >= 2:
			return _say(now, "chain", I18n.t("%s já encadeou duas quedas neste round.") % _names[i])
		if not _seen.has("lock") and int(row.get("sub_lock", 0)) >= 2:
			return _say(now, "lock", I18n.t("%s já encaixou duas finalizações no round.") % _names[i], "uuuh")
		if not _seen.has("control") and float(row.get("ctrl", 0.0)) >= 60.0:
			return _say(now, "control", I18n.t("%s já tem um minuto de controle no round.") % _names[i])
		if not _seen.has("counter") and int(row.get("counters", 0)) >= 3:
			return _say(now, "counter", I18n.t("%s acertou %d contragolpes neste round.") % [_names[i], int(row.counters)])
		if not _seen.has("legs") and int(row.get("legs", 0)) >= 5:
			return _say(now, "legs", I18n.t("%s insiste nas pernas. Já são %d acertos no round.") % [_names[i], int(row.legs)])
		if not _seen.has("body") and int(row.get("body", 0)) >= 6:
			return _say(now, "body", I18n.t("%s já acertou %d no corpo neste round.") % [_names[i], int(row.body)])
		if not _seen.has("accuracy") and int(row.get("sig_att", 0)) >= 15 and float(row.get("sig_land", 0)) / row.sig_att >= 0.66:
			return _say(now, "accuracy", I18n.t("%s acertou %d de %d golpes significativos no round.") % [_names[i], int(row.sig_land), int(row.sig_att)])
	return ""
