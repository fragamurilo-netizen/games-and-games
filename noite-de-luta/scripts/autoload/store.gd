extends Node
## Compra da Carreira Completa na Google Play (a regra do que é grátis está em FullCareer). A compra
## fica guardada no aparelho para o jogo seguir offline e é conferida com a Play a cada abertura:
## volta ao reinstalar e trava de novo se for reembolsada. Fora do app da loja, este nó não faz nada.
## O plugin só entra no pacote da loja (tools/edicao_loja_aab.sh).

signal changed
signal message(text: String)

const FULL := "carreira_completa"
const PLUGIN := "GodotGooglePlayBilling"
const CLIENT := "res://addons/GodotGooglePlayBilling/BillingClient.gd"
const SALT := "cagepulse/1"
const OFFLINE := "Sem conexão com a Google Play. Tente de novo quando estiver on-line."

## Onde a compra fica guardada (as provas usam outro arquivo).
var file := "user://loja.cfg"
var pending := false
## Preço como a Google Play mostra no país da pessoa; vazio até a loja responder.
var price := ""
var _client: Object = null
var _want := false
var _asked := false


func _ready() -> void:
	if not FullCareer.enforced():
		return
	load_local()
	if not Engine.has_singleton(PLUGIN) or not ResourceLoader.exists(CLIENT):
		return
	use((load(CLIENT) as GDScript).new())


## Liga o cliente da loja (ou o de mentira, nas provas).
func use(client: Node) -> void:
	_client = client
	add_child(client)
	client.connect(&"connected", _on_connected)
	client.connect(&"connect_error", func(_code: int, _msg: String) -> void: _fail(OFFLINE))
	client.connect(&"query_product_details_response", _on_details)
	client.connect(&"query_purchases_response", _on_owned)
	client.connect(&"on_purchase_updated", _on_purchase)
	client.call(&"start_connection")


func buy() -> void:
	if _client == null:
		message.emit("As compras só funcionam no jogo instalado pela Google Play.")
		return
	if not bool(_client.call(&"is_ready")) or price == "":
		_want = true
		message.emit("Conectando à Google Play…")
		_connect_or_ask()
		return
	var r: Dictionary = _client.call(&"purchase", FULL)
	var code := int(r.get("response_code", -1))
	if code == 7:
		_client.call(&"query_purchases", 0)
	elif code != 0:
		message.emit(error_text(code))


func restore() -> void:
	if _client == null:
		message.emit("As compras só funcionam no jogo instalado pela Google Play.")
		return
	_asked = true
	message.emit("Procurando sua compra…")
	if bool(_client.call(&"is_ready")):
		_client.call(&"query_purchases", 0)
	else:
		_client.call(&"start_connection")


func _connect_or_ask() -> void:
	if bool(_client.call(&"is_ready")):
		_client.call(&"query_product_details", PackedStringArray([FULL]), 0)
	else:
		_client.call(&"start_connection")


func _on_connected() -> void:
	_client.call(&"query_product_details", PackedStringArray([FULL]), 0)
	_client.call(&"query_purchases", 0)


func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) == 0:
		for d: Dictionary in r.get("product_details", []):
			var offers: Variant = d.get("one_time_purchase_offer_details_list")
			if String(d.get("product_id", "")) == FULL and offers is Array and not (offers as Array).is_empty():
				price = String(offers[0].get("formatted_price", ""))
	changed.emit()
	if not _want:
		return
	_want = false
	if price == "":
		message.emit(error_text(4))
	else:
		buy()


## A lista completa do que a conta comprou: sem a Carreira Completa nela, a trava volta.
func _on_owned(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != 0:
		_fail(OFFLINE)
		return
	var has := false
	pending = false
	for p: Dictionary in r.get("purchases", []):
		if _is_full(p):
			has = has or int(p.get("purchase_state", 0)) == 1
			pending = pending or int(p.get("purchase_state", 0)) == 2
			_acknowledge(p)
	if _asked:
		_asked = false
		message.emit("Carreira Completa liberada." if has else "Nenhuma compra encontrada nesta conta da Google Play.")
	_set_owned(has)


func _on_purchase(r: Dictionary) -> void:
	var code := int(r.get("response_code", -1))
	if code == 7:
		_client.call(&"query_purchases", 0)
	elif code == 1:
		pass # A pessoa fechou a janela da compra.
	elif code != 0:
		message.emit(error_text(code))
	else:
		for p: Dictionary in r.get("purchases", []):
			if not _is_full(p):
				continue
			if int(p.get("purchase_state", 0)) == 2:
				pending = true
				message.emit("Pagamento pendente. A carreira é liberada assim que o Google confirmar.")
				changed.emit()
			elif int(p.get("purchase_state", 0)) == 1:
				pending = false
				_acknowledge(p)
				message.emit("Carreira Completa liberada.")
				_set_owned(true)


## Sem esta confirmação em três dias, o Google devolve o dinheiro.
func _acknowledge(p: Dictionary) -> void:
	if int(p.get("purchase_state", 0)) == 1 and not bool(p.get("is_acknowledged", false)):
		_client.call(&"acknowledge_purchase", String(p.get("purchase_token", "")))


func _fail(text: String) -> void:
	if _want or _asked:
		message.emit(text)
	_want = false
	_asked = false


func _set_owned(on: bool) -> void:
	if FullCareer.owned != on:
		FullCareer.owned = on
		save_local()
	changed.emit()


static func _is_full(p: Dictionary) -> bool:
	return FULL in Array(p.get("product_ids", []))


static func error_text(code: int) -> String:
	match code:
		2, 12, -1, -3: return OFFLINE
		3: return "A Google Play não aceita compras neste aparelho ou nesta conta."
		4: return "A compra não está disponível no momento."
	return "Não foi possível concluir a compra (código %d)." % code


func _sig(on: bool) -> String:
	return ("%s|%s|%s" % [SALT, OS.get_unique_id(), on]).sha256_text()


func load_local() -> void:
	var cf := ConfigFile.new()
	FullCareer.owned = cf.load(file) == OK and String(cf.get_value("loja", "completa", "")) == _sig(true)


func save_local() -> void:
	var cf := ConfigFile.new()
	cf.set_value("loja", "completa", _sig(FullCareer.owned))
	cf.save(file)
