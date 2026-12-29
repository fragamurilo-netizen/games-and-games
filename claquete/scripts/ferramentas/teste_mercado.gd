extends RefCounted
## Contratos, datas de corte e competição por salas. Exercita o mesmo relógio da carreira.

const Pesquisa = preload("res://scripts/sim/investigacao.gd")


static func rodar(t: RefCounted) -> void:
	_papeis(t)
	_temporada(t, "novela", 120)
	_temporada(t, "curta", 10)
	_datas(t)
	_sessoes(t)


static func _avancar(m: Mundo) -> void:
	while m.pendencias: m.decidir(0)
	m.avancar()


static func _temporada(t: RefCounted, formato: String, n: int) -> void:
	var m := Mundo.novo("Sala de roteiro", "gigante", 2015, "BR", 9)
	var s := Series.criar(m, {"formato": formato, "genero": "drama"})
	Series.escalar(m, s)
	s.blocos = [0.8, 1.0, 1.3]
	t.ok(Series.gravar_piloto(m, s), "piloto de " + formato)
	for i in 5: _avancar(m)
	while m.pendencias: m.decidir(0)
	t.ok(s.fase == "producao", "contrato da primeira temporada de " + formato)
	var id: String = s.id
	var vaga := "teste_mercado_" + formato
	var base: float = s.gasto
	var total: float = s.custo_ep * (n / 3 * 1.8 + (n - (n / 3) * 2) * 1.3) if n % 3 == 0 else s.custo_ep * (4 * 1.8 + 2 * 1.3)
	for p in s.papeis: total += p.cache
	var prazo := 14 if formato == "novela" else 5
	var previstos := []
	for i in prazo:
		if i == prazo / 2:
			t.ok(m.salvar(vaga) == OK, "salvar no meio das diárias de " + formato)
			m = Mundo.abrir(vaga)
			s = m.series[id]
		var parcelas := Series.parcelas(s)
		var futuro: float = parcelas.reduce(func(a, v): return a + v, 0.0)
		var falta: float = total - (s.gasto - base)
		previstos.append([m.comprometido(), s.gasto])
		t.ok(parcelas.size() == prazo - i and is_equal_approx(futuro, falta) and is_equal_approx(futuro, m.comprometido()), "parcelas futuras de %s na semana %d" % [formato, i])
		_avancar(m)
	for p in previstos: t.ok(is_equal_approx(p[0], s.gasto - p[1]), "o compromisso de %s bateu com todos os pagamentos efetivos" % formato)
	t.ok(is_zero_approx(m.comprometido()) and is_equal_approx(s.gasto - base, total), "temporada integralmente paga")
	for i in 35:
		if s.fase != "no_ar": break
		_avancar(m)
	var temp: Dictionary = s.temporadas[0]
	t.ok(temp.aud.size() == n and temp.abandono.size() == n and temp.conclusao.size() == n, "uma medição por episódio de " + formato)
	var ultimo := Pesquisa.apurar(m, "temporadas")
	t.ok(ultimo.size() == 1 and ultimo[0].ep == n - 1 and is_equal_approx(ultimo[0].n, temp.aud[-1] / temp.aud[0]), "retorno ao episódio e audiência relativa")
	var perdas := Pesquisa.apurar(m, "perdas")
	if perdas: t.ok(perdas[0].n > 0.0 and perdas[0].ep < n, "maior queda de audiência tem um episódio medido")
	t.ok(is_equal_approx(temp.receita, s.licenca * n), "canal pagou cada episódio de " + formato)
	t.ok(Series.exportar(m, s, "KR") and not Series.exportar(m, s, "KR"), "não vende duas vezes a temporada na Coreia")
	print("  %s · %d episódios · %d parcelas · %s pagos e previstos" % [formato, n, prazo, m.dinheiro(total)])
	DirAccess.remove_absolute(Mundo.PASTA + "/" + vaga + ".sav")


