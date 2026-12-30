extends RefCounted
## Loja da edição da Play com um cliente de mentira: trava, compra, extras, reembolso, recibo repetido e lacre do arquivo.

class Falsa extends Node:
	signal connected
	signal connect_error(c, m)
	signal query_product_details_response(r)
	signal query_purchases_response(r)
	signal on_purchase_updated(r)
	var tem := []
	var gastos := []
	var aceitos := []
	func start_connection(): connected.emit()
	func is_ready(): return true
	func query_product_details(ids, _t): query_product_details_response.emit({"response_code": 0, "product_details": Array(ids).map(func(i): return {"product_id": i, "one_time_purchase_offer_details_list": [{"formatted_price": "R$ 1,00"}]})})
	func query_purchases(_t): query_purchases_response.emit({"response_code": 0, "purchases": tem})
	func purchase(id):
		var p := {"product_ids": [id], "purchase_state": 1, "purchase_token": "r%d" % randi(), "quantity": 1}
		tem.append(p)
		on_purchase_updated.emit({"response_code": 0, "purchases": [p]})
		return {"response_code": 0}
	func consume_purchase(f):
		gastos.append(f)
		tem = tem.filter(func(p): return p.purchase_token != f)
	func acknowledge_purchase(f): aceitos.append(f)


class Mesa extends Node:
	var m: Mundo
	func atualizar(): pass


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m := Mundo.novo("Prova", "independente", 2027, "BR", 7)
	m.semana = 300
	ok.call(not Loja.travou(m), "sem a loja, nada trava")
	var mesa := Mesa.new()
	mesa.m = m
	var l := Loja.new()
	l.jogo = mesa
	l.arquivo = "user://loja_prova.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(l.arquivo))
	Loja.eu = l
	var c := Falsa.new()
	l.usa(c)
	m.semana = Loja.LIVRES - 1
	ok.call(not Loja.travou(m), "os dois primeiros anos são grátis")
	m.semana = Loja.LIVRES
	ok.call(Loja.travou(m), "a parte grátis termina na semana 104")
	ok.call(l.preco(Loja.COMPLETA) == "R$ 1,00", "preço vem da Play")
	var antes := float(m.estudio.caixa)
	l.compra("aporte_2")
	ok.call(is_equal_approx(m.estudio.caixa, antes + Loja.valor(m, "aporte_2")), "o aporte entra uma vez no caixa")
	ok.call(c.gastos.size() == 1 and l.a_receber.is_empty(), "o extra é consumido para poder comprar de novo")
	var p := {"product_ids": ["aporte_2"], "purchase_state": 1, "purchase_token": c.gastos[0]}
	antes = m.estudio.caixa
	l._recebe(p)
	ok.call(m.estudio.caixa == antes, "o mesmo recibo não entrega duas vezes")
	l._recebe({"product_ids": ["aporte_3"], "purchase_state": 2, "purchase_token": "pend"})
	ok.call(m.estudio.caixa == antes and l.pendente, "pagamento pendente não entrega")
	mesa.m = null
	l.compra("carta_prestigio")
	ok.call(l.a_receber == ["carta_prestigio"], "sem partida aberta, o extra espera")
	mesa.m = m
	antes = m.estudio.prestigio
	l.distribui()
	ok.call(m.estudio.prestigio == minf(100.0, antes + 10.0) and l.a_receber.is_empty(), "o extra guardado entra na partida")
	ok.call(Loja.travou(m), "extras não abrem a carreira")
	l.compra(Loja.COMPLETA)
	ok.call(l.completa and not Loja.travou(m) and c.aceitos.size() == 1, "a compra única libera e é confirmada")
	var outra := Loja.new()
	outra.arquivo = l.arquivo
	outra.le()
	ok.call(outra.completa and outra.vistos.size() == l.vistos.size(), "a compra fica guardada sem internet")
	var cf := ConfigFile.new()
	cf.load(l.arquivo)
	cf.set_value("loja", "dados", '{"completa":true,"a_receber":["aporte_3"],"vistos":[]}')
	cf.save(l.arquivo)
	var falsa := Loja.new()
	falsa.arquivo = l.arquivo
	falsa.le()
	ok.call(not falsa.completa and falsa.a_receber.is_empty(), "arquivo mexido não vale")
	c.tem = []
	l.restaura()
	ok.call(not l.completa and Loja.travou(m), "compra devolvida volta a fechar")
	Loja.eu = null
	for n in [outra, falsa, mesa, l]: n.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://loja_prova.cfg"))
