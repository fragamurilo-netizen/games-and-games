class_name OfficeService
extends RefCounted
## O que o jogador faz num prédio de escritórios: escolher o andar no elevador, ler o quadro de
## empresas, falar com a portaria e ser atendido na recepção da empresa do andar (seguro do
## carro, consulta médica, imposto de renda, licenciamento, vagas de emprego...). Setores,
## horários, preços e textos em `data/world/escritorios.json`.

const CFG := "res://data/world/escritorios.json"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists(CFG):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return _cfg


static func _tx(k: String, fallback := "") -> String:
	return String(cfg().get("textos", {}).get(k, fallback))


static func prompt(player: Node, o: Dictionary, idx: WorldIndex) -> Array:
	var tags: Array = o.get("tags", [])
	var b: Building = idx.building(int(o.get("building", -1)))
	if b == null:
		return []
	if "elevador" in tags:
		var cur := int(o.get("floor", 0))
		return ["E  Elevador · %s" % _floor_label(cur), func() -> void: open_elevator(player, b, cur)]
	if "diretorio_predio" in tags:
		return ["E  Ler o quadro de empresas", func() -> void: player.game.hud.toast(directory(b), "info")]
	if "portaria" in tags:
		return ["E  Falar com o porteiro", func() -> void: _porter(player, b)]
	if not ("recepcao_empresa" in tags or "atendimento_empresa" in tags):
		return []
	var rd: Dictionary = (b.def.get("comodos", {}) as Dictionary).get(String(o.get("room", "")), {})
	var setor := String(rd.get("setor", ""))
	if setor == "":
		return []
	var q: Dictionary = cfg().get("setores", {}).get(setor, {})
	var h: Array = q.get("horario", [8, 18])
	var days: Array = q.get("dias", [1, 2, 3, 4, 5])
	var wd := Clock.weekday()
	if not (float(wd) in days or wd in days) or not Clock.in_window(Clock.hour_f(), float(h[0]), float(h[1])):
		return [_tx("fechado", "Fechado agora · abre às %02dh") % int(h[0]), Callable()]
	var r := _offer(setor, tags)
	if r.is_empty():
		return []
	var empresa := String(rd.get("empresa", ""))
	return ["E  %s · %s" % [_label(player, r), empresa], func() -> void: use(player, b, empresa, r)]


static func _offer(setor: String, tags: Array) -> Dictionary:
	for r: Dictionary in cfg().get("servicos", {}).get(setor, []):
		if String(r.get("objeto", "")) in tags:
			return r
	return {}


static func _label(player: Node, r: Dictionary) -> String:
	var sv := String(r.get("servico", ""))
	if sv == "seguro_carro":
		var until := insured_until(player)
		if until >= Clock.day():
			return "Seguro do carro em dia"
	var price := int(r.get("preco", 0))
	return "%s · R$ %d" % [String(r["rotulo"]), price] if price > 0 else String(r["rotulo"])


static func use(player: Node, b: Building, empresa: String, r: Dictionary) -> void:
	var hud: Object = player.game.hud
	var sv := String(r.get("servico", ""))
	if sv == "seguro_carro" and insured_until(player) >= Clock.day():
		hud.toast(_tx("seguro_ativo", "O seguro vale até o dia %s.") % _day_label(insured_until(player)), "info")
		return
	var price := int(r.get("preco", 0))
	if price > 0 and not BusinessService._pay(player, price, "%s · %s" % [String(r["rotulo"]), empresa]):
		hud.toast(_tx("sem_dinheiro", "Saldo insuficiente."), "info")
		return
	Clock.advance(float(r.get("min", 10)))
	var msg := _tx(sv, "Pronto.")
	match sv:
		"seguro_carro":
			var s: Dictionary = cfg().get("seguro", {})
			var h: Object = player.game.get("household")
			if h:
				h.finance["seguro_ate"] = Clock.day() + int(s.get("dias", 30))
			msg = msg % int(s.get("franquia", 300))
		"consulta_medica":
			player.health = maxf(float(player.health), 100.0)
		"vagas":
			var ph: Object = player.game.get("phone")
			if ph and ph.has_method("_open"):
				ph.show_phone()
				ph._open("carreira")
	hud.toast(msg + ("  −R$ %d" % price if price > 0 else ""), "dinheiro" if price > 0 else "info")


