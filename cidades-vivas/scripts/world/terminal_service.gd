class_name TerminalService
extends RefCounted
## Rodoviária e aeroporto funcionando: comprar a passagem no guichê da viação (ou fazer o
## check-in no balcão da companhia aérea), passar a bagagem de mão no raio-x, esperar a hora no
## portão e embarcar. Ônibus para outra cidade do mapa leva o jogador até a praça (ou a
## rodoviária) de lá; destino fora do mapa é ida e volta: o tempo passa e ele volta ao saguão.
## Empresas, preços, horários e textos em `data/world/viagens.json`.

const CFG := "res://data/world/viagens.json"
const LATE_MIN := 30.0     ## o portão fecha meia hora depois da partida
const META := "passagem"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists(CFG):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return _cfg


static func _tx(k: String, fallback := "") -> String:
	return String(cfg().get("textos", {}).get(k, fallback))


static func mode_of(b: Building) -> String:
	var u := String((b.def.get("gerado", {}) as Dictionary).get("uso", b.def.get("uso", "")))
	return u if u in ["rodoviaria", "aeroporto"] else ""


static func prompt(player: Node, o: Dictionary, idx: WorldIndex) -> Array:
	var tags: Array = o.get("tags", [])
	if not ("guiche_passagem" in tags or "checkin" in tags or "raio_x" in tags or "portao_embarque" in tags or "painel_horarios" in tags):
		return []
	var b: Building = idx.building(int(o.get("building", -1)))
	if b == null:
		return []
	var mode := mode_of(b)
	if mode == "":
		return []
	var t := ticket(player)
	if "painel_horarios" in tags:
		return ["E  Ver o painel de partidas", func() -> void: player.game.hud.toast(board_text(player, b), "info")]
	if "guiche_passagem" in tags or "checkin" in tags:
		var rd: Dictionary = (b.def.get("comodos", {}) as Dictionary).get(String(o.get("room", "")), {})
		var empresa := String(rd.get("empresa", ""))
		if empresa == "":
			var emps: Array = cfg().get(mode, {}).get("empresas", [""])
			empresa = String(emps[absi(int(o.get("building", 0))) % emps.size()])
		var verb := "Comprar passagem" if mode == "rodoviaria" else "Check-in"
		return ["E  %s · %s" % [verb, empresa], func() -> void: open_sales(player, b, empresa)]
	if "raio_x" in tags:
		if mode != "aeroporto":
			return []
		if not t.is_empty() and bool(t.get("raio_x", false)):
			return []
		return ["E  Passar pela inspeção de segurança", func() -> void: screen(player, b)]
	# portão de embarque
	if t.is_empty() or int(t.get("predio", -1)) != b.bid:
		return [_tx("sem_passagem", "Compre a passagem antes de embarcar."), Callable()]
	if mode == "aeroporto" and not bool(t.get("raio_x", false)):
		return [_tx("sem_raio_x", "Passe pela inspeção de segurança antes."), Callable()]
	var wait := float(t["saida"]) - Clock.minutes
	var label := "E  Embarcar para %s" % String(t["destino"])
	if wait > 1.0:
		label += " · esperar até %s" % _hhmm(float(t["saida"]))
	return [label, func() -> void: board(player, b)]


# ------------------------------------------------------------------ passagem

static func ticket(player: Node) -> Dictionary:
	var t: Dictionary = player.get_meta(META, {}) if player.has_meta(META) else {}
	if not t.is_empty() and Clock.minutes > float(t.get("saida", 0.0)) + LATE_MIN:
		player.remove_meta(META)
		return {}
	return t


static func destinations(player: Node, b: Building) -> Array:
	## [{nome, preco, minutos, xz (Vector2) ou fora: true, dias}], na ordem de exibição.
	var mode := mode_of(b)
	var q: Dictionary = cfg().get(mode, {})
	var out: Array = []
	if mode == "rodoviaria":
		var here := _city_at(player, b.entrance_world)
		for c: Dictionary in map_cities(player):
			if String(c["nome"]) == here or String(c["nome"]) == "":
				continue
			var xz: Vector2 = c["xz"]
			var km := Vector2(b.entrance_world.x, b.entrance_world.z).distance_to(xz) / 1000.0 * 1.3
			var price := maxi(int(q.get("preco_min", 14)), int(round(km * float(q.get("preco_km", 0.32)))))
			out.append({"nome": String(c["nome"]), "preco": price, "minutos": km / float(q.get("kmh", 52.0)) * 60.0 + 10.0, "xz": xz})
	for f: Dictionary in q.get("fora", []):
		out.append({"nome": String(f["nome"]), "preco": int(f["preco"]), "minutos": float(f["horas"]) * 60.0, "fora": true, "dias": int(f.get("dias", 2))})
	return out


