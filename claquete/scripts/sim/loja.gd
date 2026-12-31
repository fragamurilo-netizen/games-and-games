class_name Loja
extends Node
## Compras na Google Play, só na edição da loja (Android). O jogo baixa de graça e abre os dois primeiros anos de cada
## carreira. A carreira completa é uma compra única. Os extras entram na partida aberta e podem ser comprados de novo.
## No PC, e em qualquer edição sem a etiqueta "loja", este nó não existe e nada é limitado.
## A etiqueta "loja_teste" liga uma loja de mentira, para experimentar o jogo antes de ele estar na Play: nada é cobrado.

signal mudou
signal recado(txt: String)

const LIVRES := 104                  ## semanas grátis em cada carreira
const COMPLETA := "carreira_completa"
## [produto, nome, para que serve, preço proposto em dólar e em real, ícone, valor]. Aporte: parte do caixa de um estúdio independente do ano.
const EXTRAS := [
	["aporte_1", "Aporte de um amigo", "Um dinheiro para virar o mês.", "US$ 0,99", "R$ 4,90", "dinheiro", 0.5],
	["aporte_2", "Sócio investidor", "Dá para começar um filme pequeno.", "US$ 2,99", "R$ 14,90", "pessoas", 1.5],
	["aporte_3", "Fundo de cinema", "Dá para bancar um filme de verdade.", "US$ 6,99", "R$ 34,90", "rolo", 4.0],
	["carta_prestigio", "Carta de recomendação", "Dez pontos de prestígio, assinados por quem já fez história.", "US$ 1,99", "R$ 9,90", "nota", 10.0]]
const PLUGIN := "GodotGooglePlayBilling"
const CLIENTE := "res://addons/GodotGooglePlayBilling/BillingClient.gd"
const SEM_REDE := "Sem conexão com a Google Play. Tente de novo quando estiver on-line."

static var eu: Loja
var jogo
var arquivo := "user://loja.cfg"
var completa := false
var a_receber := []        ## extras pagos que esperam uma partida aberta
var vistos := []           ## recibos já entregues, para nunca entregar duas vezes
var precos := {}
var pendente := false
var ensaio := false
var _c: Object = null
var _quer := ""
var _procura := false


static func vale(args := {}) -> bool: return OS.has_feature("loja") or args.has("loja")


static func liga(j, args := {}) -> void:
	if not vale(args): return
	eu = Loja.new()
	eu.name = "Loja"
	eu.jogo = j
	eu.ensaio = OS.has_feature("loja_teste") or args.has("loja")
	if args.has("loja"): eu.arquivo = "user://loja_ensaio.cfg"
	j.get_tree().root.add_child.call_deferred(eu)


## A parte grátis desta partida acabou?
static func travou(m: Mundo) -> bool: return eu != null and not eu.completa and m.semana >= LIVRES and not _avaliacao(m) and not (Campanha.e_lata(m) and Campanha.ativa(m))   # a lata da campanha tem o prazo dela


## Quem avalia o jogo no Google não pode comprar: um estúdio com o nome combinado na Play Console (aqui só o resumo dele) não trava.
const AVALIACAO := "d68056d313d342a6c6bb72a0d8721c7d8f268f7ed79a7b3e9125093a90ec03b0"
static func _avaliacao(m: Mundo) -> bool: return String(m.estudio.nome).strip_edges().to_lower().sha256_text() == AVALIACAO


static func faltam(m: Mundo) -> int: return maxi(0, LIVRES - m.semana)


func _ready() -> void:
	le()
	if ensaio or not Engine.has_singleton(PLUGIN) or not ResourceLoader.exists(CLIENTE): return
	usa((load(CLIENTE) as GDScript).new())


## Liga o cliente da Play (ou o de mentira, nos testes).
func usa(cliente: Node) -> void:
	_c = cliente
	add_child(cliente)
	cliente.connect("connected", _ligou)
	cliente.connect("connect_error", func(_cod, _msg): _falhou(SEM_REDE))
	cliente.connect("query_product_details_response", _chegou_preco)
	cliente.connect("query_purchases_response", _chegou_lista)
	cliente.connect("on_purchase_updated", _comprou)
	cliente.call("start_connection")


func produtos() -> PackedStringArray: return PackedStringArray([COMPLETA] + EXTRAS.map(func(x): return x[0]))


static func extra(id: String) -> Array:
	for x in EXTRAS: if x[0] == id: return x
	return []


## O preço que a Google Play mostra no país da pessoa. Sem resposta dela, só a loja de mentira mostra o preço proposto.
func preco(id: String) -> String:
	if precos.has(id): return precos[id]
	if not ensaio: return ""
	if id == COMPLETA: return "R$ 14,90" if Fala.atual == "pt" else "US$ 4,99"
	return str(extra(id)[4 if Fala.atual == "pt" else 3])


func compra(id: String) -> void:
	if ensaio:
		_entrega(id, "ensaio-%d-%d" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()])
		return
	if _c == null:
		recado.emit("As compras só funcionam no jogo instalado pela Google Play.")
		return
	if not _c.call("is_ready") or not precos.has(id):
		_quer = id
		recado.emit("Conectando à Google Play…")
		if _c.call("is_ready"): _c.call("query_product_details", produtos(), 0)
		else: _c.call("start_connection")
		return
	var cod := int((_c.call("purchase", id) as Dictionary).get("response_code", -1))
	if cod == 7: _c.call("query_purchases", 0)
	elif cod != 0: recado.emit(erro(cod))


