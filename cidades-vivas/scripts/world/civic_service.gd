class_name CivicService
extends RefCounted
## O que o jogador faz nos prédios de serviço: ser atendido no hospital, UPA ou posto; alugar
## quarto de hotel ou pousada (a chave abre só aquele quarto até o meio-dia da saída); comprar
## no caixa ou no autoatendimento do mercado; registrar ocorrência ou se entregar na delegacia.
## Valores e textos vêm de data/world/servicos_uso.json.

const CFG := "res://data/world/servicos_uso.json"

static var _cfg: Dictionary = {}
## quartos alugados: id do prédio (def["id"]) -> {unit, ate (minutos do relógio)}
static var rentals: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists(CFG):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return _cfg


static func on_built(b: Building) -> void:
	## Quartos de hotel e pousada nascem trancados: só entra quem alugou (ou a camareira).
	if b == null or not (b.def.get("tags", []) as Array).has("hotel"):
		return
	for d: Door in b.doors:
		if d.unit.begins_with("quarto_"):
			d.lockable = true
			d.set_locked(true)


static func has_key(b: Building, unit: String) -> bool:
	if b == null:
		return false
	var r: Dictionary = rentals.get(String(b.def.get("id", "")), {})
	if r.is_empty():
		return false
	if Clock.minutes > float(r["ate"]):
		rentals.erase(String(b.def.get("id", "")))
		return false
	return unit == String(r["unit"]) or unit == "publico" or unit == "comum"


static func prompt(player: Node, o: Dictionary, idx: WorldIndex) -> Array:
	## [texto, ação] para o objeto, ou [] se ele não é de serviço.
	var tags: Array = o.get("tags", [])
	var b: Building = idx.building(int(o.get("building", -1)))
	if b == null:
		return []
	var def := b.def
	if "atendimento_saude" in tags:
		if float(player.health) < 99.0:
			var price := _price_saude(def)
			var txt := "E  Pedir atendimento" + ("" if price == 0 else " · R$ %d" % price)
			return [txt, func() -> void: _treat(player, def, price)]
		return ["E  Falar com a recepção", func() -> void: player.game.hud.toast(String(cfg().get("saude", {}).get("sem_queixa", "Sem queixa, sem ficha.")), "info")]
	if "recepcao_hotel" in tags:
		var rid := String(def.get("id", ""))
		if rentals.has(rid) and Clock.minutes <= float(rentals[rid]["ate"]):
			return ["Quarto %s alugado até o meio-dia" % _room_label(String(rentals[rid]["unit"])), Callable()]
		var diaria := int(def.get("diaria", 150))
		return ["E  Alugar um quarto · R$ %d a diária" % diaria, func() -> void: _rent(player, b, diaria)]
	if "mercado" in tags and ("caixa" in tags):
		if not _open(def):
			return ["Fechado agora", Callable()]
		var self_service := "autoatendimento" in tags
		if not self_service and not player._worker_at(o):
			return []
		# atacarejo vende no fardo; no autoatendimento passa só a compra pequena
		var iid := "compras_mercado"
		if (def.get("tags", []) as Array).has("atacarejo"):
			iid = "fardo_atacado"
		elif self_service:
			iid = "compras_rapidas"
		var it: Dictionary = DB.items.get(iid, {})
		if it.is_empty():
			return []
		return ["E  Pagar %s · R$ %d" % [String(it["nome"]).to_lower(), int(it["preco"])], func() -> void: _pay(player, it)]
	if "atendimento_policia" in tags:
		if player.game.crime and int(player.game.crime.wanted) > 0:
			return ["E  Entregar-se", func() -> void: player.game.on_player_down("preso")]
		return ["E  Registrar ocorrência", func() -> void: _report(player)]
	return []


static func _open(def: Dictionary) -> bool:
	var h: Array = def.get("horario", [])
	if h.size() < 2:
		return true
	var hf := Clock.hour_f()
	var a := float(h[0])
	var z := float(h[1])
	return hf >= a and hf < z if a < z else (hf >= a or hf < z)


static func _price_saude(def: Dictionary) -> int:
	var c: Dictionary = cfg().get("saude", {})
	var rede := String(def.get("gerado", {}).get("rede", "publica"))
	if rede == "publica":
		return 0
	return int(c.get("consulta_particular", 350))


