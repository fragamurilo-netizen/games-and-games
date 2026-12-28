class_name CarOrders
extends RefCounted
## Compra de veículo de loja (cap. 29): à vista ou financiado, com entrega na porta de casa ou
## retirada no pátio da concessionária. O carro só existe no mundo quando chega; até lá é um
## pedido salvo na partida. As parcelas entram na fatura mensal do Banco Sol.

const UI := preload("res://scripts/ui/aurora.gd")

var game: Node
var house: Node
var market: RefCounted
var orders: Array = []      ## {modelo, cor, preco, chega, onde, financiado}
var loans: Array = []       ## {placa, nome, parcela, restam}


func setup(m: RefCounted) -> void:
	market = m
	game = m.game
	house = m.house


# ------------------------------------------------------------------ condições

## Entrada e parcela fixa (tabela Price) para um preço.
static func quote(price: int) -> Dictionary:
	var f: Dictionary = CarCatalog.cfg()["financiamento"]
	var down := ceili(price * float(f["entrada"]))
	var n := int(f["parcelas"])
	var r := float(f["juros_mes"])
	var principal := float(price - down)
	return {"entrada": down, "parcelas": n, "juros": r, "parcela": ceili(principal * r / (1.0 - pow(1.0 + r, -n)))}


## O que falta para comprar (vazio = pode).
func refusal(id: String, financed: bool) -> String:
	var price := CarCatalog.price(id)
	var need := int(quote(price)["entrada"]) if financed else price
	if Game.money < need:
		return "Faltam R$ %s." % UI.amount(need - Game.money)
	if financed and int(house.finance.contas) > 0 and house.finance.get("multada", false):
		return "Quite a fatura em atraso para financiar."
	if financed and loans.size() >= int(CarCatalog.cfg()["financiamento"]["maximo"]):
		return "Você já tem %d financiamentos em aberto." % loans.size()
	return ""


# ------------------------------------------------------------------ pedido

## `where`: "casa" ou o id da loja onde o carro será retirado.
func order(id: String, color: Color, financed: bool, where := "casa") -> String:
	if not id in CarCatalog.ids():
		return "Veículo indisponível."
	var no := refusal(id, financed)
	if not no.is_empty():
		return no
	var price := CarCatalog.price(id)
	var label := CarCatalog.full_name(id)
	var q := quote(price)
	if not house.move(-int(q["entrada"]) if financed else -price, ("Entrada  ·  " if financed else "") + label):
		return "Saldo insuficiente."
	var wait := float(CarCatalog.cfg()["entrega_minutos"]) if where == "casa" else 0.0
	orders.append({"modelo": id, "cor": color.to_html(false), "preco": price, "chega": Clock.minutes + wait, "onde": where, "financiado": financed})
	if where == "casa":
		return "Compra registrada. Entrega na porta de casa por volta das %s." % _clock_at(Clock.minutes + wait)
	update()
	return "Compra registrada. A chave está liberada no pátio da loja."


static func _clock_at(total: float) -> String:
	var m := int(fposmod(total, 1440.0))
	return "%02dh%02d" % [m / 60, m % 60]


## Entrega o que já venceu o prazo. Sem vaga livre, tenta de novo na próxima chamada.
func update() -> void:
	for o: Dictionary in orders.duplicate():
		if Clock.minutes < float(o["chega"]):
			continue
		var spot := _spot(String(o["onde"]), float(DB.vehicles[o["modelo"]].get("comp", 4.3)))
		if spot.is_empty():
			continue
		orders.erase(o)
		_deliver(o, spot)


func _deliver(o: Dictionary, spot: Dictionary) -> void:
	var v: Vehicle = game.traffic.make_vehicle(o["modelo"], Color(String(o["cor"])))
	v.set_mode(Vehicle.PARKED)
	v.global_position = spot["pos"]
	v.rotation.y = float(spot["yaw"])
	market._adopt(v, int(o["preco"]), v.health)
	var label := CarCatalog.full_name(o["modelo"])
	if o["financiado"]:
		var q := quote(int(o["preco"]))
		loans.append({"placa": v.plate, "nome": label, "parcela": int(q["parcela"]), "restam": int(q["parcelas"])})
	if game.hud:
		game.hud.set_waypoint_named(v.global_position, label)
	if game.phone:
		game.phone.notify("Carros", "%s entregue. Placa %s, chave com você. O local está no GPS e no app Achar." % [label, v.plate])