func restaura() -> void:
	if ensaio:
		recado.emit("Carreira completa liberada." if completa else "Nenhuma compra encontrada nesta conta da Google Play.")
		return
	if _c == null:
		recado.emit("As compras só funcionam no jogo instalado pela Google Play.")
		return
	_procura = true
	recado.emit("Procurando sua compra…")
	if _c.call("is_ready"): _c.call("query_purchases", 0)
	else: _c.call("start_connection")


func _ligou() -> void:
	_c.call("query_product_details", produtos(), 0)
	_c.call("query_purchases", 0)


func _chegou_preco(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) == 0:
		for d in r.get("product_details", []):
			var of: Variant = d.get("one_time_purchase_offer_details_list")
			if of is Array and not of.is_empty(): precos[str(d.get("product_id", ""))] = str(of[0].get("formatted_price", ""))
	mudou.emit()
	if _quer == "": return
	var id := _quer
	_quer = ""
	if precos.has(id): compra(id)
	else: recado.emit(erro(4))


## Tudo o que a conta tem: sem a carreira completa na lista (reembolso, outra conta), ela volta a fechar.
func _chegou_lista(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != 0:
		_falhou(SEM_REDE)
		return
	var tem := false
	pendente = false
	for p in r.get("purchases", []):
		if _recebe(p) and COMPLETA in Array(p.get("product_ids", [])): tem = true
	if _procura:
		_procura = false
		recado.emit("Carreira completa liberada." if tem else "Nenhuma compra encontrada nesta conta da Google Play.")
	completa = tem
	grava()
	mudou.emit()


func _comprou(r: Dictionary) -> void:
	var cod := int(r.get("response_code", -1))
	if cod == 7: _c.call("query_purchases", 0)
	elif cod == 1: pass   # a pessoa fechou a janela da compra
	elif cod != 0: recado.emit(erro(cod))
	else: for p in r.get("purchases", []): _recebe(p)


## Um recibo da Play. Verdadeiro se está pago.
func _recebe(p: Dictionary) -> bool:
	var estado := int(p.get("purchase_state", 0))
	if estado == 2:
		pendente = true
		recado.emit("Pagamento pendente. A compra entra assim que o Google confirmar.")
		mudou.emit()
	if estado != 1: return false
	var ficha := str(p.get("purchase_token", ""))
	for id in p.get("product_ids", []):
		if id == COMPLETA:
			if not completa: _entrega(id, ficha)
			if not bool(p.get("is_acknowledged", false)): _c.call("acknowledge_purchase", ficha)   # sem isto o Google devolve o dinheiro
		elif extra(id):
			for i in maxi(1, int(p.get("quantity", 1))): _entrega(id, ficha + ("" if i == 0 else "#%d" % i))
			_c.call("consume_purchase", ficha)
	return true


func _entrega(id: String, ficha: String) -> void:
	if ficha in vistos: return
	vistos.append(ficha)
	if vistos.size() > 200: vistos = vistos.slice(-200)
	if id == COMPLETA:
		completa = true
		pendente = false
		recado.emit("Carreira completa liberada. Obrigado por apoiar o jogo.")
	else: a_receber.append(id)
	grava()
	distribui()
	mudou.emit()


## Passa os extras pagos para a partida aberta. Sem partida, eles esperam guardados no aparelho.
func distribui() -> void:
	var m: Mundo = jogo.m if is_instance_valid(jogo) else null
	if a_receber.is_empty(): return
	if m == null or m.fim != "":
		recado.emit("Guardado. Entra assim que você abrir uma carreira.")
		return
	var txt := ""
	for id in a_receber: txt = aplica(m, id)
	if m.salvar() != OK:
		recado.emit("Falha ao salvar. Confira o espaço livre.")
		return
	a_receber = []
	grava()
	recado.emit(txt)
	jogo.atualizar()


static func valor(m: Mundo, id: String) -> float:
	return float(Banco.mercado.inicios.independente.caixa) * Diretoria.escala(m) * float(extra(id)[6])


static func aplica(m: Mundo, id: String) -> String:
	if id == "carta_prestigio":
		var antes := float(m.estudio.prestigio)
		m.estudio.prestigio = minf(100.0, antes + 10.0)
		return "A carta chegou: prestígio de %d para %d." % [roundi(antes), roundi(float(m.estudio.prestigio))]
	var v := valor(m, id)
	m.receber(v)
	return "%s em caixa." % m.dinheiro(v)


func _falhou(txt: String) -> void:
	if _quer != "" or _procura: recado.emit(txt)
	_quer = ""
	_procura = false


static func erro(cod: int) -> String:
	match cod:
		2, 12, -1, -3: return SEM_REDE
		3: return "A Google Play não aceita compras neste aparelho ou nesta conta."
		4: return "A compra não está disponível no momento."
	return "Não foi possível concluir a compra (código %d)." % cod


# ---------------------------------------------------------------- guardado no aparelho, com lacre simples

func _lacre(t: String) -> String: return ("filmdom/1|%s|%s" % [OS.get_unique_id(), t]).sha256_text()


func grava() -> void:
	var t := JSON.stringify({"completa": completa, "a_receber": a_receber, "vistos": vistos})
	var c := ConfigFile.new()
	c.set_value("loja", "dados", t)
	c.set_value("loja", "lacre", _lacre(t))
	c.save(arquivo)


func le() -> void:
	var c := ConfigFile.new()
	if c.load(arquivo) != OK: return
	var t := str(c.get_value("loja", "dados", ""))
	if str(c.get_value("loja", "lacre", "")) != _lacre(t): return
	var d: Variant = JSON.parse_string(t)
	if not d is Dictionary: return
	completa = bool(d.get("completa", false))
	a_receber = d.get("a_receber", [])
	vistos = d.get("vistos", [])