static func _treat(player: Node, def: Dictionary, price: int) -> void:
	var c: Dictionary = cfg().get("saude", {})
	if price > 0 and Game.money < price:
		player.game.hud.toast(String(c.get("sem_dinheiro", "Sem dinheiro para a consulta particular.")), "info")
		return
	var hurt := 100.0 - float(player.health)
	var rede := String(def.get("gerado", {}).get("rede", "publica"))
	# espera: no SUS depende da gravidade (quem chega mal passa na frente), no particular é curta
	var wait := float(c.get("espera_sus_min", 40)) + (1.0 - hurt / 100.0) * float(c.get("espera_sus_extra", 140))
	if rede != "publica":
		wait = float(c.get("espera_particular", 25))
	if price > 0:
		Game.add_money(-price)
	Clock.advance(wait)
	player.health = 100.0
	var nome := String(def.get("nome", "a unidade"))
	var msg := "Atendido em %s depois de %d min de espera" % [nome, int(wait)]
	if price > 0:
		msg += "  −R$ %d" % price
	player.game.hud.toast(msg, "info")


static func _room_label(unit: String) -> String:
	return unit.trim_prefix("quarto_")


static func _rent(player: Node, b: Building, diaria: int) -> void:
	if Game.money < diaria:
		player.game.hud.toast("Dinheiro insuficiente para a diária", "info")
		return
	var rooms: Array = []
	for u in b.def.get("comodos", {}).values():
		var un := String((u as Dictionary).get("unidade", ""))
		if un.begins_with("quarto_") and not un in rooms:
			rooms.append(un)
	if rooms.is_empty():
		return
	rooms.sort()
	var pick := String(rooms[(int(Clock.minutes) / 60 + b.bid) % rooms.size()])
	Game.add_money(-diaria)
	# a diária vence ao meio-dia seguinte
	var ate := (floorf(Clock.minutes / 1440.0) + 1.0) * 1440.0 + 12.0 * 60.0
	rentals[String(b.def.get("id", ""))] = {"unit": pick, "ate": ate}
	player.game.hud.toast("Quarto %s · chave na mão, saída ao meio-dia  −R$ %d" % [_room_label(pick), diaria], "dinheiro")


static func _pay(player: Node, it: Dictionary) -> void:
	var price := int(it.get("preco", 10))
	if Game.money < price:
		player.game.hud.toast("Dinheiro insuficiente", "info")
		return
	Game.add_money(-price)
	player.bag.append(String(it.get("id", "")))
	player.game.hud.toast("Comprou %s  −R$ %d" % [String(it.get("nome", "?")).to_lower(), price], "dinheiro")


static func _report(player: Node) -> void:
	var lines: Array = cfg().get("policia", {}).get("ocorrencia", ["Ocorrência registrada."])
	Clock.advance(float(cfg().get("policia", {}).get("espera_min", 45)))
	player.game.hud.toast(String(lines[int(Clock.minutes) % lines.size()]), "info")


# ------------------------------------------------------------------ para onde vai quem apagou

static func nearest(data: WorldData, plan: CivicPlan, p: Vector3, usos: Array) -> Dictionary:
	## O prédio de serviço mais perto (de um dos usos), com a porta da frente na calçada.
	var best := {}
	var bd := INF
	for id in plan.by_id:
		var e: Dictionary = plan.by_id[id]
		if not String(e["uso"]) in usos:
			continue
		var b := data.building(int(id))
		var d := Vector2(float(b["x"]) - p.x, float(b["z"]) - p.z).length_squared()
		if d < bd:
			bd = d
			best = {"id": int(id), "nome": e["nome"], "rede": e["rede"], "uso": e["uso"], "porta": _door(data, b)}
	return best


static func _door(data: WorldData, b: Dictionary) -> Vector3:
	var fwd := Basis(Vector3.UP, float(b["rot"])) * Vector3(0, 0, float(b["d"]) * 0.5 + 1.2)
	var x := float(b["x"]) + fwd.x
	var z := float(b["z"]) + fwd.z
	return Vector3(x, data.height(x, z), z)