static func map_cities(player: Node) -> Array:
	## Uma chegada por cidade do mapa: a rodoviária dela quando há, senão a primeira praça.
	var costa: Object = player.game.get("costa")
	if costa == null or costa.data == null:
		return []
	var by := {}
	for pass_ in [0, 1]:
		for a: Dictionary in costa.data.meta.get("areas", []):
			var tp := String(a.get("tipo", ""))
			if tp != ("rodoviaria" if pass_ == 0 else "praca"):
				continue
			var c: Array = a["c"]
			var nm := _city_at(player, Vector3(float(c[0]), 0, float(c[1])))
			if nm == "" or by.has(nm):
				continue
			by[nm] = Vector2(float(c[0]), float(c[1]))
	var out: Array = []
	for nm: String in by:
		out.append({"nome": nm, "xz": by[nm]})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x["nome"]) < String(y["nome"]))
	return out


static func _city_at(player: Node, pos: Vector3) -> String:
	var costa: Object = player.game.get("costa")
	if costa == null or costa.data == null:
		return ""
	return String(costa.data.district_info(pos.x, pos.z).get("cidade", ""))


static func next_departure(mode: String, after_min: float) -> float:
	## Próxima partida (minuto absoluto do relógio) com a antecedência mínima do modo.
	var q: Dictionary = cfg().get(mode, {})
	var hrs: Array = q.get("partidas", [8, 12, 18])
	var t0 := after_min + float(q.get("espera_min", 25))
	var day0 := floorf(t0 / 1440.0)
	for dd in [0.0, 1.0]:
		for h: Variant in hrs:
			var m: float = (day0 + dd) * 1440.0 + float(h) * 60.0
			if m >= t0:
				return m
	return t0


static func open_sales(player: Node, b: Building, empresa: String) -> void:
	var mode := mode_of(b)
	var saida := next_departure(mode, Clock.minutes)
	var rows: Array = []
	for d: Dictionary in destinations(player, b):
		var label := "%s · R$ %d · %s" % [String(d["nome"]), int(d["preco"]), _dur(float(d["minutos"]))]
		if bool(d.get("fora", false)):
			label += " · ida e volta, %d dias" % int(d["dias"])
		rows.append([label, buy.bind(player, b, empresa, d, saida)])
	if rows.is_empty():
		player.game.hud.toast(_tx("sem_destino", "Nenhuma linha saindo daqui agora."), "info")
		return
	var sub := "%s · próxima saída às %s" % [empresa, _hhmm(saida)]
	ChoicePanel.open(player.game.hud, player, b.display_name if b.display_name != "" else "Passagens", sub, rows)


static func buy(player: Node, b: Building, empresa: String, d: Dictionary, saida: float) -> Dictionary:
	var mode := mode_of(b)
	var price := int(d["preco"])
	if bool(d.get("fora", false)):
		price *= 2
	if not BusinessService._pay(player, price, "Passagem %s · %s" % [String(d["nome"]), empresa]):
		player.game.hud.toast(_tx("sem_dinheiro", "Saldo insuficiente."), "info")
		return {}
	Clock.advance(3.0 if mode == "rodoviaria" else 8.0)
	var t := {"modo": mode, "predio": b.bid, "empresa": empresa, "destino": String(d["nome"]), "saida": saida,
		"minutos": float(d["minutos"]), "fora": bool(d.get("fora", false)), "dias": int(d.get("dias", 0)), "raio_x": false}
	if d.has("xz"):
		var xz: Vector2 = d["xz"]
		t["x"] = xz.x
		t["z"] = xz.y
	player.set_meta(META, t)
	var msg: String
	if mode == "rodoviaria":
		msg = _tx("comprar_onibus", "Passagem comprada: %s, %s, saída às %s.") % [String(d["nome"]), empresa, _hhmm(saida)]
	else:
		msg = _tx("comprar_voo", "Check-in feito: voo %s para %s, %s, às %s.") % [_flight_no(empresa, saida), String(d["nome"]), empresa, _hhmm(saida)]
	player.game.hud.toast(msg + "  −R$ %d" % price, "dinheiro")
	return t