static func _datas(t: RefCounted) -> void:
	var m := Mundo.novo("Filme no tempo", "gigante", 2026, "BR", 92)
	var primeiro := {}
	for o in Rivais.calendario(m, 2026):
		if not primeiro or o.semana < primeiro.semana: primeiro = o
	for i in primeiro.semana: _avancar(m)
	var obra := m.obra(primeiro.id)
	t.ok(is_equal_approx(obra.bil, Rivais.renda_semana(obra, 0)) and obra.est, "primeira semana histórica sem o total do futuro")
	t.ok(m.gerados[2027].all(func(o): return is_zero_approx(o.bil)), "nenhuma renda contratada na geração")
	while m.semana < 51: _avancar(m)
	t.ok(m.salvar("mercado_virada") == OK, "salvar antes da virada")
	var outra := Mundo.abrir("mercado_virada")
	var atual := {}
	for k in 12:
		_avancar(m)
		_avancar(outra)
		var candidatos := Rivais.maiores(m, 2027, 2027, 200)
		if candidatos:
			atual = candidatos[0]
			break
	t.ok(atual and atual.semanas_bil.size() == 1 and is_equal_approx(atual.bil, atual.semanas_bil[0]), "ranking da estreia do rival")
	var s := m.semana
	var observada: float = atual.bil
	var linha := Dados.base(m).filter(func(r): return r[Dados.ID] == atual.id)
	t.ok(linha.size() == 1 and is_equal_approx(linha[0][Dados.BIL], observada / Banco.indice(2027)), "dados até a estreia")
	var op := {"de": 2027, "ate": 2027, "fonte": "partida"}
	var nominal := Dados.ranking(m, "paises", "nominal", op)
	var v := Dados.componentes(m, "paises", "nominal", nominal[0].id, op)
	var bruto: float = v.reduce(func(soma, x): return soma + x[Dados.NOMINAL], 0.0)
	t.ok(is_equal_approx(bruto, nominal[0].v) and bruto >= observada, "as obras da amostra compõem o valor exibido")
	t.ok(linha[0][Dados.ING] > 0 and not linha[0][Dados.ING_EST] and linha[0][Dados.FONTE] == "partida", "contagem de ingressos simulada")
	t.ok(Dados.filtra(m, {"de": 2027, "fonte": "arquivo"}).is_empty(), "a renda simulada fica separada do arquivo")
	var destino := "user://testes-cinema.csv"
	t.ok(Dados.exportar(m, v, destino) == OK and FileAccess.get_file_as_string(destino).contains(v[0][Dados.ID]), "exportação da amostra em CSV")
	DirAccess.remove_absolute(destino)
	for k in 5:
		_avancar(m)
		_avancar(outra)
	t.ok(m.rng.state == outra.rng.state and m.obra(atual.id).semanas_bil == outra.obra(atual.id).semanas_bil, "salvar preserva a competição semanal")
	var edicao := Rivais.parada(m, s, 500).filter(func(x): return x.obra.id == atual.id)
	t.ok(edicao and is_equal_approx(edicao[0].obra.bil, observada) and is_equal_approx(edicao[0].total, observada), "reler edição antiga mostra a renda da época")
	print("  %s · só %s na estreia · %s após seis semanas" % [atual.titulo, m.dinheiro(observada), m.dinheiro(m.obra(atual.id).bil)])
	DirAccess.remove_absolute(Mundo.PASTA + "/mercado_virada.sav")


static func _sessoes(t: RefCounted) -> void:
	var m := Mundo.novo("Exibição", "medio", 2027, "BR", 48)
	var longa := {"socio": {"iso": ""}, "lingua": "pt", "formato": "sonoro", "orcamento": 5.0 * m.indice()}
	var sem_rede := Bilheteria.acesso(m, longa, "KR")
	t.ok(Bilheteria.acesso(m, longa, "BR") == 1.0 and sem_rede < 1.0, "a reserva de salas distingue sede e exportação")
	longa.vendas = ["KR"]
	t.ok(Bilheteria.acesso(m, longa, "KR") == 1.0 and Bilheteria.acesso(m, longa, "JP") < 1.0, "pré-venda só garante acesso na praça negociada")
	var a := {"id": "R1", "genero": "drama", "circuitos": {"BR": 250.0}, "semanas_bil": [], "bil": 0.0,
		"critica": 74.0, "ret": 0.65, "escala": 85.0}
	var b := a.duplicate(true)
	b.id = "R2"
	var c := a.duplicate(true)
	c.id = "R3"
	c.circuitos = {"KR": 80.0}
	Rivais.Circuito.rodar(m, [], [c])
	var coreia: float = c.bil
	c.semanas_bil.clear()
	c.erase("em_sala")
	c.bil = 0.0
	var d := a.duplicate(true)
	var e := b.duplicate(true)
	Rivais.Circuito.rodar(m, [], [a, b, c])
	t.ok(is_equal_approx(coreia, c.bil), "uma exclusiva brasileira não tira salas da Coreia")
	for p in m.mercado_vivo.oferta.values():
		t.ok(p.ocupadas + p.arquivo + p.reserva <= p.sessoes, "oferta de sessões finita")
	Rivais.Circuito.rodar(m, [], [e, d])
	t.ok(is_equal_approx(a.bil, d.bil) and is_equal_approx(b.bil, e.bil), "a ordem não compra a melhor sala")
	var saldo: float = m.estudio.caixa
	m.filmes["T"] = {"id": "T", "titulo": "Prova", "lancado": 0, "extrato_salas": [{"semana": -14, "caixa": 9.0}, {"semana": 0, "caixa": 3.0}]}
	Dados.expansao(m, "Galpão", 5.0)
	var investimento := Pesquisa.apurar(m, "expansoes")
	t.ok(investimento[0].obras.size() == 1 and investimento[0].obras[0].valor == 3.0 and m.estudio.caixa == saldo, "a consulta identifica a janela de 13 semanas sem cobrar duas vezes")


