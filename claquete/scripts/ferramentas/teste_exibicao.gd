extends RefCounted
## Salas, janela digital e streaming: a conta fecha, a audiência cai no ritmo certo e nada entra duas vezes no caixa.


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	_servicos(ok)
	for d in [45, 17, 0]: _carreira(ok, d)
	_epoca(ok)


static func _servicos(ok: Callable) -> void:
	var m := Mundo.novo("Tela Grande", "medio", 2026, "US", 31)
	ok.call(Plataformas.ativas(2005).is_empty() and Plataformas.ativas(2026).size() >= 15, "os serviços surgem no ano certo")
	for id in Banco.plataformas.servicos:
		var p := Plataformas.dados(id)
		ok.call(Plataformas.QUER.has(p.quer) and p.gosta.all(func(g): return g in Banco.GEN) and Banco.paises.has(p.iso), "ficha completa de " + id)
	for k in 30: m.pendencias.clear(); m.avancar()
	for id in ["netflix", "disney", "hbomax"]:
		var v := Plataformas.top(m, id)
		ok.call(v.size() >= 5, "%s tem Top 10 (%d)" % [id, v.size()])
		for i in range(1, v.size()): ok.call(v[i].v <= v[i - 1].v, "ordem do Top 10")
		ok.call(v == Plataformas.top(m, id), "a mesma semana dá a mesma lista")


static func _pronto(m: Mundo, ano_genero := "aventura") -> Dictionary:
	var r := Roteiro.criar(m, {"genero": ano_genero, "genero2": "", "publico": "12", "base": 74.0})
	var f := Producao.criar(m, r)
	m.filmes[f.id] = f
	m.estudio.caixa = 9000.0
	m.escalar_tudo(f)
	Producao.sinal_verde(m, f)
	for i in 90:
		m.pendencias.clear()
		if f.fase == "pronto": break
		m.avancar()
	return f


static func _carreira(ok: Callable, dias: int) -> void:
	var m := Mundo.novo("Tela Grande", "gigante", 2026, "US", 77)
	var f := _pronto(m)
	f.janela_dias = dias
	var plano := {"trailer": 12.0 * m.indice() / 3.0, "digital": 12.0 * m.indice() / 3.0}
	ok.call(m.agendar(f, m.semana + 2, "amplo", plano, "mundo"), "estreia marcada com janela de %d dias" % dias)
	var pend := {}
	for i in 45:
		for p in m.pendencias: if p.tipo == "janela" and p.filme == f.id: pend = p
		if pend and not f.has("no_ar"):
			ok.call(pend.opcoes.size() >= 5 and pend.opcoes[0].has("svc"), "os serviços disputam o filme")
			var antes: float = f.receita
			m._vender_janela(f, pend.opcoes[0])
			ok.call(is_equal_approx(f.receita - antes, pend.opcoes[0].v * (1.0 - float(f.socio.fica))), "a proposta entra uma vez no caixa")
		m.pendencias.clear()
		m.avancar()
	var c := Exibicao.carreira(f)
	ok.call(c.size() >= 3 and is_equal_approx(c[-1].total, f.bilheteria), "a carreira semanal soma a bilheteria")
	for l in c: ok.call(l.fds < l.bruta and l.fds > l.bruta * 0.5, "o fim de semana é a maior parte da semana")
	var x := Exibicao.multiplicador(f)
	ok.call(x > 1.2 and x < 9.0, "multiplicador possível: %.2f" % x)
	for e in f.extrato_salas:
		var soma: float = e.exibidor + e.distribuicao + e.imposto + e.participacoes + e.coproducao + e.caixa
		ok.call(absf(soma - e.bruta) < 0.0001 and e.distribuicao > -0.0001, "cada dólar do ingresso tem um dono só")
	ok.call(f.has("digital") and int(f.digital.desde) - int(f.lancado) == ceili(dias / 7.0), "o digital chega no fim da janela")
	ok.call(f.digital.semanas.size() == 16 and f.digital.semanas[0] > f.digital.semanas[-1], "dezesseis semanas de aluguel, em queda")
	ok.call(f.has("no_ar") and f.no_ar.semanas.size() > 3 and f.no_ar.semanas[0] > f.no_ar.semanas[3] and f.no_ar.pago, "audiência medida e meta conferida uma vez")
	print("  %d dias · bilheteria %s · digital %s · %s · %s · nota %s · x%.2f" % [dias, m.dinheiro(f.bilheteria), m.dinheiro(f.digital.total), Plataformas.nome(f.no_ar.servico), Plataformas.views(f.no_ar.total), Exibicao.saida(f), x])


static func _epoca(ok: Callable) -> void:
	var m := Mundo.novo("Cine Luz", "medio", 1985, "US", 12)
	var f := _pronto(m, "comedia")
	ok.call(not Exibicao.tem_janela(m) and Exibicao.grade(m, f, 5) == 1.0 and Exibicao.digital_total(m, f, 50.0) == 0.0, "em 1985 não há aluguel digital")
	ok.call(m.agendar(f, m.semana + 2, "amplo", {"trailer": 3.0}, "casa"), "estreia de 1985")
	for i in 40:
		m.pendencias.clear()
		m.avancar()
	ok.call(not f.has("digital") and not f.has("no_ar"), "nem streaming")