static func _flight_no(empresa: String, saida: float) -> String:
	var pre := "".join(Array(empresa.split(" ")).filter(func(w: String) -> bool: return w.length() > 3).map(func(w: String) -> String: return w.substr(0, 1))).to_upper()
	return "%s%d" % [pre.substr(0, 2).rpad(2, "X"), 1000 + int(saida / 60.0) % 24 * 37 % 900]


# ------------------------------------------------------------------ raio-x e embarque

static func screen(player: Node, _b: Building) -> bool:
	## Bagagem de mão no raio-x. Arma de fogo, explosivo ou arma proibida: a Polícia Federal
	## apreende e registra (uma estrela de procurado). Devolve true quando passou limpo.
	Clock.advance(4.0)
	var hud: Object = player.game.hud
	var armed := false
	var ws: Array = player.get("weapons") if player.get("weapons") != null else []
	for wid: String in ws:
		var w: Object = (player.arsenal as Dictionary).get(wid)
		if w and (w.is_firearm() or w.is_throw() or String(w.def.get("legal", "civil")) != "civil"):
			armed = true
			break
	if armed:
		player.confiscate_weapons()
		var cr: Object = player.game.get("crime")
		if cr and cr.has_method("reported"):
			cr.reported(player.global_position, 1)
		hud.toast(_tx("raio_x_arma", "A Polícia Federal apreendeu a arma."), "crime")
		return false
	var t := ticket(player)
	if not t.is_empty():
		t["raio_x"] = true
		player.set_meta(META, t)
	hud.toast(_tx("raio_x_ok", "Bagagem liberada."), "info")
	return true


static func board(player: Node, b: Building) -> bool:
	var t := ticket(player)
	if t.is_empty() or int(t.get("predio", -1)) != b.bid:
		return false
	var hud: Object = player.game.hud
	var wait := float(t["saida"]) - Clock.minutes
	if wait > 0.0:
		Clock.advance(wait)
	player.remove_meta(META)
	Clock.advance(float(t["minutos"]))
	if bool(t.get("fora", false)):
		# ida e volta: os dias lá e a viagem de volta; ele desce de novo no mesmo terminal
		Clock.advance(float(t["dias"]) * 1440.0 + float(t["minutos"]))
		hud.toast(_tx("voltou", "Você passou %d dias em %s e está de volta.") % [int(t["dias"]), String(t["destino"])], "info")
		return true
	var g: Object = player.game
	if g.has_method("teleport_player"):
		g.teleport_player(Vector2(float(t["x"]), float(t["z"])))
	hud.toast(_tx("chegou", "Chegada em %s.") % String(t["destino"]) + " · " + Clock.hhmm(), "info")
	return true


static func board_text(player: Node, b: Building) -> String:
	var mode := mode_of(b)
	var lines: Array = [_tx("painel", "Próximas partidas")]
	var emps: Array = cfg().get(mode, {}).get("empresas", [""])
	var saida := next_departure(mode, Clock.minutes - float(cfg().get(mode, {}).get("espera_min", 25)))
	var k := 0
	for d: Dictionary in destinations(player, b):
		if k >= 8:
			break
		var emp := String(emps[k % emps.size()])
		var code := _flight_no(emp, saida + k * 60.0) if mode == "aeroporto" else emp
		lines.append("%s  %s  %s" % [_hhmm(saida + float(k / 2) * 60.0), String(d["nome"]), code])
		k += 1
	return "\n".join(lines)


static func _hhmm(m: float) -> String:
	var md := fposmod(m, 1440.0)
	return "%02d:%02d" % [int(md / 60.0), int(md) % 60]


static func _dur(m: float) -> String:
	if m < 60.0:
		return "%d min" % int(m)
	return "%dh%02d" % [int(m / 60.0), int(m) % 60]