# ------------------------------------------------------------------ vaga

func _spot(where: String, length: float) -> Dictionary:
	if where != "casa":
		var lot := DealershipPlan.of(game.costa.data).lot(where) if game.costa else {}
		if not lot.is_empty():
			return _yard_spot(lot, length)
	var home: Vector3 = house.home.entrance_world if house.home else game.player.global_position
	# rua desenhada à mão tem as vagas marcadas; no resto do mapa, o meio-fio mais perto
	var best := {}
	var near := 120.0
	for s: Dictionary in game.city.parking:
		var d: float = (s["pos"] as Vector3).distance_to(home)
		if d < near and _free(s["pos"], length):
			near = d
			best = {"pos": s["pos"], "yaw": s["yaw"]}
	return best if not best.is_empty() else _curb_spot(home, length)


## Vaga de entrega da loja: a ponta do pátio junto da saída.
func _yard_spot(lot: Dictionary, length: float) -> Dictionary:
	var xf := Dealership.frame(lot)
	for q: Vector2 in Dealership.PICKUP:
		var at := xf * Vector3(q.x, 0.05, q.y)
		if _free(at, length):
			return {"pos": at, "yaw": float(lot["rot"])}
	return {}


func _curb_spot(home: Vector3, length: float) -> Dictionary:
	if not game.costa:
		return {}
	var data: WorldData = game.costa.data
	var best := {}
	var near := 160.0
	var c := Vector2i(floori(home.x / WorldData.CELL), floori(home.z / WorldData.CELL))
	for cz in range(c.y - 1, c.y + 2):
		for cx in range(c.x - 1, c.x + 2):
			for rd: Dictionary in data.roads_in_cell(cx, cz):
				if not int(rd["cls"]) in [WorldData.RUA, WorldData.AVENIDA]:
					continue
				var pts: PackedVector3Array = rd["pts"]
				for i in pts.size() - 1:
					var dir := pts[i + 1] - pts[i]
					dir.y = 0.0
					if dir.length() < 9.0 or (int(rd["flags"][i]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL | WorldData.V_JUNCTION)):
						continue
					dir = dir.normalized()
					var mid := pts[i].lerp(pts[i + 1], 0.5)
					# mão direita: o carro parado olha no sentido da faixa ao lado dele
					var at := mid + Vector3(-dir.z, 0, dir.x) * (float(rd["hw"]) - 1.05)
					var d := at.distance_to(home)
					if d < near and _free(at, length):
						near = d
						at.y = data.height(at.x, at.z)
						best = {"pos": at, "yaw": atan2(dir.x, dir.z)}
	return best


func _free(at: Vector3, length: float) -> bool:
	var r := 2.6 + length * 0.5
	for v: Vehicle in game.all_vehicles():
		if is_instance_valid(v) and v.global_position.distance_squared_to(at) < r * r:
			return false
	return true


# ------------------------------------------------------------------ parcelas

## Fechamento do mês: soma as parcelas e baixa uma de cada contrato.
func bill() -> int:
	var total := 0
	for l: Dictionary in loans:
		total += int(l["parcela"])
		l["restam"] = int(l["restam"]) - 1
	loans = loans.filter(func(l: Dictionary) -> bool: return int(l["restam"]) > 0)
	return total


func monthly() -> int:
	var total := 0
	for l: Dictionary in loans:
		total += int(l["parcela"])
	return total


## Quanto falta para quitar o contrato de uma placa hoje (valor presente das parcelas).
func payoff(plate: String) -> int:
	for l: Dictionary in loans:
		if l["placa"] == plate:
			var r := float(CarCatalog.cfg()["financiamento"]["juros_mes"])
			return ceili(int(l["parcela"]) * (1.0 - pow(1.0 + r, -int(l["restam"]))) / r)
	return 0


func settle(plate: String) -> void:
	loans = loans.filter(func(l: Dictionary) -> bool: return l["placa"] != plate)


# ------------------------------------------------------------------ partida salva

func snapshot() -> Dictionary:
	return {"pedidos": orders.duplicate(true), "financiamentos": loans.duplicate(true)}


func restore(data: Dictionary) -> void:
	orders = (data.get("pedidos", []) as Array).duplicate(true).filter(func(o: Dictionary) -> bool: return DB.vehicles.has(o["modelo"]))
	loans = (data.get("financiamentos", []) as Array).duplicate(true)
