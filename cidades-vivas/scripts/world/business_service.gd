class_name BusinessService
extends RefCounted
## O que o jogador faz no comércio de rua: comer na padaria, no bar, no restaurante e na pizzaria;
## comprar na farmácia, no açougue, na ótica e no pet shop; cortar o cabelo; consertar o carro na
## oficina e o celular molhado na assistência; apostar na lotérica; pagar a fatura na agência.
## Cada tipo lista em `data/world/comercio.json` → "vendas" o móvel que atende (pela tag) e o que
## ele vende ou faz. O primeiro item cuja condição vale é o oferecido (de manhã a padaria serve
## pão na chapa, à tarde coxinha). Fora do horário do programa a loja não atende.

const CFG := "res://data/world/comercio.json"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty() and FileAccess.file_exists(CFG):
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return _cfg


## Tipo do comércio do cômodo do objeto ("padaria", "oficina_mecanica"...), ou "".
static func shop_of(b: Building, o: Dictionary) -> String:
	if b == null:
		return ""
	var rd: Dictionary = (b.def.get("comodos", {}) as Dictionary).get(String(o.get("room", "")), {})
	if rd.has("loja"):
		return String(rd["loja"])
	var tags: Array = b.def.get("tags", [])
	if tags.size() >= 2 and String(tags[0]) == "comercio":
		return String(tags[1])
	return ""


static func shop_name(b: Building) -> String:
	var fac: Dictionary = b.def.get("fachada", {})
	if String(fac.get("letreiro", "")) != "":
		return String(fac["letreiro"])
	return b.display_name


## O que o balcão, caixa ou equipamento oferece agora: a linha de "vendas" que vale, ou {}.
static func offer(player: Node, shop: String, o: Dictionary) -> Dictionary:
	var tags: Array = o.get("tags", [])
	var bag: Array = player.bag if "bag" in player else []
	for r: Dictionary in cfg().get("vendas", {}).get(shop, []):
		if not String(r.get("objeto", "")) in tags:
			continue
		if r.has("ate") and Clock.hour_f() >= float(r["ate"]):
			continue
		if r.has("desde") and Clock.hour_f() < float(r["desde"]):
			continue
		if r.get("ferido", false) and float(player.health) >= 90.0:
			continue
		if r.has("tem") and not String(r["tem"]) in bag:
			continue
		return r
	return {}


static func prompt(player: Node, o: Dictionary, idx: WorldIndex) -> Array:
	var b: Building = idx.building(int(o.get("building", -1)))
	var shop := shop_of(b, o)
	if shop == "":
		return []
	var r := offer(player, shop, o)
	if r.is_empty():
		return []
	if not b.is_open_at(Clock.hour_f(), Clock.weekday()):
		var h: Array = b.hours if b.hours.size() >= 2 else [8, 18]
		return [String(cfg().get("textos", {}).get("fechado", "Fechado agora")) % int(h[0]), Callable()]
	var label := _label(player, b, r)
	if label == "":
		return []
	return ["E  " + label, func() -> void: use(player, b, r)]


static func _label(player: Node, b: Building, r: Dictionary) -> String:
	if r.has("item"):
		var it: Dictionary = DB.items.get(String(r["item"]), {})
		if it.is_empty():
			return ""
		var verb := "Pedir" if r.get("na_hora", false) else "Comprar"
		return "%s %s · R$ %d" % [verb, String(it["nome"]).to_lower(), int(it["preco"])]
	match String(r.get("servico", "")):
		"consertar_carro":
			var v := _car_near(player, b)
			if v == null:
				return String(cfg().get("textos", {}).get("sem_carro", "Traga o carro"))
			return "Consertar o carro · R$ %d" % _insured_price(player, _repair_price(v, r))
		"banco":
			var h: Object = player.game.get("household") if player.game else null
			if h == null:
				return ""
			if int(h.finance.contas) > 0:
				return "Pagar a fatura · R$ %d" % int(h.finance.contas)
			if int(h.finance.reserva) >= 100:
				return "Resgatar a reserva"
			return "Aplicar R$ %d na reserva" % int(h.cfg.banco.aplicacao)
		"aposta":
			return "Fazer uma aposta · R$ %d" % int(r.get("preco", 6))
		"olhar_vitrine":
			return "Falar com o vendedor"
	var name := String(r.get("rotulo", String(r["servico"]).replace("_", " ").capitalize()))
	return "%s · R$ %d" % [name, int(r.get("preco", 0))] if int(r.get("preco", 0)) > 0 else name


