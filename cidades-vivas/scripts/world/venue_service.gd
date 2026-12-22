class_name VenueService
extends RefCounted
## O que o jogador faz no autódromo e no zoológico: comprar ingresso na bilheteria (arquibancada
## ou camarote no autódromo, com a corrida do dia; inteira no zoológico, que fecha às segundas),
## inscrever-se no dia de pista no painel da equipe, ver o calendário na direção de prova e no
## telão, e ler o mapa do parque com os horários da alimentação dos animais.
## Preços, horários, calendário e textos em `data/world/lugares.json`.

const CFG := "res://data/world/lugares.json"
const TRACK_META := "dia_de_pista"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists(CFG):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return _cfg


static func _tx(k: String, fallback := "") -> String:
	return String(cfg().get("textos", {}).get(k, fallback))


static func place_of(b: Building, rd: Dictionary) -> String:
	## "autodromo" ou "zoologico", pelo cômodo (bilheteria) ou pelas marcas do prédio.
	var s := String(rd.get("setor", ""))
	if s in ["autodromo", "zoologico", "camping"]:
		return s
	if s == "equipe":
		return "autodromo"
	for t: Variant in b.def.get("tags", []):
		if String(t) in ["autodromo", "zoologico", "camping"]:
			return String(t)
	return ""


static func prompt(player: Node, o: Dictionary, idx: WorldIndex) -> Array:
	var tags: Array = o.get("tags", [])
	if not ("bilheteria" in tags or "dia_de_pista" in tags or "direcao_prova" in tags or "painel_cronometragem" in tags or "mapa_parque" in tags):
		return []
	var b: Building = idx.building(int(o.get("building", -1)))
	if b == null:
		return []
	var rd: Dictionary = (b.def.get("comodos", {}) as Dictionary).get(String(o.get("room", "")), {})
	var place := place_of(b, rd)
	var hud: Object = player.game.hud
	if "mapa_parque" in tags:
		if place == "camping":
			return ["E  Ver o mapa das trilhas", func() -> void: hud.toast(trails_text(), "info")]
		return ["E  Ler o mapa do parque", func() -> void: hud.toast(park_text(), "info")]
	if "direcao_prova" in tags or "painel_cronometragem" in tags:
		return ["E  Ver o calendário de corridas", func() -> void: hud.toast(calendar_text(), "info")]
	if "dia_de_pista" in tags:
		var team := String(rd.get("empresa", "equipe"))
		if has_track_day(player):
			return [_tx("dia_de_pista_ativo", "Inscrito no dia de pista."), Callable()]
		var td: Dictionary = cfg().get("autodromo", {}).get("dia_de_pista", {})
		var h: Array = td.get("horario", [9, 17])
		if not _open_today(td.get("dias", [])) or not Clock.in_window(Clock.hour_f(), float(h[0]), float(h[1]) - 1.0):
			return [_tx("sem_dia_de_pista", "Dia de pista fechado.") % [int(h[0]), int(h[1])], Callable()]
		return ["E  Dia de pista com a %s · R$ %d" % [team, int(td.get("preco", 650))], func() -> void: track_day(player, team)]
	# bilheteria
	if place == "":
		return []
	var q: Dictionary = cfg().get(place, {})
	var hr: Array = q.get("horario", [8, 18])
	if q.has("dias") and not _open_today(q["dias"]):
		return [_tx("fechado_dia", "Fechado hoje"), Callable()]
	if not Clock.in_window(Clock.hour_f(), float(hr[0]), float(hr[1])):
		return [_tx("fechado", "Fechado agora · abre às %02dh") % int(hr[0]), Callable()]
	if place == "camping":
		var dp := int(q.get("ingresso", {}).get("diaria", 60))
		if has_ticket(player, place):
			return [_tx("ingresso_camping", "Diária paga.") % "", Callable()]
		return ["E  Diária do camping · R$ %d" % dp, func() -> void: buy_ticket(player, place, "diaria")]
	if place == "zoologico":
		var price := int(q.get("ingresso", {}).get("inteira", 45))
		return ["E  Ingresso do zoológico · R$ %d" % price, func() -> void: buy_ticket(player, place, "inteira")]
	return ["E  Ingressos do autódromo", func() -> void: open_track_tickets(player, b)]


static func _open_today(days: Array) -> bool:
	var wd := Clock.weekday()
	for d: Variant in days:
		if int(d) == wd:
			return true
	return days.is_empty()


# ------------------------------------------------------------------ ingressos

static func open_track_tickets(player: Node, b: Building) -> void:
	var prices: Dictionary = cfg().get("autodromo", {}).get("ingresso", {})
	var rows: Array = []
	for k: String in ["arquibancada", "camarote"]:
		if prices.has(k):
			rows.append(["%s · R$ %d" % [k.capitalize(), int(prices[k])], buy_ticket.bind(player, "autodromo", k)])
	ChoicePanel.open(player.game.hud, player, b.display_name, today_event(), rows)