static func insured_until(player: Node) -> int:
	var h: Object = player.game.get("household") if player.game else null
	if h == null:
		return -1
	return int(h.finance.get("seguro_ate", -1))


static func _day_label(day: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_datetime_dict(Clock.date())) + (day - Clock.day()) * 86400)
	return "%02d/%02d" % [int(d["day"]), int(d["month"])]


# ------------------------------------------------------------------ prédio

static func companies(b: Building) -> Array:
	## [[andar, nome, setor], ...] a partir dos cômodos do def (o mesmo que o quadro mostra).
	var seen := {}
	var out: Array = []
	for ch: String in b.def.get("comodos", {}):
		var rd: Dictionary = b.def["comodos"][ch]
		if not rd.has("empresa"):
			continue
		var fi := _floor_of_unit(String(rd.get("unidade", "")))
		var key := "%d|%s" % [fi, rd["empresa"]]
		if seen.has(key):
			continue
		seen[key] = true
		out.append([fi, String(rd["empresa"]), String(rd.get("setor", ""))])
	out.sort_custom(func(a: Array, c: Array) -> bool: return int(a[0]) < int(c[0]))
	return out


static func _floor_of_unit(unit: String) -> int:
	## As salas da empresa do andar N ficam na unidade "escritorio_N".
	return int(unit.trim_prefix("escritorio_")) if unit.begins_with("escritorio_") else 0


static func directory(b: Building) -> String:
	var lines: Array = []
	var last := ""
	for c: Array in companies(b):
		var nm := String(c[1])
		if nm == last:
			continue
		last = nm
		lines.append("%s  %s" % [_floor_label(int(c[0])), nm])
	if lines.is_empty():
		return b.display_name
	return "%s\n%s" % [b.display_name, "\n".join(lines.slice(0, 14))]


static func _porter(player: Node, b: Building) -> void:
	Clock.advance(1.0)
	player.game.hud.toast(_tx("portaria", "Liberado.") + "\n" + directory(b), "info")


static func _floor_label(fi: int) -> String:
	return "Térreo" if fi == 0 else "%dº andar" % fi


static func open_elevator(player: Node, b: Building, cur: int) -> void:
	var nfl: int = (b.def.get("andares", []) as Array).size()
	var names := {}
	for c: Array in companies(b):
		if not names.has(int(c[0])):
			names[int(c[0])] = String(c[1])
	var rows: Array = []
	for fi in nfl:
		var label := _floor_label(fi)
		if fi == 0:
			label += " · Portaria"
		elif names.has(fi):
			label += " · " + String(names[fi])
		var cb := Callable() if fi == cur else ride.bind(player, b, cur, fi)
		rows.append([label + ("  (você está aqui)" if fi == cur else ""), cb])
	ChoicePanel.open(player.game.hud, player, _tx("elevador", "Elevador"), b.display_name, rows)


static func ride(player: Node, b: Building, from_fi: int, to_fi: int) -> void:
	## A cabine leva até o mesmo ponto do hall no outro andar (o núcleo se repete em todo andar).
	if not is_instance_valid(player) or not is_instance_valid(b):
		return
	var e: Dictionary = cfg().get("elevador", {})
	var dy := float(to_fi - from_fi) * Plan.FLOOR_H
	player.global_position += Vector3(0.0, dy, 0.0)
	if "velocity" in player:
		player.velocity = Vector3.ZERO
	Clock.advance(absf(float(to_fi - from_fi)) * float(e.get("segundos_por_andar", 2.0)) / 60.0)
	player.game.hud.toast(_floor_label(to_fi), "info")