static func use(player: Node, b: Building, r: Dictionary) -> void:
	var tx: Dictionary = cfg().get("textos", {})
	var hud: Object = player.game.hud
	if r.has("item"):
		var iid := String(r["item"])
		var it: Dictionary = DB.items.get(iid, {})
		var price := int(it.get("preco", 0))
		if not _pay(player, price, "%s · %s" % [it.get("nome", iid), shop_name(b)]):
			hud.toast(String(tx.get("sem_dinheiro", "Saldo insuficiente.")), "info")
			return
		var daily: Object = player.game.get("daily")
		if String(r.get("servico", "")) == "curar":
			player.health = minf(100.0, float(player.health) + float(r.get("cura", 20)))
			hud.toast("%s: curativo feito no balcão  −R$ %d" % [it.get("nome", iid), price], "dinheiro")
			return
		if r.get("na_hora", false) and daily and daily.cfg.get("alimentos", {}).has(iid):
			daily.metabolism.eat(iid)
			Clock.advance(12.0)
			hud.toast("%s  −R$ %d" % [it.get("nome", iid), price], "dinheiro")
		else:
			player.bag.append(iid)
			hud.toast("Comprou %s  −R$ %d" % [String(it.get("nome", iid)).to_lower(), price], "dinheiro")
		return
	var sv := String(r.get("servico", ""))
	match sv:
		"consertar_carro":
			var v := _car_near(player, b)
			if v == null:
				hud.toast(String(tx.get("sem_carro", "Traga o carro")), "info")
				return
			if v.health >= 99.0:
				hud.toast(String(tx.get("carro_bom", "Nada para consertar")), "info")
				return
			var price := _insured_price(player, _repair_price(v, r))
			if not _pay(player, price, "Conserto · " + shop_name(b)):
				hud.toast(String(tx.get("sem_dinheiro", "Saldo insuficiente.")), "info")
				return
			var c: Dictionary = cfg().get("conserto", {})
			Clock.advance((100.0 - v.health) * float(c.get("min_por_ponto", 1.2)))
			v.health = 100.0
			if v.damage:
				for k in v.damage.region:
					v.damage.region[k] = 0.0
			hud.toast("Carro consertado: motor, suspensão e freios revisados. A lataria amassada fica para o funileiro.  −R$ %d" % price, "dinheiro")
		"banco":
			var h: Object = player.game.get("household")
			if h == null:
				return
			var op := "pagar" if int(h.finance.contas) > 0 else ("resgatar" if int(h.finance.reserva) >= 100 else "aplicar")
			Clock.advance(10.0)
			hud.toast(String(h.transaction(op)), "info")
		"aposta":
			var price := int(r.get("preco", 6))
			if not _pay(player, price, "Aposta · " + shop_name(b)):
				hud.toast(String(tx.get("sem_dinheiro", "Saldo insuficiente.")), "info")
				return
			var lot: Dictionary = cfg().get("loteria", {})
			var roll := randf()
			var prize := 0
			if roll < float(lot.get("chance_grande", 0.0)):
				var pg: Array = lot.get("premio_grande", [8000, 40000])
				prize = randi_range(int(pg[0]), int(pg[1]))
			elif roll < float(lot.get("chance_pequena", 0.0)):
				var pp: Array = lot.get("premio_pequeno", [20, 120])
				prize = randi_range(int(pp[0]), int(pp[1]))
			Clock.advance(float(r.get("min", 2)))
			if prize > 0:
				_pay(player, -prize, "Prêmio de loteria")
				hud.toast(String(tx.get("aposta_ganhou", "Premiado: R$ %d")) % prize, "dinheiro")
			else:
				hud.toast(String(tx.get("aposta_perdeu", "Sem acerto.")), "info")
		"consertar_celular":
			if not "celular_molhado" in player.bag:
				return
			if not _pay(player, int(r.get("preco", 0)), "Conserto de celular · " + shop_name(b)):
				hud.toast(String(tx.get("sem_dinheiro", "Saldo insuficiente.")), "info")
				return
			player.bag.erase("celular_molhado")
			player.bag.append("celular")
			Clock.advance(float(r.get("min", 30)))
			hud.toast(String(tx.get(sv, "Pronto.")), "info")
		_:
			var price := int(r.get("preco", 0))
			if price > 0 and not _pay(player, price, "%s · %s" % [String(r.get("rotulo", sv)), shop_name(b)]):
				hud.toast(String(tx.get("sem_dinheiro", "Saldo insuficiente.")), "info")
				return
			Clock.advance(float(r.get("min", 5)))
			var msg := String(tx.get(sv, "Pronto."))
			hud.toast(msg + ("  −R$ %d" % price if price > 0 else ""), "info")


static func _pay(player: Node, price: int, label: String) -> bool:
	## Cobra pelo extrato da casa quando ele existe (aparece no app do banco); senão, direto.
	var h: Object = player.game.get("household") if player.game else null
	if h and h.has_method("move"):
		return h.move(-price, label)
	if price > 0 and Game.money < price:
		return false
	Game.add_money(-price)
	return true


static func _car_near(player: Node, b: Building) -> Vehicle:
	## O carro que o jogador trouxe até a porta (o mais avariado parado ali, fora do trânsito).
	var c: Dictionary = cfg().get("conserto", {})
	var raio := float(c.get("raio", 18.0))
	if player.get("vehicle") and player.vehicle is Vehicle:
		return player.vehicle
	var best: Vehicle = null
	var worst := 101.0
	if not player.game.has_method("all_vehicles"):
		return null
	for v: Vehicle in player.game.all_vehicles():
		if not is_instance_valid(v) or v.mode == Vehicle.AI:
			continue
		if v.global_position.distance_to(b.entrance_world) > raio and v.global_position.distance_to(player.global_position) > raio:
			continue
		if v.health < worst:
			worst = v.health
			best = v
	return best


static func _repair_price(v: Vehicle, r: Dictionary) -> int:
	var c: Dictionary = cfg().get("conserto", {})
	var pts := 100.0 - v.health
	return maxi(int(c.get("minimo", 120) * float(r.get("fator", 1.0))), int(pts * float(c.get("por_ponto", 9)) * float(r.get("fator", 1.0))))


static func _insured_price(player: Node, price: int) -> int:
	## Com o seguro da corretora em dia, o conserto sai pela franquia.
	if OfficeService.insured_until(player) < Clock.day():
		return price
	return mini(price, int(OfficeService.cfg().get("seguro", {}).get("franquia", 300)))