static func buy_ticket(player: Node, place: String, kind: String) -> bool:
	var q: Dictionary = cfg().get(place, {})
	var price := int(q.get("ingresso", {}).get(kind, 0))
	var hud: Object = player.game.hud
	if not BusinessService._pay(player, price, "Ingresso · %s" % place):
		hud.toast(_tx("sem_dinheiro", "Saldo insuficiente."), "info")
		return false
	Clock.advance(2.0)
	player.set_meta("ingresso_" + place, {"dia": Clock.day(), "tipo": kind})
	var msg: String
	if place == "camping":
		msg = _tx("ingresso_camping", "Diária paga. %s") % String(q.get("regras", ""))
	elif place == "zoologico":
		msg = _tx("ingresso_zoo", "Ingresso comprado. %s") % ", ".join(q.get("alimentacao", []).slice(0, 2))
	elif kind == "camarote":
		msg = _tx("ingresso_camarote", "Camarote. Hoje: %s.") % today_event()
	else:
		msg = _tx("ingresso_autodromo", "Arquibancada. Hoje: %s.") % today_event()
	hud.toast(msg + "  −R$ %d" % price, "dinheiro")
	return true


static func has_ticket(player: Node, place: String) -> bool:
	var k := "ingresso_" + place
	return player.has_meta(k) and int((player.get_meta(k) as Dictionary).get("dia", -1)) == Clock.day()


# ------------------------------------------------------------------ autódromo

static func track_day(player: Node, team: String) -> bool:
	var td: Dictionary = cfg().get("autodromo", {}).get("dia_de_pista", {})
	var price := int(td.get("preco", 650))
	var hud: Object = player.game.hud
	if not BusinessService._pay(player, price, "Dia de pista · %s" % team):
		hud.toast(_tx("sem_dinheiro", "Saldo insuficiente."), "info")
		return false
	Clock.advance(10.0)
	var h: Array = td.get("horario", [9, 17])
	player.set_meta(TRACK_META, {"dia": Clock.day(), "ate": int(h[1]), "equipe": team})
	hud.toast(_tx("dia_de_pista", "Inscrito com a %s até as %02dh.") % [team, int(h[1])] + "  −R$ %d" % price, "dinheiro")
	return true


static func has_track_day(player: Node) -> bool:
	## Para o fio dos carros e da pista: o jogador pode entrar na pista com o próprio carro hoje.
	if not player.has_meta(TRACK_META):
		return false
	var t: Dictionary = player.get_meta(TRACK_META)
	return int(t.get("dia", -1)) == Clock.day() and Clock.hour_f() < float(t.get("ate", 17))


static func events_on(weekday: int) -> Array:
	var out: Array = []
	for e: Dictionary in cfg().get("autodromo", {}).get("calendario", []):
		for d: Variant in e.get("dias", []):
			if int(d) == weekday:
				out.append(e)
				break
	out.sort_custom(func(a: Dictionary, b2: Dictionary) -> bool: return int(a.get("largada", 0)) < int(b2.get("largada", 0)))
	return out


static func today_event() -> String:
	var ev := events_on(Clock.weekday())
	if ev.is_empty():
		return _tx("sem_evento", "sem corrida hoje")
	var parts: Array = []
	for e: Dictionary in ev:
		parts.append("%s às %02dh" % [String(e["nome"]), int(e.get("largada", 14))])
	return "; ".join(parts)


static func calendar_text() -> String:
	const DAYS := ["Domingo", "Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado"]
	var lines: Array = [_tx("calendario", "Calendário do autódromo")]
	for k in 7:
		var wd := (Clock.weekday() + k) % 7
		var ev := events_on(wd)
		if ev.is_empty():
			continue
		for e: Dictionary in ev:
			lines.append("%s %02dh  %s" % [DAYS[wd], int(e.get("largada", 14)), String(e["nome"])])
	var td: Dictionary = cfg().get("autodromo", {}).get("dia_de_pista", {})
	if not td.is_empty():
		var h: Array = td.get("horario", [9, 17])
		lines.append("Dia de pista: terça a sexta, %02dh às %02dh" % [int(h[0]), int(h[1])])
	return "\n".join(lines)


static func park_text() -> String:
	var q: Dictionary = cfg().get("zoologico", {})
	var h: Array = q.get("horario", [9, 17])
	var lines: Array = [_tx("mapa_parque", "Mapa do parque"), "Aberto de terça a domingo, %02dh às %02dh" % [int(h[0]), int(h[1])]]
	lines.append_array(q.get("alimentacao", []))
	return "\n".join(lines)


static func trails_text() -> String:
	var q: Dictionary = cfg().get("camping", {})
	var lines: Array = [_tx("mapa_trilhas", "Trilhas")]
	lines.append_array(q.get("trilhas", []))
	if q.has("regras"):
		lines.append(String(q["regras"]))
	return "\n".join(lines)