static func _papeis(t: RefCounted) -> void:
	var op := Fundador.opcoes("BR", 2027)
	op.sala = false
	var m := Mundo.novo("Estúdio Farol", "gigante", 2027, "BR", 22, 0, op)
	var id := Fundador.ID
	var s := Series.criar(m, {"formato": "curta", "genero": "drama", "titulo": "O Último Trem", "produzir": true, "papel_proprio": 0})
	var obra := Series.obra(m, s)
	var guias := Cartaz.AcervoArte.referencias(Cartaz.dados_obra(m, obra), true, m.ano())
	t.ok(not obra.has("arte_guia") and obra.elenco == [id], "o cartaz automático não inventa elenco para os papéis vagos")
	if Banco.artes:
		t.ok(guias.size() == 6 and guias.all(func(k): return Banco.artes.guias[k][8] and Banco.artes.guias[k][7] <= m.ano()), "seis provas de séries disponíveis neste ano")
		if guias: s.arte_guia = guias[-1]
	t.ok(Series.produz(s) and Series.papel_proprio(s) == 0 and Series.prazo(s) == 7, "produzir e protagonizar reserva duas semanas a mais")
	t.ok(Series.assumir(m, s, true, -1) == "" and Series.funcoes(s) == ["Produção"], "a produção pode ficar fora de cena")
	Series.escalar(m, s)
	var papel: Dictionary = s.papeis[1]
	var proposta := papel.duplicate()
	var original := Series.orcamento(s)
	var saldo: float = m.estudio.caixa
	var pessoal: float = m.fundador.patrimonio
	var atuacao: int = m.pessoa(id).atrib.atuacao
	t.ok(Series.assumir(m, s, false, 1) == "" and not Series.produz(s) and Series.prazo(s) == 5, "também é possível só atuar")
	t.ok(Series.assumir(m, s, true, 0) == "" and papel == proposta, "trocar de papel devolve a proposta do elenco")
	t.ok(Series.assumir(m, s, true, 1) == "" and Series.prazo(s) == 6, "produção e papel de apoio em uma ficha")
	t.ok(s.papeis.filter(func(x): return x.ator == id).size() == 1 and 1 in Series.cena(s, 1, 0).quem, "um crédito de atuação e presença no primeiro episódio")
	t.ok(is_equal_approx(Series.orcamento(s).total, original.total - proposta.cache), "o titular não paga a si mesmo pelo elenco")
	m.compromisso(id, 0, 1, "Outra filmagem", "outro")
	t.ok(not Series.gravar_piloto(m, s) and m.estudio.caixa == saldo, "o conflito no piloto bloqueia o débito")
	for k in 2: _avancar(m)
	t.ok(Series.gravar_piloto(m, s) and not Series.gravar_piloto(m, s), "um piloto, uma cobrança")
	t.ok(Series.assumir(m, s, false, 0) != "" and Series.papel_proprio(s) == 1, "o elenco do piloto está fechado")
	m.compromisso(id, 7, 9, "Compromisso prévio", "outra_obra")
	for k in 5: _avancar(m)
	while m.pendencias: m.decidir(0)
	t.ok(s.fase == "producao" and s.contrato.inicio == 10 and s.contrato.prazo == 6, "a série aguarda a próxima data livre")
	t.ok(Elenco.agenda(m, id).filter(func(c): return c.filme == s.id).size() == 1, "o acúmulo gera só uma reserva")
	var antes: float = s.gasto
	for k in 3: _avancar(m)
	t.ok(antes == s.gasto and s.contrato.pagas == 0, "não vence parcela durante a espera")
	var vaga := "teste_mercado_serie_creditos"
	var codigo: String = s.id
	t.ok(m.salvar(vaga) == OK, "gravar antes da estreia da série")
	m = Mundo.abrir(vaga)
	s = m.series[codigo]
	if guias:
		t.ok(Cartaz.de(m, Series.obra(m, s)).get("referencia") == guias[-1], "a escolha de cartaz persiste na série")
		s.erase("arte_guia")
		t.ok(not Series.obra(m, s).has("arte_guia"), "a arte automática remove a escolha")
	for k in 6: _avancar(m)
	t.ok(m.fundador.filmografia.size() == 1 and m.fundador.filmografia[0].funcoes == Series.funcoes(s), "os dois créditos entram juntos na filmografia")
	t.ok(m.pessoa(id).atrib.atuacao > atuacao and m.fundador.patrimonio == pessoal, "evolução na atuação sem dinheiro em duplicidade")
	t.ok(is_equal_approx(s.gasto - antes, s.contrato.total) and is_zero_approx(Series.comprometido(s)), "a temporada contratada fecha sem pagar duas vezes")
	var ficha: Array = Pesquisa.apurar(m, "carreira")
	t.ok(ficha.size() == 1 and ficha[0].obra == codigo and ficha[0].temporada == 0, "a memória pessoal leva à temporada certa")
	_avancar(m)
	t.ok(m.fundador.filmografia.size() == 1 and m.vivo(id).filmes.count(s.id) == 1, "novos episódios não repetem o crédito da estreia")
	print("  %s · %s · %s · %d semanas" % [m.fundador.nome, s.titulo, " e ".join(Series.funcoes(s)), s.contrato.prazo])
	DirAccess.remove_absolute(Mundo.PASTA + "/" + vaga + ".sav")
