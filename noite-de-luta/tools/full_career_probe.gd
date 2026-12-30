extends SceneTree
## Compra única da edição da loja (FullCareer e Store), com uma Google Play de mentira: ano grátis,
## trava, compra, pendente, erro, restauração, reembolso, sem conexão e a versão pessoal sem cobrança.
const SHOP := preload("res://scripts/autoload/store.gd")
var failures := 0
var said: Array[String] = []


class FakePlay extends Node:
	signal connected
	signal connect_error(code: int, text: String)
	signal query_product_details_response(r: Dictionary)
	signal query_purchases_response(r: Dictionary)
	signal on_purchase_updated(r: Dictionary)
	var online := true
	var up := false
	var owned: Array = []
	var acknowledged: Array[String] = []
	var bought := 0
	func start_connection() -> void:
		up = online
		if online:
			connected.emit()
		else:
			connect_error.emit(2, "")
	func is_ready() -> bool: return up
	func query_product_details(_ids: PackedStringArray, _type: int) -> void:
		query_product_details_response.emit({"response_code":0, "product_details":[{"product_id":"carreira_completa", "one_time_purchase_offer_details_list":[{"formatted_price":"R$ 14,90"}]}]})
	func query_purchases(_type: int) -> void:
		query_purchases_response.emit({"response_code":0, "purchases":owned})
	func purchase(_id: String) -> Dictionary:
		bought += 1
		return {"response_code":0}
	func acknowledge_purchase(token: String) -> void: acknowledged.append(token)


func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("Falha em ", what)
		failures += 1


func _shop(play: FakePlay) -> Node:
	var s: Node = SHOP.new()
	s.file = "user://loja_prova.cfg"
	s.message.connect(func(t: String) -> void: said.append(t))
	root.add_child(s)
	if play != null:
		s.use(play)
	return s


func _pay(state: int) -> Dictionary:
	return {"product_ids":["carreira_completa"], "purchase_state":state, "purchase_token":"ficha", "is_acknowledged":false}


func _init() -> void:
	DirAccess.remove_absolute("user://loja_prova.cfg")
	var w := GameWorld.new()
	w.week = 500
	_check(not FullCareer.enforced() and not FullCareer.locked(w) and FullCareer.weeks_left(w) == -1, "versão pessoal não cobra")
	FullCareer.force = 1
	w.week = 0
	_check(FullCareer.weeks_left(w) == 52 and FullCareer.warning(w) == "", "ano grátis inteiro")
	w.week = 48
	_check(FullCareer.warning(w) == "Faltam 4 semanas do ano grátis.", "aviso das últimas semanas")
	w.week = 51
	_check(not FullCareer.locked(w) and FullCareer.warning(w) == "Última semana do ano grátis.", "última semana ainda joga")
	w.week = 52
	_check(FullCareer.locked(w), "trava depois de um ano")

	var play := FakePlay.new()
	var s := _shop(play)
	_check(s.price == "R$ 14,90", "preço vem da loja")
	s.buy()
	_check(play.bought == 1 and FullCareer.locked(w), "pedir a compra não libera")
	play.on_purchase_updated.emit({"response_code":1})
	_check(FullCareer.locked(w) and said.is_empty(), "desistir não libera nem reclama")
	play.on_purchase_updated.emit({"response_code":0, "purchases":[_pay(2)]})
	_check(FullCareer.locked(w) and s.pending and play.acknowledged.is_empty(), "pendente não libera")
	play.on_purchase_updated.emit({"response_code":0, "purchases":[{"product_ids":["outro"], "purchase_state":1}]})
	_check(FullCareer.locked(w), "outro produto não libera")
	play.on_purchase_updated.emit({"response_code":0, "purchases":[_pay(1)]})
	_check(not FullCareer.locked(w) and not s.pending and play.acknowledged == ["ficha"], "pagamento libera e é confirmado")

	FullCareer.owned = false
	var off := FakePlay.new()
	off.online = false
	var s2 := _shop(null)
	s2.load_local()
	_check(FullCareer.owned, "compra guardada vale sem conexão")
	s2.use(off)
	_check(FullCareer.owned, "falta de conexão não tira a compra")
	said.clear()
	s2.buy()
	_check(said.back() == SHOP.OFFLINE, "comprar sem conexão explica")
	off.query_purchases_response.emit({"response_code":2, "purchases":[]})
	_check(FullCareer.owned, "erro na consulta não tira a compra")

	play.query_purchases(0)
	_check(FullCareer.locked(w), "reembolso trava de novo")
	s2.load_local()
	_check(not FullCareer.owned, "reembolso fica guardado")
	play.owned = [_pay(1)]
	said.clear()
	s.restore()
	_check(not FullCareer.locked(w) and said.back() == "Carreira Completa liberada.", "restaurar devolve")

	FullCareer.owned = false
	FullCareer.force = -1
	DirAccess.remove_absolute("user://loja_prova.cfg")
	print("Compra única: %d falhas" % failures)
	quit(1 if failures > 0 else 0)
